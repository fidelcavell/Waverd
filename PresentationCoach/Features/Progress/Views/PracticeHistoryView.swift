//
//  PracticeHistoryView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 15/06/26.
//

import SwiftData
import SwiftUI

// MARK: - Updated Data Model
struct ExtendedPracticeSession: Identifiable, Hashable {
    let id: UUID
    let date: Date
    let totalWords: Int
    let totalFillers: Int
    let durationInMinutes: Int
    let sectionType: String
}

struct PracticeHistoryView: View {
    let masterSession: PresentationSession
    
    @Query private var fullAttempts: [FullAttempt]
    @Query private var slideAttempts: [SlideAttempt]
    
    @EnvironmentObject var router: Router
    
    // MARK: - Dropdown State
    @State private var selectedTimeframe = "Last 30 Days"
    @State private var selectedSection: String
    private let isSpecificSection: Bool
    let timeframes = ["Last 7 Days", "Last 30 Days", "All Time"]
    
    init(masterSession: PresentationSession, initialSection: String? = nil) {
        self.masterSession = masterSession
        let masterID = masterSession.id
        self._fullAttempts = Query(filter: #Predicate<FullAttempt> { $0.presentation?.id == masterID }, sort: \FullAttempt.date)
        self._slideAttempts = Query(filter: #Predicate<SlideAttempt> { $0.parentPresentation?.id == masterID }, sort: \SlideAttempt.date)
        
        self._selectedSection = State(initialValue: initialSection ?? "All Sections")
        self.isSpecificSection = initialSection != nil
    }
    
    private var presentationTitle: String {
        masterSession.title.isEmpty ? "Presentation" : masterSession.title
    }
    
    // MARK: - Dynamic Data Calculators
    
    private var rawSessions: [ExtendedPracticeSession] {
        let fulls = fullAttempts.map {
            ExtendedPracticeSession(
                id: $0.id,
                date: $0.date,
                totalWords: $0.totalWords,
                totalFillers: $0.fillerCount,
                durationInMinutes: Int(max(1, $0.duration / 60)),
                sectionType: "Full Presentation"
            )
        }
        
        let slides = slideAttempts.map {
            ExtendedPracticeSession(
                id: $0.id,
                date: $0.date,
                totalWords: $0.totalWords, //
                totalFillers: $0.fillerCount,
                durationInMinutes: Int(max(1, $0.duration / 60)),
                sectionType: "Slide \($0.slideNumber)"
            )
        }
        
        // Sorted Newest -> Oldest
        return (fulls + slides).sorted { $0.date > $1.date }
    }
    
    private var sections: [String] {
        let slideNumbers = Set(slideAttempts.map { $0.slideNumber }).sorted()
        var list = ["All Sections", "Full Presentation"]
        for num in slideNumbers {
            list.append("Slide \(num)")
        }
        return list
    }
    
    private var filteredSessions: [ExtendedPracticeSession] {
        rawSessions.filter { session in
            // Filter timeframe
            var withinTimeframe = true
            let now = Date()
            if selectedTimeframe == "Last 7 Days", let cutoff = Calendar.current.date(byAdding: .day, value: -7, to: now) {
                withinTimeframe = session.date >= cutoff
            } else if selectedTimeframe == "Last 30 Days", let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: now) {
                withinTimeframe = session.date >= cutoff
            }
            
            // Filter section
            var matchesSection = true
            if selectedSection != "All Sections" {
                matchesSection = session.sectionType == selectedSection
            }
            
            return withinTimeframe && matchesSection
        }
    }
    
    private var totalTime: Int {
        filteredSessions.reduce(0) { $0 + $1.durationInMinutes }
    }
    
    private var groupedDates: [String] {
        var dates = [String]()
        for session in filteredSessions {
            let d = session.date.formatted(.dateTime.day().month())
            if !dates.contains(d) { dates.append(d) }
        }
        return dates
    }
    
    private func sessionsFor(date: String) -> [ExtendedPracticeSession] {
        filteredSessions.filter { $0.date.formatted(.dateTime.day().month()) == date }
    }
    
    private func previousFillers(for session: ExtendedPracticeSession) -> Int? {
        let allOfSameType = rawSessions.filter { $0.sectionType == session.sectionType }
        
        if let index = allOfSameType.firstIndex(where: { $0.id == session.id }) {
            // Because it is sorted Newest -> Oldest, the chronologically PREVIOUS session is at index + 1
            if index + 1 < allOfSameType.count {
                return allOfSameType[index + 1].totalFillers
            }
        }
        return nil
    }
    
    var body: some View {
        
        VStack(alignment: .leading, spacing: 32) {
            
            // MARK: - Header
            HStack(alignment: .center) {
                let suffixTitle = isSpecificSection ? "\(selectedSection) Practice History" : "Progress Practice History"
                Text("\(presentationTitle) - \(suffixTitle)")
                    .font(.largeTitleBold)
                    .padding(.leading, 16)
                
                Spacer()
                
                // Dropdowns
                HStack(spacing: 24) {
                    Picker("", selection: $selectedTimeframe) {
                        ForEach(timeframes, id: \.self) { Text($0) }
                    }
                    .pickerStyle(.menu)
                    
                    if !isSpecificSection {
                        Picker("", selection: $selectedSection) {
                            ForEach(sections, id: \.self) { Text($0) }
                        }
                        .pickerStyle(.menu)
                    }
                }
            }
            
            // MARK: - Summary Cards
            HStack(spacing: 24) {
                StatCard(
                    title: "Practice sessions",
                    primaryValue: "\(filteredSessions.count)"
                )
                
                StatCard(
                    title: "Total practice time",
                    segments: [
                        (text: "\(totalTime)", color: .primary),
                        (text: " min", color: .primary)
                    ]
                )
            }
            
            // MARK: - Grouped Dynamic List
            ScrollView {
                VStack(spacing: 32) {
                    if filteredSessions.isEmpty {
                        Text("No sessions found for the selected filters.")
                            .font(.body)
                            .foregroundColor(.secondary)
                            .padding(.top, 40)
                            .frame(maxWidth: .infinity, alignment: .center)
                    } else {
                        ForEach(groupedDates, id: \.self) { dateString in
                            let dateSessions = sessionsFor(date: dateString)
                            
                            VStack(alignment: .leading, spacing: 16) {
                                // Group Header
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
                                                if session.sectionType == "Full Presentation" {
                                                    if let attempt = fullAttempts.first(where: { $0.id == session.id }) {
                                                        router.navigate(to: .sessionDetail(attempt))
                                                    }
                                                } else {
                                                    if let attempt = slideAttempts.first(where: { $0.id == session.id }) {
                                                        router.navigate(to: .slideTranscript(masterSession, attempt))
                                                    }
                                                }
                                            }
                                        )
                                    }
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                }
            }
            .floatingCard(padding: 32)
        }
        .padding(.top, 48)
        .padding(.horizontal, 24)
        .padding(.bottom, 40)
        
        .background(Color(NSColor.windowBackgroundColor))
        .onAppear {
            if !sections.contains(selectedSection) {
                selectedSection = "All Sections"
            }
        }
        .onChange(of: sections) { _, newSections in
            if !newSections.contains(selectedSection) {
                selectedSection = "All Sections"
            }
        }
    }
}
