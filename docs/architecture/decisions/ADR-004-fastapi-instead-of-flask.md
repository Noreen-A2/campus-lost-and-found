# ADR-004: Use FastAPI instead of Flask

- **Status:** Accepted
- **Date:** 2026-12-15
- **Author:** Noreen (Solution Architect)

## Context
The Milestone A proposal names FastAPI in the deployment approach ("FastAPI app (Jinja2, boto3)") but lists "Build the Flask app" in the Application Development responsibility. The team needs one framework.

## Decision
Use **FastAPI** with **Jinja2** templates, served by **Uvicorn**, for the application container.

## Rationale
- Matches the deployment design already described in the proposal (container port 8000, Jinja2, boto3).
- Built-in request validation (Pydantic) and multipart upload handling support the JPEG/PNG and 5 MB checks.
- Automatic OpenAPI docs help integration and testing.
- Lightweight enough for a t3.micro with a single Uvicorn worker.

## Consequences
- The Application Development task is "Build the FastAPI app".
- Dependencies include `fastapi`, `uvicorn`, `jinja2`, `python-multipart`, `sqlalchemy`, `boto3`, and a PostgreSQL driver (e.g. `psycopg`).
- The Full Project Plan (December 2026) adopts this as a mandatory ground rule; every final report must use FastAPI.
- The technical report should note this correction to the proposal.
