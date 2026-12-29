//
//  CameraView.swift
//  Tarjuman app
//
//  Created by Njoud Altalal on 13/07/1448 AH.
//
//

import SwiftUI
import AVFoundation

struct CameraView: View {
    @Environment(Router.self) private var router
    @State private var viewModel = CameraViewModel()
    @State private var pinchStart: CGFloat = 1      // الزوم وقت بداية القرصة

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 20) {
                HStack {
                    Button {
                        router.pop()
                    } label: {
                        Image(systemName: "chevron.backward")
                            .font(.title3)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .accessibilityLabel("رجوع")

                    Spacer()
                }
                .padding(.horizontal, 20)

                CameraPreview(session: viewModel.camera.session)
                    .gesture(zoomGesture)
                    .overlay {
                        ScanCorners()
                            .stroke(Color.appBlue, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                            .padding(32)
                    }
                    .overlay {
                        if viewModel.isBusy {
                            ProgressView().controlSize(.large)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if let message = viewModel.message {
                            Text(message)
                                .font(.footnote)
                                .padding(12)
                                .glassEffect()
                                .padding(8)
                        }
                    }

                zoomBar

                bottomBar
            }
        }
        .toolbarVisibility(.hidden, for: .navigationBar)
        .task { await viewModel.start() }
        .onDisappear { viewModel.stop() }
    }

    // قرصة بإصبعين للزوم
    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                viewModel.setZoom(pinchStart * value.magnification)
            }
            .onEnded { _ in
                pinchStart = viewModel.zoom
            }
    }

    // أزرار زوم سريعة: 1× و2× و4×
    private var zoomBar: some View {
        HStack(spacing: 6) {
            ForEach([1, 2, 4] as [CGFloat], id: \.self) { level in
                let isActive = abs(viewModel.zoom - level) < 0.15

                Button {
                    viewModel.setZoom(level)
                    pinchStart = level
                } label: {
                    Text("\(Int(level))×")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(isActive ? Color.appYellow : Color.white)
                        .frame(width: 40, height: 32)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("زوم \(Int(level))")
            }
        }
        .padding(.horizontal, 8)
        .glassEffect()
    }

    private var bottomBar: some View {
        ZStack {
            // زر التصوير
            Button {
                Task {
                    if let photo = await viewModel.capture() {
                        router.capturedPhoto = photo
                        router.pop()
                    }
                }
            } label: {
                Circle()
                    .fill(.white)
                    .frame(width: 64, height: 64)
                    .padding(5)
                    .overlay(Circle().stroke(.white, lineWidth: 3))
            }
            .disabled(viewModel.isBusy)
            .accessibilityLabel("التقاط صورة")

            // الفلاش على اليمين
            HStack {
                Button {
                    viewModel.toggleFlash()
                } label: {
                    Image(systemName: viewModel.isFlashOn ? "flashlight.on.fill" : "flashlight.off.fill")
                        .font(.title3)
                        .frame(width: 32, height: 32)
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .accessibilityLabel("الفلاش")

                Spacer()
            }
            .padding(.horizontal, 32)
        }
        .padding(.bottom, 16)
    }
}

// عرض الكاميرا المباشر
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        if let layer = view.layer as? AVCaptureVideoPreviewLayer {
            layer.session = session
            layer.videoGravity = .resizeAspectFill
        }
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}

// الزوايا الزرقاء
struct ScanCorners: Shape {
    func path(in rect: CGRect) -> Path {
        let length: CGFloat = 28
        var path = Path()
        for (x, dx) in [(rect.minX, length), (rect.maxX, -length)] {
            for (y, dy) in [(rect.minY, length), (rect.maxY, -length)] {
                path.move(to: CGPoint(x: x + dx, y: y))
                path.addLine(to: CGPoint(x: x, y: y))
                path.addLine(to: CGPoint(x: x, y: y + dy))
            }
        }
        return path
    }
}

#Preview {
    CameraView()
        .environment(Router())
        .environment(\.layoutDirection, .rightToLeft)
        .preferredColorScheme(.dark)
}
