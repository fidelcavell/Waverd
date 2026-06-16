//
//  PracticeHistoryView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 15/06/26.
//

import SwiftUI

struct PracticeHistoryView: View {
    let presentationTitle: String
    let sessions: [PracticeSession]
    
    // MARK: - Dropdown State
    @State private var selectedTimeframe = "Last 30 Days"
    @State private var selectedSection = "All Sections"
    let timeframes = ["Last 7 Days", "Last 30 Days", "All Time"]
    let sections = ["All Sections", "Full Presentation", "Slide 1", "Slide 2", "Slide 3"]
    
    // MARK: - Dynamic Data Calculators
    var totalTime: Int {
        sessions.reduce(0) { $0 + $1.durationInMinutes }
    }
    
    var firstSessionFillers: Int {
        sessions.first?.totalFillers ?? 0
    }
    
    // Automatically groups sessions by their Date string (e.g. "17 May")
    var groupedDates: [String] {
        var dates = [String]()
        for session in sessions.reversed() { // Reversed so newest is on top
            let d = session.date.formatted(.dateTime.day().month())
            if !dates.contains(d) { dates.append(d) }
        }
        return dates
    }
    
    func sessionsFor(date: String) -> [PracticeSession] {
        sessions.reversed().filter { $0.date.formatted(.dateTime.day().month()) == date }
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                
                // MARK: - Header
                HStack(alignment: .center) {
                    Text("Pitching Client - Progress Practice History")
                        .font(.largeTitleBold)
                        .padding(.leading, 16)
                    
                    Spacer()
                    
                    // Dropdowns
                    HStack(spacing: 24) {
                        Picker("", selection: $selectedTimeframe) {
                            ForEach(timeframes, id: \.self) { Text($0) }
                        }
                        .pickerStyle(.menu)
                        
                        Picker("", selection: $selectedSection) {
                            ForEach(sections, id: \.self) { Text($0) }
                        }
                        .pickerStyle(.menu)
                    }
                }
                
                // MARK: - Summary Cards
                HStack(spacing: 24) {
                    StatCard(
                        title: "Practice sessions",
                        primaryValue: "\(sessions.count)"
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
                VStack(spacing: 32) {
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
                            VStack(spacing: 12) {
                                ForEach(dateSessions) { session in
                                    HistoryRowCardView(
                                        session: session,
                                        title: presentationTitle,
                                        firstSessionFillers: firstSessionFillers,
                                        isFirstSession: session.id == sessions.first?.id
                                    )
                                }
                            }
                        }
                    }
                }
                .floatingCard(padding:32)
            }
            .padding(.top, 48)
            .padding(.horizontal, 24)
            .padding(.bottom, 40)
        }
        .background(Color(NSColor.windowBackgroundColor))
    }
}

// MARK: - Real Data Row Component
private struct HistoryRowCardView: View {
    let session: PracticeSession
    let title: String
    let firstSessionFillers: Int
    let isFirstSession: Bool
    
    var body: some View {
        HStack(spacing: 48) {
            
            // 1. Icon Background
            RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                .fill(Color.Brand.tertiary)
                .frame(width: 48, height: 48)
                .overlay(
                    Image(systemName: Icon.document)
                        .foregroundColor(Color.Brand.primary)
                        .font(.titleRegular)
                )
            
            // 2. Title & Time
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.title2Semibold)
                
                // Real time
                Text(session.date.formatted(date: .omitted, time: .shortened))
                    .font(.title2)
                    .foregroundColor(.secondary)
            }
            .padding(.leading, -24)
            
            Divider().frame(height: 48)
            
            // 3. Fillers Stat
            VStack(alignment: .center, spacing: 4) {
                Text("\(session.totalFillers)")
                    .font(.titleSemibold)
                Text("Filler")
                    .font(.title3Regular)
                    .foregroundColor(.secondary)
            }
            
            Divider().frame(height: 48)
            
            // 4. Comparison Stat
            VStack(alignment: .center, spacing: 4) {
                HStack(spacing: 8) {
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
            
            Spacer()
            
            // 5. Action Button
            Button(action: { print("View Detail tapped") }) {
                Text("View Detail")
                    .font(.bodyMedium)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Color.gray.opacity(0.1))
                    .foregroundColor(.primary)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 32)
        .frame(height: 100)
        .floatingCard(padding: 0)
    }
}
