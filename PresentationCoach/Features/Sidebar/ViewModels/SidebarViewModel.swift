//
//  SidebarViewModel.swift
//  PresentationCoach
//

import Foundation
import Combine
import SwiftUI

struct SlideItem: Identifiable, Hashable {
    var id: String { "\(presentationID)-\(slideNumber)" }
    let presentationID: UUID
    let slideNumber: Int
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
            
            let grouped = Dictionary(grouping: masterSlides, by: { $0.slideNumber })
            
            let slideItems = grouped.map { slideNumber, attempts -> SlideItem in
                let sorted = attempts.sorted { $0.date < $1.date }
                let latest = sorted.last!
                return SlideItem(
                    presentationID: master.id,
                    slideNumber: slideNumber,
                    name: "Slide \(slideNumber)",
                    iconName: Icon.document,
                    status: latest.fillerCount > 1 ? .needsPractice : .good
                )
            }.sorted { $0.slideNumber < $1.slideNumber }
            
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
