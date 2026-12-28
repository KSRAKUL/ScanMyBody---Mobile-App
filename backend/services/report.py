"""Plain-language summary of a prediction."""

from backend.services.inference import NO_TUMOR, Prediction

DISPLAY_NAMES = {
    "glioma": "glioma",
    "meningioma": "meningioma",
    "pituitary": "pituitary tumor",
}


def build_explanation(prediction: Prediction, location: str | None) -> str:
    confidence = f"{prediction.confidence * 100:.1f}%"
    if prediction.label == NO_TUMOR:
        return f"The model found no sign of a tumor in this scan ({confidence} confidence)."
    name = DISPLAY_NAMES.get(prediction.label, prediction.label)
    return f"The scan was classified as {name} with {confidence} confidence. {location}."
