//
//  CurrentPresentationListView.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 11/06/26.
//

import SwiftUI
import SwiftData

struct CurrentPresentationListView: View {
    private static let minDate: Date = {
        var components = DateComponents()
        components.year = 2026
        components.month = 6
        components.day = 13
        components.hour = 11
        components.minute = 35
        components.second = 0
        
        return Calendar.current.date(from: components)!
    }()
    
    @Query(
        filter: #Predicate<SpeechSession> {
            $0.kind == "master" &&
            $0.date >= minDate
        },
        sort: \SpeechSession.date,
        order: .reverse
    ) private var sessions: [SpeechSession]
    
    var body: some View {
        VStack {
            ScrollView {
                ForEach(sessions, id: \.id) { session in
                    NavigationLink {
                        DetailPresentationView(parentSession: session)
                    } label: {
                        PresentationRow(session: session)
                    }
                    .buttonStyle(.plain)
                }
            }
            
            Spacer()
        }
        .padding()
    }
}

#Preview {
    CurrentPresentationListView()
}
