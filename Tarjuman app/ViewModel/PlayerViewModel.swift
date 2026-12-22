//
//  PlayerViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import Observation

@Observable
final class PlayerViewModel {
    let text: String
    var isPlaying = false
    var progress = 0.0
    var speed = 1.0

    init(text: String) { self.text = text }

    func togglePlay() { isPlaying.toggle() }

    func restart() { progress = 0 }

    func cycleSpeed() {
        switch speed {
        case 1:   speed = 1.5
        case 1.5: speed = 0.5
        default:  speed = 1
        }
    }
}
