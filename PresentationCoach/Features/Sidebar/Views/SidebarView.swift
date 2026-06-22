//
//  SidebarView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 05/06/26.
//

import SwiftUI
import SwiftData

// MARK: - Main Dashboard Container
struct SidebarView: View {
    @StateObject private var viewModel = SidebarViewModel()
    @StateObject private var recordingVM = RecordingViewModel()
    @StateObject private var router = Router()
    @State private var expandedPresentations: Set<UUID> = []
    @State private var isPresentationListExpanded: Bool = true
    
    @Environment(\.modelContext) private var modelContext
    @State private var presentationToDelete: PresentationSession?
    @State private var presentationToRename: PresentationSession?
    @State private var newPresentationName: String = ""
    
    @Query(
        sort: \PresentationSession.createdAt, order: .reverse
    ) private var masterSessions: [PresentationSession]
    
    @Query(
        sort: \SlideAttempt.slideNumber, order: .forward
    ) private var slideSessions: [SlideAttempt]
    
    private var safeSidebarSelection: Binding<SidebarItem?> {
        Binding(
            get: { router.sidebarSelection },
            set: { newValue in
                if recordingVM.isRecording || recordingVM.isPaused || recordingVM.isWaitingForKeynote {
                    router.pendingSidebarSelection = newValue
                    recordingVM.pendingBackNavigation = true
                } else {
                    router.sidebarSelection = newValue
                }
            }
        )
    }
    
    var body: some View {
        // MARK: - Root Window Container
        // Wrapping in a ZStack allows overlays to cover the entire application window bounds
        ZStack {
            NavigationSplitView {
                // MARK: - Left Side [Sidebar Pane]
                VStack(alignment: .leading, spacing: 0) {
                    List(selection: safeSidebarSelection) {
                        Section {
                            NavigationLink(value: SidebarItem.home) {
                                HStack(spacing: 8) {
                                    Image(systemName: Icon.home)
                                        .font(.title3Regular)
                                    Text("Home")
                                        .font(.bodyRegular)
                                }
                                .padding(.vertical, 4)
                            }
                        }
                        
                        // Dynamic Presentation List
                        Section(isExpanded: $isPresentationListExpanded) {
                            if viewModel.presentations.isEmpty {
                                Text("No presentations yet")
                                    .font(.bodyRegular)
                                    .foregroundColor(.secondary)
                                    .padding(.vertical, 4)
                                    .padding(.horizontal, 4)
                            } else {
                                ForEach(viewModel.presentations) { presentation in
                                    if let slides = presentation.slides, !slides.isEmpty {
                                        DisclosureGroup(
                                            isExpanded: Binding(
                                                get: { expandedPresentations.contains(presentation.id) },
                                                set: { isExpanded in
                                                    if isExpanded {
                                                        expandedPresentations.insert(presentation.id)
                                                    } else {
                                                        expandedPresentations.remove(presentation.id)
                                                    }
                                                }
                                            )
                                        ) {
                                            ForEach(slides) { slide in
                                                NavigationLink(value: SidebarItem.slide(presentationID: presentation.id, slideNumber: slide.slideNumber)) {
                                                    HStack(alignment: .center, spacing: 8) {
                                                        Image(systemName: slide.iconName)
                                                            .font(.title3Regular)
                                                        Text(slide.name)
                                                            .font(.bodyRegular)
                                                    }
                                                    .padding(.vertical, 4)
                                                    .padding(.leading, 8)
                                                }
                                            }
                                        } label: {
                                            NavigationLink(value: SidebarItem.presentation(presentation.id)) {
                                                PresentationRowView(
                                                    presentation: presentation,
                                                    onPin: { togglePin(presentationID: presentation.id) },
                                                    onRename: { prepareRename(for: presentation.id) },
                                                    onDelete: { prepareDelete(for: presentation.id) }
                                                )
                                            }
                                        }
                                    } else {
                                        NavigationLink(value: SidebarItem.presentation(presentation.id)) {
                                            PresentationRowView(
                                                presentation: presentation,
                                                onPin: { togglePin(presentationID: presentation.id) },
                                                onRename: { prepareRename(for: presentation.id) },
                                                onDelete: { prepareDelete(for: presentation.id) }
                                            )
                                        }
                                    }
                                }
                            }
                        } header: {
                            Text("Presentation List")
                                .font(.bodySemibold)
                                .foregroundColor(.gray)
                                .padding(.bottom, 4)
                        }
                    }
                    .listStyle(.sidebar)
                    
                    Spacer()
                }
                .navigationSplitViewColumnWidth(min: 200, ideal: 220, max: 280)
                
            } detail: {
                // MARK: - Right Side [Main Workspace Content]
                NavigationStack(path: $router.path) {
                    ZStack {
                        Color(NSColor.windowBackgroundColor)
                            .ignoresSafeArea()
                        
                        Group {
                            switch router.sidebarSelection {
                            case .home:
                                HomeView(recordingVM: recordingVM)
                            case .presentation(let id):
                                if let masterSession = masterSessions.first(where: { $0.id == id }) {
                                    FullPresentationProgressView(
                                        masterSession: masterSession,
                                        showModalOnAppear: router.showPerformanceModalOnNextPresentation
                                    )
                                } else {
                                    Text("Presentation not found")
                                        .foregroundColor(.secondary)
                                }
                            case .slide(let presentationID, let slideNumber):
                                SidebarSlideDetailView(
                                    presentationID: presentationID,
                                    slideNumber: slideNumber,
                                    masterSessions: masterSessions,
                                    slideSessions: slideSessions
                                )
                            case .none:
                                Text("Select an item")
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .navigationDestination(for: AppRoute.self) { route in
                        switch route {
                        case .sessionDetail(let session):
                            SessionView(session: session)
                        case .fullPresentationTranscript(let session):
                            FullPresentationTranscriptView(session: session)
                        case .specificPresentationProgress(let title, let slide, let parentSession): // [TEMPORARY] -> "ParentSession"
                            SpecificPresentationProgressView(presentationTitle: title, slide: slide, parentSession: parentSession)
                        case .practiceHistory(let session, let filterSection):
                            PracticeHistoryView(masterSession: session, initialSection: filterSection)
                        case .slideTranscript(let parent, let selected):
                            SlideTranscriptView(parentSession: parent, selectedSession: selected)
                        }
                    }
                    .navigationDestination(for: RecordingRoute.self) { route in
                        switch route {
                        case .active:
                            RecordingView(vm: recordingVM)
                                .navigationBarBackButtonHidden(true)
                        case .practice:
                            RecordingView(vm: recordingVM, isSlideRecording: true)
                                .navigationBarBackButtonHidden(true)
                        }
                    }
                }
            }
        }
        .environmentObject(router)
        .environmentObject(recordingVM)
        .environmentObject(viewModel)
        .alert("Delete Presentation", isPresented: Binding(
            get: { presentationToDelete != nil },
            set: { if !$0 { presentationToDelete = nil } }
        )) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                if let session = presentationToDelete {
                    deletePresentation(session)
                }
            }
        } message: {
            Text("Are you sure you want to delete this presentation? This action cannot be undone.")
        }
        .sheet(isPresented: Binding(
            get: { presentationToRename != nil },
            set: { if !$0 { presentationToRename = nil } }
        )) {
            RenamePresentationPrompt(
                title: $newPresentationName,
                onCancel: {
                    presentationToRename = nil
                    newPresentationName = ""
                },
                onSave: { title in
                    if let session = presentationToRename {
                        session.title = title
                        try? modelContext.save()
                        viewModel.update(masters: masterSessions, slides: slideSessions)
                    }
                    presentationToRename = nil
                    newPresentationName = ""
                }
            )
        }
        .frame(minWidth: 1000, minHeight: 650)
        .overlay(alignment: .topTrailing) {
            if recordingVM.isBackgroundProcessing {
                HStack(spacing: 12) {
                    ProgressView(value: recordingVM.transcriptionProgress)
                        .progressViewStyle(LinearProgressViewStyle())
                        .frame(width: 150)
                        .tint(Color.Brand.primary)
                    
                    Text("Processing Audio: \(Int(recordingVM.transcriptionProgress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.regularMaterial)
                .clipShape(Capsule())
                .shadow(color: Color.black.opacity(0.15), radius: 8, x: 0, y: 4)
                .padding(.top, 24)
                .padding(.trailing, 24)
                .transition(.move(edge: .top).combined(with: .opacity))
                .animation(.spring(), value: recordingVM.isBackgroundProcessing)
            }
        }
        .onChange(of: masterSessions, initial: true) { _, newMasters in
            viewModel.update(masters: newMasters, slides: slideSessions)
        }
        .onChange(of: slideSessions, initial: true) { _, newSlides in
            viewModel.update(masters: masterSessions, slides: newSlides)
        }
        .onAppear {
            RecordingOverlayWindowController.shared.bind(to: recordingVM)
            CountdownOverlayWindowController.shared.bind(to: recordingVM)
        }
    }
    
    private func prepareRename(for presentationID: UUID) {
        if let session = masterSessions.first(where: { $0.id == presentationID }) {
            newPresentationName = session.title
            presentationToRename = session
        }
    }
    
    private func prepareDelete(for presentationID: UUID) {
        if let session = masterSessions.first(where: { $0.id == presentationID }) {
            presentationToDelete = session
        }
    }
    
    private func togglePin(presentationID: UUID) {
        if let session = masterSessions.first(where: { $0.id == presentationID }) {
            session.isPinned.toggle()
            try? modelContext.save()
            viewModel.update(masters: masterSessions, slides: slideSessions)
        }
    }
    
    private func deletePresentation(_ session: PresentationSession) {
        if case .presentation(let id) = router.sidebarSelection, id == session.id {
            router.sidebarSelection = .home
        }
        modelContext.delete(session)
        try? modelContext.save()
        viewModel.update(masters: masterSessions, slides: slideSessions)
    }
}

// MARK: - Row View

private struct PresentationRowView: View {
    let presentation: PresentationFolder
    let onPin: () -> Void
    let onRename: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: presentation.iconName)
                .font(.title3Regular)
            Text(presentation.name)
                .font(.bodyRegular)
                .lineLimit(1)
            Spacer()
            
            if presentation.isPinned {
                Image(systemName: "pin.fill")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            contextMenuItems
        }
    }
    
    @ViewBuilder
    private var contextMenuItems: some View {
        Button(action: onPin) {
            Label(presentation.isPinned ? "Unpin Presentation" : "Pin Presentation", systemImage: presentation.isPinned ? "pin.slash" : "pin")
        }
        
        Button(action: onRename) {
            Label("Change Presentation Name", systemImage: "pencil")
        }
        
        Divider()
        
        Button(role: .destructive, action: onDelete) {
            Label("Delete \"\(presentation.name)\"", systemImage: "trash")
                .foregroundStyle(Color.red)
        }
    }
}

// MARK: - Rename Prompt

struct RenamePresentationPrompt: View {
    @Binding var title: String
    let onCancel: () -> Void
    let onSave: (String) -> Void
    
    @FocusState private var isTitleFieldFocused: Bool
    
    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var body: some View {
        VStack(spacing: 22) {
            Text("Change Presentation Name")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.Text.onDefault)
                .frame(maxWidth: 320)
            
            TextField("Presentation Name", text: $title)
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

// MARK: - Preview Block
#Preview {
    SidebarView()
}

// MARK: - Sidebar Slide Detail Wrapper
private struct SidebarSlideDetailView: View {
    let presentationID: UUID
    let slideNumber: Int
    let masterSessions: [PresentationSession]
    let slideSessions: [SlideAttempt]
    
    var body: some View {
        if let parent = masterSessions.first(where: { $0.id == presentationID }) {
            if let slideData = buildSlideData(for: parent) {
                SpecificPresentationProgressView(
                    presentationTitle: parent.title.isEmpty ? "Presentation" : parent.title,
                    slide: slideData,
                    parentSession: parent
                )
            } else {
                Text("Session not found")
                    .foregroundColor(.secondary)
            }
        } else {
            Text("Presentation not found")
                .foregroundColor(.secondary)
        }
    }
    
    private func buildSlideData(for parent: PresentationSession) -> SlideSectionData? {
        let attempts = slideSessions
            .filter { $0.parentPresentation?.id == parent.id && $0.slideNumber == slideNumber }
            .sorted { $0.date < $1.date }
        
        guard !attempts.isEmpty else { return nil }
        
        let practiceCount = attempts.count
        let initialFillers = practiceCount > 1 ? attempts.first!.fillerCount : nil
        let latestFillers = attempts.last!.fillerCount
        
        var progressPercentage: Int? = nil
        if let initial = initialFillers, initial > 0 {
            progressPercentage = Int((Double(initial - latestFillers) / Double(initial)) * 100)
        } else if let initial = initialFillers, initial == 0, latestFillers > 0 {
            progressPercentage = -100
        }
        
        let sessions = attempts.map {
            PracticeSession(date: $0.date, totalFillers: $0.fillerCount, durationInMinutes: Int(max(1, $0.duration / 60)))
        }
        
        return SlideSectionData(
            slideNumber: slideNumber,
            practiceCount: practiceCount,
            initialFillers: initialFillers,
            latestFillers: latestFillers,
            progressPercentage: progressPercentage,
            status: (latestFillers <= 5 && (progressPercentage ?? 0) >= 0) ? .doingGood : .needPractice,
            feedbackText: "",
            sessions: sessions
        )
    }
}
