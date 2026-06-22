//
//  HistoryProgressView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 08/06/26.
//
import SwiftUI
import SwiftData
import QuickLook

// MARK: - Data Models
struct PracticeSession: Identifiable, Hashable {
    let id = UUID()
    let date: Date
    let totalFillers: Int
    let durationInMinutes: Int
}

struct SlideSectionData: Identifiable, Hashable {
    var id: Int { slideNumber }
    let slideNumber: Int
    let practiceCount: Int
    let initialFillers: Int? // Nil if Practice Sessions = 1
    let latestFillers: Int
    let progressPercentage: Int?
    let status: SlideStatus
    let feedbackText: String
    let sessions: [PracticeSession]
    
    enum SlideStatus: Hashable {
        case needPractice
        case doingGood
    }
}

struct FullPresentationProgressView: View {
    let masterSession: PresentationSession
    
    /// Set to true when navigated to immediately after finishing a recording,
    /// so the PerformanceStatus modal is shown on first appear.
    var showModalOnAppear: Bool = false
    
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject var sidebarVM: SidebarViewModel
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    @State private var presentationToDelete: PresentationSession?
    @State private var presentationToRename: PresentationSession?
    @State private var newPresentationName: String = ""
    @State private var isShowingPerformanceModal = false
    
    /// Slide number captured from router when modal fires. Persists for the
    /// lifetime of the modal so callbacks (View Detail, Continue) work correctly.
    @State private var practicedSlideNumber: Int? = nil
    
    /// Set to a slide number to trigger a ScrollViewReader scroll, then
    /// automatically opens RecordingView for that slide.
    @State private var scrollToSlide: Int? = nil
    
    /// True when we want to show the modal but background processing hasn't
    /// finished yet. Triggers the modal once isBackgroundProcessing goes false.
    @State private var pendingModal = false
    
    @Query private var fullAttempts: [FullAttempt]
    @Query private var slideAttempts: [SlideAttempt]
    
    init(masterSession: PresentationSession, showModalOnAppear: Bool = false) {
        self.masterSession = masterSession
        self.showModalOnAppear = showModalOnAppear
        let masterID = masterSession.id
        self._fullAttempts = Query(filter: #Predicate<FullAttempt> { $0.presentation?.id == masterID }, sort: \FullAttempt.date)
        self._slideAttempts = Query(filter: #Predicate<SlideAttempt> { $0.parentPresentation?.id == masterID }, sort: \SlideAttempt.date)
    }
    
    var currentSessions: [PracticeSession] {
        fullAttempts
            .sorted { $0.date < $1.date }
            .map {
                PracticeSession(date: $0.date, totalFillers: $0.fillerCount, durationInMinutes: Int(max(1, $0.duration / 60)))
            }
    }
    
    // MARK: - Performance Modal Computed Props
    
    /// Compares the last two SlideAttempts for the practiced slide to determine
    /// the correct performance kind. Falls back to firstAttempt when there is
    /// only one recorded session for that slide.
    var performanceKind: PerformanceKind {
        guard let slideNum = practicedSlideNumber else {
            return .keepGoing(fillers: 0)
        }
        let sessions = slideAttempts
            .filter { $0.slideNumber == slideNum }
            .sorted { $0.date < $1.date }
        // First-ever attempt for this slide: show keepGoing with the current count
        guard sessions.count >= 2,
              let prev = sessions.dropLast().last,
              let latest = sessions.last else {
            return .keepGoing(fillers: sessions.last?.fillerCount ?? 0)
        }
        if latest.fillerCount < prev.fillerCount {
            return .improved(fromFillers: prev.fillerCount, toFillers: latest.fillerCount)
        } else if latest.fillerCount == prev.fillerCount {
            return .keepGoing(fillers: latest.fillerCount)
        } else {
            return .decreased(fromFillers: prev.fillerCount, toFillers: latest.fillerCount)
        }
    }
    
    /// The most-recent SlideAttempt for the practiced slide — used by View Detail.
    var latestSlideAttempt: SlideAttempt? {
        guard let slideNum = practicedSlideNumber else { return nil }
        return slideAttempts
            .filter { $0.slideNumber == slideNum }
            .sorted { $0.date < $1.date }
            .last
    }
    
    /// The slide number that follows the practiced slide, capped at lastSlide.
    var nextSlideNumber: Int? {
        guard let slideNum = practicedSlideNumber else { return nil }
        let next = slideNum + 1
        return next <= masterSession.lastSlide ? next : nil
    }
    
    var slideDetails: [SlideSectionData] {
        let grouped = Dictionary(grouping: slideAttempts, by: { $0.slideNumber })
        
        return grouped.map { slideNumber, sessions in
            let sorted = sessions.sorted { $0.date < $1.date }
            let practiceCount = sorted.count
            
            let initialFillers = practiceCount > 1 ? sorted.first!.fillerCount : nil
            let latestFillers = sorted.last!.fillerCount
            
            var progressPercentage: Int? = nil
            if let initial = initialFillers, initial > 0 {
                let diff = initial - latestFillers
                progressPercentage = Int((Double(diff) / Double(initial)) * 100)
            } else if let initial = initialFillers, initial == 0, latestFillers > 0 {
                progressPercentage = -100
            }
            
            let status: SlideSectionData.SlideStatus = (latestFillers <= 5 && (progressPercentage ?? 0) >= 0) ? .doingGood : .needPractice
            
            let feedbackText: String
            if practiceCount == 1 {
                feedbackText = "This slide has only been recorded once. Practicing it could help you improve your delivery."
            } else if let progress = progressPercentage, progress > 0 {
                feedbackText = "Great progress! Fillers decreased by \(progress)% after \(practiceCount) runs."
            } else {
                feedbackText = "Keep practicing! You can still reduce the number of fillers."
            }
            
            let mappedSessions = sorted.map {
                PracticeSession(date: $0.date, totalFillers: $0.fillerCount, durationInMinutes: Int(max(1, $0.duration / 60)))
            }
            
            return SlideSectionData(
                slideNumber: slideNumber,
                practiceCount: practiceCount,
                initialFillers: initialFillers,
                latestFillers: latestFillers,
                progressPercentage: progressPercentage,
                status: status,
                feedbackText: feedbackText,
                sessions: mappedSessions
            )
        }.sorted { $0.slideNumber < $1.slideNumber }
    }
    
    // MARK: - Body Content
    var body: some View {
        ZStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 16) {
                            Text(masterSession.title.isEmpty ? "Presentation" : masterSession.title)
                                .font(.largeTitleBold)
                            
                            Spacer()
                            
                            HStack(spacing: 12) {
                                Button {
                                    togglePin()
                                } label: {
                                    Image(systemName: masterSession.isPinned ? "pin.slash" : "pin")
                                }
                                .buttonStyle(.plain)
                                
                                Button {
                                    prepareRename()
                                } label: {
                                    Image(systemName: "square.and.pencil")
                                }
                                .buttonStyle(.plain)
                                
                                Button {
                                    prepareDelete()
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                            .floatingCard(padding: 8)
                            .background(Color(.controlBackgroundColor), in: Capsule())
                        }
                        .padding(.bottom, 40)
                        
                        OverviewCard(parentSession: masterSession, sessions: currentSessions)
                            .padding(.bottom, 32)
                        
                        if !slideDetails.isEmpty {
                            DetailPerSection(
                                parentSession: masterSession,
                                slides: slideDetails,
                                masterTitle: masterSession.title.isEmpty ? "Presentation" : masterSession.title
                            )
                            .padding(.bottom, 32)
                        }
                    }
                    .padding(.top, 40)
                    .padding(.horizontal, 24)
                }
                .background(Color(NSColor.windowBackgroundColor))
                .onChange(of: scrollToSlide) { _, target in
                    guard let target else { return }
                    withAnimation {
                        proxy.scrollTo(target, anchor: .top)
                    }
                    // After scroll animation settles, open RecordingView for the next slide
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                        recordingVM.configureForPractice(
                            presentationID: masterSession.id,
                            slide: target,
                            keynotePath: masterSession.keynotePath.isEmpty ? nil : masterSession.keynotePath,
                            firstSlide: masterSession.firstSlide,
                            lastSlide: masterSession.lastSlide
                        )
                        router.path.append(RecordingRoute.practice)
                        scrollToSlide = nil
                    }
                }
            }
            
            // MARK: - Performance Modal Overlay
            if isShowingPerformanceModal {
                Color.black.opacity(0.35)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isShowingPerformanceModal = false
                        }
                    }
                
                PerformanceStatus(
                    kind: performanceKind,
                    hasNextSlide: nextSlideNumber != nil,
                    onViewDetail: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isShowingPerformanceModal = false
                        }
                        // Navigate to the SlideTranscriptView for the session just finished
                        if let slideAttempt = latestSlideAttempt {
                            router.navigate(to: .slideTranscript(masterSession, slideAttempt))
                        }
                    },
                    onPracticeAgain: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isShowingPerformanceModal = false
                        }
                        // Practice the same slide again
                        recordingVM.configureForPractice(
                            presentationID: masterSession.id,
                            slide: practicedSlideNumber,
                            keynotePath: masterSession.keynotePath.isEmpty ? nil : masterSession.keynotePath,
                            firstSlide: masterSession.firstSlide,
                            lastSlide: masterSession.lastSlide
                        )
                        router.path.append(RecordingRoute.practice)
                    },
                    onContinue: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            isShowingPerformanceModal = false
                        }
                        // Scroll to the next slide card, then open RecordingView for it
                        if let next = nextSlideNumber {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                                scrollToSlide = next
                            }
                        }
                    }
                )
                .transition(.scale(scale: 0.94).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.22), value: isShowingPerformanceModal)
        .onAppear {
            if showModalOnAppear {
                checkAndTriggerModal()
            }
        }
        .onChange(of: router.showPerformanceModalOnNextPresentation) { _, newValue in
            if newValue {
                checkAndTriggerModal()
            }
        }
        .onChange(of: recordingVM.isBackgroundProcessing) { _, isProcessing in
            guard !isProcessing, pendingModal else { return }
            pendingModal = false
            // Brief delay so SwiftData has time to propagate the new SlideAttempt
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                withAnimation(.easeInOut(duration: 0.22)) {
                    isShowingPerformanceModal = true
                }
            }
        }
        .alert("Delete Presentation", isPresented: Binding(
            get: { presentationToDelete != nil },
            set: { if !$0 { presentationToDelete = nil } }
        )) {
            Button("Cancel", role: .cancel) { }
            Button("Delete", role: .destructive) {
                deletePresentation()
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
                    performRename(title: title)
                }
            )
        }
    }
    
    // MARK: - Actions
    
    private func togglePin() {
        masterSession.isPinned.toggle()
        try? modelContext.save()
        updateSidebarLocally()
    }
    
    private func prepareRename() {
        newPresentationName = masterSession.title
        presentationToRename = masterSession
    }
    
    private func performRename(title: String) {
        masterSession.title = title
        try? modelContext.save()
        updateSidebarLocally()
        
        presentationToRename = nil
        newPresentationName = ""
    }
    
    private func prepareDelete() {
        presentationToDelete = masterSession
    }
    
    private func deletePresentation() {
        router.sidebarSelection = .home
        modelContext.delete(masterSession)
        try? modelContext.save()
        
        if let index = sidebarVM.presentations.firstIndex(where: { $0.id == masterSession.id }) {
            sidebarVM.presentations.remove(at: index)
        }
    }
    
    private func updateSidebarLocally() {
        if let index = sidebarVM.presentations.firstIndex(where: { $0.id == masterSession.id }) {
            sidebarVM.presentations[index].isPinned = masterSession.isPinned
            sidebarVM.presentations[index].name = masterSession.title.isEmpty ? "Untitled Presentation" : masterSession.title
            
            // Re-sort
            let pinned = sidebarVM.presentations.filter { $0.isPinned }
            let unpinned = sidebarVM.presentations.filter { !$0.isPinned }
            sidebarVM.presentations = pinned + unpinned
        }
    }
}

private struct OverviewCard: View {
    let parentSession: PresentationSession
    let sessions: [PracticeSession]
    
    var totalTime: Int {
        sessions.reduce(0) { $0 + $1.durationInMinutes }
    }
    
    var improvementData: (text: String, arrow: String, color: Color) {
        guard sessions.count > 1, let first = sessions.first, let last = sessions.last else {
            return ("No Data", "-", .gray)
        }
        let initialFillers = first.totalFillers
        let latestFillers = last.totalFillers
        
        if initialFillers > 0 {
            let diff = initialFillers - latestFillers
            let percentage = Int((Double(diff) / Double(initialFillers)) * 100)
            
            if diff > 0 {
                return ("\(abs(percentage))%", "↑", .green)
            } else if diff < 0 {
                return ("\(abs(percentage))%", "↓", .red)
            } else {
                return ("0%", "-", .gray)
            }
        } else if initialFillers == 0 && latestFillers > 0 {
            return ("-100%", "↓", .red)
        } else {
            return ("0%", "-", .gray)
        }
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Card 1: Improvement
            if sessions.count > 1 {
                let data = improvementData
                StatCard(title: "Improvement", segments: [
                    (text: data.arrow, color: data.color),
                    (text: " \(data.text)", color: .primary)
                ])
            } else {
                StatCard(title: "Improvement", primaryValue: "No Data", valueColor: .gray)
            }

            // Card 2: Total Filler
            if sessions.count > 1, let first = sessions.first, let last = sessions.last {
                let isLesser = last.totalFillers < first.totalFillers
                StatCard(title: "Total Filler", segments: [
                    (text: "\(first.totalFillers) → ", color: .primary),
                    (text: "\(last.totalFillers)", color: isLesser ? .green : .red)
                ])
            } else {
                StatCard(title: "Total Filler", primaryValue: "\(sessions.first?.totalFillers ?? 0)")
            }

            // Card 3 & 4 — unchanged
            StatCard(title: "Total Practice Duration", primaryValue: "\(totalTime) min")
            StatCard(
                title: "Practice Sessions",
                primaryValue: "\(sessions.count)",
                destinationRoute: .practiceHistory(parentSession, nil)
            )
        }
    }
}

private struct DetailPerSection: View {
    let parentSession: PresentationSession
    let slides: [SlideSectionData]
    let masterTitle: String

    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            
            // MARK: - Header & Practice Full Presentation Button
            HStack {
                Text("Details per Section")
                    .font(.titleBold)
                
                Spacer()
                
                Button {
                    recordingVM.configureForPractice(
                        presentationID: parentSession.id,
                        slide: nil,
                        keynotePath: parentSession.keynotePath.isEmpty ? nil : parentSession.keynotePath,
                        firstSlide: parentSession.firstSlide,
                        lastSlide: parentSession.lastSlide
                    )
                    router.path.append(RecordingRoute.active)
                } label: {
                    Text("Practice Full Presentation")
                        .font(.bodyMedium)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.Brand.primary)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(recordingVM.isBackgroundProcessing)
            }
            
            VStack(spacing: 24) {
                ForEach(slides) { slide in
                    SlideDetailCard(parentSession: parentSession, slide: slide, masterTitle: masterTitle)
                        .id(slide.slideNumber)
                }
            }
        }
        .floatingCard(padding: 32)
    }
}

private struct SlideDetailCard: View {
    let parentSession: PresentationSession
    let slide: SlideSectionData
    let masterTitle: String
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    @State private var previewURL: URL?
    
    var body: some View {
        VStack(spacing: 16) {
            HStack(alignment: .top, spacing: 24) {
                // Thumbnail Image
                if let url = KeynoteThumbnailExtractor.shared.getThumbnailURL(for: parentSession.id, slideNumber: slide.slideNumber) {
                    Button {
                        previewURL = url
                    } label: {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .empty:
                                RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                                    .fill(Color.Brand.primary)
                            case .success(let image):
                                image
                                    .resizable()
                                    .aspectRatio(16/9, contentMode: .fit)
                                    .clipShape(RoundedRectangle(cornerRadius: Radius.smallCornerSize))
                            case .failure:
                                RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                                    .fill(Color.Brand.primary)
                            @unknown default:
                                RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                                    .fill(Color.Brand.primary)
                            }
                        }
                        .frame(width: 160, height: 90)
                    }
                    .buttonStyle(.plain)
                    .quickLookPreview($previewURL)
                } else {
                    RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                        .fill(Color.Brand.primary)
                        .frame(width: 160, height: 90)
                }
                
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Slide \(slide.slideNumber)")
                            .font(.titleRegular)
                            .padding(.trailing, 8)
                        
                        // Status Badge
                        HStack (spacing: 4) {
                            Image(systemName: slide.status == .needPractice ? Icon.info : Icon.checkmark)
                                .font(.caption)
                            
                            Text(slide.status == .needPractice ? "Need Practice" : "Doing Good")
                                .font(.caption.weight(.medium))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(slide.status == .needPractice ? Color.red.opacity(0.1) : Color.green.opacity(0.1))
                        .foregroundColor(slide.status == .needPractice ? .red : .green)
                        .cornerRadius(Radius.smallCornerSize)
                        
                        Spacer()
                        
                        NavigationLink(value: AppRoute.specificPresentationProgress(masterTitle, slide, parentSession)) {
                            Text("View Detail")
                                .font(.bodyMedium)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(Color(NSColor.controlBackgroundColor))
                                .overlay(
                                    Capsule().stroke(Color.gray.opacity(0.2), lineWidth: 1)
                                )
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    
                    // MARK: - Updated 2-Column Stats Block
                    HStack(spacing: 32) {
                        // 1. Progress State (Moved to the left)
                        VStack(alignment: .leading, spacing: 4) {
                            if let progress = slide.progressPercentage {
                                Text("\(progress > 0 ? "↑" : "↓") \(abs(progress))%")
                                    .font(.titleSemibold)
                                    .foregroundColor(progress > 0 ? .green : .red)
                            } else {
                                Text("No data")
                                    .font(.titleSemibold)
                                    .foregroundColor(.secondary)
                            }
                            Text("Progress")
                                .font(.bodyRegular)
                                .foregroundColor(.secondary)
                        }
                        
                        Divider().frame(height: 40)
                        
                        // 2. Practice Sessions
                        VStack(alignment: .leading, spacing: 4) {
                            Text("\(slide.practiceCount) x")
                                .font(.titleSemibold)
                            Text(slide.practiceCount > 1 ? "Practice sessions" : "Practice session")
                                .font(.bodyRegular)
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.top, 4)
                }
            }
            
            Divider()
            
            // Footer text and button
            HStack {
                Image(systemName: slide.status == .needPractice ? Icon.info : Icon.checkmark)
                    .foregroundColor(slide.status == .needPractice ? .red : .green)
                Text(slide.feedbackText)
                    .font(.bodyRegular)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Button {
                    recordingVM.configureForPractice(presentationID: parentSession.id, slide: slide.slideNumber, keynotePath: parentSession.keynotePath.isEmpty ? nil : parentSession.keynotePath, firstSlide: parentSession.firstSlide, lastSlide: parentSession.lastSlide)
                    router.path.append(RecordingRoute.practice)
                } label: {
                    Text("Practice this Slide")
                        .font(.bodyMedium)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.Brand.primary)
                        .foregroundColor(.white)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(recordingVM.isBackgroundProcessing)
            }
        }
        .floatingCard(padding: 32)
    }
}

// MARK: - Helper Logic
extension FullPresentationProgressView {
    private func checkAndTriggerModal() {
        // Capture the practiced slide number before resetting router flags
        practicedSlideNumber = router.lastPracticedSlideNumber
        router.showPerformanceModalOnNextPresentation = false
        router.lastPracticedSlideNumber = nil
        
        if recordingVM.isBackgroundProcessing {
            // Processing still running — defer modal until it finishes
            pendingModal = true
        } else {
            // Already done — show after a short settle delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                withAnimation(.easeInOut(duration: 0.22)) {
                    isShowingPerformanceModal = true
                }
            }
        }
    }
}
