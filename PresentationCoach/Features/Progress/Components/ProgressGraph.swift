//
//  ProgressGraph.swift
//  PresentationCoach
//

import Foundation
import SwiftUI
import SwiftData
import Charts

// MARK: - Data Models
struct ChartDataPoint: Identifiable, Hashable {
    let id: UUID
    let date: Date
    let totalFillers: Int
    let totalWords: Int
    let durationInMinutes: Int
    let sectionType: String
    let isFullPresentation: Bool
    let originalSessionID: UUID
}

struct DailySummary: Identifiable {
    let id = UUID()
    let date: Date
    let totalWords: Int
    let totalFillers: Int
    let sessionCount: Int
    
    // The amount of non-filler words (used for the grey bar)
    var normalWords: Int {
        max(0, totalWords - totalFillers)
    }
}

struct ProgressGraph: View {
    let parentSession: PresentationSession
    var title: String = "Progress Practice"
    var showFullPresentation: Bool = true
    var filterBySlideNumber: Int? = nil
    var showViewAllButton: Bool = true
    
    @EnvironmentObject var router: Router
    @EnvironmentObject var sidebarVM: SidebarViewModel
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    @Query private var fullAttempts: [FullAttempt]
    @Query private var slideAttempts: [SlideAttempt]
    
    // MARK: - Selection State
    @State private var hoveredDate: Date?
    
    init(parentSession: PresentationSession, title: String = "Progress Practice", showFullPresentation: Bool = true, filterBySlideNumber: Int? = nil, showViewAllButton: Bool = true) {
        self.parentSession = parentSession
        self.title = title
        self.showFullPresentation = showFullPresentation
        self.filterBySlideNumber = filterBySlideNumber
        self.showViewAllButton = showViewAllButton
        
        let masterID = parentSession.id
        self._fullAttempts = Query(filter: #Predicate<FullAttempt> { $0.presentation?.id == masterID }, sort: \FullAttempt.date)
        self._slideAttempts = Query(filter: #Predicate<SlideAttempt> { $0.parentPresentation?.id == masterID }, sort: \SlideAttempt.date)
    }
    
    private var allData: [ChartDataPoint] {
        var results = [ChartDataPoint]()
        
        if showFullPresentation {
            let fulls = fullAttempts.map {
                ChartDataPoint(
                    id: $0.id,
                    date: $0.date,
                    totalFillers: $0.fillerCount,
                    totalWords: $0.totalWords,
                    durationInMinutes: Int(max(1, $0.duration / 60)),
                    sectionType: "Full Presentation",
                    isFullPresentation: true,
                    originalSessionID: $0.id
                )
            }
            results.append(contentsOf: fulls)
        }
        
        var slides = slideAttempts
        if let targetSlide = filterBySlideNumber {
            slides = slides.filter { $0.slideNumber == targetSlide }
        }
        
        let slidePoints = slides.map {
            ChartDataPoint(
                id: $0.id,
                date: $0.date,
                totalFillers: $0.fillerCount,
                totalWords: $0.totalWords,
                durationInMinutes: Int(max(1, $0.duration / 60)),
                sectionType: "Slide \($0.slideNumber)",
                isFullPresentation: false,
                originalSessionID: $0.id
            )
        }
        results.append(contentsOf: slidePoints)
        
        return results.sorted { $0.date > $1.date }
    }
    
    // MARK: - Daily Aggregation
    private var dailySummaries: [DailySummary] {
        guard let firstDate = allData.last?.date, let lastDate = allData.first?.date else { return [] }
        
        let calendar = Calendar.current
        let startOfFirstDay = calendar.startOfDay(for: firstDate)
        let startOfLastDay = calendar.startOfDay(for: lastDate)
        
        var summaries: [DailySummary] = []
        var currentDate = startOfFirstDay
        
        while currentDate <= startOfLastDay {
            let sessionsOnThisDay = allData.filter { calendar.isDate($0.date, inSameDayAs: currentDate) }
            
            let totalWords = sessionsOnThisDay.reduce(0) { $0 + $1.totalWords }
            let totalFillers = sessionsOnThisDay.reduce(0) { $0 + $1.totalFillers }
            
            summaries.append(DailySummary(
                date: currentDate,
                totalWords: totalWords,
                totalFillers: totalFillers,
                sessionCount: sessionsOnThisDay.count
            ))
            
            currentDate = calendar.date(byAdding: .day, value: 1, to: currentDate)!
        }
        
        return summaries
    }
    
    private var maxWordCount: Int {
        let maxCount = dailySummaries.map { $0.totalWords }.max() ?? 100
        return maxCount == 0 ? 100 : maxCount
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            
            // MARK: - Header & View All Button
            HStack {
                Text(title)
                    .font(.titleBold)
                
                Spacer()
                
                if showViewAllButton {
                    Button {
                        let sectionArg = showFullPresentation ? nil : "Slide \(filterBySlideNumber ?? 0)"
                        router.navigate(to: .practiceHistory(parentSession, sectionArg))
                    } label: {
                        Text("View All >")
                            .font(.bodyMedium)
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            
            VStack(spacing: 0) {
                // MARK: - Custom Stacked Bar Chart
                Chart {
                    ForEach(dailySummaries) { day in
                        BarMark(
                            x: .value("Date", day.date, unit: .day),
                            y: .value("Count", day.normalWords),
                            width: .fixed(100)
                        )
                        .foregroundStyle(by: .value("Type", "Normal"))
                        
                        BarMark(
                            x: .value("Date", day.date, unit: .day),
                            y: .value("Count", day.totalFillers),
                            width: .fixed(100)
                        )
                        .foregroundStyle(by: .value("Type", "Filler"))
                    }
                    
                    if let hoveredDate,
                       let summary = dailySummaries.first(where: { Calendar.current.isDate($0.date, inSameDayAs: hoveredDate) }),
                       summary.sessionCount > 0 {

                        PointMark(
                            x: .value("Date", summary.date, unit: .day),
                            y: .value("Anchor", summary.totalWords / 2)
                        )
                        .foregroundStyle(Color.clear)
                        .annotation(position: .trailing, spacing: 12) {
                                TooltipView(summary: summary)
                        }
                    }
                }
                .chartXSelection(value: $hoveredDate)
                .chartForegroundStyleScale([
                    "Normal": Color.Chart.normal,
                    "Filler": Color.red
                ])
                .chartLegend(.hidden)
                .chartYScale(domain: 0...Int(Double(maxWordCount) * 1.3))
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.day().month(), centered: true)
                            .font(.bodyMedium)
                            .offset(y: 8)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { _ in
                        AxisGridLine()
                        AxisValueLabel()
                        .font(.bodyMedium)
                        .offset(x: -12)
                    }
                }
                .frame(height: 300)
                .padding()
                
                // MARK: - Custom Legend
                HStack(spacing: 32) {
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(Color.gray.opacity(0.2))
                            .frame(width: 20, height: 20)
                        
                        Text("Word Count")
                            .font(.bodyMedium)
                            .foregroundColor(.primary)
                    }
                    
                    HStack(spacing: 8) {
                        Rectangle()
                            .fill(Color.red)
                            .frame(width: 20, height: 20)
                        
                        Text("Filler Rate")
                            .font(.bodyMedium)
                            .foregroundColor(.primary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 16)
                
            }
            .padding(.horizontal, 16)
            .floatingCard(padding: 16)
        }
    }
    
    // MARK: - Extracted Tooltip View
    @ViewBuilder
    private func TooltipView(summary: DailySummary) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(summary.date.formatted(.dateTime.day().month()))
                .font(.bodyBold)
            
            HStack(spacing: 8) {
                Text("\(summary.totalWords)")
                    .font(.bodyBold)
                    .foregroundColor(.secondary)
                Text("Words spoken")
                    .font(.bodyRegular)
                    .foregroundColor(.secondary)
            }
            HStack(spacing: 8) {
                Text("\(summary.totalFillers)")
                    .font(.bodyBold)
                    .foregroundColor(.secondary)
                Text("Filler words")
                    .font(.bodyRegular)
                    .foregroundColor(.secondary)
            }
            HStack(spacing: 8) {
                Text("\(summary.sessionCount)x")
                    .font(.bodyBold)
                    .foregroundColor(.secondary)
                Text("Practice sessions")
                    .font(.bodyRegular)
                    .foregroundColor(.secondary)
            }
        }
        .padding(12)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
        .shadow(color: .black.opacity(0.1), radius: 6, y: 2)
    }
}

