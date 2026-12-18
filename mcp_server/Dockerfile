FROM python:3.12-slim

WORKDIR /app

RUN useradd --create-home --uid 10001 mcpuser

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

COPY server.py auth.py ./

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1

USER mcpuser

EXPOSE 8001

CMD ["python", "server.py"]