import SwiftUI
import SwiftData
import Combine

enum AppRoute: Hashable {
    case sessionDetail(FullAttempt)
    case fullPresentationTranscript(FullAttempt)
    case specificPresentationProgress(String, SlideSectionData, PresentationSession)
    case practiceHistory(PresentationSession, String? = nil)
    case slideTranscript(PresentationSession, SlideAttempt)
}

enum RecordingRoute: Hashable {
    case active
    case practice
}

enum SidebarItem: Hashable {
    case home
    case presentation(UUID)
    case slide(presentationID: UUID, slideNumber: Int)
}

@MainActor
final class Router: ObservableObject {
    @Published var path = NavigationPath()
    @Published var sidebarSelection: SidebarItem? = .home
    @Published var pendingSidebarSelection: SidebarItem? = nil
    
    /// Set to `true` by RecordingView when finishing a session so that
    /// FullPresentationProgressView shows the PerformanceStatus modal on
    /// first appear. Consumed (set back to false) once the modal fires.
    @Published var showPerformanceModalOnNextPresentation: Bool = false
    
    /// The slide number that was just practiced. Used by FullPresentationProgressView
    /// to compute the correct PerformanceKind and navigate to the next slide.
    /// Consumed alongside showPerformanceModalOnNextPresentation.
    @Published var lastPracticedSlideNumber: Int? = nil
    
    func navigate(to route: AppRoute) {
        path.append(route)
    }
    
    func navigateBack() {
        if !path.isEmpty {
            path.removeLast()
        }
    }
    
    func popToRoot() {
        path.removeLast(path.count)
    }
}
