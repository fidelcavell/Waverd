//
//  ProgressReuseable.swift
//  PresentationCoach
//
//  Created by Ferdynand Kee on 09/06/26.
//

import SwiftUI

struct StatCard: View {
    let title: String
    let segments: [(text: String, color: Color)]

    init(title: String, primaryValue: String, valueColor: Color = .primary) {
        self.title = title
        self.segments = [(text: primaryValue, color: valueColor)]
    }

    init(title: String, segments: [(text: String, color: Color)]) {
        self.title = title
        self.segments = segments
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            segments.reduce(into: Text("")) { result, segment in
                result = Text("\(result)\(Text(segment.text).foregroundColor(segment.color).font(.titleBold))")
            }

            Text(title)
                .font(.title3Regular)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 16)
        .padding(.horizontal, 24)
        .floatingCard(padding: 0)
    }
}

#Preview {
    StatCard(title: "Improvement", segments: [
        (text: "↑", color: .green),
        (text: " 32%", color: .primary)
    ])
}
