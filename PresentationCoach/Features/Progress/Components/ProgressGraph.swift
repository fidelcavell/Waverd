//
//  ProgressGraph.swift
//  PresentationCoach
//

import Foundation
import SwiftUI
import SwiftData
import Charts

struct ChartDataPoint: Identifiable, Hashable {
    let id: UUID
    let date: Date
    let totalFillers: Int
    let durationInMinutes: Int
    let sectionType: String
    let isFullPresentation: Bool
    let originalSessionID: UUID
}

struct ProgressGraph: View {
    let parentSession: PresentationSession
    var title: String = "Progress Practice"
    var showFullPresentation: Bool = true
    var filterBySlideNumber: Int? = nil
    
    @EnvironmentObject var router: Router
    @EnvironmentObject var sidebarVM: SidebarViewModel
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    @Query private var fullAttempts: [FullAttempt]
    @Query private var slideAttempts: [SlideAttempt]
    
    // MARK: - Selection State
    @State private var selectedSessionID: UUID?
    
    init(parentSession: PresentationSession, title: String = "Progress Practice", showFullPresentation: Bool = true, filterBySlideNumber: Int? = nil) {
        self.parentSession = parentSession
        self.title = title
        self.showFullPresentation = showFullPresentation
        self.filterBySlideNumber = filterBySlideNumber
        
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
                durationInMinutes: Int(max(1, $0.duration / 60)),
                sectionType: "Slide \($0.slideNumber)",
                isFullPresentation: false,
                originalSessionID: $0.id
            )
        }
        results.append(contentsOf: slidePoints)
        
        return results.sorted { $0.date > $1.date } // Newest first
    }
    
    private var firstSessionFillers: [String: Int] {
        var dict = [String: Int]()
        let grouped = Dictionary(grouping: allData, by: { $0.sectionType })
        for (key, values) in grouped {
            if let first = values.last {
                dict[key] = first.totalFillers
            }
        }
        return dict
    }
    
    private var colorMapping: [String: Color] {
        var dict: [String: Color] = [:]
        if showFullPresentation {
            dict["Full Presentation"] = Color.Brand.primary
        }
        let defaultColors: [Color] = [.blue, .green, .orange, .pink, .cyan, .teal]
        let slideNumbers = Set(slideAttempts.map { $0.slideNumber }).sorted()
        
        for (i, num) in slideNumbers.enumerated() {
            dict["Slide \(num)"] = defaultColors[i % defaultColors.count]
        }
        return dict
    }
    
    private func colorForSection(_ section: String) -> Color {
        colorMapping[section] ?? .gray
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            
            // MARK: - Header & View All Button
            HStack {
                Text(title)
                    .font(.titleBold)
                
                Spacer()
                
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
            
            VStack(spacing: 0) {
                if allData.count > 1 {
                    // MARK: - Multi-Series Chart
                    Chart {
                        ForEach(allData.sorted { $0.date < $1.date }) { dataPoint in
                            let dateCategory = dataPoint.date.formatted(.dateTime.day().month())
                            let isSelected = selectedSessionID == dataPoint.originalSessionID
                            
                            if dataPoint.isFullPresentation {
                                AreaMark(
                                    x: .value("Date", dateCategory),
                                    y: .value("Fillers", dataPoint.totalFillers)
                                )
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [Color.Brand.primary.opacity(0.2), Color.Brand.primary.opacity(0.0)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                            }
                            
                            LineMark(
                                x: .value("Date", dateCategory),
                                y: .value("Fillers", dataPoint.totalFillers)
                            )
                            .foregroundStyle(by: .value("Section", dataPoint.sectionType))
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            
                            PointMark(
                                x: .value("Date", dateCategory),
                                y: .value("Fillers", dataPoint.totalFillers)
                            )
                            .foregroundStyle(by: .value("Section", dataPoint.sectionType))
                            .symbol(Circle())
                            .symbolSize(isSelected ? 200 : 80)
                            .annotation(position: .top, spacing: isSelected ? 12 : 8) {
                                Text("\(dataPoint.totalFillers)")
                                    .font(isSelected ? .titleBold : .bodyBold)
                                    .opacity(isSelected ? 1.0 : 0.8)
                                    .foregroundColor(colorForSection(dataPoint.sectionType))
                            }
                        }
                    }
                    .chartForegroundStyleScale(
                        domain: Array(colorMapping.keys).sorted(),
                        range: Array(colorMapping.keys).sorted().map { colorMapping[$0]! }
                    )
                    .chartLegend(position: .bottom, spacing: 20)
                    .chartOverlay { proxy in
                        GeometryReader { geometry in
                            Rectangle()
                                .fill(Color.clear)
                                .contentShape(Rectangle())
                                .onTapGesture { location in
                                    if let clickedDateStr = proxy.value(atX: location.x, as: String.self) {
                                        if let session = allData.first(where: { $0.date.formatted(.dateTime.day().month()) == clickedDateStr }) {
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                selectedSessionID = session.originalSessionID
                                            }
                                        }
                                    }
                                }
                        }
                    }
                    .chartXAxis {
                        AxisMarks(position: .bottom, values: .automatic) { value in
                            AxisValueLabel()
                                .font(.bodyMedium)
                                .offset(y: 8)
                        }
                    }
                    .chartYAxis {
                        AxisMarks(position: .leading, values: .automatic) { value in
                            AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [5]))
                            AxisValueLabel()
                                .font(.bodyMedium)
                                .offset(x: -12)
                        }
                    }
                    .frame(height: 250)
                    .padding()
                    
                    Divider().padding(.vertical, 16)
                    
                    // MARK: - Interactive Card Slider
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            let firstFillersDict = firstSessionFillers
                            
                            ForEach(allData) { dataPoint in
                                let isSelected = selectedSessionID == dataPoint.originalSessionID
                                let baseline = firstFillersDict[dataPoint.sectionType] ?? 0
                                let isFirst = dataPoint.id == allData.filter { $0.sectionType == dataPoint.sectionType }.last?.id
                                
                                MultiSessionCard(
                                    dataPoint: dataPoint,
                                    firstSessionFillers: baseline,
                                    isFirstSession: isFirst,
                                    isSelected: isSelected
                                )
                                .onHover { isHovered in
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        if isHovered {
                                            selectedSessionID = dataPoint.originalSessionID
                                        } else if selectedSessionID == dataPoint.originalSessionID {
                                            selectedSessionID = nil
                                        }
                                    }
                                }
                                .onTapGesture {
                                    if dataPoint.isFullPresentation {
                                        if let attempt = fullAttempts.first(where: { $0.id == dataPoint.originalSessionID }) {
                                            router.navigate(to: .sessionDetail(attempt))
                                        }
                                    } else {
                                        if let attempt = slideAttempts.first(where: { $0.id == dataPoint.originalSessionID }) {
                                            router.navigate(to: .slideTranscript(parentSession, attempt))
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                        .padding(.bottom, 8)
                    }
                    
                    PracticeAgainButton()
                        .padding(.top, 24)
                    
                } else {
                    // MARK: - 1 Session State (No Chart)
                    VStack(spacing: 0) {
                        VStack(spacing: 12) {
                            Text("Chart Not Available Yet")
                                .font(.bodyBold)
                            
                            Image(systemName: "chart.bar")
                                .font(.system(size: 48))
                                .foregroundColor(.secondary.opacity(0.3))
                            
                            Text("Complete one more practice session to see\nyour filler word progress here.")
                                .font(.bodyRegular)
                                .foregroundColor(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(height: 200)
                        .frame(maxWidth: .infinity)
                        .padding()
                        
                        Divider().padding(.vertical, 16)
                    
                        VStack(spacing: 32) {
                            if let firstData = allData.first {
                                MultiSessionCard(
                                    dataPoint: firstData,
                                    firstSessionFillers: firstData.totalFillers,
                                    isFirstSession: true,
                                    isSelected: false
                                )
                            }
                            
                            VStack(spacing: 8) {
                                Text("Start your practice")
                                    .font(.title2)
                                Text("Record presentations and see how your filler words, pauses and delivery develop with each session")
                                    .font(.bodyRegular)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            
                            PracticeAgainButton()
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                    }
                }
            }
            .floatingCard(padding: 32)
        }
        .onAppear {
            // No default hover state
        }
    }
    
    // MARK: - Reusable Button Component
    @ViewBuilder
    func PracticeAgainButton() -> some View {
        Button {
            recordingVM.configureForPractice(presentationID: parentSession.id, slide: showFullPresentation ? nil : filterBySlideNumber, keynotePath: parentSession.keynotePath.isEmpty ? nil : parentSession.keynotePath, firstSlide: parentSession.firstSlide, lastSlide: parentSession.lastSlide)
            if showFullPresentation {
                router.path.append(RecordingRoute.active)
            } else {
                router.path.append(RecordingRoute.practice)
            }
        } label: {
            Text("Practice Again")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.Brand.primary)
                .foregroundColor(.white)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
        .frame(width: 350)
        .disabled(recordingVM.isBackgroundProcessing)
    }
}

// MARK: - Multi-Session Card Component
private struct MultiSessionCard: View {
    let dataPoint: ChartDataPoint
    let firstSessionFillers: Int
    let isFirstSession: Bool
    let isSelected: Bool
    
    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(dataPoint.date.formatted(.dateTime.day().month()))
                    .font(.headline)
                    .foregroundColor(.primary)
                Text(dataPoint.sectionType)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                HStack(spacing: 4) {
                    if isFirstSession {
                        Image(systemName: "minus")
                            .foregroundColor(.secondary)
                            .font(.caption)
                    } else if dataPoint.totalFillers > firstSessionFillers {
                        Image(systemName: "arrow.up")
                            .foregroundColor(.red)
                            .font(.caption)
                    } else if dataPoint.totalFillers < firstSessionFillers {
                        Image(systemName: "arrow.down")
                            .foregroundColor(.green)
                            .font(.caption)
                    } else {
                        Image(systemName: "minus")
                            .foregroundColor(.secondary)
                            .font(.caption)
                    }
                    
                    Text("\(dataPoint.totalFillers)")
                        .font(.title2.weight(.semibold))
                        .foregroundColor(.primary)
                }
                
                Text("Filler")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .frame(width: 200)
        .background(isSelected ? Color.Brand.primary.opacity(0.1) : Color(NSColor.controlBackgroundColor))
        .cornerRadius(16)
        .shadow(color: Color.black.opacity(isSelected ? 0.08 : 0.05), radius: isSelected ? 6 : 4, y: 2)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(isSelected ? Color.Brand.primary.opacity(0.3) : Color.clear, lineWidth: 1)
        )
    }
}
