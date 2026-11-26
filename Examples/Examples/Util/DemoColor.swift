//
//  DemoColor.swift
//  Examples
//
//  Copyright © 2026 Airwallex. All rights reserved.
//

import UIKit

enum DemoColor {
    case theme
    case backgroundPrimary
    case backgroundSecondary
    case backgroundInteractive
    case borderDecorative
    case iconLink
    case iconSecondary
    case textPrimary
    case textSecondary
    case textPlaceholder
    case textInverse
    case textLink

    var color: UIColor {
        switch self {
        case .theme, .backgroundInteractive, .iconLink, .textLink:
            return dynamic(light: 0x612FFF, dark: 0xABA8FF)
        case .backgroundPrimary, .textInverse:
            return dynamic(light: 0xFFFFFF, dark: 0x14171A)
        case .backgroundSecondary:
            return dynamic(light: 0xF5F6F7, dark: 0x1B1F21)
        case .borderDecorative:
            return dynamic(light: 0xE8EAED, dark: 0x2B2F33)
        case .iconSecondary:
            return dynamic(light: 0x878E99, dark: 0x878E99)
        case .textPrimary:
            return dynamic(light: 0x14171A, dark: 0xF5F6F7)
        case .textSecondary:
            return dynamic(light: 0x68707A, dark: 0x878E99)
        case .textPlaceholder:
            return dynamic(light: 0x878E99, dark: 0x68707A)
        }
    }

    private func dynamic(light: UInt, dark: UInt) -> UIColor {
        let lightColor = UIColor(demoHex: light)
        let darkColor = UIColor(demoHex: dark)
        return UIColor { traitCollection in
            traitCollection.userInterfaceStyle == .dark ? darkColor : lightColor
        }
    }
}

extension UIColor {
    static func awxColor(_ color: DemoColor) -> UIColor {
        color.color
    }

    fileprivate convenience init(demoHex hex: UInt) {
        let red = CGFloat((hex >> 16) & 0xFF) / 0xFF
        let green = CGFloat((hex >> 8) & 0xFF) / 0xFF
        let blue = CGFloat(hex & 0xFF) / 0xFF
        self.init(red: red, green: green, blue: blue, alpha: 1.0)
    }
}

extension CGColor {
    static func awxCGColor(_ color: DemoColor) -> CGColor {
        color.color.cgColor
    }
}
