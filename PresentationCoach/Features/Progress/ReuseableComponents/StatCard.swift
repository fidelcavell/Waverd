//
//  ProgressReuseable.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 09/06/26.
//

import SwiftUI

struct StatCard: View {
    let title: String
    let primaryValue: String
    let secondaryValue: String?
    var valueColor: Color = .primary
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(primaryValue)
                    .font(.largeTitleBold)
                    .foregroundColor(valueColor)
                
                if let secondary = secondaryValue {
                    Text(secondary)
                        .font(.largeTitleBold)
                        .foregroundColor(.primary)
                }
            }
            Text(title)
                .font(.title3Regular)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .floatingCard(padding: 32)
    }
}
