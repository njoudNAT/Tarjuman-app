//
//  RootView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct RootView: View {
    @State private var router = Router()
    @State private var showSplash = true

    var body: some View {
        ZStack {
            NavigationStack(path: $router.path) {
                TranslateView()
                    .navigationDestination(for: Route.self) { route in
                        switch route {
                        case .chooseAvatar:     ChooseAvatarView()
                        case .translate:        TranslateView()
                        case .camera:           CameraView()
                        case .history:          FavoritesView()
                        case .player(let text): PlayerView(text: text)
                        }
                    }
            }

            if showSplash {
                SplashView {
                    withAnimation(.easeInOut(duration: 0.6)) { showSplash = false }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .environment(router)
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
        
        
    }
}
