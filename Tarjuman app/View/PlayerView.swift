//
//  PlayerView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct PlayerView: View {
    let text: String

    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            Text(text)
        }
    }
}
