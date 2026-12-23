//
//  TranslateView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
//
//  TranslateView.swift
//  Tarjuman app
//
import SwiftUI
import PhotosUI

struct TranslateView: View {
    @Environment(Router.self) private var router
    @State private var viewModel = TranslateViewModel()
    @State private var showPhotoLibrary = false
    @State private var photoItem: PhotosPickerItem?
    @State private var pickedImage: UIImage?
    @FocusState private var isTyping: Bool

    // صورة الشخصية المختارة، تتغير لما تخلص صفحة الاختيار
    var avatarImage = "hind"

    var body: some View {
        ZStack {
            Color.appSplash
                .ignoresSafeArea()
                .onTapGesture { isTyping = false }

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 20)

                VStack(spacing: 4) {
                    textCard
                    imageCard
                }
                .padding(.horizontal, 32)
                .padding(.top, 48)

                Spacer(minLength: 16)

                translateButton

                Spacer(minLength: 16)
            }
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
        .photosPicker(isPresented: $showPhotoLibrary, selection: $photoItem, matching: .images)
        .task(id: photoItem) { await loadPhoto() }
    }

    // MARK: - الأزرار العلوية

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
                Image(systemName: "clock")
                    .font(.title3)
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .accessibilityLabel("السجل")
        }
    }

    // MARK: - مربع النص

    private var textCard: some View {
        TextField("أدخل النص", text: $viewModel.text, axis: .vertical)
            .focused($isTyping)
            .lineLimit(5)
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .overlay(alignment: .bottomTrailing) {
                Text(viewModel.counterText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .environment(\.layoutDirection, .leftToRight)
                    .padding(12)
            }
            .frame(height: 160)
            .background(Color.appSurface, in: cardShape(top: 16, bottom: 4))
            .contentShape(Rectangle())
            .onTapGesture { isTyping = true }
            .onChange(of: viewModel.text) { viewModel.limitText() }
    }

    // MARK: - مربع رفع الصورة

    private var imageCard: some View {
        VStack(spacing: 14) {
            if let pickedImage {
                Image(uiImage: pickedImage)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 80)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
            } else {
                Image(systemName: "arrow.up.to.line")
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }

            Menu {
                Button("مكتبة الصور", systemImage: "photo.on.rectangle") {
                    showPhotoLibrary = true
                }
                Button("التقاط صورة", systemImage: "camera") {
                    router.push(.camera)
                }
            } label: {
                Text("رفع صورة")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 28)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.glassProminent)
            .tint(.appYellow)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 160)
        .background(Color.appSurface, in: cardShape(top: 4, bottom: 16))
    }

    // MARK: - زر الترجمة

    private var translateButton: some View {
        Button {
            if viewModel.canTranslate {
                isTyping = false
                router.push(.player(viewModel.text))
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

    // MARK: - مساعدات

    private func cardShape(top: CGFloat, bottom: CGFloat) -> UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: top,
            bottomLeadingRadius: bottom,
            bottomTrailingRadius: bottom,
            topTrailingRadius: top
        )
    }

    private func loadPhoto() async {
        guard let data = try? await photoItem?.loadTransferable(type: Data.self) else { return }
        pickedImage = UIImage(data: data)
        // لاحقاً: قراءة النص من الصورة وحطه في viewModel.text
    }
}

#Preview {
    NavigationStack {
        TranslateView()
    }
    .environment(Router())
    .environment(\.layoutDirection, .rightToLeft)
    .preferredColorScheme(.dark)
}
