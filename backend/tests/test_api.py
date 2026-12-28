import base64
from pathlib import Path

import cv2
import numpy as np
import pytest
from fastapi.testclient import TestClient

from backend.main import app
from backend.services.gradcam import describe_location

SAMPLES = Path(__file__).resolve().parents[2] / "samples"


@pytest.fixture(scope="module")
def client():
    with TestClient(app) as test_client:
        yield test_client


def post(client, data: bytes):
    return client.post("/api/v1/analyze", files={"file": ("scan.png", data, "image/png")})


def png(image: np.ndarray) -> bytes:
    return cv2.imencode(".png", image)[1].tobytes()


def test_health(client):
    assert client.get("/").json()["status"] == "online"
    assert client.get("/api/v1/health").json() == {"status": "ok", "model_loaded": True}


@pytest.mark.parametrize("name, label, risk", [
    ("glioma", "glioma", "High"),
    ("meningioma", "meningioma", "High"),
    ("pituitary", "pituitary", "Medium"),
])
def test_tumor_samples(client, name, label, risk):
    response = post(client, (SAMPLES / f"{name}.jpg").read_bytes())
    assert response.status_code == 200
    body = response.json()
    result = body["classification"]
    assert (result["type"], result["risk"]) == (label, risk)
    assert result["confidence"] == max(result["probabilities"].values())
    assert sum(result["probabilities"].values()) == pytest.approx(1, abs=1e-4)
    assert body["gradcam"]["available"]
    heatmap = base64.b64decode(body["gradcam"]["heatmap_base64"])
    assert cv2.imdecode(np.frombuffer(heatmap, np.uint8), cv2.IMREAD_COLOR) is not None


def test_healthy_sample_has_no_heatmap(client):
    body = post(client, (SAMPLES / "no_tumor.jpg").read_bytes()).json()
    assert body["classification"]["type"] == "notumor"
    assert body["classification"]["risk"] == "Low"
    assert body["gradcam"] == {"available": False, "heatmap_base64": None, "tumor_location": None}


def test_same_scan_gives_same_answer(client):
    data = (SAMPLES / "glioma.jpg").read_bytes()
    assert post(client, data).json() == post(client, data).json()


@pytest.mark.parametrize("convert", [
    lambda im: cv2.cvtColor(im, cv2.COLOR_BGR2GRAY),
    lambda im: cv2.cvtColor(im, cv2.COLOR_BGR2BGRA),
    lambda im: cv2.cvtColor(im, cv2.COLOR_BGR2GRAY).astype(np.uint16) * 257,
], ids=["grayscale", "alpha", "16-bit"])
def test_other_png_formats(client, convert):
    image = cv2.imread(str(SAMPLES / "meningioma.jpg"))
    response = post(client, png(convert(image)))
    assert response.status_code == 200
    assert response.json()["classification"]["type"] == "meningioma"


@pytest.mark.parametrize("data", [
    b"",
    b"not an image",
    png(np.zeros((50, 50, 3), np.uint8)),
    png(np.zeros((300, 300, 3), np.uint8)),
    png(np.full((300, 300, 3), 255, np.uint8)),
    png(np.random.default_rng(0).integers(0, 255, (300, 300, 3), np.uint8)),
], ids=["empty", "garbage", "tiny", "black", "white", "colour-noise"])
def test_invalid_images_are_rejected(client, data):
    response = post(client, data)
    assert response.status_code == 400
    assert response.json()["detail"]


def test_oversized_upload_is_rejected(client):
    assert post(client, b"0" * (15 * 1024 * 1024 + 1)).status_code == 413


@pytest.mark.parametrize("row, col, area", [(0, 0, "upper-left"), (3, 3, "central"), (6, 3, "lower"), (3, 6, "right")])
def test_location_text(row, col, area):
    cam = np.zeros((7, 7), np.float32)
    cam[row, col] = 1
    assert f"the {area} area" in describe_location(cam)
