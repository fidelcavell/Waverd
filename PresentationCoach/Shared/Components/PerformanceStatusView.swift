//
//  PerformanceView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

// MARK: - [TODO] Need to recheck Performance Card more (Result Modal)
struct PerformanceStatusView: View {
    let title: String
    let iconName: String
    let iconColor: Color
    let fromValue: Int
    let toValue: Int
    let badgeColor: Color
    let badgeTextColor: Color
    let description: String
    let primaryButtonText: String
    let secondaryButtonText: String
    
    var body: some View {
        VStack(spacing: 20) {
            // Icon Badge
            Image(systemName: iconName)
                .resizable()
                .frame(width: 44, height: 44)
                .foregroundColor(iconColor)
                .padding(.top, 10)
            
            // Title
            Text(title)
                .font(.title2)
                .bold()
            
            Text("Detected Filler Words")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            // Score Pipeline
            HStack(spacing: 16) {
                Text("\(fromValue)")
                    .font(.title)
                    .bold()
                    .foregroundColor(badgeTextColor)
                    .frame(width: 50, height: 50)
                    .background(badgeColor)
                    .clipShape(Circle())
                
                Image(systemName: "arrow.right")
                    .foregroundColor(.secondary)
                
                Text("\(toValue)")
                    .font(.title)
                    .bold()
                    .foregroundColor(badgeTextColor)
                    .frame(width: 50, height: 50)
                    .background(badgeColor)
                    .clipShape(Circle())
            }
            
            // Description
            Text(description)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .frame(height: 70)
                .padding(.horizontal, 10)
            
            Button("View Detail") {
                // Action
            }
            .buttonStyle(.plain)
            .foregroundColor(.purple)
            
            HStack(spacing: 12) {
                Button {
                    // Action
                } label: {
                    Text(secondaryButtonText)
                        .font(.bodyRegular)
                        .padding(.horizontal)
                }
                
                Button {
                    // Action
                } label: {
                     Text(primaryButtonText)
                        .font(.bodyRegular)
                        .padding(.horizontal)
                }
            }
            .padding(.bottom, 10)
        }
        .padding(24)
        .frame(width: 320)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.windowBackgroundColor))
                .shadow(color: Color.black.opacity(0.08), radius: 15, x: 0, y: 5)
        )
    }
}

// MARK: - [TODO] Need to recheck Confirmation Popup Modal more
struct ConfirmationPopupView: View {
    @Binding var isPresented: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Are you sure you want to skip this practice?")
                .font(.headline)
                .fontWeight(.bold)
            
            Text("Your performance has decreased compared to before. Practicing again will help you build a better tempo.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .lineSpacing(3)
            
            HStack(spacing: 12) {
                Button("Cancel") {
                    isPresented = false
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                
                Button("Continue") {
                    isPresented = false
                }
                .tint(Color.blue) // Blue action button
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(20)
        .frame(width: 320)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(Color(.windowBackgroundColor))
                .shadow(color: Color.black.opacity(0.15), radius: 25, x: 0, y: 10)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Color(.separatorColor), lineWidth: 0.5)
        )
    }
}

#Preview("Excellent Improvement") {
    PerformanceStatusView(
        title: "Excellent Improvement",
        iconName: "checkmark.seal.fill",
        iconColor: .green,
        fromValue: 99,
        toValue: 15,
        badgeColor: Color(.systemGreen).opacity(0.15),
        badgeTextColor: .green,
        description: "You reduced 2 filler words in this section. Your pacing and delivery are becoming more natural and better.",
        primaryButtonText: "Continue to Next Part",
        secondaryButtonText: "Practice Again"
    )
    .padding(42)
    .background(Color(.windowBackgroundColor))
}

#Preview("Need More Practice") {
    PerformanceStatusView(
        title: "Need More Practice",
        iconName: "xmark.seal.fill",
        iconColor: .red,
        fromValue: 50,
        toValue: 99,
        badgeColor: Color(.systemRed).opacity(0.15),
        badgeTextColor: .red,
        description: "You used more filler words in this attempt. Try to focusing on slower pacing and shorter pauses.",
        primaryButtonText: "Practice Again",
        secondaryButtonText: "Continue to Next Part"
    )
    .padding(42)
    .background(Color(.windowBackgroundColor))
}

#Preview("Confirmation Popup") {
    ConfirmationPopupView(isPresented: .constant(true))
        .padding(42)
        .background(Color(.windowBackgroundColor))
}
