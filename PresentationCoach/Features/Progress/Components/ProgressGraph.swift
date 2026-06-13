//
//  ChartProgress.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 09/06/26.
//

import Foundation
import SwiftUI
import Charts

struct ProgressGraphSection: View {
    let sessions: [PracticeSession]
    var title: String = "Progress Practice (Full Presentation)"
    @EnvironmentObject var router: Router
    @EnvironmentObject var sidebarVM: SidebarViewModel
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.titleBold)
            
            VStack(spacing: 0) {
                // The Chart
                if sessions.count > 1 {
                    Chart {
                        ForEach(sessions) { session in
                            let dateCategory = session.date.formatted(.dateTime.day().month())
                            
                            // 1. The Filled Background (The Gradient Area)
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
                            
                            // 2. Top Line
                            LineMark(
                                x: .value("Date", dateCategory),
                                y: .value("Fillers", session.totalFillers)
                            )
                            .foregroundStyle(Color.Brand.primary)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                            
                            // 3. The Dots & Text Labels
                            PointMark(
                                x: .value("Date", dateCategory),
                                y: .value("Fillers", session.totalFillers)
                            )
                            .symbol(Circle())
                            .symbolSize(150)
                            .foregroundStyle(Color.Brand.primary)
                            .annotation(position: .top, spacing: 12) {
                                Text("\(session.totalFillers)")
                                    .font(.titleBold)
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
                } else {
                    // Empty State (1 Practice Session Only)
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
                }
                
//                Divider().padding(.vertical, 16)
                
                // Scrollable Rows
                ScrollView {
                    VStack(spacing: 16) {
                        ForEach(sessions.reversed()) { session in
                            Button {
                                if let presentation = sidebarVM.presentations.first(where: { $0.name == "Pitching Client" }),
                                   let slide = presentation.slides?.first {
                                    router.sidebarSelection = .slide(presentationID: presentation.id, slideID: slide.id)
                                    router.path.removeLast(router.path.count)
                                }
                            } label: {
                                HStack {
                                    Text(session.date, format: .dateTime.day().month())
                                        .font(.title2)
                                    Spacer()
                                    Text("\(session.totalFillers)")
                                        .font(.largeTitleBold)
                                    Text("Filler")
                                        .font(.title3Regular)
                                        .foregroundColor(.secondary)
                                        .padding(.leading, 16)
                                    Image(systemName: Icon.progressArrow)
                                        .font(.title2)
                                        .foregroundColor(.secondary)
                                        .padding(.leading, 24)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            
                            Divider()
                        }
                    }
                }
                .frame(maxHeight: 200) // Caps 4 Row
                
                // Practice Again Button
                VStack {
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
                    .padding(.top, 16)
                    .disabled(recordingVM.isBackgroundProcessing)
                }
                .padding(.top, 16)
                .frame(maxWidth: .infinity)
            }
            .floatingCard(padding: 32)
        }
    }
}
