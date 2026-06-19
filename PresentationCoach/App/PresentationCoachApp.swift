//
//  PresentationCoachApp.swift
//  PresentationCoach
//
//  Created by habil on 19/05/26.
//

import SwiftUI
import SwiftData

class AppState {
    static let shared = AppState()
    var isRecordingActive: Bool = false
}

class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var isQuitting = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        
        Task {
            do {
                try await WhisperRecognizer.shared.loadModel()
                print("Whisper model preloaded successfully on launch.")
            } catch {
                print("Failed to preload Whisper model on launch: \(error)")
            }
        }
        
        Task {
            await SileroAudioFillerDetector.preloadModel()
            print("Silero VAD model preloaded successfully on launch.")
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if isQuitting { return true }
        
        if showQuitConfirmation() {
            isQuitting = true
            NSApplication.shared.terminate(nil)
            return true
        }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if isQuitting { return .terminateNow }
        
        if showQuitConfirmation() {
            isQuitting = true
            return .terminateNow
        }
        return .terminateCancel
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    private func showQuitConfirmation() -> Bool {
        guard AppState.shared.isRecordingActive else { return true }
        
        let alert = NSAlert()
        alert.messageText = "Are you sure you want to quit?"
        alert.informativeText = "Any unsaved recording sessions or progress will be lost."
        alert.addButton(withTitle: "Quit")
        alert.addButton(withTitle: "Cancel")
        alert.alertStyle = .warning

        let response = alert.runModal()
        return response == .alertFirstButtonReturn
    }
}

struct WindowDelegateAccessor: NSViewRepresentable {
    let delegate: NSWindowDelegate
    
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                window.delegate = delegate
            }
        }
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {}
}

extension View {
    func setupWindowDelegate(_ delegate: NSWindowDelegate) -> some View {
        self.background(WindowDelegateAccessor(delegate: delegate))
    }
}

@main
struct PresentationCoachApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        WindowGroup {
            SidebarView()
                .setupWindowDelegate(appDelegate)
                .onAppear {
                    if !UserDefaults.standard.bool(forKey: "schema_v2") {
                        // Hapus SwiftData store lama
                        if let url = FileManager.default
                            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
                            .first?
                            .appendingPathComponent("default.store") {
                            try? FileManager.default.removeItem(at: url)
                        }
                        UserDefaults.standard.set(true, forKey: "schema_v2")
                    }
                }
        }
        .modelContainer(for: [
            PresentationSession.self,
            FullAttempt.self,
            SlideAttempt.self
        ])
        .commands {
            CommandGroup(replacing: .newItem) { }
        }
    }
}
