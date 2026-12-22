//
//  ChooseAvatarView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI

struct ChooseAvatarView: View {
    @Environment(Router.self) private var router
    @State private var viewModel = ChooseAvatarViewModel()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("اختر الشخصية").font(.title.bold())
            Text("ستقوم الشخصية بأداء لغة الإشارة لك")
                .font(.footnote).foregroundStyle(.secondary)

            HStack(spacing: 12) {
                ForEach(viewModel.avatars) { avatar in
                    AvatarCard(avatar: avatar, isSelected: viewModel.selected == avatar)
                        .onTapGesture { viewModel.select(avatar) }
                }
            }
            Spacer()

            Button { router.push(.translate) } label: {
                Image(systemName: "arrow.forward")
                    .font(.title2.bold())
                    .foregroundStyle(.black)
                    .frame(width: 56, height: 56)
                    .background(Color.appYellow, in: Circle())
            }
            .frame(maxWidth: .infinity)
            .disabled(!viewModel.canContinue)
            .opacity(viewModel.canContinue ? 1 : 0.4)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground.ignoresSafeArea())
    }
}

struct AvatarCard: View {
    let avatar: Avatar
    let isSelected: Bool

    var body: some View {
        VStack(spacing: 6) {
            Image(avatar.imageName)
                .resizable().scaledToFill()
                .frame(height: 160)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            Text(avatar.name).font(.headline)
            Text(avatar.subtitle).font(.caption).foregroundStyle(.secondary)
        }
        .padding(8)
        .background(Color.appSurface, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(isSelected ? Color.appBlue : .clear, lineWidth: 2)
        }
    }
}

#Preview { ChooseAvatarView().environment(Router()) }
