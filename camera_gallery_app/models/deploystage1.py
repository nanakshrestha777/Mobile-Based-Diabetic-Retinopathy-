
import cv2
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
import torchvision.models as models
from torchvision import transforms
from pathlib import Path



BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = BASE_DIR / "stage1.pth"
IMG_SIZE = 512
THRESHOLD = 0.7



def apply_clahe(img):
    """
    Apply CLAHE enhancement in LAB color space.
    """
    lab = cv2.cvtColor(img, cv2.COLOR_RGB2LAB)
    l, a, b = cv2.split(lab)

    clahe = cv2.createCLAHE(
        clipLimit=1.2,
        tileGridSize=(8, 8)
    )

    l = clahe.apply(l)

    lab = cv2.merge((l, a, b))
    img = cv2.cvtColor(lab, cv2.COLOR_LAB2RGB)

    return img


normalize = transforms.Normalize(
    mean=[0.485, 0.456, 0.406],
    std=[0.229, 0.224, 0.225]
)


def preprocess_image(image_path):
    """
    Read and preprocess retinal image.
    Returns tensor of shape [1, 3, 512, 512]
    """
    img = cv2.imread(image_path)

    if img is None:
        raise ValueError(f"Could not load image: {image_path}")

    img = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)

    img = apply_clahe(img)

    img = cv2.resize(img, (IMG_SIZE, IMG_SIZE))

    img = torch.from_numpy(
        img.astype(np.float32) / 255.0
    ).permute(2, 0, 1)

    img = normalize(img)

    img = img.unsqueeze(0)

    return img



class ChannelAttention(nn.Module):
    def __init__(self, in_planes, ratio=16):
        super().__init__()

        self.avg_pool = nn.AdaptiveAvgPool2d(1)

        self.fc = nn.Sequential(
            nn.Conv2d(in_planes, in_planes // ratio, 1, bias=False),
            nn.ReLU(),
            nn.Conv2d(in_planes // ratio, in_planes, 1, bias=False)
        )

        self.sigmoid = nn.Sigmoid()

    def forward(self, x):

        avg_out = self.fc(self.avg_pool(x))

        max_out = torch.amax(
            x,
            dim=(2, 3),
            keepdim=True
        )

        max_out = self.fc(max_out)

        out = avg_out + max_out

        return self.sigmoid(out)


class SpatialAttention(nn.Module):
    def __init__(self, kernel_size=7):
        super().__init__()

        self.conv = nn.Conv2d(
            2, 1,
            kernel_size,
            padding=3,
            bias=False
        )

        self.sigmoid = nn.Sigmoid()

    def forward(self, x):
        avg_out = torch.mean(x, dim=1, keepdim=True)
        max_out, _ = torch.max(x, dim=1, keepdim=True)

        x = torch.cat([avg_out, max_out], dim=1)
        x = self.conv(x)

        return self.sigmoid(x)


class CBAM(nn.Module):
    def __init__(self, channels):
        super().__init__()

        self.ca = ChannelAttention(channels)
        self.sa = SpatialAttention()

    def forward(self, x):
        x = x * self.ca(x)
        x = x * self.sa(x)
        return x



class EfficientNetCBAM(nn.Module):
    def __init__(self, num_classes=1):
        super().__init__()
        base = models.efficientnet_b3(weights='IMAGENET1K_V1')
        self.features = base.features
        # Use AdaptiveAvgPool2d for global pooling
        self.avgpool = nn.AdaptiveAvgPool2d(1)
        channels = base.features[-1][0].out_channels
        self.cbam = CBAM(channels)
        in_features = base.classifier[1].in_features
        self.classifier = nn.Sequential(
            nn.Dropout(0.4),
            nn.Linear(in_features, num_classes)
        )

    def forward(self, x):
        x = self.features(x)
        x = self.cbam(x)
        x = self.avgpool(x)
        x = torch.flatten(x, 1)
        x = self.classifier(x)
        return x




device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
model = EfficientNetCBAM(num_classes=1)
state_dict = torch.load(MODEL_PATH, map_location=device)
model.load_state_dict(state_dict)
model.to(device)
model.eval()


class GradCAMRunner:
    def __init__(self, model, target_layer):
        self.model = model
        self.target_layer = target_layer
        self.activations = None
        self.gradients = None
        self._hooks = []
        self._register_hooks()

    def _register_hooks(self):
        def forward_hook(_module, _inputs, output):
            self.activations = output.detach()

        def backward_hook(_module, _grad_input, grad_output):
            self.gradients = grad_output[0].detach()

        self._hooks.append(self.target_layer.register_forward_hook(forward_hook))
        self._hooks.append(self.target_layer.register_full_backward_hook(backward_hook))

    def remove(self):
        for hook in self._hooks:
            hook.remove()
        self._hooks.clear()

    def generate(self, input_tensor, target_class=None):
        self.model.zero_grad(set_to_none=True)
        logits = self.model(input_tensor)

        if target_class is None:
            probability = torch.sigmoid(logits).item()
            target_class = 1 if probability >= THRESHOLD else 0

        target_score = logits[:, 0].sum() if target_class == 1 else (-logits[:, 0]).sum()
        target_score.backward()

        if self.activations is None or self.gradients is None:
            raise RuntimeError("Grad-CAM hooks did not capture activations and gradients.")

        weights = self.gradients.mean(dim=(2, 3), keepdim=True)
        cam = torch.relu((weights * self.activations).sum(dim=1, keepdim=True))
        cam = F.interpolate(
            cam,
            size=input_tensor.shape[-2:],
            mode="bilinear",
            align_corners=False,
        )
        cam = cam.squeeze().detach().cpu().numpy()

        cam = cam - cam.min()
        if cam.max() > 0:
            cam = cam / cam.max()

        return cam


def render_gradcam_heatmap(cam: np.ndarray) -> np.ndarray:
    cam_uint8 = np.uint8(np.clip(cam, 0.0, 1.0) * 255)
    return cv2.applyColorMap(cam_uint8, cv2.COLORMAP_JET)



def is_blurry(img, threshold=100.0):
    """
    Returns True if image is blurry (low variance of Laplacian)
    """
    gray = cv2.cvtColor(img, cv2.COLOR_RGB2GRAY)
    fm = cv2.Laplacian(gray, cv2.CV_64F).var()
    return fm < threshold

def is_fundus_like(img, min_circularity=0.7):
    """
    Simple heuristic: checks if the largest contour is roughly circular (fundus images are usually circular)
    """
    gray = cv2.cvtColor(img, cv2.COLOR_RGB2GRAY)
    _, thresh = cv2.threshold(gray, 10, 255, cv2.THRESH_BINARY)
    contours, _ = cv2.findContours(thresh, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if not contours:
        return False
    c = max(contours, key=cv2.contourArea)
    area = cv2.contourArea(c)
    perimeter = cv2.arcLength(c, True)
    if perimeter == 0:
        return False
    circularity = 4 * np.pi * (area / (perimeter * perimeter))
    return circularity > min_circularity

def predict(image_path):
    # Load raw image for checks
    raw_img = cv2.imread(image_path)
    if raw_img is None:
        return {"error": "Could not load image"}
    raw_rgb = cv2.cvtColor(raw_img, cv2.COLOR_BGR2RGB)

    # if is_blurry(raw_rgb):
    #     return {"error": "Image blurry"}

    # if not is_fundus_like(raw_rgb):
    #     return {"error": "Invalid retinal image"}

    image = preprocess_image(image_path).to(device)
    with torch.no_grad():
        logits = model(image)
        probability = torch.sigmoid(logits).item()
    prediction = 1 if probability > THRESHOLD else 0
    result = {
        "probability": probability,
        "prediction": prediction,
        "label": "DR Detected" if prediction == 1 else "Healthy"
    }
    return result


def predict_with_gradcam(image_path, target_class=None, output_path=None):
    image = preprocess_image(image_path).to(device)

    runner = GradCAMRunner(model, model.features)
    try:
        cam = runner.generate(image, target_class=target_class)
    finally:
        runner.remove()

    heatmap = render_gradcam_heatmap(cam)
    result = predict(image_path)
    result["gradcam_heatmap"] = heatmap

    if output_path is not None:
        cv2.imwrite(output_path, heatmap)
        result["gradcam_heatmap_path"] = output_path

    return result



if __name__ == "__main__":

    image_path = str(BASE_DIR / "testImg" / "1568_right.jpeg")

    result = predict_with_gradcam(image_path, output_path="gradcam_heatmap.png")

    if "error" in result:
        print("Error:", result["error"])
    else:
        print("Probability:", round(result["probability"], 4))
        print("Prediction :", result["prediction"])
        print("Label      :", result["label"])
        print("Grad-CAM heatmap saved to:", result.get("gradcam_heatmap_path", "<not saved>"))