//
//  TranslateView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct TranslateView: View {
    @Environment(Router.self) private var router
    @State private var viewModel = TranslateViewModel()

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                CircleIconButton(systemName: "clock") { router.push(.history) }
                Spacer()
                Image("hind")
                    .resizable().scaledToFill()
                    .frame(width: 32, height: 32).clipShape(Circle())
            }

            HStack(spacing: 40) {
                Text("العربية")
                Image(systemName: "arrow.left.arrow.right").foregroundStyle(.secondary)
                Image(systemName: "hand.raised.fill").foregroundStyle(Color.appBlue)
            }
            .padding(.horizontal, 20).padding(.vertical, 8)
            .background(Color.appSurface, in: Capsule())

            ZStack(alignment: .topLeading) {
                TextEditor(text: $viewModel.text)
                    .scrollContentBackground(.hidden)
                    .onChange(of: viewModel.text) { viewModel.limitText() }
                if viewModel.text.isEmpty {
                    Text("أدخل النص")
                        .foregroundStyle(.secondary)
                        .padding(.top, 8).padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Text(viewModel.counterText).font(.caption2).foregroundStyle(.secondary)
            }
            .padding()
            .background(Color.appSurface, in: RoundedRectangle(cornerRadius: 14))

            HStack(spacing: 12) {
                Button { router.push(.player(viewModel.text)) } label: {
                    Image(systemName: "hand.raised.fill")
                        .font(.title2).foregroundStyle(.black)
                        .frame(width: 56, height: 56)
                        .background(Color.appYellow, in: Circle())
                }
                .disabled(!viewModel.canTranslate)
                .opacity(viewModel.canTranslate ? 1 : 0.4)

                HStack {
                    Button { viewModel.pasteFromClipboard() } label: { Image(systemName: "doc.on.clipboard") }
                    Spacer()
                    Button { /* اختيار صورة */ } label: { Image(systemName: "photo") }
                    Spacer()
                    Button { router.push(.camera) } label: { Image(systemName: "camera.fill") }
                }
                .font(.title3).foregroundStyle(.white)
                .padding(.horizontal, 24).frame(height: 56)
                .background(Color.appSurface, in: Capsule())
            }
        }
        .padding()
        .background(Color.appBackground.ignoresSafeArea())
    }
}

#Preview { TranslateView().environment(Router()) }
