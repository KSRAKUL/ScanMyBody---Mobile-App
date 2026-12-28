"""
Rejects images that do not look like a brain MRI before they reach the model.

The checks look for a grayscale picture with one large, rounded, bright shape on
a dark background. Thresholds were set on the training split of the dataset;
backend/training/evaluate.py measures the rejection rate. This is a sanity filter, not a guarantee:
other grayscale scans with a similar shape can pass.
"""

import cv2
import numpy as np

MIN_SIDE = 100
MAX_SIDE = 6000

NOT_MRI = "This does not look like a brain MRI. Please upload an MRI scan."


def validate_mri(image: np.ndarray) -> str | None:
    """Returns a user-facing error message, or None when the image is acceptable."""
    height, width = image.shape[:2]
    if min(height, width) < MIN_SIDE:
        return "Image too small. Please upload a higher resolution scan."
    if max(height, width) > MAX_SIDE:
        return "Image too large. Please reduce the image dimensions."

    channels = image.astype(np.float32)
    blue, green, red = channels[..., 0], channels[..., 1], channels[..., 2]
    if max(np.abs(red - green).mean(), np.abs(green - blue).mean()) > 8:
        return NOT_MRI

    gray = cv2.cvtColor(image, cv2.COLOR_BGR2GRAY)
    gray = cv2.resize(gray, (200, 200), interpolation=cv2.INTER_AREA)

    if gray.std() < 18:
        return "Image has too little contrast. Please upload a clear MRI scan."
    if gray[50:150, 50:150].mean() < 25:
        return "Image too dark. Please upload a clear MRI scan."

    corners = [gray[:15, :15], gray[:15, -15:], gray[-15:, :15], gray[-15:, -15:]]
    second_darkest_corner = sorted(c.mean() for c in corners)[1]
    border = np.concatenate([gray[:8].ravel(), gray[-8:].ravel(), gray[:, :8].ravel(), gray[:, -8:].ravel()])
    if second_darkest_corner > 50 or (border > 40).mean() > 0.5:
        return NOT_MRI

    return None if _has_head_shape(gray) else NOT_MRI


def _has_head_shape(gray: np.ndarray) -> bool:
    mask = (cv2.GaussianBlur(gray, (5, 5), 0) > 25).astype(np.uint8)
    mask = cv2.morphologyEx(mask, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8))
    contours, _ = cv2.findContours(mask, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    if not contours:
        return False
    contour = max(contours, key=cv2.contourArea)
    hull = cv2.convexHull(contour)
    hull_area = cv2.contourArea(hull)
    if hull_area < 0.2 * gray.size:
        return False
    solidity = cv2.contourArea(contour) / hull_area
    roundness = 4 * np.pi * hull_area / cv2.arcLength(hull, True) ** 2
    return solidity > 0.75 and roundness > 0.76
