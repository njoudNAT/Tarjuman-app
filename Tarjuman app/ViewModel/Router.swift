//
//  Router.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import SwiftUI
import Observation

enum Route: Hashable {
    case chooseAvatar, translate, camera, history
    case player(String)
}

@Observable
final class Router {
    var path: [Route] = []

    func push(_ route: Route) { path.append(route) }
    func pop() { _ = path.popLast() }
}
