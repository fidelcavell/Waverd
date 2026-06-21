//
//  BottomTranscriptView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

struct BottomTranscript: View {
    let session: TranscriptProvider
    let hasPracticeButton: Bool
    var onFillerSummaryTapped: (() -> Void)? = nil
    let audioPlayer: AudioPlayer
    
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    private var fillerRate: Int {
        guard session.totalWords > 0 else { return 0 }
        return Int((Double(session.fillerCount) / Double(session.totalWords)) * 100)
    }
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                MetricCard(value: "\(fillerRate)%", label: "Filler rate")
                MetricCard(value: "\(session.totalWords)", label: "Total words")
                MetricCard(value: "\(session.fillerCount)", label: "Total filler", showChevron: true, action: {onFillerSummaryTapped?()})
            }
            
            AudioPlayback(audioPlayer: audioPlayer, highlightedSegments: session.highlightedSegments, slideAttempts: session as? SlideAttempt != nil ? [session as! SlideAttempt] : [])
            
            if hasPracticeButton {
                Button {
                    if let slideAttempt = session as? SlideAttempt,
                       let parent = slideAttempt.parentPresentation {
                        recordingVM.configureForPractice(
                            presentationID: parent.id,
                            slide: slideAttempt.slideNumber,
                            keynotePath: parent.keynotePath.isEmpty ? nil : parent.keynotePath,
                            firstSlide: parent.firstSlide,
                            lastSlide: parent.lastSlide
                        )
                    }
                    router.path.append(RecordingRoute.practice)
                } label: {
                    Text("Practice Again")
                        .font(.bodyMedium)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                            .fill(Color.Brand.primary))
                }
                .buttonStyle(.plain)
                .disabled(recordingVM.isBackgroundProcessing)
            }
        }
        .padding()
        .floatingCard(padding: 0)
    }
}

// MARK: - Sub-Component: Individual Metric Layout Cards
private struct MetricCard: View {
    let value: String
    let label: String
    var showChevron: Bool = false
    var action: (() -> Void)? = nil
    
    var body: some View {
        Button(action: {
            action?()
        }) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(value)
                        .font(.title2Bold)
                    
                    Text(label)
                        .font(.bodyMedium)
                        .foregroundColor(.secondary)
                }
                Spacer()
                
                if showChevron {
                    Image(systemName: Icon.rightArrow)
                        .font(.title3Regular)
                        .foregroundColor(.secondary.opacity(0.3))
                }
            }
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .floatingCardInside(padding: 10)
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    BottomTranscript(
        session: FullAttempt(),
        hasPracticeButton: true,
        audioPlayer: AudioPlayer()
    )
}
