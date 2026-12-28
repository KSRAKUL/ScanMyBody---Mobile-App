"""Turns a raw Grad-CAM map into an overlay image and a position description."""

import base64

import cv2
import numpy as np

MAX_OVERLAY_SIZE = 512

# Blue -> cyan -> green -> yellow -> red. The app legend uses the same colours.
_STOPS = [0.0, 0.25, 0.5, 0.75, 1.0]
_RED = [0, 0, 0, 1, 1]
_GREEN = [0, 1, 1, 1, 0]
_BLUE = [1, 1, 0, 0, 0]


def render_overlay(image: np.ndarray, cam: np.ndarray) -> str:
    """Blends the map over the BGR scan and returns a base64-encoded PNG."""
    scale = min(1.0, MAX_OVERLAY_SIZE / max(image.shape[:2]))
    if scale < 1.0:
        image = cv2.resize(image, None, fx=scale, fy=scale, interpolation=cv2.INTER_AREA)
    height, width = image.shape[:2]
    cam = np.clip(cv2.resize(cam, (width, height), interpolation=cv2.INTER_CUBIC), 0, 1)

    colours = np.stack([np.interp(cam, _STOPS, c) for c in (_BLUE, _GREEN, _RED)], axis=2)
    # Strong attention is more opaque, so the rest of the scan stays readable.
    alpha = (0.55 * cam)[..., None]
    blended = image / 255.0 * (1 - alpha) + colours * alpha
    _, buffer = cv2.imencode(".png", (blended * 255).astype(np.uint8))
    return base64.b64encode(buffer).decode("ascii")


def describe_location(cam: np.ndarray) -> str:
    """
    Describes where in the *image* the attention is concentrated.

    Lobes and hemispheres are deliberately not named: the scan plane (axial,
    sagittal or coronal) is unknown, so an anatomical claim would be a guess.
    """
    hot = np.where(cam >= 0.5, cam, 0)
    total = hot.sum()
    if total == 0:
        return "No focused area of attention"
    height, width = cam.shape
    rows, cols = np.indices(cam.shape)
    y = (hot * (rows + 0.5)).sum() / total / height
    x = (hot * (cols + 0.5)).sum() / total / width

    vertical = "upper" if y < 0.4 else "lower" if y > 0.6 else ""
    horizontal = "left" if x < 0.4 else "right" if x > 0.6 else ""
    area = "-".join(part for part in (vertical, horizontal) if part) or "central"
    return f"Model attention is focused on the {area} area of the image"
