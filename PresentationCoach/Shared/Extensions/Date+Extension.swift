//
//  Date+Extension.swift
//  PresentationCoach
//
//  Created by habil on 20/06/26.
//

import SwiftUI

extension Date {
    private static let wibFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "dd MMM yyyy HH:mm 'WIB'"
        formatter.locale = Locale(identifier: "id_ID")
        return formatter
    }()
    
    var wibDisplayString: String {
        return Self.wibFormatter.string(from: self)
    }
}
