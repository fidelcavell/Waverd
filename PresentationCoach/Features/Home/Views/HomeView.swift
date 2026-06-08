import SwiftData
import SwiftUI
import AppKit

enum DashboardState {
    case empty
    case inProgress
    case finished
}

struct HomeView: View {
    // MARK: - Data & Logic Anchors
    @Query(
        filter: #Predicate<SpeechSession> { $0.kind == "master" },
        sort: \SpeechSession.date,
        order: .reverse
    ) private var sessions: [SpeechSession]
    
    @StateObject private var recordingVM = RecordingViewModel()
    
    @State private var testingState: DashboardState = .inProgress
    @State private var isShowingTitlePrompt = false
    @State private var draftPresentationTitle = ""
    @State private var isShowingRecordingView = false
    
    @AppStorage("hasCompletedOnboarding")
    private var hasCompletedOnboarding = false
    
    var body: some View {
        // MARK: - Detail Canvas Column (Isolated)
        VStack(alignment: .leading, spacing: 0) {
            // Main Header Area
            HStack {
                Text("FillerGoneGone")
                    .font(.largeTitle)
                Spacer()
                
                if testingState != .empty {
                    Button(action: onAddNewRecording) {
                        Label("New Practice Session", systemImage: "plus")
                            .font(.body.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.Brand.primary)
                    .controlSize(.regular)
                    .buttonBorderShape(.capsule)
                }
            }
            .padding(.top, 20)
            .padding(.horizontal, 32)
            .padding(.bottom, 80)
            
            // State Router
            Group {
                switch testingState {
                case .empty:
                    EmptyStateView(recordingVM: recordingVM, onAddNewRecording: onAddNewRecording)
                case .inProgress:
                    InProgressStateView()
                case .finished:
                    FinishedStateView(recordingVM: recordingVM, onAddNewRecording: onAddNewRecording)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.windowBackgroundColor))
        .sheet(isPresented: $isShowingTitlePrompt) {
            PresentationTitlePrompt(
                title: $draftPresentationTitle,
                onCancel: {
                    draftPresentationTitle = ""
                    isShowingTitlePrompt = false
                },
                onSave: { title in
                    recordingVM.setPresentationTitle(title)
                    draftPresentationTitle = ""
                    isShowingTitlePrompt = false
                    isShowingRecordingView = true
                }
            )
        }
        .navigationDestination(isPresented: $isShowingRecordingView) {
            RecordingView(vm: recordingVM)
                .onDisappear {
                    isShowingRecordingView = false
                }
                .navigationBarBackButtonHidden(true)
        }
        .sheet(isPresented: Binding(
            get: { !hasCompletedOnboarding },
            set: { _ in }
        )) {
            OnboardingView()
                .interactiveDismissDisabled()
        }
    }
    
    func onAddNewRecording() {
        draftPresentationTitle = ""
        isShowingTitlePrompt = true
    }
}

// MARK: - Empty State UI Slice

private struct EmptyStateView: View {
    @ObservedObject var recordingVM: RecordingViewModel
    let onAddNewRecording: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "folder.badge.questionmark")
                .font(.system(size: 48, weight: .regular))
                .foregroundStyle(Color.Brand.primary)
                .frame(width: 120, height: 120)
                .background(Color.white)
                .clipShape(Circle())
                .shadow(color: Color.black.opacity(0.15), radius: 12, x: 0, y: 4)
            
            Text("No practice session\nin progress")
                .font(.titleRegular)
                .multilineTextAlignment(.center)
            
            Text("Record your presentation practice now\nand get clear feedback")
                .font(.bodyRegular)
                .multilineTextAlignment(.center)
            
            Button(action: onAddNewRecording) {
                Label("Start New Practice Session", systemImage: "plus")
                    .font(.bodyMedium)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.Brand.primary)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
// MARK: - In Progress UI Slice

private struct InProgressStateView: View {
    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .top, spacing: 0) {
                ScrollView {
                                    VStack(alignment: .leading, spacing: 24) {
                                        Text("Ongoing Practice")
                                            .font(.titleBold)
                                            .foregroundStyle(.secondary)

                                        // Active card
                                        VStack(alignment: .leading, spacing: 0) {
                                            // Card header
                                            HStack {
                                                Text("Pitching Client")
                                                    .font(.titleBold)
                                                Spacer()
                                                Text("26 May 2026")
                                                    .font(.bodyRegular)
                                                    .foregroundStyle(.secondary)
                                            }
                                            .padding(.horizontal, 24)
                                            .padding(.top, 24)
                                            .padding(.bottom, 16)

                                            Divider()
                                                .padding(.horizontal, 24)

                                            // Per-slide rows
                                            VStack(spacing: 0) {
                                                SlideRow(
                                                    slideName: "Slide 1",
                                                    status: .good,
                                                    fillerCount: 3
                                                )
                                                
                                                SlideRow(
                                                    slideName: "Slide 2",
                                                    status: .needsPractice,
                                                    fillerCount: 13
                                                )
                                                
                                                SlideRow(
                                                    slideName: "Slide 3",
                                                    status: .needsPractice,
                                                    fillerCount: 28
                                                )
                                            }
                                            Divider()
                                                .padding(.horizontal, 24)
                                            // Hint + CTA footer
                                            HStack(spacing: 12) {
                                                Image(systemName: "info.circle")
                                                    .foregroundStyle(.secondary)
                                                    .font(.system(size: 13))

                                                Text("This slide 2 and 3 has only been practiced once. Practicing it as many times will help you.")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                                    .fixedSize(horizontal: false, vertical: true)

                                                Spacer()

                                                Button(action: { }) {
                                                    Text("Continue Practice Slide 2")
                                                        .font(.bodyMedium)
                                                        .padding(.horizontal, 16)
                                                        .padding(.vertical, 8)
                                                }
                                                .buttonStyle(.plain)
                                                .background(Color.Brand.primary, in: Capsule())
                                                .foregroundStyle(.white)
                                            }
                                            .padding(20)
                                            .background(Color(.windowBackgroundColor).opacity(0.6))
                                        }
                                        .background(Color(NSColor.controlBackgroundColor),
                                                    in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
                                        .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
                                    }
                                    .padding(.horizontal, 32)
                                    .padding(.bottom, 40)
                                }
                                .frame(width: geo.size.width * 0.6)

                                Divider()

                                // MARK: Right column — Completed Practice
                                VStack(alignment: .leading, spacing: 24) {
                                    Text("Completed Practice")
                                        .font(.titleBold)
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 32)

                                    ScrollView {
                                        VStack(spacing: 12) {
                                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progressValue: 71, isImprovement: true,  initialFillers: 15, finalFillers: 5)
                                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progressValue: 27, isImprovement: false, initialFillers: 15, finalFillers: 27)
                                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progressValue: 71, isImprovement: true,  initialFillers: 15, finalFillers: 5)
                                        }
                                        .padding(.horizontal, 32)
                                        .padding(.bottom, 40)
                                    }
                                }
                                .frame(width: geo.size.width * 0.4)
                            }
                        }
                    }
                }

                // MARK: - Finished State

                private struct FinishedStateView: View {
                    @ObservedObject var recordingVM: RecordingViewModel
                    let onAddNewRecording: () -> Void

                    var body: some View {
                        GeometryReader { geo in
                            HStack(alignment: .top, spacing: 0) {
                                ScrollView {
                                    VStack(alignment: .leading, spacing: 32) {
                                        Text("Ongoing Practice")
                                            .font(.titleBold)
                                            .foregroundStyle(.secondary)

                                        VStack(spacing: 24) {
                                            Image(systemName: "folder.badge.questionmark")
                                                .font(.system(size: 48, weight: .regular))
                                                .symbolRenderingMode(.hierarchical)
                                                .foregroundStyle(Color.Brand.primary)
                                                .frame(width: 120, height: 120)
                                                .background(Color.white)
                                                .clipShape(Circle())
                                                .shadow(color: Color.black.opacity(0.15), radius: 12, x: 0, y: 4)

                                            VStack(spacing: 8) {
                                                Text("No practice session\nin progress")
                                                    .font(.titleRegular)
                                                    .multilineTextAlignment(.center)
                                                Text("Record your presentation practice now\nand get clear feedback")
                                                    .font(.bodyRegular)
                                                    .multilineTextAlignment(.center)
                                            }

                                            Button(action: onAddNewRecording) {
                                                Label("Start New Practice Session", systemImage: "plus")
                                                    .font(.bodyMedium)
                                                    .padding(.horizontal, 24)
                                                    .padding(.vertical, 4)
                                            }
                                            .buttonStyle(.borderedProminent)
                                            .tint(Color.Brand.primary)
                                            .buttonBorderShape(.capsule)
                                            .controlSize(.large)
                                        }
                                        .frame(maxWidth: .infinity)
                                        .padding(40)
                                        .background(Color(NSColor.controlBackgroundColor),
                                                    in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
                                        .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
                                    }
                                    .padding(.horizontal, 32)
                                    .padding(.bottom, 40)
                                    .frame(minHeight: geo.size.height)
                                }
                                .frame(width: geo.size.width * 0.6)

                                Divider()

                                VStack(alignment: .leading, spacing: 24) {
                                    HStack(alignment: .firstTextBaseline) {
                                        Text("Completed Practice")
                                            .font(.titleBold)
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Button(action: { }) {
                                            Text("View All >")
                                                .font(.title3Regular)
                                                .foregroundStyle(.secondary)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 32)

                                    ScrollView {
                                        VStack(spacing: 12) {
                                            ForEach(0..<12, id: \.self) { i in
                                                CompletedSessionCard(
                                                    title: "Biodesel Nuklir AB",
                                                    date: "26 May 2026",
                                                    progressValue: 71,
                                                    isImprovement: i % 2 == 0,
                                                    initialFillers: 15,
                                                    finalFillers: i % 2 == 0 ? 5 : 27
                                                )
                                            }
                                        }
                                        .padding(.horizontal, 32)
                                        .padding(.bottom, 40)
                                    }
                                }
                                .frame(width: geo.size.width * 0.4)
                            }
                        }
                    }
                }

                // MARK: - Slide Status

                private enum SlideStatus {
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

                // MARK: - Slide Row (replaces OverviewRow)

                private struct SlideRow: View {
                    let slideName: String
                    let status: SlideStatus
                    let fillerCount: Int

                    var body: some View {
                        HStack(spacing: 12) {
                            Text(slideName)
                                .font(.bodyRegular)

                            Spacer()

                            // Status pill
                            Label(status.label, systemImage: status.icon)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(status.color)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(status.color.opacity(0.15), in: Capsule())

                            // Filler count
                            Text("\(fillerCount) Filler")
                                .font(.bodyRegular)
                                .foregroundStyle(status == .needsPractice ? .red : .primary)
                                .frame(width: 64, alignment: .trailing)

                            Image(systemName: Icon.rightArrow)
                                .font(.bodyBold)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                    }
                }

                // MARK: - Completed Session Card

                private struct CompletedSessionCard: View {
                    let title: String
                    let date: String
                    let progressValue: Int   // e.g. 71
                    let isImprovement: Bool  // true = ↑ green, false = ↓ red
                    let initialFillers: Int
                    let finalFillers: Int

                    private var progressColor: Color { isImprovement ? .green : .red }
                    private var progressArrow: String { isImprovement ? "↑" : "↓" }

                    var body: some View {
                        HStack(spacing: 0) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 12) {
                                    Text(title)
                                        .font(.title3Regular)
                                    Text(date)
                                        .font(.bodyRegular)
                                        .foregroundStyle(.secondary)
                                }
                                HStack(spacing: 6) {
                                    Text("\(initialFillers)")
                                        .font(.title2Bold)
                                    Text("→")
                                        .font(.title2Bold)
                                        .foregroundStyle(.secondary)
                                    Text("\(finalFillers) Fillers")
                                        .font(.title2Bold)
                                }
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("PROGRESS")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundStyle(.secondary)

                                HStack(spacing: 4) {
                                    Text(progressArrow)
                                        .foregroundStyle(progressColor)

                                    Text("\(progressValue)%")
                                        .foregroundStyle(.primary)
                                }
                                .font(.title2Bold)
                            }

                            Image(systemName: Icon.rightArrow)
                                .font(.bodyBold)
                                .foregroundStyle(.tertiary)
                                .padding(.leading, 16)
                        }
                        .padding(.horizontal, 24)
                        .padding(.vertical, 20)
                        .background(Color(NSColor.controlBackgroundColor),
                                    in: RoundedRectangle(cornerRadius: Radius.mediumCornerSize))
                        .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 2)
                    }
                }

                // MARK: - Presentation Title Prompt (unchanged)

                private struct PresentationTitlePrompt: View {
                    @Binding var title: String
                    let onCancel: () -> Void
                    let onSave: (String) -> Void

                    @FocusState private var isTitleFieldFocused: Bool

                    private var trimmedTitle: String {
                        title.trimmingCharacters(in: .whitespacesAndNewlines)
                    }

                    var body: some View {
                        VStack(spacing: 22) {
                            Text("Enter your presentation title")
                                .font(.title3.weight(.semibold))
                                .multilineTextAlignment(.center)
                                .foregroundStyle(Color.Text.onDefault)
                                .frame(maxWidth: 320)

                            TextField("Title", text: $title)
                                .textFieldStyle(.roundedBorder)
                                .font(.title3)
                                .focused($isTitleFieldFocused)
                                .onSubmit(saveTitle)
                                .frame(width: 320)

                            HStack(spacing: 16) {
                                Button(action: onCancel) {
                                    Text("Cancel")
                                        .font(.headline)
                                        .frame(width: 118, height: 22)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.large)

                                Button(action: saveTitle) {
                                    Text("Save")
                                        .font(.headline)
                                        .frame(width: 118, height: 22)
                                }
                                .buttonStyle(.borderedProminent)
                                .controlSize(.large)
                                .tint(Color.Brand.primary)
                                .disabled(trimmedTitle.isEmpty)
                            }
                            .padding(.top, 4)
                        }
                        .padding(.horizontal, 30)
                        .padding(.vertical, 28)
                        .frame(width: 380)
                        .onAppear { isTitleFieldFocused = true }
                    }

                    private func saveTitle() {
                        guard !trimmedTitle.isEmpty else { return }
                        onSave(trimmedTitle)
                    }
                }


#Preview {
    HomeView()
        .modelContainer(for: SpeechSession.self, inMemory: true)
}
