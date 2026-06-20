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
            
            Text("Wavrd works with Keynote")
                .font(.largeTitleBold)
                .foregroundStyle(Color.Text.onDefault)
                .padding(.bottom, 8)
            
            Text("Practice in Keynote as usual. Wavrd automatically tracks your presentation and analyzes your speech")
                .font(.bodyRegular)
                .foregroundColor(.gray)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .padding(.horizontal, 64)
            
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
                        RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                            .fill(Color.Brand.primary)
                    )
            }
            .buttonStyle(.plain)
            .frame(width: 140)
            .padding(.bottom, 32)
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
