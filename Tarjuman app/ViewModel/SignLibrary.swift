//
//  SignLibrary.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 15/07/1448 AH.
//
// كل اللي يخص الداتا سيت والموديل هنا. لما يجهزون نعدل هذا الملف بس
// كل اللي يخص الداتا سيت والموديل هنا. لما يجهزون نعدل هذا الملف بس
import SwiftUI

enum SignLibrary {
    // مؤقت للتجربة. بدلوها بكلمات الداتا سيت (بدون تشكيل)
    static let knownWords: Set<String> = ["مرحبا", "اسمي"]

    // نشيل التشكيل وعلامات الترقيم عشان "مرحبًا،" تطابق "مرحبا"
    static func normalize(_ word: String) -> String {
        let scalars = word.precomposedStringWithCanonicalMapping.unicodeScalars
            .filter { $0.properties.generalCategory != .nonspacingMark }
        return String(String.UnicodeScalarView(scalars))
            .trimmingCharacters(in: .punctuationCharacters)
    }

    static func contains(_ word: String) -> Bool {
        knownWords.contains(normalize(word))
    }
}

// حركة واحدة يسويها الـ avatar: كلمة كاملة أو حرف
struct SignStep {
    let wordIndex: Int
    let letterIndex: Int?   // nil يعني إشارة كلمة كاملة
    let sign: String
}

// مكان شخصية الـ avatar. الحين صورة ثابتة
struct SignAvatarView: View {
    let avatarImage: String
    let step: SignStep?     // الموديل يحرك الشخصية حسبها
    let isPlaying: Bool
    let speed: Double

    var body: some View {
        Image(avatarImage).resizable().scaledToFill()
    }
}
