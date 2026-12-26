"""FastAPI entry point. Never accept a user ID, prediction or score from Flutter."""

from __future__ import annotations

import os
import threading
import time
from collections import defaultdict, deque
from contextlib import asynccontextmanager
from typing import Annotated, Literal
from uuid import UUID

import firebase_admin
from fastapi import Depends, FastAPI, Header, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from firebase_admin import auth, exceptions, firestore
from google.api_core.exceptions import GoogleAPICallError
from google.auth.credentials import AnonymousCredentials
from pydantic import BaseModel, ConfigDict, Field, field_validator

from . import policy
from .games import Problem, State, catalogue
from .repository import Arcade, utcnow
from .vision import Vision


class Payload(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class Profile(Payload):
    first: str = Field(min_length=1, max_length=35)
    last: str = Field(min_length=1, max_length=35)
    avatar: Literal["duel", "echo", "bingo"] = "duel"

    @field_validator("first", "last")
    @classmethod
    def names(cls, value: str) -> str:
        if not value.isprintable() or not any(c.isalpha() for c in value):
            raise ValueError("Invalid name")
        return " ".join(value.split())


class Start(Payload):
    id: UUID
    game: Literal["duel", "echo", "bingo"]
    room: Literal["desk", "home", "kitchen"] = "desk"


class Turn(Payload):
    id: UUID


class Photo(Turn):
    version: int = Field(ge=0, le=15)
    jpeg: str = Field(min_length=50, max_length=1_500_000)
    target: str | None = Field(default=None, max_length=24)


class Throttle:
    """Per-worker burst protection, in addition to deployment-level limits."""

    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.calls: dict[str, deque[float]] = defaultdict(deque)

    def check(self, key: str, limit: int) -> None:
        with self.lock:
            now = time.monotonic()
            if len(self.calls) > 4000:
                self.calls = defaultdict(
                    deque, {k: v for k, v in self.calls.items() if v and v[-1] > now - 60}
                )
            window = self.calls[key]
            while window and window[0] <= now - 60:
                window.popleft()
            if len(window) >= limit:
                raise Problem("slow_down", 429)
            window.append(now)


def configure_firebase():
    project = os.environ["SNAPJOLT_PROJECT"]
    emulated = ("FIREBASE_AUTH_EMULATOR_HOST", "FIRESTORE_EMULATOR_HOST")
    local = os.getenv("SNAPJOLT_LOCAL") == "1"
    if local:
        if project != "demo-snapjolt" or any(
            not os.getenv(key, "").startswith("127.0.0.1:") for key in emulated
        ):
            raise RuntimeError("Local mode needs the SnapJolt loopback emulators.")
    elif project.startswith("demo-") or any(os.getenv(k) for k in emulated):
        raise RuntimeError("Production refuses emulator connections.")
    return firebase_admin.initialize_app(
        AnonymousCredentials() if local else None, {"projectId": project, "httpTimeout": 10}
    )


@asynccontextmanager
async def lifespan(app: FastAPI):
    policy.settings()
    fb = configure_firebase()
    app.state.db = firestore.client(app=fb)
    app.state.model = Vision()
    app.state.throttle = Throttle()
    try:
        yield
    finally:
        app.state.model.close()
        app.state.db.close()
        firebase_admin.delete_app(fb)


app = FastAPI(
    title="SnapJolt",
    version="1.0.0",
    lifespan=lifespan,
    docs_url=None,
    redoc_url=None,
    openapi_url=None,
)
app.include_router(policy.router)
if os.getenv("SNAPJOLT_LOCAL") == "1":
    app.add_middleware(
        CORSMiddleware,
        allow_origin_regex=r"http://(localhost|127\.0\.0\.1):\d+",
        allow_methods=["GET", "PUT", "POST", "DELETE"],
        allow_headers=["Authorization", "Content-Type"],
    )


@app.middleware("http")
async def envelope(request: Request, call_next):
    if request.method in ("POST", "PUT"):
        size = request.headers.get("content-length", "")
        if not size.isdecimal() or len(size) > 8 or int(size) > 1_550_000:
            return JSONResponse({"error": "image_size"}, status_code=413)
        if (
            int(size)
            and request.headers.get("content-type", "").split(";")[0] != "application/json"
        ):
            return JSONResponse({"error": "invalid_request"}, status_code=415)
    response = await call_next(request)
    response.headers["Cache-Control"] = "no-store"
    response.headers["X-Content-Type-Options"] = "nosniff"
    # Web-restricted Firebase keys can require the site's HTTPS origin.
    # Only the deletion page calls Firebase directly. Never forward a path.
    response.headers["Referrer-Policy"] = (
        "strict-origin" if request.url.path == "/account/delete" else "no-referrer"
    )
    return response


@app.exception_handler(Problem)
async def domain_error(_request: Request, error: Problem):
    return JSONResponse({"error": error.code}, status_code=error.status)


@app.exception_handler(RequestValidationError)
async def invalid(_request: Request, _error: RequestValidationError):
    # Pydantic errors can contain the original image. Never reflect them.
    return JSONResponse({"error": "invalid_request"}, status_code=422)


@app.exception_handler(GoogleAPICallError)
@app.exception_handler(exceptions.FirebaseError)
async def unavailable(_request: Request, _error: Exception):
    return JSONResponse({"error": "unavailable"}, status_code=503)


def identity(request: Request, authorization: Annotated[str, Header()] = "") -> State:
    if not authorization.startswith("Bearer "):
        raise Problem("sign_in", 401)
    try:
        claims = auth.verify_id_token(authorization[7:], check_revoked=True)
    except (ValueError, auth.InvalidIdTokenError, auth.UserDisabledError, auth.UserNotFoundError):
        raise Problem("sign_in", 401) from None
    if not claims.get("email"):
        raise Problem("email_required", 403)
    request.app.state.throttle.check(claims["uid"], 180)
    return claims


Claims = Annotated[State, Depends(identity)]


def store(request: Request, claims: Claims) -> Arcade:
    return Arcade(request.app.state.db, claims["uid"])


Account = Annotated[Arcade, Depends(store)]


@app.get("/health")
def health():
    return {
        "ready": True,
        "service": "snapjolt",
        "version": 1,
        "project": os.environ["SNAPJOLT_PROJECT"],
        "local": os.getenv("SNAPJOLT_LOCAL") == "1",
    }


@app.put("/v1/me")
def save_profile(data: Profile, account: Account, claims: Claims):
    account.register(data.first, data.last, claims["email"], data.avatar)
    return account.profile()


@app.get("/v1/me")
def profile(account: Account):
    return account.profile()


@app.delete("/v1/me")
def erase(account: Account, claims: Claims):
    if time.time() - claims["auth_time"] > 300:
        raise Problem("reauthenticate", 403)
    account.erase_data()
    try:
        auth.delete_user(claims["uid"])
    except auth.UserNotFoundError:
        pass
    account.player.delete()
    return {"deleted": True}


@app.get("/v1/games")
def games(_claims: Claims):
    return catalogue(utcnow().date())


@app.post("/v1/runs")
def create_run(data: Start, account: Account, request: Request):
    request.app.state.throttle.check("start:" + account.player.id, 20)
    return account.start(str(data.id), data.game, data.room)


@app.get("/v1/runs/{run}")
def get_run(run: UUID, account: Account):
    return account.get(str(run))


@app.post("/v1/runs/{run}/classify")
def predict(run: UUID, data: Photo, account: Account, request: Request):
    request.app.state.throttle.check("vision:" + account.player.id, 35)
    return account.classify(
        str(run), str(data.id), data.version, data.target, data.jpeg, request.app.state.model
    )


@app.post("/v1/runs/{run}/validate")
def validate(run: UUID, data: Turn, account: Account):
    return account.validate(str(run), str(data.id))


@app.post("/v1/runs/{run}/finish")
def finish(run: UUID, account: Account):
    return account.finish(str(run))
