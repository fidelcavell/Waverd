import SwiftData
import SwiftUI

struct RecordingView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject var router: Router
    @EnvironmentObject var sidebarVM: SidebarViewModel
    
    @AppStorage("hasSeenRecordSessionInformation") private var hasSeenRecordSessionInformation = false
    @ObservedObject var vm: RecordingViewModel
    
    @State private var savedSessions: [FullAttempt] = []
    @State private var audioPlayer = AudioPlayer()
    
    @State private var isShowingInformation = false
    @State private var isShowingPermissions = false
    @State private var shouldStartRecordingAfterInformation = false
    @State private var isShowingDeleteConfirmation = false
    @State private var isShowingSaveConfirmation = false
    @State private var isShowingPrematureFinishAlert = false
    
    var isSlideRecording: Bool = false
    
    var body: some View {
        ZStack {
            mainContent
            
            if vm.isPaused {
                Color.black.opacity(0.46)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
            
            if vm.isPaused {
                PausedRecordingModal(
                    vm: vm,
                    isShowingDeleteConfirmation: $isShowingDeleteConfirmation,
                    isShowingSaveConfirmation: $isShowingSaveConfirmation,
                    slideCoveredText: slideCoveredText,
                    message: isSlideRecording ? "You changed the slide. This session is restricted to practicing slide \(vm.keynoteSlide ?? 0) only." : (vm.expectedLastSlide != nil && (vm.keynoteSlide ?? 0) < vm.expectedLastSlide!) ? "You haven't reached the end of your presentation. Are you sure you want to stop?" : "Your session has been temporary halted. Take a breath and resume whenever you're ready.",
                    onResume: {
                        isShowingDeleteConfirmation = false
                        isShowingSaveConfirmation = false
                        if isSlideRecording {
                            vm.resumeSlideLevelRecording(keynotePath: vm.keynotePath ?? "", slideNumber: vm.keynoteSlide ?? 0)
                        } else {
                            vm.resumeRecording()
                        }
                        
                        savedSessions = []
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
                        if let pending = router.pendingSidebarSelection {
                            router.sidebarSelection = pending
                            router.pendingSidebarSelection = nil
                            router.popToRoot()
                        } else {
                            dismiss()
                        }
                    },
                    onCancel: {
                        isShowingDeleteConfirmation = false
                        router.pendingSidebarSelection = nil
                    }
                )
                .transition(.scale(scale: 0.96).combined(with: .opacity))
                .zIndex(2)
            }
            
            if isShowingSaveConfirmation {
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .zIndex(1)
                
                SaveConfirmationModal(
                    onSave: {
                        isShowingSaveConfirmation = false
                        
                        // DEBUG: trace premature-finish condition
                        print("[RecordingView] onSave tapped")
                        print("[RecordingView] isSlideRecording = \(isSlideRecording)")
                        print("[RecordingView] vm.expectedLastSlide = \(String(describing: vm.expectedLastSlide))")
                        print("[RecordingView] vm.keynoteSlide = \(String(describing: vm.keynoteSlide))")
                        print("[RecordingView] vm.expectedSlide = \(String(describing: vm.expectedSlide))")
                        let willShowAlert = !isSlideRecording
                            && vm.expectedLastSlide != nil
                            && (vm.keynoteSlide ?? 0) < (vm.expectedLastSlide ?? 0)
                        print("[RecordingView] willShowEarlyFinishAlert = \(willShowAlert)")
                        
                        if !isSlideRecording, let expected = vm.expectedLastSlide, (vm.keynoteSlide ?? 0) < expected {
                            isShowingPrematureFinishAlert = true
                        } else {
                            finishAndSaveRecording()
                        }
                    },
                    onCancel: {
                        isShowingSaveConfirmation = false
                        router.pendingSidebarSelection = nil
                    }
                )
                .transition(.scale(scale: 0.96).combined(with: .opacity))
                .zIndex(2)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: vm.isPaused)
        .animation(.easeInOut(duration: 0.2), value: isShowingDeleteConfirmation)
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
            guard hasSeenRecordSessionInformation else {
                presentInformation(shouldStartRecordingAfterDismiss: true)
                return
            }
        }
        .onDisappear {
            if (vm.isPaused || vm.isWaitingForKeynote) && !vm.isBackgroundProcessing {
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
        .alert("Early Finish", isPresented: $isShowingPrematureFinishAlert) {
            Button("Cancel", role: .cancel) { }
            Button("Finish Anyway", role: .destructive) {
                finishAndSaveRecording()
            }
        } message: {
            Text("You haven't reached the end of your presentation. Are you sure you want to stop recording?")
        }
    }
    
    private var mainContent: some View {
        VStack {
            RecordingHeader(vm: vm)
                .padding(.bottom, 64)
            
            waveformSection
                .padding(.bottom, 32)
            
            RecordingControl(vm: vm, startRecordingFlow: startRecordingFlow)
        }
        .padding()
        .frame(maxWidth: .infinity)
        .frame(minHeight: 500)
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
    }
    
    private func handlePermissionsDismissal() {
        let pm = PermissionsManager.shared
        if pm.hasMicrophoneAccess && pm.hasKeynoteAccess {
            vm.startRecordingFlow()
        }
    }
    
    private func finishAndSaveRecording() {
        isShowingDeleteConfirmation = false
        
        if let presentationID = vm.activePresentationID {
            let descriptor = FetchDescriptor<PresentationSession>(predicate: #Predicate { $0.id == presentationID })
            if let _ = try? modelContext.fetch(descriptor).first {
                // Already exists
            } else {
                let presentation = PresentationSession(
                    id: presentationID,
                    title: vm.presentationTitle,
                    keynotePath: vm.keynotePath ?? "",
                    firstSlide: vm.expectedFirstSlide ?? 1,
                    lastSlide: vm.expectedLastSlide ?? 1
                )
                modelContext.insert(presentation)
                try? modelContext.save()
            }
        }
        
        let container = modelContext.container
        vm.processInBackground(modelContainer: container)
        
        if let presentationID = vm.activePresentationID {
            // Only show the performance modal for per-slide practice sessions
            router.lastPracticedSlideNumber = vm.expectedSlide
            router.showPerformanceModalOnNextPresentation = (vm.expectedSlide != nil)
            router.sidebarSelection = .presentation(presentationID)
        } else {
            router.sidebarSelection = .home
        }
        router.path.removeLast(router.path.count)
    }
    
}

#Preview {
    NavigationStack {
        RecordingView(vm: RecordingViewModel())
            .background(Color(.windowBackgroundColor))
            .navigationTitle("Latihan Presentasi")
    }
}
