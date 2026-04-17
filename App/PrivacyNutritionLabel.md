# Privacy Nutrition Label – On-Device Claims (WP-K)

**App:** iPhone 17 Pro Text-as-Input Modality  
**Owner:** DEV-2 (App and Delivery Lead)

## Data collection

- **No developer-controlled collection for inference.** Generative replies are produced with bundled model weights and on-device runtime code; prompts and model outputs are not sent to the app developer’s servers for that feature.
- **Local persistence.** Chat content may be stored only on-device (for example in app sandbox / user-initiated export). Declare in App Store Connect any categories that apply if you enable cloud backup or change persistence behavior.
- **On-Demand Resources (ODR).** Optional tagged resources may download from Apple’s ODR / CDN when enabled; that path is Apple infrastructure, not the developer’s first-party analytics pipeline. If you ship ODR, answer App Privacy questions accordingly (typically “Content” or “Other Data” linked to the user only if Apple’s labels require it for ODR delivery metadata—confirm against your final ODR usage).
- **No first-party analytics** as described in internal verification notes (e.g. T-507) unless you add them later; if you add analytics, update this document and `PrivacyInfo.xcprivacy` before release.
- **No tracking.** `NSPrivacyTracking` is false; no tracking domains in the privacy manifest.

## On-device processing (including “AI” / generative features)

- **Generative text:** The app can run a **Google Gemma** family model (for example Gemma 2 2B IT weights shipped as `gemma2-2b-it-gpu-int8.bin`, or Gemma 4 as a `.task` when you choose to bundle it) **entirely on-device** via **Google MediaPipe Tasks GenAI** (`LlmInference`). Processing happens on the user’s device, not on the developer’s model-hosting servers.
- **Text input** is processed on-device for modality / budgeting and for building prompts to the on-device model.
- **Tokenizer / auxiliary assets:** Some assets may ship in the main bundle or via ODR (tagged resources); integrity checks apply where implemented.
- **No PII in developer logs** as per internal hardening notes (e.g. T-208, T-507)—keep it true in production builds.

## App Store Connect (accuracy checklist)

- **App Privacy:** Align “Data Not Collected” / specific types with the bullets above; if ODR or system networking is used only for Apple-hosted asset delivery, reflect that honestly.
- **Generative AI / descriptions:** State clearly that **inference is on-device** with **bundled Gemma weights** and **MediaPipe**, not a remote “chat API” operated by the app developer (unless you add one later).
- **Legal / model terms:** Comply with Google’s **Gemma Terms of Use** (`https://ai.google.dev/gemma/terms`) and any license on the exact checkpoint you ship; see `GemmaModelAttribution.txt` in the app bundle.

## Privacy manifest

- `PrivacyInfo.xcprivacy` declares no tracking and empty collected-data types for the declared surface; update it if product behavior changes.
