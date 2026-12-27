//
//  TranslateView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
//

import SwiftUI
import PhotosUI

struct TranslateView: View {

    @Environment(Router.self) private var router
    @State private var viewModel = TranslateViewModel()

    @State private var showPhotoLibrary = false
    @State private var photoItem: PhotosPickerItem?
    @State private var attachment: Data?
    @State private var isReading = false
    @State private var noTextFound = false
    @State private var showMenu = false

    @FocusState private var isTyping: Bool

    @AppStorage("selectedAvatarName")
    private var selectedAvatarName = "hind"

    private var avatarImage: String {
        selectedAvatarName.isEmpty ? "hind" : selectedAvatarName
    }

    var body: some View {
        ZStack {
            Color.appSplash
                .ignoresSafeArea()
                .onTapGesture {
                    isTyping = false
                    withAnimation {
                        showMenu = false
                    }
                }

            VStack(spacing: 0) {

                topBar
                    .padding(.horizontal, 20)

                textCard
                    .padding(.horizontal, 32)
                    .padding(.top, 72)

                Spacer(minLength: 16)

                translateButton

                Spacer(minLength: 16)
            }
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
        .photosPicker(
            isPresented: $showPhotoLibrary,
            selection: $photoItem,
            matching: .images
        )
        .task(id: photoItem) {
            await loadPhoto()
        }
        .onAppear {
            guard let photo = router.capturedPhoto else { return }

            router.capturedPhoto = nil

            Task {
                await attach(photo)
            }
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            Button {
                router.push(.chooseAvatar)
            } label: {
                Image(avatarImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 32, height: 32, alignment: .top)
                    .clipShape(Circle())
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("اختيار الشخصية")

            Spacer()

            Button {
                router.push(.history)
            } label: {
                Image(systemName: "star")
                    .font(.title3)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("السجل")
        }
    }

    // MARK: - Text Card

    private var textCard: some View {
        VStack(alignment: .leading, spacing: 12) {

            if let attachment {
                attachmentCard(attachment)
            }

            // علامة التحذير الحمراء
            if viewModel.showLanguageWarning {
                HStack(spacing: 5) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(.red)
                        .font(.caption)

                    Text("العربية فقط")
                        .foregroundStyle(.red)
                        .font(.caption)
                }
            }

            TextField(
                "أدخل النص",
                text: Binding(
                    get: { viewModel.text },
                    set: { viewModel.updateText($0) }
                ),
                axis: .vertical
            )
            .focused($isTyping)
            .lineLimit(attachment == nil ? 9 : 5)

            if isReading {
                ProgressView("نقرأ النص...")
                    .font(.caption)

            } else if noTextFound {
                Text("ما لقينا نص في الصورة")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .padding(.bottom, 48)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 290)
        .background(
            Color.appSurface,
            in: RoundedRectangle(cornerRadius: 12)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            isTyping = true
        }
        .overlay(alignment: .bottomTrailing) {
            Text(viewModel.counterText)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .environment(\.layoutDirection, .leftToRight)
                .padding(12)
        }
        .overlay(alignment: .bottomLeading) {
            addButton
                .padding(8)
        }
        .overlay(alignment: .bottomLeading) {
            if showMenu {
                addMenu
                    .offset(y: 60)
                    .transition(
                        .scale(
                            scale: 0.3,
                            anchor: .topLeading
                        )
                        .combined(with: .opacity)
                    )
            }
        }
    }

    // MARK: - Add Button

    private var addButton: some View {
        Button {
            isTyping = false

            withAnimation(.spring(duration: 0.3)) {
                showMenu.toggle()
            }
        } label: {
            Image(systemName: "plus")
                .font(.title.weight(.semibold))
                .foregroundStyle(Color.appYellow)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("إضافة صورة")
    }

    // MARK: - Add Menu

    private var addMenu: some View {
        VStack(spacing: 0) {

            menuRow("مكتبة الصور", icon: "photo.on.rectangle") {
                showPhotoLibrary = true
            }

            menuRow("التقاط صورة", icon: "camera") {
                router.push(.camera)
            }
        }
        .padding(.vertical, 8)
        .frame(width: 230)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 28))
    }

    private func menuRow(
        _ title: String,
        icon: String,
        action: @escaping () -> Void
    ) -> some View {

        Button {
            showMenu = false
            action()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .frame(width: 26)

                Text(title)

                Spacer()
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 20)
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Attachment Card

    private func attachmentCard(_ data: Data) -> some View {
        HStack(spacing: 10) {

            if let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("صورة مرفقة")
                    .font(.subheadline)

                Text(data.count.formatted(.byteCount(style: .file)))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Button {
                attachment = nil
                photoItem = nil
                noTextFound = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.secondary)
            }
            .accessibilityLabel("حذف الصورة")
        }
        .padding(10)
        .background(
            .white.opacity(0.06),
            in: RoundedRectangle(cornerRadius: 14)
        )
    }

    // MARK: - Translate Button

    private var translateButton: some View {
        Button {
            if viewModel.canTranslate {
                isTyping = false

                router.push(.player(viewModel.text))
                router.source = attachment == nil ? "نص" : "صورة"

            } else {
                isTyping = true
            }
        } label: {
            Image(systemName: "hand.raised")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.black)
                .frame(width: 68, height: 68)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.circle)
        .tint(.appYellow)
        .accessibilityLabel("ترجم")
    }

    // MARK: - Photo Reading

    private func loadPhoto() async {
        guard let data = try? await photoItem?.loadTransferable(type: Data.self) else {
            return
        }

        await attach(data)
    }

    private func attach(_ data: Data) async {
        attachment = data
        noTextFound = false
        isReading = true

        let found = await TextReader.read(data)

        isReading = false

        if found.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            noTextFound = true
        } else {
            let combinedText = viewModel.text.isEmpty
                ? found
                : viewModel.text + " " + found

            viewModel.updateText(combinedText)
        }
    }
}

#Preview {
    @Previewable @State var router = Router()

    NavigationStack(path: $router.path) {
        TranslateView()
            .navigationDestination(for: Route.self) { route in
                if route == .camera {
                    CameraView()
                }
            }
    }
    .environment(router)
    .environment(\.layoutDirection, .rightToLeft)
    .preferredColorScheme(.dark)
}
