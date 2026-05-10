# ─────────────────────────────────────────────────────────────
#  Verifixia AI Backend - Cloud Run Optimised Dockerfile
# ─────────────────────────────────────────────────────────────

FROM python:3.12-slim

ENV PYTHONDONTWRITEBYTECODE=1
ENV PYTHONUNBUFFERED=1

# Install system deps needed at runtime (OpenCV, etc.)
RUN apt-get update && apt-get install -y --no-install-recommends \
    gcc g++ libffi-dev libgl1 libglib2.0-0 \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Copy and install requirements
COPY requirements.txt ./
RUN pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir -r requirements.txt \
    && pip install --no-cache-dir \
       --index-url https://download.pytorch.org/whl/cpu \
       torch torchvision \
    && pip install --no-cache-dir gunicorn

# Copy backend source code
COPY . /app/

# Ensure necessary dirs exist
RUN mkdir -p uploads models

# Cloud Run injects PORT (default 8080)
ENV PORT=8080

# Use gunicorn for production
CMD exec gunicorn \
    --bind "0.0.0.0:${PORT}" \
    --workers 1 \
    --threads 4 \
    --timeout 300 \
    --preload \
    app:app
