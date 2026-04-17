//
// OnboardingGateTests.swift
// TextInputModalityTests
//

import XCTest
@testable import TextInputModality

final class OnboardingGateTests: XCTestCase {

    func testAppStorageKey_matchesRootViewContract() {
        XCTAssertEqual(OnboardingGate.appStorageKey, "onboardingComplete")
    }

    func testReadWrite_isolatedSuite() {
        let name = "unit.OnboardingGate.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: name) else {
            return XCTFail("suite")
        }
        defer { defaults.removePersistentDomain(forName: name) }

        XCTAssertFalse(OnboardingGate.isComplete(in: defaults))
        OnboardingGate.setComplete(true, in: defaults)
        XCTAssertTrue(OnboardingGate.isComplete(in: defaults))
        OnboardingGate.setComplete(false, in: defaults)
        XCTAssertFalse(OnboardingGate.isComplete(in: defaults))
    }
}
