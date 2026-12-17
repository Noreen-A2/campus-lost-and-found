import time
from typing import Generator

from sqlalchemy import create_engine, text
from sqlalchemy.orm import DeclarativeBase, Session, sessionmaker

from app.config import get_settings

settings = get_settings()

engine = create_engine(
    settings.database_url,
    pool_pre_ping=True,
)

SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


class Base(DeclarativeBase):
    pass


def get_db() -> Generator[Session, None, None]:
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()


def init_db(retries: int = 30, delay_seconds: float = 2.0) -> None:
    """Create tables, retrying for about a minute while PostgreSQL starts up."""
    import app.models  # noqa: F401 - registers ORM models on Base

    last_exc: Exception | None = None
    for attempt in range(retries):
        try:
            with engine.connect() as conn:
                conn.execute(text("SELECT 1"))
            Base.metadata.create_all(bind=engine)
            return
        except Exception as exc:
            last_exc = exc
            if attempt < retries - 1:
                time.sleep(delay_seconds)
    if last_exc is not None:
        raise last_exc
