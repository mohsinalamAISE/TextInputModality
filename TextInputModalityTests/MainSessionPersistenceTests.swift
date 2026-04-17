//
// MainSessionPersistenceTests.swift
// TextInputModalityTests
//

import XCTest
@testable import TextInputModality

final class MainSessionPersistenceTests: XCTestCase {

    private var tempRoot: URL!

    override func setUp() {
        super.setUp()
        tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("TextInputModalityTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        MainSessionPersistence.storageRootOverrideForTesting = tempRoot
    }

    override func tearDown() {
        MainSessionPersistence.storageRootOverrideForTesting = nil
        try? FileManager.default.removeItem(at: tempRoot)
        super.tearDown()
    }

    func testSaveLoad_roundTrip() {
        let snap = MainSessionPersistence.Snapshot(
            messages: [
                MainSessionPersistence.Line(role: "user", content: "hello"),
                MainSessionPersistence.Line(role: "assistant", content: "hi"),
            ],
            inputDraft: "draft",
            sentContextTokens: 42
        )
        MainSessionPersistence.save(snap)
        let loaded = MainSessionPersistence.load()
        XCTAssertEqual(loaded, snap)
    }

    func testClear_removesSession() {
        MainSessionPersistence.save(
            MainSessionPersistence.Snapshot(messages: [], inputDraft: "x", sentContextTokens: 0)
        )
        XCTAssertNotNil(MainSessionPersistence.load())
        MainSessionPersistence.clear()
        XCTAssertNil(MainSessionPersistence.load())
    }

    func testLoad_migratesLegacyFilenameToCanonical() throws {
        let dir = tempRoot.appendingPathComponent("TextInputModality", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let legacyURL = dir.appendingPathComponent("main_session_v1.json")
        let payload = """
        {"schemaVersion":1,"messages":[{"role":"user","content":"legacy"}],"inputDraft":"d","sentContextTokens":3}
        """
        try payload.data(using: .utf8)!.write(to: legacyURL)

        let loaded = MainSessionPersistence.load()
        XCTAssertEqual(loaded?.messages.count, 1)
        XCTAssertEqual(loaded?.messages.first?.content, "legacy")
        XCTAssertEqual(loaded?.inputDraft, "d")
        XCTAssertFalse(FileManager.default.fileExists(atPath: legacyURL.path))

        let canonical = dir.appendingPathComponent("main_session.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: canonical.path))
    }
}
