import hashlib
import json
from pathlib import Path

from sync_tool import DiagnosticsSettings, StructuredLogger, SyncService, write_secure_runtime_settings


class InMemoryCredentials:
    def __init__(self) -> None:
        self._data: dict[str, str] = {}

    def set_secret(self, key: str, value: str) -> None:
        self._data[key] = value

    def get_secret(self, key: str) -> str | None:
        return self._data.get(key)


def test_credentials_are_not_written_to_config(tmp_path: Path) -> None:
    settings = DiagnosticsSettings()
    blocked = tmp_path / "token-config.json"

    try:
        write_secure_runtime_settings(blocked, settings)
        assert False, "should reject secret-like file names"
    except ValueError:
        pass


def test_local_only_mode_disables_telemetry_by_default(tmp_path: Path) -> None:
    logger = StructuredLogger(tmp_path / "logs/sync.log")
    service = SyncService(InMemoryCredentials(), DiagnosticsSettings(), logger)

    assert service.telemetry_enabled() is False


def test_verify_archive_integrity_reports_missing_and_corrupt(tmp_path: Path) -> None:
    logger = StructuredLogger(tmp_path / "logs/sync.log")
    service = SyncService(InMemoryCredentials(), DiagnosticsSettings(), logger)

    archive = tmp_path / "archive"
    archive.mkdir()
    good = archive / "good.bin"
    bad = archive / "bad.bin"

    good.write_bytes(b"good")
    bad.write_bytes(b"bad")

    manifest = {
        "files": {
            "good.bin": hashlib.sha256(b"good").hexdigest(),
            "bad.bin": hashlib.sha256(b"expected").hexdigest(),
            "missing.bin": hashlib.sha256(b"missing").hexdigest(),
        }
    }
    manifest_path = tmp_path / "manifest.json"
    manifest_path.write_text(json.dumps(manifest), encoding="utf-8")

    result = service.verify_archive_integrity(archive, manifest_path)

    assert result["missing"] == ["missing.bin"]
    assert result["corrupt"] == ["bad.bin"]
    assert result["verified"] == ["good.bin"]


def test_operation_log_uses_structured_json(tmp_path: Path) -> None:
    logger = StructuredLogger(tmp_path / "logs/sync.log")
    logger.event("sync_started", run_id="abc", stage="download")

    line = (tmp_path / "logs/sync.log").read_text(encoding="utf-8").strip()
    entry = json.loads(line)

    assert entry["event"] == "sync_started"
    assert entry["run_id"] == "abc"
    assert entry["stage"] == "download"
    assert "timestamp" in entry
