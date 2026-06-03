import SwiftUI

/// A coloured metric tile used in session summary grids.
struct DetailMetric: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    HStack {
        DetailMetric(title: "Duration", value: "120 sec", color: .blue)
        DetailMetric(title: "Fillers", value: "3", color: .red)
        DetailMetric(title: "Words", value: "450", color: .teal)
    }
    .padding()
}
