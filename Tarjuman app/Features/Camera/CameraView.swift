//
//  CameraView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct CameraView: View {
    @Environment(Router.self) private var router
    @State private var viewModel = CameraViewModel()

    var body: some View {
        ZStack {
            Color(white: 0.1).ignoresSafeArea()   // مكان معاينة الكاميرا لاحقاً

            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.appYellow, lineWidth: 2)
                .frame(width: 300, height: 200)

            VStack {
                HStack {
                    CircleIconButton(systemName: viewModel.isFlashOn ? "bolt.fill" : "bolt.slash.fill") {
                        viewModel.toggleFlash()
                    }
                    Spacer()
                    CircleIconButton(systemName: "xmark") { router.pop() }
                }
                Spacer()
                HStack {
                    CircleIconButton(systemName: "photo") { }
                    Spacer()
                    Button { viewModel.capture() } label: {
                        Circle().stroke(.white, lineWidth: 3).frame(width: 74, height: 74)
                            .overlay { Circle().fill(.white).frame(width: 60, height: 60) }
                    }
                    Spacer()
                    Color.clear.frame(width: 40, height: 40)
                }
            }
            .padding()
        }
    }
}

#Preview { CameraView().environment(Router()) }
