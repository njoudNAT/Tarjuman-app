//
//  CircleIconButton.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct CircleIconButton: View {
    enum Style { case surface, accent }
    let systemName: String
    var style: Style = .surface
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(style == .accent ? Color.black : Color.white)
                .frame(width: 40, height: 40)
                .background(style == .accent ? Color.appYellow : Color.appSurface, in: Circle())
        }
    }
}

