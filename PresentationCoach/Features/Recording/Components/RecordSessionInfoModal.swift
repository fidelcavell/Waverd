import SwiftUI

private struct RecordSessionInfoStep: Identifiable {
    let id = UUID()
    let number: Int
    let title: Text
    let imageName: String
}

struct RecordSessionInfoModal: View {
    let onDismiss: () -> Void
    
    private let steps = [
        RecordSessionInfoStep(
            number: 1,
            title: Text("Present in Keynote \(Text("Presentation Mode").bold())"),
            imageName: "OpenKeynote"
        ),
        RecordSessionInfoStep(
            number: 2,
            title: Text("\(Text("Press ESC").bold()) anytime to \(Text("pause recording").bold())"),
            imageName: "PauseAnytime"
        ),
        RecordSessionInfoStep(
            number: 3,
            title: Text("\(Text("Return to Wavrd").bold()) to save your practice"),
            imageName: "FinishandSave"
        )
    ]
    
    var body: some View {
        VStack(spacing: 34) {
            VStack(spacing: 6) {
                Text("How Practice Works")
                    .font(.largeTitleRegular)
                    .foregroundStyle(Color.Text.onDefault)
                
                Text("Just open Keynote and present like usual")
                    .font(.title3Regular)
                    .foregroundStyle(.secondary)
            }
            
            HStack(alignment: .top, spacing: 28) {
                ForEach(steps) { step in
                    RecordSessionInfoCard(step: step)
                }
            }
            
            Button(action: onDismiss) {
                Text("Got it, let's practice!")
                    .font(.bodySemibold)
                    .foregroundStyle(.white)
                    .frame(width: 280, height: 44)
                    .background(
                        Capsule()
                            .fill(Color.Brand.primary)
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 54)
        .padding(.vertical, 44)
        .frame(width: 900)
        .background(
            RoundedRectangle(cornerRadius: Radius.largeCornerSize)
                .fill(Color.Surface.background)
        )
    }
}

// MARK: - Private Card Component
private struct RecordSessionInfoCard: View {
    let step: RecordSessionInfoStep
    
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                Text("\(step.number)")
                    .font(.title3Bold)
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.Brand.primary, in: Circle())
                
                step.title
                    .font(.title3)
                    .foregroundStyle(Color.Text.onDefault)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
            }
            
            Image(step.imageName)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(height: 122)
                .padding(.horizontal, 12)
        }
        .padding(24)
        .frame(width: 250, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                .fill(Color(.controlBackgroundColor))
        )
    }
}

#Preview {
    RecordSessionInfoModal {}
        .padding()
}
