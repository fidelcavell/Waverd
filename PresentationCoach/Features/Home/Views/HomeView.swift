import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(
        filter: #Predicate<SpeechSession> { $0.kind == "master" },
        sort: \SpeechSession.date,
        order: .reverse
    ) private var sessions: [SpeechSession]

    @StateObject private var recordingVM = RecordingViewModel()
    @State private var isShowingTitlePrompt = false
    @State private var isShowingRecording = false
    @State private var draftPresentationTitle = ""

    @AppStorage("hasCompletedOnboarding")
    private var hasCompletedOnboarding = false

    var body: some View {
        ZStack {
            NavigationStack {
                ZStack(alignment: .bottomTrailing) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Recent Sessions")
                                .font(.title2.weight(.semibold))

                            if sessions.isEmpty {
                                ContentUnavailableView(
                                    "No Recent Sessions",
                                    systemImage: "text.badge.checkmark",
                                    description: Text("Record a session to see filler word results here.")
                                )
                                .frame(maxWidth: .infinity)
                                .padding(.top, 48)
                            } else {
                                ForEach(sessions) { session in
                                    NavigationLink {
                                        SessionView(session: session)
                                    } label: {
                                        SessionRow(session: session)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding()
                        .padding(.bottom, 88)
                    }
                    .background(Color(.windowBackgroundColor))

                    Button {
                        draftPresentationTitle = ""
                        isShowingTitlePrompt = true
                    } label: {
                        Image(systemName: "mic.fill")
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 60, height: 60)
                            .background(Color.Brand.primary, in: Circle())
                            .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
                    }
                    .buttonStyle(.plain)
                    .padding(24)
                    .accessibilityLabel("Start recording")
                }
                .navigationTitle("PresentationCoach")
            }

            // RecordingView is presented as a full-window overlay inside its own
            // NavigationStack so it has no system back button — only our custom
            // chevron button which can intercept the action and show confirmation.
            if isShowingRecording {
                NavigationStack {
                    RecordingView(
                        vm: recordingVM,
                        onDismiss: { withAnimation(.easeInOut(duration: 0.25)) { isShowingRecording = false } }
                    )
                    .background(Color(.windowBackgroundColor))
                    .navigationTitle("Latihan Presentasi")
                }
                .transition(.move(edge: .trailing))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: isShowingRecording)
        .task(priority: .background) {
            await recordingVM.preloadModel()
        }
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
                    isShowingRecording = true
                }
            )
        }
        .sheet(isPresented: Binding(
            get: { !hasCompletedOnboarding },
            set: { _ in }
        )) {
            OnboardingView()
                .interactiveDismissDisabled()
        }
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

private struct SessionRow: View {
    let session: SpeechSession

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform.and.mic")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(.indigo, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text(session.title)
                    .font(.headline)
                Text(session.date, format: .dateTime.month().day().hour().minute())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(Int(session.duration)) sec - \(session.fillerCount) fillers")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    HomeView()
        .modelContainer(for: SpeechSession.self, inMemory: true)
}
