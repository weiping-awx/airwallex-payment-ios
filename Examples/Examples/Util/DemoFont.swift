//
//  DemoFont.swift
//  Examples
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import UIKit

enum DemoFont {
    case title3
    case headline1
    case headline2
    case caption1
    case caption2
    case caption3
    case body1
    case body2

    var size: CGFloat {
        switch self {
        case .title3: return 20
        case .headline1, .body1: return 17
        case .headline2, .body2: return 15
        case .caption1: return 14
        case .caption2: return 12
        case .caption3: return 11
        }
    }
}

extension UIFont {
    static func awxFont(_ font: DemoFont, weight: UIFont.Weight = .regular) -> UIFont {
        UIFont.systemFont(ofSize: font.size, weight: weight)
    }
}
