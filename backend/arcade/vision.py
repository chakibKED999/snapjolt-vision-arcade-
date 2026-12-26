"""Run two pretrained MediaPipe tasks in memory; do not persist camera frames."""

from __future__ import annotations

import base64
import binascii
import hashlib
import threading
from io import BytesIO
from pathlib import Path
from typing import Any

import mediapipe as mp
import numpy as np
from mediapipe.tasks.python import BaseOptions, vision
from PIL import Image, ImageOps, UnidentifiedImageError

from .games import OBJECTS, Problem

MODELS = Path(__file__).resolve().parents[1] / "models"
FILES = {
    "gesture_recognizer.task": "97952348cf6a6a4915c2ea1496b4b37ebabc50cbbf80571435643c455f2b0482",
    "efficientdet_lite2.tflite": "ad2abbf2b4e10585e15176fd7b5ef03c28dda959ae26fc142549fdd1814db91d",
}
LABELS = {
    "Closed_Fist": "rock",
    "Open_Palm": "paper",
    "Victory": "scissors",
    "Thumb_Up": "up",
    "Pointing_Up": "point",
    "Thumb_Down": "down",
    "ILoveYou": "love",
}


def decode_frame(encoded: str) -> mp.Image:
    try:
        raw = base64.b64decode(encoded, validate=True)
        with Image.open(BytesIO(raw), formats=["JPEG"]) as image:
            if image.width * image.height > 2_000_000 or min(image.size) < 96:
                raise Problem("image_size", 422)
            image = ImageOps.exif_transpose(image).convert("RGB")
            image.thumbnail((960, 960))
            return mp.Image(image_format=mp.ImageFormat.SRGB, data=np.asarray(image).copy())
    except (
        binascii.Error,
        UnidentifiedImageError,
        OSError,
        ValueError,
        Image.DecompressionBombError,
        SyntaxError,
        OverflowError,
    ) as exc:
        raise Problem("bad_image", 422) from exc


def model(name: str) -> BaseOptions:
    path = MODELS / name
    if hashlib.sha256(path.read_bytes()).hexdigest() != FILES[name]:
        raise RuntimeError(f"Unexpected model contents: {name}")
    return BaseOptions(model_asset_path=str(path))


class Vision:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.hands = vision.GestureRecognizer.create_from_options(
            vision.GestureRecognizerOptions(
                base_options=model("gesture_recognizer.task"),
                num_hands=2,
                min_hand_detection_confidence=0.5,
                min_hand_presence_confidence=0.5,
            )
        )
        self.objects = vision.ObjectDetector.create_from_options(
            vision.ObjectDetectorOptions(
                base_options=model("efficientdet_lite2.tflite"),
                max_results=20,
                score_threshold=0.35,
            )
        )

    def close(self) -> None:
        self.objects.close()
        self.hands.close()

    def classify(self, jpeg: str, target: str | None) -> dict[str, Any]:
        if not self.lock.acquire(timeout=4):
            raise Problem("busy", 503)
        try:
            image = decode_frame(jpeg)
            label, score = self._object(image, target) if target else self._hand(image)
            return {"target": target, "label": label, "confidence": round(score, 3)}
        finally:
            self.lock.release()

    def _hand(self, image: mp.Image) -> tuple[str | None, float]:
        result = self.hands.recognize(image)
        choices = [
            (x[0].category_name, float(x[0].score))
            for x in result.gestures
            if x and x[0].category_name in LABELS and x[0].score >= 0.53
        ]
        if len(choices) != 1:
            return None, 0.0
        name, score = choices[0]
        return LABELS[name], score

    def _object(self, image: mp.Image, target: str) -> tuple[str | None, float]:
        result = self.objects.detect(image)
        valid = [
            (cat.category_name, float(cat.score))
            for det in result.detections
            for cat in det.categories
            if cat.category_name in OBJECTS
        ]
        # A cup may be next to a laptop. Validate the selected tile first.
        return max(valid, key=lambda x: (x[0] == target, x[1]), default=(None, 0.0))
