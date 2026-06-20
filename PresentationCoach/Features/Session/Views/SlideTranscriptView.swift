//
//  TranscriptView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 15/06/26.
//
//

import SwiftUI
import SwiftData

struct SlideTranscriptView: View {
    let parentSession: PresentationSession
    let initialSession: SlideAttempt
    
    @State private var selectedSession: SlideAttempt
    
    @EnvironmentObject var router: Router
    @Query private var siblingSessions: [SlideAttempt]
    
    init(parentSession: PresentationSession, selectedSession: SlideAttempt) {
        self.parentSession = parentSession
        self.initialSession = selectedSession
        self._selectedSession = State(initialValue: selectedSession)
        let parentID = parentSession.id
        self._siblingSessions = Query(
            filter: #Predicate<SlideAttempt> { $0.parentPresentation?.id == parentID },
            sort: \SlideAttempt.slideNumber
        )
    }
    
    var nextSlideSession: SlideAttempt? {
        guard let currentIndex = siblingSessions.firstIndex(where: { $0.id == selectedSession.id }) else { return nil }
        let nextIndex = currentIndex + 1
        
        if nextIndex < siblingSessions.count {
            return siblingSessions[nextIndex]
        } else {
            return siblingSessions.first
        }
    }
    
    private var isLastSlide: Bool {
        guard let currentIndex = siblingSessions.firstIndex(where: { $0.id == selectedSession.id }) else { return false }
        return currentIndex == siblingSessions.count - 1
    }
    
    @State private var showFillerSidebar = false
    @State private var audioPlayer = AudioPlayer()
    
    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                // MARK: - Main Content
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .center, spacing: min(geometry.size.width * 0.03, 32)) {
                            mainHeaderView
                            
                            VStack(alignment: .leading, spacing: 24) {
                                secondHeaderView
                                
                                mainTranscriptCard
                            }
                            .frame(maxWidth: min(geometry.size.width * 0.85, 1000))
                            .padding(.horizontal, max(16, geometry.size.width * 0.04))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, 20)
                    }
                    
                    // MARK: - Sticky Bottom Section
                    BottomTranscript(
                        session: selectedSession,
                        hasPracticeButton: true,
                        onFillerSummaryTapped: {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                showFillerSidebar = true
                            }
                        },
                        audioPlayer: audioPlayer
                    )
                    .frame(maxWidth: min(geometry.size.width * 0.85, 1000))
                    .padding(.horizontal, max(16, geometry.size.width * 0.04))
                    .padding(.bottom, 8)
                }
                .background(Color.Surface.background)
                
                if showFillerSidebar {
                    Color.black.opacity(0.15)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                showFillerSidebar = false
                            }
                        }
                        .transition(.opacity)
                    
                    FillerSummarySidePanelView(isPresented: $showFillerSidebar, session: selectedSession)
                        .transition(.move(edge: .trailing))
                        .zIndex(2)
                }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: showFillerSidebar)
        .onAppear {
            if let url = selectedSession.audioFileURL {
                audioPlayer.load(url: url)
            }
        }
        .onDisappear {
            if audioPlayer.isPlaying {
                audioPlayer.playPause()
            }
        }
    }
    
    // MARK: - Component Extraction
    private var mainHeaderView: some View {
        ViewThatFits(in: .horizontal) {
            ZStack(alignment: .center) {
                VStack(alignment: .center, spacing: 4) {
                    Text("\(parentSession.title)")
                        .font(.bodyRegular)
                        .foregroundColor(.secondary)
                    Text("Slide \(selectedSession.slideNumber)")
                        .font(.title3Bold)
                        .foregroundColor(.primary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                
                HStack {
                    Spacer()
                    nextSlideButton
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            
            // Fallback layout if the window is pushed to its thinnest size
            VStack(spacing: 12) {
                VStack(spacing: 4) {
                    Text("\(parentSession.title)").font(.bodyRegular).foregroundColor(.secondary)
                    Text("Slide \(selectedSession.slideNumber)").font(.title3Bold).foregroundColor(.primary)
                }
                nextSlideButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
        }
    }
    
    private var secondHeaderView: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 24) {
                Text(selectedSession.date.wibDisplayString)
                    .font(.title2Bold)
                
                StatusBadge(fillerCount: selectedSession.fillerCount)
                
                Spacer()
            }
            
            VStack(alignment: .leading, spacing: 12) {
                Text(selectedSession.date.wibDisplayString)
                    .font(.title2Bold)
                
                StatusBadge(fillerCount: selectedSession.fillerCount)
            }
        }
        .padding(.top, 24)
    }
    
    private var mainTranscriptCard: some View {
        VStack(alignment: .leading, spacing: 24) {
            if selectedSession.transcript.isEmpty && selectedSession.highlightedSegments.isEmpty {
                Text("No transcript available.")
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text(highlightedTranscript(for: selectedSession))
                    .font(.bodyRegular)
                    .lineSpacing(6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(EdgeInsets(top: 32, leading: 32, bottom: 32, trailing: 32))
        .floatingCard(padding: 0)
    }
    
    private var nextSlideButton: some View {
        Group {
            if let nextSlide = nextSlideSession {
                Button {
                    router.sidebarSelection = .slide(presentationID: parentSession.id, slideNumber: nextSlide.slideNumber)
                } label: {
                    Text(isLastSlide ? "Back to First" : "Next Slide")
                        .font(.bodyMedium)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.gray.opacity(0.1))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .onAppear {
            if let url = selectedSession.audioFileURL {
                audioPlayer.load(url: url)
            }
        }
        .onChange(of: selectedSession.id) { _, _ in
            if let url = selectedSession.audioFileURL {
                audioPlayer.load(url: url)
            }
        }
        .onChange(of: initialSession.id) { _, _ in
            selectedSession = initialSession
        }
    }
}
