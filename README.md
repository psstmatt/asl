# ASL Sync Guardrails

This repository implements guardrails for sync operations:

- Credentials/tokens are stored via OS keychain integrations only (`KeychainCredentialStore`).
- Local-only mode defaults to `True` with diagnostics (telemetry) disabled unless explicitly opted in.
- Downloads are resumable with checkpoint files and SHA-256 integrity verification.
- Operations are logged as structured JSON events in `logs/sync.log`.
- Archive integrity can be verified against a manifest to report missing/corrupt files.

## Core API

`SyncService` in `sync_tool.py` exposes:

- `save_token(account, token)`
- `telemetry_enabled()`
- `resume_download(url, destination, expected_sha256, checkpoint)`
- `verify_archive_integrity(archive_root, manifest_path)`
