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
    let destinationRoute: AppRoute?

    init(title: String, primaryValue: String, valueColor: Color = .primary, destinationRoute: AppRoute? = nil) {
        self.title = title
        self.segments = [(text: primaryValue, color: valueColor)]
        self.destinationRoute = destinationRoute
    }

    init(title: String, segments: [(text: String, color: Color)], destinationRoute: AppRoute? = nil) {
        self.title = title
        self.segments = segments
        self.destinationRoute = destinationRoute
    }

    private var cardContent: some View {
        HStack {
            VStack(alignment: .leading, spacing: 8) {
                segments.reduce(into: Text("")) { result, segment in
                    result = Text("\(result)\(Text(segment.text).foregroundColor(segment.color).font(.titleBold))")
                }

                Text(title)
                    .font(.title3Regular)
                    .foregroundColor(.secondary)
            }
            
            if destinationRoute != nil {
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(.tertiary)
                    .font(.body.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(32)
        .floatingCard(padding: 0)
    }

    var body: some View {
        if let route = destinationRoute {
            NavigationLink(value: route) {
                cardContent
            }
            .buttonStyle(.plain)
        } else {
            cardContent
        }
    }
}

#Preview {
    StatCard(title: "Improvement", segments: [
        (text: "↑", color: .green),
        (text: " 32%", color: .primary)
    ])
}
