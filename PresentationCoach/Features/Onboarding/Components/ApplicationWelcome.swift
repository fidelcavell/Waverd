//
//  ApplicationWelcomeView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 04/06/26.
//

import SwiftUI

struct ApplicationWelcome: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image("icon-light")
                .resizable()
                .scaledToFit()
                .frame(width: 120, height: 120)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color(nsColor: .lightGray).opacity(0.3))
                )
            
            VStack(spacing: 12) {
                Text("Practice Better Presentations with Wavrd")
                    .font(.largeTitle)
                    .foregroundStyle(Color.primary)
                    .fontWeight(.bold)
                
                Text("Wavrd works alongside Keynote to help you practice presentations, track your delivery, and identify filler words. Without changing how you present.")
                    .font(.body)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .padding(.vertical)
                    .padding(.horizontal, 64)
            }
            
            Spacer()
        }
    }
}

#Preview {
    ApplicationWelcome()
}
