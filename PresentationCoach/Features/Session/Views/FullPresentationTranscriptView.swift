//
//  FullTranscriptView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI
import SwiftData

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
                        .font(.title2Bold)
                    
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
                        ForEach(session.slideAttempts.sorted(by: { $0.slideNumber < $1.slideNumber }).enumerated(), id: \.offset) { index, slide in
                            VStack(alignment: .leading, spacing: 16) {
                                HStack(spacing: 12) {
                                    Text("Slide \(slide.slideNumber)")
                                        .fontWeight(.bold)
                                        .foregroundColor(.primary)
                                    
                                    Text("[\(slide.duration.asDurationString)]")
                                        .foregroundColor(.secondary)
                                }
                                .font(.body)
                                
                                Text(highlightedTranscript(for: slide))
                                    .font(.body)
                                    .lineSpacing(6)
                                    .foregroundColor(.primary)
                            }
                            .padding(.horizontal, 32)
                            .padding(.vertical, 24)
                            
                            // Divider on each transcript segment
                            if index < session.slideAttempts.count - 1 {
                                Divider()
                                    .padding(.horizontal, 32)
                            }
                        }
                    }
                    .background(Color(NSColor.controlBackgroundColor))
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.largeCornerSize)
                            .strokeBorder(Color.black.opacity(0.06), lineWidth: 1)
                    )
                    .shadow(color: Color.black.opacity(0.02), radius: 6, x: 0, y: 3)
                    .padding(.horizontal, 42)
                    .padding(.vertical, 24)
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
                .padding(.vertical, 10)
                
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
            .onDisappear {
                if audioPlayer.isPlaying {
                    audioPlayer.playPause()
                }
            }
        }
    }
}
