//
// MassUserRuntimeSignals.swift
// App
//
// Device comfort for a wide device matrix: thermal pressure and memory warnings
// inform lighter motion (not analytics).
//

import Combine
import SwiftUI
import UIKit

/// Published runtime signals for older devices, thermally throttled sessions, and memory pressure.
@MainActor
final class MassUserRuntimeSignals: ObservableObject {

    @Published private(set) var thermalState: ProcessInfo.ThermalState = ProcessInfo.processInfo.thermalState
    @Published private(set) var receivedMemoryWarning: Bool = false

    /// Prefer reducing decorative motion (orb, repeated springs) on serious thermal states.
    var shouldReduceDecorativeMotion: Bool {
        switch thermalState {
        case .nominal, .fair: return false
        case .serious, .critical: return true
        @unknown default: return false
        }
    }

    private var cancellables = Set<AnyCancellable>()
    /// Avoid re-showing the banner when iOS fires several memory warnings in a row during model load.
    private var lastMemoryWarningLatch: Date?

    init() {
        thermalState = ProcessInfo.processInfo.thermalState
        NotificationCenter.default.publisher(for: ProcessInfo.thermalStateDidChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.thermalState = ProcessInfo.processInfo.thermalState
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                let now = Date()
                if let prior = self.lastMemoryWarningLatch, now.timeIntervalSince(prior) < 60 {
                    return
                }
                self.lastMemoryWarningLatch = now
                self.receivedMemoryWarning = true
            }
            .store(in: &cancellables)
    }

    func acknowledgeMemoryWarningForUI() {
        receivedMemoryWarning = false
    }
}
