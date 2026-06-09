import json

import torch
from deploystage1 import EfficientNetCBAM

class EfficientNetCAM(EfficientNetCBAM):
    def forward(self, x):
        x = self.features(x)
        x = self.cbam(x)
        feature_map = x
        x = self.avgpool(x)
        x = torch.flatten(x, 1)
        x = self.classifier(x)
        return x, feature_map


model = EfficientNetCAM(num_classes=1)

model.load_state_dict(
    torch.load("stage1.pth", map_location="cpu")
)
model.ir_version = 9 
model.eval()

classifier_weight = model.classifier[1].weight.detach().cpu().numpy()[0].tolist()
classifier_bias = float(model.classifier[1].bias.detach().cpu().numpy()[0])

with open("cam_weights.json", "w", encoding="utf-8") as file:
    json.dump(
        {
            "classifier_weight": classifier_weight,
            "classifier_bias": classifier_bias,
        },
        file,
    )

dummy = torch.randn(1, 3, 512, 512)

torch.onnx.export(
    model,
    dummy,
    "dr_model.onnx",
    opset_version=13,
    dynamo=False,   # important
    input_names=["input"],
    output_names=["output", "feature_map"]
)

print("Export done")

