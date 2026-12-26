# Build from backend/ on Linux x86_64. The service receives ADC at runtime.
FROM python:3.13-slim-bookworm
ENV PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1 \
    MPLCONFIGDIR=/tmp/mpl XDG_CACHE_HOME=/tmp/cache PORT=8080
RUN apt-get update && apt-get install -y --no-install-recommends \
        libgl1 libglib2.0-0 libportaudio2 libxext6 libxrender1 libsm6 libxcb1 libgomp1 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --uid 10001 --create-home arcade
WORKDIR /srv
COPY requirements.txt ./
RUN python -m pip install --no-cache-dir --only-binary=:all: -r requirements.txt && python -m pip check
COPY arcade/*.py ./arcade/
COPY arcade/static/action.js arcade/static/style.css ./arcade/static/
COPY models/gesture_recognizer.task models/efficientdet_lite2.tflite ./models/
USER arcade
# Fail the build if a shared library, wheel, model or checksum is incompatible.
RUN python -c "from arcade.vision import Vision; Vision().close()"
EXPOSE 8080
CMD ["sh", "-c", "exec python -m uvicorn arcade.api:app --host 0.0.0.0 --port \"${PORT:-8080}\" --workers 1 --no-access-log"]
