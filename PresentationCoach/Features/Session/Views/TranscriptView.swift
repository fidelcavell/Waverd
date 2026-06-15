//
//  TranscriptView.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 15/06/26.
//
//

import SwiftUI

struct TranscriptFullscreenView: View {
    let parentSession: SpeechSession
    let selectedSession: SpeechSession
    
    @State private var showFillerSidebar = false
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
                        Text("\(selectedSession.title)")
                            .font(.bodyRegular)
                            .foregroundColor(.primary)
                        
                        HStack {
                            Spacer()
                            
                            Button(action: { print("Next Slide Tapped") }) {
                                Text("Next Slide")
                                    .font(.bodyMedium)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                    .background(Color.gray.opacity(0.1))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 32)
                    .padding(.top, 16)
                    // MARK: - Big Header (Date & Badge)
                    HStack(spacing: 16) {
                        Text(formattedDisplayDate)
                            .font(.largeTitleBold)
                        
                        HStack(spacing: 4) {
                            Image(systemName: selectedSession.fillerCount > 1 ? Icon.info : Icon.checkmarkCircle)
                            Text(selectedSession.fillerCount > 1 ? "Need Practice" : "Doing Good")
                                .font(.bodySemibold)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .foregroundStyle(selectedSession.fillerCount > 1 ? .red : .green)
                        .background(selectedSession.fillerCount > 1 ? Color.red.opacity(0.1) : Color.green.opacity(0.1))
                        .clipShape(Capsule())
                    }
                    .padding(.top, 40)
                    
                    // MARK: - The Main Floating Card
                    VStack(spacing: 0) {
                        
                        // 1. Transcript Content
                        VStack(alignment: .leading, spacing: 24) {
                            TranscriptSegmentView(timestamp: "[00:00]", text: "Selamat pagi semuanya, umm... terima kasih sudah hadir. Hari ini saya akan membahas mengenai pentingnya komunikasi yang efektif dalam lingkungan kerja.", fillerKeyword: "umm")
                            
                            TranscriptSegmentView(timestamp: "[01:25]", text: "Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim.", fillerKeyword: "Eee...")
                            
                            TranscriptSegmentView(timestamp: "[01:55]", text: "Selanjutnya, mari kita lihat beberapa manfaat komunikasi yang baik. Pertama, komunikasi yang efektif dapat meningkatkan produktivitas. Kedua, dapat memperkuat hubungan antaranggota tim. Dan ketiga, ehm, dapat membantu proses pengambilan keputusan menjadi lebih cepat dan tepat.", fillerKeyword: "ehm")
                        }
                        .padding(32)
                        
                        // 2. Bottom Actions (Stats & Audio)
                        BottomTranscriptView(
                            hasPracticeButton: true,
                            onFillerSummaryTapped: {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                    showFillerSidebar = true
                                }
                            }
                        )
                    }
                    .frame(maxWidth: 900)
                    .floatingCard(padding: 0)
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
                
                FillerSummarySidebarView(isPresented: $showFillerSidebar, session: selectedSession)
                    .transition(.move(edge: .trailing))
                    .zIndex(2)
            }
        }
    }
}

// MARK: - Segment Components & Helpers
private struct TranscriptSegmentView: View {
    let timestamp: String
    let text: String
    let fillerKeyword: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(timestamp)
                .font(.body.monospacedDigit())
                .foregroundColor(.secondary)
            
            // Highlights red formatting logic via standard Text concatenation
            textWithHighlights(fullText: text, target: fillerKeyword)
                .font(.bodyRegular)
                .lineSpacing(4)
                .foregroundColor(.primary)
        }
    }
    
    // Quick custom highlight logic parser helper
    private func textWithHighlights(fullText: String, target: String) -> Text {
        guard !target.isEmpty, fullText.contains(target) else { return Text(fullText) }
        let parts = fullText.components(separatedBy: target)
        var resultText = Text("")
        
        for (index, part) in parts.enumerated() {
            resultText = Text("\(resultText)\(part)")
            if index < parts.count - 1 {
                resultText = resultText + Text(target).foregroundColor(.red).bold()
            }
        }
        return resultText
    }
}
