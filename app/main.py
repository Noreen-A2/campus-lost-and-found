import importlib
import logging
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from app.config import get_settings
from app.database import init_db
from app.routes import api, health, pages

APP_DIR = Path(__file__).resolve().parent

logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    init_db()
    yield


def create_app() -> FastAPI:
    settings = get_settings()
    app = FastAPI(
        title="Campus Lost and Found",
        version="1.0.0",
        lifespan=lifespan,
    )

    static_dir = APP_DIR / "static"
    if static_dir.is_dir():
        app.mount("/static", StaticFiles(directory=str(static_dir)), name="static")

    app.include_router(health.router)
    app.include_router(pages.router)

    if settings.mcp_enabled:
        app.include_router(api.router)

        agent_module = "app.routes.agent"  # Implemented by Maryam in #37
        try:
            agent = importlib.import_module(agent_module)
        except ModuleNotFoundError as exc:
            # Tolerate only the agent module itself being absent; a missing
            # dependency inside agent.py (or any other import error) still raises.
            if exc.name != agent_module:
                raise
            logger.warning(
                "MCP_ENABLED=true but %s is not available yet; starting without /assistant",
                agent_module,
            )
        else:
            app.include_router(agent.router)

    return app


app = create_app()
