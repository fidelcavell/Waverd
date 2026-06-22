//
//  TimeInterval+Extension.swift
//  PresentationCoach
//
//  Created by habil on 20/06/26.
//

import SwiftUI

extension TimeInterval {
    var asDurationString: String {
        let t = max(0, Int(self))
        return String(format: "%02d:%02d", t / 60, t % 60)
    }
}
