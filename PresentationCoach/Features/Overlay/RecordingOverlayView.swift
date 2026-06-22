//
//  RecordingOverlayView.swift
//  PresentationCoach
//
//  A floating overlay that appears during active recording to indicate
//  recording status and current slide progress. Positioned in the
//  top-right corner of the screen.
//

import SwiftUI

struct RecordingOverlayView: View {
    @ObservedObject var vm: RecordingViewModel
    
    /// Total number of slides in the Keynote presentation (if known).
    var totalSlides: Int?
    
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                // MARK: - Left Section: Recording Indicator + Timer
                HStack(spacing: 10) {
                    RecordingDotView()
                        .frame(width: 14, height: 14)
                    
                    Text(formattedTime)
                        .font(.system(size: 18, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: true, vertical: false)
                        .contentTransition(.numericText())
                        .animation(.easeInOut(duration: 0.15), value: vm.elapsedTime)
                }
                .padding(.leading, 18)
                .padding(.trailing, 14)
                
                // MARK: - Divider
                Rectangle()
                    .fill(.white.opacity(0.3))
                    .frame(width: 1, height: 24)
                    .padding(.horizontal, 4)
                
                // MARK: - Right Section: Slide Counter
                Text(slideText)
                    .font(.system(size: 18, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: true, vertical: false)
                    .frame(minWidth: 100, alignment: .leading)
                    .padding(.leading, 10)
                    .padding(.trailing, 18)
                    .contentTransition(.numericText())
                    .animation(.easeInOut(duration: 0.15), value: vm.keynoteSlide)
            }
            
            // MARK: - ESC Hint Text
            Text("Press ESC to Pause")
                .font(.bodyRegular)
                .foregroundStyle(.white.opacity(0.55))
                .fixedSize(horizontal: true, vertical: false)
        }
        .fixedSize()
        .padding(.vertical, 10)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.70))
        )
        .shadow(color: .black.opacity(0.25), radius: 12, x: 0, y: 4)
        .transition(.move(edge: .top).combined(with: .opacity))
    }
    
    // MARK: - Computed Properties
    
    private var formattedTime: String {
        let totalSeconds = Int(vm.elapsedTime)
        let minutes = totalSeconds / 60
        let seconds = totalSeconds % 60
        return String(format: "%02d : %02d", minutes, seconds)
    }
    
    private var slideText: String {
        guard let slide = vm.keynoteSlide else { return "Slide  --" }
        if let total = totalSlides {
            return "Slide \(String(format: "%02d", slide)) / \(String(format: "%02d", total))"
        }
        return "Slide \(String(format: "%02d", slide))"
    }
}

// MARK: - Recording Dot Animation

/// A pulsing red circle that mimics the Lottie Recording.json animation
/// without requiring the Lottie framework dependency.
private struct RecordingDotView: View {
    @State private var isPulsing = false
    
    var body: some View {
        ZStack {
            // Outer pulse ring
            Circle()
                .fill(Color(red: 0.988, green: 0.333, blue: 0.333).opacity(0.4))
                .scaleEffect(isPulsing ? 2.0 : 1.0)
                .opacity(isPulsing ? 0 : 0.6)
            
            // Core recording dot
            Circle()
                .fill(Color(red: 0.988, green: 0.333, blue: 0.333))
                .scaleEffect(isPulsing ? 1.15 : 1.0)
        }
        .onAppear {
            withAnimation(
                .easeInOut(duration: 1.2)
                .repeatForever(autoreverses: false)
            ) {
                isPulsing = true
            }
        }
    }
}

// MARK: - Preview

#Preview("Overlay — with slide") {
    ZStack {
        Color(.windowBackgroundColor)
            .ignoresSafeArea()
        
        VStack {
            HStack {
                Spacer()
                RecordingOverlayView(
                    vm: {
                        let vm = RecordingViewModel()
                        return vm
                    }(),
                    totalSlides: 12
                )
                .padding(.top, 16)
                .padding(.trailing, 20)
            }
            Spacer()
        }
    }
    .frame(width: 600, height: 400)
}
