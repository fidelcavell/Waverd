import SwiftUI

struct ProcessingModalView: View {
    let isLoadingModel: Bool
    let isStarting: Bool

    var body: some View {
        VStack(spacing: 28) {
            Text("Processing Your Recordings")
                .font(.title2Semibold)
//                .foregroundStyle(Color.Text.onDefault)
            
            if isLoadingModel || isStarting {
                ProgressView()
                    .frame(maxWidth: .infinity, alignment: .center)
            }
        }
        .padding(.horizontal, 48)
        .padding(.vertical, 36)
        .frame(width: 460)
        .background(Color.Surface.background, in: RoundedRectangle(cornerRadius: Radius.largeCornerSize))
        .shadow(color: .black.opacity(0.18), radius: 28, y: 14)
    }
}
