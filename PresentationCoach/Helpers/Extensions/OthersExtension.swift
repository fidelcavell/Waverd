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
    
    func body(content: Content) -> some View {
        content
            .padding(innerPadding)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(Radius.largeCornerSize)
            .shadow(color: Color.black.opacity(0.06), radius: 16, x: 0, y: 6)
    }
}

extension View {
    func floatingCard(padding: CGFloat = 32) -> some View {
        self.modifier(FloatingCardModifier(innerPadding: padding))
    }
}
