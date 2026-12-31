//
//  HistoryView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
// صفحة المفضلة
import SwiftUI
import SwiftData

struct FavoritesView: View {
    @Environment(Router.self) private var router
    @Environment(\.modelContext) private var context
    @Query(sort: \FavoriteItem.createdAt, order: .reverse) private var favorites: [FavoriteItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button { router.pop() } label: {
                Image(systemName: "chevron.backward").font(.title3).frame(width: 32, height: 32)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.circle)
            .padding(.horizontal, 20)

            Text("المفضلة")
                .font(.largeTitle.bold())
                .padding(.horizontal, 20)

            if favorites.isEmpty {
                ContentUnavailableView("ما عندك مفضلة", systemImage: "star")
            } else {
                List(favorites) { item in
                    row(item)
                        .listRowBackground(Color.appSurface)
                        .swipeActions {
                            Button("حذف", role: .destructive) { context.delete(item) }
                        }
                }
                .scrollContentBackground(.hidden)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.appSplash.ignoresSafeArea())
        .toolbarVisibility(.hidden, for: .navigationBar)
    }

    private func row(_ item: FavoriteItem) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.text).font(.headline).lineLimit(2)
                Text("\(item.source) · \(item.avatarName)")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()

            // متى انحفظ (يوم وساعة)
            VStack(spacing: 2) {
                Image(systemName: "clock")
                Text(item.createdAt, format: .dateTime.day().month(.abbreviated))
                Text(item.createdAt, format: .dateTime.hour().minute())
            }
            .font(.caption2)
            .foregroundStyle(Color.appBlue)
            .environment(\.locale, Locale(identifier: "ar"))

            Button { context.delete(item) } label: {
                Image(systemName: "star.fill").foregroundStyle(Color.appYellow)
            }
        }
        .buttonStyle(.borderless)
        .contentShape(Rectangle())          // الصف كله قابل للضغط
        .onTapGesture { open(item) }
    }

    private func open(_ item: FavoriteItem) {
        router.source = item.source
        router.push(.player(item.text))
    }
}

#Preview {
    // بيانات تجريبية للـ Preview بس، ما تنحفظ
    let container = try! ModelContainer(
        for: FavoriteItem.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    container.mainContext.insert(FavoriteItem(text: "مرحبًا، اسمي نجود", source: "صورة", avatarName: "هند"))
    container.mainContext.insert(FavoriteItem(text: "أين أقرب مستشفى؟", source: "نص", avatarName: "هند"))

    return FavoritesView()
        .modelContainer(container)
        .environment(Router())
        .environment(\.layoutDirection, .rightToLeft)
        .preferredColorScheme(.dark)
}
