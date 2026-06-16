//
//  DetailPresentationView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 11/06/26.
//

import SwiftUI
import SwiftData

struct DetailPresentationView: View {
    let parentSession: PresentationSession
    
    @Query private var topicSessions: [SlideAttempt]
    @State private var audioPlayer = AudioPlayer()
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    @State private var errorMessage: String? = nil
    @State private var showErrorAlert: Bool = false
    
    init(parentSession: PresentationSession) {
        self.parentSession = parentSession
        let parentID = parentSession.id
        _topicSessions = Query(
            filter: #Predicate<SlideAttempt> {
                $0.parentPresentation?.id == parentID
            },
            sort: \SlideAttempt.slideNumber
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
                            PresentationRow(
                                title: "Slide \(session.slideNumber)",
                                keynotePath: parentSession.keynotePath,
                                slideNumber: session.slideNumber,
                                date: session.date,
                                duration: session.duration,
                                fillerCount: session.fillerCount
                            )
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
    
    private func openPresentation(for session: SlideAttempt) {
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

        recordingVM.configureForPractice(slide: session.slideNumber, keynotePath: keynotePath)
        router.path.append(RecordingRoute.practice)
    }

    private func showKeynoteError(_ message: String) {
        errorMessage = message
        showErrorAlert = true
    }
}

#Preview {
    DetailPresentationView(
        parentSession: PresentationSession()
    )
}
