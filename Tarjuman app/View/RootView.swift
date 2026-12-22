//
//  RootView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct RootView: View {
    @State private var router = Router()

    var body: some View {
        NavigationStack(path: $router.path) {
            SplashView()
                .navigationDestination(for: Route.self) { route in
                    switch route {
                    case .chooseAvatar:     ChooseAvatarView()
                    case .translate:        TranslateView()
                    case .camera:           CameraView()
                    case .history:          HistoryView()
                    case .player(let text): PlayerView(text: text)
                    }
                }
        }
        .environment(router)
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
    }
}
