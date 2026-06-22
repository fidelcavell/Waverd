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
    
    private var tipsContent: (title: String, description: String)? {
        // Only show tips for per-slide transcript
        guard session as? SlideAttempt != nil else { return nil }
        
        switch fillerRate {
        case 0...3:
            return ("Perfect delivery!", "You’ve hit the sweet spot for a natural and confident presentation. You’ve mastered this slide, let’s move on to the next one!")
        case 4...8:
            return ("You know your stuff, but you are overthinking your transitions.", "When you feel a filler word coming, use a Short Pause. Close your mouth, take a one-second breath, and continue. Silence projects confidence, fillers project hesitation.")
        case 9...15:
            return ("Your core message on this slide is getting buried under filler words.", "This usually happens when you try to memorize a script verbatim. Stop reading. Write down 3 simple bullet points, and try explaining this slide as if you were talking to a friend.")
        default:
            return ("Warning: Cognitive Overload detected.", "Stop speaking and look at your slide. The data or concept here is currently too complex for you to articulate smoothly. Simplify your slide content, break it down into smaller ideas, and re-learn the core concept before recording again.")
        }
    }
    
    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 12) {
                MetricCard(value: "\(fillerRate)%", label: "Filler rate")
                MetricCard(value: "\(session.totalWords)", label: "Total words")
                MetricCard(value: "\(session.fillerCount)", label: "Total filler", showChevron: true, action: {onFillerSummaryTapped?()})
            }
            
            if let tips = tipsContent {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tips.title)
                        .font(.bodyBold)
                        .foregroundColor(.primary)
                    
                    Text(tips.description)
                        .font(.bodyRegular)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
                .padding(.horizontal, 4)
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
