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
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: Route.self) { route in
                    Group {
                        switch route {
                        case .chooseAvatar: ChooseAvatarView()
                        case .translate:    TranslateView()
                        case .camera:       CameraView()
                        case .player(let text): PlayerView(text: text)
                        case .history:      HistoryView()
                        }
                    }
                    .toolbar(.hidden, for: .navigationBar)
                }
        }
        .environment(router)
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

