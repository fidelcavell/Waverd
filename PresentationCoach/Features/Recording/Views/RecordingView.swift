import SwiftData
import SwiftUI

struct RecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @AppStorage("hasSeenRecordSessionInformation") private var hasSeenRecordSessionInformation = false
    @State private var savedSessions: [SpeechSession] = []
    @State private var audioPlayer = AudioPlayer()
    @State private var isShowingInformation = false
    @State private var isShowingPermissions = false
    @State private var shouldStartRecordingAfterInformation = false
    @State private var isShowingDeleteConfirmation = false
    @State private var isShowingProcessingModal = false
    @ObservedObject var vm: RecordingViewModel
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var router: Router
    @EnvironmentObject var sidebarVM: SidebarViewModel
    
    var isSlideRecording: Bool = false
    
    var body: some View {
        ZStack {
            // Content is scrollable inside the ZStack so the overlay and modals
            // are positioned at the root (full-window) level, not inside scroll content.
            ScrollView {
                mainContent
                    .padding()
            }
            
            if vm.isPaused || isShowingProcessingModal {
                Color.black.opacity(0.46)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
            
            if vm.isPaused && !isShowingProcessingModal {
                PausedRecordingModal(
                    vm: vm,
                    isShowingDeleteConfirmation: $isShowingDeleteConfirmation,
                    slideCoveredText: slideCoveredText,
                    message: isSlideRecording ? "You changed the slide. This session is restricted to practicing slide \(vm.keynoteSlide ?? 0) only." : "Your session has been temporary halted. Take a breath and resume whenever you're ready.",
                    onResume: {
                        isShowingDeleteConfirmation = false
                        if isSlideRecording {
                            vm.resumeSlideLevelRecording(keynotePath: vm.previewMasterSession?.keynotePath ?? "", slideNumber: vm.keynoteSlide ?? 0)
                        } else {
                            vm.resumeRecording()
                        }
                        
                        savedSessions = []
                    },
                    onSaveAndFinish: {
                        Task { await finishAndSaveRecording() }
                    }
                )
                .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
            
            if isShowingDeleteConfirmation {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .zIndex(1)
                
                DeleteConfirmationModal(
                    onDelete: {
                        vm.cancelAndDiscard()
                        savedSessions = []
                        isShowingDeleteConfirmation = false
                        dismiss()
                    },
                    onCancel: {
                        isShowingDeleteConfirmation = false
                    }
                )
                .transition(.scale(scale: 0.96).combined(with: .opacity))
                .zIndex(2)
            }
            
            if isShowingProcessingModal {
                ProcessingModal()
                    .transition(.scale(scale: 0.96).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.2), value: vm.isPaused)
        .animation(.easeInOut(duration: 0.2), value: isShowingDeleteConfirmation)
        .animation(.easeInOut(duration: 0.2), value: isShowingProcessingModal)
        .task {
            await vm.preloadModel()
        }
        .toolbar {
            // This is the ONLY back button — RecordingView is the root of its own
            // NavigationStack so there is no system back button to compete with.
            ToolbarItem(placement: .navigation) {
                Button {
                    if vm.isPaused || vm.isWaitingForKeynote {
                        isShowingDeleteConfirmation = true
                    } else {
                        router.navigateBack()
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                    }
                }
            }
            
            ToolbarItem(placement: .primaryAction) {
                Button {
                    presentInformation(shouldStartRecordingAfterDismiss: false)
                } label: {
                    Image(systemName: Icon.info)
                }
                .help("How practice works")
            }
        }
        .onAppear {
            vm.checkAutoStart()
        }
        .onDisappear {
            // Safety net: if the user uses the system back button while
            // recording is active, clean up state automatically.
            if vm.isPaused || vm.isWaitingForKeynote {
                vm.cancelAndDiscard()
            }
        }
        .sheet(isPresented: $isShowingInformation, onDismiss: handleInformationDismissal) {
            RecordSessionInfoModal {
                isShowingInformation = false
            }
        }
        .sheet(isPresented: $isShowingPermissions, onDismiss: handlePermissionsDismissal) {
            PrivacyPermissionsModal {
                isShowingPermissions = false
            }
        }
        .onChange(of: vm.isPaused) { _, paused in
            isShowingDeleteConfirmation = false
            if paused, let url = vm.pendingAudioURL {
                audioPlayer.load(url: url)
            } else {
                if audioPlayer.isPlaying { audioPlayer.playPause() }
            }
        }
        .onChange(of: vm.pendingBackNavigation) { _, pending in
            guard pending else { return }
            vm.pendingBackNavigation = false
            isShowingDeleteConfirmation = true
        }
        .alert(
            "Alert",
            isPresented: Binding(
                get: { vm.errorMessage != nil },
                set: { if !$0 { vm.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                vm.errorMessage = nil
                if !vm.isRecording && !vm.isPaused && !vm.isWaitingForKeynote {
                    dismiss()
                }
            }
        } message: {
            Text(vm.errorMessage ?? "")
        }
        .onChange(of: vm.deniedPermission) { _, permission in
            if permission != nil {
                vm.deniedPermission = nil
                isShowingPermissions = true
            }
        }
    }
    
    private var mainContent: some View {
        VStack(spacing: 0) {
            RecordingHeader(vm: vm)
                .padding(.top, 110)
            
            waveformSection
                .padding(.top, 84)
            
            Spacer(minLength: 180)
            
            RecordingControl(vm: vm, startRecordingFlow: startRecordingFlow)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 760)
    }
    
    // MARK: - Waveform
    
    @ViewBuilder
    private var waveformSection: some View {
        if vm.isPaused || vm.isWaitingForKeynote {
            Waveform(
                samples: audioPlayer.waveformSamples,
                currentTime: audioPlayer.currentTime,
                duration: audioPlayer.duration,
                onSeek: { audioPlayer.seek(to: $0) }
            )
            .frame(height: 80)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 6)
            .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .transition(.opacity)
        } else {
            Waveform(samples: vm.waveformSamples, isActive: vm.isRecording)
                .frame(height: 80)
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 6)
                .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                .transition(.opacity)
        }
    }
    
    // MARK: - Helpers
    
    private var slideCoveredText: String {
        guard let slide = vm.keynoteSlide else { return "-" }
        return isSlideRecording ? "1" : "\(slide)"
    }
    
    private func startRecordingFlow() {
        savedSessions = []
        
        guard hasSeenRecordSessionInformation else {
            presentInformation(shouldStartRecordingAfterDismiss: true)
            return
        }
        
        let pm = PermissionsManager.shared
        if !pm.hasMicrophoneAccess || !pm.hasKeynoteAccess {
            isShowingPermissions = true
            return
        }
        
        vm.startRecordingFlow()
    }
    
    private func presentInformation(shouldStartRecordingAfterDismiss: Bool) {
        hasSeenRecordSessionInformation = true
        self.shouldStartRecordingAfterInformation = shouldStartRecordingAfterDismiss
        isShowingInformation = true
    }
    
    private func handleInformationDismissal() {
        guard shouldStartRecordingAfterInformation else { return }
        shouldStartRecordingAfterInformation = false
        
        let pm = PermissionsManager.shared
        if !pm.hasMicrophoneAccess || !pm.hasKeynoteAccess {
            Task {
                try? await Task.sleep(nanoseconds: 300_000_000) // 0.3s delay to let the first sheet dismiss
                isShowingPermissions = true
            }
            return
        }
        
        vm.startRecordingFlow()
    }
    
    private func handlePermissionsDismissal() {
        let pm = PermissionsManager.shared
        if pm.hasMicrophoneAccess && pm.hasKeynoteAccess {
            vm.startRecordingFlow()
        }
    }
    
    private func finishAndSaveRecording() async {
        guard !isShowingProcessingModal else { return }
        isShowingDeleteConfirmation = false
        isShowingProcessingModal = true
        
        let sessions = await vm.stopRecording()
        savedSessions = sessions
        for session in sessions { modelContext.insert(session) }
        try? modelContext.save()
        
        isShowingProcessingModal = false
        if let masterSession = sessions.first(where: { $0.kind == "master" }) {
            // Update the sidebar selection to point to the first slide (as a mock)
            if let presentation = sidebarVM.presentations.first(where: { $0.name == "Pitching Client" }),
               let slide = presentation.slides?.first {
                router.sidebarSelection = .slide(presentationID: presentation.id, slideID: slide.id)
                router.path.removeLast(router.path.count) // Clear the stack so the new base view shows
            } else {
                router.navigate(to: .sessionDetail(masterSession))
            }
        } else {
            router.navigateBack()
        }
    }
    
}

#Preview {
    NavigationStack {
        RecordingView(vm: RecordingViewModel())
            .background(Color(.windowBackgroundColor))
            .navigationTitle("Latihan Presentasi")
    }
}
