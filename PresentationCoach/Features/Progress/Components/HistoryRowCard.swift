//
//  HistoryRowCard.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 21/06/26.
//

import Foundation
import SwiftUI

struct HistoryRowCard: View {
    let session: ExtendedPracticeSession
    let previousFillers: Int?
    var onTap: () -> Void
    
    var body: some View {
        HStack(spacing: 0) {
            
            // 1. Icon Background
            RoundedRectangle(cornerRadius: Radius.smallCornerSize)
                .fill(Color.Brand.tertiary)
                .frame(width: 48, height: 48)
                .overlay(
                    Image(systemName: session.sectionType == "Full Presentation" ? Icon.fullDocument : Icon.document)
                        .foregroundColor(Color.Brand.primary)
                        .font(.titleRegular)
                )

            // 2. Title & Time
            VStack(alignment: .leading, spacing: 4) {
                Text(session.sectionType)
                    .font(.title2Semibold)
                    .lineLimit(1)
                
                Text(session.date.formatted(date: .omitted, time: .shortened))
                    .font(.title2)
                    .foregroundColor(.secondary)
            }
            .frame(minWidth: 120, maxWidth: 160, alignment: .leading)
            .padding(.leading, 24)
            
            Divider().frame(height: 48).padding(.horizontal, 48)

            // 3. Words Stat
            VStack(alignment: .center, spacing: 4) {
                Text("\(session.totalWords)")
                    .font(.titleSemibold)
                Text("Words")
                    .font(.title3Regular)
                    .foregroundColor(.secondary)
            }
            .frame(width: 60)

            Divider().frame(height: 48).padding(.horizontal, 48)
            
            // 4. Fillers Stat
            VStack(alignment: .center, spacing: 4) {
                Text("\(session.totalFillers)")
                    .font(.titleSemibold)
                Text("Fillers")
                    .font(.title3Regular)
                    .foregroundColor(.secondary)
            }
            .frame(width: 60)
            
            Divider().frame(height: 48).padding(.horizontal, 48)
            
            // 5. VS Last Attempt Stat
            VStack(alignment: .leading, spacing: 4) {
                if let prev = previousFillers {
                    let diff = session.totalFillers - prev
                    
                    if diff > 0 {
                        Text("↓ \(diff) more")
                            .font(.titleSemibold)
                            .foregroundColor(.red)
                    } else if diff < 0 {
                        Text("↑ \(abs(diff)) fewer")
                            .font(.titleSemibold)
                            .foregroundColor(.green)
                    } else {
                        Text("— No change")
                            .font(.titleSemibold)
                            .foregroundColor(.secondary)
                    }
                } else {
                    Text("— First attempt")
                        .font(.titleSemibold)
                        .foregroundColor(.secondary)
                }
                
                Text("vs last attempt")
                    .font(.title3Regular)
                    .foregroundColor(.secondary)
            }
            .frame(minWidth: 120, alignment: .leading)
            
            Spacer()
            
            // 6. Action Button
            Button(action: onTap) {
                Text("View Detail")
                    .font(.bodyMedium)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.gray.opacity(0.1))
                    .foregroundColor(.primary)
                    .clipShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, minHeight: 96, maxHeight: 96, alignment: .leading)
        .floatingCardInside(padding: 0)
    }
}
