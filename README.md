# TextInputModality (lillup)

iOS **17+** app for **on-device** chat with **Gemma** via **MediaPipe Tasks GenAI**. Text is processed through **TextInputCore** (normalize → token estimate → safety → budget) and **ApplicationServiceOrchestrator** (prepare → dispatch → inference). No server round-trip for inference; session data can be persisted locally.

---

## What the app does today

### User experience

- **Onboarding**: multi-step flow (welcome → thinking mode → home grid); completion is stored with `@AppStorage` so it is not shown again unless reset.
- **Main chat**: single-thread UI with orb / active layout, **token meter** (32k-style budget), **send**, **new chat**, optional **Single / Double** lens label (persisted).
- **On-device LLM**: loads **one** bundle from disk (see [Model bundles](#model-bundles)); builds Gemma 2– or Gemma 4–style prompts; **streaming-style** assistant updates via MediaPipe async API.
- **Persistence**: chat transcript, draft text, token baseline, and lens mode are restored after relaunch (`MainSessionPersistence` + `AppStorage`).
- **ODR**: coordinator requests tagged resources when needed; if `tokenizer.model` is already in the main bundle, the app skips failing ODR for that path.
- **Comfort / mass-user UX**: memory-pressure banner (debounced), thermal-aware motion reduction, ODR failure copy + retry, optional session export / erase (see UI).
- **Haptics**: AHAP-backed feedback tied to token thresholds (Core Haptics).
- **Privacy manifest**: `PrivacyInfo.xcprivacy` declares **no tracking** and **no collected data types** (verify this stays true if you add analytics or network later).

### Engineering architecture

| Layer | Role |
|--------|------|
| **`TextInputCore`** (SPM) | `TextInputCoreController`: `processInput` (draft), `prepareForSend` (full prompt + user turn), safety + budget; `TokenEstimator` + optional `tokenization_config.json` (`charsPerToken`). |
| **`ApplicationServiceOrchestrator`** | Forwards bridge `AsyncStream`; `prepareForSend` → `dispatch` → `GemmaGenerateShim` → `GemmaInferenceManager`, then resets bridge. |
| **`GemmaInferenceManager`** | `@MainActor`; bundle resolution; `LlmInference` load; generate with error / unable-to-start callbacks. |
| **`ODRManager`** (SPM) | `NSBundleResourceRequest` lifecycle, failure classification. |
| **`TextInputUI`** (SPM) | Shared UI components (token meter, modals, etc.). |
| **Pods** | **MediaPipeTasksGenAI** (and transitive deps) via CocoaPods. |

---

## Model bundles

The app picks the **first existing file** in this order (only **one** model is loaded):

1. `gemma-4-e2b-it.task`  
2. `gemma4-e2b-it.task`  
3. `gemma-4-e2b-it.bin`  
4. `gemma2-2b-it-gpu-int8.bin`

**Repository policy:** large `.bin` / `.task` files are **gitignored** so clones stay small. See **`Build/MODEL_BUNDLES.txt`** for how release/CI should supply them and add them in **Xcode → Build Phases → Copy Bundle Resources**.

**Tokenizer slot:** `App/Resources/tokenizer.model` is a **bundle marker** (not a full SentencePiece binary). Budgeting uses **TextInputCore heuristics** plus optional **`App/Resources/tokenization_config.json`** (`charsPerToken`, clamped at runtime).

---

## How to run (developers)

### Prerequisites

- **macOS** with **Xcode** (recent enough for iOS 17 SDK).
- **Ruby + CocoaPods** for `Podfile` / **MediaPipeTasksGenAI**.
- **Physical iPhone** recommended for real LLM + ODR behavior (Simulator is limited).

### One-time setup

```bash
cd "/path/to/Input and Output Modality"
pod install
```

If `TextInputModality.xcworkspace` is generated, **open the workspace** (not only the `.xcodeproj`) so Pods link. If you work without Pods in a special setup, open **`TextInputModality.xcodeproj`** and resolve Swift packages (**File → Packages → Resolve Package Versions**).

### Run in Xcode

```bash
open TextInputModality.xcworkspace
# or: open TextInputModality.xcodeproj
```

1. Scheme: **TextInputModality**.  
2. Destination: **your iPhone** (signing team + unique bundle id).  
3. **Product → Run** (⌘R).

**First device install:** **Settings → General → VPN & Device Management** → trust your developer app. On newer iOS, enable **Settings → Privacy & Security → Developer Mode** if prompted.

Optional helper (if present):

```bash
./scripts/run-app.sh
```

### Unit tests

In Xcode: **Product → Test** (⌘U) for **TextInputModalityTests**.

### Build Swift packages only (no app)

```bash
./scripts/run-build-packages.sh
```

or `swift build` inside `Packages/TextInputCore`, `Packages/TextInputUI`, `Packages/ODRManager`.

---

## Gemma 4 `.task` conversion (optional)

Large HF trees are **not** committed (`.gitignore`). Conversion uses Python **3.12** and `scripts/requirements-convert.txt` + `scripts/gemma4_hf_to_mediapipe_task.py`.

```bash
python3.12 -m venv .convert-venv
source .convert-venv/bin/activate
pip install -r scripts/requirements-convert.txt
export HF_MODEL="/absolute/path/to/gemma-4-transformers-gemma-4-e2b-it-v1"
python scripts/gemma4_hf_to_mediapipe_task.py \
  --hf-model "$HF_MODEL" \
  --output-dir ./gemma4_litert_export \
  --task-filename gemma-4-e2b-it.task \
  --experimental-lightweight-conversion
```

Official pipeline reference: [HF to MediaPipe task](https://ai.google.dev/gemma/docs/conversions/hf-to-mediapipe-task)

---

## Deploy (TestFlight / App Store) — checklist

**AI / client engineering (this repo) is aimed at “release-candidate code.”** Store submission still needs owners for the items below.

1. **Signing**: Distribution certificate + provisioning profile; **App Store Connect** app record; version/build numbers.  
2. **Models**: Ensure CI or release scripts place the chosen **`.bin` or `.task`** into the app bundle (see `Build/MODEL_BUNDLES.txt`); do not commit multi‑GB blobs without **Git LFS** or an artifact server.  
3. **Legal / compliance**: Gemma (and any other) **license**, attribution (`GemmaModelAttribution.txt` and in-app/store copy), regional rules.  
4. **App Store metadata**: Screenshots, description, privacy questionnaire (must match **actual** behavior if you add network or analytics).  
5. **QA**: Device matrix (memory, thermal, first launch, offline, ODR), accessibility, localization if you ship multiple languages.  
6. **Support**: URL or contact required by Apple; crash strategy (even if “no third-party analytics” is a product decision).

---

## What is intentionally left for others (or follow-up work)

| Area | Notes |
|------|--------|
| **Real tokenizer for metering** | Today: NLTokenizer + UTF‑8 / `charsPerToken` from `tokenization_config.json`. For audit-grade token counts, integrate **SentencePiece** / HF tokenizer assets and wire through **TextInputCore** without changing the `InputControlling` surface. |
| **Stronger safety policy** | `SafetyEvaluator` is minimal (length / empty / basic rules). Product/legal may require blocklists, classifiers, or updated copy. |
| **Disabled UI tiles** | Onboarding home grid: “Speak / Upload / Show” are placeholders until those modalities exist. |
| **Backend / accounts** | No login, sync, or cloud inference in this codebase. |
| **Analytics / crash reporting** | Privacy manifest claims no collection; adding Firebase/Sentry/etc. requires manifest + policy updates. |
| **CI/CD** | No GitHub Actions in this description; wire `xcodebuild` + signing + artifact upload per org standards. |
| **App README** | `App/README.md` is legacy “wire a target” notes; the real target is **`TextInputModality`** in this repo’s Xcode project. |

---

## Repository layout (short)

- **`App/`** — SwiftUI app, Gemma, orchestration, ODR coordinator, persistence, resources.  
- **`Packages/TextInputCore/`** — Input pipeline + types (`InputControlling`, `PrepareForSendOutcome`, …).  
- **`Packages/TextInputUI/`**, **`Packages/ODRManager/`** — SPM libraries.  
- **`TextInputModality.xcodeproj`** — app + tests + local SPM + CocoaPods integration.  
- **`scripts/`** — run helpers + Gemma 4 conversion tooling.  
- **`Build/`** — ODR notes, model bundle policy, reports.

---

## Troubleshooting

| Symptom | Likely cause |
|---------|----------------|
| “Developer certificate not trusted” | Trust developer in **VPN & Device Management**; enable **Developer Mode**. |
| Model load failure | Bundle missing or wrong name; check **Copy Bundle Resources** and `GemmaInferenceManager` header. |
| ODR / “Resources could not be loaded” | Ensure `tokenizer.model` is in the bundle; Wi‑Fi for real ODR downloads; see `Build/ODR_SETUP.md`. |
| Memory banner | iOS memory pressure during large model load; dismiss, reduce other apps, **New chat** to shrink transcript memory. |

---

## License

Add your **organization license** for the app code. **Gemma / MediaPipe** use is subject to **Google’s terms** for the weights and SDK you ship—confirm with legal before public release.
