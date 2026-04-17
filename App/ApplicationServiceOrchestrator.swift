//
// ApplicationServiceOrchestrator.swift
// App
//
// Single path: bridge (TextInputCore) for validate → `dispatch` runs on-device inference.
//

import Foundation
import TextInputCore

/// Runs `prepareForSend` on the bridge, then `generate` on the injected runner.
public final class GemmaGenerateShim: @unchecked Sendable {
    private let gemma: GemmaInferenceManager

    init(_ gemma: GemmaInferenceManager) {
        self.gemma = gemma
    }

    public func runGenerate(
        prompt: String,
        onGenerationBegan: @escaping @Sendable () -> Void,
        onToken: @escaping @Sendable (String) -> Void,
        onError: @escaping @Sendable (String) -> Void,
        onUnableToStart: @escaping @Sendable (String) -> Void,
        onComplete: @escaping @Sendable () -> Void
    ) async {
        await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
            let lock = NSLock()
            var didResume = false
            let resumeOnce: @Sendable () -> Void = {
                lock.lock()
                defer { lock.unlock() }
                guard !didResume else { return }
                didResume = true
                cont.resume()
            }

            Task { @MainActor [weak self] in
                guard let self else {
                    resumeOnce()
                    return
                }
                self.gemma.generate(
                    prompt: prompt,
                    onGenerationBegan: onGenerationBegan,
                    onToken: onToken,
                    onError: onError,
                    onUnableToStart: { message in
                        onUnableToStart(message)
                        resumeOnce()
                    },
                    onComplete: {
                        onComplete()
                        resumeOnce()
                    }
                )
            }
        }
    }
}

public final class ApplicationServiceOrchestrator: @unchecked Sendable {

    private let bridge: any InputControlling
    private let generateShim: GemmaGenerateShim
    private let stream: AsyncStream<InputState>
    private let continuation: AsyncStream<InputState>.Continuation
    private(set) public var currentState: InputState = .idle

    public init(bridge: any InputControlling, generateShim: GemmaGenerateShim) {
        self.bridge = bridge
        self.generateShim = generateShim
        var cont: AsyncStream<InputState>.Continuation!
        stream = AsyncStream { cont = $0 }
        continuation = cont
    }

    public func start() {
        Task { [weak self] in
            guard let self else { return }
            for await state in bridge.stateStream {
                self.currentState = state
                self.continuation.yield(state)
            }
        }
    }

    public var stateStream: AsyncStream<InputState> { stream }

    public func processInput(_ text: String) async {
        await bridge.processInput(text)
    }

    public func reset() async {
        await bridge.reset()
        currentState = .idle
        continuation.yield(.idle)
    }

    /// Validates the outbound turn (user text + full LLM prompt) via TextInputCore.
    public func prepareForSend(userMessage: String, llmPrompt: String) async -> PrepareForSendOutcome {
        await bridge.prepareForSend(userMessage: userMessage, llmPrompt: llmPrompt)
    }

    /// Runs inference for a prompt that was already accepted by `prepareForSend`, then resets the bridge.
    public func dispatch(
        prompt: String,
        onGenerationBegan: @escaping @Sendable () -> Void,
        onToken: @escaping @Sendable (String) -> Void,
        onError: @escaping @Sendable (String) -> Void,
        onUnableToStart: @escaping @Sendable (String) -> Void,
        onComplete: @escaping @Sendable () -> Void
    ) async {
        currentState = .sending
        continuation.yield(.sending)

        await generateShim.runGenerate(
            prompt: prompt,
            onGenerationBegan: onGenerationBegan,
            onToken: onToken,
            onError: onError,
            onUnableToStart: onUnableToStart,
            onComplete: onComplete
        )

        await bridge.reset()
        currentState = .idle
        continuation.yield(.idle)
    }
}
