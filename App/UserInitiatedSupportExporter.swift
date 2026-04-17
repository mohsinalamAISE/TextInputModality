//
// UserInitiatedSupportExporter.swift
// App
//
// Optional, user-initiated bug report payload: technical metadata only (no chat, no analytics).
// The user must explicitly share via the system sheet; nothing is transmitted automatically.
//

import Foundation
import SwiftUI
import UIKit

@MainActor
enum UserInitiatedSupportExporter {

    /// Plain-text diagnostic suitable for Mail, Notes, or AirDrop. No PII and no conversation content.
    static func diagnosticText() -> String {
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        let os = UIDevice.current.systemVersion
        let model = machineHardwareIdentifier()
        let locale = Locale.current.identifier
        let thermal = ProcessInfo.processInfo.thermalState.rawValue
        let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled

        return """
        lillup — user-initiated diagnostic (no analytics; not sent automatically)
        App: \(version) (\(build))
        OS: iOS \(os)
        Device: \(model)
        Locale: \(locale)
        ThermalState(raw): \(thermal)
        Low Power Mode: \(lowPower)
        """
    }

    /// sysctl machine (e.g. iPhone15,2); not the user-assigned device name.
    private static func machineHardwareIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = systemInfo.machine
        return withUnsafePointer(to: machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: MemoryLayout.size(ofValue: machine)) {
                String(cString: $0)
            }
        }
    }
}

// MARK: - Sheet (SwiftUI)

struct UserInitiatedSupportSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                Text(String(localized: "support.sheet.body"))
                    .font(.body)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                ShareLink(
                    item: UserInitiatedSupportExporter.diagnosticText(),
                    preview: SharePreview(String(localized: "support.sheet.title"))
                ) {
                    Label(String(localized: "support.share.label"), systemImage: "square.and.arrow.up")
                }
                .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .navigationTitle(String(localized: "support.sheet.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: "support.close")) { dismiss() }
                }
            }
        }
    }
}
