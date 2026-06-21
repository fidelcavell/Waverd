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
            
            HStack {
                ProgressView()
                    .controlSize(.small)
                
                Text("Waiting for your Keynote")
                    .font(.title2)
            }
            
            VStack(spacing: 8) {
                Text("Enter \(Text("Presentation Mode").bold()) to \(Text("start recording").bold())")
                
                Text("Exit \(Text("Presentation (ESC)").bold()) to \(Text("pause recording").bold())")
            }
            .font(.bodyRegular)
            
            HStack(spacing: 16) {
                Button("Cancel") {
                    vm.cancelWaiting()
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(Color.gray.opacity(0.2))
                )
                
                Button {
                    vm.handleOpenKeynoteAction()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: Icon.arrowUpright)
                        Text("Open Keynote")
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(Color.Brand.primary)
                )
            }
            .padding(.top, 8)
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
