//
//  SlideRow.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

struct SessionRow: View {
    let session: SlideAttempt
    @State private var audioPlayer = AudioPlayer()
    @GestureState private var scrubFraction: CGFloat? = nil
    
    var body: some View {
        HStack(spacing: 16) {
            Button(action: {
                audioPlayer.playPause()
            }) {
                Image(systemName: audioPlayer.isPlaying ? Icon.pause : Icon.play)
                    .font(.bodyRegular)
                    .padding(12)
                    .background(Color(.lightGray).opacity(0.15))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            
            Text("\(audioPlayer.currentTime.asDurationString) / \(audioPlayer.duration.asDurationString)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            
            Text("Slide \(session.slideNumber)")
                .font(.bodyBold)
            
            Spacer()
            
            StatusBadge(fillerCount: session.fillerCount)
            
            Text("\(session.fillerCount) Filler")
                .font(session.fillerCount > 3 ? .bodyBold : .bodyRegular)
                .foregroundColor(session.fillerCount > 3 ? .red : .secondary)
            
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.controlBackgroundColor))
        .cornerRadius(Radius.mediumCornerSize)
        .onAppear {
            if let url = session.audioFileURL {
                audioPlayer.load(url: url)
            }
        }
        .onDisappear {
            if audioPlayer.isPlaying { audioPlayer.playPause() }
        }
    }
}
