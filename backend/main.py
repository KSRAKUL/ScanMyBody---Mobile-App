"""FastAPI entry point. Run with: uvicorn backend.main:app --port 8000"""

import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from backend.api.endpoints import router
from backend.core.config import settings
from backend.services.inference import classifier

logging.basicConfig(level=logging.INFO, format="%(levelname)s %(name)s: %(message)s")


@asynccontextmanager
async def lifespan(_: FastAPI):
    # Fail at startup if the weights are missing or corrupt. The API must never
    # answer with a made-up diagnosis.
    classifier.load()
    yield


app = FastAPI(
    title=settings.project_name,
    description="Brain tumor classification from MRI scans, with Grad-CAM explanations.",
    version=settings.version,
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)

app.include_router(router, prefix=settings.api_prefix)


@app.get("/")
def root():
    return {"status": "online", "service": settings.project_name, "version": settings.version}
