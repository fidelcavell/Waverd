//
//  PracticeHistoryView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 15/06/26.
//

import SwiftData
import SwiftUI

struct ExtendedPracticeSession: Identifiable, Hashable {
    let id: UUID
    let date: Date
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
                totalFillers: $0.fillerCount,
                durationInMinutes: Int(max(1, $0.duration / 60)),
                sectionType: "Full Presentation"
            )
        }
        
        let slides = slideAttempts.map {
            ExtendedPracticeSession(
                id: $0.id,
                date: $0.date,
                totalFillers: $0.fillerCount,
                durationInMinutes: Int(max(1, $0.duration / 60)),
                sectionType: "Slide \($0.slideNumber)"
            )
        }
        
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
    
    private func firstFillers(for session: ExtendedPracticeSession) -> Int {
        let allOfSameType = rawSessions.filter { $0.sectionType == session.sectionType }
        return allOfSameType.last?.totalFillers ?? 0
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
                                        let firstFillersVal = firstFillers(for: session)
                                        HistoryRowCard(
                                            session: session,
                                            firstSessionFillers: firstFillersVal,
                                            isFirstSession: session.id == rawSessions.filter { $0.sectionType == session.sectionType }.last?.id,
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

// MARK: - Responsive Real Data Row Component
private struct HistoryRowCard: View {
    let session: ExtendedPracticeSession
    let firstSessionFillers: Int
    let isFirstSession: Bool
    var onTap: () -> Void
    
    var body: some View {
        HStack(spacing: 0) {
            
            // Icon Background
            RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                .fill(Color.Brand.tertiary)
                .frame(width: 48, height: 48)
                .overlay(
                    Image(systemName: session.sectionType == "Full Presentation" ? Icon.document : "square")
                        .foregroundColor(Color.Brand.primary)
                        .font(.titleRegular)
                )
                .layoutPriority(1)
            
            Spacer(minLength: 12)
            
            // Title & Time
            VStack(alignment: .leading, spacing: 8) {
                Text(session.sectionType)
                    .font(.title2Semibold)
                    .lineLimit(1)
                
                Text(session.date.formatted(date: .omitted, time: .shortened))
                    .font(.title2)
                    .foregroundColor(.secondary)
            }
            .frame(minWidth: 80, maxWidth: 160, alignment: .leading)
            
            Spacer(minLength: 12)
            
            Divider().frame(height: 48)
            
            Spacer(minLength: 12)
            
            // Fillers Stat
            VStack(alignment: .center, spacing: 4) {
                Text("\(session.totalFillers)")
                    .font(.titleSemibold)
                Text("Filler")
                    .font(.title3Regular)
                    .foregroundColor(.secondary)
            }
            .frame(minWidth: 45, maxWidth: 70)
            
            Spacer(minLength: 12)
            
            Divider().frame(height: 48)
            
            Spacer(minLength: 12)
            
            // Comparison Stat
            VStack(alignment: .center, spacing: 4) {
                HStack(spacing: 4) {
                    if isFirstSession {
                        Image(systemName: Icon.min).foregroundColor(.secondary)
                    } else if session.totalFillers > firstSessionFillers {
                        Image(systemName: Icon.arrowUp).foregroundColor(.red)
                    } else if session.totalFillers < firstSessionFillers {
                        Image(systemName: Icon.arrowDown).foregroundColor(.green)
                    } else {
                        Image(systemName: Icon.min).foregroundColor(.secondary)
                    }
                    
                    let percentage: Int = {
                        if firstSessionFillers > 0 {
                            let diff = firstSessionFillers - session.totalFillers
                            return Int((Double(diff) / Double(firstSessionFillers)) * 100)
                        } else if firstSessionFillers == 0 && session.totalFillers > 0 {
                            return -100
                        }
                        return 0
                    }()
                    
                    Text("\(abs(percentage))%")
                        .font(.titleSemibold)
                }
                Text("Improved")
                    .font(.title3Regular)
                    .foregroundColor(.secondary)
            }
            .frame(minWidth: 65, maxWidth: 110)
            
            Spacer(minLength: 16)
            
            // Action Button
            Button(action: onTap) {
                Text("View Detail")
                    .font(.bodyMedium)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.gray.opacity(0.1))
                    .foregroundColor(.primary)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
            .layoutPriority(1)
        }
        .padding(.horizontal, 20)
        .frame(height: 100)
        .floatingCard(padding: 0)
    }
}
