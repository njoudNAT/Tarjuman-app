//
//  CameraViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
import Observation

@Observable
final class CameraViewModel {
    var isFlashOn = false
    var recognizedText = ""

    func toggleFlash() { isFlashOn.toggle() }
    func capture() {
        // لاحقاً: التقاط الصورة وقراءة النص بـ Vision
    }
}
