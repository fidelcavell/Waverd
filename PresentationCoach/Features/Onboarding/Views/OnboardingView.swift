//
//  OnboardingView.swift
//  PresentationCoach
//
//  Created by habil on 26/05/26.
//

import SwiftUI

struct OnboardingView: View {
    var body: some View {
        Button {
            UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
        } label: {
            Text("Get Started")
        }
    }
}

#Preview {
    OnboardingView()
}
