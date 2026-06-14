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
    }

extension View {
    func floatingCardInside(padding: CGFloat = 32, backgroundColor: Color = Color(NSColor.controlBackgroundColor)) -> some View {
            self.modifier(FloatingCardModifierInside(innerPadding: padding, backgroundColor: backgroundColor))
        }
    }
