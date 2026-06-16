//
//  PresentationRow.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 12/06/26.
//

import SwiftUI

struct PresentationRow: View {
    let title: String
    let keynotePath: String
    let slideNumber: Int
    let date: Date
    let duration: TimeInterval
    let fillerCount: Int

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "waveform.and.mic")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(.indigo, in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 4) {
                Text("\(title) - Path: \(keynotePath)")
                    .font(.headline)
                
                Text("Slide No: \(slideNumber)")
                
                Text(date, format: .dateTime.month().day().hour().minute())
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                
                Text("\(Int(duration)) sec - \(fillerCount) fillers")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(12)
        .background(Color(.controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    PresentationRow(
        title: "Test",
        keynotePath: "Path",
        slideNumber: 1,
        date: Date(),
        duration: 100,
        fillerCount: 5
    )
}
