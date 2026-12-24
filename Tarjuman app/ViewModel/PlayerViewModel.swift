//
//  PlayerViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import Foundation
import Observation

@Observable
final class PlayerViewModel {
    let text: String
    let words: [String]
    let steps: [SignStep]
    var isPlaying = false
    var progress = 0.0
    var speed = 1.0

    init(text: String) {
        self.text = text
        words = text.split(whereSeparator: \.isWhitespace).map(String.init)
        // الكلمة الموجودة = إشارة وحدة، وغير الموجودة = حرف حرف
        steps = words.enumerated().flatMap { index, word -> [SignStep] in
            if SignLibrary.contains(word) {
                return [SignStep(wordIndex: index, letterIndex: nil, sign: SignLibrary.normalize(word))]
            }
            return SignLibrary.normalize(word).enumerated().map {
                SignStep(wordIndex: index, letterIndex: $0.offset, sign: String($0.element))
            }
        }
    }

    var step: SignStep? {
        guard !steps.isEmpty else { return nil }
        return steps[max(0, min(Int(progress * Double(steps.count)), steps.count - 1))]
    }

    // تطلع حروف بس إذا الكلمة الحالية مو في الداتا سيت
    var letters: [String] {
        guard let step, step.letterIndex != nil else { return [] }
        return steps.filter { $0.wordIndex == step.wordIndex }.map(\.sign)
    }

    func togglePlay() {
        if !isPlaying && progress >= 1 { progress = 0 }
        isPlaying.toggle()
    }

    func restart() {
        progress = 0
        isPlaying = true
    }

    func cycleSpeed() {
        speed = speed == 1 ? 1.5 : (speed == 1.5 ? 0.5 : 1)
    }

    // مؤقتًا كل إشارة ثانية وحدة
    func run() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(0.1))
            guard isPlaying, !steps.isEmpty else { continue }
            progress = min(progress + 0.1 * speed / Double(steps.count), 1)
            if progress >= 1 { isPlaying = false }
        }
    }
}
