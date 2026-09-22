import AVFoundation
import Vision
import ImageIO

/// All session mutations are serialized on sessionQueue; Vision runs on frameQueue.
/// Callbacks may arrive off the main thread. CameraModel owns the UI handoff.
final class CameraEngine: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.cambud.camera.session")
    private let frameQueue = DispatchQueue(label: "com.cambud.camera.frames", qos: .userInitiated)
    private let photoProcessingQueue = DispatchQueue(label: "com.cambud.camera.photo", qos: .userInitiated)
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private var input: AVCaptureDeviceInput?
    private var configured = false
    private var lastAnalysis: TimeInterval = 0
    private var lastBodyAnalysis: TimeInterval = 0
    private var capturePending = false
    private var observers: [NSObjectProtocol] = []
    var onReading: ((SceneReading) -> Void)?
    var onBody: ((BodyReading) -> Void)?
    var onPhoto: ((Result<Data, Error>) -> Void)?
    var onState: ((Bool, String?) -> Void)?

    override init() {
        super.init()
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .AVCaptureSessionWasInterrupted, object: session, queue: nil) { [weak self] _ in
            self?.onState?(false, "Camera interrupted. Return here and enable the camera when it is available.")
        })
        observers.append(center.addObserver(forName: .AVCaptureSessionRuntimeError, object: session, queue: nil) { [weak self] notification in
            let error = notification.userInfo?[AVCaptureSessionErrorKey] as? NSError
            self?.onState?(false, error?.localizedDescription ?? "The camera stopped. Please try enabling it again.")
        })
        observers.append(center.addObserver(forName: .AVCaptureSessionInterruptionEnded, object: session, queue: nil) { [weak self] _ in
            guard let self else { return }
            self.sessionQueue.async { [weak self] in
                guard let self else { return }
                self.onState?(self.session.isRunning, nil)
            }
        })
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
        let currentSession = session
        sessionQueue.async { if currentSession.isRunning { currentSession.stopRunning() } }
    }

    func start(front: Bool) {
        sessionQueue.async { [self] in
            do {
                try configure(front: front)
                if !session.isRunning { session.startRunning() }
                onState?(session.isRunning, session.isRunning ? nil : "Camera could not start. Please try again.")
            } catch { onState?(false, error.localizedDescription) }
        }
    }

    private func configure(front: Bool) throws {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .photo
        let position: AVCaptureDevice.Position = front ? .front : .back
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
            throw CameraError.unavailable
        }
        if input?.device.position != position {
            let newInput = try AVCaptureDeviceInput(device: device)
            let previous = input
            if let previous { session.removeInput(previous) }
            guard session.canAddInput(newInput) else {
                if let previous, session.canAddInput(previous) { session.addInput(previous) }
                throw CameraError.unavailable
            }
            session.addInput(newInput)
            input = newInput
        }
        if !configured {
            guard session.canAddOutput(photoOutput), session.canAddOutput(videoOutput) else { throw CameraError.unavailable }
            session.addOutput(photoOutput)
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
            videoOutput.setSampleBufferDelegate(self, queue: frameQueue)
            session.addOutput(videoOutput)
            configured = true
        }
        if let connection = videoOutput.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
            connection.videoRotationAngle = 90
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
            }
        }
    }

    func stop() {
        sessionQueue.async { [self] in
            if session.isRunning { session.stopRunning() }
            onState?(false, nil)
        }
    }

    func capture(front: Bool) {
        sessionQueue.async { [self] in
            guard session.isRunning, !capturePending else { onPhoto?(.failure(CameraError.notReady)); return }
            capturePending = true
            if let connection = photoOutput.connection(with: .video) {
                if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
                if connection.isVideoMirroringSupported {
                    connection.automaticallyAdjustsVideoMirroring = false
                    connection.isVideoMirrored = front
                }
            }
            let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
            settings.flashMode = .off
            photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        sessionQueue.async { [self] in
            capturePending = false
            if let error { onPhoto?(.failure(error)); return }
            guard let data = photo.fileDataRepresentation() else { onPhoto?(.failure(CameraError.notReady)); return }
            photoProcessingQueue.async { [self] in
                do { onPhoto?(.success(try PortraitPhoto.encode(data))) }
                catch { onPhoto?(.failure(error)) }
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
        guard let error else { return }
        sessionQueue.async { [self] in
            guard capturePending else { return }
            capturePending = false
            onPhoto?(.failure(error))
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        let now = ProcessInfo.processInfo.systemUptime
        guard now - lastBodyAnalysis >= 0.2, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        lastBodyAnalysis = now
        let bodyRequest = VNDetectHumanBodyPoseRequest()
        do {
            try VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up).perform([bodyRequest])
            let people = bodyRequest.results ?? []
            var subjects: [[String: Joint]] = []
            for person in people {
                var joints: [String: Joint] = [:]
                let names: [(String, VNHumanBodyPoseObservation.JointName)] = [
                    ("nose", .nose), ("leftShoulder", .leftShoulder), ("rightShoulder", .rightShoulder),
                    ("leftElbow", .leftElbow), ("rightElbow", .rightElbow), ("leftWrist", .leftWrist), ("rightWrist", .rightWrist),
                    ("leftHip", .leftHip), ("rightHip", .rightHip), ("leftKnee", .leftKnee), ("rightKnee", .rightKnee),
                    ("leftAnkle", .leftAnkle), ("rightAnkle", .rightAnkle)
                ]
                for (name, joint) in names {
                    if let point = try? person.recognizedPoint(joint), point.confidence > 0.2 {
                        joints[name] = Joint(x: point.location.x, y: 1 - point.location.y, confidence: point.confidence)
                    }
                }
                // Reject weak false positives, but preserve partially visible people
                // so the coach can ask the photographer to step back.
                if joints.values.filter({ $0.confidence >= 0.35 }).count >= 4 {
                    subjects.append(joints)
                }
            }
            onBody?(BodyReading(joints: subjects.first ?? [:], people: subjects.count, frameAspect: Double(CVPixelBufferGetWidth(buffer)) / Double(CVPixelBufferGetHeight(buffer)), subjects: subjects))
        } catch { onBody?(.empty) }
        guard now - lastAnalysis > 2 else { return }
        lastAnalysis = now
        var luma = 128.0
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        if let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) {
            let width = CVPixelBufferGetWidthOfPlane(buffer, 0)
            let height = CVPixelBufferGetHeightOfPlane(buffer, 0)
            let stride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
            let bytes = base.assumingMemoryBound(to: UInt8.self)
            var sum = 0.0, count = 0.0
            for y in Swift.stride(from: 0, to: height, by: 32) {
                for x in Swift.stride(from: 0, to: width, by: 32) { sum += Double(bytes[y * stride + x]); count += 1 }
            }
            if count > 0 { luma = sum / count }
        }
        CVPixelBufferUnlockBaseAddress(buffer, .readOnly)
        let request = VNClassifyImageRequest()
        do {
            // The video connection has already rotated buffers into portrait orientation.
            try VNImageRequestHandler(cvPixelBuffer: buffer, orientation: .up).perform([request])
            let labels = (request.results ?? []).prefix(12).map { ($0.identifier, $0.confidence) }
            let match = SceneResolver.resolve(labels: labels)
            onReading?(SceneReading(scene: match?.0, confidence: match?.1 ?? 0, light: SceneResolver.lightLabel(luma)))
        } catch {
            onReading?(SceneReading(scene: nil, confidence: 0, light: SceneResolver.lightLabel(luma)))
        }
    }
}

enum CameraError: LocalizedError {
    case unavailable, notReady
    var errorDescription: String? {
        switch self {
        case .unavailable: return "This camera is unavailable. Try another lens or close other camera apps."
        case .notReady: return "The camera is not ready yet. Please try again."
        }
    }
}
