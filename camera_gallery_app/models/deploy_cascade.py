import cv2
import numpy as np
import torch
import torch.nn as nn
import torch.nn.functional as F
import torchvision.models as models
import timm
from pathlib import Path


BASE_DIR = Path(__file__).resolve().parent
STAGE1_MODEL_PATH = BASE_DIR / "stage1.pth"
STAGE2_MODEL_PATH = BASE_DIR / "best_dr_final_model_ordinal.pth"

IMG_SIZE = 512
STAGE1_THRESHOLD = 0.7
DEVICE = torch.device("cuda" if torch.cuda.is_available() else "cpu")

FIVE_STAGE_LABELS = {
    0: "Healthy",
    1: "Mild DR",
    2: "Moderate DR",
    3: "Severe DR",
    4: "Proliferative DR"
}


def validate_fundus_image_mem(img, pre_cropped=False):
    if img is None:
        return False, "Could not load image matrix."
        
    h, w, _ = img.shape
    if h < 100 or w < 100:
        return False, "Image resolution is too low."

    img_rgb = cv2.cvtColor(img, cv2.COLOR_BGR2RGB)
    center_y, center_x = h // 2, w // 2
    dy, dx = int(h * 0.1), int(w * 0.1)
    center_roi = img_rgb[center_y - dy:center_y + dy, center_x - dx:center_x + dx]
    
    avg_r = np.mean(center_roi[:, :, 0])
    avg_g = np.mean(center_roi[:, :, 1])
    avg_b = np.mean(center_roi[:, :, 2])
    
    if avg_r < 20 and avg_g < 20 and avg_b < 20:
        return False, "Image center too dark."
    if avg_r <= avg_b or avg_r <= avg_g:
        return False, "Color spectrum not retinal fundus."
    if pre_cropped:
        return True, "Valid Pre-cropped Fundus Image."
    
    gray = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
    dark_ratio = np.sum(gray < 20) / (h * w)
    detect_resize_factor = 0.5
    detect_size = (int(w * detect_resize_factor), int(h * detect_resize_factor))
    resized = cv2.resize(img, detect_size)
    gray_detect = cv2.cvtColor(resized, cv2.COLOR_BGR2GRAY)
    gray_detect = cv2.GaussianBlur(gray_detect, (5,5),0)
    
    circles = cv2.HoughCircles(
        gray_detect, cv2.HOUGH_GRADIENT, dp=1, minDist=20, 
        param1=50, param2=30,
        minRadius=int(min(detect_size)*0.25),
        maxRadius=int(max(detect_size)*0.5)
    )
    
    if circles is None and dark_ratio < 0.12:
        return False, "Failed to identify circular fundus structure."
    
    return True, "Valid Fundus Image."


def apply_clahe(img, clip_limit=1.2):
    lab = cv2.cvtColor(img, cv2.COLOR_RGB2LAB)
    l,a,b = cv2.split(lab)
    clahe = cv2.createCLAHE(clipLimit=clip_limit, tileGridSize=(8,8))
    l = clahe.apply(l)
    lab = cv2.merge((l,a,b))
    return cv2.cvtColor(lab, cv2.COLOR_LAB2RGB)

def fundus_crop_and_resize(img_rgb, target_size=512, detect_resize_factor=0.5):
    h,w,_ = img_rgb.shape
    img_bgr = cv2.cvtColor(img_rgb, cv2.COLOR_RGB2BGR)
    detect_size = (int(w*detect_resize_factor), int(h*detect_resize_factor))
    resized = cv2.resize(img_bgr, detect_size)
    gray = cv2.cvtColor(resized, cv2.COLOR_BGR2GRAY)
    gray = cv2.GaussianBlur(gray, (5,5), 0)
    circles = cv2.HoughCircles(
        gray, cv2.HOUGH_GRADIENT, dp=1, minDist=20,
        param1=50, param2=30,
        minRadius=int(min(detect_size)*0.3),
        maxRadius=int(max(detect_size)*0.45)
    )
    center_x, center_y, radius = w//2, h//2, min(h,w)//2
    if circles is not None:
        circles = np.uint16(np.round(circles))
        best_circle = circles[0,0]
        for c in circles[0,:]:
            if c[2]>best_circle[2]:
                best_circle=c
        center_x=int(best_circle[0]/detect_resize_factor)
        center_y=int(best_circle[1]/detect_resize_factor)
        radius=int(best_circle[2]/detect_resize_factor)
    x1=max(0,center_x-radius)
    y1=max(0,center_y-radius)
    x2=min(w,center_x+radius)
    y2=min(h,center_y+radius)
    cropped = img_rgb[y1:y2, x1:x2]
    if cropped.size==0: cropped=img_rgb
    return cv2.resize(cropped,(target_size,target_size))

def preprocess_image_mem(img_bgr, is_stage2=False):
    img_rgb = cv2.cvtColor(img_bgr, cv2.COLOR_BGR2RGB)
    if is_stage2:
        img_processed = fundus_crop_and_resize(img_rgb, target_size=IMG_SIZE)
        img_processed = apply_clahe(img_processed, clip_limit=1.0)
    else:
        img_processed = apply_clahe(img_rgb, clip_limit=1.2)
        img_processed = cv2.resize(img_processed, (IMG_SIZE, IMG_SIZE))
    tensor = torch.from_numpy(img_processed.astype(np.float32)/255.0).permute(2,0,1)
    mean = torch.tensor([0.485,0.456,0.406]).view(3,1,1)
    std = torch.tensor([0.229,0.224,0.225]).view(3,1,1)
    tensor = (tensor-mean)/std
    return tensor.unsqueeze(0).to(DEVICE)


class ChannelAttention(nn.Module):
    def __init__(self, in_planes, ratio=16):
        super().__init__()
        self.avg_pool = nn.AdaptiveAvgPool2d(1)
        self.fc = nn.Sequential(
            nn.Conv2d(in_planes, in_planes//ratio,1,bias=False),
            nn.ReLU(),
            nn.Conv2d(in_planes//ratio, in_planes,1,bias=False)
        )
        self.sigmoid = nn.Sigmoid()
    def forward(self,x):
        avg_out=self.fc(self.avg_pool(x))
        max_out=self.fc(torch.amax(x,dim=(2,3),keepdim=True))
        return self.sigmoid(avg_out+max_out)

class SpatialAttention(nn.Module):
    def __init__(self,kernel_size=7):
        super().__init__()
        self.conv=nn.Conv2d(2,1,kernel_size,padding=3,bias=False)
        self.sigmoid=nn.Sigmoid()
    def forward(self,x):
        avg_out=torch.mean(x,dim=1,keepdim=True)
        max_out,_=torch.max(x,dim=1,keepdim=True)
        x=torch.cat([avg_out,max_out],dim=1)
        x=self.conv(x)
        return self.sigmoid(x)

class CBAM(nn.Module):
    def __init__(self, channels):
        super().__init__()
        self.ca=ChannelAttention(channels)
        self.sa=SpatialAttention()
    def forward(self,x):
        x=x*self.ca(x)
        x=x*self.sa(x)
        return x

class EfficientNetCBAM(nn.Module):
    def __init__(self,num_classes=1):
        super().__init__()
        base=models.efficientnet_b3(weights=None)
        self.features=base.features
        self.avgpool=nn.AdaptiveAvgPool2d(1)
        channels=base.features[-1][0].out_channels
        self.cbam=CBAM(channels)
        in_features=base.classifier[1].in_features
        self.classifier=nn.Sequential(nn.Dropout(0.4),nn.Linear(in_features,num_classes))
    def forward(self,x):
        x=self.features(x)
        x=self.cbam(x)
        x=self.avgpool(x)
        x=torch.flatten(x,1)
        x=self.classifier(x)
        return x


class ECA(nn.Module):
    def __init__(self, channel, k_size=3):
        super().__init__()
        self.avg_pool = nn.AdaptiveAvgPool2d(1)
        self.conv = nn.Conv1d(1, 1, k_size, padding=(k_size-1)//2, bias=False)
        self.sigmoid = nn.Sigmoid()

    def forward(self, x):
        y = self.avg_pool(x)
        y = y.squeeze(-1).transpose(-1, -2)  
        y = self.conv(y)  
        y = y.transpose(-1, -2).unsqueeze(-1)  
        return x * self.sigmoid(y)

class HybridEfficientNetSwin(nn.Module):
    def __init__(
        self,
        num_classes=4,
        dropout_prob=0.5,
        efficientnet_model_name="efficientnet_b3",
        swin_model_name="swin_tiny_patch4_window7_224",
        is_ordinal=True,
    ):
        super().__init__()
        self.is_ordinal = is_ordinal
        self.num_classes = num_classes

        self.efficientnet_backbone = timm.create_model(
            efficientnet_model_name,
            pretrained=False,
            features_only=True,
            out_indices=(2, 3, 4),
        )

        last_feature_channels = 384
        self.eca = ECA(last_feature_channels)

        self.swin_transformer = timm.create_model(
            swin_model_name,
            pretrained=False,
            num_classes=0,
            img_size=IMG_SIZE,
        )

        self.efficientnet_project = nn.Sequential(
            nn.AdaptiveAvgPool2d((1, 1)),
            nn.Flatten(),
            nn.Linear(last_feature_channels, self.swin_transformer.num_features),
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


def ordinal_logits_to_predictions(logits):
    cumulative_probs = torch.sigmoid(logits)  # [B, 3]
    batch_size = cumulative_probs.size(0)
    num_logits = cumulative_probs.size(1)  # 3
    num_classes = num_logits + 1  # 4

    class_probs = torch.zeros((batch_size, num_classes), device=logits.device)
    class_probs[:, 0] = cumulative_probs[:, 0]
    for j in range(1, num_logits):
        class_probs[:, j] = cumulative_probs[:, j] - cumulative_probs[:, j - 1]
    class_probs[:, num_logits] = 1 - cumulative_probs[:, num_logits - 1]

    class_probs = torch.clamp(class_probs, min=0.0, max=1.0)
    class_probs = class_probs / class_probs.sum(dim=1, keepdim=True)

    predicted_classes = class_probs.argmax(dim=1)
    return predicted_classes.item(), class_probs[0].detach().cpu().numpy().tolist()

def render_gradcam_heatmap(cam):
    heatmap=(cam*255).astype(np.uint8)
    heatmap=cv2.applyColorMap(heatmap, cv2.COLORMAP_JET)
    return heatmap


class Stage1GradCAMRunner:
    def __init__(self, model, target_layer):
        self.model = model
        self.target_layer = target_layer
        self.activations = None
        self.gradients = None
        self._hooks = []
        self._register_hooks()

    def _register_hooks(self):
        def forward_hook(module, inp, out):
            self.activations = out.detach()
        def backward_hook(module, grad_in, grad_out):
            self.gradients = grad_out[0].detach()
        self._hooks.append(self.target_layer.register_forward_hook(forward_hook))
        self._hooks.append(self.target_layer.register_full_backward_hook(backward_hook))

    def remove(self):
        for h in self._hooks: h.remove()
        self._hooks.clear()

    def generate(self, input_tensor, target_class=0):
        self.model.zero_grad(set_to_none=True)
        logits = self.model(input_tensor)
        target_score = logits[:, 0].sum() if target_class == 1 else (-logits[:, 0]).sum()
        target_score.backward()
        
        weights = self.gradients.mean(dim=(2, 3), keepdim=True)
        cam = torch.relu((weights * self.activations).sum(dim=1, keepdim=True))
        cam = F.interpolate(cam, size=input_tensor.shape[-2:], mode="bilinear", align_corners=False)
        cam = cam.squeeze().cpu().numpy()
        cam -= cam.min()
        if cam.max() > 0: cam /= cam.max()
        return cam

def create_stage1_xai_mem(tensor_s1, model_s1, target_class=0):
    try:
        target_layer = model_s1.cbam
        runner = Stage1GradCAMRunner(model_s1, target_layer)
        cam = runner.generate(tensor_s1, target_class=target_class)
        heatmap = render_gradcam_heatmap(cam)
        runner.remove()
        return heatmap
    except Exception:
        try:
            target_layer = model_s1.features
            runner = Stage1GradCAMRunner(model_s1, target_layer)
            cam = runner.generate(tensor_s1, target_class=target_class)
            heatmap = render_gradcam_heatmap(cam)
            runner.remove()
            return heatmap
        except Exception:
            h, w = tensor_s1.shape[-2:]
            return np.zeros((h, w, 3), dtype=np.uint8)


class OrdinalGradCAMRunner:
    def __init__(self, model, target_layer):
        self.model=model
        self.target_layer=target_layer
        self.activations=None
        self.gradients=None
        self._hooks=[]
        self._register_hooks()

    def _register_hooks(self):
        def forward_hook(module, inp, out):
            self.activations=out.detach()
        def backward_hook(module, grad_in, grad_out):
            self.gradients=grad_out[0].detach()
        self._hooks.append(self.target_layer.register_forward_hook(forward_hook))
        self._hooks.append(self.target_layer.register_full_backward_hook(backward_hook))

    def remove(self):
        for h in self._hooks: h.remove()

    def generate(self, input_tensor, ordinal_index):
        self.model.zero_grad(set_to_none=True)
        logits=self.model(input_tensor)
        target_score=logits[:,ordinal_index].sum()
        target_score.backward()
        weights=self.gradients.mean(dim=(2,3),keepdim=True)
        cam=torch.relu((weights*self.activations).sum(dim=1,keepdim=True))
        cam=F.interpolate(cam,size=input_tensor.shape[-2:],mode="bilinear",align_corners=False)
        cam=cam.squeeze().cpu().numpy()
        cam-=cam.min()
        if cam.max()>0: cam/=cam.max()
        return cam

def create_stage2_xai_mem(tensor_s2, model_s2):
    cams={}
    target_layer=model_s2.eca
    runner=OrdinalGradCAMRunner(model_s2,target_layer)
    try:
        names={0:"mild_vs_moderateplus",1:"moderate_vs_severeplus",2:"severe_vs_pdr"}
        for idx in range(3):
            try:
                cam=runner.generate(tensor_s2,ordinal_index=idx)
                heatmap=render_gradcam_heatmap(cam)
                cams[names[idx]]=heatmap
            except Exception:
                h, w = tensor_s2.shape[-2:]
                cams[names[idx]]=np.zeros((h, w, 3), dtype=np.uint8)
    finally:
        runner.remove()
    return cams


model_s1=EfficientNetCBAM().to(DEVICE)
model_s1.load_state_dict(torch.load(STAGE1_MODEL_PATH,map_location=DEVICE))
model_s1.eval()

model_s2=HybridEfficientNetSwin().to(DEVICE)
model_s2.load_state_dict(torch.load(STAGE2_MODEL_PATH,map_location=DEVICE))
model_s2.eval()


def predict_fundus(img_bgr):
    result={}
    valid,msg=validate_fundus_image_mem(img_bgr)
    if not valid:
        result["error"]=msg
        return result
    
    tensor_s1=preprocess_image_mem(img_bgr,is_stage2=False)
    with torch.no_grad():
        logit_s1=model_s1(tensor_s1)
        prob_s1=torch.sigmoid(logit_s1).item()
        prediction_s1=int(prob_s1>STAGE1_THRESHOLD)
    
    tensor_s2=preprocess_image_mem(img_bgr,is_stage2=True)
    with torch.no_grad():
        logits_s2=model_s2(tensor_s2)
        _, class_probs=ordinal_logits_to_predictions(logits_s2)

    p_healthy = 1.0 - prob_s1
    all_stage_probs = [
        p_healthy,                          
        prob_s1 * class_probs[0],           
        prob_s1 * class_probs[1],          
        prob_s1 * class_probs[2],         
        prob_s1 * class_probs[3]           
    ]
    
    sum_probs = sum(all_stage_probs)
    if sum_probs > 0:
        all_stage_probs = [p / sum_probs for p in all_stage_probs]

    final_pred_idx = int(np.argmax(all_stage_probs))

    result["stage_label"] = FIVE_STAGE_LABELS[final_pred_idx]
    result["stage_prediction"] = final_pred_idx
    result["stage_probs"] = all_stage_probs
    result["stage1_prob"] = prob_s1
    result["stage1_prediction"] = prediction_s1

    if final_pred_idx == 0:
        stage1_heatmap = create_stage1_xai_mem(tensor_s1, model_s1, target_class=0)
        result["stage1_gradcam"] = stage1_heatmap
    else:
        # Use Stage-2 Grad-CAM (Target ECA module)
        stage2_heatmaps = create_stage2_xai_mem(tensor_s2, model_s2)
        result["stage2_gradcams"] = stage2_heatmaps
        
    return result


def predict_with_gradcam(image_path, output_dir=None):
    img_bgr = cv2.imread(str(image_path))
    if img_bgr is None:
        return {"error": f"Could not load image: {image_path}"}

    result = predict_fundus(img_bgr)
    if "error" in result:
        return result

    heatmap = None
    stage_pred = result.get("stage_prediction", 0)

    if stage_pred == 0:
        heatmap = result.get("stage1_gradcam")
        if heatmap is None:
            h, w, _ = img_bgr.shape
            heatmap = np.zeros((h, w, 3), dtype=np.uint8)

    else:
        stage2_gradcams = result.get("stage2_gradcams") or {}
        dr_class = stage_pred - 1 

        if dr_class >= 0:
            if dr_class <= 0:
                key = "mild_vs_moderateplus"
            elif dr_class == 1:
                key = "mild_vs_moderateplus"
            elif dr_class == 2:
                key = "moderate_vs_severeplus"
            else:
                key = "severe_vs_pdr"
            heatmap = stage2_gradcams.get(key)

        if heatmap is None and stage2_gradcams:
            heatmap = next(iter(stage2_gradcams.values()))
            
        if heatmap is None:
            h, w, _ = img_bgr.shape
            heatmap = np.zeros((h, w, 3), dtype=np.uint8)

    result["gradcam_heatmap"] = heatmap
    result["probability"] = result.get("stage1_prob", 0.0)
    result["prediction"] = result.get("stage1_prediction", 0)
    result["label"] = result.get("stage_label")

    return result


if __name__=="__main__":
    img = cv2.imread(str(BASE_DIR / "testImg" / "1568_right.jpeg"))
    if img is not None:
        output = predict_fundus(img)
        print(output)