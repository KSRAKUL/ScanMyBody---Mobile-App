"""Application settings. Every value can be overridden by an environment variable."""

from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

MODEL_DIR = Path(__file__).resolve().parent.parent / "models"


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="SMB_")

    project_name: str = "ScanMyBody API"
    version: str = "1.1.0"
    api_prefix: str = "/api/v1"

    classifier_path: Path = MODEL_DIR / "classifier_real.pth"
    classes_path: Path = MODEL_DIR / "classes.txt"

    max_upload_mb: int = 15


settings = Settings()
