//
//  FullTranscriptView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

struct FullPresentationTranscriptView: View {
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    let session: FullAttempt
    @State private var audioPlayer = AudioPlayer()
    
    @State private var showFillerSidebar = false
    
    var body: some View {
        ZStack(alignment: .trailing) {
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    Text(session.date.formatted(date: .abbreviated, time: .shortened))
                        .font(.title3Bold)
                    
                    Spacer()
                    
                    Button {
                        if let presentation = session.presentation {
                            recordingVM.configureForPractice(
                                presentationID: presentation.id,
                                slide: nil,
                                keynotePath: presentation.keynotePath.isEmpty ? nil : presentation.keynotePath,
                                firstSlide: presentation.firstSlide,
                                lastSlide: presentation.lastSlide
                            )
                        }
                        router.path.append(RecordingRoute.active)
                    } label: {
                        Text("Practice again")
                            .font(.body)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(
                                RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                                    .fill(Color.Brand.primary)
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(recordingVM.isBackgroundProcessing)
                }
                .padding(.horizontal, 42)
                .padding(.vertical, 16)
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 8) {
                                Text("Full Presentation")
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                                
                                Button(action: {
                                    audioPlayer.seek(to: 0)
                                    if !audioPlayer.isPlaying {
                                        audioPlayer.playPause()
                                    }
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "play.fill")
                                            .font(.bodyRegular)
                                        Text("[00:00]")
                                    }
                                    .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .font(.body)
                            
                            Text(highlightedTranscript(for: session))
                                .font(.body)
                                .lineSpacing(6)
                                .foregroundColor(.primary)
                        }
                        .padding(.horizontal, 32)
                        .padding(.vertical, 24)
                    }
                    .background(Color(NSColor.controlBackgroundColor))
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.largeCornerSize)
                            .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.02), radius: 6, x: 0, y: 3)
                    .padding(.horizontal, 42)
                    .padding(.vertical, 20)
                }
                
                BottomTranscript(
                    session: session,
                    hasPracticeButton: false,
                    onFillerSummaryTapped: {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            showFillerSidebar = true
                        }
                    },
                    audioPlayer: audioPlayer
                )
                .padding(.horizontal, 42)
                .padding(.vertical, 12)
            }
            
            if showFillerSidebar {
                Color.black.opacity(0.15)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            showFillerSidebar = false
                        }
                    }
                    .transition(.opacity)
                
                FillerSummarySidePanelView(isPresented: $showFillerSidebar, session: session)
                    .transition(.move(edge: .trailing))
                    .zIndex(2)
            }
        }
        .navigationTitle("Full Transcript")
        .onAppear {
            if let url = session.audioFileURL {
                audioPlayer.load(url: url)
            }
        }
    }
}

// MARK: - Helpers
extension FullPresentationTranscriptView {
    private func highlightedTranscript(for session: FullAttempt) -> AttributedString {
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
