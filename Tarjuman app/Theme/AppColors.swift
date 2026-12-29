//
//  AppColors.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//

import SwiftUI

extension Color {

    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }

    // Colors that adapt to Light and Dark Mode
    init(light: UInt32, dark: UInt32) {
        self.init(
            UIColor { trait in
                UIColor(
                    Color(
                        hex: trait.userInterfaceStyle == .dark
                        ? dark
                        : light
                    )
                )
            }
        )
    }

    static let appBackground = Color(
        light: 0xF2F2F7,
        dark: 0x1C1C1E
    )

    static let appSurface = Color(
        light: 0xFFFFFF,
        dark: 0x2C2C2E
    )

    static let appBlue = Color(
        light: 0x009EE0,
        dark: 0x4A9AE0
    )

    static let appSplash = Color(
        light: 0xF2F2F7,
        dark: 0x000000
    )

    static let appAvatarBackground = Color(
        light: 0xF2F0F8,
        dark: 0x242426
    )

    // Action color: blue in Light Mode, yellow in Dark Mode
    static let appActionTint = Color(
        light: 0x009EE0,
        dark: 0xF5E947
    )

    // Fixed colors in both modes
    static let appYellow = Color(hex: 0xF5E947)
    static let appNavy = Color(hex: 0x172983)
}
