//
//  FloatingCardExtension.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 08/06/26.
//

import Foundation
import SwiftUI

struct FloatingCardModifier: ViewModifier {
    var innerPadding: CGFloat
    var backgroundColor: Color
    
    func body(content: Content) -> some View {
        content
            .padding(innerPadding)
            .background(backgroundColor)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(Radius.largeCornerSize)
            .shadow(color: Color.black.opacity(0.06), radius: 16, x: 0, y: 6)
    }
}

struct FloatingCardModifierInside: ViewModifier {
    var innerPadding: CGFloat
    var backgroundColor: Color
    
    func body(content: Content) -> some View {
        content
            .padding(innerPadding)
            .background(backgroundColor)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(Radius.mediumCornerSize)
            .shadow(color: Color.black.opacity(0.06), radius: 16, x: 0, y: 6)
    }
}

extension View {
    func floatingCard(padding: CGFloat = 32, backgroundColor: Color = Color(NSColor.controlBackgroundColor)) -> some View {
            self.modifier(FloatingCardModifier(innerPadding: padding, backgroundColor: backgroundColor))
    }
    
    func floatingCardInside(padding: CGFloat = 32, backgroundColor: Color = Color(NSColor.controlBackgroundColor)) -> some View {
            self.modifier(FloatingCardModifierInside(innerPadding: padding, backgroundColor: backgroundColor))
    }
    
    func highlightedTranscript(for session: TranscriptProvider) -> AttributedString {
        let segments = session.highlightedSegments
        guard !segments.isEmpty else { return AttributedString(session.transcript) }
        
        var attributed = AttributedString()
        for (index, segment) in segments.enumerated() {
            var part = AttributedString(segment.word)
            if segment.isFiller {
                part.foregroundColor = .red
                part.backgroundColor = .red.opacity(0.12)
            } else if segment.word == "[pause]" {
                part.foregroundColor = .gray
            }
            attributed.append(part)
            if index < segments.count - 1 {
                attributed.append(AttributedString(" "))
            }
        }
        
        return attributed
    }
    
    @ViewBuilder
    func gestureIf<G: Gesture>(_ condition: Bool, gesture: G) -> some View {
        if condition { self.gesture(gesture) } else { self }
    }
}
