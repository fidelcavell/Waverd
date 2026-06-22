//
//  PerformanceStatus.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

// MARK: - Performance Kind

enum PerformanceKind {
    case improved(fromFillers: Int, toFillers: Int)
    case keepGoing(fillers: Int)
    case decreased(fromFillers: Int, toFillers: Int)
}

// MARK: - PerformanceStatus Modal

struct PerformanceStatus: View {
    let kind: PerformanceKind
    let hasNextSlide: Bool
    let onViewDetail: () -> Void
    let onPracticeAgain: () -> Void
    let onContinue: () -> Void

    // MARK: - Derived display properties

    private var title: String {
        switch kind {
        case .improved:  return "Excellent Improvement!"
        case .keepGoing: return "Keep Going!"
        case .decreased: return "Need More Practice"
        }
    }

    private var iconName: String {
        switch kind {
        case .improved, .keepGoing: return "checkmark.seal.fill"
        case .decreased:            return "xmark.seal.fill"
        }
    }

    private var iconColor: Color {
        switch kind {
        case .improved, .keepGoing: return .green
        case .decreased:            return .red
        }
    }

    private var badgeColor: Color {
        switch kind {
        case .improved, .keepGoing: return Color(.systemGreen).opacity(0.15)
        case .decreased:            return Color(.systemRed).opacity(0.15)
        }
    }

    private var badgeTextColor: Color {
        switch kind {
        case .improved, .keepGoing: return .green
        case .decreased:            return .red
        }
    }

    private var description: String {
        switch kind {
        case .improved(let from, let to):
            let diff = from - to
            return "You reduced \(diff) filler word\(diff == 1 ? "" : "s") in this session. Your pacing and delivery are becoming more natural."
        case .keepGoing(let fillers):
            return "Your filler count stayed at the same this time. Try slowing down and pausing briefly instead of using filler words."
        case .decreased(let from, let to):
            let diff = to - from
            return "You used more filler words in this attempt. Try focusing on slower pacing and shorter pauses."
        }
    }

    // keepGoing shows two circles with the same value (fillers → fillers)
    private var fromValue: Int {
        switch kind {
        case .improved(let f, _):  return f
        case .keepGoing(let f):    return f
        case .decreased(let f, _): return f
        }
    }

    private var toValue: Int {
        switch kind {
        case .improved(_, let t):  return t
        case .keepGoing(let f):    return f
        case .decreased(_, let t): return t
        }
    }

    // MARK: - Button layout (matches original UI param names)

    private var primaryButtonText: String {
        switch kind {
        case .improved:  return "Continue to Next Part"
        case .keepGoing: return "Practice Again"
        case .decreased: return "Practice Again"
        }
    }

    private var secondaryButtonText: String {
        // If there's no next slide, always show "Back to Overview"
        guard hasNextSlide else { return "Back to Overview" }
        switch kind {
        case .improved:  return "Practice Again"
        case .keepGoing: return "Continue to Next Part"
        case .decreased: return "Continue to Next Part"
        }
    }

    private var primaryAction: () -> Void {
        switch kind {
        case .improved:  return onContinue
        case .keepGoing: return onPracticeAgain
        case .decreased: return onPracticeAgain
        }
    }

    // MARK: - Body

    @State private var showSkipAlert = false

    var body: some View {
        VStack(spacing: 20) {
            // Icon Badge
            Image(systemName: iconName)
                .resizable()
                .frame(width: 44, height: 44)
                .foregroundColor(iconColor)
                .padding(.top, 10)

            // Title
            Text(title)
                .font(.title2)
                .bold()

            Text("Detected Filler Words")
                .font(.subheadline)
                .foregroundColor(.secondary)

            // Score Pipeline — always two circles
            HStack(spacing: 16) {
                Text("\(fromValue)")
                    .font(.title)
                    .bold()
                    .foregroundColor(badgeTextColor)
                    .frame(width: 50, height: 50)
                    .background(badgeColor)
                    .clipShape(Circle())

                Image(systemName: "arrow.right")
                    .foregroundColor(.secondary)

                Text("\(toValue)")
                    .font(.title)
                    .bold()
                    .foregroundColor(badgeTextColor)
                    .frame(width: 50, height: 50)
                    .background(badgeColor)
                    .clipShape(Circle())
            }

            // Description
            Text(description)
                .font(.body)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(4)
                .frame(height: 70)
                .padding(.horizontal, 10)

            // View Detail button
            Button("View Detail") {
                onViewDetail()
            }
            .buttonStyle(.plain)
            .foregroundColor(Color.Brand.primary)

            HStack(spacing: 12) {
                // Secondary button
                Button {
                    if !hasNextSlide {
                        // Last slide — no skip alert needed, just close
                        onContinue()
                    } else if case .decreased = kind {
                        // Need More Practice with a next slide → confirm before skipping
                        showSkipAlert = true
                    } else {
                        onContinue()
                    }
                } label: {
                    Text(secondaryButtonText)
                        .font(.bodyMedium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(Color.gray.opacity(0.25))
                        .foregroundColor(.primary)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)

                // Primary button
                Button {
                    primaryAction()
                } label: {
                    Text(primaryButtonText)
                        .font(.bodyMedium)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity)
                        .background(Color.Brand.primary)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 10)
        }
        .padding(24)
        .frame(width: 380)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color(.windowBackgroundColor))
                .shadow(color: Color.black.opacity(0.08), radius: 15, x: 0, y: 5)
        )
        .alert("Yakin ingin melewati latihan ini?", isPresented: $showSkipAlert) {
            Button("Batal", role: .cancel) { }
            Button("Lanjut") {
                onContinue()
            }
        } message: {
            Text("Performa Anda menurun dibandingkan sebelumnya. Berlatih ulang akan membantu Anda membangun tempo yang lebih baik.")
        }
    }
}

// MARK: - Preview

#Preview("Excellent Improvement — has next") {
    PerformanceStatus(
        kind: .improved(fromFillers: 99, toFillers: 15),
        hasNextSlide: true,
        onViewDetail: {},
        onPracticeAgain: {},
        onContinue: {}
    )
    .padding(42)
    .background(Color(.windowBackgroundColor))
}

#Preview("Excellent Improvement — last slide") {
    PerformanceStatus(
        kind: .improved(fromFillers: 99, toFillers: 15),
        hasNextSlide: false,
        onViewDetail: {},
        onPracticeAgain: {},
        onContinue: {}
    )
    .padding(42)
    .background(Color(.windowBackgroundColor))
}

#Preview("Keep Going") {
    PerformanceStatus(
        kind: .keepGoing(fillers: 99),
        hasNextSlide: true,
        onViewDetail: {},
        onPracticeAgain: {},
        onContinue: {}
    )
    .padding(42)
    .background(Color(.windowBackgroundColor))
}

#Preview("Need More Practice — has next") {
    PerformanceStatus(
        kind: .decreased(fromFillers: 50, toFillers: 99),
        hasNextSlide: true,
        onViewDetail: {},
        onPracticeAgain: {},
        onContinue: {}
    )
    .padding(42)
    .background(Color(.windowBackgroundColor))
}

#Preview("Need More Practice — last slide") {
    PerformanceStatus(
        kind: .decreased(fromFillers: 50, toFillers: 99),
        hasNextSlide: false,
        onViewDetail: {},
        onPracticeAgain: {},
        onContinue: {}
    )
    .padding(42)
    .background(Color(.windowBackgroundColor))
}
