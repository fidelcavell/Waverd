//
//  HistoryProgressView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 08/06/26.
//
import SwiftUI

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
    // MARK: - Dummy Data Setup
    static let singleSessionMock = [
        PracticeSession(date: Date(), totalFillers: 123, durationInMinutes: 20)
    ]
    
    static let multiSessionMock = [
        PracticeSession(date: Calendar.current.date(byAdding: .day, value: -6, to: Date())!, totalFillers: 123, durationInMinutes: 22),
        PracticeSession(date: Calendar.current.date(byAdding: .day, value: -1, to: Date())!, totalFillers: 43, durationInMinutes: 16),
    ]
    
    // The data driving the UI right now
    @State private var currentSessions: [PracticeSession] = Self.singleSessionMock
    
    // Dummy Data for Details per Section
        let slideDetails: [SlideSectionData] = [
            SlideSectionData(
                slideNumber: 1, practiceCount: 1, initialFillers: nil, latestFillers: 28, progressPercentage: nil, status: .needPractice, feedbackText: "This slide has only been practiced once. Practicing it as many times as Slide 3 could drastically reduce your score. Start now!",
                sessions: Self.singleSessionMock
            ),
            SlideSectionData(
                slideNumber: 2, practiceCount: 3, initialFillers: 28, latestFillers: 53, progressPercentage: -23, status: .needPractice, feedbackText: "This slide has only been practiced once. Practicing it as many times as Slide 3 could drastically reduce your score. Start now!",
                sessions: Self.multiSessionMock
            ),
            SlideSectionData(
                slideNumber: 3, practiceCount: 27, initialFillers: 28, latestFillers: 3, progressPercentage: 15, status: .doingGood, feedbackText: "Great progress! Filler decreased by 89% after 27 practice runs",
                sessions: Self.multiSessionMock
            )
        ]
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                Text("Pitching Client")
                    .font(.largeTitleBold)
                    .padding(.bottom, 40)
                
                OverviewCardsSection(sessions: currentSessions)
                    .padding(.bottom, 32)
    
                ProgressGraphSection(sessions: currentSessions)
                    .padding(.bottom, 52)
                
                DetailsPerSectionView(slides: slideDetails)
                    .padding(.bottom, 40)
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
    let slides: [SlideSectionData]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("Details per Section")
                .font(.titleBold)
            
            VStack(spacing: 24) {
                ForEach(slides) { slide in
                    SlideDetailCard(slide: slide)
                }
            }
        }
        .floatingCard(padding: 32)
    }
}

struct SlideDetailCard: View {
    let slide: SlideSectionData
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
                        
                        NavigationLink(value: AppRoute.specificPresentationProgress("Pitching Client", slide)) {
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

