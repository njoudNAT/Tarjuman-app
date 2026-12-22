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
            VStack(spacing: 24) {
                // بدلي الأيقونة بصورة الشعار من Assets
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(Color.appBlue)
                Text("ترجمان").font(.title.bold())
            }
        }
        .task {
            try? await Task.sleep(for: .seconds(2))
            router.push(.chooseAvatar)
        }
    }
}

#Preview { SplashView().environment(Router()) }
