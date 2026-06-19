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
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    @State private var errorMessage: String? = nil
    @State private var showErrorAlert: Bool = false
    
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
        ZStack {
            VStack {
                ScrollView {
                    ForEach(topicSessions, id: \.id) { session in
                        Button {
                            openPresentation(for: session)
                        } label: {
                            PresentationRow(session: session)
                        }
                    }
                }
                
                Spacer()
            }
            .padding()
        }
        .alert("Keynote Error", isPresented: $showErrorAlert, actions: {
            Button("OK", role: .cancel) { }
        }, message: {
            Text(errorMessage ?? "An unexpected error occurred.")
        })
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

        recordingVM.configureForPractice(slide: session.slideNumber ?? session.topicIndex ?? 0, keynotePath: keynotePath)
        router.path.append(RecordingRoute.practice)
    }

    private func showKeynoteError(_ message: String) {
        errorMessage = message
        showErrorAlert = true
    }
}

#Preview {
    DetailPresentationView(
        parentSession: SpeechSession()
    )
}
