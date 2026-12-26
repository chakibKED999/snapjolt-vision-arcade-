"""Release guardrails, separation of local/production, plugin pins and client identity."""

import hashlib
import importlib.util
from pathlib import Path
from unittest.mock import Mock

import pytest
from arcade import api, policy
from arcade.games import Problem
from arcade.repository import Arcade
from google.api_core.exceptions import Aborted

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location("release", ROOT / "tool/release.py")
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


def services(package=release.PACKAGE):
    return {
        "project_info": {"project_id": "arcade-fixture", "project_number": "1000"},
        "client": [
            {
                "client_info": {
                    "android_client_info": {"package_name": package},
                    "mobilesdk_app_id": "1:1000:android:0000",
                },
                "api_key": [{"current_key": "AIza" + "0" * 35}],
            }
        ],
    }


def test_production_configuration(monkeypatch):
    settings = release.config("https://api.example.org/", services())
    assert settings["API_ORIGIN"] == "https://api.example.org"
    assert settings["SNAPJOLT_LAB"] == "false"
    assert settings["FIREBASE_APP_ID"] == "1:1000:android:0000"
    with pytest.raises(ValueError):
        release.config("https://api.example.org", services(release.PACKAGE + ".lab"))
    invalid = services()
    invalid["project_info"]["project_id"] = "demo-snapjolt"
    with pytest.raises(ValueError):
        release.config("https://api.example.org", invalid)
    monkeypatch.setenv("SNAPJOLT_LOCAL", "0")
    monkeypatch.setenv("SNAPJOLT_PUBLISHER", "Example & Friends")
    monkeypatch.setenv("SNAPJOLT_SUPPORT_EMAIL", "support@example.org")
    monkeypatch.setenv("SNAPJOLT_WEB_API_KEY", "AIza" + "0" * 35)
    assert "Example &amp; Friends" in policy.privacy("en").body.decode()
    assert "127.0.0.1" not in policy.account_deletion("fr").body.decode()
    monkeypatch.setenv("SNAPJOLT_SUPPORT_EMAIL", "support@example.test")
    with pytest.raises(RuntimeError):
        policy.settings()


@pytest.mark.parametrize(
    "bad",
    [
        "http://api.example.org",
        "https://localhost:18140",
        "https://example.org/v1",
        "https://name:pass@example.org",
        "https://example.org/secret?key=demo",
        "https://127.0.0.1",
    ],
)
def test_release_origin_must_be_https_origin(bad):
    with pytest.raises(ValueError):
        release.config(bad, services())


def test_production_refuses_a_local_backend(monkeypatch):
    monkeypatch.setenv("SNAPJOLT_LOCAL", "0")
    monkeypatch.setenv("SNAPJOLT_PROJECT", "demo-snapjolt")
    with pytest.raises(RuntimeError):
        api.configure_firebase()
    monkeypatch.setenv("SNAPJOLT_PROJECT", "arcade-fixture")
    monkeypatch.setenv("FIRESTORE_EMULATOR_HOST", "127.0.0.1:18139")
    with pytest.raises(RuntimeError):
        api.configure_firebase()
    monkeypatch.setenv("SNAPJOLT_LOCAL", "1")
    with pytest.raises(RuntimeError):
        api.configure_firebase()


def test_web_modules_are_pinned_and_licensed():
    web = ROOT / "web"
    version = "13.3.0"
    assert f"https://www.gstatic.com/firebasejs/{version}/" in (web / "index.html").read_text()
    digests = {
        "firebase-app.js": "b2c16199a1b65cda4d2f17e6d7707858c0e1264ee2a076058ed4d4509c61f68c",
        "firebase-auth.js": "925d59308301c02452caf54f7ca3b047c3c5bccd83423aa9236d4783f92c201d",
        "firebase-firestore-pipelines.js": "e1414a9727e35573c91c56dcf1802934566c20e044463cd54ca230733f629cb4",
        "LICENSE.txt": "065e45b5674f9bf76670496e5472611b3fbd87fbeaf99336725430a9909cb687",
    }
    for name, sha in digests.items():
        assert hashlib.sha256((web / "firebasejs" / version / name).read_bytes()).hexdigest() == sha


def test_cross_worker_conflicts_retry_only_transaction_contention(monkeypatch):
    monkeypatch.setattr("arcade.repository.time.sleep", lambda _: None)
    account = Arcade(Mock(), "demo-id")
    wrapped = ValueError("exhausted attempts")
    wrapped.__cause__ = Aborted("contention")
    eventual = Mock(side_effect=[wrapped, {"score": 50}])
    assert account._commit(eventual) == {"score": 50}
    assert eventual.call_count == 2
    with pytest.raises(Problem) as error:
        account._commit(Mock(side_effect=Aborted("contention")))
    assert error.value.status == 503
    invalid = Mock(side_effect=ValueError("invalid"))
    with pytest.raises(ValueError):
        account._commit(invalid)
    assert invalid.call_count == 1
