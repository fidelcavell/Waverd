//
//  FullTranscriptView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 09/06/26.
//

import SwiftUI

// MARK: - [TEMPORARY DUMMY] Data Model
struct TranscriptSegmentX: Identifiable {
    let id = UUID()
    let slideNumber: Int
    let timestamp: String
    let text: String
}

struct FullPresentationTranscriptView: View {
    @EnvironmentObject var router: Router
    @EnvironmentObject var recordingVM: RecordingViewModel
    
    let xTranscriptSegments = [
        TranscriptSegmentX(
            slideNumber: 1,
            timestamp: "00:00",
            text: "Selamat pagi semuanya, umm... terima kasih sudah hadir. Hari ini saya akan membahas mengenai pentingnya komunikasi yang efektif dalam lingkungan kerja.\n\nJadi, ehm, komunikasi itu sebenarnya bukan hanya tentang berbicara, tetapi juga tentang bagaimana kita mendengar dan memahami orang lain. Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim."
        ),
        TranscriptSegmentX(
            slideNumber: 2,
            timestamp: "01:25",
            text: "Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim."
        ),
        TranscriptSegmentX(
            slideNumber: 3,
            timestamp: "01:25",
            text: "Kemudian, saya ingin membahas beberapa tantangan yang sering dihadapi. Misalnya, kurangnya komunikasi, perbedaan persepsi, atau penggunaan media komunikasi yang tidak tepat. Nah, aaa... tantangan-tantangan ini perlu diatasi agar proses kerja dapat berjalan lebih lancar."
        ),
        TranscriptSegmentX(
            slideNumber: 4,
            timestamp: "00:00",
            text: "Selamat pagi semuanya, umm... terima kasih sudah hadir. Hari ini saya akan membahas mengenai pentingnya komunikasi yang efektif dalam lingkungan kerja.\n\nJadi, ehm, komunikasi itu sebenarnya bukan hanya tentang berbicara, tetapi juga tentang bagaimana kita mendengar dan memahami orang lain. Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim."
        ),
        TranscriptSegmentX(
            slideNumber: 5,
            timestamp: "01:25",
            text: "Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim."
        ),
        TranscriptSegmentX(
            slideNumber: 6,
            timestamp: "01:25",
            text: "Kemudian, saya ingin membahas beberapa tantangan yang sering dihadapi. Misalnya, kurangnya komunikasi, perbedaan persepsi, atau penggunaan media komunikasi yang tidak tepat. Nah, aaa... tantangan-tantangan ini perlu diatasi agar proses kerja dapat berjalan lebih lancar."
        ),
        TranscriptSegmentX(
            slideNumber: 7,
            timestamp: "00:00",
            text: "Selamat pagi semuanya, umm... terima kasih sudah hadir. Hari ini saya akan membahas mengenai pentingnya komunikasi yang efektif dalam lingkungan kerja.\n\nJadi, ehm, komunikasi itu sebenarnya bukan hanya tentang berbicara, tetapi juga tentang bagaimana kita mendengar dan memahami orang lain. Kalau kita lihat di banyak perusahaan, umm, sering kali masalah yang muncul bukan karena kurangnya kemampuan teknis, melainkan karena adanya kesalahpahaman dalam penyampaian informasi. Nah, karena itu, kemampuan berkomunikasi menjadi sangat penting. Eee... saya ulang sedikit, yang saya maksud adalah komunikasi yang jelas dapat membantu mengurangi kesalahan dan meningkatkan kerja sama tim."
        ),
    ]
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 16) {
                Text("10 May 2026 19:00 WIB")
                    .font(.title3Bold)
                
                Spacer()
                
                Button {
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
                    ForEach(xTranscriptSegments.enumerated(), id: \.element.id) { index, segment in
                        VStack(alignment: .leading, spacing: 16) {
                            HStack(spacing: 8) {
                                Text("Slide \(segment.slideNumber)")
                                    .fontWeight(.bold)
                                    .foregroundColor(.primary)
                                
                                Button(action: {}) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "play.fill")
                                            .font(.bodyRegular)
                                        Text("[\(segment.timestamp)]")
                                    }
                                    .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .font(.body)
                            
                            Text(segment.text)
                                .font(.body)
                                .lineSpacing(6)
                                .foregroundColor(.primary)
                        }
                        .padding(.horizontal, 32)
                        .padding(.vertical, 24)
                        
                        // Divider on each transcript segment
                        if index < xTranscriptSegments.count - 1 {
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
                .padding(.vertical, 20)
            }
            
            BottomTranscriptView(session: SpeechSession(), hasPracticeButton: false)
                .padding(.horizontal, 42)
                .padding(.vertical, 12)
        }
        .navigationTitle("Full Transcript")
    }
}

// MARK: - Sub-Component: Transcript Section Card
private struct TranscriptSectionCard: View {
    let segment: TranscriptSegmentX
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("Slide \(segment.slideNumber)")
                    .fontWeight(.bold)
                    .foregroundColor(.primary)
                
                Button(action: {}) {
                    HStack(spacing: 4) {
                        Image(systemName: "play.fill")
                            .font(.bodyRegular)
                        Text("[\(segment.timestamp)]")
                    }
                    .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .font(.subheadline)
            
            Text(segment.text)
                .font(.body)
                .lineSpacing(5)
                .foregroundColor(.primary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(NSColor.controlBackgroundColor))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                .strokeBorder(Color.black.opacity(0.05), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.02), radius: 4, x: 0, y: 2)
    }
}

#Preview {
    FullPresentationTranscriptView()
}
