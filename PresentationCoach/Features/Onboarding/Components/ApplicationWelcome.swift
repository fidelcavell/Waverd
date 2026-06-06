//
//  ApplicationWelcomeView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 04/06/26.
//

import SwiftUI

struct ApplicationWelcomeView: View {
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            // [TODO] - Replace with actual application's logo
            Image(systemName: "person.wave.2.fill")
                .font(.largeTitle)
                .foregroundColor(.gray)
                .frame(width: 120, height: 120)
                .background(
                    RoundedRectangle(cornerRadius: 24)
                        .fill(Color(nsColor: .lightGray).opacity(0.3))
                )
            
            VStack(spacing: 12) {
                Text("Welcome to SpeechCoach")
                    .font(.largeTitle)
                    .foregroundStyle(Color.Text.onDefault)
                    .fontWeight(.bold)
                
                Text("Practice your presentations, find filler words,\nand improve your speaking confidence.")
                    .font(.body)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
            }
            
            Spacer()
        }
    }
}

#Preview {
    ApplicationWelcomeView()
}
