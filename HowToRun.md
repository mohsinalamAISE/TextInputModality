# How to Run the DEV-2 App

## Option 1: Run in Xcode (set up for you)

An Xcode project is already set up: **`TextInputModality.xcodeproj`** (App target, local packages TextInputUI and ODRManager).

### Copy-paste command to run

**From Terminal (project folder):**

```bash
cd "/Users/apple/Input and Output Modality" && open TextInputModality.xcodeproj
```

Then in Xcode: pick a simulator (e.g. **iPhone 16**) and press **⌘R** to run.

**Or use the script:**

```bash
cd "/Users/apple/Input and Output Modality" && ./scripts/run-app.sh
```

Same result: project opens; press **⌘R** in Xcode to run.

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

No other "run" code is required; the app runs as soon as you hit Run in Xcode.
