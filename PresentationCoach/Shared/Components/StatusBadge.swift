//
//  StatusBadge.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 19/06/26.
//

import SwiftUI

struct StatusBadge: View {
    let fillerCount: Int
    
    private var isFillerCountBad: Bool {
        fillerCount > 3
    }
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: isFillerCountBad ? Icon.info : Icon.checkmarkCircle)
            Text(isFillerCountBad ? "Need Practice" : "Doing Good")
                .font(.bodySemibold)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .foregroundStyle(isFillerCountBad ? .red : .green)
        .background(isFillerCountBad ? Color.red.opacity(0.1) : Color.green.opacity(0.1))
        .clipShape(Capsule())
    }
}

#Preview {
    StatusBadge(
        fillerCount: 5
    )
}
