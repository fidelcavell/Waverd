//
//  CountdownOverlayWindowController.swift
//  PresentationCoach
//
//  Manages a floating NSPanel that displays the countdown overlay
//  in the center of the screen, on top of Keynote.
//

import AppKit
import SwiftUI
import Combine

private final class CountdownPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class CountdownOverlayWindowController {
    
    // MARK: - Singleton
    
    static let shared = CountdownOverlayWindowController()
    
    // MARK: - Private properties
    
    private var panel: NSPanel?
    private var cancellables: Set<AnyCancellable> = []
    
    private init() {}
    
    // MARK: - Public API
    
    func bind(to vm: RecordingViewModel) {
        cancellables.removeAll()
        print("[Countdown] Binding to RecordingViewModel...")
        
        vm.$countdownText
            .receive(on: DispatchQueue.main)
            .sink { [weak self] text in
                print("[Countdown] text changed to: \(text ?? "nil")")
                if text != nil {
                    self?.show(vm: vm)
                } else {
                    self?.hide()
                }
            }
            .store(in: &cancellables)
    }
    
    func show(vm: RecordingViewModel) {
        if panel != nil { return } // Already showing
        
        let overlayView = CountdownOverlayView(vm: vm)
        let hostingView = NSHostingView(rootView: overlayView)
        
        // Full screen transparent panel
        let screenRect = NSScreen.main?.frame ?? NSRect(x: 0, y: 0, width: 1920, height: 1080)
        
        let panel = CountdownPanel(
            contentRect: screenRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        panel.isFloatingPanel = true
        panel.level = .screenSaver
        panel.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary
        ]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .none
        
        panel.contentView = hostingView
        panel.setFrame(screenRect, display: true)
        panel.makeKeyAndOrderFront(nil)
        
        self.panel = panel
    }
    
    func hide() {
        panel?.orderOut(nil)
        panel = nil
        
        // Return focus to Keynote
        NSWorkspace.shared.runningApplications.first { $0.bundleIdentifier == "com.apple.Keynote" }?.activate(options: .activateIgnoringOtherApps)
    }
}
