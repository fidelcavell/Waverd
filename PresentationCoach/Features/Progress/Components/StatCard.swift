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
                result = Text("\(result)\(Text(segment.text).foregroundColor(segment.color).font(.largeTitleBold))")
            }

            Text(title)
                .font(.title3Regular)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .floatingCard(padding: 32)
    }
}
