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
                    FillerSummaryRow(timestamp: "[00:00]", text: "Selamat pagi semuanya, umm... terima kasih sudah hadir. Hari ini saya akan membahas mengenai pentingnya komunikasi yang efektif dalam lingkungan kerja.", fillerKeyword: "umm")
                    Divider()
                    FillerSummaryRow(timestamp: "[00:43]", text: "Jadi, ehm, komunikasi itu sebenarnya bukan hanya tentang berbicara, tetapi juga tentang bagaimana kita mendengarkan dan memahami orang lain.", fillerKeyword: "ehm")
                    Divider()
                    FillerSummaryRow(timestamp: "[02:17]", text: "Kemudian, saya ingin membahas beberapa tantangan yang sering dihadapi. Misalnya, kurangnya komunikasi, perbedaan persepsi, atau penggunaan media komunikasi yang tidak tepat. Nah, aaa... tantangan-tantangan ini perlu diatasi agar proses kerja dapat berjalan lebih lancar.", fillerKeyword: "aaa...")
                    Divider()
                }
            }
            
            Spacer()
            
            // MARK: - Bottom Action Area
            VStack(spacing: 16) {
                AudioPlaybackView(player: AudioPlayer(), fillerEvents: session.fillerEvents, slideAttempts: session as? SlideAttempt != nil ? [session as! SlideAttempt] : [])
                
                Button(action: { print("Practice tapped") }) {
                    Text("Practice This Section Again")
                        .foregroundStyle(.white)
                        .font(.bodyBold)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(RoundedRectangle(cornerRadius: Radius.mediumCornerSize).fill(Color.Brand.primary))
                }
                .buttonStyle(.plain)
            }
            .floatingCard(padding: 24)
        }
        .frame(width: 450)
        .floatingCard(padding: 32)
    }
}

// MARK: - Custom Row with Play Button
private struct FillerSummaryRow: View {
    let timestamp: String
    let text: String
    let fillerKeyword: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            
            // Play Button & Timestamp
            HStack(spacing: 6) {
                Image(systemName: "play.fill")
                    .font(.body)
                    .foregroundColor(.secondary)
                Text(timestamp)
                    .font(.body.monospacedDigit())
                    .foregroundColor(.secondary)
            }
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

