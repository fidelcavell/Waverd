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
