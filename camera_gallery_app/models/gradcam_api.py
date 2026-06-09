from __future__ import annotations

import base64
import tempfile
from pathlib import Path

import cv2
import uvicorn
import numpy as np
from fastapi import FastAPI, File, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware

from deploy_cascade import predict_with_gradcam

app = FastAPI(title="DR Detection API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
def root():
    return {"status": "running"}


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/predict")
async def predict(image: UploadFile = File(...)):
    temp_path = None
    try:
        suffix = Path(image.filename or "img.jpg").suffix

        with tempfile.NamedTemporaryFile(delete=False, suffix=suffix) as tmp:
            tmp.write(await image.read())
            temp_path = tmp.name

        result = predict_with_gradcam(temp_path)

        if "error" in result:
            raise HTTPException(status_code=400, detail=result["error"])

        heatmap = result.get("gradcam_heatmap")
        
        with open(temp_path, "rb") as f:
            file_bytes = np.frombuffer(f.read(), np.uint8)
            original = cv2.imdecode(file_bytes, cv2.IMREAD_COLOR)

        if heatmap is None or original is None:
            raise HTTPException(status_code=500, detail="Processing failed due to missing image matrices")

        original = cv2.resize(original, (heatmap.shape[1], heatmap.shape[0]))
        overlay = cv2.addWeighted(original, 0.6, heatmap, 0.4, 0)

        _, hm_buf = cv2.imencode(".png", heatmap)
        _, ov_buf = cv2.imencode(".png", overlay)

        response = {
            "prediction": result["prediction"],
            "label": result["label"],
            "probability": result["probability"],

            "stage_label": result.get("stage_label"),
            "stage_prediction": result.get("stage_prediction"),
            "stage_probs": result.get("stage_probs"),

            "heatmap": base64.b64encode(hm_buf).decode(),
            "overlay": base64.b64encode(ov_buf).decode(),
        }

        return response

    except HTTPException:
        raise
    except Exception as e:
        import traceback
        print("\n" + "="*50)
        print("API UNEXPECTED CRASH:")
        traceback.print_exc()
        print("="*50 + "\n")
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        if temp_path:
            Path(temp_path).unlink(missing_ok=True)


if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)