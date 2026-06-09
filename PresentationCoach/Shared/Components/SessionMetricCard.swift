//
//  SessionMetricCard.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 07/06/26.
//

import SwiftUI

struct SessionMetricCard<Content: View>: View {
    let icon: String
    let value: String
    let title: String
    let description: String
    var destination: Content? = nil
    
    @State private var isHovering = false
    
    var body: some View {
        Group {
            if let destination = destination {
                NavigationLink(destination: destination) {
                    metricCardContent(isClickable: true)
                }
                .buttonStyle(.plain)
            } else {
                metricCardContent(isClickable: false)
            }
        }
    }
    
    @ViewBuilder
    private func metricCardContent(isClickable: Bool) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: icon)
                .font(.largeTitleRegular)
                .foregroundStyle(Color.Brand.primary)
                .frame(width: 42, height: 42, alignment: .center)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(value)
                    .font(.largeTitleBold)
                
                Text(title)
                    .font(.bodyRegular)
                    .lineLimit(1)
            }
            
            Spacer()
            
            if isClickable {
                Image(systemName: "chevron.right")
                    .foregroundColor(Color.Brand.secondary)
                    .font(.bodySemibold)
                    .padding(.top, 8)
                    .padding(.trailing, 4)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(.controlBackgroundColor))
        .cornerRadius(Radius.largeCornerSize)
        .overlay(
            RoundedRectangle(cornerRadius: Radius.largeCornerSize)
                .stroke(Color.Text.onDefault.opacity(0.1), lineWidth: 1)
        )
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.1)) {
                self.isHovering = hovering
            }
        }
        .popover(isPresented: $isHovering, arrowEdge: .bottom) {
            Text(description)
                .font(.callout)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .lineLimit(3)
                .multilineTextAlignment(.center)
                .frame(width: 250)
        }    }
}

// MARK: - Convenience Initializer Extension
// Allows you to instantiate a card without passing a destination parameter or wrapping with EmptyView manually.
extension SessionMetricCard where Content == EmptyView {
    init(icon: String, value: String, title: String, description: String) {
        self.icon = icon
        self.value = value
        self.title = title
        self.description = description
        self.destination = nil
    }
}

// MARK: - Preview
#Preview {
    NavigationStack {
        HStack(alignment: .top, spacing: 20) {
            // Uses structural EmptyView extension behind the scenes safely
            SessionMetricCard(
                icon: "percent",
                value: "72%",
                title: "Filler rate",
                description: "Percentage of filler words used throughout your presentation."
            )
            
            // Native swift structural Views directly passed without AnyView overhead
            SessionMetricCard(
                icon: "text.alignleft",
                value: "240",
                title: "Total words",
                description: "Total number of words spoken during this presentation",
                destination: Text("Total Words View Detail")
            )
            
            SessionMetricCard(
                icon: "target",
                value: "91",
                title: "Total fillers",
                description: "Total filler words detected across the entire presentation.",
                destination: Text("Total Fillers View Detail")
            )
        }
        .padding(24)
        .frame(width: 900, height: 260)
    }
}
