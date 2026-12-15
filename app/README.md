# app/ — FastAPI application

**Owner:** Hana (Application Development) · **Milestone:** M2

## Scope
FastAPI + Jinja2 + boto3 web app: report form, search, S3 photo upload and serving, mark-as-claimed, health checks.

## Planned layout (to be created by the owner)
```
app/
├── src/campus_lf/       # Python package (main.py, config.py, db.py, storage.py, routes/, models.py)
├── templates/           # Jinja2 templates
├── static/              # CSS
├── requirements.txt     # Pinned dependencies
└── tests/               # Unit tests (pytest)
```

## Must follow
- Configuration only from environment variables (see `docs/integration/shared-configuration.md`).
- Routes and data contract from `docs/integration/shared-configuration.md` sections 5 and 6.
- Validate uploads by content (magic bytes) and size (≤ 5 MB) on the server.
- Use the default boto3 credential chain (LabRole on EC2). Never accept or store access keys.
- Store edit codes hashed.
