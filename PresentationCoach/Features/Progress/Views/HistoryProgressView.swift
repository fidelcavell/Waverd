//
//  HistoryProgressView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 08/06/26.
//
import SwiftUI
import SwiftData

// MARK: - Data Models
struct PracticeSession: Identifiable, Hashable {
    let id = UUID()
    let date: Date
    let totalFillers: Int
    let durationInMinutes: Int
}

struct SlideSectionData: Identifiable, Hashable {
    let id = UUID()
    let slideNumber: Int
    let practiceCount: Int
    let initialFillers: Int? // Nil if Practice Sessions = 1
    let latestFillers: Int
    let progressPercentage: Int?
    let status: SlideStatus
    let feedbackText: String
    let sessions: [PracticeSession]
    
    enum SlideStatus: Hashable {
        case needPractice
        case doingGood
    }
}

struct FullPresentationProgressView: View {
    let masterSession: SpeechSession
    
    @Query private var childSessions: [SpeechSession]
    
    init(masterSession: SpeechSession) {
        self.masterSession = masterSession
        let masterID = masterSession.id
        self._childSessions = Query(filter: #Predicate<SpeechSession> { $0.parentID == masterID }, sort: \SpeechSession.date)
    }
    
    var currentSessions: [PracticeSession] {
        let masterPractice = PracticeSession(
            date: masterSession.date,
            totalFillers: masterSession.fillerCount,
            durationInMinutes: Int(max(1, masterSession.duration / 60))
        )
        
        let fullPractices = childSessions.filter { $0.slideNumber == nil }
            .sorted { $0.date < $1.date }
            .map {
                PracticeSession(date: $0.date, totalFillers: $0.fillerCount, durationInMinutes: Int(max(1, $0.duration / 60)))
            }
        
        return [masterPractice] + fullPractices
    }
    
    // MARK: - Create each Slide's data section
    var slideDetails: [SlideSectionData] {
        let slideSessions = childSessions.filter { $0.slideNumber != nil }
        let grouped = Dictionary(grouping: slideSessions, by: { $0.slideNumber! })
        
        return grouped.map { slideNumber, sessions in
            let sorted = sessions.sorted { $0.date < $1.date }
            let practiceCount = sorted.count
            
            let initialFillers = practiceCount > 1 ? sorted.first!.fillerCount : nil
            let latestFillers = sorted.last!.fillerCount
            
            var progressPercentage: Int? = nil
            if let initial = initialFillers, initial > 0 {
                let diff = initial - latestFillers
                progressPercentage = Int((Double(diff) / Double(initial)) * 100)
            } else if let initial = initialFillers, initial == 0, latestFillers > 0 {
                progressPercentage = -100
            }
            
            let status: SlideSectionData.SlideStatus = (latestFillers <= 5 && (progressPercentage ?? 0) >= 0) ? .doingGood : .needPractice
            
            let feedbackText: String
            if practiceCount == 1 {
                feedbackText = "This slide has only been recorded once. Practicing it could help you improve your delivery."
            } else if let progress = progressPercentage, progress > 0 {
                feedbackText = "Great progress! Fillers decreased by \(progress)% after \(practiceCount) runs."
            } else {
                feedbackText = "Keep practicing! You can still reduce the number of fillers."
            }
            
            let mappedSessions = sorted.map {
                PracticeSession(date: $0.date, totalFillers: $0.fillerCount, durationInMinutes: Int(max(1, $0.duration / 60)))
            }
            
            return SlideSectionData(
                slideNumber: slideNumber,
                practiceCount: practiceCount,
                initialFillers: initialFillers,
                latestFillers: latestFillers,
                progressPercentage: progressPercentage,
                status: status,
                feedbackText: feedbackText,
                sessions: mappedSessions
            )
        }.sorted { $0.slideNumber < $1.slideNumber }
    }
    
    // MARK: - Body Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(masterSession.title.isEmpty ? "Presentation" : masterSession.title)
                    .font(.largeTitleBold)
                    .padding(.bottom, 40)
                
                OverviewCardsSection(sessions: currentSessions)
                    .padding(.bottom, 32)
    
                ProgressGraphSection(parentSession: masterSession, sessions: currentSessions)
                    .padding(.bottom, 52)
                
                if !slideDetails.isEmpty {
                    DetailsPerSectionView(parentSession: masterSession, slides: slideDetails, masterTitle: masterSession.title.isEmpty ? "Presentation" : masterSession.title)
                        .padding(.bottom, 40)
                }
            }
            .padding(.top, 40)
            .padding(.horizontal, 24)
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
}

struct OverviewCardsSection: View {
    let sessions: [PracticeSession]
    
    var totalTime: Int {
        sessions.reduce(0) { $0 + $1.durationInMinutes }
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Card 1: Improvement
            if sessions.count > 1 {
                StatCard(title: "Improvement", segments: [
                    (text: "↑", color: .green),
                    (text: " 32%", color: .primary)
                ])
            } else {
                StatCard(title: "Improvement", primaryValue: "No Data", valueColor: .gray)
            }

            // Card 2: Total Filler
            if sessions.count > 1, let first = sessions.first, let last = sessions.last {
                let isLesser = last.totalFillers < first.totalFillers
                StatCard(title: "Total Filler", segments: [
                    (text: "\(first.totalFillers) → ", color: .primary),
                    (text: "\(last.totalFillers)", color: isLesser ? .green : .red)
                ])
            } else {
                StatCard(title: "Total Filler", primaryValue: "\(sessions.first?.totalFillers ?? 0)")
            }

            // Card 3 & 4 — unchanged
            StatCard(title: "Practice Sessions", primaryValue: "\(sessions.count)")
            StatCard(title: "Total Practice Duration", primaryValue: "\(totalTime) min")
        }
    }
}

struct DetailsPerSectionView: View {
    // [TEMPORARY]
    let parentSession: SpeechSession
    
    let slides: [SlideSectionData]
    let masterTitle: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Details per Section")
                .font(.titleBold)
            
            VStack(spacing: 24) {
                ForEach(slides) { slide in
                    SlideDetailCard(parentSession: parentSession, slide: slide, masterTitle: masterTitle)
                }
            }
        }
        .floatingCard(padding: 32)
    }
}

struct SlideDetailCard: View {
    // [TEMPORARY]
    let parentSession: SpeechSession
    
    let slide: SlideSectionData
    let masterTitle: String
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 24) {
                // Thumbnail Placeholder
                RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                    .fill(Color.Brand.primary)
                    .frame(width: 160, height: 90)
                
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Slide \(slide.slideNumber)")
                            .font(.titleRegular)
                            .padding(.trailing, 16)
                        
                        // Status Badge
                        HStack (spacing: 4) {
                            Image(systemName: slide.status == .needPractice ? Icon.info : Icon.checkmark)
                                .font(.bodyMedium)
                            
                            Text(slide.status == .needPractice ? "Need Practice" : "Doing Good")
                                .font(.bodyMedium)
                        }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(slide.status == .needPractice ? Color.red.opacity(0.1) : Color.green.opacity(0.1))
                            .foregroundColor(slide.status == .needPractice ? .red : .green)
                            .cornerRadius(Radius.smallCornerSize)
                        
                        Spacer()
                        
                        NavigationLink(value: AppRoute.specificPresentationProgress(masterTitle, slide, parentSession)) {
                            Text("View Detail")
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(Color.gray.opacity(0.1))
                                .cornerRadius(Radius.mediumCornerSize)
                        }
                        .buttonStyle(.plain)

                    }
                    
                    HStack(spacing: 40) {
                        // Practice Sessions
                        VStack(alignment: .leading) {
                            Text("\(slide.practiceCount) x")
                                .font(.titleBold)
                            Text("practice session")
                                .font(.title3Regular)
                                .foregroundColor(.secondary)
                        }
                        
                        Divider().frame(height: 52)
                        
                        // Fillers State
                        VStack(alignment: .leading) {
                            if let initial = slide.initialFillers {
                                Text("\(initial) → \(slide.latestFillers)")
                                    .font(.titleBold)
                                    .foregroundColor(slide.latestFillers > initial ? .red : .green)
                            } else {
                                Text("\(slide.latestFillers)")
                                    .font(.titleBold)
                                    .foregroundColor(.red)
                            }
                            Text("fillers")
                                .font(.title3Regular)
                                .foregroundColor(.secondary)
                        }
                        
                        Divider().frame(height: 52)
                        
                        // Progress State
                        VStack(alignment: .leading) {
                            if let progress = slide.progressPercentage {
                                Text("\(progress > 0 ? "↑" : "↓") \(abs(progress))%")
                                    .font(.titleSemibold)
                                    .foregroundColor(progress > 0 ? .green : .red)
                                Text("progress")
                                    .font(.title3Regular).foregroundColor(.secondary)
                            } else {
                                Text("No data")
                                    .font(.title)
                                    .foregroundColor(.secondary)
                                Text("progress")
                                    .font(.title3Regular).foregroundColor(.secondary)
                            }
                        }
                    }
                    .padding(.top, 16)
                }
            }
            
            Divider()
            
            // Footer text and button
            HStack {
                Image(systemName: slide.status == .needPractice ? Icon.info : Icon.checkmark)
                    .foregroundColor(slide.status == .needPractice ? .red : .green)
                Text(slide.feedbackText)
                    .font(.bodyRegular)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Button{
                    router.path.append(RecordingRoute.active)
                } label: {
                    Text("Practice this Slide")
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.Brand.primary)
                        .foregroundColor(.white)
                        .cornerRadius(Radius.mediumCornerSize)
                }
                .buttonStyle(.plain)
                .disabled(recordingVM.isBackgroundProcessing)
            }
        }
        .floatingCard(padding: 32)
    }
}

