# App (DEV-2)

iOS app target. Add to your Xcode project:

1. Create an iOS App target (or use existing).
2. Add all `.swift` files in `App/` to the target (except README and .md).
3. Add `App/Resources/` (Haptics .ahap files) to the target as **Copy Bundle Resources**.
4. Add `PrivacyInfo.xcprivacy` to the target.
5. Add package dependencies: **File > Add Package Dependencies** → Add Local:
   - `Packages/TextInputUI`
   - `Packages/ODRManager`
6. Link the App target with `TextInputUI` and `ODRManager`.

**Privacy & security (T-207, T-208):** `PrivacyInfo.xcprivacy` is included (no tracking, no collected data). `SecurityHardening` is used at launch (`validateSandbox()`, `logDiagnostic()`); use `createSecureTempDirectory()` / `writeSecure(data:to:)` for any temp files. See `PrivacyNutritionLabel.md` and `SECURITY_HARDENING.md`.

Entry point: `TextInputApp.swift` (@main).
