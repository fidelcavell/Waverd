//
//  CountdownOverlayView.swift
//  PresentationCoach
//

import SwiftUI

struct CountdownOverlayView: View {
    @ObservedObject var vm: RecordingViewModel
    
    var body: some View {
        ZStack {
            if let text = vm.countdownText {
                // Semi-transparent background
                Color.black.opacity(0.3)
                    .edgesIgnoringSafeArea(.all)
                
                Text(text)
                    .font(.system(size: 150, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 5)
                    .transition(.scale.combined(with: .opacity))
                    .id(text) // force transition on text change
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: vm.countdownText)
    }
}
