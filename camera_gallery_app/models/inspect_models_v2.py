import torch
import os
import sys
import torch.nn as nn
import torch.nn.functional as F
import timm

IMG_SIZE = 512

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
    def __init__(self, num_classes, dropout_prob=0.5, efficientnet_model_name='efficientnet_b3', swin_model_name='swin_tiny_patch4_window7_224', is_ordinal=False):
        super().__init__()
        self.is_ordinal = is_ordinal
        self.num_classes = num_classes
        self.efficientnet_backbone = timm.create_model(
            efficientnet_model_name,
            pretrained=False,
            features_only=True,
            out_indices=(2, 3, 4)
        )
        last_feature_channels = 136 # Channels of efficientnet_b3 features[-1] (or dynamic)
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
    
    


# Inject classes into __main__ so unpickler can find them
import __main__
__main__.ECA = ECA
__main__.HybridEfficientNetSwin = HybridEfficientNetSwin

models_dir = r"c:\Users\LENOVO\Desktop\mystudy\NayanAPP\deploy\multiclass"

def inspect_checkpoint(filename):
    path = os.path.join(models_dir, filename)
    print(f"\n========================================\nInspecting: {filename}")
    if not os.path.exists(path):
        print(f"File {path} does not exist!")
        return
    try:
        # Load state dict with weights_only=False since it's a safe local file
        state_dict = torch.load(path, map_location="cpu", weights_only=False)
        print(f"Successfully loaded with weights_only=False. Type of object: {type(state_dict)}")
        if isinstance(state_dict, dict):
            print(f"Number of keys: {len(state_dict)}")
        else:
            print(f"Loaded object is not a dict. It is {type(state_dict)}")
            if hasattr(state_dict, "state_dict"):
                print("It has state_dict! Let's check its keys:")
                sd = state_dict.state_dict()
                keys = list(sd.keys())
                print(f"Number of keys: {len(keys)}")
                print("First 5 keys:")
                for k in keys[:5]:
                    print(f"  {k}: {sd[k].shape if hasattr(sd[k], 'shape') else type(sd[k])}")
                print("Classifier keys:")
                for k in keys:
                    if "classifier" in k or "intermediate" in k:
                        print(f"  {k}: {sd[k].shape if hasattr(sd[k], 'shape') else type(sd[k])}")
    except Exception as e:
        print(f"Error loading {filename}: {e}")

if __name__ == "__main__":
    inspect_checkpoint("final_dr_hybrid_model.pth")
