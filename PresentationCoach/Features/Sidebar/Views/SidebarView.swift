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
    
    @Query(
        filter: #Predicate<SpeechSession> { $0.kind == "master" },
        sort: \SpeechSession.date, order: .reverse
    ) private var masterSessions: [SpeechSession]
    
    @Query(
        filter: #Predicate<SpeechSession> { $0.kind != "master" },
        sort: \SpeechSession.slideNumber, order: .forward
    ) private var slideSessions: [SpeechSession]
    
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
                                            NavigationLink(value: SidebarItem.slide(presentationID: presentation.id, slideID: slide.id)) {
                                                HStack(alignment: .center, spacing: 8) {
                                                    Image(systemName: slide.iconName)
                                                        .font(.title3Regular)
                                                    Text(slide.name)
                                                        .font(.bodyRegular)
                                                    
                                                    Text(slide.status.label)
                                                        .font(.caption)
                                                        .foregroundStyle(slide.status.color)
                                                        .padding(.vertical, 6)
                                                        .padding(.horizontal, 8)
                                                        .background(slide.status.color.opacity(0.15), in: Capsule())
                                                }
                                                .padding(.vertical, 4)
                                                .padding(.leading, 8)
                                            }
                                        }
                                    } label: {
                                        NavigationLink(value: SidebarItem.presentation(presentation.id)) {
                                            HStack(spacing: 8) {
                                                Image(systemName: presentation.iconName)
                                                    .font(.title3Regular)
                                                Text(presentation.name)
                                                    .font(.bodyRegular)
                                            }
                                            .padding(.vertical, 4)
                                        }
                                    }
                                } else {
                                    NavigationLink(value: SidebarItem.presentation(presentation.id)) {
                                        HStack(spacing: 8) {
                                            Image(systemName: presentation.iconName)
                                                .font(.title3Regular)
                                            Text(presentation.name)
                                                .font(.bodyRegular)
                                        }
                                        .padding(.vertical, 4)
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
                                    FullPresentationProgressView(masterSession: masterSession)
                                } else {
                                    Text("Presentation not found")
                                        .foregroundColor(.secondary)
                                }
                            case .slide(let presentationID, let slideID):
                                if let session = slideSessions.first(where: { $0.id == slideID }),
                                   let parent = masterSessions.first(where: { $0.id == presentationID }) {
                                    SlideTranscriptView(parentSession: parent, selectedSession: session)
                                } else {
                                    Text("Session not found")
                                        .foregroundColor(.secondary)
                                }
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
                        case .fullPresentationTranscript:
                            FullPresentationTranscriptView()
                        case .specificPresentationProgress(let title, let slide, let parentSession): // [TEMPORARY] -> "ParentSession"
                            SpecificPresentationProgressView(presentationTitle: title, slide: slide, parentSession: parentSession)
                        case .practiceHistory(let title, let sessions):
                            PracticeHistoryView(presentationTitle: title, sessions: sessions)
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
        .environmentObject(viewModel)
        .environmentObject(recordingVM)
        .frame(minWidth: 1000, minHeight: 650)
        .overlay(alignment: .topTrailing) {
            if recordingVM.isBackgroundProcessing {
                HStack(spacing: 12) {
                    ProgressView(value: recordingVM.transcriptionProgress)
                        .progressViewStyle(LinearProgressViewStyle())
                        .frame(width: 150)
                        .tint(Color.Brand.primary)
                    
                    Text("Processing AI: \(Int(recordingVM.transcriptionProgress * 100))%")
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
        }
    }
}

// MARK: - [TEMPORARY DUMMY] SpeechSession's dummy data
extension SpeechSession {
    static var dummyError: SpeechSession {
        let session = SpeechSession()
        
        session.id = UUID()
        session.date = Date()
        session.title = "Pitching Client - Full Version"
        session.kind = "master"
        session.parentID = nil
        session.topicIndex = nil
        session.duration = 192.0
        
        let dummySegments = [
            HighlightedSegment(word: "Good", isFiller: false),
            HighlightedSegment(word: "morning", isFiller: false),
            HighlightedSegment(word: "everyone.", isFiller: false),
            HighlightedSegment(word: "uh", isFiller: true),
            HighlightedSegment(word: "Today", isFiller: false),
            HighlightedSegment(word: "we", isFiller: false),
            HighlightedSegment(word: "are", isFiller: false),
            HighlightedSegment(word: "um", isFiller: true),
            HighlightedSegment(word: "pitching", isFiller: false),
            HighlightedSegment(word: "our", isFiller: false),
            HighlightedSegment(word: "new", isFiller: false),
            HighlightedSegment(word: "strategy.", isFiller: false),
            HighlightedSegment(word: "like", isFiller: true)
        ]
        
        let dummyFillers = [
            FillerEvent(start: 12.2, end: 12.8, type: .pause, confidence: 0.94),
            FillerEvent(start: 15.0, end: 15.6, type: .shortSilence, confidence: 0.89),
            FillerEvent(start: 32.1, end: 32.9, type: .pause, confidence: 0.76),
            FillerEvent(start: 45.4, end: 46.0, type: .shortSilence, confidence: 0.91),
            FillerEvent(start: 75.1, end: 75.8, type: .pause, confidence: 0.98),
            FillerEvent(start: 82.3, end: 82.7, type: .pause, confidence: 0.85),
            FillerEvent(start: 110.0, end: 110.6, type: .shortSilence, confidence: 0.72),
            FillerEvent(start: 140.1, end: 140.8, type: .pause, confidence: 0.95)
        ]
        
        session.totalWords = dummySegments.count
        session.fillerCount = dummyFillers.count
        session.transcript = dummySegments.map { $0.word }.joined(separator: " ")
        session.audioFileURL = URL(string: "file:///dummy/path/master_recording.m4a")
        
        let encoder = JSONEncoder()
        if let encodedSegments = try? encoder.encode(dummySegments) {
            session.highlightedSegmentsData = encodedSegments
        }
        
        if let encodedFillers = try? encoder.encode(dummyFillers) {
            session.fillerEventsData = encodedFillers
        }
        
        return session
    }
    
    static var dummySuccess: SpeechSession {
        let session = SpeechSession()
        
        session.id = UUID()
        session.date = Date()
        session.title = "Pitching Client - Full Version"
        session.kind = "master"
        session.parentID = nil
        session.topicIndex = nil
        session.duration = 192.0
        
        let dummySegments = [
            HighlightedSegment(word: "Good", isFiller: false),
            HighlightedSegment(word: "morning", isFiller: false),
            HighlightedSegment(word: "everyone.", isFiller: false),
            HighlightedSegment(word: "uh", isFiller: true),
            HighlightedSegment(word: "Today", isFiller: false),
            HighlightedSegment(word: "we", isFiller: false),
            HighlightedSegment(word: "are", isFiller: false),
            HighlightedSegment(word: "um", isFiller: true),
            HighlightedSegment(word: "pitching", isFiller: false),
            HighlightedSegment(word: "our", isFiller: false),
            HighlightedSegment(word: "new", isFiller: false),
            HighlightedSegment(word: "strategy.", isFiller: false),
            HighlightedSegment(word: "like", isFiller: true)
        ]
        
        let dummyFillers = [
            FillerEvent(start: 12.2, end: 12.8, type: .pause, confidence: 0.94)
        ]
        
        session.totalWords = dummySegments.count
        session.fillerCount = dummyFillers.count
        session.transcript = dummySegments.map { $0.word }.joined(separator: " ")
        session.audioFileURL = URL(string: "file:///dummy/path/master_recording.m4a")
        
        let encoder = JSONEncoder()
        if let encodedSegments = try? encoder.encode(dummySegments) {
            session.highlightedSegmentsData = encodedSegments
        }
        
        if let encodedFillers = try? encoder.encode(dummyFillers) {
            session.fillerEventsData = encodedFillers
        }
        
        return session
    }
}

// MARK: - Preview Block
#Preview {
    SidebarView()
}
