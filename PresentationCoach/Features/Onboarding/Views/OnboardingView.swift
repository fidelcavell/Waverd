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
        ZStack(alignment: .bottom) {
            // --- Main Container ---
            ZStack {
                ForEach(0...1, id: \.self) { index in
                    if currentPage == index {
                        Group {
                            if currentPage == 0  {
                                ApplicationWelcomeView()
                            } else {
                                FeaturesIntroductionView()
                            }
                        }
                        .transition(.asymmetric(
                            insertion: .move(edge: currentPage == 0 ? .trailing : .trailing).combined(with: .opacity),
                            removal: .move(edge: currentPage == 0 ? .trailing : .trailing).combined(with: .opacity)
                        ))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
        }
        .frame(width: 700, height: 450)
        .background(
            RoundedRectangle(cornerRadius: Radius.largeCornerSize)
                .fill(Color.Surface.background)
                .shadow(color: .black.opacity(0.15), radius: 15, x: 0, y: 4)
        )
        
        // --- Arrow Navigation Overlays ---
        .overlay(alignment: .leading) {
            if currentPage > 0 {
                navigationArrow(directionLeft: true) {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                        currentPage -= 1
                    }
                }
                .padding(.leading)
            }
        }
        .overlay(alignment: .trailing) {
            if currentPage < 1 {
                navigationArrow(directionLeft: false) {
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.82)) {
                        currentPage += 1
                    }
                }
                .padding(.trailing)
            }
        }
    }
    
    @ViewBuilder
    private func navigationArrow(directionLeft: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: directionLeft ? Icons.leftArrow : Icons.rightArrow)
                .foregroundStyle(Color.Brand.primary)
                .fontWeight(.bold)
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(.white)
                        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    OnboardingView()
}
