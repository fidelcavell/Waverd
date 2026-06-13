import SwiftUI
import Combine

struct ProcessingModal: View {
    let progress: Float
    
    let messages = [
        "Analyzing audio data...",
        "Transcribing speech to text...",
        "Running AI language models...",
        "Detecting filler words and pauses...",
        "Analyzing presentation metrics...",
        "This might take a moment for longer sessions...",
        "Finalizing transcripts...",
        "Almost done..."
    ]
    
    @State private var currentIndex = 0
    let timer = Timer.publish(every: 4.0, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 28) {
            Text("Processing Your Recordings")
                .font(.title2Semibold)
            
            VStack(spacing: 16) {
                if progress > 0.0 && progress < 1.0 {
                    ProgressView(value: progress)
                        .controlSize(.large)
                        .tint(.blue)
                    
                    Text("\(Int(progress * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ProgressView()
                        .controlSize(.large)
                }
                
                Text(messages[currentIndex])
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .id(currentIndex)
                    .transition(.opacity.animation(.easeInOut(duration: 0.5)))
            }
            .frame(height: 100)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(.horizontal, 48)
        .padding(.vertical, 36)
        .frame(width: 460)
        .background(Color.Surface.background, in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
        .shadow(color: .black.opacity(0.18), radius: 28, y: 14)
        .onReceive(timer) { _ in
            withAnimation {
                currentIndex = (currentIndex + 1) % messages.count
            }
        }
    }
}
