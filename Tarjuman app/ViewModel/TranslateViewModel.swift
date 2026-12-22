//
//  TranslateViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import UIKit
import Observation

@Observable
final class TranslateViewModel {
    var text = ""
    let maxCharacters = 500

    var counterText: String { "\(text.count) / \(maxCharacters)" }

    var canTranslate: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func limitText() {
        if text.count > maxCharacters {
            text = String(text.prefix(maxCharacters))
        }
    }

    func pasteFromClipboard() {
        if let pasted = UIPasteboard.general.string {
            text = pasted
            limitText()
        }
    }
}
