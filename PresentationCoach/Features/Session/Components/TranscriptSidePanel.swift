//
//  TranscriptSidebarPanel.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

struct TranscriptSidePanel: View {
    let parentSession: SpeechSession
    let selectedSession: SpeechSession
    @Binding var isPresented: SpeechSession?
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            
            // Header: Action buttons & title
            HStack(spacing: 8) {
                Button(action: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        isPresented = nil
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(.secondary)
                        .padding(8)
                        .background(Color(.lightGray).opacity(0.18))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                
                //                Button {
                //                   //
                //                } label: {
                //
                //                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                //                        .font(.bodyBold)
                //                        .foregroundColor(.secondary)
                //                        .padding(8)
                //                        .background(Color(.lightGray).opacity(0.18))
                //                        .clipShape(Circle())
                //                }
                //                .buttonStyle(.plain)
                
                Spacer()
                
                Text("Transcript of \(selectedSession.title)")
                    .font(.bodyBold)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                
                
                Spacer()
                
                HStack(spacing: 4) {
                    Image(systemName: selectedSession.fillerCount > 1 ? Icon.info : Icon.checkmarkCircle)
                    Text(selectedSession.fillerCount > 1 ? "Need Practice" : "Doing Good")
                        .font(.bodySemibold)
                }
                .padding(6)
                .foregroundStyle(selectedSession.fillerCount > 1 ? .red : .green)
                .background(selectedSession.fillerCount > 1 ? Color.red.opacity(0.1) : Color.green.opacity(0.1))
                .cornerRadius(Radius.smallCornerSize)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 20)
            
            // Transcript Text Content View
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    TranscriptSegmentView(timestamp: "[00:00]", text: "Selamat pagi semuanya, umm... terima kasih sudah hadir. Hari ini saya akan membahas mengenai pentingnya komunikasi yang efektif dalam lingkungan kerja.", fillerKeyword: "umm")
                    
                    TranscriptSegmentView(timestamp: "[01:25]", text: "Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim.", fillerKeyword: "Eee...")
                    
                    TranscriptSegmentView(timestamp: "[00:00]", text: "Selamat pagi semuanya, umm... terima kasih sudah hadir. Hari ini saya akan membahas mengenai pentingnya komunikasi yang efektif dalam lingkungan kerja.", fillerKeyword: "umm")
                    
                    TranscriptSegmentView(timestamp: "[01:25]", text: "Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim.", fillerKeyword: "Eee...")
                    
                    TranscriptSegmentView(timestamp: "[00:00]", text: "Selamat pagi semuanya, umm... terima kasih sudah hadir. Hari ini saya akan membahas mengenai pentingnya komunikasi yang efektif dalam lingkungan kerja.", fillerKeyword: "umm")
                    
                    TranscriptSegmentView(timestamp: "[01:25]", text: "Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim.", fillerKeyword: "Eee...")
                }
                .padding(.horizontal, 24)
            }
            
            Spacer()
            
            BottomTranscriptView(hasPracticeButton: true)
                .padding(.horizontal, 18)
                .padding(.bottom, 12)
        }
        .frame(width: 500)
        .background(Color(.windowBackgroundColor))
        .cornerRadius(24)
        .padding(.vertical, 8)
        .padding(.trailing, 8)
        .shadow(color: Color.black.opacity(0.2), radius: 16, x: -8, y: 4)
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
                .font(.caption.monospacedDigit())
                .foregroundColor(.secondary)
                .fontWeight(.medium)
            
            // Highlights red formatting logic via standard Text concatenation
            textWithHighlights(fullText: text, target: fillerKeyword)
                .font(.body)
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

#Preview {
    TranscriptSidePanel(
        parentSession: SpeechSession.dummyError,
        selectedSession: SpeechSession.dummyError,
        isPresented: .constant(SpeechSession.dummyError)
    )
}
