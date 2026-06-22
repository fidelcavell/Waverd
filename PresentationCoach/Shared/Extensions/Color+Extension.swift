//
//  Color+Extension.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 05/06/26.
//

import Foundation
import SwiftUI
import AppKit
typealias PlatformColor = NSColor

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        
        guard let rgb = UInt64(hex, radix: 16) else {
            self = .black
            return
        }
        
        self.init(
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255
        )
    }
    
    static func dynamic(
        light: String,
        dark: String
    ) -> Color {
        Color(
            PlatformColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(
                    from: [.darkAqua, .aqua]
                ) == .darkAqua
                
                return PlatformColor(
                    Color(hex: isDark ? dark : light)
                )
            }
        )
    }
    
    // MARK: Brand Color
    enum Brand {
        // Primary: strong brand color
        static let primary = Color.dynamic(
            light: "#534AB7",
            dark: "#A29FFF"
        )
        
        // Secondary: accent / background
        static let secondary = Color.dynamic(
            light: "#AFA9EC",
            dark: "#5C55A6"
        )
        
        // Tertiary: subtle background / surface
        static let tertiary = Color.dynamic(
            light: "#EEEDFE",
            dark: "#1A1840"
        )
    }
    
    // MARK: Text Color
    enum Text {
        // onDefault: main text color
        static let onDefault = Color.dynamic(
            light: "#2C2C2A",
            dark: "#E8E7FF"
        )
        
        // onSuccess: success indicator text color
        static let onSuccess = Color.dynamic(
            light: "#04342C",
            dark: "#9FE1CB"
        )
        
        // onDanger: fail/danger indicator text color
        static let onDanger = Color.dynamic(
            light: "#501313",
            dark: "#F7C1C1"
        )
    }
    
    // MARK: Feedback Color
    enum Feedback {
        static let onSuccess = Color.dynamic(
            light: "#1D9E75",
            dark: "#25C48F"
        )
        
        static let onDanger = Color.dynamic(
            light: "#E24B4A",
            dark: "#F07170"
        )
    }
    
    // MARK: Surface Color
    enum Surface {
        static let background = Color.dynamic(
            light: "#FAFAFA",
            dark: "#2C2C2A"
        )
    }
    
    enum Chart {
        static let normal = Color.dynamic(
            light: "#E6E6E6",
            dark: "#E6E6E6"
        )
    }
}
