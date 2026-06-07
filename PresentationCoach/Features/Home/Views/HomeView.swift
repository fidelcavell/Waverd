import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(
        filter: #Predicate<SpeechSession> { $0.kind == "master" },
        sort: \SpeechSession.date,
        order: .reverse
    ) private var sessions: [SpeechSession]
    
    @StateObject private var recordingVM = RecordingViewModel()
    
    @AppStorage("hasCompletedOnboarding")
    private var hasCompletedOnboarding = false
    
    var body: some View {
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
                
                NavigationLink {
                    ScrollView {
                        RecordingView(vm: recordingVM)
                            .padding()
                    }
                    .background(Color(.windowBackgroundColor))
                    .navigationTitle("Record")
                } label: {
                    Image(systemName: "mic.fill")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(.blue, in: Circle())
                        .shadow(color: .black.opacity(0.2), radius: 12, y: 6)
                }
                .padding(24)
                .accessibilityLabel("Start recording")
            }
            .navigationTitle("PresentationCoach")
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
