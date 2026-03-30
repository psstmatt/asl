from __future__ import annotations

import hashlib
import json
import os
import urllib.request
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Protocol


class CredentialStore(Protocol):
    """Interface for secure credential storage."""

    def set_secret(self, key: str, value: str) -> None:
        ...

    def get_secret(self, key: str) -> str | None:
        ...


class KeychainCredentialStore:
    """Stores secrets in the operating-system keychain only."""

    def __init__(self, service_name: str) -> None:
        self.service_name = service_name
        try:
            import keyring  # type: ignore
        except ImportError as exc:  # pragma: no cover - depends on runtime install
            raise RuntimeError(
                "Missing optional dependency 'keyring'. Install it to use secure credential storage."
            ) from exc
        self._keyring = keyring

    def set_secret(self, key: str, value: str) -> None:
        self._keyring.set_password(self.service_name, key, value)

    def get_secret(self, key: str) -> str | None:
        return self._keyring.get_password(self.service_name, key)


@dataclass(slots=True)
class DiagnosticsSettings:
    """Telemetry and local-only guardrails."""

    local_only_mode: bool = True
    diagnostics_opt_in: bool = False

    def can_send_telemetry(self) -> bool:
        return (not self.local_only_mode) and self.diagnostics_opt_in


class StructuredLogger:
    """JSON-lines logger for sync troubleshooting."""

    def __init__(self, log_path: Path) -> None:
        self.log_path = log_path
        self.log_path.parent.mkdir(parents=True, exist_ok=True)

    def event(self, event_type: str, **payload: object) -> None:
        entry = {
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "event": event_type,
            **payload,
        }
        with self.log_path.open("a", encoding="utf-8") as handle:
            handle.write(json.dumps(entry, sort_keys=True) + "\n")


class ResumableDownloader:
    """Downloads files using checkpoint metadata and post-download checksum validation."""

    def __init__(self, logger: StructuredLogger) -> None:
        self.logger = logger

    def download(self, url: str, destination: Path, expected_sha256: str, checkpoint: Path) -> None:
        destination.parent.mkdir(parents=True, exist_ok=True)
        downloaded = 0

        if checkpoint.exists():
            checkpoint_data = json.loads(checkpoint.read_text(encoding="utf-8"))
            downloaded = int(checkpoint_data.get("downloaded_bytes", 0))

        mode = "ab" if downloaded and destination.exists() else "wb"
        request = urllib.request.Request(url)
        if downloaded:
            request.add_header("Range", f"bytes={downloaded}-")
            self.logger.event("download_resume", url=url, destination=str(destination), offset=downloaded)
        else:
            self.logger.event("download_start", url=url, destination=str(destination))

        with urllib.request.urlopen(request) as response, destination.open(mode) as output:
            while True:
                chunk = response.read(64 * 1024)
                if not chunk:
                    break
                output.write(chunk)
                downloaded += len(chunk)
                checkpoint.write_text(json.dumps({"downloaded_bytes": downloaded}), encoding="utf-8")

        actual_sha256 = sha256_file(destination)
        if actual_sha256 != expected_sha256:
            self.logger.event(
                "download_corrupt",
                destination=str(destination),
                expected_sha256=expected_sha256,
                actual_sha256=actual_sha256,
            )
            raise ValueError(f"Integrity check failed for {destination}")

        if checkpoint.exists():
            checkpoint.unlink()
        self.logger.event(
            "download_complete",
            destination=str(destination),
            sha256=actual_sha256,
            bytes=downloaded,
        )


class ArchiveVerifier:
    """Validates archive manifests and reports missing/corrupt files."""

    def __init__(self, logger: StructuredLogger) -> None:
        self.logger = logger

    def verify_archive_integrity(self, archive_root: Path, manifest_path: Path) -> dict[str, list[str]]:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
        expected_files: dict[str, str] = manifest["files"]

        missing: list[str] = []
        corrupt: list[str] = []
        verified: list[str] = []

        for relative_path, expected_hash in expected_files.items():
            full_path = archive_root / relative_path
            if not full_path.exists():
                missing.append(relative_path)
                continue
            actual_hash = sha256_file(full_path)
            if actual_hash != expected_hash:
                corrupt.append(relative_path)
            else:
                verified.append(relative_path)

        self.logger.event(
            "archive_verify",
            archive_root=str(archive_root),
            manifest=str(manifest_path),
            verified=len(verified),
            missing=missing,
            corrupt=corrupt,
        )

        return {"missing": missing, "corrupt": corrupt, "verified": verified}


class SyncService:
    """Coordinates sync guardrails and exposes the requested actions."""

    def __init__(
        self,
        credentials: CredentialStore,
        diagnostics: DiagnosticsSettings,
        logger: StructuredLogger | None = None,
    ) -> None:
        self.credentials = credentials
        self.diagnostics = diagnostics
        self.logger = logger or StructuredLogger(Path("logs/sync.log"))
        self.downloader = ResumableDownloader(self.logger)
        self.verifier = ArchiveVerifier(self.logger)

    def save_token(self, account: str, token: str) -> None:
        self.credentials.set_secret(account, token)
        self.logger.event("credential_saved", account=account, storage="keychain")

    def get_token(self, account: str) -> str | None:
        return self.credentials.get_secret(account)

    def telemetry_enabled(self) -> bool:
        enabled = self.diagnostics.can_send_telemetry()
        self.logger.event(
            "telemetry_check",
            local_only_mode=self.diagnostics.local_only_mode,
            diagnostics_opt_in=self.diagnostics.diagnostics_opt_in,
            telemetry_enabled=enabled,
        )
        return enabled

    def resume_download(self, url: str, destination: Path, expected_sha256: str, checkpoint: Path) -> None:
        self.downloader.download(url, destination, expected_sha256, checkpoint)

    def verify_archive_integrity(self, archive_root: Path, manifest_path: Path) -> dict[str, list[str]]:
        return self.verifier.verify_archive_integrity(archive_root, manifest_path)


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def write_secure_runtime_settings(path: Path, settings: DiagnosticsSettings) -> None:
    """Persists non-secret runtime toggles only; secrets are blocked from config files."""
    if "token" in path.name.lower() or "credential" in path.name.lower():
        raise ValueError("Refusing to write credentials to local config files")
    path.parent.mkdir(parents=True, exist_ok=True)
    data = {
        "local_only_mode": settings.local_only_mode,
        "diagnostics_opt_in": settings.diagnostics_opt_in,
    }
    path.write_text(json.dumps(data, indent=2), encoding="utf-8")


if __name__ == "__main__":
    service = SyncService(
        credentials=KeychainCredentialStore("asl-sync"),
        diagnostics=DiagnosticsSettings(local_only_mode=True, diagnostics_opt_in=False),
    )
    print("Telemetry enabled:", service.telemetry_enabled())
    os.makedirs("logs", exist_ok=True)
