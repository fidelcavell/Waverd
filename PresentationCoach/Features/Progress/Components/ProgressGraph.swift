//
//  ProgressGraph.swift
//  PresentationCoach
//

import Foundation
import SwiftUI
import Charts

struct ProgressGraphSection: View {
    // [TEMPORARY]
    let parentSession: PresentationSession
    
    let sessions: [PracticeSession]
    var title: String = "Progress Practice"
    @EnvironmentObject var router: Router
    @EnvironmentObject var sidebarVM: SidebarViewModel
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    // MARK: - Selection State
    @State private var selectedSessionID: UUID?
    @State private var selectedDateStr: String?
    
    // Hardcode
    var cardSubtitle: String {
        if title.contains("Full Presentation") {
            return "Full Present"
        } else if let start = title.lastIndex(of: "("), let end = title.lastIndex(of: ")") {
            let inner = title[title.index(after: start)..<end]
            return String(inner)
        }
        return "Practice"
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            
            // MARK: - Header & View All Button
            HStack {
                Text(title)
                    .font(.titleBold)
                
                Spacer()
                
                Button(action: {
                    router.navigate(to: .practiceHistory(title, sessions))
                }) {
                    Text("View All >")
                        .font(.bodyMedium)
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            
            VStack(spacing: 0) {
                if sessions.count > 1 {
                    // MARK: - Multi-Session State (Chart + Carousel)
                    Chart {
                        ForEach(sessions) { session in
                            let dateCategory = session.date.formatted(.dateTime.day().month())
                            let isSelected = selectedSessionID == session.id
                            
                            AreaMark(
                                x: .value("Date", dateCategory),
                                y: .value("Fillers", session.totalFillers)
                            )
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [Color.Brand.tertiary.opacity(0.3), Color.Brand.tertiary.opacity(0.0)],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            
                            LineMark(
                                x: .value("Date", dateCategory),
                                y: .value("Fillers", session.totalFillers)
                            )
                            .foregroundStyle(Color.Brand.primary)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            
                            PointMark(
                                x: .value("Date", dateCategory),
                                y: .value("Fillers", session.totalFillers)
                            )
                            .symbol(Circle())
                            .symbolSize(isSelected ? 300 : 100)
                            .foregroundStyle(Color.Brand.primary)
                            .annotation(position: .top, spacing: isSelected ? 16 : 12) {
                                Text("\(session.totalFillers)")
                                    .font(isSelected ? .titleBold : .bodyBold)
                                    .opacity(isSelected ? 1.0 : 0.6)
                            }
                        }
                    }
                    .chartOverlay { proxy in
                        GeometryReader { geometry in
                            Rectangle()
                                .fill(Color.clear)
                                .contentShape(Rectangle())
                                .onTapGesture { location in
                                    // 1. Find out which X coordinate the user clicked
                                    if let clickedDateStr = proxy.value(atX: location.x, as: String.self) {
                                        
                                        // 2. Find the matching session for that clicked date
                                        if let session = sessions.first(where: { $0.date.formatted(.dateTime.day().month()) == clickedDateStr }) {
                                            
                                            // 3. Update the UI with a smooth animation
                                            withAnimation(.easeInOut(duration: 0.2)) {
                                                selectedSessionID = session.id
                                                selectedDateStr = clickedDateStr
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
                                .offset(y:8)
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
                    .frame(height: 200)
                    .padding()
                    
                    Divider().padding(.vertical, 16)
                    
                    // MARK: - Interactive Card Slider
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 16) {
                            let firstSessionFillers = sessions.first?.totalFillers ?? 0
                            let firstSessionID = sessions.first?.id
                            
                            ForEach(sessions.reversed()) { session in
                                SessionCardView(
                                    session: session,
                                    firstSessionFillers: firstSessionFillers,
                                    isFirstSession: session.id == firstSessionID,
                                    isSelected: selectedSessionID == session.id,
                                    subtitle: cardSubtitle
                                )
                                .onTapGesture {
                                    withAnimation(.easeInOut(duration: 0.2)) {
                                        selectedSessionID = session.id
                                        selectedDateStr = session.date.formatted(.dateTime.day().month())
                                    }
                                }
                            }
                        }
                        .padding(.horizontal, 4)
                    }
                    
                    PracticeAgainButton()
                        .padding(.top, 24)
                    
                } else {
                    // MARK: - 1 Session State (No Chart)
                    VStack(spacing: 0) {
                        VStack(spacing: 12) {
                            Text("Chart Not Available Yet")
                                .font(.bodyBold)
                            
                            Image(systemName: Icon.graph)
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
                            if let session = sessions.first {
                                NavigationLink {
                                    if let firstAttempt = parentSession.fullAttempts.sorted(by: { $0.date < $1.date }).first {
                                        SessionView(session: firstAttempt)
                                    } else {
                                        Text("No Session Details Available")
                                    }
                                } label: {
                                    SessionCardView(
                                        session: session,
                                        firstSessionFillers: session.totalFillers,
                                        isFirstSession: true,
                                        isSelected: false,
                                        subtitle: cardSubtitle
                                    )
                                }
                            }
                            
                            VStack(spacing: 8) {
                                Text("Mulai latihanmu")
                                    .font(.title2)
                                Text("Rekam presentasi dan lihat bagaimana filler words,\njeda, dan penyampaianmu berkembang di setiap sesi")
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
            // Default select the latest session when the view loads
            if let last = sessions.last {
                selectedSessionID = last.id
                selectedDateStr = last.date.formatted(.dateTime.day().month())
            }
        }
    }
    
    // MARK: - Reusable Button Component
    @ViewBuilder
    func PracticeAgainButton() -> some View {
        Button{
            router.path.append(RecordingRoute.active)
        } label: {
            Text("Practice Again")
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color.Brand.primary)
                .foregroundColor(.white)
                .cornerRadius(Radius.largeCornerSize)
        }
        .buttonStyle(.plain)
        .frame(width: 350)
        .disabled(recordingVM.isBackgroundProcessing)
    }
}

// MARK: - New Sub-Component: Session Card
struct SessionCardView: View {
    let session: PracticeSession
    let firstSessionFillers: Int
    let isFirstSession: Bool
    let isSelected: Bool
    let subtitle: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                Text(session.date, format: .dateTime.day().month())
                    .font(.title2Bold)
                
                Spacer()
                
                HStack(spacing: 8) {
                    if isFirstSession {
                        Image(systemName: Icon.min).foregroundColor(.secondary).font(.title2)
                    } else if session.totalFillers > firstSessionFillers {
                        Image(systemName: Icon.arrowUp).foregroundColor(.red).font(.title2)
                    } else if session.totalFillers < firstSessionFillers {
                        Image(systemName: Icon.arrowDown).foregroundColor(.green).font(.title2)
                    } else {
                        Image(systemName: Icon.min).foregroundColor(.secondary).font(.title2)
                    }
                    
                    Text("\(session.totalFillers)")
                        .font(.titleRegular)
                }
            }
            
            HStack {
                Text(subtitle)
                    .font(.title2)
                    .foregroundColor(.secondary)
                Spacer()
                Text("Filler")
                    .font(.bodyRegular)
                    .foregroundColor(.secondary)
            }
        }
        .padding(24)
        .frame(width: 220, height: 96)
        .background(isSelected ? Color.Brand.tertiary : Color.clear)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(Radius.mediumCornerSize)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                .stroke(isSelected ? Color.Brand.tertiary : Color.gray.opacity(0.1), lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}
