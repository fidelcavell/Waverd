//
//  Color+Extension.swift
//  PresentationCoach
//
//  Created by habil on 26/05/26.
//

import SwiftUI

extension Color {
    /// Equivalent to .systemGroupedBackground on iOS, standard window background on macOS.
    static var groupedBackground: Color {
#if os(iOS)
        Color(.systemGroupedBackground)
#else
        Color(.windowBackgroundColor)
#endif
    }

    /// Equivalent to .secondarySystemGroupedBackground on iOS, a slightly elevated surface on macOS.
    static var secondaryGroupedBackground: Color {
#if os(iOS)
        Color(.secondarySystemGroupedBackground)
#else
        Color(.controlBackgroundColor)
#endif
    }
    
    static var tertiaryGroupedBackground: Color {
    #if os(iOS)
        Color(.tertiarySystemGroupedBackground)
    #else
        Color(.underPageBackgroundColor)
    #endif
    }
}
