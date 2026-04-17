//
// SendRestoreFlowTests.swift
// TextInputModalityTests
//

import XCTest
import TextInputCore
@testable import TextInputModality

final class SendRestoreFlowTests: XCTestCase {

    private var tempRoot: URL!

    override func setUp() {
        super.setUp()
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("TextInputModalitySendRestore-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        MainSessionPersistence.storageRootOverrideForTesting = tempRoot
    }

    override func tearDown() {
        MainSessionPersistence.storageRootOverrideForTesting = nil
        try? FileManager.default.removeItem(at: tempRoot)
        super.tearDown()
    }

    @MainActor
    func testOrchestrator_prepareForSendThenDispatch_returnsToIdle() async {
        let gemma = GemmaInferenceManager()
        let bridge = TextInputCoreController(tokenBudgetCap: 32_768)
        let shim = GemmaGenerateShim(gemma)
        let orchestrator = ApplicationServiceOrchestrator(bridge: bridge, generateShim: shim)
        orchestrator.start()

        let outcome = await orchestrator.prepareForSend(userMessage: "hello", llmPrompt: "stub prompt body")
        guard case .ready = outcome else {
            return XCTFail("expected .ready, got \(outcome)")
        }

        await orchestrator.dispatch(
            prompt: "stub prompt body",
            onGenerationBegan: {},
            onToken: { _ in },
            onError: { _ in },
            onUnableToStart: { _ in },
            onComplete: { }
        )
        XCTAssertEqual(orchestrator.currentState, .idle)
    }

    @MainActor
    func testSend_withoutLoadedModel_finishesAndLeavesUserTurn() async throws {
        let gemma = GemmaInferenceManager()
        let bridge = TextInputCoreController(tokenBudgetCap: 32_768)
        let shim = GemmaGenerateShim(gemma)
        let orchestrator = ApplicationServiceOrchestrator(bridge: bridge, generateShim: shim)
        orchestrator.start()

        let vm = MainInputViewModel(
            orchestrator: orchestrator,
            odrCoordinator: nil,
            haptics: CoreHapticsIntegration(),
            gemma: gemma
        )
        vm.inputText = "ping"
        vm.send()

        XCTAssertGreaterThanOrEqual(vm.messages.count, 1)
        XCTAssertEqual(vm.messages.first?.role, .user)
        XCTAssertEqual(vm.messages.first?.content, "ping")
        XCTAssertTrue(vm.inputText.isEmpty)

        try await Task.sleep(nanoseconds: 800_000_000)
        XCTAssertFalse(vm.isGenerating)
        XCTAssertGreaterThanOrEqual(vm.messages.count, 2)
        XCTAssertEqual(vm.messages.last?.role, .assistant)
        XCTAssertFalse(vm.messages.last?.content.isEmpty ?? true)
    }

    @MainActor
    func testRestore_loadsMessagesDraftAndTokens() async throws {
        let snap = MainSessionPersistence.Snapshot(
            messages: [
                MainSessionPersistence.Line(role: "user", content: "stored user"),
                MainSessionPersistence.Line(role: "assistant", content: "stored reply"),
            ],
            inputDraft: "unfinished",
            sentContextTokens: 99
        )
        MainSessionPersistence.save(snap)

        let gemma = GemmaInferenceManager()
        let bridge = TextInputCoreController(tokenBudgetCap: 32_768)
        let shim = GemmaGenerateShim(gemma)
        let orchestrator = ApplicationServiceOrchestrator(bridge: bridge, generateShim: shim)
        orchestrator.start()

        let vm = MainInputViewModel(
            orchestrator: orchestrator,
            odrCoordinator: nil,
            haptics: CoreHapticsIntegration(),
            gemma: gemma
        )

        XCTAssertEqual(vm.messages.count, 2)
        XCTAssertEqual(vm.messages.map(\.content), ["stored user", "stored reply"])
        XCTAssertEqual(vm.inputText, "unfinished")

        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertFalse(vm.isGenerating)
    }
}
