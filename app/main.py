import logging
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from app.config import get_settings
from app.database import init_db
from app.routes import health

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

    if settings.mcp_enabled:
        try:
            from app.routes import agent  # Implemented by Maryam in #37
        except ImportError:
            logger.warning(
                "MCP_ENABLED=true but app/routes/agent.py is not available yet; "
                "starting without /assistant"
            )
        else:
            app.include_router(agent.router)

    return app


app = create_app()
