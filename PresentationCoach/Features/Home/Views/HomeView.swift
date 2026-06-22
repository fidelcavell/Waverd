import SwiftData
import SwiftUI
import AppKit

struct HomeView: View {
    // MARK: - Data & Logic Anchors
    @Query(
        sort: \PresentationSession.createdAt,
        order: .reverse
    ) private var sessions: [PresentationSession]
    
    @Query(
        sort: \SlideAttempt.date,
        order: .reverse
    ) private var slideAttempts: [SlideAttempt]
    
    @ObservedObject var recordingVM: RecordingViewModel
    @State private var isShowingTitlePrompt = false
    @State private var draftPresentationTitle = ""
    @EnvironmentObject var router: Router
    
    @AppStorage("hasCompletedOnboarding")
    private var hasCompletedOnboarding = false
    
    var body: some View {
        // MARK: - Detail Canvas Column (Isolated)
        VStack(alignment: .leading, spacing: 0) {
            // Main Header Area
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Wavrd")
                        .font(.largeTitle)
                    Spacer()
                    
                    if !sessions.isEmpty {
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
                        .disabled(recordingVM.isBackgroundProcessing)
                    }
                }
                
            }
            .padding(.top, 20)
            .padding(.horizontal, 32)
            .padding(.bottom, 60)
            
            // State Router
            Group {
                let completedSessions = sessions.filter { !$0.fullAttempts.isEmpty }
                let ongoingSessions = sessions.filter { session in
                    session.latestFullAttempt?.slideAttempts.contains { $0.fillerCount > 3 } ?? false
                }
                
                if sessions.isEmpty {
                    EmptyStateView(recordingVM: recordingVM, onAddNewRecording: onAddNewRecording)
                } else if let ongoing = ongoingSessions.first {
                    InProgressStateView(
                        recordingVM: recordingVM,
                        ongoingSession: ongoing,
                        slideAttempts: slideAttempts.filter { $0.parentPresentation?.id == ongoing.id },
                        completedSessions: completedSessions
                    )
                } else {
                    FinishedStateView(
                        recordingVM: recordingVM,
                        completedSessions: completedSessions,
                        onAddNewRecording: onAddNewRecording
                    )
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
                    recordingVM.configureForMasterSession(title: title)
                    draftPresentationTitle = ""
                    isShowingTitlePrompt = false
                    router.path.append(RecordingRoute.active)
                }
            )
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
        guard !recordingVM.isBackgroundProcessing else { return }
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
            Image(systemName: Icon.emptyFolder)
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
            .disabled(recordingVM.isBackgroundProcessing)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - In Progress UI Slice
private struct InProgressStateView: View {
    @EnvironmentObject var router: Router
    @EnvironmentObject var sidebarVM: SidebarViewModel
    @ObservedObject var recordingVM: RecordingViewModel
    
    let ongoingSession: PresentationSession
    let slideAttempts: [SlideAttempt]
    let completedSessions: [PresentationSession]
    
    private var uniqueSlideAttempts: [SlideAttempt] {
        // Group by slideNumber and take the latest one
        let grouped = Dictionary(grouping: slideAttempts, by: { $0.slideNumber })
        return grouped.values.compactMap { attempts in
            attempts.sorted(by: { $0.date > $1.date }).first
        }.sorted(by: { $0.slideNumber < $1.slideNumber })
    }
    
    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 24) {
                    PracticeSectionHeader(
                        icon: "clock",
                        title: "Ongoing Practice",
                        description: "Some slides still need more practice"
                    )
                    
                    ScrollView {
                        // Active card
                        VStack(alignment: .leading) {
                            HStack {
                                Text(ongoingSession.title.isEmpty ? "Untitled Presentation" : ongoingSession.title)
                                    .font(.titleBold)
                                
                                Spacer()

                                Text(ongoingSession.createdAt, format: .dateTime.day().month().year())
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
                                if uniqueSlideAttempts.isEmpty {
                                    Text("No slides practiced yet.")
                                        .font(.bodyRegular)
                                        .foregroundStyle(.secondary)
                                        .padding(.vertical, 16)
                                } else {
                                    ForEach(uniqueSlideAttempts) { attempt in
                                        SlideRow(
                                            slideName: "Slide \(attempt.slideNumber)",
                                            status: attempt.fillerCount > 3 ? .needsPractice : .good,
                                            fillerCount: attempt.fillerCount,
                                            presentationID: ongoingSession.id,
                                            slideNumber: attempt.slideNumber
                                        )
                                    }
                                }
                            }
                            
                            Divider()
                                .padding(.horizontal, 24)
                            
                            // [TODO] - Need to re-adjust with real data
                            HStack(spacing: 12) {
                                Image(systemName: "info.circle")
                                    .foregroundStyle(.secondary)
                                    .font(.system(size: 13))
                                
                                let slidesNeedingPractice = uniqueSlideAttempts.filter { $0.fillerCount > 1 }
                                let slideNumbersStr: String = {
                                    let nums = slidesNeedingPractice.map { String($0.slideNumber) }
                                    if nums.isEmpty { return "" }
                                    if nums.count == 1 { return nums[0] }
                                    if nums.count == 2 { return nums.joined(separator: " and ") }
                                    return nums.dropLast().joined(separator: ", ") + ", and " + nums.last!
                                }()
                                
                                let hintText = slidesNeedingPractice.isEmpty 
                                    ? "Great job! Your practiced slides are looking good." 
                                    : "This slide \(slideNumbersStr) needs more practice. Practicing it as many times will help you."
                                
                                Text(hintText)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                
                                Spacer()
                                
                                Button {
                                    let targetSlide = slidesNeedingPractice.first ?? uniqueSlideAttempts.first
                                    
                                    if let slide = targetSlide {
                                        recordingVM.configureForPractice(
                                            presentationID: ongoingSession.id,
                                            slide: slide.slideNumber,
                                            keynotePath: ongoingSession.keynotePath.isEmpty ? nil : ongoingSession.keynotePath,
                                            firstSlide: ongoingSession.firstSlide,
                                            lastSlide: ongoingSession.lastSlide
                                        )
                                        router.sidebarSelection = .slide(presentationID: ongoingSession.id, slideNumber: slide.slideNumber)
                                        router.path.removeLast(router.path.count)
                                        // Per-slide → use .practice so isSlideRecording = true in RecordingView
                                        print("[HomeView] per-slide practice, slide: \(slide.slideNumber) → .practice route")
                                        Task {
                                            try? await Task.sleep(nanoseconds: 350_000_000)
                                            router.path.append(RecordingRoute.practice)
                                        }
                                    } else {
                                        recordingVM.configureForPractice(
                                            presentationID: ongoingSession.id,
                                            slide: nil,
                                            keynotePath: ongoingSession.keynotePath.isEmpty ? nil : ongoingSession.keynotePath,
                                            firstSlide: ongoingSession.firstSlide,
                                            lastSlide: ongoingSession.lastSlide
                                        )
                                        router.sidebarSelection = .presentation(ongoingSession.id)
                                        router.path.removeLast(router.path.count)
                                        // Full presentation → use .active
                                        print("[HomeView] full-presentation practice → .active route")
                                        Task {
                                            try? await Task.sleep(nanoseconds: 350_000_000)
                                            router.path.append(RecordingRoute.active)
                                        }
                                    }
                                } label: {
                                    if let target = slidesNeedingPractice.first {
                                        Text("Continue Practice Slide \(target.slideNumber)")
                                    } else {
                                        Text("Continue Practice")
                                    }
                                }
                                .font(.bodyMedium)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .buttonStyle(.plain)
                                .background(Color.Brand.primary, in: Capsule())
                                .foregroundStyle(.white)
                                .disabled(recordingVM.isBackgroundProcessing)
                            }
                            .padding(20)
                            .background(Color(.windowBackgroundColor).opacity(0.6))
                        }
                        .background(Color(NSColor.controlBackgroundColor),
                                    in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
                        .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
                        
                    }
                    .frame(width: geo.size.width * 0.6)
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 40)
                
                Divider()
                
                // MARK: Right column — Completed Practice
                VStack(alignment: .leading, spacing: 24) {
                    PracticeSectionHeader(
                        icon: "checkmark.circle",
                        title: "Completed Practice",
                        description: "All slides are performing well"
                    )
                    .padding(.horizontal, 32)
                    
                    ScrollView {
                        if completedSessions.isEmpty {
                            VStack(alignment: .center , spacing: 12) {
                                Spacer().frame(height: 40)
                                Image(systemName: "clock.arrow.circlepath")
                                    .font(.system(size: 32))
                                    .foregroundStyle(.tertiary)
                                Text("No completed practice sessions yet")
                                    .font(.bodyRegular)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.horizontal, 32)
                        } else {
                            VStack(spacing: 12) {
                                ForEach(completedSessions) { session in
                                    CompletedSessionCardWrapper(session: session)
                                }
                            }
                            .padding(.horizontal, 32)
                            .padding(.bottom, 40)
                        }
                    }
                }
                .frame(maxWidth: geo.size.width > 600 ? geo.size.width * 0.4 : .infinity)
            }
        }
    }
}

// MARK: - Practice Section Header
private struct PracticeSectionHeader: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .center, spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Color.Brand.primary)
                .frame(width: 52, height: 52)
                .background(
                    Color.Brand.primary.opacity(0.12),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.titleBold)
                    .foregroundStyle(.primary)
                
                Text(description)
                    .font(.bodyRegular)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
// MARK: - Finished State

private struct FinishedStateView: View {
    @ObservedObject var recordingVM: RecordingViewModel
    let completedSessions: [PresentationSession]
    let onAddNewRecording: () -> Void
    
    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 24) {
                    PracticeSectionHeader(
                        icon: "clock.arrow.circlepath",
                        title: "Ongoing Practice",
                        description: "No active practice session right now"
                    )
                    .padding(.horizontal, 32)
                    
                    VStack(spacing: 24) {
                        Spacer()
                        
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
                        .disabled(recordingVM.isBackgroundProcessing)
                        
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(40)
                    .background(Color(NSColor.controlBackgroundColor),
                                in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
                    .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
                    .padding(.horizontal, 32)
                    .padding(.bottom, 40)
                    .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .topLeading)
                }
                .frame(width: geo.size.width * 0.6)
                
                Divider()
                
                VStack(alignment: .leading, spacing: 24) {
                    HStack(alignment: .firstTextBaseline) {
                        PracticeSectionHeader(
                            icon: "checkmark.circle",
                            title: "Completed Practice",
                            description: "Review your completed practice sessions"
                        )
                        .padding(.horizontal, 32)
                    }
                    .padding(.horizontal, 32)
                    
                    ScrollView {
                        VStack(spacing: 12) {
                            if completedSessions.isEmpty {
                                Text("No completed practice sessions yet.")
                                    .font(.bodyRegular)
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 16)
                            } else {
                                ForEach(completedSessions) { session in
                                    CompletedSessionCardWrapper(session: session)
                                }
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

// MARK: - Slide Row (replaces OverviewRow)
private struct SlideRow: View {
    let slideName: String
    let status: SlideStatus
    let fillerCount: Int
    let presentationID: UUID
    let slideNumber: Int
    
    @EnvironmentObject var router: Router
    
    var body: some View {
        Button {
            router.sidebarSelection = .slide(presentationID: presentationID, slideNumber: slideNumber)
            router.path.removeLast(router.path.count)
        } label: {
            HStack(spacing: 12) {
                Text(slideName)
                    .font(.bodyRegular)
                
                Spacer()
                
                StatusBadge(fillerCount: fillerCount)
                
                Text("\(fillerCount) Filler")
                    .font(.bodyRegular)
                    .foregroundStyle(fillerCount > 3 ? .red : .primary)
                    .frame(width: 64, alignment: .trailing)
                
                Image(systemName: Icon.rightArrow)
                    .font(.bodyBold)
                    .foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
            .padding(.horizontal, 24)
            .padding(.vertical, 14)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Completed Session Card
private struct CompletedSessionCard: View {
    let title: String
    let date: String
    let progressValue: Int
    let isImprovement: Bool
    let initialFillers: Int
    let finalFillers: Int
    let presentationID: UUID
    
    @EnvironmentObject var router: Router
    
    private var progressColor: Color { isImprovement ? .green : .red }
    private var progressArrow: String { isImprovement ? "↑" : "↓" }
    
    var body: some View {
        Button {
            router.sidebarSelection = .presentation(presentationID)
            router.path.removeLast(router.path.count)
        } label: {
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
                
                // Progress metric display column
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
            .contentShape(Rectangle())
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .background(Color(NSColor.controlBackgroundColor),
                        in: RoundedRectangle(cornerRadius: Radius.mediumCornerSize))
            .shadow(color: Color.black.opacity(0.05), radius: 6, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}
    
// MARK: - Completed Session Card Wrapper

private struct CompletedSessionCardWrapper: View {
    let session: PresentationSession
    
    var body: some View {
        let attempts = session.fullAttempts.sorted(by: { $0.date < $1.date })
        let initialFillers = attempts.first?.fillerCount ?? 0
        let finalFillers = attempts.last?.fillerCount ?? initialFillers
        
        let progress: Int
        let isImprovement: Bool
        if initialFillers == 0 {
            progress = 0
            isImprovement = true
        } else {
            let diff = initialFillers - finalFillers
            progress = Int((Double(abs(diff)) / Double(initialFillers)) * 100)
            isImprovement = diff >= 0
        }
        
        return CompletedSessionCard(
            title: session.title.isEmpty ? "Untitled Presentation" : session.title,
            date: session.createdAt.formatted(.dateTime.day().month().year()),
            progressValue: progress,
            isImprovement: isImprovement,
            initialFillers: initialFillers,
            finalFillers: finalFillers,
            presentationID: session.id
        )
    }
}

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
    HomeView(recordingVM: RecordingViewModel())
        .modelContainer(for: PresentationSession.self, inMemory: true)
}
