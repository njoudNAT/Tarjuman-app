//
//  SplashView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct SplashView: View {
    var body: some View {
        ZStack {
            Color.appSplash.ignoresSafeArea()

            VStack(spacing: 24) {
                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 140)

                Text("ترجمان")
                    .font(.largeTitle.bold())
                    .foregroundStyle(.primary)       
            }
        }
    }
}
#Preview {
    SplashView()
}
