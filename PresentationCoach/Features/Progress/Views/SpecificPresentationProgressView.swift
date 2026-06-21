//
//  SpecificPresentationView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 08/06/26.
//

import SwiftUI
import SwiftData

struct SpecificPresentationProgressView: View {
    let presentationTitle: String
    let slide: SlideSectionData
    let parentSession: PresentationSession
    
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    @Query private var slideAttempts: [SlideAttempt]
    
    init(presentationTitle: String, slide: SlideSectionData, parentSession: PresentationSession) {
        self.presentationTitle = presentationTitle
        self.slide = slide
        self.parentSession = parentSession
        
        let masterID = parentSession.id
        self._slideAttempts = Query(filter: #Predicate<SlideAttempt> { $0.parentPresentation?.id == masterID }, sort: \SlideAttempt.date)
    }
    
    // MARK: - Dynamic Data Logic (Scoped only to THIS slide)
    private var slideSessions: [ExtendedPracticeSession] {
        slideAttempts
            .filter { $0.slideNumber == slide.slideNumber }
            .map {
                ExtendedPracticeSession(
                    id: $0.id,
                    date: $0.date,
                    totalWords: $0.totalWords,
                    totalFillers: $0.fillerCount,
                    durationInMinutes: Int(max(1, $0.duration / 60)),
                    sectionType: "Slide \($0.slideNumber)"
                )
            }
            .sorted { $0.date > $1.date } // Newest first
    }
    
    private var groupedDates: [String] {
        var dates = [String]()
        for session in slideSessions {
            let d = session.date.formatted(.dateTime.day().month())
            if !dates.contains(d) { dates.append(d) }
        }
        return dates
    }
    
    private func sessionsFor(date: String) -> [ExtendedPracticeSession] {
        slideSessions.filter { $0.date.formatted(.dateTime.day().month()) == date }
    }
    
    private func previousFillers(for session: ExtendedPracticeSession) -> Int? {
        // Because the array is sorted Newest -> Oldest, index + 1 is the previous chronological attempt
        if let index = slideSessions.firstIndex(where: { $0.id == session.id }) {
            if index + 1 < slideSessions.count {
                return slideSessions[index + 1].totalFillers
            }
        }
        return nil
    }
    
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
                    Button {
                        recordingVM.configureForPractice(presentationID: parentSession.id, slide: slide.slideNumber, keynotePath: parentSession.keynotePath.isEmpty ? nil : parentSession.keynotePath, firstSlide: parentSession.firstSlide, lastSlide: parentSession.lastSlide)
                        router.path.append(RecordingRoute.practice)
                    } label: {
                        Text("Practice this Slide")
                            .font(.bodyMedium)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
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
                
                // MARK: - LEVEL 2: Graph
                ProgressGraph(
                    parentSession: parentSession,
                    title: "Progress Practice (Slide \(slide.slideNumber))",
                    showFullPresentation: false,
                    filterBySlideNumber: slide.slideNumber,
                    showViewAllButton : false
                )
                .padding(.bottom, 32)
                
                // MARK: - LEVEL 3: History List (NEW)
                if !slideSessions.isEmpty {
                    VStack(alignment: .leading, spacing: 24) {
                        Text("Practice History")
                            .font(.titleBold)
                            .padding(.bottom, 8)
                        
                        VStack(spacing: 32) {
                            ForEach(groupedDates, id: \.self) { dateString in
                                let dateSessions = sessionsFor(date: dateString)
                                
                                VStack(alignment: .leading, spacing: 16) {
                                    // Group Header (Date)
                                    HStack {
                                        Text(dateString)
                                            .font(.titleBold)
                                        Spacer()
                                        Text("\(dateSessions.count) \(dateSessions.count == 1 ? "Session" : "Sessions")")
                                            .font(.title3Regular)
                                            .foregroundColor(.secondary)
                                    }
                                    
                                    // Rows
                                    VStack(spacing: 16) {
                                        ForEach(dateSessions) { session in
                                            let prevFillersVal = previousFillers(for: session)
                                            
                                            HistoryRowCard(
                                                session: session,
                                                previousFillers: prevFillersVal,
                                                onTap: {
                                                    if let attempt = slideAttempts.first(where: { $0.id == session.id }) {
                                                        router.navigate(to: .slideTranscript(parentSession, attempt))
                                                    }
                                                }
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                    .floatingCard(padding: 32)
                    .padding(.bottom, 32)
                }
            }
            .padding(.top, 40)
            .padding(.horizontal, 24)
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// MARK: - Specific Overview Card
private struct SpecificOverviewCard: View {
    let slide: SlideSectionData
    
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
