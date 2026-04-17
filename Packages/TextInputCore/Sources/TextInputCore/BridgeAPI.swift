//
// BridgeAPI.swift
// TextInputCore
//
// Input pipeline contract — states, errors, and `InputControlling`.
//

import Foundation

/// Input state streamed to the UI (token meter, wall, block & offer).
public enum InputState: Sendable, Equatable {
    case idle
    case normalizing
    case tokenizing
    case budgetOk(Int)
    case atCap
    case overCap
    case safetyBlocked
    case readyToSend
    case sending
    case error(InputErrorCode)
}

public enum InputErrorCode: Int, Sendable {
    case unknown = 0
    case tokenizerUnavailable = 1
    case budgetExceeded = 2
    case safetyRejection = 3
    case networkUnavailable = 4
}

/// Result of validating a full outbound turn before inference runs.
public enum PrepareForSendOutcome: Sendable, Equatable {
    case ready
    case rejected(InputState)
}

/// Implemented by `TextInputCoreController`; consumed by `ApplicationServiceOrchestrator`.
public protocol InputControlling: Sendable {
    func processInput(_ text: String) async
    /// Validates normalized user text + full LLM prompt (budget + safety). Yields states on `stateStream`.
    func prepareForSend(userMessage: String, llmPrompt: String) async -> PrepareForSendOutcome
    func reset() async
    var stateStream: AsyncStream<InputState> { get }
}
