//
//  SidebarViewModel.swift
//  PresentationCoach
//

import Foundation
import Combine
import SwiftUI

// [TEMPORARY] - Presentation Model
struct PresentationFolder: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var iconName: String = "folder"
}

enum SidebarItem: Hashable {
    case home
    case presentation(UUID)
}

@MainActor
final class SidebarViewModel: ObservableObject {
    // Sidebar Navigation State Tracking
    @Published var selection: SidebarItem? = .home
    
    // [TEMPORARY] - Dynamic Presentation Array
    @Published var presentations: [PresentationFolder] = [
        PresentationFolder(name: "Biodiesel Nuklir"),
        PresentationFolder(name: "Balon Energi")
    ]
}
