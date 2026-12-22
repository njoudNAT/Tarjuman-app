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

    static let appBackground = Color(hex: 0x1C1C1E)
    static let appSurface    = Color(hex: 0x2C2C2E)
    static let appBlue       = Color(hex: 0x4A9AE0)
    static let appYellow     = Color(hex: 0xF5E947)
    static let appNavy       = Color(hex: 0x172983)
}
