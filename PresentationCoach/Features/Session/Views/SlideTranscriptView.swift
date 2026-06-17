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
    private var formattedDisplayDate: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd MMM yyyy HH:mm 'WIB'"
        formatter.locale = Locale(identifier: "id_ID")
        return formatter.string(from: selectedSession.date)
    }
    
    var body: some View {
        ZStack(alignment: .trailing) {
            ScrollView {
                VStack(alignment: .center, spacing: 32) {
                    // MARK: - Custom Header
                    ZStack {
                        VStack(spacing: 8) {
                            Text(parentSession.title)
                                .font(.bodyRegular)
                                .foregroundColor(.primary)
                            
                            Text("Slide \(selectedSession.slideNumber)")
                                .font(.title3Bold)
                                .foregroundColor(.primary)
                        }
                        
                        HStack {
                            Spacer()
                            
                            if let nextSlide = nextSlideSession {
                                Button(action: {
                                    if let nextSlide = nextSlideSession {
                                        withAnimation(.easeInOut(duration: 0.3)) {
                                            selectedSession = nextSlide
                                        }
                                    }
                                }) {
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
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 16)
                    
                    Group {
                        // MARK: - Big Header (Date & Badge)
                        HStack(spacing: 24) {
                            Text(formattedDisplayDate)
                                .font(.largeTitleBold)
                            
                            HStack(spacing: 8) {
                                Image(systemName: selectedSession.fillerCount > 1 ? Icon.info : Icon.checkmarkCircle)
                                Text(selectedSession.fillerCount > 1 ? "Need Practice" : "Doing Good")
                                    .font(.bodySemibold)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .foregroundStyle(selectedSession.fillerCount > 1 ? .red : .green)
                            .background(selectedSession.fillerCount > 1 ? Color.red.opacity(0.1) : Color.green.opacity(0.1))
                            .clipShape(Capsule())
                            
                            Spacer()
                        }
                        .padding(.top, 40)
                        
                        // MARK: - The Main Floating Card
                        VStack(spacing: 0) {
                            VStack(alignment: .leading, spacing: 24) {
                                if selectedSession.transcript.isEmpty && selectedSession.highlightedSegments.isEmpty {
                                    Text("No transcript available.")
                                        .foregroundColor(.secondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                } else {
                                    Text(highlightedTranscript(for: selectedSession))
                                        .font(.bodyRegular)
                                        .lineSpacing(4)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding(32)
                            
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
                        }
                        .floatingCard(padding: 0)
                    }
                    .frame(maxWidth: 900)
                    
                }
                .frame(maxWidth: .infinity)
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

// MARK: - Segment Components & Helpers
extension SlideTranscriptView {
    private func highlightedTranscript(for session: SlideAttempt) -> AttributedString {
        let segments = session.highlightedSegments
        guard !segments.isEmpty else { return AttributedString(session.transcript) }
        
        var attributed = AttributedString()
        for (index, segment) in segments.enumerated() {
            var part = AttributedString(segment.word)
            if segment.isFiller {
                part.foregroundColor = .red
                part.backgroundColor = .red.opacity(0.12)
            } else if segment.word == "[pause]" {
                part.foregroundColor = .gray
            }
            attributed.append(part)
            if index < segments.count - 1 {
                attributed.append(AttributedString(" "))
            }
        }
        return attributed
    }
}
