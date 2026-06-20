import SwiftUI

struct RecordingControl: View {
    @ObservedObject var vm: RecordingViewModel
    let startRecordingFlow: () -> Void
    
    var body: some View {
        if vm.isWaitingForKeynote {
            waitingControls
        } else if !vm.isPaused {
            recordingControls
        }
    }
    
    private var waitingControls: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
            
            VStack(spacing: 8) {
                Text("Waiting for your Keynote")
                    .font(.title2Bold)
                
                if let file = vm.activeKeynoteFilePath {
                    let filename = URL(fileURLWithPath: file).lastPathComponent
                    Text("Opening \"\(filename)\"...\nRecording will start automatically once slideshow begins.")
                    
                } else {
                    Text("Recording will start automatically once slideshow begins.")
                }
                
                Text("If Keynote is closed or exits presentation mode, the recording will pause.")
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)
            }
            .font(.subheadline)
            .multilineTextAlignment(.center)
            
            Button("Open your Keynote") {
                vm.handleOpenKeynoteAction()
            }
            .buttonStyle(.borderedProminent)
            
            Button("Cancel") {
                vm.cancelWaiting()
            }
            .buttonStyle(.bordered)
        }
        .frame(maxWidth: 520)
        .transition(.opacity)
    }
    
    private var recordingControls: some View {
        VStack(spacing: 18) {
            Button {
                if vm.isRecording {
                    vm.pauseRecording()
                } else {
                    startRecordingFlow()
                }
            } label: {
                Image(systemName: vm.isRecording ? Icon.stop : Icon.mic)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 84, height: 84)
                    .background(Color.Feedback.onDanger, in: Circle())
            }
            .buttonStyle(.plain)
            .shadow(color: Color.Feedback.onDanger.opacity(0.2), radius: 14, y: 8)
            .disabled(vm.isLoadingModel || vm.isStarting)
            .accessibilityLabel(vm.isRecording ? "Stop recording" : "Start recording")
            
            if vm.isLoadingModel {
                VStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Getting your AI Coach ready")
                        .font(.bodyRegular)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(vm.isRecording ? "Stop Recording" : "Start Recording")
                    .font(.title3Regular)
                    .foregroundStyle(Color.Text.onDefault)
            }
        }
        .padding(.top, 32)
    }
}
