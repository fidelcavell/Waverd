#if os(macOS)
import AppKit
import SwiftUI

/// A SwiftUI view that extracts the underlying NSWindow and binds it to a state variable.
/// Use this as a background modifier to safely configure the window (e.g., PiP mode level).
struct WindowAccessor: NSViewRepresentable {
    @Binding var window: NSWindow?

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        // Extract the window asynchronously so the view hierarchy has time to assemble.
        DispatchQueue.main.async {
            self.window = view.window
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
#endif
