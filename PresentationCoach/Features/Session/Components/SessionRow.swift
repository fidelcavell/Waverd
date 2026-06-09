//
//  SlideRow.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

struct SessionRow: View {
    let session: SpeechSession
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
                Image(systemName: "play.fill")
                    .font(.bodyRegular)
                    .padding(12)
                    .background(Color(.lightGray).opacity(0.15))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            
            Text(formatDuration(slideAudioPlayer.duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
            
            Text(session.title)
                .font(.bodyBold)
            
            Spacer()
            
            HStack(spacing: 4) {
                Image(systemName: session.fillerCount > 0 ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                Text(session.fillerCount > 0 ? "Need Practice" : "Doing Good")
                    .font(.bodySemibold)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(.white)
            .background(session.fillerCount > 0 ? .red : .green)
            .cornerRadius(Radius.smallCornerSize)
            
            Text("\(session.fillerCount) Filler")
                .font(session.fillerCount > 0 ? .bodyBold : .bodyRegular)
                .foregroundColor(session.fillerCount > 0 ? Color.Text.onDanger : .secondary)
            
            Image(systemName: "chevron.right")
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.controlBackgroundColor))
        .cornerRadius(12)
    }
}

#Preview {
    SessionRow(
        session: SpeechSession.dummy
    )
}
