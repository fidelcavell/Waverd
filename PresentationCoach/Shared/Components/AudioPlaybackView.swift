//
//  AudioPlaybackView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 07/06/26.
//
import SwiftUI

struct AudioPlaybackView: View {
    let player: AudioPlayer
    let fillerEvents: [FillerEvent]
    let slideAttempts: [SlideAttempt]
    
    var body: some View {
        HStack(spacing: 16) {
            Button {
                player.playPause()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.bodyRegular)
                    .padding(12)
                    .background(Color(.lightGray).opacity(0.15))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            
            // Audio wave indicator
            AudioTrackView(
                fillerEvents: fillerEvents,
                currentTime: player.currentTime,
                duration: player.duration,
                onSeek: { player.seek(to: $0) },
                slideAttempts: slideAttempts
            )
        }
        .padding()
        // [TODO] - Need to refine more
        .background(Color(.controlBackgroundColor))
        .cornerRadius(12)
    }
}

#Preview {
    AudioPlaybackView(
        player: AudioPlayer(),
        fillerEvents: [],
        slideAttempts: []
    )
}
