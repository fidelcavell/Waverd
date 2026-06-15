//
//  RecordingOverlayWindowController.swift
//  PresentationCoach
//
//  Manages a floating NSPanel that displays the recording overlay
//  on top of all windows — including fullscreen Keynote presentations.
//  The panel is borderless, transparent, and non-activating so it
//  never steals focus from Keynote.
//

import AppKit
import SwiftUI
import Combine

@MainActor
final class RecordingOverlayWindowController {
    
    // MARK: - Singleton
    
    static let shared = RecordingOverlayWindowController()
    
    // MARK: - Private properties
    
    private var panel: NSPanel?
    private var cancellables: Set<AnyCancellable> = []
    
    /// Fixed panel size — generous enough for any content.
    /// Since the panel background is fully transparent, extra space is invisible.
    /// The SwiftUI content is anchored to the trailing edge, so the capsule
    /// always sticks to the right side regardless of content width.
    private let panelSize = NSSize(width: 500, height: 70)
    
    private init() {}
    
    // MARK: - Public API
    
    /// Start observing the recording view model and automatically
    /// show/hide the overlay based on `isRecording` state.
    func bind(to vm: RecordingViewModel) {
        // Remove any previous subscriptions
        cancellables.removeAll()
        
        vm.$isRecording
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isRecording in
                if isRecording {
                    self?.show(vm: vm)
                } else {
                    self?.hide()
                }
            }
            .store(in: &cancellables)
    }
    
    /// Show the overlay panel immediately.
    func show(vm: RecordingViewModel) {
        if panel != nil { return } // Already showing
        
        // Wrap the overlay in a container that anchors it to the trailing edge.
        // This way, when content width changes (e.g. slide text), the capsule
        // grows/shrinks to the LEFT while the right edge stays pinned.
        let overlayView = HStack {
            Spacer(minLength: 0)
            RecordingOverlayView(vm: vm)
        }
        
        let hostingView = NSHostingView(rootView: overlayView)
        
        // Create a borderless, non-activating floating panel
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        
        // Configure panel to float above everything, including fullscreen apps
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
        panel.ignoresMouseEvents = true
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        panel.animationBehavior = .utilityWindow
        
        // Set up the hosting view as content
        panel.contentView = hostingView
        
        // Position at top-right corner with fixed size — never changes
        positionPanel(panel)
        panel.orderFrontRegardless()
        
        self.panel = panel
    }
    
    /// Hide and dispose of the overlay panel.
    func hide() {
        panel?.orderOut(nil)
        panel = nil
    }
    
    // MARK: - Positioning
    
    private func positionPanel(_ panel: NSPanel) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let screenFrame = screen.frame
        
        let rightPadding: CGFloat = 20
        let topPadding: CGFloat = 16
        
        // Panel right edge = screen right edge - padding
        let originX = screenFrame.maxX - panelSize.width - rightPadding
        // macOS coordinate system: origin is bottom-left
        let originY = screenFrame.maxY - panelSize.height - topPadding
        
        panel.setFrame(
            NSRect(origin: NSPoint(x: originX, y: originY), size: panelSize),
            display: true
        )
    }
}
