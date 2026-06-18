//
//  SessionView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 06/06/26.
//

import SwiftUI
import SwiftData

struct SessionView: View {
    let session: FullAttempt
    @Query private var topicSessions: [SlideAttempt]
    
    @State private var audioPlayer = AudioPlayer()
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    // Tracks which slide is currently selected to display the side modal panel
    @State private var selectedSession: SlideAttempt? = nil
    
    init(session: FullAttempt) {
        self.session = session
        let parentID = session.id
        self._topicSessions = Query(
            filter: #Predicate<SlideAttempt> { $0.parentFullAttempt?.id == parentID },
            sort: \SlideAttempt.slideNumber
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
                        if let presentation = session.presentation {
                            recordingVM.configureForPractice(
                                presentationID: presentation.id,
                                slide: nil,
                                keynotePath: presentation.keynotePath.isEmpty ? nil : presentation.keynotePath,
                                firstSlide: presentation.firstSlide,
                                lastSlide: presentation.lastSlide
                            )
                        }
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
                        destination: .fullPresentationTranscript(session)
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
                        AudioPlayback(player: audioPlayer, fillerEvents: session.fillerEvents, slideAttempts: topicSessions)
                    }
                }
                
                // MARK: - Slides Breakdown
                VStack(alignment: .leading, spacing: 12) {
                    Text("Details per Slide")
                        .font(.title3)
                        .bold()
                    
                    VStack(spacing: 12) {
                        ForEach(topicSessions) { slide in
                            Button(action: {
                                if let presentation = session.presentation {
                                    router.navigate(to: .slideTranscript(presentation, slide))
                                }
                            }) {
                                SessionRow(session: slide)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .padding(32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.Surface.background)
        .navigationTitle(session.presentation?.title ?? "")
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
