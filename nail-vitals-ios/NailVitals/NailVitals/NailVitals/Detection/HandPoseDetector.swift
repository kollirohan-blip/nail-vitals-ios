//
//  HandPoseDetector.swift
//  NailVitals
//
//  Live finger finding via Apple's trained hand-pose model, replacing the
//  edge-detection + color/shape-rule approach for coaching. Returns the
//  index finger's joints in image pixels (top-left origin, same convention
//  as DetectedSilhouette) so GuidanceEngine and the mask segmenter can use
//  them directly.
//

import Vision
import CoreGraphics

nonisolated struct HandLandmarks {
    nonisolated struct Joint {
        let point: CGPoint
        let confidence: Float
    }

    let indexTip: Joint
    let indexDIP: Joint
    let indexPIP: Joint
    let indexMCP: Joint
    let wrist: Joint?
    let thumbTip: Joint?
    /// Knuckles of the other fingers, for telling how far the hand is
    /// turned (see knuckleSpread).
    var middleMCP: Joint? = nil
    var littleMCP: Joint? = nil
    let imageSize: CGSize
    /// Found from the hand outline because hand pose missed the raised
    /// finger (OutlineFingerFinder); the joint positions are estimates.
    var fromOutline = false
    /// Left or right hand, as Vision's hand pose classified it.
    var side: HandSide = .unknown

    /// How far apart the index and little-finger knuckles look, relative to
    /// the index finger's length. Seen exactly from the side they line up
    /// behind each other (near 0); turning the back of the hand toward the
    /// camera spreads them out.
    /// The back of the hand is clearly turned toward the camera. On real
    /// captures, side views spread 0.05-0.28 and clearly turned hands
    /// 0.50-0.70; small turns overlap with side views and aren't caught.
    var isClearlyTurned: Bool {
        guard let spread = knuckleSpread, let little = littleMCP, little.confidence >= 0.3 else { return false }
        return spread > Self.turnedKnuckleSpread
    }

    static let turnedKnuckleSpread = 0.42

    /// Posture allowed while a photo is held (GuidanceEngine's steady
    /// window; a hold starts in a narrower one), so a photo is taken inside
    /// it. See GuidanceEngine for where the numbers come from.
    static let straightDipFlexion: ClosedRange<Double> = -7.5...2.5
    static let straightPipFlexion: ClosedRange<Double> = -8...9

    var knuckleSpread: Double? {
        guard let little = littleMCP else { return nil }
        let length = hypot(indexTip.point.x - indexMCP.point.x, indexTip.point.y - indexMCP.point.y)
        guard length > 0 else { return nil }
        return Double(hypot(little.point.x - indexMCP.point.x, little.point.y - indexMCP.point.y) / length)
    }

    /// Whether an image point lies on the nail (back-of-hand) side of the
    /// index finger. In the side-view pose the nail faces away from the
    /// thumb, so it's the side of the finger axis opposite the thumb tip.
    /// nil when the thumb wasn't found or sits on the axis.
    func isOnNailSide(_ p: CGPoint) -> Bool? {
        guard let thumb = thumbTip?.point else { return nil }
        let a = indexMCP.point, b = indexTip.point
        func side(_ q: CGPoint) -> CGFloat { (b.x - a.x) * (q.y - a.y) - (b.y - a.y) * (q.x - a.x) }
        let thumbSide = side(thumb)
        guard abs(thumbSide) > 1e-6 else { return nil }
        return side(p) * thumbSide < 0
    }

    var minIndexConfidence: Float {
        min(indexTip.confidence, indexDIP.confidence, indexPIP.confidence, indexMCP.confidence)
    }

    /// Tip-to-MCP distance as a fraction of image height -- the live
    /// "how close is the finger" measure.
    var fingerLengthFraction: Double {
        Double(hypot(indexTip.point.x - indexMCP.point.x, indexTip.point.y - indexMCP.point.y) / imageSize.height)
    }

    /// Degrees the MCP->tip direction leans away from straight up.
    var tiltFromVerticalDegrees: Double {
        let dx = indexTip.point.x - indexMCP.point.x
        let dy = indexMCP.point.y - indexTip.point.y
        return abs(Double(atan2(dx, dy))) * 180 / .pi
    }

    /// How far the fingertip bends at the last knuckle (DIP): positive
    /// toward the palm, negative bent back; nil without the thumb, which
    /// says where the palm is. Bending it back flattens the dip at the
    /// cuticle and reads the nail angle high (Oct 5: the same finger bent
    /// back about 7 degrees read ~170, against ~166 held straight).
    var dipFlexionDegrees: Double? { flexion(indexPIP.point, indexDIP.point, indexTip.point) }

    /// Same at the middle knuckle (PIP).
    var pipFlexionDegrees: Double? { flexion(indexMCP.point, indexPIP.point, indexDIP.point) }

    /// Turn from a->b to b->c, signed so that bending toward the thumb's
    /// side of the finger (the palm side in the scan pose) is positive.
    private func flexion(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint) -> Double? {
        guard let thumb = thumbTip?.point else { return nil }
        let u = CGVector(dx: b.x - a.x, dy: b.y - a.y), w = CGVector(dx: c.x - b.x, dy: c.y - b.y)
        let turn = Double(atan2(u.dx * w.dy - u.dy * w.dx, u.dx * w.dx + u.dy * w.dy)) * 180 / .pi
        let axis = CGVector(dx: indexTip.point.x - indexMCP.point.x, dy: indexTip.point.y - indexMCP.point.y)
        let thumbSide = axis.dx * (thumb.y - indexMCP.point.y) - axis.dy * (thumb.x - indexMCP.point.x)
        guard abs(thumbSide) > 1e-6 else { return nil }
        return thumbSide > 0 ? turn : -turn
    }
}

nonisolated final class HandPoseDetector {

    private(set) nonisolated(unsafe) var lastDurationMs: Double = 0

    func detect(in pixelBuffer: CVPixelBuffer) -> HandLandmarks? {
        let start = CFAbsoluteTimeGetCurrent()
        defer { lastDurationMs = (CFAbsoluteTimeGetCurrent() - start) * 1000 }

        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = 1
        // CameraManager rotates the connection to portrait, so buffers are
        // already upright.
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            print("HandPoseDetector: Vision request failed: \(error)")
            return nil
        }
        guard let observation = request.results?.first,
              let finger = try? observation.recognizedPoints(.indexFinger) else { return nil }

        let imageSize = CGSize(width: CVPixelBufferGetWidth(pixelBuffer), height: CVPixelBufferGetHeight(pixelBuffer))

        func joint(_ point: VNRecognizedPoint?) -> HandLandmarks.Joint? {
            guard let point, point.confidence > 0 else { return nil }
            return HandLandmarks.Joint(
                point: CGPoint(x: point.location.x * imageSize.width, y: (1 - point.location.y) * imageSize.height),
                confidence: point.confidence
            )
        }

        guard let tip = joint(finger[.indexTip]),
              let dip = joint(finger[.indexDIP]),
              let pip = joint(finger[.indexPIP]),
              let mcp = joint(finger[.indexMCP]) else { return nil }

        return HandLandmarks(
            indexTip: tip, indexDIP: dip, indexPIP: pip, indexMCP: mcp,
            wrist: joint(try? observation.recognizedPoint(.wrist)),
            thumbTip: joint(try? observation.recognizedPoint(.thumbTip)),
            middleMCP: joint(try? observation.recognizedPoint(.middleMCP)),
            littleMCP: joint(try? observation.recognizedPoint(.littleMCP)),
            imageSize: imageSize,
            side: HandSide(observation.chirality)
        )
    }
}

/// Which hand Vision thinks it saw.
nonisolated enum HandSide: String, Codable {
    case left, right, unknown

    init(_ chirality: VNChirality) {
        switch chirality {
        case .left: self = .left
        case .right: self = .right
        default: self = .unknown
        }
    }
}

/// One finger's joints, for the top-view nail color check (phase 2).
nonisolated struct FingerChain {
    nonisolated enum Name: String, CaseIterable {
        case index, middle, ring, little
    }

    let name: Name
    let tip: HandLandmarks.Joint
    let dip: HandLandmarks.Joint
    let pip: HandLandmarks.Joint
    let mcp: HandLandmarks.Joint
}

extension HandPoseDetector {
    /// Every hand in the picture (up to `maxHands`), each with whichever of
    /// its four fingers Vision found. Image pixels, top-left origin.
    nonisolated func detectFingers(in pixelBuffer: CVPixelBuffer, maxHands: Int = 2) -> [[FingerChain]] {
        let request = VNDetectHumanHandPoseRequest()
        request.maximumHandCount = maxHands
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        guard (try? handler.perform([request])) != nil, let observations = request.results else { return [] }
        let size = CGSize(width: CVPixelBufferGetWidth(pixelBuffer), height: CVPixelBufferGetHeight(pixelBuffer))

        func joint(_ observation: VNHumanHandPoseObservation, _ name: VNHumanHandPoseObservation.JointName) -> HandLandmarks.Joint? {
            guard let p = try? observation.recognizedPoint(name), p.confidence > 0.2 else { return nil }
            return HandLandmarks.Joint(point: CGPoint(x: p.location.x * size.width, y: (1 - p.location.y) * size.height),
                                       confidence: p.confidence)
        }
        let names: [(FingerChain.Name, [VNHumanHandPoseObservation.JointName])] = [
            (.index, [.indexTip, .indexDIP, .indexPIP, .indexMCP]),
            (.middle, [.middleTip, .middleDIP, .middlePIP, .middleMCP]),
            (.ring, [.ringTip, .ringDIP, .ringPIP, .ringMCP]),
            (.little, [.littleTip, .littleDIP, .littlePIP, .littleMCP]),
        ]
        return observations.map { observation in
            names.compactMap { name, joints in
                guard let tip = joint(observation, joints[0]), let dip = joint(observation, joints[1]),
                      let pip = joint(observation, joints[2]), let mcp = joint(observation, joints[3]) else { return nil }
                return FingerChain(name: name, tip: tip, dip: dip, pip: pip, mcp: mcp)
            }
        }
    }
}
