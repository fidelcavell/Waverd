import SwiftUI

struct WaveformView: View {
    let samples: [Float]
    let isActive: Bool
    /// 0...1 fraction of the waveform that has been played.
    /// Pass 0 (default) to disable the played/unplayed split coloring.
    var playedFraction: CGFloat = 0

    /// Minimum bar height as a fraction of the full height
    private let minHeightFraction: CGFloat = 0.06
    /// How aggressively small values are boosted for visual effect
    private let amplification: CGFloat = 4.0

    private let barCount = 50

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .center, spacing: 2) {
                let displaySamples = paddedSamples(count: barCount)

                ForEach(0 ..< barCount, id: \.self) { i in
                    let raw = CGFloat(displaySamples[i])
                    let scaled = min(1.0, raw * amplification)
                    let fraction = minHeightFraction + scaled * (1.0 - minHeightFraction)
                    let barHeight = geo.size.height * fraction

                    Capsule()
                        .fill(barColor(index: i, amplitude: scaled))
                        .frame(maxWidth: .infinity)
                        .frame(height: barHeight)
                        .animation(.easeOut(duration: 0.12), value: barHeight)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }

    // MARK: - Helpers

    private func paddedSamples(count: Int) -> [Float] {
        if samples.isEmpty {
            return Array(repeating: 0, count: count)
        }
        if samples.count >= count {
            return Array(samples.suffix(count))
        }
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

        // Idle / inactive and no playhead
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
