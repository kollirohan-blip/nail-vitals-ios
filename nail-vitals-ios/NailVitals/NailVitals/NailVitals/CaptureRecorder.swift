//
//  CaptureRecorder.swift
//  NailVitals
//
//  Saves every analyzed capture to Documents/Captures/<timestamp>/ so real
//  captures can be copied to the Mac (Tools/pull-captures.sh) and replayed
//  with Tools/photo-lab:
//    photo.jpg          full-resolution photo
//    capture.json       hand-pose joints + automatic markers (or failure)
//    confirmation.json  added only if the user confirms a reading; manual
//                       dots there are the ground truth for tuning, plus
//                       all three clubbing signs and their points
//  Saved at analysis time, not on confirm, so captures the user backs out
//  of are kept too. Visible in the Files app.
//

import UIKit

/// Turn off before handing the app to anyone outside the team.
nonisolated let saveCapturesForTesting = true

nonisolated struct CaptureJoint: Codable {
    let x: Double
    let y: Double
    let confidence: Double
}

nonisolated struct CaptureMarker: Codable {
    let side: String
    let angle: Double
    let x: Double
    let y: Double
}

nonisolated struct CaptureRecord: Codable {
    let createdAt: Date
    let imageWidth: Int
    let imageHeight: Int
    let indexTip: CaptureJoint?
    let indexDIP: CaptureJoint?
    let indexPIP: CaptureJoint?
    let indexMCP: CaptureJoint?
    let thumbTip: CaptureJoint?
    /// "right" or "left" index finger, as chosen on the camera screen.
    let measuredHand: String?
    /// True when hand pose missed the raised finger and the joints were
    /// estimated from the outline.
    let jointsFromOutline: Bool?
    /// Study participant code (e.g. "P3") and optional rough skin-tone
    /// group, set on the camera screen's Study panel; no names.
    let participant: String?
    let skinTone: String?
    /// The participant's age range and sex from the Study list (Oct 14 on).
    var ageRange: String? = nil
    var sex: String? = nil
    let automaticMarkers: [CaptureMarker]
    let failure: String?
    /// Which outline was measured: "crop" (around the finger, from Oct 2026)
    /// or "whole" (the whole photo). nil on captures from before Oct 2026,
    /// which all used the whole photo; keep them apart in the study.
    var outline: String? = nil
    /// Edge sharpness around the nail (EdgeSharpness): about 1 crisp,
    /// below 0.15 too blurry to measure.
    var sharpness: Double? = nil
    /// Study tag for the room's light ("room", "daylight", "dim", "bright"),
    /// and whether the app's flashlight was on, so the report can check
    /// results hold up in different light.
    var lighting: String? = nil
    var torchOn: Bool? = nil
}

nonisolated struct ConfirmationRecord: Codable {
    let confirmedAt: Date
    let confirmed: CaptureMarker
    /// Nail, cuticle, skin -- only when the user placed the points themselves.
    let manualDots: [[Double]]?
    let signs: SignsRecord?
}

nonisolated struct SignsRecord: Codable {
    let lovibond: Double?
    let hyponychial: Double?
    let depthRatio: Double?
    /// No cuticle dip: profile recorded as obliterated (180 or more) and
    /// the cuticle estimated.
    let noCuticleDip: Bool
    /// Hyponychial angle points A (crease), B (cuticle), C (hyponychium).
    let hyponychialPoints: [[Double]]?
    /// Depth slices at the nail bed and the DIP joint, each [x1, y1, x2, y2].
    let nailBedSlice: [Double]?
    let jointSlice: [Double]?
    /// What the session compares between readings (FingerIdentity).
    let identity: FingerPrint?
    let quality: ReadingQuality?

    init(_ s: FingerSigns) {
        lovibond = s.lovibond
        hyponychial = s.hyponychial
        depthRatio = s.depthRatio
        noCuticleDip = s.noCuticleDip
        if let a = s.crease, let b = s.cuticle, let c = s.hyponychium {
            hyponychialPoints = [a, b, c].map { [Double($0.x), Double($0.y)] }
        } else {
            hyponychialPoints = nil
        }
        func flat(_ slice: FingerSigns.Slice?) -> [Double]? {
            slice.map { [$0.a.x, $0.a.y, $0.b.x, $0.b.y].map(Double.init) }
        }
        nailBedSlice = flat(s.nailBedSlice)
        jointSlice = flat(s.jointSlice)
        identity = s.identity
        quality = s.quality
    }
}

nonisolated enum CaptureRecorder {
    /// Writes the photo and analysis; returns the capture's folder so a later
    /// confirmation can be added to it.
    static func saveAnalysis(image: UIImage, landmarks: HandLandmarks?, measuredHand: MeasuredHand?,
                             participant: String? = nil, skinTone: String? = nil, lighting: String? = nil, torchOn: Bool? = nil,
                             outline: String? = nil, sharpness: Double? = nil,
                             result: LovibondResult?, failure: String?) -> URL? {
        guard saveCapturesForTesting else { return nil }
        func joint(_ j: HandLandmarks.Joint?) -> CaptureJoint? {
            j.map { CaptureJoint(x: Double($0.point.x), y: Double($0.point.y), confidence: Double($0.confidence)) }
        }
        let record = CaptureRecord(
            createdAt: Date(),
            imageWidth: Int(image.size.width), imageHeight: Int(image.size.height),
            indexTip: joint(landmarks?.indexTip), indexDIP: joint(landmarks?.indexDIP),
            indexPIP: joint(landmarks?.indexPIP), indexMCP: joint(landmarks?.indexMCP),
            thumbTip: joint(landmarks?.thumbTip),
            measuredHand: measuredHand?.rawValue,
            jointsFromOutline: landmarks?.fromOutline,
            participant: participant,
            skinTone: skinTone,
            ageRange: participant.flatMap { StudyRoster.participant($0)?.ageRange },
            sex: participant.flatMap { StudyRoster.participant($0)?.sex },
            automaticMarkers: result?.candidates.map(marker) ?? [],
            failure: failure,
            outline: outline,
            sharpness: sharpness,
            lighting: lighting,
            torchOn: torchOn
        )

        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        guard let folder = try? FileManager.default
            .url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
            .appendingPathComponent("Captures", isDirectory: true)
            .appendingPathComponent(formatter.string(from: record.createdAt), isDirectory: true),
              (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil
        else { return nil }

        DispatchQueue.global(qos: .utility).async {
            do {
                if let jpeg = image.jpegData(compressionQuality: 0.95) {
                    try jpeg.write(to: folder.appendingPathComponent("photo.jpg"))
                }
                try encoder().encode(record).write(to: folder.appendingPathComponent("capture.json"))
            } catch {
                print("CaptureRecorder: save failed: \(error)")
            }
        }
        return folder
    }

    static func saveConfirmation(in folder: URL?, confirmed: LovibondCandidate, manualDots: [CGPoint]?, signs: FingerSigns?) {
        guard saveCapturesForTesting, let folder else { return }
        let record = ConfirmationRecord(
            confirmedAt: Date(),
            confirmed: marker(confirmed),
            manualDots: manualDots?.map { [Double($0.x), Double($0.y)] },
            signs: signs.map(SignsRecord.init)
        )
        DispatchQueue.global(qos: .utility).async {
            do {
                try encoder().encode(record).write(to: folder.appendingPathComponent("confirmation.json"))
            } catch {
                print("CaptureRecorder: confirmation save failed: \(error)")
            }
        }
    }

    /// Notes in the capture's folder that this reading looked like a
    /// different finger from the session's first (it wasn't counted).
    static func saveFingerSwitch(in folder: URL?, _ kind: FingerSwitch) {
        guard saveCapturesForTesting, let folder else { return }
        let note = Data((kind == .otherHand ? "other hand" : "very different").utf8)
        DispatchQueue.global(qos: .utility).async {
            try? note.write(to: folder.appendingPathComponent("finger-switch.txt"))
        }
    }

    private static func marker(_ c: LovibondCandidate) -> CaptureMarker {
        CaptureMarker(side: c.side, angle: c.angleDegrees, x: Double(c.inflectionPoint.x), y: Double(c.inflectionPoint.y))
    }

    private static func encoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}
