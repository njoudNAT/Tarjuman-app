//
//  ChooseAvatarViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import Observation

@Observable
final class ChooseAvatarViewModel {
    let avatars = [
        Avatar(name: "هند", subtitle: "شخصية امرأة", imageName: "hind"),
        Avatar(name: "فهد", subtitle: "شخصية رجل", imageName: "fahd")
    ]
    var selected: Avatar?

    var canContinue: Bool { selected != nil }

    func select(_ avatar: Avatar) { selected = avatar }
}
