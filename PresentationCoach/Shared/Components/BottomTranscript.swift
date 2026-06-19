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
    
    var fillerRate: Int {
        guard session.totalWords > 0 else { return 0 }
        return Int((Double(session.fillerCount) / Double(session.totalWords)) * 100)
    }
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 24) {
                MetricCard(value: "\(fillerRate)%", label: "Filler rate")
                MetricCard(value: "\(session.totalWords)", label: "Total kata")
                MetricCard(value: "\(session.fillerCount)", label: "Total filler", showChevron: true, action: {onFillerSummaryTapped?()})
            }
            
            AudioPlayback(player: audioPlayer, fillerEvents: session.fillerEvents, slideAttempts: session as? SlideAttempt != nil ? [session as! SlideAttempt] : [])
            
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
    BottomTranscript(
        session: FullAttempt(),
        hasPracticeButton: true,
        audioPlayer: AudioPlayer()
    )
}
