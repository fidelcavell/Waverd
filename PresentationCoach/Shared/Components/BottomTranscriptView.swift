//
//  BottomTranscriptView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

struct BottomTranscriptView: View {
    let hasPracticeButton: Bool
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 16) {
                // [TODO] - Need to recheck reusable potential
                //                SessionMetricCard(
                //                    icon: Icon.fillerRate,
                //                    value: "43%",
                //                    title: "Filler Rate",
                //                    description: "Percentage of filler words used throughout your presentation."
                //                )
                //                SessionMetricCard(
                //                    icon: Icon.totalWords,
                //                    value: "325",
                //                    title: "Filler Rate",
                //                    description: "Total number of words spoken during this presentation."
                //                )
                //                SessionMetricCard(
                //                    icon: Icon.totalFillers,
                //                    value: "12",
                //                    title: "Filler Rate",
                //                    description: "Total filler words detected across the entire presentation."
                //                )
                
                MetricCard(value: "43%", label: "Filler rate")
                MetricCard(value: "315", label: "Total kata")
                MetricCard(value: "12", label: "Total filler")
            }
            
            AudioPlaybackView(player: AudioPlayer(), session: SpeechSession.dummyError, topicSession: [])
            
            if hasPracticeButton {
                Button {
                    router.path.append(RecordingRoute.active)
                } label: {
                    Text("Practice this section again")
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .background(RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                    .fill(Color.Brand.primary))
                .buttonStyle(.plain)
                .disabled(recordingVM.isBackgroundProcessing)
            }
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: Radius.largeCornerSize))
        .shadow(color: Color.black.opacity(0.2), radius: 6, x: 0, y: 4)
    }
}

// MARK: - Sub-Component: Individual Metric Layout Cards
struct MetricCard: View {
    let value: String
    let label: String
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 6) {
                Text(value)
                    .font(.title3Bold)
                
                Text(label)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
        }
        .padding()
        .frame(maxWidth: .infinity)
        .background(Color(NSColor.controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: Radius.largeCornerSize))
        .shadow(color: Color.black.opacity(0.2), radius: 4, x: 0, y: 2)
    }
}


#Preview {
    BottomTranscriptView(
        hasPracticeButton: true
    )
}
