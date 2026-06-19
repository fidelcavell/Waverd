import SwiftUI

enum SlideStatus: Hashable {
    case good
    case needsPractice
    
    var label: String {
        switch self {
        case .good:          return "Doing Good"
        case .needsPractice: return "Need Practice"
        }
    }
    
    var icon: String {
        switch self {
        case .good:          return "checkmark.circle"
        case .needsPractice: return "exclamationmark.circle"
        }
    }
    
    var color: Color {
        switch self {
        case .good:          return .green
        case .needsPractice: return .red
        }
    }
}
