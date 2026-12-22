//
//  Avatar.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import Foundation

struct Avatar: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let subtitle: String
    let imageName: String
}
