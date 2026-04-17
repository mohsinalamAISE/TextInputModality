# CI Integration for DEV-2 Code (T-307 support)

**Owner:** DEV-2 (App and Delivery Lead). CI pipeline owned by Aayush (DEV-3).

## Scope

- All DEV-2 code must be covered by CI. No merge without CI green (charter rule).
- T-307 (ODR delivery integration tests) depends on T-202, T-203, T-206; DEV-3 integrates and runs (Network Link Conditioner, resume, corruption, offline, taxonomy violation).

## DEV-2 deliverables for CI

| Path | Purpose |
|------|--------|
| `App/` | App target: PrivacyInfo.xcprivacy, SecurityHardening, Bridge contract, Orchestrator, Haptics |
| `Packages/TextInputUI/` | SwiftUI views; unit tests can assert view hierarchy / state |
| `Packages/ODRManager/` | ODR primary + fallback; T-307 tests consume this |

## Validation

- **PrivacyInfo.xcprivacy** — DEV-3 validates in CI (per charter).
- **Build** — SPM: `swift build` in `Packages/ODRManager` and `Packages/TextInputUI`. App target requires Xcode project; add to existing .xcodeproj and run scheme in CI.
- **ODR** — When T-402 is available, CI can validate manifest checksums and taxonomy (validate_taxonomy.py).

## Checklist for DEV-3

- [ ] App target + TextInputUI + ODRManager in Xcode scheme.
- [ ] Pre-commit hooks run validate_taxonomy.py on any change to `/Assets/**`.
- [ ] T-307 tests: ODR primary, fallback, resume, corruption, offline, taxonomy.
