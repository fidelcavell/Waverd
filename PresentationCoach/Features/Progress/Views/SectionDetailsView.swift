//
//  SpecificPresentationView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 08/06/26.
//

import SwiftUI

struct SpecificOverviewCardsSection: View {
    let slide: SlideSectionData
    
    // We still calculate total time dynamically from the slide's specific sessions
    var totalTime: Int {
        slide.sessions.reduce(0) { $0 + $1.durationInMinutes }
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Card 1: Practice Sessions (Bound to Slide Data)
            StatCard(title: "Practice sessions", primaryValue: "\(slide.practiceCount)", secondaryValue: nil)
            
            // Card 2: Total Time (Bound to Slide Sessions)
            StatCard(title: "Total time", primaryValue: "\(totalTime)", secondaryValue: "min")
            
            // Card 3: Total Filler (Bound to Slide Data)
            if let initial = slide.initialFillers {
                StatCard(title: "Total filler", primaryValue: "\(initial) → \(slide.latestFillers)", secondaryValue: nil)
            } else {
                StatCard(title: "Total filler", primaryValue: "\(slide.latestFillers)", secondaryValue: nil)
            }
            
            // Card 4: Progress Percentage (Bound to Slide Data with Dynamic Colors)
            if let progress = slide.progressPercentage {
                StatCard(
                    title: "First session vs now",
                    primaryValue: "\(progress > 0 ? "↑" : "↓") \(abs(progress))%",
                    secondaryValue: nil,
                    valueColor: progress > 0 ? .green : .red
                )
            } else {
                StatCard(title: "First session vs now", primaryValue: "No Data", secondaryValue: nil, valueColor: .gray)
            }
        }
    }
}

struct SpecificPresentationProgressView: View {
    let presentationTitle: String
    let slide: SlideSectionData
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
                        router.path.append(RecordingRoute.active)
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
                SpecificOverviewCardsSection(slide: slide)
                    .padding(.bottom, 32)
                
                // MARK: - LEVEL 2: Graph & Session History
                ProgressGraphSection(
                    sessions: slide.sessions,
                    title: "Progress Practice (Slide \(slide.slideNumber))"
                )
                .padding(.bottom, 52)
            }
            .padding(.top, 40)
            .padding(.horizontal, 24)
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
}
