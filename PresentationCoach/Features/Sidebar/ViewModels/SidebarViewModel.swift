//
//  SidebarViewModel.swift
//  PresentationCoach
//

import Foundation
import Combine
import SwiftUI

struct SlideItem: Identifiable, Hashable {
    let id: UUID
    var name: String
    var iconName: String
    var status: SlideStatus
}

struct PresentationFolder: Identifiable, Hashable {
    let id: UUID
    var name: String
    var iconName: String
    var isPinned: Bool
    var slides: [SlideItem]? = nil
}

@MainActor
final class SidebarViewModel: ObservableObject {
    @Published var presentations: [PresentationFolder] = []
    
    func update(masters: [PresentationSession], slides: [SlideAttempt]) {
        var newPresentations: [PresentationFolder] = []
        
        for master in masters {
            let masterSlides = slides.filter { $0.parentPresentation?.id == master.id }
            
            let slideItems = masterSlides.map { slide in
                SlideItem(
                    id: slide.id,
                    name: "Slide \(slide.slideNumber)",
                    iconName: Icon.document,
                    status: slide.fillerCount > 1 ? .needsPractice : .good
                )
            }
            
            newPresentations.append(PresentationFolder(
                id: master.id,
                name: master.title.isEmpty ? "Untitled Presentation" : master.title,
                iconName: Icon.folder,
                isPinned: master.isPinned,
                slides: slideItems.isEmpty ? nil : slideItems
            ))
        }
        
        let pinned = newPresentations.filter { $0.isPinned }
        let unpinned = newPresentations.filter { !$0.isPinned }
        self.presentations = pinned + unpinned
    }
}
