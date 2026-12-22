//
//  HistoryItem.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import Foundation

struct HistoryItem: Identifiable, Hashable {
    let id = UUID()
    let text: String
    let source: String      // نص / صورة
    let avatarName: String
    let day: String
    var isFavorite: Bool
}
