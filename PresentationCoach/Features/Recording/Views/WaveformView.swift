import SwiftUI

/// Dual-purpose waveform view.
///
/// **Live mode** (default): growing bar chart of incoming audio.
/// Set `isActive: true` while recording for amplitude-coloured bars.
///
/// **Scrubber mode**: pass `currentTime`, `duration`, and `onSeek` to activate
/// a Voice-Memos-style interactive playhead. Tap or drag anywhere to seek.
struct WaveformView: View {
    let samples: [Float]

    // Live recording
    var isActive: Bool = false

    // Scrubber / playback — all three required to activate interactive mode
    var currentTime: TimeInterval = 0
    var duration: TimeInterval = 0
    var onSeek: ((TimeInterval) -> Void)? = nil

    @GestureState private var scrubFraction: CGFloat? = nil

    // MARK: - Constants

    private let amplification: CGFloat = 4.0
    private let minHeightFraction: CGFloat = 0.08
    private let barSpacing: CGFloat = 1.5

    // MARK: - Derived

    private var isInteractive: Bool { onSeek != nil }
    /// More bars in scrubber mode for better seek resolution.
    private var barCount: Int { isInteractive ? 100 : 50 }

    private var playedFraction: CGFloat {
        duration > 0 ? CGFloat(currentTime / duration) : 0
    }

    /// While dragging, the scrub position overrides the real playback position.
    private var displayFraction: CGFloat { scrubFraction ?? playedFraction }

    private var displayTime: TimeInterval {
        scrubFraction.map { TimeInterval($0) * duration } ?? currentTime
    }

    // MARK: - Body

    var body: some View {
        // Capture into locals so Canvas closure doesn't retain `self`
        let fraction    = displayFraction
        let display     = paddedSamples(count: barCount)
        let isScrubbing = scrubFraction != nil
        let count       = barCount
        let amp         = amplification
        let minH        = minHeightFraction
        let sp          = barSpacing
        let interactive = isInteractive
        let active      = isActive

        VStack(spacing: interactive ? 6 : 0) {

            GeometryReader { geo in
                let width = geo.size.width

                ZStack(alignment: .leading) {

                    // Single-pass Canvas — one draw call for all bars
                    Canvas { context, size in
                        let bw = (size.width - sp * CGFloat(count - 1)) / CGFloat(count)

                        for i in 0 ..< count {
                            let raw    = CGFloat(display[i])
                            let scaled = min(1.0, raw * amp)
                            let barH   = size.height * (minH + scaled * (1.0 - minH))
                            let x      = CGFloat(i) * (bw + sp)
                            let y      = (size.height - barH) / 2
                            let pos    = CGFloat(i) / CGFloat(max(1, count - 1))

                            let rect = CGRect(x: x, y: y, width: bw, height: barH)
                            let path = Path(roundedRect: rect, cornerRadius: bw / 2)

                            let color: Color
                            if interactive {
                                // Scrubber: played portion = blue, unplayed = gray
                                color = pos <= fraction
                                    ? .blue.opacity(scaled > 0.2 ? 0.88 : 0.65)
                                    : .secondary.opacity(0.28)
                            } else if active {
                                // Live recording: amplitude-driven colour
                                color = scaled > 0.6 ? .green.opacity(0.85)
                                    : scaled > 0.3 ? .teal.opacity(0.85)
                                    : .blue.opacity(0.85)
                            } else {
                                // Idle / inactive
                                color = .secondary.opacity(0.3)
                            }

                            context.fill(path, with: .color(color))
                        }
                    }

                    // Playhead — only shown in scrubber mode
                    if interactive {
                        let headX = (fraction * width - 1.25)
                            .clamped(to: 0 ... max(0, width - 2.5))
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(Color.primary)
                            .frame(width: 2.5, height: geo.size.height)
                            .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 0)
                            .offset(x: headX)
                    }
                }
                .contentShape(Rectangle())
                // Gesture is applied conditionally so it doesn't block scroll in live mode
                .gestureIf(interactive, gesture:
                    DragGesture(minimumDistance: 0)
                        .updating($scrubFraction) { value, state, _ in
                            state = (value.location.x / width).clamped(to: 0 ... 1)
                        }
                        .onEnded { value in
                            let f = (value.location.x / width).clamped(to: 0 ... 1)
                            onSeek?(TimeInterval(f) * duration)
                        }
                )
            }

            // Time labels — only in scrubber mode
            if interactive {
                HStack {
                    Text(formatTime(displayTime))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(isScrubbing ? .primary : .secondary)
                        .animation(.none, value: displayTime)
                    Spacer()
                    Text(formatTime(duration))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    // MARK: - Helpers

    private func paddedSamples(count: Int) -> [Float] {
        if samples.isEmpty { return Array(repeating: 0, count: count) }
        if samples.count >= count { return Array(samples.suffix(count)) }
        return Array(repeating: 0, count: count - samples.count) + samples
    }

    private func formatTime(_ time: TimeInterval) -> String {
        let t = max(0, Int(time))
        return String(format: "%d:%02d", t / 60, t % 60)
    }
}

// MARK: - Private extensions

private extension CGFloat {
    func clamped(to range: ClosedRange<CGFloat>) -> CGFloat {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

private extension View {
    /// Applies a gesture only when `condition` is true, so the view doesn't
    /// accidentally intercept scroll events in non-interactive mode.
    @ViewBuilder
    func gestureIf<G: Gesture>(_ condition: Bool, gesture: G) -> some View {
        if condition {
            self.gesture(gesture)
        } else {
            self
        }
    }
}

// MARK: - Previews

#Preview("Live — recording") {
    WaveformView(
        samples: (0 ..< 50).map { _ in Float.random(in: 0 ..< 0.3) },
        isActive: true
    )
    .frame(height: 64)
    .padding()
}

#Preview("Scrubber — 40 % played") {
    WaveformView(
        samples: (0 ..< 200).map { i in
            Float(abs(sin(Double(i) * 0.3))) * Float.random(in: 0.2 ... 1.0)
        },
        currentTime: 36,
        duration: 90,
        onSeek: { _ in }
    )
    .frame(height: 80)
    .padding()
}
