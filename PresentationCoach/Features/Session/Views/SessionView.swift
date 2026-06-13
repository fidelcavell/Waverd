//
//  SessionView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 06/06/26.
//

import SwiftUI
import SwiftData

struct SessionView: View {
    let session: SpeechSession
    
    @Query private var topicSessions: [SpeechSession]
    @State private var audioPlayer = AudioPlayer()
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    // Tracks which slide is currently selected to display the side modal panel
    @State private var selectedSession: SpeechSession? = nil
    
    // [TEMPORARY DUMMY] - Session List
    private var dummySessions = [SpeechSession.dummyError, SpeechSession.dummySuccess, SpeechSession.dummyError]
    
    init(session: SpeechSession) {
        self.session = session
        let parentID = session.id
        _topicSessions = Query(
            filter: #Predicate<SpeechSession> {
                $0.kind == "topic" && $0.parentID == parentID
            },
            sort: \SpeechSession.topicIndex
        )
    }
    
    // Counting Filler Rate based on TotalWords and TotalFillers
    private var computedFillerRate: String {
        guard session.totalWords > 0 else { return "0%" }
        let rate = (Double(session.fillerCount) / Double(session.totalWords)) * 100
        return "\(Int(rate))%"
    }
    
    // Convert presentation's date to be more readable data
    private var formattedDisplayDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd MMM yyyy HH:mm 'WIB'"
        formatter.locale = Locale(identifier: "id_ID")
        return formatter.string(from: session.date)
    }
    
    var body: some View {
        ZStack(alignment: .trailing) {
            // MARK: - Main Content Layer
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // MARK: - Header
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(formattedDisplayDate)
                                .font(.title3Bold)
                        }
                        
                        Spacer()
                        
                        Button {
                            router.path.append(RecordingRoute.active)
                        } label: {
                            Text("Practice this section again")
                                .font(.body)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                                        .fill(Color.Brand.primary)
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(recordingVM.isBackgroundProcessing)
                    }
                    .padding(.top, 40)
                    
                    // MARK: - Metrics Card Row
                    HStack(spacing: 20) {
                        SessionMetricCard(
                            icon: Icon.fillerRate,
                            value: computedFillerRate,
                            title: "Filler rate",
                            description: "Percentage of filler words used throughout your presentation."
                        )
                        
                        SessionMetricCard(
                            icon: Icon.totalWords,
                            value: "\(session.totalWords)",
                            title: "Total words",
                            description: "Total number of words spoken during this presentation.",
                            destination: .fullTranscript
                        )
                        
                        SessionMetricCard(
                            icon: Icon.totalFillers,
                            value: "\(session.fillerCount)",
                            title: "Total fillers",
                            description: "Total filler words detected across the entire presentation."
                        )
                    }
                    
                    // MARK: - Presentation Recording Player
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Presentation Recording")
                            .font(.title3Bold)
                        
                        if session.audioFileURL != nil {
                            AudioPlaybackView(player: audioPlayer, session: session, topicSession: topicSessions)
                        }
                    }
                    
                    // MARK: - Slides Breakdown
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Details per Slide")
                            .font(.title3)
                            .bold()
                        
                        VStack(spacing: 12) {
                            ForEach(dummySessions) { slide in
                                SessionRow(session: slide)
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                                            selectedSession = slide
                                        }
                                    }
                            }
                        }
                    }
                }
                .padding(32)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            // MARK: - Dimmed Background Overlay
            if selectedSession != nil {
                Color.black.opacity(0.1)
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            selectedSession = nil
                        }
                    }
            }
            
            // MARK: - Side Modal Drawer
            if let slideToDisplay = selectedSession {
                TranscriptSidePanel(parentSession: session, selectedSession: slideToDisplay, isPresented: $selectedSession)
                    .transition(.move(edge: .trailing))
                    .zIndex(2)
            }
        }
        .background(Color.Surface.background)
        .navigationTitle(session.title)
        .onAppear {
            if let url = session.audioFileURL {
                audioPlayer.load(url: url)
            }
        }
        .onDisappear {
            if audioPlayer.isPlaying { audioPlayer.playPause() }
        }
    }
}
