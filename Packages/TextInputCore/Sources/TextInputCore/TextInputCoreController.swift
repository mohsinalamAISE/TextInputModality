//
// TextInputCoreController.swift
// TextInputCore
//
// Production-shaped pipeline: normalize → token estimate → budget → safety → ready.
//

import Foundation

public final class TextInputCoreController: InputControlling, @unchecked Sendable {

    private let lock = NSLock()
    private let continuation: AsyncStream<InputState>.Continuation
    public let stateStream: AsyncStream<InputState>

    private let tokenBudgetCap: Int

    public init(tokenBudgetCap: Int = 32_768) {
        self.tokenBudgetCap = tokenBudgetCap
        var cont: AsyncStream<InputState>.Continuation!
        stateStream = AsyncStream { cont = $0 }
        continuation = cont
    }

    private func yield(_ state: InputState) {
        lock.lock()
        continuation.yield(state)
        lock.unlock()
    }

    public func processInput(_ text: String) async {
        let normalized = TextNormalizer.normalizeUserText(text)
        if normalized.isEmpty {
            yield(.idle)
            return
        }

        yield(.normalizing)
        yield(.tokenizing)

        let n = min(TokenEstimator.estimatedTokenCount(for: normalized), tokenBudgetCap)
        if n >= tokenBudgetCap {
            yield(.atCap)
        } else {
            yield(.budgetOk(n))
            yield(.readyToSend)
        }
    }

    public func prepareForSend(userMessage: String, llmPrompt: String) async -> PrepareForSendOutcome {
        let normalizedUser = TextNormalizer.normalizeUserText(userMessage)

        yield(.normalizing)

        switch SafetyEvaluator.evaluateUserTurn(normalizedUser) {
        case .blocked:
            yield(.safetyBlocked)
            return .rejected(.safetyBlocked)
        case .ok:
            break
        }

        yield(.tokenizing)

        let promptTokens = TokenEstimator.estimatedTokenCount(for: llmPrompt)
        if promptTokens >= tokenBudgetCap {
            yield(.atCap)
            return .rejected(.atCap)
        }

        // Do not yield `.budgetOk` here: the UI already committed `sentContextTokens` before send;
        // only signal readiness for inference.
        yield(.readyToSend)
        return .ready
    }

    public func reset() async {
        yield(.idle)
    }
}
