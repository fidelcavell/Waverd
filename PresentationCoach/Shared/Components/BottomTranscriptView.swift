//
//  BottomTranscriptView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

struct BottomTranscriptView: View {
    let hasPracticeButton: Bool
    var onFillerSummaryTapped: (() -> Void)? = nil
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 24) {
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
                MetricCard(value: "12", label: "Total filler", showChevron: true, action: {onFillerSummaryTapped?()})
            }
            
            AudioPlaybackView(player: AudioPlayer(), session: SpeechSession.dummyError, topicSession: [])
            
            if hasPracticeButton {
                Button {
                    router.path.append(RecordingRoute.active)
                } label: {
                    Text("Practice This Section Again")
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .background(RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                    .fill(Color.Brand.primary))
                .buttonStyle(.plain)
                .disabled(recordingVM.isBackgroundProcessing)
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 24)
        .floatingCard(padding: 0)
    }
}

// MARK: - Sub-Component: Individual Metric Layout Cards
// MARK: - Sub-Component: Individual Metric Layout Cards
struct MetricCard: View {
    let value: String
    let label: String
    var showChevron: Bool = false
    var action: (() -> Void)? = nil
    
    var body: some View {
        Button(action: {
            action?()
        }) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(value)
                        .font(.largeTitleBold)
                    
                    Text(label)
                        .font(.title3Regular)
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                if showChevron {
                    Image(systemName: Icon.rightArrow) // Kept your custom Icon!
                        .font(.largeTitleRegular)
                        .foregroundColor(.secondary.opacity(0.3))
                }
            }
            .padding(.horizontal, 8)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .floatingCardInside(padding: 16)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    BottomTranscriptView(
        hasPracticeButton: true
    )
}
