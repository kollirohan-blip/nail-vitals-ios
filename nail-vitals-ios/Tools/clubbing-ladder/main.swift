// clubbing-ladder: the 3D-print designs blended in 11 steps from healthy to
// clubbed, measured by the app's own code. A computer simulation: designed
// shapes, not people. Rules written first:
// docs/accuracy/2026-11-28-clubbing-ladder-criteria.md.
//
//   ./build.sh
//   ./clubbing-ladder geometry [--json out.json] [--svg chart.svg]
//   ./clubbing-ladder render <folder>          (rendered photos + manifest)
//   ../photo-lab/photo-lab <folder>/*.png --model right --no-annotated > log.txt
//   ./clubbing-ladder rendered <folder> log.txt
//
// Designs: ~/Downloads/NailVitals-3D-print/{healthy,clubbed}-side-profile.csv
// (mm; u along the finger from the DIP crease toward the tip, v across with
// + on the nail side). Both have the cuticle at u = 11 and the crease at 0.

import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

// MARK: - Designs and blending

typealias UV = (u: Double, v: Double)

let designFolder = (ProcessInfo.processInfo.environment["DESIGNS"]
    ?? (NSHomeDirectory() as NSString).appendingPathComponent("Downloads/NailVitals-3D-print"))
let cuticleU = 11.0

func loadCSV(_ name: String) -> [UV] {
    let path = (designFolder as NSString).appendingPathComponent(name)
    guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { fatalError("can't read \(path)") }
    return text.split(whereSeparator: \.isNewline).compactMap { line -> UV? in
        guard !line.hasPrefix("#"), !line.hasPrefix("u"), line.contains(",") else { return nil }
        let f = line.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        return f.count == 2 ? (f[0], f[1]) : nil
    }
}

/// One design as two sides (rim to apex), with the apex's u.
struct Design {
    let nail: [UV]   // rim -> apex, u increasing
    let pad: [UV]    // rim -> apex, u increasing
    let apex: Double

    init(_ points: [UV]) {
        let top = points.indices.max { points[$0].u < points[$1].u }!
        nail = Array(points[...top])
        pad = Array(points[top...].reversed())
        apex = points[top].u
    }

    /// Landmark-aligned coordinate: u below the cuticle as is; between the
    /// cuticle and the apex stretched to 0...1 past 11.
    func s(_ u: Double) -> Double { u <= cuticleU ? u : cuticleU + (u - cuticleU) / (apex - cuticleU) }

    /// v on one side at landmark coordinate s (linear between points).
    func v(_ side: [UV], at s: Double) -> Double {
        let mapped = side.map { (self.s($0.u), $0.v) }
        if s <= mapped[0].0 { return mapped[0].1 }
        for i in 1..<mapped.count where mapped[i].0 >= s {
            let a = mapped[i - 1], b = mapped[i]
            let t = b.0 > a.0 ? (s - a.0) / (b.0 - a.0) : 0
            return a.1 + (b.1 - a.1) * t
        }
        return mapped.last!.1
    }
}

let healthy = Design(loadCSV("healthy-side-profile.csv"))
let clubbed = Design(loadCSV("clubbed-side-profile.csv"))
let steps = (0...10).map { Double($0) / 10 }

/// The blended outline at step t, in mm, closed: nail side rim -> apex,
/// pad side apex -> rim. `down` extends both sides straight down past
/// the rim (for the standing model finger).
func blended(_ t: Double, down: Double? = nil) -> [UV] {
    let apex = healthy.apex * (1 - t) + clubbed.apex * t
    func u(_ s: Double) -> Double { s <= cuticleU ? s : cuticleU + (s - cuticleU) * (apex - cuticleU) }
    let lo = max(healthy.nail[0].u, clubbed.nail[0].u, healthy.pad[0].u, clubbed.pad[0].u)
    var nail: [UV] = [], pad: [UV] = []
    var s = lo
    while s <= cuticleU + 1 + 1e-9 {
        nail.append((u(s), healthy.v(healthy.nail, at: s) * (1 - t) + clubbed.v(clubbed.nail, at: s) * t))
        pad.append((u(s), healthy.v(healthy.pad, at: s) * (1 - t) + clubbed.v(clubbed.pad, at: s) * t))
        s += 0.01
    }
    if let down {
        nail.insert((down, nail[0].v), at: 0)
        pad.insert((down, pad[0].v), at: 0)
    }
    return nail + pad.reversed()
}

// MARK: - Pixels, noise

struct LCG {
    var s: UInt64
    mutating func next() -> Double { s = s &* 6364136223846793005 &+ 1442695040888963407; return Double(s >> 11) / Double(1 << 53) }
    mutating func gauss() -> Double { sqrt(-2 * log(max(next(), 1e-12))) * cos(2 * .pi * next()) }
}

let cx = 1200.0, y0 = 2600.0
func px(_ p: UV, k: Double) -> CGPoint { CGPoint(x: cx + p.v * k, y: y0 - p.u * k) }

/// The outline in pixels at `k` px/mm, resampled to 1 px spacing and closed
/// across the bottom.
func pixels(_ outline: [UV], k: Double) -> [CGPoint] {
    let raw = outline.map { px($0, k: k) } + [px(outline[0], k: k)]
    var out = [raw[0]]
    var carry = 0.0
    for i in 1..<raw.count {
        let a = raw[i - 1], b = raw[i]
        let d = Double(hypot(b.x - a.x, b.y - a.y))
        guard d > 0 else { continue }
        var s = 1 - carry
        while s <= d {
            out.append(CGPoint(x: a.x + (b.x - a.x) * s / d, y: a.y + (b.y - a.y) * s / d))
            s += 1
        }
        carry = d - (s - 1)
    }
    return out
}

/// Realistic edge wobble: smooth waves along the outline (about +/-0.6 px)
/// plus a little per-point noise, along each point's normal.
func wobble(_ pts: [CGPoint], _ rng: inout LCG) -> [CGPoint] {
    let n = pts.count
    let waves = (0..<3).map { _ in (amp: 0.2 + rng.next() * 0.25, period: 40 + rng.next() * 160, phase: rng.next() * 2 * .pi) }
    return pts.indices.map { i in
        let a = pts[(i - 3 + n) % n], b = pts[(i + 3) % n]
        let len = max(1e-9, hypot(b.x - a.x, b.y - a.y))
        let normal = CGVector(dx: -(b.y - a.y) / len, dy: (b.x - a.x) / len)
        var off = rng.gauss() * 0.25
        for w in waves { off += w.amp * sin(2 * .pi * Double(i) / w.period + w.phase) }
        return CGPoint(x: pts[i].x + normal.dx * off, y: pts[i].y + normal.dy * off)
    }
}

// MARK: - Measuring, as the app does

enum Outcome { case reading(FingerSigns), retake, failed }

/// The app's automatic measurement of one photo's outline (CaptureFlowView:
/// cuticle search, the no-dip path, the clear-cuticle check, three signs).
func measure(_ contour: [CGPoint], tip: CGPoint, dip: CGPoint) -> Outcome {
    let silhouette = DetectedSilhouette(boundingBox: .zero, contourPoints: contour, imageSize: CGSize(width: 2400, height: 3200))
    guard let frame = FingerSignsAnalyzer.FingerFrame(tip: tip, dip: dip),
          let result = AngleAnalyzer().analyze(silhouette, dipHint: dip, tipHint: tip) else { return .failed }
    let isNailSide: (CGPoint) -> Bool? = { frame.across($0) > 0 }
    let shown = result.candidates.filter { frame.across($0.inflectionPoint) > 0 }
    guard let marker = shown.first else { return .failed }
    if shown.allSatisfy({ $0.angleDegrees >= 180 }) {
        guard let est = FingerSignsAnalyzer.estimatedCuticle(contour: contour, apex: result.fingertip, tip: tip, dip: dip,
                                                             isNailSide: isNailSide) else { return .failed }
        var s = FingerSignsAnalyzer.measure(contour: contour, tip: tip, dip: dip, cuticle: est, lovibond: 180, isNailSide: isNailSide)
        s.noCuticleDip = true
        s.lovibond = 180
        return .reading(s)
    }
    if let check = CuticleCheck.measure(contour: contour, tip: tip, dip: dip, nailOnPlus: true, reading: marker.angleDegrees),
       !check.passed { return .retake }
    let lovibond = AngleAnalyzer.plausibleRange.contains(marker.angleDegrees) ? marker.angleDegrees : nil
    return .reading(FingerSignsAnalyzer.measure(contour: contour, tip: tip, dip: dip, cuticle: marker.inflectionPoint,
                                                lovibond: lovibond, isNailSide: isNailSide))
}

/// "True" values: the app's definitions at the designed cuticle on the
/// clean outline (how the designs' published values were made).
func truth(_ t: Double, k: Double = 25) -> FingerSigns {
    let outline = blended(t)
    let contour = pixels(outline, k: k)
    let apex = outline.map(\.u).max()!
    let tip = px((apex - 2, 0), k: k), dip = px((0, 0), k: k)
    let silhouette = DetectedSilhouette(boundingBox: .zero, contourPoints: contour, imageSize: CGSize(width: 2400, height: 3200))
    let frame = FingerSignsAnalyzer.FingerFrame(tip: tip, dip: dip)!
    let isNailSide: (CGPoint) -> Bool? = { frame.across($0) > 0 }
    let designed = px((cuticleU, 0), k: k)
    let idx = contour.indices.filter { contour[$0].x > CGFloat(cx) }.min { abs(contour[$0].y - designed.y) < abs(contour[$1].y - designed.y) }!
    var local: Double?
    if let r = AngleAnalyzer().analyze(silhouette, dipHint: dip, tipHint: tip) {
        let step = r.candidates.first { frame.across($0.inflectionPoint) > 0 }?.step ?? 1
        local = AngleAnalyzer().recomputeAngle(points: contour, tipIndex: r.tipIndex, userConfirmedIndex: idx, step: step,
                                               segmentLengthPixels: r.segmentLengthPixels)
    }
    var s = FingerSignsAnalyzer.measure(contour: contour, tip: tip, dip: dip, cuticle: contour[idx], lovibond: local, isNailSide: isNailSide)
    if let l = local, l >= 180 { s.noCuticleDip = true; s.lovibond = 180 }
    return s
}

// MARK: - Results

struct StepResult: Codable {
    var t: Double
    var trueProfile: Double, trueNoDip: Bool, trueHypo: Double, trueRatio: Double
    var appProfile: Double, appNoDipShare: Double, appHypo: Double, appRatio: Double
    var worstProfile: Double, worstHypo: Double, worstRatio: Double
    var typical: Int, measureAgain: Int, worthDiscussing: Int
    var retakes: Int, failed: Int, readings: Int
}

func mean(_ v: [Double]) -> Double { v.isEmpty ? .nan : v.reduce(0, +) / Double(v.count) }

func pastCount(_ s: FingerSigns) -> Int {
    var n = 0
    if s.noCuticleDip || (s.lovibond ?? 0) > SignKind.lovibond.threshold { n += 1 }
    if (s.hyponychial ?? 0) > SignKind.hyponychial.threshold { n += 1 }
    if (s.depthRatio ?? 0) > SignKind.depthRatio.threshold { n += 1 }
    return n
}

/// Rule results for one path.
func judge(_ results: [StepResult], truths: [FingerSigns], label: String) -> Bool {
    var ok = true
    print("\n== \(label): rules")
    for (r, tr) in zip(results, truths) {
        var notes: [String] = []
        // Rule 1
        if r.trueNoDip {
            if r.appNoDipShare < 2.0 / 3 { notes.append(String(format: "rule 1: true no dip, app no dip on %.0f%%", r.appNoDipShare * 100)) }
        } else if abs(r.appProfile - r.trueProfile) > 3 { notes.append(String(format: "rule 1: profile off %.1f", r.appProfile - r.trueProfile)) }
        if abs(r.appHypo - r.trueHypo) > 3 { notes.append(String(format: "rule 1: hyponychial off %.1f", r.appHypo - r.trueHypo)) }
        if abs(r.appRatio - r.trueRatio) > 0.05 { notes.append(String(format: "rule 1: ratio off %.3f", r.appRatio - r.trueRatio)) }
        // Rules 2 and 3
        let past = pastCount(tr)
        if past == 0 && r.worthDiscussing > 0 { notes.append("rule 2: \(r.worthDiscussing) worth discussing on an all-typical step") }
        if past >= 2 && (r.typical + r.measureAgain) > 0 { notes.append("rule 3: \(r.typical + r.measureAgain) not flagged on a 2-of-3 step") }
        print(String(format: "  t=%.1f  %@", r.t, notes.isEmpty ? "ok" : notes.joined(separator: "; ")))
        if !notes.isEmpty { ok = false }
    }
    print("  \(label): \(ok ? "ALL RULES PASS" : "SOME RULES FAIL")")
    return ok
}

func printTable(_ results: [StepResult], label: String) {
    print("\n== \(label)")
    print("  t   | true: profile  hypo   ratio | app: profile (no-dip%)  hypo   ratio | worst err p/h/r      | assessments T / MA / WD | retakes")
    for r in results {
        let tp = r.trueNoDip ? "no dip" : String(format: "%.1f", r.trueProfile)
        print(String(format: "  %.1f | %@ %6.1f %6.3f | %7.1f (%3.0f%%)  %6.1f %6.3f | %4.1f %4.1f %5.3f      | %2d / %2d / %2d            | %d of %d",
                     r.t, tp.padding(toLength: 13, withPad: " ", startingAt: 0) as NSString, r.trueHypo, r.trueRatio,
                     r.appProfile, r.appNoDipShare * 100, r.appHypo, r.appRatio,
                     r.worstProfile, r.worstHypo, r.worstRatio, r.typical, r.measureAgain, r.worthDiscussing, r.retakes, r.readings + r.retakes))
    }
}

/// Collects readings into assessments of 3 and summarises a step.
func summarise(t: Double, truth tr: FingerSigns, groups: [[FingerSigns]], retakes: Int, failed: Int) -> StepResult {
    let all = groups.flatMap { $0 }
    let profiles = all.map { $0.noCuticleDip ? 180 : ($0.lovibond ?? .nan) }.filter { !$0.isNaN }
    let hypos = all.compactMap(\.hyponychial), ratios = all.compactMap(\.depthRatio)
    var counts = [0, 0, 0]
    for g in groups where g.count == 3 {
        switch ClubbingAssessment(readings: g).verdict {
        case .typical: counts[0] += 1
        case .measureAgain: counts[1] += 1
        case .worthDiscussing: counts[2] += 1
        }
    }
    let tp = tr.noCuticleDip ? 180 : (tr.lovibond ?? .nan)
    return StepResult(t: t, trueProfile: tp, trueNoDip: tr.noCuticleDip, trueHypo: tr.hyponychial ?? .nan, trueRatio: tr.depthRatio ?? .nan,
                      appProfile: mean(profiles), appNoDipShare: Double(all.filter(\.noCuticleDip).count) / Double(max(1, all.count)),
                      appHypo: mean(hypos), appRatio: mean(ratios),
                      worstProfile: profiles.map { abs($0 - tp) }.max() ?? .nan, worstHypo: hypos.map { abs($0 - (tr.hyponychial ?? .nan)) }.max() ?? .nan,
                      worstRatio: ratios.map { abs($0 - (tr.depthRatio ?? .nan)) }.max() ?? .nan,
                      typical: counts[0], measureAgain: counts[1], worthDiscussing: counts[2],
                      retakes: retakes, failed: failed, readings: all.count)
}

// MARK: - Geometry path

func runGeometry(json: String?, svg: String?) {
    let truths = steps.map { truth($0) }
    var results: [StepResult] = []
    for (i, t) in steps.enumerated() {
        var rng = LCG(s: 20261127 &+ UInt64(i) &* 977)
        var groups: [[FingerSigns]] = [], retakes = 0, failed = 0
        for scale in [0.85, 1.0, 1.15] {
            let k = 25 * scale
            let outline = blended(t)
            let base = pixels(outline, k: k)
            let apex = outline.map(\.u).max()!
            var current: [FingerSigns] = [], tries = 0, made = 0
            while made < 7 && tries < 60 {
                tries += 1
                let contour = wobble(base, &rng)
                let length = apex * k
                func jitter(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + rng.gauss() * length * 0.03, y: p.y + rng.gauss() * length * 0.03) }
                switch measure(contour, tip: jitter(px((apex - 2, 0), k: k)), dip: jitter(px((0, 0), k: k))) {
                case .reading(let s):
                    current.append(s)
                    if current.count == 3 { groups.append(current); current = []; made += 1 }
                case .retake: retakes += 1
                case .failed: failed += 1
                }
            }
        }
        results.append(summarise(t: t, truth: truths[i], groups: groups, retakes: retakes, failed: failed))
    }
    printTable(results, label: "GEOMETRY PATH (3 sizes, 7 assessments of 3 photos each per size)")
    _ = judge(results, truths: truths, label: "geometry path")
    if let json, let data = try? JSONEncoder().encode(results) { try? data.write(to: URL(fileURLWithPath: json)) }
    if let svg { writeChart(results, to: svg) }
}

// MARK: - Rendered photos

/// A standing model finger (SPEC.md section 10: straight down to
/// u = -36.75 on a 45 x 25 mm base), skin-coloured on a light background,
/// slightly blurred, with sensor-like noise.
func render(_ t: Double, scale: Double, variant: Int, to path: String) {
    let k = 18 * scale
    let width = 2268, height = 4032
    let outline = blended(t, down: -36.75)
    guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return }
    // Image coordinates (y down) like the rest of the pipeline.
    ctx.translateBy(x: 0, y: CGFloat(height)); ctx.scaleBy(x: 1, y: -1)
    ctx.setFillColor(CGColor(srgbRed: 0.95, green: 0.95, blue: 0.93, alpha: 1))
    ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
    let originX = Double(width) / 2, originY = Double(height) * 0.62
    func p(_ q: UV) -> CGPoint { CGPoint(x: originX + q.v * k, y: originY - q.u * k) }
    ctx.setFillColor(CGColor(srgbRed: 0.80, green: 0.60, blue: 0.48, alpha: 1))
    ctx.beginPath()
    ctx.move(to: p(outline[0]))
    for q in outline.dropFirst() { ctx.addLine(to: p(q)) }
    ctx.closePath(); ctx.fillPath()
    // The base.
    ctx.fill(CGRect(x: originX - 22.5 * k, y: originY + 36.75 * k, width: 45 * k, height: 25 * k))
    guard let sharp = ctx.makeImage() else { return }
    var image = CIImage(cgImage: sharp).clampedToExtent().applyingGaussianBlur(sigma: 1.2).cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
    if let noise = CIFilter(name: "CIRandomGenerator")?.outputImage {
        let seeded = noise.transformed(by: CGAffineTransform(translationX: CGFloat(variant * 997), y: CGFloat(variant * 409)))
        let grain = seeded.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 0.03, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: 0.03, z: 0, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 0.03, w: 0), "inputBiasVector": CIVector(x: -0.015, y: -0.015, z: -0.015, w: 0)])
        image = grain.applyingFilter("CIAdditionCompositing", parameters: [kCIInputBackgroundImageKey: image])
            .cropped(to: CGRect(x: 0, y: 0, width: width, height: height))
    }
    let context = CIContext()
    guard let out = context.createCGImage(image, from: CGRect(x: 0, y: 0, width: width, height: height)),
          let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
    CGImageDestinationAddImage(dest, out, nil)
    CGImageDestinationFinalize(dest)
}

func runRender(_ folder: String) {
    try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
    var count = 0
    for (i, t) in steps.enumerated() {
        for (j, scale) in [0.85, 1.0, 1.15].enumerated() {
            for v in 0..<3 {
                render(t, scale: scale, variant: i * 9 + j * 3 + v,
                       to: (folder as NSString).appendingPathComponent(String(format: "step%02d-size%d-v%d.png", i, j, v)))
                count += 1
            }
        }
    }
    print("rendered \(count) photos into \(folder)")
}

/// Reads photo-lab's printed results for the rendered photos.
func runRendered(_ folder: String, log: String) {
    guard let text = try? String(contentsOfFile: log, encoding: .utf8) else { print("can't read \(log)"); return }
    var current = ""
    var byName: [String: Outcome] = [:]
    for line in text.split(whereSeparator: \.isNewline).map(String.init) {
        if line.hasPrefix("== ") { current = String(line.dropFirst(3).split(separator: " ")[0]); byName[current] = .failed; continue }
        if line.contains("unclear cuticle fold") { byName[current] = .retake }
        if line.hasPrefix("  app: profile"), case .failed? = byName[current] {
            // "  app: profile 168.1°  hyponychial 178.8°  depth ratio 0.830" or "profile no dip (180+) ..."
            var s = FingerSigns()
            if line.contains("no dip") { s.noCuticleDip = true; s.lovibond = 180 }
            let numbers = line.replacingOccurrences(of: "(180+)", with: "").components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted)
                .compactMap { Double($0) }
            if s.noCuticleDip, numbers.count >= 2 { s.hyponychial = numbers[numbers.count - 2]; s.depthRatio = numbers[numbers.count - 1] }
            else if numbers.count >= 3 { s.lovibond = numbers[0]; s.hyponychial = numbers[1]; s.depthRatio = numbers[2] }
            byName[current] = .reading(s)
        }
    }
    let truths = steps.map { truth($0) }
    var results: [StepResult] = []
    for (i, t) in steps.enumerated() {
        var groups: [[FingerSigns]] = [], retakes = 0, failed = 0
        for j in 0..<3 {
            var g: [FingerSigns] = []
            for v in 0..<3 {
                switch byName[String(format: "step%02d-size%d-v%d", i, j, v)] {
                case .reading(let s)?: g.append(s)
                case .retake?: retakes += 1
                default: failed += 1
                }
            }
            if !g.isEmpty { groups.append(g) }
        }
        results.append(summarise(t: t, truth: truths[i], groups: groups, retakes: retakes, failed: failed))
    }
    printTable(results, label: "RENDERED PHOTOS (Apple Vision model-finger path; 3 sizes x 3 photos per step)")
    _ = judge(results, truths: truths, label: "rendered path (reported, not pass/fail)")
    print("\nfailed to measure: " + results.map { "t=\(String(format: "%.1f", $0.t)): \($0.failed)" }.joined(separator: ", "))
}

// MARK: - Chart

func writeChart(_ results: [StepResult], to path: String) {
    let w = 640.0, h = 300.0, left = 56.0, right = 20.0, top = 24.0, bottom = 44.0
    let lo = 150.0, hi = 215.0
    func x(_ t: Double) -> Double { left + t * (w - left - right) }
    func y(_ v: Double) -> Double { top + (hi - min(max(v, lo), hi)) / (hi - lo) * (h - top - bottom) }
    var svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(Int(w)) \(Int(h))\" font-family=\"-apple-system, Helvetica, Arial\" font-size=\"11\">\n"
    svg += "<rect width=\"100%\" height=\"100%\" fill=\"#ffffff\"/>\n"
    for v in stride(from: 150.0, through: 210.0, by: 10) {
        svg += "<line x1=\"\(left)\" x2=\"\(w - right)\" y1=\"\(y(v))\" y2=\"\(y(v))\" stroke=\"#e5e5ea\"/><text x=\"\(left - 6)\" y=\"\(y(v) + 4)\" text-anchor=\"end\" fill=\"#636366\">\(Int(v))°</text>\n"
    }
    for (limit, name) in [(176.0, "nail angle limit 176°"), (192.0, "fingertip angle limit 192°")] {
        svg += "<line x1=\"\(left)\" x2=\"\(w - right)\" y1=\"\(y(limit))\" y2=\"\(y(limit))\" stroke=\"#636366\" stroke-dasharray=\"4 3\"/><text x=\"\(w - right)\" y=\"\(y(limit) - 4)\" text-anchor=\"end\" fill=\"#636366\">\(name)</text>\n"
    }
    func series(_ values: [Double], color: String, dashed: Bool) -> String {
        let pts = zip(results, values).map { "\(x($0.t)),\(y($1))" }.joined(separator: " ")
        return "<polyline points=\"\(pts)\" fill=\"none\" stroke=\"\(color)\" stroke-width=\"2\"\(dashed ? " stroke-dasharray=\"5 4\"" : "")/>\n"
    }
    svg += series(results.map(\.trueProfile), color: "#0D6E84", dashed: true)
    svg += series(results.map(\.appProfile), color: "#0D6E84", dashed: false)
    svg += series(results.map(\.trueHypo), color: "#5856D6", dashed: true)
    svg += series(results.map(\.appHypo), color: "#5856D6", dashed: false)
    for r in results {
        let total = Double(max(1, r.typical + r.measureAgain + r.worthDiscussing))
        let color = r.worthDiscussing > 0 && Double(r.worthDiscussing) / total >= 0.5 ? "#B93C0B" : (r.measureAgain > 0 ? "#945500" : "#087A4B")
        svg += "<circle cx=\"\(x(r.t))\" cy=\"\(h - bottom + 16)\" r=\"5\" fill=\"\(color)\"/>\n"
        svg += "<text x=\"\(x(r.t))\" y=\"\(h - 4)\" text-anchor=\"middle\" fill=\"#636366\">\(String(format: "%.1f", r.t))</text>\n"
    }
    svg += "<text x=\"\(left)\" y=\"14\" fill=\"#000\">Teal: nail angle. Indigo: fingertip angle. Dashed: designed. Solid: measured by the app.</text>\n"
    svg += "<text x=\"\(left)\" y=\"\(h - bottom + 2)\" fill=\"#636366\">Most common result: green typical, amber measure again, orange worth discussing</text>\n"
    svg += "</svg>\n"
    try? svg.write(toFile: path, atomically: true, encoding: .utf8)
}

// MARK: - Entry

var args = Array(CommandLine.arguments.dropFirst())
func option(_ flag: String) -> String? {
    guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
    defer { args.removeSubrange(i...i + 1) }
    return args[i + 1]
}
let jsonOut = option("--json"), svgOut = option("--svg")
switch args.first {
case "geometry": runGeometry(json: jsonOut, svg: svgOut)
case "render": runRender(args.count > 1 ? args[1] : "ladder-renders")
case "rendered": runRendered(args.count > 1 ? args[1] : "ladder-renders", log: args.count > 2 ? args[2] : "log.txt")
case "truth":
    for t in steps {
        let s = truth(t)
        print(String(format: "t=%.1f  profile %@  hyponychial %.1f  ratio %.3f", t, s.noCuticleDip ? "no dip" : String(format: "%.1f", s.lovibond ?? .nan),
                     s.hyponychial ?? .nan, s.depthRatio ?? .nan))
    }
default:
    print("usage: clubbing-ladder truth | geometry [--json f] [--svg f] | render <folder> | rendered <folder> <photo-lab log>")
}
