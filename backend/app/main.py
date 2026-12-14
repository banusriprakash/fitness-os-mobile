"""FastAPI application entrypoint with CORS enabled for local mobile clients."""

from __future__ import annotations

from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.api.v1 import analytics, bootstrap, foods, nutrition, workouts
from app.db import init_db


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    yield


def create_app() -> FastAPI:
    app = FastAPI(
        title="Continuous Fitness OS API",
        version="1.0.0",
        description="Production FastAPI backend for Continuous Fitness OS",
        lifespan=lifespan,
    )
    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    app.include_router(bootstrap.router)
    app.include_router(foods.router)
    app.include_router(nutrition.router)
    app.include_router(workouts.router)
    app.include_router(analytics.router)

    @app.get("/")
    def root() -> dict[str, str]:
        return {
            "service": "Continuous Fitness OS API",
            "docs": "/docs",
            "health": "/health",
        }

    @app.get("/health")
    def health() -> dict[str, str]:
        return {"status": "ok"}

    return app


app = create_app()
