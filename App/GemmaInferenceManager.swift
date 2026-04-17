//
// GemmaInferenceManager.swift
// App
//
// On-device LLM via MediaPipe Tasks GenAI (`LlmInference`).
//
// ─── Release shipping (choose one primary bundle) ─────────────────────────────
//  **Default / current store build:** `gemma2-2b-it-gpu-int8.bin` (~2.4 GB on disk
//  in this tree). INT8 GPU pack — smaller conversion surface than Gemma 4, runs
//  locally via `LlmInference`, suitable for broad device coverage on iOS 17+.
//  **Optional upgrade:** `gemma-4-e2b-it.task` (or `.bin` if your pipeline emits
//  that shape) — typically larger export + heavier host conversion RAM; prefer when
//  you need Gemma 4 quality and accept bundle size / device headroom. If both
//  Gemma 4 and Gemma 2 files are in the bundle, the first matching candidate below
//  wins (Gemma 4 first). For App Store size, ship only one primary LLM bundle.
//
// ─── Gemma 4 (optional; higher quality when bundled) ───────────────────────────
//  HF weights in this repo (for conversion on your Mac, not loaded at runtime):
//    …/gemma-4-transformers-gemma-4-e2b-it-v1/
//  (contains model.safetensors, config.json, tokenizer.json — ~10 GB)
//
//  1. Convert that folder to a MediaPipe `.task` using Google’s pipeline:
//     https://ai.google.dev/gemma/docs/conversions/hf-to-mediapipe-task
//     (LiteRT Torch export + `mediapipe.tasks.python.genai.bundler`.)
//     Repo helper: `scripts/gemma4_hf_to_mediapipe_task.py` + `scripts/requirements-convert.txt`
//     (Python 3.12 venv; install litert-torch from GitHub — see requirements file.)
//     Use the doc’s latest Gemma 4 / litert-torch instructions; this checkpoint is
//     `Gemma4ForConditionalGeneration` (multimodal) — tooling must match.
//  2. Add the `.task` to this target and name it `gemma-4-e2b-it.task` (basename
//     `gemma-4-e2b-it`, extension `task`), OR use a `.bin` bundle if your conversion
//     outputs the same shape as other Edge GPU packs.
//  3. `pod update MediaPipeTasksGenAI` so the native runtime matches the bundle.
//
//     If replies look wrong (duplicated turns), your `bundler.BundleConfig` may be
//     adding `prompt_prefix` / `prompt_suffix` while this app already sends a full
//     multi-turn string — set those to match (often empty prefix when formatting in app).
//
// ─── Gemma 2 (default release bundle) ──────────────────────────────────────────
//  `gemma2-2b-it-gpu-int8.bin` — legacy Edge-style pack; prompts use the
//  `<start_of_turn>` format below.
//

import Foundation
import MediaPipeTasksGenAI

// MARK: - Inference handle (created off the actor, stored on the main actor)

private final class LlmInferenceBox: @unchecked Sendable {
    let value: LlmInference
    init(_ value: LlmInference) { self.value = value }
}

// MARK: - Chat message model

struct ChatMessage: Identifiable {
    let id: UUID
    let role: Role
    var content: String
    var isStreaming: Bool = false

    enum Role { case user, assistant }

    init(id: UUID = UUID(), role: Role, content: String, isStreaming: Bool = false) {
        self.id = id
        self.role = role
        self.content = content
        self.isStreaming = isStreaming
    }
}

// MARK: - Inference manager

/// All published state and `generate` entry points are main-actor isolated for SwiftUI and Swift concurrency.
@MainActor
final class GemmaInferenceManager: ObservableObject {

    enum LoadState {
        case notLoaded
        case loading
        case ready
        case failed(String)

        var isReady: Bool { if case .ready = self { return true }; return false }
    }

    /// Which prompt encoding matches the loaded bundle.
    enum PromptFormat: Sendable {
        case gemma2TurnMarkers
        case gemma4TurnMarkers
    }

    @Published private(set) var loadState: LoadState = .notLoaded
    @Published private(set) var isGenerating = false
    @Published private(set) var promptFormat: PromptFormat = .gemma2TurnMarkers
    @Published private(set) var loadedModelLabel: String = ""

    /// Invalidates in-flight `generate` completion handlers.
    private var inferenceSession = UUID()

    private var llm: LlmInference?

    /// Tried in order: first match in the app bundle wins.
    private static let bundleCandidates: [(resource: String, ext: String, format: PromptFormat, label: String)] = [
        ("gemma-4-e2b-it", "task", .gemma4TurnMarkers, "Gemma 4 E2B IT"),
        ("gemma4-e2b-it", "task", .gemma4TurnMarkers, "Gemma 4 E2B IT"),
        ("gemma-4-e2b-it", "bin", .gemma4TurnMarkers, "Gemma 4 E2B IT"),
        ("gemma2-2b-it-gpu-int8", "bin", .gemma2TurnMarkers, "Gemma 2 2B IT"),
    ]

    // MARK: Load

    func loadIfNeeded() {
        switch loadState {
        case .notLoaded, .failed:
            break
        case .loading, .ready:
            return
        }
        loadState = .loading

        guard let match = Self.resolveBundleCandidate() else {
            let names = Self.bundleCandidates.map { "\($0.resource).\($0.ext)" }.joined(separator: ", ")
            loadState = .failed(
                "No LLM bundle found. Add one of: \(names)\n" +
                "See header comments in GemmaInferenceManager.swift for Gemma 4 conversion."
            )
            return
        }

        guard let path = Bundle.main.path(forResource: match.resource, ofType: match.ext) else {
            loadState = .failed("Bundle entry missing on disk: \(match.resource).\(match.ext)")
            return
        }

        let format = match.format
        let label = match.label

        Task { [weak self] in
            guard let self else { return }
            let result: Result<LlmInferenceBox, Error> = await Task.detached(priority: .userInitiated) {
                do {
                    let options = LlmInference.Options(modelPath: path)
                    var opts = options
                    opts.maxTokens = 1024
                    let loaded = try LlmInference(options: opts)
                    return .success(LlmInferenceBox(loaded))
                } catch {
                    return .failure(error)
                }
            }.value

            guard !Task.isCancelled else { return }
            switch result {
            case .success(let box):
                self.llm = box.value
                self.promptFormat = format
                self.loadedModelLabel = label
                self.loadState = .ready
            case .failure(let error):
                self.loadState = .failed(error.localizedDescription)
            }
        }
    }

    private static func resolveBundleCandidate() -> (resource: String, ext: String, format: PromptFormat, label: String)? {
        for c in bundleCandidates {
            if Bundle.main.path(forResource: c.resource, ofType: c.ext) != nil {
                return (c.resource, c.ext, c.format, c.label)
            }
        }
        return nil
    }

    // MARK: Generate

    func beginNewSession() {
        inferenceSession = UUID()
        isGenerating = false
    }

    func generate(
        prompt: String,
        onGenerationBegan: @escaping () -> Void,
        onToken: @escaping (String) -> Void,
        onError: @escaping (String) -> Void,
        onUnableToStart: @escaping (String) -> Void,
        onComplete: @escaping () -> Void
    ) {
        guard let llm else {
            onUnableToStart("The language model is not loaded.")
            return
        }
        guard loadState.isReady else {
            let message: String
            switch loadState {
            case .notLoaded:
                message = "The model has not started loading yet."
            case .loading:
                message = "The model is still loading. Try again in a moment."
            case .failed(let detail):
                message = "The model did not load: \(detail)"
            case .ready:
                message = "The model is not ready."
            }
            onUnableToStart(message)
            return
        }
        guard !isGenerating else {
            onUnableToStart("A reply is already being generated.")
            return
        }

        let session = inferenceSession
        isGenerating = true
        onGenerationBegan()

        Task { @MainActor [weak self] in
            guard let self else {
                onComplete()
                return
            }
            guard self.inferenceSession == session else {
                onComplete()
                return
            }
            do {
                try llm.generateResponseAsync(inputText: prompt) { partialResponse, error in
                    Task { @MainActor in
                        guard let self, self.inferenceSession == session else { return }
                        if let error {
                            self.isGenerating = false
                            onError(error.localizedDescription)
                            return
                        }
                        if let partialResponse, !partialResponse.isEmpty {
                            onToken(partialResponse)
                        }
                    }
                } completion: {
                    Task { @MainActor in
                        guard let self, self.inferenceSession == session else {
                            onComplete()
                            return
                        }
                        self.isGenerating = false
                        onComplete()
                    }
                }
            } catch {
                guard self.inferenceSession == session else {
                    onComplete()
                    return
                }
                self.isGenerating = false
                onError(error.localizedDescription)
                onComplete()
            }
        }
    }

    // MARK: Prompt formatting

    func buildPrompt(from messages: some Collection<ChatMessage>) -> String {
        switch promptFormat {
        case .gemma2TurnMarkers:
            Self.buildPromptGemma2(from: messages)
        case .gemma4TurnMarkers:
            Self.buildPromptGemma4(from: messages)
        }
    }

    /// Gemma 2 / Gemma 3 IT style (legacy Edge packs).
    private static func buildPromptGemma2(from messages: some Collection<ChatMessage>) -> String {
        var prompt = ""
        for message in messages {
            switch message.role {
            case .user:
                prompt += "<start_of_turn>user\n\(message.content)<end_of_turn>\n"
            case .assistant where !message.content.isEmpty:
                prompt += "<start_of_turn>model\n\(message.content)<end_of_turn>\n"
            default:
                break
            }
        }
        prompt += "<start_of_turn>model\n"
        return prompt
    }

    /// Gemma 4 control tokens — https://ai.google.dev/gemma/docs/core/prompt-formatting-gemma4
    private static func buildPromptGemma4(from messages: some Collection<ChatMessage>) -> String {
        let turnOpen = "<|turn>"
        let turnClose = "<turn|>"
        let systemLine = "You are a helpful, concise assistant."

        var prompt = "\(turnOpen)system\n\(systemLine)\(turnClose)\n"
        for message in messages {
            switch message.role {
            case .user:
                prompt += "\(turnOpen)user\n\(message.content)\(turnClose)\n"
            case .assistant where !message.content.isEmpty:
                prompt += "\(turnOpen)model\n\(message.content)\(turnClose)\n"
            default:
                break
            }
        }
        prompt += "\(turnOpen)model\n"
        return prompt
    }

    // MARK: Private helpers

}
