//
//  OnboardingView.swift
//  PresentationCoach
//
//  Created by habil on 26/05/26.
//

import SwiftUI

struct OnboardingView: View {
    @State private var currentPage: Int = 0
    
    var body: some View {
        ZStack {
            VStack {
                Spacer()
                
                Text("Practice Better Presentation with \(Text("Wavrd").bold())")
                    .font(.title)
                    .foregroundStyle(Color.Text.onDefault)
                    .padding(.bottom, 8)
                
                Text("Wavrd works alongside Keynote to help you practice presentations, track your delivery, and identify filler words. Without changing how you present.")
                    .font(.bodyRegular)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .padding(.horizontal, 72)
                
                Spacer()
                
                HStack(spacing: 16) {
                    FeatureCard(
                        icon: Icon.mic,
                        title: "Record Your Presentation",
                        desc: "Present in Keynote while Wavrd records your speech in background"
                    )
                    FeatureCard(
                        icon: Icon.identifyDocument,
                        title: "Detect Filler Words",
                        desc: "Review your \"eee\", \"umm\", \"aaa\", and other filler words"
                    )
                    FeatureCard(
                        icon: Icon.slideKeynote,
                        title: "Review and Practice Again",
                        desc: "See which slides need improvement and practice specific sections"
                    )
                }
                .padding(.horizontal, 82)
                
                Spacer()
                
                Button {
                    UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
                } label: {
                    Text("Start Practicing")
                        .font(.bodySemibold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 32)
                        .background(
                            Capsule()
                                .fill(Color.Brand.primary)
                        )
                }
                .buttonStyle(.plain)
                .frame(width: 140)
                .padding(.bottom, 32)
            }
        }
        .frame(width: 700, height: 450)
        .background(
            RoundedRectangle(cornerRadius: Radius.largeCornerSize)
                .fill(Color.Surface.background)
                .shadow(color: .black.opacity(0.15), radius: 15, x: 0, y: 4)
        )
    }
}

@ViewBuilder
private func FeatureCard(icon: String, title: String, desc: String) -> some View {
    VStack(spacing: 8) {
        Image(systemName: icon)
            .font(.largeTitle)
            .foregroundStyle(Color.Brand.primary)
            .frame(height: 36)
        
        Text(title)
            .font(.title3)
            .fontWeight(.bold)
            .foregroundStyle(Color.Text.onDefault)
            .multilineTextAlignment(.center)
        
        Text(desc)
            .font(.body)
            .foregroundColor(.gray)
            .multilineTextAlignment(.center)
            .lineSpacing(2)
            .frame(maxHeight: .infinity, alignment: .center)
    }
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: 200)
    .background(
        RoundedRectangle(cornerRadius: Radius.largeCornerSize)
            .stroke(Color.Text.onDefault.opacity(0.1), lineWidth: 1)
    )
}

#Preview {
    OnboardingView()
}
