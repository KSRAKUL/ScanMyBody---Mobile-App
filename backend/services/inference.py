"""EfficientNet-B0 classifier with an integrated Grad-CAM pass."""

import logging
from dataclasses import dataclass

import numpy as np
import torch
from torch import nn
from torchvision import models

from backend.core.config import settings
from backend.services.preprocessing import to_input_tensor

logger = logging.getLogger(__name__)

NO_TUMOR = "notumor"
RISK_BY_CLASS = {"glioma": "High", "meningioma": "High", "pituitary": "Medium", NO_TUMOR: "Low"}


@dataclass
class Prediction:
    label: str
    index: int
    confidence: float
    risk: str
    probabilities: dict[str, float]
    cam: np.ndarray  # Low-resolution Grad-CAM map, scaled to 0..1


class Classifier:
    def __init__(self):
        self.device = torch.device("cuda" if torch.cuda.is_available() else "cpu")
        self.classes: list[str] = []
        self.model: nn.Module | None = None

    @property
    def is_loaded(self) -> bool:
        return self.model is not None

    def load(self) -> None:
        if self.is_loaded:
            return
        classes = settings.classes_path.read_text().split()
        model = models.efficientnet_b0(weights=None)
        model.classifier = nn.Sequential(
            nn.Dropout(0.3),
            nn.Linear(model.classifier[1].in_features, len(classes)),
        )
        state = torch.load(settings.classifier_path, map_location=self.device, weights_only=True)
        model.load_state_dict(state)
        model.requires_grad_(False)
        self.classes = classes
        self.model = model.to(self.device).eval()
        logger.info("Model loaded on %s with classes %s", self.device, classes)

    def predict(self, image: np.ndarray) -> Prediction:
        """Classifies a BGR image and computes Grad-CAM for the predicted class."""
        self.load()
        tensor = to_input_tensor(image).to(self.device)

        with torch.enable_grad():
            features = self.model.features(tensor).requires_grad_()
            logits = self.model.classifier(torch.flatten(self.model.avgpool(features), 1))
            index = int(logits.argmax(1))
            gradients = torch.autograd.grad(logits[0, index], features)[0]

        probabilities = torch.softmax(logits.detach(), dim=1)[0].tolist()
        label = self.classes[index]
        return Prediction(
            label=label,
            index=index,
            confidence=probabilities[index],
            risk=RISK_BY_CLASS.get(label, "Medium"),
            probabilities=dict(zip(self.classes, probabilities)),
            cam=self._grad_cam(features.detach(), gradients),
        )

    @staticmethod
    def _grad_cam(features: torch.Tensor, gradients: torch.Tensor) -> np.ndarray:
        weights = gradients.mean(dim=(2, 3), keepdim=True)
        cam = torch.relu((weights * features).sum(dim=1))[0]
        return (cam / cam.max().clamp(min=1e-8)).cpu().numpy()


classifier = Classifier()
