//
//  PlayerViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//  3D avatar + on-device translation added.
//
//
//  PlayerViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//  3D avatar + on-device translation added.
//
//

import Foundation
import Observation

@MainActor
@Observable
final class PlayerViewModel {
    let text: String
    let words: [String]          // caption chips (sentence / phrase / number / spelled word)
    let steps: [SignStep]        // one step per sign the avatar performs
    var isPlaying = false
    var speed = 0.5          // السرعة الافتراضية 0.5×، والمستخدم يغيرها بعدين

    let avatar = AvatarController()      // فهد
    let noura = SignAvatarPlayer()       // نورة
    private var usesNoura = true
    private let signIDs: [String]
    private var currentStep = 0
    private var playerProgress = 0.0
    private var rangeActive = false      // true while a single word is replaying

    init(text: String) {
        self.text = text
        let plan = SignTranslator.shared.plan(text)
        words = plan.chips
        steps = plan.items.map { SignStep(wordIndex: $0.chip, letterIndex: $0.letterIndex, sign: $0.display) }
        signIDs = plan.items.map(\.id)

        avatar.onStep = { [weak self] index in self?.currentStep = index }
        avatar.onProgress = { [weak self] value in self?.playerProgress = value }
        // الزر يتحول لـ "يشتغل" فقط لما الأفاتار يبدأ فعلاً
        avatar.onStarted = { [weak self] in self?.isPlaying = true }
        avatar.onEnded = { [weak self] in
            guard let self else { return }
            self.isPlaying = false
            if self.rangeActive {
                self.rangeActive = false        // انتهت إعادة الكلمة، والشريط يبقى مكانه
            } else {
                self.playerProgress = 1
            }
        }
        avatar.loadSequence(signIDs)
        avatar.setSpeed(speed)

        // نورة: نفس الأحداث
        noura.onStep = { [weak self] index in self?.currentStep = index }
        noura.onProgress = { [weak self] value in self?.playerProgress = value }
        noura.onStarted = { [weak self] in self?.isPlaying = true }
        noura.onEnded = { [weak self] in
            guard let self else { return }
            self.isPlaying = false
            if self.rangeActive {
                self.rangeActive = false
            } else {
                self.playerProgress = 1
            }
        }
        noura.setSpeed(speed)
    }

    /// The slider reads and moves this.
    var progress: Double {
        get { playerProgress }
        set {
            rangeActive = false
            playerProgress = newValue
            if usesNoura { noura.seek(newValue) } else { avatar.seek(newValue) }
        }
    }

    var step: SignStep? {
        guard !steps.isEmpty else { return nil }
        return steps[max(0, min(currentStep, steps.count - 1))]
    }

    // تطلع حروف (أو أرقام) بس إذا الكلمة الحالية انتهجّت
    var letters: [String] {
        guard let step, step.letterIndex != nil else { return [] }
        return steps.filter { $0.wordIndex == step.wordIndex }.map(\.sign)
    }

    func setAvatar(_ name: String) {
        usesNoura = name != "fahd"
        if usesNoura {
            noura.loadSequence(signIDs)
        } else {
            avatar.loadAvatar("avatars/\(name).glb")
        }
    }

    func togglePlay() {
        if isPlaying {
            if usesNoura { noura.pause() } else { avatar.pause() }
            isPlaying = false
        } else {
            if playerProgress >= 1 { playerProgress = 0 }
            if usesNoura { noura.play() } else { avatar.play() }          // isPlaying يصير true لما الأفاتار يبدأ فعلاً
        }
    }

    /// Replays one word (all of its signs, or its letters if it is spelled) and stops.
    func replayWord(_ wordIndex: Int) {
        guard let first = steps.firstIndex(where: { $0.wordIndex == wordIndex }),
              let last = steps.lastIndex(where: { $0.wordIndex == wordIndex }) else { return }
        rangeActive = true
        if usesNoura { noura.playSteps(first, last) } else { avatar.playSteps(first, last) }      // isPlaying يصير true لما الأفاتار يبدأ فعلاً
    }

    func restart() {
        rangeActive = false
        playerProgress = 0
        currentStep = 0
        if usesNoura { noura.restart() } else { avatar.restart() }           // isPlaying يصير true لما الأفاتار يبدأ فعلاً
    }

    func cycleSpeed() {
        speed = speed == 1 ? 1.5 : (speed == 1.5 ? 0.5 : 1)
        avatar.setSpeed(speed)
        noura.setSpeed(speed)
    }

}
