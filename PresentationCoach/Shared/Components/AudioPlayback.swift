//
//  AudioPlaybackView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 07/06/26.
//

import SwiftUI

struct AudioPlayback: View {
    let audioPlayer: AudioPlayer
    let highlightedSegments: [HighlightedSegment]
    let slideAttempts: [SlideAttempt]
    
    var body: some View {
        HStack(spacing: 16) {
            Button {
                audioPlayer.playPause()
            } label: {
                Image(systemName: audioPlayer.isPlaying ? Icon.pause : Icon.play)
                    .font(.bodyRegular)
                    .padding(12)
                    .background(Color(.lightGray).opacity(0.15))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            
            // Audio wave indicator
            AudioTrack(
                highlightedSegments: highlightedSegments,
                currentTime: audioPlayer.currentTime,
                duration: audioPlayer.duration,
                onSeek: { audioPlayer.seek(to: $0) },
                slideAttempts: slideAttempts
            )
        }
        .padding()
        // Premium card backdrop design
        .background(
            RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                .fill(Color(.windowBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                .stroke(Color.primary.opacity(0.05), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 4)
    }
}

#Preview {
    AudioPlayback(
        audioPlayer: AudioPlayer(),
        highlightedSegments: [],
        slideAttempts: []
    )
    .padding()
}
