//
//  WaveformNew.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 07/06/26.
//

import SwiftUI

/// A segmented presentation timeline scrubber that sizes segments based on slide timestamps and displays filler word events.
struct AudioTrack: View {
    /// Array of highlighted segments decoded from your session data model.
    let highlightedSegments: [HighlightedSegment]
    
    /// Toggled true if actively recording audio (maintains dual-purpose compliance).
    var isActive: Bool = false
    
    /// The current operational audio playback head position.
    var currentTime: TimeInterval = 0
    
    /// The absolute total run time duration length of the audio file asset.
    var duration: TimeInterval = 0
    
    /// Triggered whenever a drag or tap interaction updates the player position state.
    var onSeek: ((TimeInterval) -> Void)? = nil
    
    /// The collection of individual sub-speech data records representing each slide.
    let slideAttempts: [SlideAttempt]
    
    // MARK: - Gesture Tracking States
    @GestureState private var scrubFraction: CGFloat? = nil
    
    // MARK: - Layout Customizations
    private let trackSpacing: CGFloat = 4.0
    private let trackHeight: CGFloat = 16.0
    private let tickWidth: CGFloat = 4.0
    private let tickHeight: CGFloat = 14.0
    
    // MARK: - Computed Properties
    private var isInteractive: Bool { onSeek != nil }
    
    private var playedFraction: CGFloat {
        duration > 0 ? CGFloat(currentTime / duration) : 0
    }
    
    private var displayFraction: CGFloat { scrubFraction ?? playedFraction }
    
    private var displayTime: TimeInterval {
        scrubFraction.map { TimeInterval($0) * duration } ?? currentTime
    }
    
    // MARK: - Render Body
    var body: some View {
        let fraction = displayFraction
        let interactive = isInteractive
        let durationMax = max(1.0, duration)
        
        HStack(spacing: interactive ? 8 : 0) {
            
            Text("\(displayTime.asDurationString) / \(duration.asDurationString)")
                .foregroundStyle(.secondary)
                .font(.caption.monospacedDigit())
            
            GeometryReader { geo in
                let width = geo.size.width
                let height = geo.size.height
                
                // Layout blocks computed cleanly from your injected database collections
                let slidePacks = computeProportionalWidths(totalWidth: width, totalDuration: durationMax)
                
                ZStack(alignment: .leading) {
                    // MARK: - Layer 1: Background Structural Track Segments
                    ForEach(slidePacks) { pack in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color(.lightGray).opacity(0.2))
                            .frame(width: pack.width, height: trackHeight)
                            .offset(x: pack.offsetX, y: (height - trackHeight) / 2)
                    }
                    
                    // MARK: - Layer 2: Active Played Progress Overlay
                    ZStack(alignment: .leading) {
                        ForEach(slidePacks) { pack in
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.blue.opacity(0.18))
                                .frame(width: pack.width, height: trackHeight)
                                .offset(x: pack.offsetX, y: (height - trackHeight) / 2)
                        }
                    }
                    .mask(
                        HStack(spacing: 0) {
                            Rectangle()
                                .frame(width: width * fraction)
                            Spacer(minLength: 0)
                        }
                    )
                    
                    // MARK: - Layer 3: Red Indicator Marks for Filler Words
                    if interactive {
                        ForEach(Array(highlightedSegments.enumerated()), id: \.offset) { index, segment in
                            if segment.isFiller, let start = segment.start {
                                let progressX = CGFloat(start / durationMax)
                                let mappedX = progressX * width
                                
                                RoundedRectangle(cornerRadius: 1.5)
                                    .fill(Color.red)
                                    .frame(width: tickWidth, height: tickHeight)
                                    .position(x: mappedX, y: height / 2)
                            }
                        }
                    }
                    
                    // MARK: - Layer 4: Vertical Interactive Playhead Bar
                    if interactive {
                        let headX = (fraction * width - 1.25)
                            .clamped(to: 0 ... max(0, width - 2.5))
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(Color.primary)
                            .frame(width: 2.5, height: geo.size.height)
                            .shadow(color: .black.opacity(0.3), radius: 4, x: 0, y: 0)
                            .offset(x: headX)
                    }
                }
                .contentShape(Rectangle())
                .gestureIf(interactive, gesture:
                            DragGesture(minimumDistance: 0)
                    .updating($scrubFraction) { value, state, _ in
                        state = (value.location.x / width).clamped(to: 0 ... 1)
                    }
                    .onEnded { value in
                        let f = (value.location.x / width).clamped(to: 0 ... 1)
                        onSeek?(TimeInterval(f) * duration)
                    }
                )
            }
            .frame(height: 18)
        }
    }
    
    // MARK: - Math Proportion Calculator Engine
    private func computeProportionalWidths(totalWidth: CGFloat, totalDuration: TimeInterval) -> [SlideTrackBlock] {
        // If topicSession is empty, return exactly 1 full-width block as a fallback container
        guard !slideAttempts.isEmpty else {
            return [SlideTrackBlock(id: 0, width: totalWidth, offsetX: 0)]
        }
        
        // Extract raw duration primitives from your session array structure
        let slideDurations = slideAttempts.map { $0.duration }
        guard !slideDurations.isEmpty else { return [] }
        
        let count = slideDurations.count
        let totalSpacing = trackSpacing * CGFloat(count - 1)
        let availableWidth = max(0, totalWidth - totalSpacing)
        
        var blocks: [SlideTrackBlock] = []
        var currentOffsetX: CGFloat = 0
        
        for index in 0..<count {
            let slideDuration = max(0, slideDurations[index])
            
            // Calculate relative layout slice frame space percentage allocation
            let durationFraction = totalDuration > 0 ? CGFloat(slideDuration / totalDuration) : 0
            let calculatedWidth = durationFraction * availableWidth
            
            blocks.append(SlideTrackBlock(id: index, width: calculatedWidth, offsetX: currentOffsetX))
            
            // Advance leading edge constraints sequentially across layout space
            currentOffsetX += calculatedWidth + trackSpacing
        }
        
        return blocks
    }
}

// MARK: - Layout Supporting Data Structures
struct SlideTrackBlock: Identifiable {
    let id: Int
    let width: CGFloat
    let offsetX: CGFloat
}

// MARK: - Private Functional Extensions

private extension CGFloat {
    func clamped(to range: ClosedRange<CGFloat>) -> CGFloat {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}

// MARK: - Complete Canvas Xcode Previews
#Preview("Proportional Timeline Layout") {
    AudioTrack(
        highlightedSegments: [
            HighlightedSegment(word: "um", isFiller: true, start: 5.0, end: 5.5),
            HighlightedSegment(word: "ah", isFiller: true, start: 25.0, end: 26.0),
            HighlightedSegment(word: "like", isFiller: true, start: 75.0, end: 76.5)
        ],
        currentTime: 35,
        duration: 100, // Total presentation duration (10s + 30s + 60s)
        onSeek: { targetTime in
            print("Seeking player runtime engine thread frame window boundary: \(targetTime)s")
        },
        slideAttempts: []
    )
    .frame(width: 550, height: 60)
    .padding()
}
