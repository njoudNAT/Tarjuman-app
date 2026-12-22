//
//  PlayerView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct PlayerView: View {
    @Environment(Router.self) private var router
    @State private var viewModel: PlayerViewModel

    init(text: String) {
        _viewModel = State(initialValue: PlayerViewModel(text: text))
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                ShareLink(item: viewModel.text) {
                    Image(systemName: "square.and.arrow.up")
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color.appSurface, in: Circle())
                }
                Spacer()
                CircleIconButton(systemName: "chevron.backward") { router.pop() }
            }

            Image("hind")
                .resizable().scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: 380)
                .clipShape(RoundedRectangle(cornerRadius: 16))

            ProgressView(value: viewModel.progress).tint(Color.appBlue)

            HStack(spacing: 24) {
                Button { viewModel.cycleSpeed() } label: {
                    Text("\(viewModel.speed.formatted())×").foregroundStyle(.white)
                }
                Button { viewModel.togglePlay() } label: {
                    Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                        .foregroundStyle(.black)
                        .frame(width: 44, height: 44)
                        .background(Color.appYellow, in: Circle())
                }
                Button { viewModel.restart() } label: {
                    Image(systemName: "arrow.counterclockwise").foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 28).padding(.vertical, 8)
            .background(Color.appSurface, in: Capsule())

            Text(viewModel.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .background(Color.appSurface, in: RoundedRectangle(cornerRadius: 14))
            Spacer()
        }
        .padding()
        .background(Color.appBackground.ignoresSafeArea())
    }
}

#Preview { PlayerView(text: "مرحبًا، اسمي نجود").environment(Router()) }
