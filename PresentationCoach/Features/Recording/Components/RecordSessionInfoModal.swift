import SwiftUI

struct RecordSessionInfoModal: View {
    let onDismiss: () -> Void

    private let steps = [
        RecordSessionInfoStep(
            number: 1,
            title: "Open Keynote",
            imageName: "OpenKeynote",
            description: "Open your presentation on Keynote in Presentation Mode. We'll automatically detect and start recording in the background."
        ),
        RecordSessionInfoStep(
            number: 2,
            title: "Pause Anytime",
            imageName: "PauseAnytime",
            description: "Press \"ESC\" to exit Presentation Mode. Recording will pause automatically."
        ),
        RecordSessionInfoStep(
            number: 3,
            title: "Finish and Save",
            imageName: "FinishandSave",
            description: "When you're done, return to the app to save your practice. We'll analyze your performance and give you feedback."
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

                Text(step.title)
                    .font(.title3Bold)
                    .foregroundStyle(Color.Text.onDefault)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Image(step.imageName)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity)
                .frame(height: 122)
                .padding(.horizontal, 12)

            Text(step.description)
                .font(.bodyRegular)
                .foregroundStyle(Color.Text.onDefault)
                .fixedSize(horizontal: false, vertical: true)
                .lineSpacing(2)
        }
        .padding(24)
        .frame(width: 248, height: 344, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: Radius.mediumCornerSize)
                .fill(Color(.controlBackgroundColor))
        )
    }
}

private struct RecordSessionInfoStep: Identifiable {
    let id = UUID()
    let number: Int
    let title: String
    let imageName: String
    let description: String
}

#Preview {
    RecordSessionInfoModal {}
        .padding()
}
