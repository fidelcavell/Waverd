import SwiftUI

/// A self-contained audio player card: waveform scrubber + play/pause button.
/// Used in both `RecordingView` (paused state preview) and `SessionView` (session playback).
struct AudioPlayerCard: View {
    let player: AudioPlayer

    var body: some View {
        SectionCard {
            VStack(spacing: 14) {
                // Waveform scrubber — tap or drag to seek
                WaveformView(
                    samples: player.waveformSamples,
                    currentTime: player.currentTime,
                    duration: player.duration,
                    onSeek: { player.seek(to: $0) }
                )
                .frame(height: 80)

                // Play / Pause
                Button {
                    player.playPause()
                } label: {
                    Image(
                        systemName: player.isPlaying
                            ? "pause.circle.fill"
                            : "play.circle.fill"
                    )
                    .font(.system(size: 46))
                    .foregroundStyle(.blue)
                    .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

#Preview {
    AudioPlayerCard(player: AudioPlayer())
        .padding()
}
