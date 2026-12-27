//
//  CircleIconButton.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//

import SwiftUI

struct CircleIconButton: View {
    let systemName: String
    var isAccent = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(
                    isAccent ? Color.black : Color.primary
                )
                .frame(width: 40, height: 40)
                .background(
                    isAccent ? Color.appYellow : Color.appSurface,
                    in: Circle()
                )
        }
    }
}
