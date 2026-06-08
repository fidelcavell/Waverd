import AppKit
import AVFoundation
import Carbon
import Combine
import Foundation

@MainActor
final class RecordingPermissionManager: ObservableObject {
    enum PermissionStatus {
        case notDetermined
        case authorized
        case denied
        case unknown

        var isAuthorized: Bool {
            self == .authorized
        }
    }

    @Published private(set) var keynoteStatus: PermissionStatus = .unknown
    @Published private(set) var microphoneStatus: PermissionStatus = .unknown

    var needsRequiredPermissions: Bool {
        !keynoteStatus.isAuthorized || !microphoneStatus.isAuthorized
    }

    func refreshStatuses() {
        keynoteStatus = checkKeynotePermission()
        microphoneStatus = checkMicrophonePermission()
    }

    @discardableResult
    func requestKeynoteAccess() -> Bool {
        keynoteStatus = determineKeynotePermission(askUserIfNeeded: true)
        return keynoteStatus.isAuthorized
    }

    @discardableResult
    func requestMicrophoneAccess() async -> Bool {
        let granted = await AudioEngine.requestMicrophoneAccess()
        microphoneStatus = checkMicrophonePermission()
        return granted
    }

    func openKeynoteAutomationSettings() {
        openPrivacySettings(path: "Privacy_Automation")
    }

    func openMicrophoneSettings() {
        openPrivacySettings(path: "Privacy_Microphone")
    }

    private func checkKeynotePermission() -> PermissionStatus {
        determineKeynotePermission(askUserIfNeeded: false)
    }

    private func determineKeynotePermission(askUserIfNeeded: Bool) -> PermissionStatus {
        var target = AEAddressDesc()
        var bundleID = "com.apple.Keynote"

        let createStatus = bundleID.withCString { pointer in
            AECreateDesc(
                DescType(typeApplicationBundleID),
                pointer,
                bundleID.utf8.count,
                &target
            )
        }

        guard createStatus == noErr else { return .unknown }
        defer { AEDisposeDesc(&target) }

        let status = AEDeterminePermissionToAutomateTarget(
            &target,
            typeWildCard,
            typeWildCard,
            askUserIfNeeded
        )

        switch status {
        case noErr:
            return .authorized
        case OSStatus(errAEEventWouldRequireUserConsent):
            return .notDetermined
        case OSStatus(errAEEventNotPermitted):
            return .denied
        default:
            return .denied
        }
    }

    private func checkMicrophonePermission() -> PermissionStatus {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return .authorized
        case .notDetermined:
            return .notDetermined
        case .denied, .restricted:
            return .denied
        @unknown default:
            return .unknown
        }
    }

    private func openPrivacySettings(path: String) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(path)") else { return }
        NSWorkspace.shared.open(url)
    }
}
