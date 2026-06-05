//
//  AppRouter.swift
//  PresentationCoach
//
//  Created by habil on 26/05/26.
//

import SwiftUI

struct AppRouter: View {

    @AppStorage("hasCompletedOnboarding")
    private var hasCompletedOnboarding = false

    var body: some View {

        ZStack {
            if hasCompletedOnboarding {
                HomeView()
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal: .move(edge: .leading).combined(with: .opacity)
                    ))
            } else {
                OnboardingView()
            }

        }
        .animation(.easeInOut(duration: 0.45), value: hasCompletedOnboarding)

    }
}
