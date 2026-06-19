//
//  Font+Extension.swift
//  PresentationCoach
//
//  Created by Fidel Fausta Cavell on 05/06/26.
//

import Foundation
import SwiftUI

extension Font {
    static let largeTitleRegular: Font = .largeTitle
    
    static let largeTitleBold: Font = .largeTitle.bold()
    
    static let titleRegular: Font = .title
    
    static let titleBold: Font = .title.bold()
    
    static let titleSemibold: Font = .title.weight(.semibold)
    
    static let title2Bold: Font = .title2.bold()
    
    static let title3Regular: Font = .title3
    
    static let title3Semibold: Font = .title3.weight(.semibold)
    
    static let title3Bold: Font = .title3.bold()
    
    static let title2Semibold: Font = .title2.weight(.semibold)
    
    static let bodyRegular: Font = .body
    
    static let bodyMedium: Font = .body.weight(.medium)
    
    static let bodySemibold: Font = .body.weight(.semibold)
    
    static let bodyBold: Font = .body.bold()
}
