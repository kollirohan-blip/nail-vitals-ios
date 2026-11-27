//
//  CuticleCheck.swift
//  NailVitals
//
//  Did the nail angle come from the bottom of the dip at the cuticle?
//
//  AngleAnalyzer picks the largest inward dip among spots where the
//  outline is straight on both sides. A small ledge in the skin just
//  behind the cuticle can make the real dip fail that straightness rule,
//  and then the shoulder of the dip wins: on Oct 20, 2026 two photos read
//  about 20 degrees too high this way (docs/accuracy/
//  2026-11-16-precision-findings.md, section 8).
//
//  This walks along the nail side and works out, at every spot, the
//  reading the app's own definition would give there (straight fits over
//  0.12 of the tip-to-DIP length either side). The photo isn't counted
//  when the reading sits well above the deepest point, or when there are
//  two separate dips and so no single clear cuticle. The rules were
//  written down before testing: docs/accuracy/
//  2026-11-27-cuticle-check-criteria.md.
//
//  Plain geometry only, so Tools/signs-harness can test it.
//

import CoreGraphics
import Foundation

nonisolated struct CuticleCheck: Equatable {
    /// The reading minus the deepest reading along the nail side, degrees.
    let gap: Double
    /// The deepest reading along the nail side, degrees.
    let deepest: Double
    /// Two separate dips, neither clearly the cuticle.
    let separateDips: Bool

    /// The most a reading may sit above the deepest point.
    static let maxGap = 5.0
    /// Where along the nail side the cuticle can be, as shares of the
    /// distance from the DIP joint to the fingertip's apex.
    static let searchBand: ClosedRange<Double> = 0.35...0.75
    /// Each straight fit's length, as a share of that distance (the same
    /// 0.12 AngleAnalyzer uses).
    static let window = 0.12
    /// Two low points count as separate dips when at least this far apart
    /// (share of the distance), each below `dipCeiling`, with a rise of at
    /// least `dipRise` degrees between them.
    static let dipSeparation = 0.08
    static let dipCeiling = 176.0
    static let dipRise = 4.0

    var passed: Bool { gap <= Self.maxGap && !separateDips }

    /// - Parameters:
    ///   - contour: the finger outline, image pixels.
    ///   - tip, dip: the index fingertip and DIP joint.
    ///   - nailOnPlus: whether the nail is on the + side of the DIP-to-tip
    ///     axis (FingerSignsAnalyzer.FingerFrame's normal).
    ///   - reading: the nail angle being checked. Only readings with a
    ///     dip (below 180) are checked; nil otherwise.
    static func measure(contour: [CGPoint], tip: CGPoint, dip: CGPoint, nailOnPlus: Bool,
                        reading: Double) -> CuticleCheck? {
        guard reading < 180,
              let profile = NailSideProfile(contour: contour, tip: tip, dip: dip, nailOnPlus: nailOnPlus) else { return nil }
        let k0 = profile.index(atShare: searchBand.lowerBound), k1 = profile.index(atShare: searchBand.upperBound)
        guard k0 < k1 else { return nil }
        let curve = (k0...k1).map { profile.reading(at: $0, window: window) }
        let valid = curve.indices.filter { curve[$0] != nil }
        guard let lowest = valid.min(by: { curve[$0]! < curve[$1]! }), let deepest = curve[lowest] else { return nil }
        return CuticleCheck(gap: reading - deepest, deepest: deepest,
                            separateDips: hasSeparateDips(curve, samplesApart: dipSeparation * profile.reach / profile.step))
    }

    /// Two local low points far enough apart, each below the ceiling, with
    /// a real rise between them.
    static func hasSeparateDips(_ curve: [Double?], samplesApart: Double) -> Bool {
        guard curve.count >= 3 else { return false }
        var minima: [Int] = []
        for i in 1..<(curve.count - 1) {
            guard let v = curve[i], let before = curve[i - 1], let after = curve[i + 1],
                  v < dipCeiling, v <= before, v <= after else { continue }
            if let last = minima.last, Double(i - last) < samplesApart {
                if v < curve[last]! { minima[minima.count - 1] = i }
            } else {
                minima.append(i)
            }
        }
        for a in 0..<minima.count {
            for b in (a + 1)..<max(a + 1, minima.count) {
                let between = curve[minima[a]...minima[b]].compactMap { $0 }
                guard let peak = between.max() else { continue }
                if peak - max(curve[minima[a]]!, curve[minima[b]]!) >= dipRise { return true }
            }
        }
        return false
    }
}

/// The nail side of the finger as heights above the finger's axis,
/// sampled evenly along it from a little below the DIP joint to the apex.
nonisolated struct NailSideProfile {
    /// Distance along the axis from the DIP joint, pixels.
    let levels: [Double]
    /// Distance out from the axis on the nail side, pixels.
    let heights: [Double]
    /// Along-axis distance from the DIP joint to the outline's apex.
    let reach: Double
    let step: Double

    init?(contour: [CGPoint], tip: CGPoint, dip: CGPoint, nailOnPlus: Bool, samples: Int = 400) {
        guard let frame = FingerSignsAnalyzer.FingerFrame(tip: tip, dip: dip), contour.count > 20 else { return nil }
        let side: CGFloat = nailOnPlus ? 1 : -1
        // The apex: the outline point furthest along the axis near the tip
        // (AngleAnalyzer's own definition).
        var apex = -CGFloat.infinity
        for p in contour where hypot(p.x - tip.x, p.y - tip.y) <= frame.length * 0.6 { apex = max(apex, frame.along(p)) }
        guard apex > frame.length * 0.5 else { return nil }
        let reach = Double(apex), step = reach / Double(samples)
        var levels: [Double] = [], heights: [Double] = []
        var level = -0.25 * reach
        while level < reach - step {
            let at = level
            level += step
            guard let p = FingerSignsAnalyzer.edgePoint(contour, frame, at: CGFloat(at), side: side) else {
                if levels.isEmpty { continue } else { break }
            }
            let height = Double(frame.across(p) * side)
            // A jump means the crossing moved to a different finger.
            if let last = heights.last, abs(height - last) > reach * 0.08 {
                if at < 0 { levels = []; heights = []; continue } else { break }
            }
            levels.append(at)
            heights.append(height)
        }
        guard levels.count > 50 else { return nil }
        self.levels = levels
        self.heights = heights
        self.reach = reach
        self.step = step
    }

    /// The sample nearest a share of the reach.
    func index(atShare share: Double) -> Int {
        min(levels.count - 1, max(0, Int(((share * reach - levels[0]) / step).rounded())))
    }

    /// The outside angle with the cuticle at sample k: straight fits over
    /// `window` (share of the reach) toward the knuckle and toward the tip.
    func reading(at k: Int, window: Double) -> Double? {
        let w = max(5, Int((window * reach / step).rounded()))
        guard k - w >= 0, k + w < levels.count,
              let skin = slope(k - w, k), let nail = slope(k, k + w) else { return nil }
        return 180 - (atan(nail) - atan(skin)) * 180 / .pi
    }

    /// Least-squares slope of height against level over samples lo...hi.
    private func slope(_ lo: Int, _ hi: Int) -> Double? {
        let n = Double(hi - lo + 1)
        guard n >= 5 else { return nil }
        let xs = levels[lo...hi], ys = heights[lo...hi]
        let mx = xs.reduce(0, +) / n, my = ys.reduce(0, +) / n
        var sxx = 0.0, sxy = 0.0
        for (x, y) in zip(xs, ys) { sxx += (x - mx) * (x - mx); sxy += (x - mx) * (y - my) }
        return sxx > 0 ? sxy / sxx : nil
    }
}
