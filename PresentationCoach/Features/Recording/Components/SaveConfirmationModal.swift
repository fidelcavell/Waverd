//
//  SaveConfirmationModal.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 21/06/26.
//

import SwiftUI

struct SaveConfirmationModal: View {
    let onSave: () -> Void
    let onCancel: () -> Void
    
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Finish Recording?")
                .font(.bodySemibold)
                .foregroundStyle(Color.Text.onDefault)
            
            Text("Your recording will be saved and processed for feedback. You won't be able to continue recording afterward.")
                .font(.bodyRegular)
                .foregroundStyle(Color.Text.onDefault)
                .fixedSize(horizontal: false, vertical: true)
            
            HStack(spacing: 12) {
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
                
                Button {
                    onSave()
                } label: {
                    Text("Finish")
                        .font(.bodySemibold)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .background(Color.Brand.primary, in: Capsule())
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

#Preview {
    SaveConfirmationModal(
        onSave: {}, onCancel: {}
    )
}
