//
//  ChooseAvatarView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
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
        @AppStorage("selectedAvatarName") private var selectedAvatarName = ""
    var body: some View {
        
            VStack {
                            Text("اختر الشخصية")
                                .font(.largeTitle.bold())
                                .foregroundStyle(.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityAddTraits(.isHeader)

                            Spacer()

                            HStack(spacing: 16) {
                                ForEach(viewModel.avatars) { avatar in
                                    AvatarCard(
                                        avatar: avatar,
                                        isSelected: viewModel.selected == avatar
                                    ) {
                                        withAnimation(.easeInOut(duration: 0.15)) {
                                            viewModel.select(avatar)
                                        }
                                        Task {
                                            try? await Task.sleep(for: .milliseconds(250))
                                            withAnimation(.easeInOut(duration: 0.25)) {
                                                selectedAvatarName = avatar.imageName
                                            }
                                            // إذا فتحتي الصفحة من زر الشخصية فوق، نرجع للصفحة اللي قبلها
                                            if !router.path.isEmpty { router.pop() }
                                        }
                                    }
                                }
                            }

                            Spacer()
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 24)
                        .onAppear {
                            // نظلل الشخصية الحالية لما نفتح الصفحة للتعديل
                            if let current = viewModel.avatars.first(where: { $0.imageName == selectedAvatarName }) {
                                viewModel.select(current)
                            }
                        }
       
    }
}
private struct AvatarCard: View {
    let avatar: Avatar
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Color.clear
                            .frame(height: 180)
                            .overlay {
                                Image(avatar.imageName)
                                    .resizable()
                                    .scaledToFill()
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .padding(12)            .frame(maxWidth: .infinity)
            .background(
                Color.appSurface,
                in: RoundedRectangle(cornerRadius: 20, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        isSelected ? Color.appBlue : Color.primary.opacity(0.12),
                        lineWidth: isSelected ? 2.5 : 1
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(avatar.name)، \(avatar.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("اضغط لاختيار هذه الشخصية")
    }
}
#Preview {
    ChooseAvatarView()
        .environment(Router())
        .preferredColorScheme(.dark)
        .environment(\.layoutDirection, .rightToLeft)
}
