//
//  FavoriteItem.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 15/07/1448 AH.
//
import Foundation
import SwiftData

@Model
final class FavoriteItem {
    var text: String
    var source: String
    var avatarName: String
    var createdAt: Date

    init(text: String, source: String, avatarName: String) {
        self.text = text
        self.source = source
        self.avatarName = avatarName
        self.createdAt = .now
    }
}
