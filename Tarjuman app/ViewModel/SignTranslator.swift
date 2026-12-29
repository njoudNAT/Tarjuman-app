//
//  SignTranslator.swift
//  Tarjuman app
//
//  Text -> list of signs, on the phone (no internet). Same logic as text2sign.py:
//  1. split the message into sentences
//  2. numbers are signed digit by digit (never guessed)
//  3. the whole sentence is a sign in the NEW dataset (tarjuman_dataset_Tala) -> that sign
//  4. a sentence found in Isharah  -> its full sign
//  5. words / phrases: NEW dataset first, then the old dictionary (greetings, numbers)
//  6. otherwise each word: finger-spelled letter by letter
//
//  Data: AvatarWeb/signs/catalog.json (made by export_app_data.py)
//
//

import Foundation

struct SignPlanItem {
    let id: String          // motion file id, e.g. "s0012"
    let chip: Int           // which caption chip it belongs to
    let letterIndex: Int?   // position inside the chip when spelled (letters / digits)
    let display: String     // what the caption shows for this step
}

struct SignPlan {
    var chips: [String] = []
    var items: [SignPlanItem] = []
}

@MainActor
final class SignTranslator {
    static let shared = SignTranslator()

    private struct Entry: Decodable { let id: String; let type: String; let text: String }

    private var letters: [String: String] = [:]     // "ب" -> id
    private var lex: [String: String] = [:]         // "سلام عليكم" / "5" -> id
    private var words: [String: String] = [:]       // new dataset (checked before everything else)
    private var sentences: [(id: String, vec: [String: Double])] = []
    private var idf: [String: Double] = [:]
    private(set) var isLoaded = false

    private init() { load() }

    // MARK: - Public

    func plan(_ message: String) -> SignPlan {
        var plan = SignPlan()
        let parts = Self.digits(message).components(separatedBy: CharacterSet(charactersIn: ".!?؟،,؛;:\n"))
        for part in parts {
            let p = part.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !Self.norm(p).isEmpty else { continue }
            for (piece, isNumber) in Self.splitNumbers(p) {
                if isNumber { addNumber(piece, to: &plan) } else { addText(piece, to: &plan) }
            }
        }
        return plan
    }

    // MARK: - Planning

    private func addNumber(_ num: String, to plan: inout SignPlan) {
        let chip = plan.chips.count
        if let id = lex[num] {
            plan.chips.append(num)
            plan.items.append(.init(id: id, chip: chip, letterIndex: nil, display: num))
            return
        }
        let digits = num.map(String.init).filter { lex[$0] != nil }
        guard !digits.isEmpty else { return }
        plan.chips.append(num)
        for (i, d) in digits.enumerated() {
            plan.items.append(.init(id: lex[d]!, chip: chip, letterIndex: i, display: d))
        }
    }

    private func addText(_ text: String, to plan: inout SignPlan) {
        let text = text.trimmingCharacters(in: .whitespaces)
        let q = Self.norm(text)
        guard !q.isEmpty else { return }

        // 0) the whole sentence is one sign in the new dataset ("حجز موعد", "السلام عليكم")
        if let id = words[Self.key(text)] {
            plan.items.append(.init(id: id, chip: plan.chips.count, letterIndex: nil, display: text))
            plan.chips.append(text)
            return
        }
        // 1) whole sentence from Isharah
        if let best = bestSentence(q), best.1 >= 0.9 {
            plan.items.append(.init(id: best.0, chip: plan.chips.count, letterIndex: nil, display: text))
            plan.chips.append(text)
            return
        }
        // 2) dictionary phrases (greedy, longest first), 3) spelling for the rest
        let words = q.split(separator: " ").map { Self.stripAl(String($0)) }
        var i = 0
        while i < words.count {
            var matched = false
            for n in stride(from: min(4, words.count - i), through: 1, by: -1) {
                let key = words[i..<i + n].joined(separator: " ")
                if let id = self.words[key] ?? lex[key] {        // new dataset first        // new dataset first
                    plan.items.append(.init(id: id, chip: plan.chips.count, letterIndex: nil, display: key))
                    plan.chips.append(key)
                    i += n; matched = true; break
                }
            }
            if matched { continue }
            let w = words[i]; i += 1
            if let digit = Self.numberWords[w], let id = lex[digit] {
                plan.items.append(.init(id: id, chip: plan.chips.count, letterIndex: nil, display: w))
                plan.chips.append(w)
                continue
            }
            let chars = w.replacingOccurrences(of: "_", with: "").map(String.init).filter { letters[$0] != nil }
            guard !chars.isEmpty else { continue }
            let chip = plan.chips.count
            plan.chips.append(w)
            for (k, ch) in chars.enumerated() {
                plan.items.append(.init(id: letters[ch]!, chip: chip, letterIndex: k, display: ch))
            }
        }
    }

    // MARK: - Sentence search (TF-IDF on character 2..4-grams, like scikit-learn char_wb)

    private func bestSentence(_ q: String) -> (String, Double)? {
        let v = vector(Self.ngrams(q))
        guard !v.isEmpty else { return nil }
        var best: (String, Double)?
        for s in sentences {
            var dot = 0.0
            for (k, x) in v { if let y = s.vec[k] { dot += x * y } }
            if dot > (best?.1 ?? -1) { best = (s.id, dot) }
        }
        return best
    }

    private func vector(_ grams: [String: Int]) -> [String: Double] {
        var v: [String: Double] = [:]
        for (k, c) in grams { if let w = idf[k] { v[k] = Double(c) * w } }
        let len = sqrt(v.values.reduce(0) { $0 + $1 * $1 })
        guard len > 0 else { return [:] }
        return v.mapValues { $0 / len }
    }

    private static func ngrams(_ text: String) -> [String: Int] {
        var out: [String: Int] = [:]
        for word in text.split(separator: " ") {
            let w = Array(" " + word + " ")
            for n in 2...4 {
                if w.count < n { out[String(w), default: 0] += 1; continue }
                for i in 0...(w.count - n) { out[String(w[i..<i + n]), default: 0] += 1 }
            }
        }
        return out
    }

    // MARK: - Loading

    private func load() {
        guard let url = Self.catalogURL(),
              let data = try? Data(contentsOf: url),
              let entries = try? JSONDecoder().decode([Entry].self, from: data) else {
            print("SignTranslator: signs/catalog.json not found in the app bundle")
            return
        }
        var sents: [(String, [String: Int])] = []
        for e in entries {
            switch e.type {
            case "letter": letters[Self.norm(e.text)] = e.id
            case "number", "phrase": lex[Self.key(e.text)] = e.id
            case "word": words[Self.key(e.text)] = e.id
            case "sentence": sents.append((e.id, Self.ngrams(Self.norm(e.text))))
            default: break
            }
        }
        var df: [String: Int] = [:]
        for (_, g) in sents { for k in g.keys { df[k, default: 0] += 1 } }
        let n = Double(sents.count)
        idf = df.mapValues { log((1 + n) / (1 + Double($0))) + 1 }
        sentences = sents.map { ($0.0, vector($0.1)) }
        isLoaded = true
    }

    private static func catalogURL() -> URL? {
        if let root = Bundle.main.url(forResource: "AvatarWeb", withExtension: nil) {
            let url = root.appendingPathComponent("signs/catalog.json")
            if FileManager.default.fileExists(atPath: url.path) { return url }
        }
        return Bundle.main.url(forResource: "catalog", withExtension: "json")
    }

    // MARK: - Arabic text helpers (same rules as norm() in text2sign.py)

    private static let arabicDigits: [Character: Character] =
        ["٠": "0", "١": "1", "٢": "2", "٣": "3", "٤": "4", "٥": "5", "٦": "6", "٧": "7", "٨": "8", "٩": "9"]

    private static let numberWords: [String: String] = [
        "واحد": "1", "اثنان": "2", "اثنين": "2", "ثلاث": "3", "ثلاثه": "3", "اربع": "4", "اربعه": "4",
        "خمس": "5", "خمسه": "5", "ست": "6", "سته": "6", "سبع": "7", "سبعه": "7", "ثمان": "8",
        "ثمانيه": "8", "تسع": "9", "تسعه": "9", "عشر": "10", "عشره": "10"]

    static func digits(_ t: String) -> String { String(t.map { arabicDigits[$0] ?? $0 }) }

    static func norm(_ t: String) -> String {
        var s = digits(t.precomposedStringWithCanonicalMapping)
        s = s.replacingOccurrences(of: "[\u{064B}-\u{0652}\u{0640}]", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "[إأآ]", with: "ا", options: .regularExpression)
        s = s.replacingOccurrences(of: "ة", with: "ه").replacingOccurrences(of: "ى", with: "ي")
            .replacingOccurrences(of: "ؤ", with: "و").replacingOccurrences(of: "ئ", with: "ي")
        s = s.replacingOccurrences(of: "[^\\p{L}\\p{N}\\s_]", with: " ", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        return s.trimmingCharacters(in: .whitespaces)
    }

    static func stripAl(_ w: String) -> String {
        w.hasPrefix("ال") && w.count > 3 ? String(w.dropFirst(2)) : w
    }

    static func key(_ t: String) -> String {
        norm(t).split(separator: " ").map { stripAl(String($0)) }.joined(separator: " ")
    }

    /// "رمز 4827 صالح" -> [("رمز ", false), ("4827", true), (" صالح", false)]
    static func splitNumbers(_ t: String) -> [(String, Bool)] {
        var out: [(String, Bool)] = []
        var cur = "", curIsNum = false
        for ch in t {
            let isNum = ch.isASCII && ch.isNumber
            if !cur.isEmpty && isNum != curIsNum { out.append((cur, curIsNum)); cur = "" }
            cur.append(ch); curIsNum = isNum
        }
        if !cur.isEmpty { out.append((cur, curIsNum)) }
        return out
    }
}
