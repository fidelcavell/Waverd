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
                            openPresentation(for: session)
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
                RecordingView(vm: RecordingViewModel(shouldAutoStart: true, expectedSlide: expectedTargetSlide), isSlideRecording: true)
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
    
    private func openPresentation(for session: SpeechSession) {
        let keynotePath = parentSession.keynotePath

        guard !keynotePath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            showKeynoteError(
                "No Keynote presentation is linked to this session."
            )
            return
        }

        let fileURL = URL(fileURLWithPath: keynotePath)
        let fileManager = FileManager.default

        guard fileManager.fileExists(atPath: fileURL.path) else {
            showKeynoteError(
                """
                The Keynote file could not be found.

                It may have been moved, renamed, or deleted.

                Please reselect the presentation.
                """
            )
            return
        }

        guard fileURL.pathExtension.lowercased() == "key" else {
            showKeynoteError(
                "The selected file is not a valid Keynote presentation."
            )
            return
        }

        isOpeningKeynote = true
        expectedTargetSlide = session.topicIndex ?? 0

        keynoteMonitor.jumpToSlide(
            keynotePath: keynotePath,
            slideNumber: session.topicIndex ?? 0
        )
    }

    private func showKeynoteError(_ message: String) {
        isOpeningKeynote = false
        errorMessage = message
        showErrorAlert = true
    }
    
    // MARK: - Setup Callbacks
    private func setupMonitorCallbacks() {

        keynoteMonitor.onPlayingStateChange = { isPlaying in
            if isPlaying {
                self.isOpeningKeynote = false
                self.navigateToRecording = true
            } else {
                self.navigateToRecording = false
            }
        }

        keynoteMonitor.onPermissionDenied = {
            self.isOpeningKeynote = false
            self.errorMessage =
            "Apple Event permissions denied. Please enable them in System Settings."
            self.showErrorAlert = true
        }

        keynoteMonitor.onError = { message in
            self.isOpeningKeynote = false
            self.errorMessage = message
            self.showErrorAlert = true
        }
    }
}

#Preview {
    DetailPresentationView(
        parentSession: SpeechSession()
    )
}
