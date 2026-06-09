# deploy_multiclass.py
# -------------------------------------------------------------
# Stage 2 Multiclass Severity Grading Inference Script for RetinaGuard AI
# Focuses exclusively on Severity Grading (Mild / Moderate / Severe / Proliferative)
# Preprocessing: Circle Crop + CLAHE (clip=1.0) + Resize (512) + Normalize
# Explainability: Grad-CAM heatmap overlay targeted at the ECA attention module
# -------------------------------------------------------------

import cv2
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
import timm
from pathlib import Path

# =============================================================
# Global Configurations
# =============================================================
BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = BASE_DIR / "best_dr_final_model_ordinal.pth"

IMG_SIZE = 512
DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")

SEVERITY_LABELS = {
    0: "Mild DR",
    1: "Moderate DR",
    2: "Severe DR",
    3: "Proliferative DR"
}

# =============================================================
# Image Preprocessing Pipeline (Matching Training exactly)
# =============================================================
def apply_clahe(img, clip_limit=1.0):
    """
    Applies CLAHE enhancement in LAB color space L-channel.
    """
    lab = cv2.cvtColor(img, cv2.COLOR_RGB2LAB)
    l, a, b = cv2.split(lab)
    clahe = cv2.createCLAHE(clipLimit=clip_limit, tileGridSize=(8, 8))
    l = clahe.apply(l)
    lab = cv2.merge((l, a, b))
    return cv2.cvtColor(lab, cv2.COLOR_LAB2RGB)

def fundus_crop_and_resize(img_rgb, target_size=512, detect_resize_factor=0.5):
    """
    Locates the circular fundus region using Hough Circle Transform,
    crops to its bounding box, and resizes.
    Falls back to center crop if no circle is detected.
    """
    h, w, _ = img_rgb.shape
    img_bgr = cv2.cvtColor(img_rgb, cv2.COLOR_RGB2BGR)

    # Resize for faster, more robust circle detection
    detect_size = (int(w * detect_resize_factor), int(h * detect_resize_factor))
    resized_for_detect = cv2.resize(img_bgr, detect_size)

    gray = cv2.cvtColor(resized_for_detect, cv2.COLOR_BGR2GRAY)
    gray = cv2.GaussianBlur(gray, (5, 5), 0)

    # Detect circles using Hough Transform
    circles = cv2.HoughCircles(
        gray,
        cv2.HOUGH_GRADIENT,
        dp=1,
        minDist=20,
        param1=50,
        param2=30,
        minRadius=int(min(detect_size) * 0.3),
        maxRadius=int(max(detect_size) * 0.45)
    )

    center_x, center_y, radius = w // 2, h // 2, min(h, w) // 2

    if circles is not None:
        circles = np.uint16(np.round(circles))
        best_circle = circles[0, 0]
        max_radius = best_circle[2]
        for c in circles[0, :]:
            if c[2] > max_radius:
                max_radius = c[2]
                best_circle = c

        # Scale back to original coordinates
        center_x = int(best_circle[0] / detect_resize_factor)
        center_y = int(best_circle[1] / detect_resize_factor)
        radius = int(best_circle[2] / detect_resize_factor)

    # Calculate bounding box
    x1 = max(0, center_x - radius)
    y1 = max(0, center_y - radius)
    x2 = min(w, center_x + radius)
    y2 = min(h, center_y + radius)

    cropped = img_rgb[y1:y2, x1:x2]
    
    if cropped.size == 0:
        cropped = img_rgb

    return cv2.resize(cropped, (target_size, target_size))

def preprocess_image(image_path):
    """
    Standard preprocessor for Stage-2 (Circle Crop -> CLAHE -> Resize -> Normalization)
    """
    img = cv2.imread(image_path)
    if img is None:
        raise ValueError(f"Could not load image: {image_path}")

    img = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
    img = fundus_crop_and_resize(img, target_size=IMG_SIZE)
    img = apply_clahe(img, clip_limit=1.0)

    # Convert to Tensor, normalize
    tensor = torch.from_numpy(img.astype(np.float32) / 255.0).permute(2, 0, 1)
    mean = torch.tensor([0.485, 0.456, 0.406]).view(3, 1, 1)
    std = torch.tensor([0.229, 0.224, 0.225]).view(3, 1, 1)
    tensor = (tensor - mean) / std

    return tensor.unsqueeze(0).to(DEVICE)

# =============================================================
# Stage 2 Neural Network Architectures (Hybrid EfficientNet-Swin)
# =============================================================
class ECA(nn.Module):
    def __init__(self, channel, k_size=3):
        super().__init__()
        self.avg_pool = nn.AdaptiveAvgPool2d(1)
        self.conv = nn.Conv1d(1, 1, kernel_size=k_size, padding=(k_size - 1) // 2, bias=False)
        self.sigmoid = nn.Sigmoid()

    def forward(self, x):
        y = self.avg_pool(x)
        y = y.squeeze(-1).transpose(-1, -2)
        y = self.conv(y)
        y = y.transpose(-1, -2).unsqueeze(-1)
        y = self.sigmoid(y)
        return x * y.expand_as(x)

class HybridEfficientNetSwin(nn.Module):
    def __init__(self, num_classes=4, dropout_prob=0.5, efficientnet_model_name='efficientnet_b3', swin_model_name='swin_tiny_patch4_window7_224', is_ordinal=True):
        super().__init__()
        self.is_ordinal = is_ordinal
        self.num_classes = num_classes

        self.efficientnet_backbone = timm.create_model(
            efficientnet_model_name,
            pretrained=False,
            features_only=True,
            out_indices=(2, 3, 4)
        )
        
        last_feature_channels = 384 # Channels for efficientnet_b3 stage 4 output
        self.eca = ECA(last_feature_channels)

        self.swin_transformer = timm.create_model(
            swin_model_name,
            pretrained=False,
            num_classes=0,
            img_size=IMG_SIZE
        )

        self.efficientnet_project = nn.Sequential(
            nn.AdaptiveAvgPool2d((1, 1)),
            nn.Flatten(),
            nn.Linear(last_feature_channels, self.swin_transformer.num_features)
        )

        final_classifier_input_dim = self.swin_transformer.num_features + self.swin_transformer.num_features
        self.intermediate_fc = nn.Linear(final_classifier_input_dim, final_classifier_input_dim // 2)
        self.relu = nn.ReLU()
        self.dropout = nn.Dropout(dropout_prob)

        if self.is_ordinal:
            self.classifier = nn.Linear(final_classifier_input_dim // 2, num_classes - 1)
        else:
            self.classifier = nn.Linear(final_classifier_input_dim // 2, num_classes)

    def forward(self, x):
        efficientnet_features = self.efficientnet_backbone(x)
        last_efficientnet_feature = efficientnet_features[-1]
        attended_efficientnet_feature = self.eca(last_efficientnet_feature)
        projected_efficientnet_output = self.efficientnet_project(attended_efficientnet_feature)

        swin_output = self.swin_transformer(x)
        if swin_output.ndim == 3:
            swin_output = swin_output.mean(dim=1)

        combined_features = torch.cat((projected_efficientnet_output, swin_output), dim=1)
        combined_features = self.intermediate_fc(combined_features)
        combined_features = self.relu(combined_features)
        combined_features = self.dropout(combined_features)
        
        logits = self.classifier(combined_features)
        return logits

# =============================================================
# Load Stage 2 Model Globally
# =============================================================
print("Loading Stage-2 Multiclass model...")
model = HybridEfficientNetSwin(num_classes=4, is_ordinal=True)
state_dict = torch.load(MODEL_PATH, map_location=DEVICE)
model.load_state_dict(state_dict)
model.to(DEVICE)
model.eval()

# =============================================================
# Grad-CAM explaining framework for Stage-2 model (targeted at ECA)
# =============================================================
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

        # For ordinal, target score is cumulative sum or target class logit
        if target_class is None:
            # Predict default highest confidence class
            predicted_class, _ = ordinal_logits_to_predictions(logits)
            target_class = predicted_class

        # Standard backpropagation target for Grad-CAM
        if target_class < logits.shape[1]:
            target_score = logits[:, target_class].sum()
        else:
            target_score = logits[:, -1].sum()

        target_score.backward()

        if self.activations is None or self.gradients is None:
            raise RuntimeError("Grad-CAM hooks failed.")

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

# =============================================================
# Inference Decoding Logic
# =============================================================
def ordinal_logits_to_predictions(logits):
    """
    Decodes the ordinal sigmoid outputs into distinct probabilities for each severity stage.
    """
    cumulative_probs = torch.sigmoid(logits)

    batch_size = cumulative_probs.size(0)
    num_logits = cumulative_probs.size(1)
    num_classes = num_logits + 1

    class_probs = torch.zeros((batch_size, num_classes), device=logits.device)

    # Class 0: P(Y <= 0)
    class_probs[:, 0] = cumulative_probs[:, 0]

    # Class j: P(Y <= j) - P(Y <= j-1)
    for j in range(1, num_logits):
        class_probs[:, j] = cumulative_probs[:, j] - cumulative_probs[:, j-1]

    # Class C-1: 1 - P(Y <= C-2)
    class_probs[:, num_logits] = 1 - cumulative_probs[:, num_logits-1]

    class_probs = torch.clamp(class_probs, min=0.0, max=1.0)
    class_probs = class_probs / class_probs.sum(dim=1, keepdim=True)

    predicted_classes = class_probs.argmax(dim=1)
    return predicted_classes.item(), class_probs[0].tolist()

def predict(image_path):
    """
    Predicts the severity grade for the retinal image.
    """
    tensor = preprocess_image(image_path)
    with torch.no_grad():
        logits = model(tensor)
        predicted_class_idx, class_probs = ordinal_logits_to_predictions(logits)

    severity_label = SEVERITY_LABELS.get(predicted_class_idx, "Unknown DR Stage")
    
    # Use class probability for predicted index as severity confidence
    severity_confidence = class_probs[predicted_class_idx]

    return {
        "prediction": predicted_class_idx,
        "label": severity_label,
        "probability": severity_confidence,
        "class_probabilities": class_probs
    }

def predict_with_gradcam(image_path, target_class=None, output_path=None):
    """
    Runs classification and extracts Stage-2 Grad-CAM heatmap targeted at ECA.
    """
    tensor = preprocess_image(image_path)
    runner = GradCAMRunner(model, model.eca)

    try:
        cam = runner.generate(tensor, target_class=target_class)
    finally:
        runner.remove()

    heatmap = render_gradcam_heatmap(cam)
    result = predict(image_path)
    result["gradcam_heatmap"] = heatmap

    if output_path is not None:
        cv2.imwrite(output_path, heatmap)
        result["gradcam_heatmap_path"] = output_path

    return result

# =============================================================
# Standalone execution check
# =============================================================
if __name__ == "__main__":
    test_image_dir = BASE_DIR / "testImg"
    if test_image_dir.exists():
        img_paths = list(test_image_dir.glob("*.jpeg")) + list(test_image_dir.glob("*.jpg"))
        if img_paths:
            test_img = str(img_paths[0])
            print(f"Running standalone severity grading test on: {test_img}")
            res = predict_with_gradcam(test_img, output_path="multiclass_gradcam_test.png")
            print("Multiclass Prediction Result:")
            for k, v in res.items():
                if k != "gradcam_heatmap":
                    print(f"  {k}: {v}")
        else:
            print("No test images found in assets directory.")
    else:
        print("Test image directory does not exist.")
