//
//  PresentationCoachApp.swift
//  PresentationCoach
//
//  Created by habil on 19/05/26.
//

import SwiftUI
import SwiftData

@main
struct PresentationCoachApp: App {
    var body: some Scene {
        WindowGroup {
            AppRouter()
        }
        .modelContainer(for: SpeechSession.self)
    }
}
