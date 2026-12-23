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
    @AppStorage("selectedAvatarName") private var selectedAvatarName = ""

    var body: some View {
        ZStack {
            NavigationStack(path: $router.path) {
                Group {
                    if selectedAvatarName.isEmpty {
                        ChooseAvatarView()
                    } else {
                        TranslateView()
                    }
                }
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

            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .environment(router)
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
        .task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.easeInOut(duration: 0.6)) {
                showSplash = false
            }
        }
    }
}
