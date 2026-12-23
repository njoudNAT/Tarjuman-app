//
//  SplashView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//

import SwiftUI

struct SplashView: View {
    let onFinish: () -> Void

    private let handSigns = [
        "sign_1", // ت
        "sign_2", // ر
        "sign_3", // ج
        "sign_4", // م
        "sign_5", // ا
        "sign_6"  // ن
    ]

    @State private var currentSign = 0
    @State private var showHands = false
    @State private var showBrand = false

    var body: some View {
        ZStack {
            Color.appSplash
                .ignoresSafeArea()

            // المرحلة الأولى: اليد تهجّي الاسم
            ZStack {
                Image(handSigns[currentSign])
                    .resizable()
                    .scaledToFit()
                    .frame(width: 280, height: 280)
                    .id(currentSign)
                    .transition(
                        .opacity.combined(
                            with: .scale(scale: 0.96)
                        )
                    )
            }
            .frame(width: 300, height: 300)
            .opacity(showHands ? 1 : 0)
            .scaleEffect(showHands ? 1 : 0.9)

            // المرحلة الثانية: اللوقو واسم التطبيق
            VStack(spacing: 12) {
                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 280, height: 280)

                Text("ترجمان")
                    .font(.system(size: 38, weight: .bold))
                    .foregroundStyle(Color.appBlue)
            }
            .opacity(showBrand ? 1 : 0)
            .scaleEffect(showBrand ? 1 : 0.88)
        }
        .task {
            await playAnimation()
        }
    }

    private func playAnimation() async {

        // 1. ظهور اليد
        withAnimation(
            .spring(response: 0.8, dampingFraction: 0.8)
        ) {
            showHands = true
        }

        try? await Task.sleep(for: .seconds(0.8))

        // 2. تهجئة اسم ترجمان
        for index in 1..<handSigns.count {

            withAnimation(
                .easeInOut(duration: 0.4)
            ) {
                currentSign = index
            }

            try? await Task.sleep(for: .seconds(0.7))
        }

        // 3. وقفة بسيطة بعد آخر حرف
        try? await Task.sleep(for: .seconds(0.7))

        // 4. اختفاء اليد وظهور الهوية
        withAnimation(
            .spring(response: 0.7, dampingFraction: 0.82)
        ) {
            showHands = false
            showBrand = true
        }

        // 5. عرض اللوقو قبل دخول التطبيق
        try? await Task.sleep(for: .seconds(1.4))

        onFinish()
    }
}

#Preview {
    SplashView {}
}
