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
    var showLanguageWarning = false

    let maxCharacters = 500

    var counterText: String {
        "\(text.count) / \(maxCharacters)"
    }

    var canTranslate: Bool {
        !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    // يتحقق من وجود أحرف إنجليزية
    private func containsEnglish(_ value: String) -> Bool {
        value.unicodeScalars.contains {
            (65...90).contains(Int($0.value)) ||
            (97...122).contains(Int($0.value))
        }
    }

    // يحتفظ بالعربي والأرقام والمسافات وعلامات الترقيم
    static func arabicOnly(_ value: String) -> String {
        var result = ""

        for scalar in value.unicodeScalars {
            let number = Int(scalar.value)

            let isArabic =
                (0x0600...0x06FF).contains(number) ||
                (0x0750...0x077F).contains(number) ||
                (0x08A0...0x08FF).contains(number) ||
                (0xFB50...0xFDFF).contains(number) ||
                (0xFE70...0xFEFF).contains(number) ||
                (0x1EE00...0x1EEFF).contains(number)

            let isAllowed =
                isArabic ||
                CharacterSet.whitespacesAndNewlines.contains(scalar) ||
                CharacterSet.decimalDigits.contains(scalar) ||
                CharacterSet.punctuationCharacters.contains(scalar) ||
                CharacterSet.symbols.contains(scalar)

            if isAllowed {
                result.unicodeScalars.append(scalar)
            } else {
                result.append(" ")
            }
        }

        return result
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    // معالجة النص المكتوب أو المستخرج من الصورة
    func updateText(_ newValue: String) {
        let hasEnglish = containsEnglish(newValue)

        if hasEnglish {
            showLanguageWarning = true
        }

        let filteredText = Self.arabicOnly(newValue)

        text = String(filteredText.prefix(maxCharacters))

        if !hasEnglish {
            showLanguageWarning = false
        }
    }

    func limitText() {
        let filteredText = Self.arabicOnly(text)
        text = String(filteredText.prefix(maxCharacters))
    }

    func pasteFromClipboard() {
        guard let pasted = UIPasteboard.general.string else { return }
        updateText(pasted)
    }
}
