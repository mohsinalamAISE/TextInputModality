# T-208: Security Hardening (WP-L)

**Owner:** DEV-2 (App and Delivery Lead)

## Implemented

- **NSFileProtectionComplete** on temp files used by app/ODR flow via `SecurityHardening.tempFileProtection`, `createSecureTempDirectory()`, and `writeSecure(data:to:)`.
- **Sandbox validation** via `SecurityHardening.validateSandbox()` (container presence check).
- **No PII in logs:** `SecurityHardening.logDiagnostic(_:)` is the single logging path; callers must never pass user content. No PII in diagnostics export (per T-507).

## Evidence for T-510

- This document.
- `App/SecurityHardening.swift` — all temp file creation uses `.complete` or `.completeFileProtection`.
