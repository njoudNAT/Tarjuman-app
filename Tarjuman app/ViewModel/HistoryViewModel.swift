//
//  HistoryViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import Observation

enum HistoryFilter: String, CaseIterable, Identifiable {
    case all = "السجل"
    case favorites = "المفضلة"
    var id: String { rawValue }
}

@Observable
final class HistoryViewModel {
    var filter: HistoryFilter = .all

    var items: [HistoryItem] = [
        HistoryItem(text: "مرحبًا، اسمي نجود", source: "صورة", avatarName: "هند", day: "اليوم", isFavorite: true),
        HistoryItem(text: "أين أقرب مستشفى؟", source: "نص", avatarName: "هند", day: "اليوم", isFavorite: false),
        HistoryItem(text: "شكرًا جزيلًا على مساعدتك", source: "نص", avatarName: "فهد", day: "أمس", isFavorite: true),
        HistoryItem(text: "متى يبدأ الاجتماع؟", source: "صورة", avatarName: "فهد", day: "أمس", isFavorite: false)
    ]

    var visibleItems: [HistoryItem] {
        filter == .favorites ? items.filter(\.isFavorite) : items
    }

    func toggleFavorite(_ item: HistoryItem) {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            items[index].isFavorite.toggle()
        }
    }

    func delete(_ item: HistoryItem) {
        items.removeAll { $0.id == item.id }
    }
}
