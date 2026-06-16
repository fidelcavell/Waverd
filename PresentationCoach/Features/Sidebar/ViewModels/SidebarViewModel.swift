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
    var slides: [SlideItem]? = nil
}

@MainActor
final class SidebarViewModel: ObservableObject {
    @Published var presentations: [PresentationFolder] = []
    
    func update(masters: [SpeechSession], slides: [SpeechSession]) {
        var newPresentations: [PresentationFolder] = []
        
        for master in masters {
            let masterSlides = slides.filter { $0.parentID == master.id }
            
            let slideItems = masterSlides.map { slide in
                SlideItem(
                    id: slide.id,
                    name: slide.title.isEmpty ? "Slide \(slide.slideNumber ?? 1)" : slide.title,
                    iconName: Icon.document,
                    status: slide.fillerCount > 1 ? .needsPractice : .good
                )
            }
            
            newPresentations.append(PresentationFolder(
                id: master.id,
                name: master.title.isEmpty ? "Untitled Presentation" : master.title,
                iconName: Icon.folder,
                slides: slideItems.isEmpty ? nil : slideItems
            ))
        }
        
        self.presentations = newPresentations
    }
}
