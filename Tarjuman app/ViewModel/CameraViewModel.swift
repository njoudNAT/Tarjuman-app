//
//  CameraViewModel.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.

import AVFoundation
import Observation
import Vision

@MainActor
@Observable
final class CameraViewModel {

    var isFlashOn = false
    var isBusy = false
    var zoom: CGFloat = 1                 // الزوم الحالي، 1 = بدون زوم
    let maxZoom: CGFloat = 6
    var message: String?

    let camera = CameraService()

    func start() async {
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" {
            message = "الكاميرا تشتغل على الآيفون فقط"
            return
        }

        guard await AVCaptureDevice.requestAccess(for: .video) else {
            message = "اسمح بالوصول للكاميرا من الإعدادات"
            return
        }

        if !(await camera.start()) {
            message = "الكاميرا غير متوفرة على هذا الجهاز"
        }
    }

    func stop() {
        isFlashOn = false
        camera.stop()
    }

    func setZoom(_ factor: CGFloat) {
        zoom = min(max(factor, 1), maxZoom)
        camera.setZoom(zoom)
    }

    func toggleFlash() {
        isFlashOn.toggle()
        camera.setTorch(isFlashOn)
    }

    func capture() async -> Data? {
        guard !isBusy else { return nil }

        isBusy = true
        message = nil

        defer {
            isBusy = false
        }

        let data = await camera.capturePhoto()

        if data == nil {
            message = "ما قدرنا نلتقط الصورة، حاول مرة ثانية"
        }

        return data
    }
}

// قراءة النص من الصور
enum TextReader {

    static func read(_ data: Data) async -> String {

        var request = RecognizeTextRequest()
        request.recognitionLevel = .accurate

        request.recognitionLanguages = [
            Locale.Language(identifier: "ar-SA"),
            Locale.Language(identifier: "en-US")
        ]

        let lines = (try? await request.perform(on: data)) ?? []

        return lines
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: " ")
    }
}

// التعامل مع الكاميرا
nonisolated final class CameraService: NSObject,
                                       AVCapturePhotoCaptureDelegate,
                                       @unchecked Sendable {

    let session = AVCaptureSession()

    private let output = AVCapturePhotoOutput()
    private let queue = DispatchQueue(label: "camera.queue")

    private var device: AVCaptureDevice?
    private var continuation: CheckedContinuation<Data?, Never>?

    func start() async -> Bool {
        await withCheckedContinuation { result in
            queue.async {
                let ready = self.configure()

                if ready && !self.session.isRunning {
                    self.session.startRunning()
                }

                result.resume(returning: ready)
            }
        }
    }

    private func configure() -> Bool {
        if device != nil {
            return true
        }

        guard let camera = AVCaptureDevice.default(
            .builtInWideAngleCamera,
            for: .video,
            position: .back
        ),
        let input = try? AVCaptureDeviceInput(device: camera) else {
            return false
        }

        session.beginConfiguration()
        defer {
            session.commitConfiguration()
        }

        session.sessionPreset = .photo

        guard session.canAddInput(input),
              session.canAddOutput(output) else {
            return false
        }

        session.addInput(input)
        session.addOutput(output)

        device = camera

        return true
    }

    func stop() {
        queue.async {
            self.session.stopRunning()
        }
    }

    func setTorch(_ on: Bool) {
        queue.async {
            guard let device = self.device,
                  device.hasTorch,
                  (try? device.lockForConfiguration()) != nil else {
                return
            }

            device.torchMode = on ? .on : .off
            device.unlockForConfiguration()
        }
    }

    func setZoom(_ factor: CGFloat) {
        queue.async {
            guard let device = self.device,
                  (try? device.lockForConfiguration()) != nil else {
                return
            }

            // نحدّ الزوم بحدود الجهاز عشان ما يطلع خطأ
            device.videoZoomFactor = max(
                device.minAvailableVideoZoomFactor,
                min(factor, device.maxAvailableVideoZoomFactor)
            )
            device.unlockForConfiguration()
        }
    }

    func capturePhoto() async -> Data? {
        await withCheckedContinuation { result in
            queue.async {
                guard self.session.isRunning,
                      self.continuation == nil else {
                    result.resume(returning: nil)
                    return
                }

                self.continuation = result

                if let connection = self.output.connection(with: .video),
                   connection.isVideoRotationAngleSupported(90) {
                    connection.videoRotationAngle = 90
                }

                self.output.capturePhoto(
                    with: AVCapturePhotoSettings(),
                    delegate: self
                )
            }
        }
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = error == nil ? photo.fileDataRepresentation() : nil

        queue.async {
            self.continuation?.resume(returning: data)
            self.continuation = nil
        }
    }
}
