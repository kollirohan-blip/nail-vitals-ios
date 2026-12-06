// accuracy-lab: tries measurement methods on every saved capture, and on
// synthetic fingers with known angles, without re-running Vision.
//   1. photo-lab <capture folders> --dump <cache> --no-annotated
//   2. ./build.sh && ./accuracy-lab real <cache folders...>
//      ./accuracy-lab synth
// The outlines in the cache come from the app's own pipeline, so a method
// that does better here does better on the same photos in the app.

import CoreGraphics
import Foundation

// MARK: - Cached captures

struct Capture {
    var name = "", dataset = "", participant = "-", hand = "-"
    var contour: [CGPoint] = []
    var tip = CGPoint.zero, dip = CGPoint.zero
    var nailOnPlus: Bool?
    var fill: Double?, tilt: Double?, dipFlexion: Double?, pipFlexion: Double?, knuckleSpread: Double?
    var sharpness: Double?, contrast: Double?
    var blurry = false, turned = false, noDip = false, cropped = false
    var v1Angle: Double?, v1Point: CGPoint?
    var confirmed: Double?
    var hyponychial: Double?, depthRatio: Double?
    var truthCuticle: CGPoint?
    var labels: [String: [String: CGPoint]] = [:]
    var time = Date.distantPast
    var day: String { String(name.prefix(8)) }
    /// Passes the app's own checks and has a method-1 reading with a dip.
    var usable: Bool { !blurry && !turned && !noDip && v1Angle != nil && nailOnPlus != nil }
    /// Also passes the checks the app added on Oct 11 (finger straight,
    /// plain background), which older captures were taken without.
    var gated: Bool {
        usable && (dipFlexion.map { HandLandmarks.straightDipFlexion.contains($0) } ?? true)
            && (pipFlexion.map { HandLandmarks.straightPipFlexion.contains($0) } ?? true)
            && (contrast.map { $0 >= BackgroundContrast.minimum } ?? true)
    }
}

func loadCaptures(_ folders: [String]) -> [Capture] {
    var byName: [String: Capture] = [:]
    let stamp = DateFormatter(); stamp.dateFormat = "yyyyMMdd-HHmmss"
    for folder in folders {
        let files = ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).filter { $0.hasSuffix(".json") }
        for file in files.sorted() {
            guard let data = try? Data(contentsOf: URL(fileURLWithPath: folder + "/" + file)),
                  let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { continue }
            func point(_ key: String) -> CGPoint? {
                guard let v = j[key] as? [Double], v.count == 2 else { return nil }
                return CGPoint(x: v[0], y: v[1])
            }
            var c = Capture()
            c.name = j["name"] as? String ?? file
            c.dataset = URL(fileURLWithPath: folder).lastPathComponent
            c.participant = j["participant"] as? String ?? "-"
            c.hand = j["measuredHand"] as? String ?? "-"
            let flat = j["contour"] as? [Double] ?? []
            c.contour = stride(from: 0, to: flat.count - 1, by: 2).map { CGPoint(x: flat[$0], y: flat[$0 + 1]) }
            guard let tip = point("tip"), let dip = point("dip") else { continue }
            c.tip = tip; c.dip = dip
            c.nailOnPlus = j["nailOnPlus"] as? Bool
            c.fill = j["fill"] as? Double; c.tilt = j["tilt"] as? Double
            c.dipFlexion = j["dipFlexion"] as? Double; c.pipFlexion = j["pipFlexion"] as? Double
            c.knuckleSpread = j["knuckleSpread"] as? Double
            c.sharpness = j["sharpness"] as? Double; c.contrast = j["contrast"] as? Double
            c.blurry = j["blurry"] as? Bool ?? false; c.turned = j["turned"] as? Bool ?? false
            c.noDip = j["noDip"] as? Bool ?? false; c.cropped = j["cropped"] as? Bool ?? false
            if let auto = j["auto"] as? [String: Any] {
                c.v1Angle = auto["angle"] as? Double
                if let x = auto["x"] as? Double, let y = auto["y"] as? Double { c.v1Point = CGPoint(x: x, y: y) }
            }
            c.confirmed = j["confirmedAngle"] as? Double
            if let s = j["signs"] as? [String: Any] { c.hyponychial = s["hyponychial"] as? Double; c.depthRatio = s["depthRatio"] as? Double }
            c.truthCuticle = point("truthCuticle")
            if let labels = j["labels"] as? [String: [String: [Double]]] {
                c.labels = labels.mapValues { $0.compactMapValues { $0.count == 2 ? CGPoint(x: $0[0], y: $0[1]) : nil } }
            }
            c.time = stamp.date(from: String(c.name.prefix(15))) ?? .distantPast
            // The same capture can sit in more than one folder; keep the one
            // measured on the crop outline (what the app uses now).
            if let old = byName[c.name], old.cropped, !c.cropped { continue }
            byName[c.name] = c
        }
    }
    return byName.values.sorted { $0.name < $1.name }
}

// MARK: - Small statistics

func mean(_ v: [Double]) -> Double { v.isEmpty ? .nan : v.reduce(0, +) / Double(v.count) }
func sd(_ v: [Double]) -> Double {
    guard v.count > 1 else { return .nan }
    let m = mean(v)
    return (v.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(v.count - 1)).squareRoot()
}
func median(_ v: [Double]) -> Double {
    guard !v.isEmpty else { return .nan }
    let s = v.sorted(), m = s.count / 2
    return s.count % 2 == 1 ? s[m] : (s[m - 1] + s[m]) / 2
}
/// Pooled within-group SD: sqrt(sum of squared deviations from each group's
/// own mean / (n - groups)), over groups with 2 or more values.
func pooledSD(_ groups: [[Double]]) -> (sd: Double, n: Int, groups: Int) {
    var ss = 0.0, n = 0, g = 0
    for values in groups where values.count >= 2 {
        let m = mean(values)
        ss += values.reduce(0) { $0 + ($1 - m) * ($1 - m) }
        n += values.count; g += 1
    }
    return (n > g ? (ss / Double(n - g)).squareRoot() : .nan, n, g)
}

/// Solves the small symmetric system A x = b (Gaussian elimination with
/// pivoting); nil when it has no stable answer.
func solve(_ a: [[Double]], _ b: [Double]) -> [Double]? {
    let n = b.count
    var m = a, r = b
    for col in 0..<n {
        var pivot = col
        for row in (col + 1)..<max(col + 1, n) where abs(m[row][col]) > abs(m[pivot][col]) { pivot = row }
        guard abs(m[pivot][col]) > 1e-12 else { return nil }
        m.swapAt(col, pivot); r.swapAt(col, pivot)
        for row in (col + 1)..<max(col + 1, n) {
            let f = m[row][col] / m[col][col]
            if f == 0 { continue }
            for k in col..<n { m[row][k] -= f * m[col][k] }
            r[row] -= f * r[col]
        }
    }
    var x = [Double](repeating: 0, count: n)
    for row in stride(from: n - 1, through: 0, by: -1) {
        var s = r[row]
        for k in (row + 1)..<max(row + 1, n) { s -= m[row][k] * x[k] }
        x[row] = s / m[row][row]
    }
    return x
}

/// Weighted least squares for y = sum(coef[k] * basis[k](x)).
func leastSquares(rows: [[Double]], y: [Double], w: [Double]? = nil) -> (coef: [Double], rss: Double)? {
    guard let k = rows.first?.count, rows.count > k else { return nil }
    var ata = [[Double]](repeating: [Double](repeating: 0, count: k), count: k), aty = [Double](repeating: 0, count: k)
    for (i, row) in rows.enumerated() {
        let wi = w?[i] ?? 1
        if wi == 0 { continue }
        for p in 0..<k {
            aty[p] += wi * row[p] * y[i]
            for q in p..<k { ata[p][q] += wi * row[p] * row[q] }
        }
    }
    for p in 0..<k { for q in 0..<p { ata[p][q] = ata[q][p] } }
    guard let coef = solve(ata, aty) else { return nil }
    var rss = 0.0
    for (i, row) in rows.enumerated() {
        var fit = 0.0
        for p in 0..<k { fit += coef[p] * row[p] }
        rss += (w?[i] ?? 1) * (y[i] - fit) * (y[i] - fit)
    }
    return (coef, rss)
}

// MARK: - The nail-side profile as a height curve

/// The nail side of the finger as heights above the finger's axis, sampled
/// evenly along it. Level 0 is the DIP joint; levels grow toward the tip.
struct DorsalProfile {
    let levels: [Double]    // px along the axis
    let heights: [Double]   // px outward from the axis
    let points: [CGPoint]
    /// Along-axis distance from the DIP joint to the outline's apex.
    let reach: Double
    let step: Double

    init?(contour: [CGPoint], tip: CGPoint, dip: CGPoint, nailOnPlus: Bool, samples: Int = 400) {
        guard let frame = FingerSignsAnalyzer.FingerFrame(tip: tip, dip: dip), contour.count > 20 else { return nil }
        let side: CGFloat = nailOnPlus ? 1 : -1
        let length = frame.length
        var apex = -CGFloat.infinity
        for p in contour where hypot(p.x - tip.x, p.y - tip.y) <= length * 0.6 { apex = max(apex, frame.along(p)) }
        guard apex > length * 0.5 else { return nil }
        let reachPx = Double(apex), stepPx = Double(apex) / Double(samples)
        var ls: [Double] = [], hs: [Double] = [], ps: [CGPoint] = []
        var level = -0.25 * reachPx
        while level < reachPx - stepPx {
            let at = level
            level += stepPx
            guard let p = FingerSignsAnalyzer.edgePoint(contour, frame, at: CGFloat(at), side: side) else {
                if ls.isEmpty { continue } else { break }
            }
            let h = Double(frame.across(p) * side)
            if let last = hs.last, abs(h - last) > reachPx * 0.08 {
                if at < 0 { ls = []; hs = []; ps = []; continue } else { break }
            }
            ls.append(at); hs.append(h); ps.append(p)
        }
        guard ls.count > 50 else { return nil }
        reach = reachPx; step = stepPx
        self.levels = ls; self.heights = hs; self.points = ps
    }

    func index(atLevel level: Double) -> Int {
        min(levels.count - 1, max(0, Int(((level - levels[0]) / step).rounded())))
    }
}

// MARK: - Methods

struct Reading {
    var angle: Double
    /// Where the cuticle was placed, as a share of the DIP-to-apex reach.
    var cuticleLevel: Double
    var point: CGPoint
}

enum Methods {
    /// The outside angle at a kink, from the slopes either side of it.
    static func angle(skinSlope: Double, nailSlope: Double) -> Double {
        180 - (atan(nailSlope) - atan(skinSlope)) * 180 / .pi
    }

    /// A straight least-squares line through profile samples lo...hi;
    /// returns its slope and RMS residual.
    static func line(_ p: DorsalProfile, _ lo: Int, _ hi: Int) -> (slope: Double, rms: Double)? {
        guard hi - lo >= 4 else { return nil }
        let x0 = p.levels[lo]
        let rows = (lo...hi).map { [1, p.levels[$0] - x0] }
        guard let fit = leastSquares(rows: rows, y: Array(p.heights[lo...hi])) else { return nil }
        return (fit.coef[1], (fit.rss / Double(hi - lo + 1)).squareRoot())
    }

    /// Method-1 style reading at a given cuticle: straight fits over
    /// `window` (a share of the reach) either side, leaving out `gap`.
    static func local(_ p: DorsalProfile, at k: Int, window: Double, gap: Double = 0) -> Double? {
        let w = max(5, Int((window * p.reach / p.step).rounded())), g = Int((gap * p.reach / p.step).rounded())
        guard k - w >= 0, k + w < p.levels.count,
              let skin = line(p, k - w, k - g), let nail = line(p, k + g, k + w) else { return nil }
        return angle(skinSlope: skin.slope, nailSlope: nail.slope)
    }

    /// Two smooth pieces joined at sample k, fitted to samples lo...hi.
    /// `degree` 1 = straight pieces, 2 = each may curve. Returns the slopes
    /// at the join and the fit's residual sum of squares.
    static func twoPiece(_ p: DorsalProfile, lo: Int, hi: Int, k: Int, degree: Int,
                         weights: [Double]? = nil) -> (skinSlope: Double, nailSlope: Double, rss: Double, coef: [Double])? {
        let c = p.levels[k], scale = p.reach
        var rows: [[Double]] = []
        rows.reserveCapacity(hi - lo + 1)
        for i in lo...hi {
            let u = (p.levels[i] - c) / scale
            let a = min(u, 0), b = max(u, 0)
            rows.append(degree == 1 ? [1, a, b] : [1, a, a * a, b, b * b])
        }
        let y = (lo...hi).map { p.heights[$0] / scale }
        guard let fit = leastSquares(rows: rows, y: y, w: weights) else { return nil }
        let skin = fit.coef[1], nail = degree == 1 ? fit.coef[2] : fit.coef[3]
        return (skin, nail, fit.rss, fit.coef)
    }

    struct Settings {
        /// The stretch of profile the join is searched in and fitted to,
        /// as shares of the reach from the DIP joint.
        var fitFrom = 0.05, fitTo = 0.88
        /// Where the cuticle may be (method 1's band: 0.25-0.65 of the
        /// reach back from the apex).
        var searchFrom = 0.35, searchTo = 0.75
        var degree = 2
        var robust = true
    }

    /// Finds the cuticle as the join of the best two-piece fit, and the
    /// angle between the two pieces there.
    static func joined(_ p: DorsalProfile, _ s: Settings = Settings()) -> Reading? {
        let lo = p.index(atLevel: s.fitFrom * p.reach), hi = p.index(atLevel: s.fitTo * p.reach)
        let k0 = p.index(atLevel: s.searchFrom * p.reach), k1 = p.index(atLevel: s.searchTo * p.reach)
        guard hi - lo > 40, k0 > lo + 8, k1 < hi - 8, k0 < k1 else { return nil }
        var best: (k: Int, rss: Double)?
        for k in k0...k1 {
            guard let fit = twoPiece(p, lo: lo, hi: hi, k: k, degree: s.degree) else { continue }
            if best == nil || fit.rss < best!.rss { best = (k, fit.rss) }
        }
        guard let best, var fit = twoPiece(p, lo: lo, hi: hi, k: best.k, degree: s.degree) else { return nil }
        if s.robust {
            // Down-weight samples far from the fit (a hangnail, a wrinkle).
            for _ in 0..<3 {
                let c = p.levels[best.k], scale = p.reach
                var residuals: [Double] = []
                for i in lo...hi {
                    let u = (p.levels[i] - c) / scale, a = min(u, 0), b = max(u, 0)
                    let row = s.degree == 1 ? [1, a, b] : [1, a, a * a, b, b * b]
                    var value = 0.0
                    for (q, coef) in fit.coef.enumerated() { value += coef * row[q] }
                    residuals.append(p.heights[i] / scale - value)
                }
                let spread = 1.4826 * median(residuals.map { abs($0) })
                guard spread > 0 else { break }
                let cut = 4.685 * spread
                let weights = residuals.map { r -> Double in
                    let t = r / cut
                    return abs(t) >= 1 ? 0 : (1 - t * t) * (1 - t * t)
                }
                guard let again = twoPiece(p, lo: lo, hi: hi, k: best.k, degree: s.degree, weights: weights) else { break }
                fit = again
            }
        }
        return Reading(angle: angle(skinSlope: fit.skinSlope, nailSlope: fit.nailSlope),
                       cuticleLevel: p.levels[best.k] / p.reach, point: p.points[best.k])
    }
}

extension Methods {
    /// The reading method 1's definition gives with the cuticle at each
    /// sample in the search band: straight fits over `window` either side.
    static func curve(_ p: DorsalProfile, window: Double, from: Double = 0.35, to: Double = 0.75) -> (k0: Int, values: [Double]) {
        let k0 = p.index(atLevel: from * p.reach), k1 = p.index(atLevel: to * p.reach)
        guard k0 < k1 else { return (k0, []) }
        return (k0, (k0...k1).map { local(p, at: $0, window: window) ?? .nan })
    }

    enum Valley { case lowest, vertex, centroid }

    /// Places the cuticle at the bottom of the dip in `locate` (one or more
    /// window sizes, averaged), then reads the angle there at `read`.
    static func valley(_ p: DorsalProfile, locate: [Double] = [0.12], read: [Double] = [0.12], how: Valley = .lowest) -> Reading? {
        let curves = locate.map { curve(p, window: $0) }
        guard let first = curves.first, !first.values.isEmpty else { return nil }
        let n = first.values.count
        var avg = [Double](repeating: 0, count: n)
        for i in 0..<n {
            let v = curves.map { $0.values[i] }
            avg[i] = v.contains(where: \.isNaN) ? .nan : v.reduce(0, +) / Double(v.count)
        }
        guard let lowest = avg.indices.filter({ !avg[$0].isNaN }).min(by: { avg[$0] < avg[$1] }) else { return nil }
        var at = Double(lowest), vertexValue: Double?
        switch how {
        case .lowest: break
        case .vertex:
            // A parabola through the curve near its lowest point; its
            // bottom is steadier than the single lowest sample.
            let half = max(3, Int(0.04 * p.reach / p.step))
            let lo = max(0, lowest - half), hi = min(n - 1, lowest + half)
            let idx = (lo...hi).filter { !avg[$0].isNaN }
            if idx.count >= 5, let fit = leastSquares(rows: idx.map { [1, Double($0 - lowest), Double(($0 - lowest) * ($0 - lowest))] }, y: idx.map { avg[$0] }),
               fit.coef[2] > 0 {
                let shift = -fit.coef[1] / (2 * fit.coef[2])
                if abs(shift) <= Double(half) {
                    at = Double(lowest) + shift
                    vertexValue = fit.coef[0] - fit.coef[1] * fit.coef[1] / (4 * fit.coef[2])
                }
            }
        case .centroid:
            let floor = avg[lowest], depth = 3.0
            var sw = 0.0, sx = 0.0
            // Only the dip the lowest point sits in.
            var lo = lowest, hi = lowest
            while lo > 0, !avg[lo - 1].isNaN, avg[lo - 1] < floor + depth { lo -= 1 }
            while hi < n - 1, !avg[hi + 1].isNaN, avg[hi + 1] < floor + depth { hi += 1 }
            for i in lo...hi { let w = floor + depth - avg[i]; sw += w; sx += w * Double(i) }
            if sw > 0 { at = sx / sw }
        }
        let k = first.k0 + Int(at.rounded())
        let values = read.compactMap { local(p, at: k, window: $0) }
        guard !values.isEmpty else { return nil }
        var angle = values.reduce(0, +) / Double(values.count)
        if how == .vertex, let vertexValue, locate == read { angle = vertexValue }
        return Reading(angle: angle, cuticleLevel: p.levels[min(p.levels.count - 1, max(0, k))] / p.reach, point: p.points[min(p.points.count - 1, max(0, k))])
    }

    /// Method 1 itself (the app's AngleAnalyzer) on any outline.
    static func method1(contour: [CGPoint], tip: CGPoint, dip: CGPoint, nailOnPlus: Bool, imageSize: CGSize = CGSize(width: 3024, height: 4032)) -> Reading? {
        guard let frame = FingerSignsAnalyzer.FingerFrame(tip: tip, dip: dip),
              let result = AngleAnalyzer().analyze(DetectedSilhouette(boundingBox: .zero, contourPoints: contour, imageSize: imageSize),
                                                   dipHint: dip, tipHint: tip) else { return nil }
        let side: CGFloat = nailOnPlus ? 1 : -1
        guard let c = result.candidates.first(where: { frame.across($0.inflectionPoint) * side > 0 }) else { return nil }
        let reach = Double(frame.along(result.fingertip))
        return Reading(angle: c.angleDegrees, cuticleLevel: Double(frame.along(c.inflectionPoint)) / reach, point: c.inflectionPoint)
    }
}

/// Finger thickness at a level, from the outline (both edges).
func thickness(_ contour: [CGPoint], tip: CGPoint, dip: CGPoint, atLevel level: Double) -> Double? {
    guard let frame = FingerSignsAnalyzer.FingerFrame(tip: tip, dip: dip),
          let a = FingerSignsAnalyzer.edgePoint(contour, frame, at: CGFloat(level), side: 1),
          let b = FingerSignsAnalyzer.edgePoint(contour, frame, at: CGFloat(level), side: -1) else { return nil }
    return Double(hypot(a.x - b.x, a.y - b.y))
}

// MARK: - Real captures

func sessions(_ captures: [Capture]) -> [[Capture]] {
    var result: [[Capture]] = []
    let groups = Dictionary(grouping: captures) { $0.participant + "|" + $0.hand }
    for (_, list) in groups.sorted(by: { $0.key < $1.key }) {
        var current: [Capture] = []
        for c in list.sorted(by: { $0.time < $1.time }) {
            if let last = current.last, c.time.timeIntervalSince(last.time) > 240 { result.append(current); current = [] }
            current.append(c)
        }
        if !current.isEmpty { result.append(current) }
    }
    return result
}

struct Column {
    let name: String
    let value: (Capture, DorsalProfile) -> Double?
}

func runReal(_ folders: [String], verbose: Bool) {
    let all = loadCaptures(folders)
    print("captures: \(all.count) unique, \(all.filter(\.usable).count) pass the app's checks with a method-1 reading")

    var profiles: [String: DorsalProfile] = [:]
    for c in all {
        guard let side = c.nailOnPlus else { continue }
        profiles[c.name] = DorsalProfile(contour: c.contour, tip: c.tip, dip: c.dip, nailOnPlus: side)
    }
    print("profiles built: \(profiles.count)")

    let columns: [Column] = [
        Column(name: "m1") { c, _ in c.v1Angle },
        Column(name: "low12") { _, p in Methods.valley(p)?.angle },
        Column(name: "vtx12") { _, p in Methods.valley(p, how: .vertex)?.angle },
        Column(name: "cen12") { _, p in Methods.valley(p, how: .centroid)?.angle },
        Column(name: "low16>12") { _, p in Methods.valley(p, locate: [0.16], read: [0.12])?.angle },
        Column(name: "cen16>12") { _, p in Methods.valley(p, locate: [0.16], read: [0.12], how: .centroid)?.angle },
        Column(name: "cenMS>12") { _, p in Methods.valley(p, locate: [0.10, 0.13, 0.16], read: [0.12], how: .centroid)?.angle },
        Column(name: "cenMS>MS") { _, p in Methods.valley(p, locate: [0.10, 0.13, 0.16], read: [0.10, 0.12, 0.14], how: .centroid)?.angle },
        Column(name: "cen16>16") { _, p in Methods.valley(p, locate: [0.16], read: [0.16], how: .centroid)?.angle },
        Column(name: "vtxMS") { _, p in Methods.valley(p, locate: [0.10, 0.12, 0.14], read: [0.10, 0.12, 0.14], how: .vertex)?.angle },
        Column(name: "vtxWide") { _, p in Methods.valley(p, locate: [0.12, 0.14, 0.16], read: [0.12, 0.14, 0.16], how: .vertex)?.angle },
        Column(name: "vtxT") { c, p in
            // Window sizes set by the finger's own thickness (from the
            // outline) instead of hand pose's joint spacing.
            guard let t = thickness(c.contour, tip: c.tip, dip: c.dip, atLevel: 0.5 * p.reach) else { return nil }
            let w = [0.20, 0.24, 0.28].map { $0 * t / p.reach }
            return Methods.valley(p, locate: w, read: w, how: .vertex)?.angle
        },
        Column(name: "lowT") { c, p in
            guard let t = thickness(c.contour, tip: c.tip, dip: c.dip, atLevel: 0.5 * p.reach) else { return nil }
            return Methods.valley(p, locate: [0.24 * t / p.reach], read: [0.24 * t / p.reach])?.angle
        },
    ]
    let chosenName = "cenMS>12"
    let locators: [(String, (Capture, DorsalProfile) -> Double?)] = [
        ("m1", { c, p in
            guard let q = c.v1Point, let f = FingerSignsAnalyzer.FingerFrame(tip: c.tip, dip: c.dip) else { return nil }
            return Double(f.along(q)) / p.reach }),
        ("low12", { _, p in Methods.valley(p)?.cuticleLevel }),
        ("cen12", { _, p in Methods.valley(p, how: .centroid)?.cuticleLevel }),
        ("cen16", { _, p in Methods.valley(p, locate: [0.16], how: .centroid)?.cuticleLevel }),
        ("cenMS", { _, p in Methods.valley(p, locate: [0.10, 0.13, 0.16], how: .centroid)?.cuticleLevel }),
        ("vtxMS", { _, p in Methods.valley(p, locate: [0.10, 0.12, 0.14], how: .vertex)?.cuticleLevel }),
    ]
    _ = chosenName

    func values(_ col: Column, _ list: [Capture]) -> [Double] {
        list.compactMap { c in profiles[c.name].flatMap { col.value(c, $0) } }
    }

    for (title, keep) in [("ALL DAYS", { (_: Capture) in true }),
                          ("ALL DAYS, TODAY'S CHECKS APPLIED", { (c: Capture) in c.gated }),
                          ("CHOOSING SET, TODAY'S CHECKS", { (c: Capture) in c.gated && c.day <= "20261005" }),
                          ("HELD BACK, TODAY'S CHECKS", { (c: Capture) in c.gated && c.day > "20261005" }),
                          ("CHOOSING SET (to Oct 5)", { (c: Capture) in c.day <= "20261005" }),
                          ("HELD BACK (Oct 6 on)", { (c: Capture) in c.day > "20261005" })] as [(String, (Capture) -> Bool)] {
        let usable = all.filter { $0.usable && keep($0) && profiles[$0.name] != nil }
        let sits = sessions(usable)
        print("\n== \(title): \(usable.count) readings, \(sits.count) sittings, \(sits.filter { $0.count >= 2 }.count) with repeats")
        print("method     n   mean    within-sitting SD (n, sittings)   day-to-day SD of sitting middles [P1 right] (n)")
        // Is a method's spread really smaller than method 1's, or within
        // chance? Re-draw the sittings 2,000 times and compare each time.
        func ratioInterval(_ col: Column) -> (lo: Double, hi: Double) {
            var seed: UInt64 = 7
            func pick(_ n: Int) -> Int { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return Int((seed >> 33) % UInt64(n)) }
            let repeatSits = sits.filter { $0.count >= 2 }
            guard repeatSits.count >= 4 else { return (.nan, .nan) }
            let a = repeatSits.map { values(col, $0) }, b = repeatSits.map { values(columns[0], $0) }
            var ratios: [Double] = []
            for _ in 0..<2000 {
                let draw = (0..<repeatSits.count).map { _ in pick(repeatSits.count) }
                let r = pooledSD(draw.map { a[$0] }).sd / pooledSD(draw.map { b[$0] }).sd
                if r.isFinite { ratios.append(r) }
            }
            ratios.sort()
            guard ratios.count > 100 else { return (.nan, .nan) }
            return (ratios[Int(Double(ratios.count) * 0.025)], ratios[Int(Double(ratios.count) * 0.975)])
        }
        for col in columns {
            let per = sits.map { values(col, $0) }
            let pooled = pooledSD(per)
            let p1 = sits.filter { $0[0].participant == "P1" && $0.count >= 2 }.map { median(values(col, $0)) }.filter { !$0.isNaN }
            let allValues = per.flatMap { $0 }
            let ci = ratioInterval(col)
            print(String(format: "%-9@ %3d  %6.2f   %5.2f (%d, %d)   spread vs m1: x%.2f to x%.2f        %5.2f (%d)",
                         col.name as NSString, allValues.count, mean(allValues), pooled.sd, pooled.n, pooled.groups, ci.lo, ci.hi, sd(p1), p1.count))
        }
    }

    // How steadily each method places the cuticle: the distance from the
    // outline's apex back to the cuticle, in finger thicknesses there. Both
    // come from the outline alone, so hand pose's joint jitter cancels.
    do {
        let usable = all.filter { $0.usable && profiles[$0.name] != nil }
        let sits = sessions(usable)
        print("\n== WHERE THE CUTICLE IS PLACED (apex-to-cuticle distance / finger thickness there; all days)")
        print("locator   mean   within-sitting SD (as % of the mean)")
        for (name, locate) in locators {
            let per: [[Double]] = sits.map { sit in
                sit.compactMap { c -> Double? in
                    guard let p = profiles[c.name], let level = locate(c, p),
                          let t = thickness(c.contour, tip: c.tip, dip: c.dip, atLevel: level * p.reach), t > 0 else { return nil }
                    return (1 - level) * p.reach / t
                }
            }
            let pooled = pooledSD(per), m = mean(per.flatMap { $0 })
            print(String(format: "%-8@ %5.3f   %.4f (%.1f%%)", name as NSString, m, pooled.sd, pooled.sd / m * 100))
        }
    }

    // Against hand-placed points: the angle a person's three dots give.
    print("\n== HAND LABELS (angle from the labeller's nail, cuticle and skin dots)")
    for c in all where !c.labels.isEmpty {
        guard let p = profiles[c.name] else { continue }
        for (who, pts) in c.labels.sorted(by: { $0.key < $1.key }) {
            guard let nail = pts["nail"], let cut = pts["cuticle"], let skin = pts["skin"] else { continue }
            func snap(_ q: CGPoint) -> CGPoint {
                let nearest = c.contour.min { hypot($0.x - q.x, $0.y - q.y) < hypot($1.x - q.x, $1.y - q.y) }!
                return hypot(nearest.x - q.x, nearest.y - q.y) < 40 ? nearest : q
            }
            let human = AngleAnalyzer.outsideAngle(nailPoint: snap(nail), cuticle: snap(cut), skinPoint: snap(skin)) { q in
                MaskGeometry.contains(c.contour, q)
            } ?? .nan
            var line = String(format: "%@ %@ label(on edge) %.1f |", c.name, who, human)
            for col in columns { line += String(format: " %@ %.1f", col.name, col.value(c, p) ?? .nan) }
            let reach = p.reach
            let frame = FingerSignsAnalyzer.FingerFrame(tip: c.tip, dip: c.dip)!
            do {
                let k = p.index(atLevel: Double(frame.along(snap(cut))))
                let dn = Double(hypot(nail.x - cut.x, nail.y - cut.y)), ds = Double(hypot(skin.x - cut.x, skin.y - cut.y))
                let kn = min(p.levels.count - 1, k + Int(dn / p.step)), ks = max(0, k - Int(ds / p.step))
                let chord = Methods.angle(skinSlope: (p.heights[k] - p.heights[ks]) / (p.levels[k] - p.levels[ks]),
                                          nailSlope: (p.heights[kn] - p.heights[k]) / (p.levels[kn] - p.levels[k]))
                var fitted = Double.nan
                if let a = Methods.line(p, ks, k), let b = Methods.line(p, k, kn) { fitted = Methods.angle(skinSlope: a.slope, nailSlope: b.slope) }
                let m1Level = c.v1Point.map { Double(frame.along($0)) / reach } ?? .nan
                line = String(format: "%@ %@ label %.1f | at the label's cuticle and spans: 3-point %.1f, line fits %.1f | m1 %.1f at %.2f",
                              c.name, who, human, chord, fitted, c.v1Angle ?? .nan, m1Level)
            }
            line += String(format: " | label cuticle at %.2f, dots %.2f / %.2f of reach away",
                           Double(frame.along(cut)) / reach, Double(hypot(nail.x - cut.x, nail.y - cut.y)) / reach,
                           Double(hypot(skin.x - cut.x, skin.y - cut.y)) / reach)
            print(line)
        }
    }

    if verbose {
        print("\nname participant day fill dipFlex pipFlex tilt spread sharp | " + columns.map(\.name).joined(separator: " ") + " | cuticle level (quad) hyp ratio")
        for c in all {
            guard let p = profiles[c.name] else { print("\(c.name) no profile"); continue }
            var line = String(format: "%@ %@ %@ %.3f %.1f %.1f %.1f %.2f %.2f %@|", c.name, c.participant, c.usable ? "ok" : "--",
                              c.fill ?? .nan, c.dipFlexion ?? .nan, c.pipFlexion ?? .nan, c.tilt ?? .nan, c.knuckleSpread ?? .nan, c.sharpness ?? .nan,
                              c.cropped ? "" : "whole ")
            for col in columns { line += String(format: " %.1f", col.value(c, p) ?? .nan) }
            // Outline proportions that shrink when the fingertip tilts toward
            // or away from the camera: nail length and DIP-to-apex reach, each
            // in finger thicknesses.
            var nailRatio = Double.nan, reachRatio = Double.nan, m1Level = Double.nan
            if let q = c.v1Point, let f = FingerSignsAnalyzer.FingerFrame(tip: c.tip, dip: c.dip) {
                m1Level = Double(f.along(q)) / p.reach
                if let t = thickness(c.contour, tip: c.tip, dip: c.dip, atLevel: m1Level * p.reach), t > 0 { nailRatio = (1 - m1Level) * p.reach / t }
                if let t0 = thickness(c.contour, tip: c.tip, dip: c.dip, atLevel: 0.15 * p.reach), t0 > 0 { reachRatio = p.reach / t0 }
            }
            line += String(format: " | %.3f %.1f %.3f %.4f %.4f", m1Level, c.hyponychial ?? .nan, c.depthRatio ?? .nan, nailRatio, reachRatio)
            print(line)
        }
    }
}

// MARK: - Outline noise: the same photo outlined several times

struct Signs3 { var profile: Double?, hyponychial: Double?, ratio: Double?, cuticle: Double? }

/// Method 1's three signs on one outline.
func signs(_ contour: [CGPoint], _ c: Capture) -> Signs3 {
    guard let side = c.nailOnPlus, let m = Methods.method1(contour: contour, tip: c.tip, dip: c.dip, nailOnPlus: side) else { return Signs3() }
    let s = FingerSignsAnalyzer.measure(contour: contour, tip: c.tip, dip: c.dip, cuticle: m.point, lovibond: m.angle,
                                        isNailSide: { q in
                                            guard let f = FingerSignsAnalyzer.FingerFrame(tip: c.tip, dip: c.dip) else { return nil }
                                            return (f.across(q) > 0) == side })
    return Signs3(profile: m.angle < 180 ? m.angle : nil, hyponychial: s.hyponychial, ratio: s.depthRatio, cuticle: m.cuticleLevel)
}

func runJitter(_ folder: String) {
    let all = loadCaptures([folder])
    let bases = all.filter { !$0.name.contains("~") }
    var copies: [String: [Capture]] = [:]
    for c in all where c.name.contains("~") { copies[String(c.name.split(separator: "~")[0]), default: []].append(c) }
    print("photos: \(bases.count), with re-outlines: \(copies.count)")

    struct Row { let c: Capture; let single: Signs3; let each: [Signs3] }
    var rows: [Row] = []
    for c in bases where c.gated {
        guard let extra = copies[c.name], extra.count >= 4 else { continue }
        let base = signs(c.contour, c)
        rows.append(Row(c: c, single: base, each: [base] + extra.map { signs($0.contour, c) }))
    }
    print("photos passing today's checks with 4+ re-outlines: \(rows.count)")

    let kinds: [(String, (Signs3) -> Double?)] = [("profile angle", { $0.profile }), ("hyponychial", { $0.hyponychial }),
                                                  ("depth ratio", { $0.ratio }), ("cuticle level", { $0.cuticle })]
    print("\n== How much one photo's reading moves when only the outline is redone (SD across 7 outlines of the same photo)")
    for (name, get) in kinds {
        let per = rows.map { $0.each.compactMap(get) }
        let pooled = pooledSD(per)
        let sds = per.filter { $0.count >= 4 }.map { sd($0) }.sorted()
        print(String(format: "%-14@ pooled SD %.3f  (median photo %.3f, worst %.3f; %d photos)", name as NSString, pooled.sd,
                     sds.isEmpty ? .nan : sds[sds.count / 2], sds.last ?? .nan, sds.count))
    }

    // Does averaging the outlines' readings make repeat photos agree better?
    print("\n== Repeat photos in one sitting: one outline against the middle or average of 7 (today's checks applied)")
    let byName = Dictionary(uniqueKeysWithValues: rows.map { ($0.c.name, $0) })
    let sits = sessions(rows.map(\.c))
    for (name, get) in kinds {
        func spread(_ pick: (Row) -> Double?) -> (Double, Int, Int, Double) {
            let per = sits.map { $0.compactMap { byName[$0.name].flatMap(pick) } }
            let pooled = pooledSD(per)
            let p1 = sits.filter { $0[0].participant == "P1" && $0.count >= 2 }.map { s in median(s.compactMap { byName[$0.name].flatMap(pick) }) }.filter { !$0.isNaN }
            return (pooled.sd, pooled.n, pooled.groups, sd(p1))
        }
        let one = spread { get($0.single) }
        let mid = spread { r in let v = r.each.compactMap(get); return v.count >= 4 ? median(v) : nil }
        let avg = spread { r in let v = r.each.compactMap(get); return v.count >= 4 ? mean(v) : nil }
        print(String(format: "%-14@ within-sitting SD: one outline %.3f | middle of 7 %.3f | average of 7 %.3f   (%d readings, %d sittings)   day-to-day SD (P1): %.3f | %.3f | %.3f",
                     name as NSString, one.0, mid.0, avg.0, one.1, one.2, one.3, mid.3, avg.3))
    }
    // Does picking the deepest point of a noisy outline pull the angle low?
    let gaps = rows.compactMap { r -> Double? in
        let v = r.each.compactMap { $0.profile }
        guard v.count >= 4, let one = r.single.profile else { return nil }
        return one - mean(v)
    }
    print(String(format: "\nstandard outline minus the average of all 7: mean %+.3f deg (SD %.3f, n %d)", mean(gaps), sd(gaps), gaps.count))
}

// MARK: - Repeatability, for the app's "±" and the validation notes

/// The two spreads the app and the notes quote, from every capture that
/// passes today's checks, measured the way the app measures (method 1):
///  - within a sitting: one photo against that sitting's own average;
///  - between sittings: one sitting's middle value against that person's
///    own average across days.
func runRepeatability(_ folders: [String], json: String?) {
    let all = loadCaptures(folders).filter { $0.gated && !$0.name.contains("~") }
    // The deliberate bend test (Oct 5, 8:29-8:30 pm) isn't normal use.
    let normal = all.filter { !$0.name.hasPrefix("20261005-20") }
    let measured = normal.map { ($0, signs($0.contour, $0)) }
    let byName = Dictionary(uniqueKeysWithValues: measured.map { ($0.0.name, $0.1) })
    let sits = sessions(normal)
    let kinds: [(String, (Signs3) -> Double?)] = [("profile", { $0.profile }), ("hyponychial", { $0.hyponychial }), ("depthRatio", { $0.ratio })]
    var out: [String: Any] = ["readings": normal.count, "sittings": sits.count, "method": 1,
                              "note": "Captures passing today's checks; the deliberate bend test left out."]
    print("captures passing today's checks: \(normal.count) in \(sits.count) sittings")
    for (name, get) in kinds {
        let within = pooledSD(sits.map { $0.compactMap { byName[$0.name].flatMap(get) } })
        // Sitting middles by person, for people with a code and 2+ sittings of 2+ readings.
        var perPerson: [String: [Double]] = [:]
        for sit in sits where sit[0].participant != "-" {
            let v = sit.compactMap { byName[$0.name].flatMap(get) }
            if v.count >= 2 { perPerson[sit[0].participant, default: []].append(median(v)) }
        }
        let between = pooledSD(Array(perPerson.values))
        print(String(format: "%-12@ within a sitting: SD %.3f (%d photos, %d sittings) | between sittings: SD %.3f (%d sittings, %d people) -> 95%% range +/- %.3f",
                     name as NSString, within.sd, within.n, within.groups, between.sd, between.n, between.groups, 1.96 * between.sd))
        out[name] = ["withinSittingSD": within.sd, "withinPhotos": within.n, "withinSittings": within.groups,
                     "betweenSittingSD": between.sd, "betweenSittings": between.n, "people": between.groups,
                     "range95": 1.96 * between.sd]
    }
    if let json, let data = try? JSONSerialization.data(withJSONObject: out, options: [.prettyPrinted, .sortedKeys]) {
        try? data.write(to: URL(fileURLWithPath: json))
        print("written: \(json)")
    }
}

// MARK: - Ambiguity: did method 1 measure the bottom of the dip?

/// For each capture passing today's checks: the deepest reading along the
/// nail side (0.12 L stretches, 0.35-0.75 of the reach) against what method
/// 1 reported, and whether the profile has two separate dips.
func runAmbiguity(_ folders: [String]) {
    let all = loadCaptures(folders).filter { $0.gated && !$0.name.contains("~") }
    var shoulder = 0, twoDips = 0, n = 0
    var appRejected: [String] = []
    var gaps: [Double] = []
    for c in all {
        guard let side = c.nailOnPlus, let m1 = c.v1Angle, let q = c.v1Point,
              let p = DorsalProfile(contour: c.contour, tip: c.tip, dip: c.dip, nailOnPlus: side),
              let frame = FingerSignsAnalyzer.FingerFrame(tip: c.tip, dip: c.dip) else { continue }
        let curve = Methods.curve(p, window: 0.12)
        let values = curve.values
        guard let lowest = values.indices.filter({ !values[$0].isNaN }).min(by: { values[$0] < values[$1] }) else { continue }
        n += 1
        let minAngle = values[lowest]
        let minLevel = p.levels[curve.k0 + lowest] / p.reach
        let m1Level = Double(frame.along(q)) / p.reach
        let gap = m1 - minAngle
        gaps.append(gap)
        // Separate dips: local minima at least 0.08 of the reach apart,
        // each below 176 and with a rise of 4+ degrees between them.
        var minima: [Int] = []
        for i in 1..<(values.count - 1) where !values[i].isNaN && values[i] < 176
            && values[i] <= values[i - 1] && values[i] <= values[i + 1] {
            if let last = minima.last, Double(i - last) * p.step < 0.08 * p.reach {
                if values[i] < values[last] { minima[minima.count - 1] = i }
            } else { minima.append(i) }
        }
        var separate = false
        for a in 0..<minima.count { for b in (a + 1)..<max(a + 1, minima.count) {
            let peak = values[minima[a]...minima[b]].filter { !$0.isNaN }.max() ?? 0
            if peak - max(values[minima[a]], values[minima[b]]) >= 4 { separate = true }
        } }
        let isShoulder = gap > 5
        if isShoulder { shoulder += 1 }
        if separate { twoDips += 1 }
        // The app's own check (Detection/CuticleCheck.swift) on the same outline.
        let app = CuticleCheck.measure(contour: c.contour, tip: c.tip, dip: c.dip, nailOnPlus: side, reading: m1)
        if app?.passed == false { appRejected.append(c.name) }
        if isShoulder || separate || app?.passed == false {
            print(String(format: "%@ %@  method 1 %.1f at %.2f | deepest %.1f at %.2f | gap %+.1f%@ | app check: %@ (gap %.1f%@)", c.name, c.participant,
                         m1, m1Level, minAngle, minLevel, gap, separate ? " | two separate dips" : "",
                         app.map { $0.passed ? "passes" : "REJECTS" } ?? "not run", app?.gap ?? .nan,
                         app?.separateDips == true ? ", two dips" : ""))
        }
    }
    let sorted = gaps.sorted()
    print(String(format: "\n%d photos: method 1 more than 5 deg above the deepest point on %d; two separate dips on %d. Median gap %+.2f deg.",
                 n, shoulder, twoDips, sorted.isEmpty ? .nan : sorted[sorted.count / 2]))
    let known = ["20261020-164248", "20261020-164315"]
    let caught = known.filter { appRejected.contains($0) }
    let others = appRejected.filter { !known.contains($0) }
    print(String(format: "App check: rejects %d of %d. Rule 1 (both Oct 20 shoulder readings): %d of 2 caught -> %@. Rule 2 (at most 5%% of the other %d): %d rejected (%.1f%%) -> %@.",
                 appRejected.count, n, caught.count, caught.count == 2 ? "PASS" : "FAIL", n - known.count, others.count,
                 100 * Double(others.count) / Double(max(1, n - known.count)),
                 Double(others.count) <= 0.05 * Double(n - known.count) ? "PASS" : "FAIL"))
}

// MARK: - Diagnose: the bend along the profile

/// For each capture named, the reading method 1's definition would give if
/// the cuticle were placed at each level, so the shape of the dip (sharp
/// or spread out) and where each method lands can be seen.
func runDiagnose(_ folders: [String], names: [String]) {
    let all = loadCaptures(folders)
    for c in all where names.contains(where: { c.name.hasPrefix($0) }) {
        guard let side = c.nailOnPlus, let p = DorsalProfile(contour: c.contour, tip: c.tip, dip: c.dip, nailOnPlus: side) else { continue }
        let frame = FingerSignsAnalyzer.FingerFrame(tip: c.tip, dip: c.dip)!
        let m1Level = c.v1Point.map { Double(frame.along($0)) / p.reach } ?? .nan
        print(String(format: "\n%@ %@ m1 %.1f at level %.3f | reach %.0f px, step %.2f px, fill %.3f dipFlex %.1f",
                     c.name, c.participant, c.v1Angle ?? .nan, m1Level, p.reach, p.step, c.fill ?? .nan, c.dipFlexion ?? .nan))
        var line08 = "  w.08:", line12 = "  w.12:", line16 = "  w.16:", lv = "  level:", hh = "  height:"
        var level = 0.30
        while level <= 0.801 {
            let k = p.index(atLevel: level * p.reach)
            lv += String(format: " %5.2f", level)
            hh += String(format: " %5.1f", p.heights[k] / p.reach * 100)
            line08 += String(format: " %5.1f", Methods.local(p, at: k, window: 0.08) ?? .nan)
            line12 += String(format: " %5.1f", Methods.local(p, at: k, window: 0.12) ?? .nan)
            line16 += String(format: " %5.1f", Methods.local(p, at: k, window: 0.16) ?? .nan)
            level += 0.025
        }
        print(lv); print(hh); print(line08); print(line12); print(line16)
    }
}

// MARK: - Pose data for the pose-correction fit (2026-12-05)

/// One CSV line per capture: the method-1 reading, the app's checks, and the
/// pose factors hand pose measures, for fitting outside Swift.
func runPoseData(_ folders: [String]) {
    let all = loadCaptures(folders).filter { !$0.name.contains("~") }
    print("name,participant,hand,usable,gated,cuticle_ok,profile,hyponychial,ratio,fill,dip_flex,pip_flex,tilt,spread,sharpness,contrast,reach_ratio,cuticle_level")
    for c in all {
        var cuticleOK = "", reachRatio = Double.nan, level = Double.nan
        if let side = c.nailOnPlus, let m1 = c.v1Angle,
           let p = DorsalProfile(contour: c.contour, tip: c.tip, dip: c.dip, nailOnPlus: side) {
            if let check = CuticleCheck.measure(contour: c.contour, tip: c.tip, dip: c.dip, nailOnPlus: side, reading: m1) {
                cuticleOK = check.passed ? "1" : "0"
            }
            if let t0 = thickness(c.contour, tip: c.tip, dip: c.dip, atLevel: 0.15 * p.reach), t0 > 0 { reachRatio = p.reach / t0 }
            if let q = c.v1Point, let f = FingerSignsAnalyzer.FingerFrame(tip: c.tip, dip: c.dip) { level = Double(f.along(q)) / p.reach }
        }
        func f(_ v: Double?) -> String { v.map { $0.isNaN ? "" : String(format: "%.4f", $0) } ?? "" }
        print([c.name, c.participant, c.hand, c.usable ? "1" : "0", c.gated ? "1" : "0", cuticleOK,
               f(c.v1Angle), f(c.hyponychial), f(c.depthRatio), f(c.fill), f(c.dipFlexion), f(c.pipFlexion),
               f(c.tilt), f(c.knuckleSpread), f(c.sharpness), f(c.contrast), f(reachRatio), f(level)].joined(separator: ","))
    }
}

// MARK: - Entry

let arguments = Array(CommandLine.arguments.dropFirst())
switch arguments.first {
case "real":
    let verbose = arguments.contains("-v")
    runReal(arguments.dropFirst().filter { $0 != "-v" }, verbose: verbose)
case "repeatability":
    var rest = Array(arguments.dropFirst())
    var json: String?
    if let i = rest.firstIndex(of: "--json"), i + 1 < rest.count { json = rest[i + 1]; rest.removeSubrange(i...i + 1) }
    runRepeatability(rest, json: json)
case "ambiguity":
    runAmbiguity(Array(arguments.dropFirst()))
case "jitter":
    runJitter(arguments.count > 1 ? arguments[1] : "")
case "posedata":
    runPoseData(Array(arguments.dropFirst()))
case "diagnose":
    let rest = Array(arguments.dropFirst())
    runDiagnose(rest.filter { $0.contains("/") }, names: rest.filter { !$0.contains("/") })
default:
    print("usage: accuracy-lab real <cache folders...> [-v] | diagnose <cache folders...> <name prefixes...>")
}
