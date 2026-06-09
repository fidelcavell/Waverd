//
//  SidebarViewModel.swift
//  PresentationCoach
//

import Foundation
import Combine
import SwiftUI

struct SlideItem: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var iconName: String = "folder"
}

// [TEMPORARY] - Presentation Model
struct PresentationFolder: Identifiable, Hashable {
    let id = UUID()
    var name: String
    var iconName: String = "folder"
    var slides: [SlideItem]? = nil
}
@MainActor
final class SidebarViewModel: ObservableObject {
    // [TEMPORARY] - Dynamic Presentation Array
    @Published var presentations: [PresentationFolder] = [
        PresentationFolder(name: "Pitching Client", slides: [
            SlideItem(name: "Slide 1"),
            SlideItem(name: "Slide 2"),
            SlideItem(name: "Slide 3")
        ]),
        PresentationFolder(name: "Biodiesel Nuklir", slides: nil)
    ]
}
