//
//  DetailPresentationView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 11/06/26.
//

import SwiftUI
import SwiftData

struct DetailPresentationView: View {
    let parentSession: SpeechSession
    
    @Query private var topicSessions: [SpeechSession]
    @State private var audioPlayer = AudioPlayer()
    @State private var keynoteMonitor = KeynoteSlideMonitor()
    
    @State private var isOpeningKeynote: Bool = false
    @State private var errorMessage: String? = nil
    @State private var showErrorAlert: Bool = false
    
    @State private var expectedTargetSlide: Int? = nil
    
    // Navigation state
    @State private var navigateToRecording: Bool = false
    
    init(parentSession: SpeechSession) {
        self.parentSession = parentSession
        let parentID = parentSession.id
        _topicSessions = Query(
            filter: #Predicate<SpeechSession> {
                $0.kind == "topic" && $0.parentID == parentID
            },
            sort: \SpeechSession.topicIndex
        )
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                VStack {
                    ForEach(topicSessions, id: \.id) { session in
                        Button {
                            isOpeningKeynote = true
                            expectedTargetSlide = session.topicIndex ?? 0
                        
                            keynoteMonitor.jumpToSlide(
                                for: session.topicIndex ?? 0,
                                filePath: parentSession.keynotePath
                            )
                        } label: {
                            PresentationRow(session: session)
                        }
                    }
                    
                    Spacer()
                }
                .padding()
                
                // --- Custom Modal Overlay ---
                if isOpeningKeynote && !keynoteMonitor.isPlaying {
                    Color.black.opacity(0.4)
                        .edgesIgnoringSafeArea(.all)
                    
                    VStack(spacing: 16) {
                        ProgressView()
                            .scaleEffect(1.2)
                        Text("Opening Keynote Presentation...")
                            .font(.headline)
                            .foregroundColor(.primary)
                        Text("Please wait while we initialize the slides.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(30)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color(.windowBackgroundColor)))
                    .shadow(radius: 10)
                    .transition(.opacity.combined(with: .scale))
                }
            }
            .navigationDestination(isPresented: $navigateToRecording) {
                RecordingView(vm: RecordingViewModel(shouldAutoStart: true))
            }
            .alert("Keynote Error", isPresented: $showErrorAlert, actions: {
                Button("OK", role: .cancel) { isOpeningKeynote = false }
            }, message: {
                Text(errorMessage ?? "An unexpected error occurred.")
            })
            .onAppear {
                setupMonitorCallbacks()
                keynoteMonitor.start()
            }
            .onDisappear {
                keynoteMonitor.stop()
            }
        }
    }
    
    // MARK: - Setup Callbacks
    private func setupMonitorCallbacks() {
        keynoteMonitor.onSlideChange = { newSlideNumber in
            print("Slide changed to \(newSlideNumber) and index: \(expectedTargetSlide ?? 99). Forcing exit.")
            //keynoteMonitor.stopPresenting()
            
//            guard let targetIndex = expectedTargetSlide else { return }
//            
//            if newSlideNumber != targetIndex {
//                keynoteMonitor.stopPresenting()
//            }
            }
        
        // Intercept the live state changing
        keynoteMonitor.onPlayingStateChange = { isPlaying in
            if isPlaying {
                // Keynote is presentation-ready! Clear loader and push view
                self.isOpeningKeynote = false
                self.navigateToRecording = true
            } else {
                // If presentation drops or exits, pop back down if needed
                self.navigateToRecording = false
            }
        }
        
        keynoteMonitor.onPermissionDenied = {
            self.isOpeningKeynote = false
            self.errorMessage = "Apple Event permissions denied. Please enable them in System Settings."
            self.showErrorAlert = true
        }
    }
}

#Preview {
    DetailPresentationView(
        parentSession: SpeechSession()
    )
}
