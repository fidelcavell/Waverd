import SwiftUI

struct DeleteConfirmationModalView: View {
    let onDelete: () -> Void
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Are you sure to delete recording?")
                .font(.bodySemibold)
                .foregroundStyle(Color.Text.onDefault)

            Text("This record has not been saved and this action cannot be undone")
                .font(.bodyRegular)
                .foregroundStyle(Color.Text.onDefault)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 12) {
                Button {
                    onDelete()
                } label: {
                    Text("Delete")
                        .font(.bodySemibold)
                        .foregroundStyle(Color.Feedback.onDanger)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Color.Feedback.onDanger.opacity(0.18), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)

                Button {
                    onCancel()
                } label: {
                    Text("Cancel")
                        .font(.bodySemibold)
                        .foregroundStyle(Color.Text.onDefault)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Color(.controlBackgroundColor), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(24)
        .frame(width: 320)
        .background(Color.Surface.background, in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
        .shadow(color: .black.opacity(0.18), radius: 24, y: 12)
    }
}
