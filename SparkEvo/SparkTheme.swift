//
//  SparkTheme.swift
//  SparkEvo
//

import SwiftUI

enum SparkTheme {
    static let canvas = Color(red: 248 / 255, green: 249 / 255, blue: 250 / 255)
    static let ink = Color(red: 30 / 255, green: 41 / 255, blue: 59 / 255)
    static let muted = Color(red: 100 / 255, green: 116 / 255, blue: 139 / 255)
    static let softText = Color(red: 163 / 255, green: 163 / 255, blue: 163 / 255)
    static let accent = Color(red: 14 / 255, green: 165 / 255, blue: 233 / 255)
    static let accentFill = Color(red: 14 / 255, green: 165 / 255, blue: 233 / 255).opacity(0.12)
    static let chrome = Color.white.opacity(0.78)
    static let border = Color.black.opacity(0.05)
    static let softCard = Color.black.opacity(0.04)
    static let dark = Color(red: 23 / 255, green: 23 / 255, blue: 23 / 255)
    static let tabHighlight = Color(red: 239 / 255, green: 246 / 255, blue: 255 / 255)

    static let outerPadding: CGFloat = 24
    static let headerHeight: CGFloat = 64
    static let cardRadius: CGFloat = 24
    static let largeCardRadius: CGFloat = 32
    static let pillRadius: CGFloat = 999
    static let contentWidthRatio: CGFloat = 0.9

    static var screenWidth: CGFloat {
        UIScreen.main.bounds.width
    }

    static var contentWidth: CGFloat {
        screenWidth * contentWidthRatio
    }

    static var dockWidth: CGFloat {
        contentWidth
    }
}

enum SparkTypography {
    static func title(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func body(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}
