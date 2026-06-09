import SwiftUI
import SwiftData
import Combine

enum AppRoute: Hashable {
    case sessionDetail(SpeechSession)
    case fullTranscript
    case specificPresentationProgress(String, SlideSectionData)
}

enum RecordingRoute: Hashable {
    case active
}

@MainActor
final class Router: ObservableObject {
    @Published var path = NavigationPath()
    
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
