//
//  TestCaptureCamera.swift
//  NailVitals
//
//  The camera behind the Test capture screen (Settings > Research tools).
//  It records what the new assessment steps will need, so their accuracy
//  can be tested on the Mac before those steps are built:
//
//    Top photo   flashlight on, then off, with exposure, white balance
//                and focus locked across both. Frames with the light on
//                minus frames with it off leave only the phone's own
//                light, which is the same in every room.
//    Refill      a 60 frames-per-second clip of press-and-release, with
//                the same locks, so the pink's return can be timed.
//
//  Separate from CameraManager on purpose: nothing here can change how
//  the real scan behaves.
//

import AVFoundation
import CoreImage
import UIKit

/// The camera settings a capture was locked to; saved with it.
nonisolated struct TestCaptureLock: Codable {
    var iso: Double
    var exposureSeconds: Double
    var lensPosition: Double
    var whiteBalanceGains: [Double]
    var whiteBalanceLocked: Bool
    var exposureBias: Double
    var torchLevel: Double
}

/// One saved video frame: its JPEG, when it was taken, and the average
/// colour inside the guide box (for the on-screen check).
nonisolated struct TestFrame {
    var jpeg: Data
    var seconds: Double
    /// Mean red, green, blue (0-255) inside the guide box.
    var boxMean: [Double]
    /// Share of guide-box pixels with a channel at 250 or more (glare).
    var clipped: Double
}

nonisolated final class TestCaptureCamera: NSObject, @unchecked Sendable {
    let session = AVCaptureSession()

    /// The guide box, as a share of the frame (centre, upright portrait).
    static let guideBox = CGRect(x: 0.32, y: 0.36, width: 0.36, height: 0.28)
    /// The white balance every test capture is locked to.
    static let whiteBalanceKelvin: Float = 5000
    /// Darker than the meter's choice, so the nail's shine doesn't clip.
    static let meteringBias: Float = -0.7

    private let queue = DispatchQueue(label: "testcapture.session")
    private let frameQueue = DispatchQueue(label: "testcapture.frames")
    private let videoOutput = AVCaptureVideoDataOutput()
    private let movieOutput = AVCaptureMovieFileOutput()
    private let photoOutput = AVCapturePhotoOutput()
    private let ciContext = CIContext()

    // Only touched on `queue`.
    private var device: AVCaptureDevice?
    private var configured = false
    private var whiteBalanceLocked = false
    private var photoReady = false
    private var movieReady = false
    private var stillContinuation: CheckedContinuation<Data?, Never>?
    private var movieStart: CheckedContinuation<Bool, Never>?
    private var movieEnd: CheckedContinuation<Bool, Never>?

    // Only touched on `frameQueue`.
    private var wanted = 0
    private var minGap = 0.1
    private var lastGrab = 0.0
    private var grabbed: [TestFrame] = []
    private var grabContinuation: CheckedContinuation<[TestFrame], Never>?

    /// What the camera ended up with, for the capture's notes.
    private(set) var formatNote = ""

    // MARK: - Setup

    /// Starts the camera. Returns false when there's no usable camera
    /// (the simulator) or it couldn't be set up.
    func start() async -> Bool {
        await withCheckedContinuation { done in
            queue.async {
                if !self.configured { self.configure() }
                guard self.configured else { done.resume(returning: false); return }
                if !self.session.isRunning { self.session.startRunning() }
                self.lockWhiteBalance()
                self.applyTorch(on: true)
                done.resume(returning: true)
            }
        }
    }

    func stop() {
        queue.async {
            self.applyTorch(on: false)
            if self.movieOutput.isRecording { self.movieOutput.stopRecording() }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    private func configure() {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else { return }
        session.beginConfiguration()
        session.automaticallyConfiguresCaptureDeviceForWideColor = false
        guard session.canAddInput(input) else { session.commitConfiguration(); return }
        session.addInput(input)

        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        videoOutput.setSampleBufferDelegate(self, queue: frameQueue)
        if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }
        if session.canAddOutput(movieOutput) { session.addOutput(movieOutput); movieReady = true }
        if session.canAddOutput(photoOutput) { session.addOutput(photoOutput); photoReady = true }

        // 1920 x 1080 at 60 frames per second, the widest view on offer,
        // without HDR: plain frames whose colours aren't re-mapped.
        let wanted = device.formats.filter { format in
            let size = CMVideoFormatDescriptionGetDimensions(format.formatDescription)
            return size.width == 1920 && size.height == 1080
                && format.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= 60 }
        }
        let pick = wanted.filter { !$0.isVideoHDRSupported }.max { $0.videoFieldOfView < $1.videoFieldOfView }
            ?? wanted.max { $0.videoFieldOfView < $1.videoFieldOfView }
        do {
            try device.lockForConfiguration()
            if let pick {
                device.activeFormat = pick
                device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 60)
                device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 60)
            }
            if device.activeFormat.isVideoHDRSupported {
                device.automaticallyAdjustsVideoHDREnabled = false
                device.isVideoHDREnabled = false
            }
            if device.activeFormat.supportedColorSpaces.contains(.sRGB) { device.activeColorSpace = .sRGB }
            if device.isLowLightBoostSupported { device.automaticallyEnablesLowLightBoostWhenAvailable = false }
            if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
            if device.isAutoFocusRangeRestrictionSupported { device.autoFocusRangeRestriction = .near }
            if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
            let bias = min(max(Self.meteringBias, device.minExposureTargetBias), device.maxExposureTargetBias)
            device.setExposureTargetBias(bias, completionHandler: nil)
            device.unlockForConfiguration()
        } catch {
            print("TestCaptureCamera: configuration failed: \(error)")
        }

        for output in [videoOutput, movieOutput, photoOutput] as [AVCaptureOutput] {
            if let connection = output.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
        if photoReady, let largest = device.activeFormat.supportedMaxPhotoDimensions
            .max(by: { Int($0.width) * Int($0.height) < Int($1.width) * Int($1.height) }) {
            photoOutput.maxPhotoDimensions = largest
        }
        session.commitConfiguration()

        let size = CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription)
        let fps = 1 / max(device.activeVideoMinFrameDuration.seconds, 0.0001)
        formatNote = "\(size.width)x\(size.height) at \(Int(fps.rounded())) fps"
        self.device = device
        configured = true
    }

    /// One fixed white balance for every capture, so colours from
    /// different rooms and days are processed the same way. Set once the
    /// camera is running.
    private func lockWhiteBalance() {
        guard !whiteBalanceLocked, let device, device.isLockingWhiteBalanceWithCustomDeviceGainsSupported,
              (try? device.lockForConfiguration()) != nil else { return }
        var gains = device.deviceWhiteBalanceGains(
            for: AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: Self.whiteBalanceKelvin, tint: 0))
        let top = device.maxWhiteBalanceGain
        gains.redGain = min(max(gains.redGain, 1), top)
        gains.greenGain = min(max(gains.greenGain, 1), top)
        gains.blueGain = min(max(gains.blueGain, 1), top)
        device.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
        device.unlockForConfiguration()
        whiteBalanceLocked = true
    }

    private func applyTorch(on: Bool) {
        guard let device, device.hasTorch else { return }
        do {
            try device.lockForConfiguration()
            if on {
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }
            device.unlockForConfiguration()
        } catch {
            print("TestCaptureCamera: torch failed: \(error)")
        }
    }

    // MARK: - Locks

    /// Turns the flashlight on (full) or off.
    func setTorch(_ on: Bool) async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            queue.async {
                self.applyTorch(on: on)
                done.resume()
            }
        }
    }

    /// Freezes exposure and focus where the camera has settled, and
    /// returns what they were frozen at.
    func lock() async -> TestCaptureLock? {
        await withCheckedContinuation { done in
            queue.async {
                guard let device = self.device else { done.resume(returning: nil); return }
                do {
                    try device.lockForConfiguration()
                    let duration = device.exposureDuration
                    let iso = min(max(device.iso, device.activeFormat.minISO), device.activeFormat.maxISO)
                    if device.isExposureModeSupported(.custom) {
                        device.setExposureModeCustom(duration: duration, iso: iso, completionHandler: nil)
                    } else if device.isExposureModeSupported(.locked) {
                        device.exposureMode = .locked
                    }
                    if device.isFocusModeSupported(.locked) { device.focusMode = .locked }
                    let gains = device.deviceWhiteBalanceGains
                    let info = TestCaptureLock(
                        iso: Double(iso), exposureSeconds: duration.seconds, lensPosition: Double(device.lensPosition),
                        whiteBalanceGains: [Double(gains.redGain), Double(gains.greenGain), Double(gains.blueGain)],
                        whiteBalanceLocked: self.whiteBalanceLocked,
                        exposureBias: Double(device.exposureTargetBias), torchLevel: Double(device.torchLevel))
                    device.unlockForConfiguration()
                    done.resume(returning: info)
                } catch {
                    done.resume(returning: nil)
                }
            }
        }
    }

    /// Back to automatic exposure and focus, ready to meter the next shot.
    func unlock() async {
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            queue.async {
                if let device = self.device, (try? device.lockForConfiguration()) != nil {
                    if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
                    if device.isFocusModeSupported(.continuousAutoFocus) { device.focusMode = .continuousAutoFocus }
                    device.unlockForConfiguration()
                }
                done.resume()
            }
        }
    }

    // MARK: - Frames, still, clip

    /// The next `count` video frames, at least `gap` seconds apart.
    func grabFrames(count: Int, gap: Double = 0.1) async -> [TestFrame] {
        await withCheckedContinuation { done in
            frameQueue.async {
                self.grabbed = []
                self.minGap = gap
                self.lastGrab = 0
                self.wanted = count
                self.grabContinuation = done
            }
            // Never hang the screen if frames stop arriving.
            frameQueue.asyncAfter(deadline: .now() + 3) {
                guard let waiting = self.grabContinuation else { return }
                self.grabContinuation = nil
                self.wanted = 0
                waiting.resume(returning: self.grabbed)
            }
        }
    }

    /// One full-size photo as JPEG, or nil if the camera can't take one.
    func takeStill() async -> Data? {
        await withCheckedContinuation { done in
            queue.async {
                guard self.photoReady, self.stillContinuation == nil else { done.resume(returning: nil); return }
                self.stillContinuation = done
                let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
                settings.flashMode = .off
                settings.photoQualityPrioritization = .speed
                settings.maxPhotoDimensions = self.photoOutput.maxPhotoDimensions
                self.photoOutput.capturePhoto(with: settings, delegate: self)
            }
            queue.asyncAfter(deadline: .now() + 4) {
                guard let waiting = self.stillContinuation else { return }
                self.stillContinuation = nil
                waiting.resume(returning: nil)
            }
        }
    }

    /// Starts recording to `url`; returns once frames are being written.
    func startClip(to url: URL) async -> Bool {
        await withCheckedContinuation { done in
            queue.async {
                guard self.movieReady, !self.movieOutput.isRecording else { done.resume(returning: false); return }
                self.movieStart = done
                self.movieOutput.startRecording(to: url, recordingDelegate: self)
            }
            queue.asyncAfter(deadline: .now() + 3) {
                guard let waiting = self.movieStart else { return }
                self.movieStart = nil
                waiting.resume(returning: false)
            }
        }
    }

    /// Stops the clip; returns whether the file was written.
    func stopClip() async -> Bool {
        await withCheckedContinuation { done in
            queue.async {
                guard self.movieOutput.isRecording else { done.resume(returning: false); return }
                self.movieEnd = done
                self.movieOutput.stopRecording()
            }
        }
    }
}

nonisolated extension TestCaptureCamera: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard wanted > 0, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let seconds = CMSampleBufferGetPresentationTimeStamp(sampleBuffer).seconds
        guard seconds - lastGrab >= minGap else { return }
        lastGrab = seconds
        let image = CIImage(cvPixelBuffer: buffer)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let jpeg = ciContext.jpegRepresentation(
                of: image, colorSpace: space,
                options: [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.95]) else { return }
        let stats = Self.boxStats(buffer)
        grabbed.append(TestFrame(jpeg: jpeg, seconds: seconds, boxMean: stats.mean, clipped: stats.clipped))
        wanted -= 1
        if wanted == 0, let waiting = grabContinuation {
            grabContinuation = nil
            waiting.resume(returning: grabbed)
        }
    }

    /// Mean colour and clipped share inside the guide box of a BGRA frame.
    static func boxStats(_ buffer: CVPixelBuffer) -> (mean: [Double], clipped: Double) {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(buffer) else { return ([0, 0, 0], 0) }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
        let rowBytes = CVPixelBufferGetBytesPerRow(buffer)
        let x0 = Int(guideBox.minX * CGFloat(width)), x1 = Int(guideBox.maxX * CGFloat(width))
        let y0 = Int(guideBox.minY * CGFloat(height)), y1 = Int(guideBox.maxY * CGFloat(height))
        var sums = [0.0, 0.0, 0.0], clipped = 0, count = 0
        let pixels = base.assumingMemoryBound(to: UInt8.self)
        // Every third pixel each way is plenty for an average.
        for y in stride(from: y0, to: y1, by: 3) {
            let row = pixels + y * rowBytes
            for x in stride(from: x0, to: x1, by: 3) {
                let b = row[x * 4], g = row[x * 4 + 1], r = row[x * 4 + 2]
                sums[0] += Double(r); sums[1] += Double(g); sums[2] += Double(b)
                if r >= 250 || g >= 250 || b >= 250 { clipped += 1 }
                count += 1
            }
        }
        guard count > 0 else { return ([0, 0, 0], 0) }
        return (sums.map { $0 / Double(count) }, Double(clipped) / Double(count))
    }
}

nonisolated extension TestCaptureCamera: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        let data = error == nil ? photo.fileDataRepresentation() : nil
        queue.async {
            guard let waiting = self.stillContinuation else { return }
            self.stillContinuation = nil
            waiting.resume(returning: data)
        }
    }
}

nonisolated extension TestCaptureCamera: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(_ output: AVCaptureFileOutput, didStartRecordingTo fileURL: URL, from connections: [AVCaptureConnection]) {
        queue.async {
            guard let waiting = self.movieStart else { return }
            self.movieStart = nil
            waiting.resume(returning: true)
        }
    }

    func fileOutput(_ output: AVCaptureFileOutput, didFinishRecordingTo outputFileURL: URL,
                    from connections: [AVCaptureConnection], error: Error?) {
        // A clip stopped on purpose can still report an error while having
        // been written in full; the file on disk is what counts.
        let written = FileManager.default.fileExists(atPath: outputFileURL.path)
        queue.async {
            if let waiting = self.movieStart {
                self.movieStart = nil
                waiting.resume(returning: false)
            }
            guard let waiting = self.movieEnd else { return }
            self.movieEnd = nil
            waiting.resume(returning: written)
        }
    }
}
