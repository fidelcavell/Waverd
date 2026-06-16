//
//  SlideRow.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

struct SessionRow: View {
    let session: SlideAttempt
    @State private var slideAudioPlayer = AudioPlayer()
    @GestureState private var scrubFraction: CGFloat? = nil
    
    func formatDuration(_ time: TimeInterval) -> String {
        let t = max(0, Int(time))
        return String(format: "%d:%02d", t / 60, t % 60)
    }
    
    var body: some View {
        HStack(spacing: 16) {
            Button(action: {
                slideAudioPlayer.playPause()
            }) {
                Image(systemName: slideAudioPlayer.isPlaying ? "pause.fill" : "play.fill")
                    .font(.bodyRegular)
                    .padding(12)
                    .background(Color(.lightGray).opacity(0.15))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            
            Text(formatDuration(session.duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            
            Text("Slide \(session.slideNumber)")
                .font(.bodyBold)
            
            Spacer()
            
            HStack(spacing: 4) {
                Image(systemName: session.fillerCount > 1 ? Icon.info : Icon.checkmarkCircle)
                Text(session.fillerCount > 1 ? "Need Practice" : "Doing Good")
                    .font(.bodySemibold)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(session.fillerCount > 1 ? .red : .green)
            .background(session.fillerCount > 1 ? .red.opacity(0.1) : .green.opacity(0.1))
            .cornerRadius(Radius.smallCornerSize)
            
            Text("\(session.fillerCount) Filler")
                .font(session.fillerCount > 1 ? .bodyBold : .bodyRegular)
                .foregroundColor(session.fillerCount > 1 ? .red : .secondary)
            
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.controlBackgroundColor))
        .cornerRadius(12)
        .onAppear {
            if let url = session.audioFileURL {
                slideAudioPlayer.load(url: url)
            }
        }
    }
}

#Preview {
    SessionRow(
        session: SlideAttempt(slideNumber: 1, date: Date(), duration: 10, transcript: "", fillerCount: 0, totalWords: 10, highlightedSegments: [], fillerEvents: [])
    )
}
