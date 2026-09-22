import SwiftUI
import AVFoundation

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let front: Bool
    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }
    func updateUIView(_ view: PreviewView, context: Context) {
        view.front = front
        view.setNeedsLayout()
    }
}

final class PreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    var front = false
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let connection = previewLayer.connection else { return }
        if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
        if connection.isVideoMirroringSupported {
            connection.automaticallyAdjustsVideoMirroring = false
            connection.isVideoMirrored = front
        }
    }
}

struct PoseSilhouette: View {
    let pose: Pose
    var body: some View {
        Image(pose.asset).resizable().scaledToFit()
        .accessibilityHidden(true)
    }
}

struct HumanPoseGuide: View {
    let pose: Pose
    let outline: Bool
    var body: some View {
        if outline {
            Image(pose.asset).renderingMode(.template).resizable().scaledToFit()
                .foregroundStyle(Theme.lime).shadow(color: Theme.lime.opacity(0.5), radius: 1)
                .accessibilityHidden(true)
        } else {
            Image(pose.asset).resizable().scaledToFit().accessibilityHidden(true)
        }
    }
}

struct CompositionGrid: View {
    var body: some View {
        Canvas { context, size in
            var path = Path()
            for fraction in [1.0 / 3, 2.0 / 3] {
                path.move(to: CGPoint(x: size.width * fraction, y: 0))
                path.addLine(to: CGPoint(x: size.width * fraction, y: size.height))
                path.move(to: CGPoint(x: 0, y: size.height * fraction))
                path.addLine(to: CGPoint(x: size.width, y: size.height * fraction))
            }
            context.stroke(path, with: .color(.white.opacity(0.3)), lineWidth: 0.5)
        }.accessibilityHidden(true)
    }
}
