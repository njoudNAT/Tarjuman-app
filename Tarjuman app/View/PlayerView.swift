//
//  PlayerView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
//
//  PlayerView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.


import SwiftUI
import SwiftData

struct PlayerView: View {
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query private var favorites: [FavoriteItem]
    @State private var viewModel: PlayerViewModel
    @AppStorage("selectedAvatarName") private var selectedAvatarName = "hind"

    init(text: String) {
        _viewModel = State(initialValue: PlayerViewModel(text: text))
    }

    private var avatarImage: String {
        selectedAvatarName.isEmpty ? "hind" : selectedAvatarName
    }

    private var avatarArabicName: String {
        avatarImage == "fahd" ? "فهد" : "هند"
    }

    private var saved: FavoriteItem? {
        favorites.first { $0.text == viewModel.text }
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack {
                circleButton("chevron.backward") {
                    router.pop()
                }

                Spacer()

                circleButton(saved == nil ? "star" : "star.fill") {
                    toggleFavorite()
                }
            }

            Group {
                if avatarImage == "fahd" {
                    AvatarView(controller: viewModel.avatar)
                } else {
                    NouraSignView(player: viewModel.noura)
                }
            }
                .background(Color.appAvatarBackground)
                .frame(
                    minWidth: 0,
                    maxWidth: .infinity,
                    minHeight: 0,
                    maxHeight: .infinity
                )
                .clipShape(RoundedRectangle(cornerRadius: 24))

            Slider(
                value: Binding(
                    get: { viewModel.progress },
                    set: { viewModel.progress = $0 }
                )
            )
            .tint(.appBlue)

            HStack(spacing: 32) {
                Button("\(viewModel.speed.formatted())×") {
                    viewModel.cycleSpeed()
                }

                Button {
                    viewModel.togglePlay()
                } label: {
                    Image(systemName: viewModel.isPlaying ? "pause.fill" : "play.fill")
                        .foregroundStyle(Color.black)
                        .frame(width: 48, height: 48)
                        .background(Color.appYellow, in: Circle())
                }

                Button {
                    viewModel.restart()
                } label: {
                    Image(systemName: "repeat")
                }
            }
            .font(.headline)
            .foregroundStyle(.primary)
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .glassEffect(.regular.interactive())

            captions
        }
        .padding(20)
        .background(Color.appSplash.ignoresSafeArea())
        .toolbarVisibility(.hidden, for: .navigationBar)
        .task {
            viewModel.setAvatar(avatarImage)
        }
    }

    private var captions: some View {
        VStack(alignment: .leading, spacing: 10) {
            ScrollView(.horizontal) {
                HStack {
                    ForEach(Array(viewModel.words.enumerated()), id: \.offset) { index, word in
                        Button {
                            viewModel.replayWord(index)
                        } label: {
                            chip(word, active: index == viewModel.step?.wordIndex, tappable: true)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("اضغط على أي كلمة لإعادتها")
                .font(.caption)
                .foregroundStyle(.secondary)

            if !viewModel.letters.isEmpty {
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(Array(viewModel.letters.enumerated()), id: \.offset) { index, letter in
                            chip(letter, active: index == viewModel.step?.letterIndex)
                        }
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            Color.appSurface,
            in: RoundedRectangle(cornerRadius: 16)
        )
    }

    private func chip(_ text: String, active: Bool, tappable: Bool = false) -> some View {
        Text(text)
            .foregroundStyle(active ? Color.white : Color.primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                active ? Color.appBlue : (tappable ? Color.primary.opacity(0.1) : Color.clear),
                in: RoundedRectangle(cornerRadius: 6)
            )
    }

    private func circleButton(
        _ icon: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3)
                .frame(width: 32, height: 32)
                .foregroundStyle(
                    icon == "star.fill" ? Color.appYellow : Color.primary
                )
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
    }

    private func toggleFavorite() {
        if let saved {
            context.delete(saved)
        } else {
            context.insert(
                FavoriteItem(
                    text: viewModel.text,
                    source: router.source,
                    avatarName: avatarArabicName
                )
            )
        }
    }
}

#Preview {
    PlayerView(text: "مرحبًا، اسمي نجود")
        .environment(Router())
        .modelContainer(for: FavoriteItem.self, inMemory: true)
        .environment(\.layoutDirection, .rightToLeft)
        .preferredColorScheme(.dark)
}
