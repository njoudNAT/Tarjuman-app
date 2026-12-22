//
//  SplashView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct SplashView: View {
    @Environment(Router.self) private var router

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Text("ترجمان").font(.largeTitle.bold())
        }
        .navigationBarBackButtonHidden()
        .task {
            try? await Task.sleep(for: .seconds(2))
            router.push(.chooseAvatar)
        }
    }
}
