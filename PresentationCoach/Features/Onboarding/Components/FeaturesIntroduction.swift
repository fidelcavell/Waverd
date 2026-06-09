//
//  FeaturesIntroductionView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 04/06/26.
//

import SwiftUI

struct FeaturesIntroduction: View {
    var body: some View {
        VStack {
            Spacer()
            
            Text("What can you do?")
                .font(.largeTitleBold)
                .foregroundStyle(Color.Text.onDefault)
                .padding(.bottom, 8)
            
            Text("SpeechCoach comes with three main tools\nto help you become a better speaker.")
                .font(.bodyRegular)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
            
            Spacer()
            
            HStack(spacing: 16) {
                FeatureCard(
                    icon: Icon.mic,
                    title: "Record",
                    desc: "Record directly from your Mac and save your session."
                )
                FeatureCard(
                    icon: Icon.identifyDocument,
                    title: "Filler Word Detection",
                    desc: "Review your \"like\", \"uhm\", and other filler words."
                )
                FeatureCard(
                    icon: Icon.scissorsDocumnet,
                    title: "Chunking Practice",
                    desc: "Practice section by section for best results."
                )
            }
            .padding(.horizontal, 82)
            
            Spacer()
            
            Button {
                UserDefaults.standard.set(true, forKey: "hasCompletedOnboarding")
            } label: {
                Text("Get Started")
                    .font(.bodySemibold)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 32)
                    .background(
                        RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                            .fill(Color.Brand.primary)
                    )
            }
            .buttonStyle(.plain)
            .frame(width: 140)
            .padding(.bottom, 72)
        }
    }
}

@ViewBuilder
private func FeatureCard(icon: String, title: String, desc: String) -> some View {
    VStack(spacing: 8) {
        Image(systemName: icon)
            .font(.largeTitle)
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
    FeaturesIntroduction()
}
