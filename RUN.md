# How to Run the DEV-2 App

## Option 1: Run in Xcode (recommended for iOS)

The app is an **iOS app** and must be run from Xcode (simulator or device).

### One-time setup

1. **Open Xcode** and create a new iOS App project (or use an existing one):
   - File → New → Project → App
   - Product Name: e.g. `TextInputModality`
   - Interface: SwiftUI, Lifecycle: SwiftUI App, Language: Swift
   - Save inside this folder (or leave default and add sources manually).

2. **Add the App source and resources:**
   - Drag the `App` folder into the project (all `.swift` files and `Resources/`).
   - Ensure `PrivacyInfo.xcprivacy` is in the app target.
   - Ensure **Copy items if needed** and the app target is checked.

3. **Add local Swift packages:**
   - File → Add Package Dependencies…
   - Click **Add Local…** and select `Packages/TextInputUI`.
   - Repeat for `Packages/ODRManager`.
   - In the app target → General → **Frameworks, Libraries, and Embedded Content**, add `TextInputUI` and `ODRManager`.

4. **Set the app entry point:**
   - Ensure the app target’s **Main Interface** / entry is the SwiftUI App (no storyboard). The `@main` in `App/TextInputApp.swift` is the entry point.

### Run

- Select a simulator (e.g. iPhone 16) or a connected device.
- Press **⌘R** (Product → Run).

---

## Option 2: Build packages only (command line)

You can build the two Swift packages from the command line (this does **not** run the full app):

```bash
# From the project root (Input and Output Modality)
cd "Packages/ODRManager"
swift build

cd "../TextInputUI"
swift build
```

Or use the provided script:

```bash
./scripts/run-build-packages.sh
```

---

## Option 3: Run with a generated Xcode project

If you use the script that generates an Xcode project (see below), then:

```bash
open TextInputModality.xcodeproj
# In Xcode: select scheme "TextInputModality" → ⌘R
```

Or from the command line:

```bash
xcodebuild -scheme TextInputModality \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  build
```

---

## Entry point (run code)

The code that runs when the app launches is in **`App/TextInputApp.swift`**:

- `@main struct TextInputApp: App` — SwiftUI app entry.
- It creates `ApplicationServiceOrchestrator` with `StubInputController()` (stub until DEV-1 delivers T-106/T-107).
- The window shows `MainInputView(orchestrator:)`, which wires Token Meter, The Wall, Block & Offer, and Send.

No other “run” code is required; the app runs as soon as you hit Run in Xcode.
