//
//  PermissionsManager.swift
//  PresentationCoach
//
//  Created by habil on 09/06/26.
//

import AVFoundation
import SwiftUI
import Combine

@MainActor
final class PermissionsManager: ObservableObject {
    static let shared = PermissionsManager()
    
    @Published var hasMicrophoneAccess: Bool = false
    @AppStorage("hasKeynoteAccess") var hasKeynoteAccess: Bool = false
    @Published var showKeynoteNotInstalledAlert: Bool = false
    
    init() {
        checkStatuses()
    }
    
    func checkStatuses() {
        hasMicrophoneAccess = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }
    
    func requestMicrophoneAccess() async {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        if status == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            self.hasMicrophoneAccess = granted
        } else if status == .denied || status == .restricted {
            openSystemSettings(for: .microphone)
        }
    }
    
    func requestKeynoteAccess() async {
        if hasKeynoteAccess { return }
        
        // Cek apakah Keynote terinstall
        guard NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Keynote") != nil else {
            print("Keynote is not installed")
            hasKeynoteAccess = false
            showKeynoteNotInstalledAlert = true
            return
        }
        
        let source = """
        tell application id "com.apple.Keynote" to get version
        """
        if let script = NSAppleScript(source: source) {
            var err: NSDictionary?
            script.executeAndReturnError(&err)
            
            if let err = err {
                if let errorNumber = err[NSAppleScript.errorNumber] as? Int, errorNumber == -1743 {
                    hasKeynoteAccess = false
                    openSystemSettings(for: .appleEvents)
                } else {
                    hasKeynoteAccess = false
                }
            } else {
                hasKeynoteAccess = true
            }
        }
    }
    
    func openSystemSettings(for permission: PermissionType) {
        let urlString: String
        switch permission {
        case .microphone:
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
        case .appleEvents:
            urlString = "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation"
        }
        if let url = URL(string: urlString) {
            NSWorkspace.shared.open(url)
        }
    }
}
