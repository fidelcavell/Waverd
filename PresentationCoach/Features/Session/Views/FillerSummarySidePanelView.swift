//
//  FillerSummarySidebarView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 15/06/26.
//
import SwiftUI

struct FillerSummarySidePanelView: View {
    @Binding var isPresented: Bool
    let session: TranscriptProvider
    @State private var audioPlayer = AudioPlayer()
    
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            
            // MARK: - Header
            HStack (spacing: 32) {
                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        isPresented = false
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.secondary)
                        .padding(10)
                        .background(Color(.lightGray).opacity(0.18))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                
                Text("Filler Summary")
                    .font(.titleRegular)
                    .foregroundStyle(.primary)
                
                Spacer()
            }
            .padding(.bottom, 32)
            
            // MARK: - Transcript List
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if fillerSummaries.isEmpty {
                        Text("No fillers detected in this session. Great job!")
                            .font(.bodyRegular)
                            .foregroundColor(.secondary)
                            .padding(.vertical, 20)
                    } else {
                        ForEach(Array(fillerSummaries.enumerated()), id: \.offset) { index, item in
                            FillerSummaryRow(timestamp: formatTime(item.start), text: item.context, fillerKeyword: item.keyword) {
                                audioPlayer.seek(to: item.start)
                                if !audioPlayer.isPlaying {
                                    audioPlayer.playPause()
                                }
                            }
                            Divider()
                        }
                    }
                }
            }
            
            Spacer()
            
            // MARK: - Bottom Action Area
            VStack(spacing: 16) {
                AudioPlayback(audioPlayer: audioPlayer, highlightedSegments: session.highlightedSegments, slideAttempts: session as? SlideAttempt != nil ? [session as! SlideAttempt] : [])
                
                Button {
                    if let slideAttempt = session as? SlideAttempt,
                       let parent = slideAttempt.parentPresentation {
                        recordingVM.configureForPractice(
                            presentationID: parent.id,
                            slide: slideAttempt.slideNumber,
                            keynotePath: parent.keynotePath.isEmpty ? nil : parent.keynotePath,
                            firstSlide: parent.firstSlide,
                            lastSlide: parent.lastSlide
                        )
                        
                        router.path.append(RecordingRoute.practice)
                    } else if let fullAttempt = session as? FullAttempt,
                              let presentation = fullAttempt.presentation {
                        recordingVM.configureForPractice(
                            presentationID: presentation.id,
                            slide: nil,
                            keynotePath: presentation.keynotePath.isEmpty ? nil : presentation.keynotePath,
                            firstSlide: presentation.firstSlide,
                            lastSlide: presentation.lastSlide
                        )
                        
                        router.path.append(RecordingRoute.active)
                    }
                } label: {
                    Text(session is FullAttempt ? "Practice Full Presentation Again" : "Practice This Section Again")
                        .foregroundStyle(.white)
                        .font(.bodyBold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: Radius.mediumCornerSize).fill(Color.Brand.primary))
                }
                .buttonStyle(.plain)
                .disabled(recordingVM.isBackgroundProcessing)
            }
            .floatingCard(padding: 24)
        }
        .frame(width: 450)
        .floatingCard(padding: 32)
        .onAppear {
            if let full = session as? FullAttempt, let url = full.audioFileURL {
                audioPlayer.load(url: url)
            } else if let slide = session as? SlideAttempt, let url = slide.audioFileURL {
                audioPlayer.load(url: url)
            }
        }
    }
    
    // Dynamically build the context around each filler word
    private var fillerSummaries: [(keyword: String, context: String, start: TimeInterval)] {
        let segments = session.highlightedSegments
        var results = [(String, String, TimeInterval)]()
        
        for (i, segment) in segments.enumerated() {
            if segment.isFiller {
                let startIdx = max(0, i - 5)
                let endIdx = min(segments.count - 1, i + 5)
                let contextWords = segments[startIdx...endIdx].map { $0.word }
                let context = contextWords.joined(separator: " ")
                let start = segment.start ?? 0
                results.append((segment.word, context, start))
            }
        }
        return results
    }
    
    private func formatTime(_ time: TimeInterval) -> String {
        let minutes = Int(time) / 60
        let seconds = Int(time) % 60
        return String(format: "[%02d:%02d]", minutes, seconds)
    }
}

// MARK: - Custom Row with Play Button
private struct FillerSummaryRow: View {
    let timestamp: String
    let text: String
    let fillerKeyword: String
    let onPlayTapped: () -> Void
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            
            // Play Button & Timestamp
            Button(action: onPlayTapped) {
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                        .font(.body)
                        .foregroundColor(Color.Brand.primary)
                    Text(timestamp)
                        .font(.body.monospacedDigit())
                        .foregroundColor(.secondary)
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 2)
            
            textWithHighlights(fullText: text, target: fillerKeyword)
                .font(.bodyRegular)
                .lineSpacing(4)
                .foregroundColor(.primary)
        }
    }
    
    private func textWithHighlights(fullText: String, target: String) -> Text {
        guard !target.isEmpty, fullText.contains(target) else { return Text(fullText) }
        let parts = fullText.components(separatedBy: target)
        var resultText = Text("")
        
        for (index, part) in parts.enumerated() {
            resultText = Text("\(resultText)\(part)")
            if index < parts.count - 1 {
                resultText = resultText + Text(target).foregroundColor(.red)
            }
        }
        return resultText
    }
}

