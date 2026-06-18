//
//  SpecificPresentationView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 08/06/26.
//

import SwiftUI

struct SpecificPresentationProgressView: View {
    let presentationTitle: String
    let slide: SlideSectionData
    
    // [TEMPORARY]
    let parentSession: PresentationSession
    
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // MARK: - Custom Header
                HStack {
                    Text("\(presentationTitle) - Slide \(slide.slideNumber)")
                        .font(.largeTitleBold)
                        .padding(.leading, 16)
                    
                    Spacer()
                    
                    // Top Right Action Button
                    Button{
                        recordingVM.configureForPractice(presentationID: parentSession.id, slide: slide.slideNumber, keynotePath: parentSession.keynotePath.isEmpty ? nil : parentSession.keynotePath, firstSlide: parentSession.firstSlide, lastSlide: parentSession.lastSlide)
                        router.path.append(RecordingRoute.practice)
                    } label: {
                        Text("Practice Again")
                            .font(.bodyBold)
                            .padding(.horizontal, 24)
                            .padding(.vertical, 12)
                            .background(Color.Brand.primary)
                            .foregroundColor(.white)
                            .cornerRadius(Radius.largeCornerSize)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 16)
                    .disabled(recordingVM.isBackgroundProcessing)
                }
                .padding(.bottom, 40)
                
                // MARK: - LEVEL 1: Overview Cards
                SpecificOverviewCard(slide: slide)
                    .padding(.bottom, 32)
                
                // MARK: - LEVEL 2: Graph & Session History
                ProgressGraph(
                    parentSession: parentSession,
                    title: "Progress Practice (Slide \(slide.slideNumber))",
                    showFullPresentation: false,
                    filterBySlideNumber: slide.slideNumber
                )
                .padding(.bottom, 52)
            }
            .padding(.top, 40)
            .padding(.horizontal, 24)
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
}

private struct SpecificOverviewCard: View {
    let slide: SlideSectionData
    
    // We still calculate total time dynamically from the slide's specific sessions
    var totalTime: Int {
        slide.sessions.reduce(0) { $0 + $1.durationInMinutes }
    }
    
    var body: some View {
        HStack(spacing: 16) {
            
            // Card 1: Progress Percentage
            if let progress = slide.progressPercentage {
                let isUp = progress > 0
                StatCard(title: "Improvement", segments: [
                    (text: isUp ? "↑" : "↓", color: isUp ? .green : .red),
                    (text: " \(abs(progress))%", color: .primary)
                ])
            } else {
                StatCard(title: "Improvement", primaryValue: "No Data", valueColor: .gray)
            }
            
            // Card 2: Total Filler
            if let initial = slide.initialFillers {
                let isLesser = slide.latestFillers < initial
                StatCard(title: "Total Filler", segments: [
                    (text: "\(initial) → ", color: .primary),
                    (text: "\(slide.latestFillers)", color: isLesser ? .green : .red)
                ])
            } else {
                StatCard(title: "Total Filler", primaryValue: "\(slide.latestFillers)")
            }
            
            // Card 3: Practice Sessions
            StatCard(title: "Practice Sessions", primaryValue: "\(slide.practiceCount)")

            // Card 4: Total Time
            StatCard(title: "Total Practice Duration", primaryValue: "\(totalTime) min")



        }
    }
}
