"""Image decoding and the transform used at inference time."""

import cv2
import numpy as np
import torch
from PIL import Image
from torchvision import transforms

INPUT_SIZE = 224

# Must stay identical to the validation transform in backend/training/train.py.
_transform = transforms.Compose([
    transforms.Resize((INPUT_SIZE, INPUT_SIZE)),
    transforms.ToTensor(),
    transforms.Normalize([0.485, 0.456, 0.406], [0.229, 0.224, 0.225]),
])


def decode_image(data: bytes) -> np.ndarray | None:
    """Decodes to 8-bit BGR, whatever the source (grayscale, alpha, 16-bit)."""
    if not data:
        return None
    try:
        return cv2.imdecode(np.frombuffer(data, np.uint8), cv2.IMREAD_COLOR)
    except cv2.error:
        return None


def to_input_tensor(image: np.ndarray) -> torch.Tensor:
    rgb = cv2.cvtColor(image, cv2.COLOR_BGR2RGB)
    return _transform(Image.fromarray(rgb)).unsqueeze(0)
