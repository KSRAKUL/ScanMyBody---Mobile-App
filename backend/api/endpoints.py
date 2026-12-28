import logging

from fastapi import APIRouter, File, HTTPException, UploadFile

from backend.core.config import settings
from backend.services.gradcam import render_overlay, describe_location
from backend.services.inference import NO_TUMOR, classifier
from backend.services.preprocessing import decode_image
from backend.services.report import build_explanation
from backend.services.validator import validate_mri

logger = logging.getLogger(__name__)
router = APIRouter()


# A plain "def" endpoint: FastAPI runs it in a worker thread, so the CPU-bound
# inference does not block other requests.
@router.post("/analyze")
def analyze_mri(file: UploadFile = File(...)):
    limit = settings.max_upload_mb * 1024 * 1024
    contents = file.file.read(limit + 1)
    if len(contents) > limit:
        raise HTTPException(413, f"Image is larger than {settings.max_upload_mb} MB.")

    image = decode_image(contents)
    if image is None:
        raise HTTPException(400, "Unable to read image. Please upload a JPG or PNG file.")

    error = validate_mri(image)
    if error:
        raise HTTPException(400, error)

    try:
        prediction = classifier.predict(image)
        has_tumor = prediction.label != NO_TUMOR
        location = describe_location(prediction.cam) if has_tumor else None
        return {
            "status": "success",
            "classification": {
                "type": prediction.label,
                "confidence": prediction.confidence,
                "risk": prediction.risk,
                "class_index": prediction.index,
                "probabilities": prediction.probabilities,
            },
            "xai": {"explanation": build_explanation(prediction, location)},
            "gradcam": {
                "available": has_tumor,
                "heatmap_base64": render_overlay(image, prediction.cam) if has_tumor else None,
                "tumor_location": location,
            },
        }
    except Exception:
        logger.exception("Analysis failed")
        raise HTTPException(500, "Analysis failed. Please try again.")


@router.get("/health")
def health():
    return {"status": "ok", "model_loaded": classifier.is_loaded}
