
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
    @State private var clearOnReturn = false

    @State private var isTyping = false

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
                    .zIndex(1)   // القائمة تطلع فوق زر اليد

                Spacer(minLength: 16)

                translateButton

                Spacer(minLength: 16)
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)   // الزر ما يرتفع مع الكيبورد
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("تم") { isTyping = false }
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
            // رجعنا من صفحة الترجمة: نفضي المربع والصورة
            if clearOnReturn { clearInput() }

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

            ArabicTextView(
                text: Binding(
                    get: { viewModel.text },
                    set: { viewModel.updateText($0) }
                ),
                isFocused: $isTyping,
                label: "أدخل النص"
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .topLeading) {
                // في العربي: leading = اليمين
                if viewModel.text.isEmpty {
                    Text("أدخل النص")
                        .foregroundStyle(.tertiary)
                        .allowsHitTesting(false)
                }
            }

            if isReading {
                ProgressView("نقرأ النص...")
                    .font(.caption)

            } else if noTextFound {
                Text("ما لقينا نص في الصورة")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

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
                .foregroundStyle(Color.appActionTint)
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
                clearOnReturn = true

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
        viewModel.updateText("")      // آخر إدخال يحذف اللي قبله
        isReading = true

        let found = await TextReader.read(data)

        isReading = false

        if found.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            noTextFound = true
        } else {
            viewModel.updateText(found)
        }
    }

    private func clearInput() {
        clearOnReturn = false
        viewModel.updateText("")
        attachment = nil
        photoItem = nil
        noTextFound = false
    }
}

// MARK: - حقل النص (الكتابة والمؤشر من اليمين)

struct ArabicTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var isFocused: Bool
    var label: String

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        view.backgroundColor = .clear
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.adjustsFontForContentSizeCategory = true
        view.semanticContentAttribute = .forceRightToLeft
        view.textAlignment = .right
        view.accessibilityLabel = label
        applyAttributes(to: view)
        return view
    }

    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self

        if view.text != text {
            view.text = text
            applyAttributes(to: view)
        }

        if isFocused, !view.isFirstResponder {
            DispatchQueue.main.async { view.becomeFirstResponder() }
        } else if !isFocused, view.isFirstResponder {
            DispatchQueue.main.async { view.resignFirstResponder() }
        }
    }

    // اتجاه الكتابة من اليمين، وهذا اللي يحط المؤشر على اليمين حتى لو الحقل فاضي
    private func applyAttributes(to view: UITextView) {
        let style = NSMutableParagraphStyle()
        style.alignment = .right
        style.baseWritingDirection = .rightToLeft

        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.preferredFont(forTextStyle: .body),
            .foregroundColor: UIColor.label,
            .paragraphStyle: style
        ]

        view.typingAttributes = attributes

        if view.textStorage.length > 0 {
            view.textStorage.addAttributes(
                attributes,
                range: NSRange(location: 0, length: view.textStorage.length)
            )
        }
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: ArabicTextView

        init(_ parent: ArabicTextView) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text
        }

        func textViewDidBeginEditing(_ textView: UITextView) {
            if !parent.isFocused { parent.isFocused = true }
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            if parent.isFocused { parent.isFocused = false }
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
