import SwiftData
import SwiftUI
import AppKit

enum DashboardState {
    case empty
    case inProgress
    case finished
}

struct HomeView: View {
    // MARK: - Data & Logic Anchors
    @Query(
        filter: #Predicate<SpeechSession> { $0.kind == "master" },
        sort: \SpeechSession.date,
        order: .reverse
    ) private var sessions: [SpeechSession]
    
    @StateObject private var recordingVM = RecordingViewModel()
    
    @State private var testingState: DashboardState = .inProgress
    @State private var isShowingTitlePrompt = false
    @State private var draftPresentationTitle = ""
    @State private var isShowingRecordingView = false
    
    @AppStorage("hasCompletedOnboarding")
    private var hasCompletedOnboarding = false
    
    var body: some View {
        // MARK: - Detail Canvas Column (Isolated)
        VStack(alignment: .leading, spacing: 0) {
            // Main Header Area
            HStack {
                Text("FillerGoneGone")
                    .font(.largeTitle)
                Spacer()
                
                if testingState != .empty {
                    Button(action: onAddNewRecording) {
                        Label("Latihan Baru", systemImage: "plus")
                            .font(.body.weight(.medium))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.Brand.primary)
                    .controlSize(.regular)
                    .buttonBorderShape(.capsule)
                }
            }
            .padding(.top, 20)
            .padding(.horizontal, 32)
            .padding(.bottom, 80)
            
            // State Router
            Group {
                switch testingState {
                case .empty:
                    EmptyStateView(recordingVM: recordingVM, onAddNewRecording: onAddNewRecording)
                case .inProgress:
                    InProgressStateView()
                case .finished:
                    FinishedStateView(recordingVM: recordingVM, onAddNewRecording: onAddNewRecording)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.windowBackgroundColor))
        .sheet(isPresented: $isShowingTitlePrompt) {
            PresentationTitlePrompt(
                title: $draftPresentationTitle,
                onCancel: {
                    draftPresentationTitle = ""
                    isShowingTitlePrompt = false
                },
                onSave: { title in
                    recordingVM.setPresentationTitle(title)
                    draftPresentationTitle = ""
                    isShowingTitlePrompt = false
                    isShowingRecordingView = true
                }
            )
        }
        .navigationDestination(isPresented: $isShowingRecordingView) {
            RecordingView(vm: recordingVM)
                .onDisappear {
                    isShowingRecordingView = false
                }
                .navigationBarBackButtonHidden(true)
        }
        .sheet(isPresented: Binding(
            get: { !hasCompletedOnboarding },
            set: { _ in }
        )) {
            OnboardingView()
                .interactiveDismissDisabled()
        }
    }
    
    func onAddNewRecording() {
        draftPresentationTitle = ""
        isShowingTitlePrompt = true
    }
}

// MARK: - Empty State UI Slice

private struct EmptyStateView: View {
    @ObservedObject var recordingVM: RecordingViewModel
    let onAddNewRecording: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "folder.badge.questionmark")
                .font(.system(size: 48, weight: .regular))
                .foregroundStyle(Color.Brand.primary)
                .frame(width: 120, height: 120)
                .background(Color.white)
                .clipShape(Circle())
                .shadow(color: Color.black.opacity(0.15), radius: 12, x: 0, y: 4)
            
            Text("Belum ada latihan yang\nsedang berlangsung")
                .font(.titleRegular)
                .multilineTextAlignment(.center)
            
            Text("Rekam latihan presentasi kamu sekarang\ndan dapatkan umpan balik yang jelas")
                .font(.bodyRegular)
                .multilineTextAlignment(.center)
            
            Button(action: onAddNewRecording) {
                Label("Mulai Latihan Baru", systemImage: "plus")
                    .font(.bodyMedium)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color.Brand.primary)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
// MARK: - In Progress UI Slice

private struct InProgressStateView: View {
    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .top, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 32) {
                        
                        // Active Practice Section
                        VStack(alignment: .leading, spacing: 32) {
                            Text("Latihan Berlangsung")
                                .font(.titleBold)
                                .foregroundStyle(.secondary)
                            
                            // Main Active Floating Card
                            VStack(alignment: .leading, spacing: 20) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Pitching Client")
                                        .font(.titleBold)
                                    Text("26 May 2026")
                                        .font(.bodyRegular)
                                        .foregroundStyle(.secondary)
                                }
                                
                                // Metric Rows
                                VStack(spacing: 16) {
                                    OverviewRow(title: "Definisi", pillText: "Baik", pillIcon: Icon.checkmark, pillColor: .green, count: 3)
                                    OverviewRow(title: "Kekurangan", pillText: "Cukup", pillIcon: Icon.checkmark, pillColor: .red, count: 13)
                                    OverviewRow(title: "Kelebihan", pillText: "Perlu Latihan", pillIcon: Icon.info, pillColor: .red, count: 28)
                                }
                                
                                // Secondary CTA
                                Button(action: { }) {
                                    Text("Lanjutkan Latihan")
                                        .font(.bodyMedium)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 10)
                                }
                                .buttonStyle(.plain)
                                .background(Color.Brand.tertiary, in: Capsule())
                                .foregroundStyle(Color.Brand.primary)
                            }
                            .padding(24)
                            .background(Color(NSColor.controlBackgroundColor), in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
                            .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
                        }
                    }
                    .padding(.horizontal, 32)
                    .padding(.bottom, 40)
                }
                .frame(width: geo.size.width * 0.6)
                
                Divider()
                
                VStack(alignment: .leading, spacing: 32) {
                    Text("Latihan Selesai")
                        .font(.titleBold)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 32)
                    
                    // Completed Sessions List
                    ScrollView {
                        VStack(spacing: 16) {
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                        }
                        .padding(.horizontal, 32)
                        .padding(.bottom, 40)
                    }
                }
                .frame(width: geo.size.width * 0.4)
            }
        }
    }
}

// MARK: - Finished UI Slice

private struct FinishedStateView: View {
    @ObservedObject var recordingVM: RecordingViewModel
    let onAddNewRecording: () -> Void
    
    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .top, spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 32) {
                        Text("Latihan Berlangsung")
                            .font(.titleBold)
                            .foregroundStyle(.secondary)
                        
                        VStack(spacing: 24) {
                            Image(systemName: "folder.badge.questionmark")
                                .font(.system(size: 48, weight: .regular))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(Color.Brand.primary)
                                .frame(width: 120, height: 120)
                                .background(Color.white)
                                .clipShape(Circle())
                                .shadow(color: Color.black.opacity(0.15), radius: 12, x: 0, y: 4)
                            
                            VStack(spacing: 8) {
                                Text("Belum ada latihan yang\nsedang berlangsung")
                                    .font(.titleRegular)
                                    .multilineTextAlignment(.center)
                                
                                Text("Rekam latihan presentasi kamu sekarang\ndan dapatkan umpan balik yang jelas")
                                    .font(.bodyRegular)
                                    .multilineTextAlignment(.center)
                            }
                            
                            Button(action: onAddNewRecording) {
                                Label("Mulai Latihan Baru", systemImage: "plus")
                                    .font(.bodyMedium)
                                    .padding(.horizontal, 24)
                                    .padding(.vertical, 4)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Color.Brand.primary)
                            .buttonBorderShape(.capsule)
                            .controlSize(.large)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(40)
                        .background(Color(NSColor.controlBackgroundColor), in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
                        .shadow(color: Color.black.opacity(0.06), radius: 10, x: 0, y: 4)
                    }
                    .padding(.horizontal, 32)
                    .padding(.bottom, 40)
                    .frame(minHeight: geo.size.height)
                }
                .frame(width: geo.size.width * 0.6)
                
                Divider()
                
                VStack(alignment: .leading, spacing: 32) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Latihan Selesai")
                            .font(.titleBold)
                            .foregroundStyle(.secondary)
                        
                        Spacer()
                        
                        Button(action: { }) {
                            Text("Lihat Semua >")
                                .font(.title3Regular)
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 32)
                    
                    // Completed Sessions List
                    ScrollView {
                        VStack(spacing: 16) {
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                            CompletedSessionCard(title: "Biodesel Nuklir AB", date: "26 May 2026", progress: "71%", initialFillers: 15, finalFillers: 5)
                        }
                        .padding(.horizontal, 32)
                        .padding(.bottom, 40)
                    }
                }
                .frame(width: geo.size.width * 0.4)
            }
        }
    }
}

// MARK: - Reusable Components

// Status Overview
private struct OverviewRow: View {
    let title: String
    let pillText: String
    let pillIcon: String
    let pillColor: Color
    let count: Int
    
    var body: some View {
        HStack {
            Text(title)
                .font(.bodyRegular)
            Spacer()
            
            Label(pillText, systemImage: pillIcon)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(pillColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(pillColor.opacity(0.15), in: Capsule())
            
            Text("\(count) Filler")
                .font(.body)
                .frame(width: 60, alignment: .trailing)
            
            Image(systemName: Icon.rightArrow)
                .font(.bodyBold)
                .foregroundStyle(.tertiary)
                .padding(.leading, 8)
        }
    }
}

// Card Latihan Selesai
private struct CompletedSessionCard: View {
    let title: String
    let date: String
    let progress: String
    let initialFillers: Int
    let finalFillers: Int
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Text(title)
                        .font(.title3Regular)
                    Text(date)
                        .font(.bodyRegular)
                        .foregroundStyle(.secondary)
                }
                
                HStack(spacing: 8) {
                    Text("\(initialFillers) Fillers")
                        .font(.title2Bold)
                    Image(systemName: "arrow.right")
                        .font(.title2Bold)
                    Text("\(finalFillers) Fillers")
                        .font(.title2Bold)
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                Text("PROGRESS")
                    .font(.bodyRegular)
                    .foregroundStyle(.secondary)
                Text("↑ \(progress)")
                    .font(.title2Bold)
            }
            
            Image(systemName: Icon.rightArrow)
                .font(.bodyBold)
                .foregroundStyle(.tertiary)
                .padding(.leading, 12)
        }
        .padding(24)
        .background(Color(NSColor.controlBackgroundColor), in: RoundedRectangle(cornerRadius: Radius.mediumCornerSize))
        .shadow(color: Color.black.opacity(0.06), radius: 8, x: 0, y: 4)
    }
}

private struct PresentationTitlePrompt: View {
    @Binding var title: String
    let onCancel: () -> Void
    let onSave: (String) -> Void
    
    @FocusState private var isTitleFieldFocused: Bool
    
    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var body: some View {
        VStack(spacing: 22) {
            Text("Enter your presentation title")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
                .foregroundStyle(Color.Text.onDefault)
                .frame(maxWidth: 320)
            
            TextField("Title", text: $title)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .focused($isTitleFieldFocused)
                .onSubmit(saveTitle)
                .frame(width: 320)
            
            HStack(spacing: 16) {
                Button(action: onCancel) {
                    Text("Cancel")
                        .font(.headline)
                        .frame(width: 118, height: 22)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                
                Button(action: saveTitle) {
                    Text("Save")
                        .font(.headline)
                        .frame(width: 118, height: 22)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(Color.Brand.primary)
                .disabled(trimmedTitle.isEmpty)
            }
            .padding(.top, 4)
        }
        .padding(.horizontal, 30)
        .padding(.vertical, 28)
        .frame(width: 380)
        .onAppear {
            isTitleFieldFocused = true
        }
    }
    
    private func saveTitle() {
        guard !trimmedTitle.isEmpty else { return }
        onSave(trimmedTitle)
    }
}

#Preview {
    HomeView()
        .modelContainer(for: SpeechSession.self, inMemory: true)
}
