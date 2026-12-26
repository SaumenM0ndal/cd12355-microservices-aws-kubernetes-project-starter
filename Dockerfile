FROM python:3.12-slim-bookworm
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1
WORKDIR /srv
COPY analytics/requirements.txt .
# Install dependencies before copying source so edits can reuse this layer.
RUN python -m pip install --no-cache-dir -r requirements.txt
COPY analytics/*.py ./
USER 10001:10001
EXPOSE 5153
# Each worker starts a scheduler, so threads share a single worker.
CMD ["gunicorn", "--workers", "1", "--threads", "4", "--bind", "0.0.0.0:5153", "--access-logfile", "-", "--error-logfile", "-", "app:app"]
