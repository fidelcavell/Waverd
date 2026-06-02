import SwiftUI

/// Efficient waveform view using Canvas for single-pass rendering.
/// Drawing 50 capsule bars in one Canvas call instead of 50 individual SwiftUI
/// view nodes eliminates layout diffing overhead on every audio buffer update.
struct WaveformView: View {
    let samples: [Float]
    let isActive: Bool
    /// 0...1 fraction of the waveform that has been played.
    /// Pass 0 (default) to disable the played/unplayed split coloring.
    var playedFraction: CGFloat = 0

    private let barCount = 50
    private let minHeightFraction: CGFloat = 0.06
    private let amplification: CGFloat = 4.0
    private let spacing: CGFloat = 2

    var body: some View {
        Canvas { context, size in
            let barWidth = (size.width - spacing * CGFloat(barCount - 1)) / CGFloat(barCount)
            let displaySamples = paddedSamples(count: barCount)

            for i in 0 ..< barCount {
                let raw = CGFloat(displaySamples[i])
                let scaled = min(1.0, raw * amplification)
                let fraction = minHeightFraction + scaled * (1.0 - minHeightFraction)
                let barHeight = size.height * fraction
                let x = CGFloat(i) * (barWidth + spacing)
                let y = (size.height - barHeight) / 2

                let rect = CGRect(x: x, y: y, width: barWidth, height: barHeight)
                let path = Path(roundedRect: rect, cornerRadius: barWidth / 2)
                context.fill(path, with: .color(barColor(index: i, amplitude: scaled)))
            }
        }
    }

    // MARK: - Helpers

    private func paddedSamples(count: Int) -> [Float] {
        if samples.isEmpty { return Array(repeating: 0, count: count) }
        if samples.count >= count { return Array(samples.suffix(count)) }
        // Pad leading side with zeros so bars grow right as they arrive
        return Array(repeating: 0, count: count - samples.count) + samples
    }

    private func barColor(index: Int, amplitude: CGFloat) -> Color {
        let position = CGFloat(index) / CGFloat(max(1, barCount - 1))
        let hasPlayhead = playedFraction > 0

        // Unplayed portion (greyed out)
        if hasPlayhead && position > playedFraction {
            return Color.secondary.opacity(0.25)
        }

        // Idle / inactive with no playhead
        if !isActive && !hasPlayhead {
            return Color.secondary.opacity(0.3)
        }

        // Active recording or played portion: color by amplitude
        return amplitude > 0.6
            ? Color.green.opacity(0.85)
            : amplitude > 0.3
                ? Color.teal.opacity(0.85)
                : Color.blue.opacity(0.85)
    }
}

#Preview("Recording — live") {
    WaveformView(
        samples: (0 ..< 60).map { _ in Float.random(in: 0 ..< 0.3) },
        isActive: true
    )
    .frame(height: 64)
    .padding()
}

#Preview("Playback — 40% played") {
    WaveformView(
        samples: (0 ..< 60).map { _ in Float.random(in: 0 ..< 0.3) },
        isActive: false,
        playedFraction: 0.4
    )
    .frame(height: 64)
    .padding()
}
