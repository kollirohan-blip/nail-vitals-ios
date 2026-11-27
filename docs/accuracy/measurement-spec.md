# Nail Vitals measurement spec

**Spec version: 2026-11-27. Method version: 1.**

This is the written definition of every clubbing number the app shows: what is measured, from which points, by which formula, in which units, and against which limit. Every saved result records the spec and method version that made it (`Signs/Provenance.swift`). If the measuring code changes in a way that changes numbers, the method version goes up and this file is updated in the same commit.

The rules in sections 4–6 are checked by automated tests whose names start with `spec` in `Tools/signs-harness/main.swift`.

## 1. What goes in
| Input | Where it comes from | Code |
|---|---|---|
| **Photo** | One full-resolution photo of the index finger from the side, nail edge-on, finger pointing up | `CameraManager` |
| **Joints** | Apple's hand pose on that photo: index fingertip, DIP joint (last knuckle), PIP, MCP, thumb tip, little-finger knuckle | `HandPoseDetector` |
| **Outline** | Apple's foreground mask on a crop around the finger, traced to a closed outline in photo pixels | `FingerMaskSegmenter` |

**Coordinates:** photo pixels, origin top-left, x to the right, y down. All angles are in degrees. Ratios have no unit.

**The finger's frame:** the axis runs from the DIP joint to the fingertip joint. "Level" is distance along that axis from the DIP joint. The **nail side** is the side of the axis away from the thumb.

## 2. A reading is only taken when these checks pass
A photo that fails a check gives no number; the app asks for another photo.

| Check | Rule | Code |
|---|---|---|
| Sharp | Edge sharpness at the nail ≥ 0.15 | `EdgeSharpness.minimum` |
| Background | Colour difference between finger and background (CIELAB ΔE) ≥ 24 | `BackgroundContrast.minimum` |
| Finger straight | DIP bend between −7.5° and +2.5°; PIP bend between −8° and +9° (positive = toward the palm) | `HandLandmarks.straightDipFlexion`, `straightPipFlexion` |
| Nail side-on | Knuckle spread ≤ 0.42 (distance between index and little-finger knuckles ÷ finger length) | `HandLandmarks.turnedKnuckleSpread` |
| Same finger | Each reading matches the sitting's first (same nail side; profile angle and depth ratio not wildly different) | `FingerIdentity` |
| Clear cuticle fold (from spec 2026-11-27) | For a reading with a dip: at most 5° above the deepest reading along the nail side, and no two separate dips (each below 176°, at least 0.08 of the reach apart, with a 4° rise between) | `CuticleCheck` |

## 3. The three signs

### 3.1 Profile angle (Lovibond's angle; shown as "Nail angle")
- **What it is:** the angle on the outside of the finger, at the cuticle, between the nail plate and the skin fold just behind it. A healthy finger has a dip there, so the angle is below 180°. In clubbing the dip fills in and the angle reaches 180° or more.
- **Points used:**
  - **Apex:** the outline point furthest along the DIP→tip direction, among points within 0.6 of the tip–DIP distance of the fingertip joint.
  - **L:** the straight-line distance from the apex to the DIP joint.
  - **Cuticle:** a point on the nail-side outline between 0.25 L and 0.65 L from the apex (see the rule below).
- **Formula:**
  1. For a candidate cuticle point, fit one straight line (least squares, total distance) to the 0.12 L of outline just toward the tip, and another to the 0.12 L just toward the knuckle.
  2. The turn is the angle between the two lines' directions.
  3. Profile angle = 180° − turn when the outline dips inward there, 180° + turn when it bulges outward.
- **Which candidate is the cuticle:** among candidates where both fitted stretches are straight (average miss ≤ max(1.5 px, 3% of the stretch)) and the nail-side stretch starts at least 0.15 L from the apex, the one with the **largest inward dip**, provided that dip is at least 4°.
- **No dip of 4° or more:** the candidate with the sharpest bend in either direction is used instead.
- **Reading of 180° or more:** the profile angle is recorded as "180° or more" (Lovibond's "obliterated" angle), not as a number. The cuticle is then placed at 0.50 of the way from the apex to the DIP joint, only so the other two signs can be measured.
- **Plausible range:** 120°–240°. A value outside it is a failed measurement and is left out.
- **Code:** `Detection/AngleAnalyzer.swift`.

### 3.2 Hyponychial angle (shown as "Fingertip angle")
- **What it is:** the outside angle at the cuticle (B) between a line to the knuckle crease (A) and a line to the point under the nail's free edge (C).
- **Points used:**
  - **A:** the nail-side outline at the level of the DIP joint.
  - **B:** the nail-side outline at the cuticle's level.
  - **C:** following the nail-side outline from the cuticle toward the tip, the first place it turns in over the fingertip by 30° (slope measured over ±2% of the tip–DIP length; the search starts 10% of that length past the cuticle). If it never turns that far, the last outline point before the tip.
- **Formula:** the angle A–B–C, measured on the outside of the finger.
- **Plausible range:** 140°–240°.
- **Code:** `Detection/FingerSigns.swift`.

### 3.3 Phalangeal depth ratio (shown as "Thickness ratio")
- **What it is:** finger thickness at the nail bed divided by thickness at the last knuckle.
- **Formula:** thickness is the distance between the two outline edges on a line across the finger axis. Each thickness is the average of three such lines (at the level, and 3% of the tip–DIP length either side). Ratio = thickness at the cuticle's level ÷ thickness at the DIP joint's level.
- **Plausible range:** 0.5–1.6.
- **Code:** `Detection/FingerSigns.swift`.

## 4. From readings to one assessment
- **An assessment is 3 readings** (3 photos) of the same finger.
- **Each sign's value is the middle value (median)** of its readings when there are 3 or more. With fewer, it is the latest reading. With an even number, the two middle readings are averaged.
- **Stored values are never rounded.** Rounding happens only when a number is shown: angles to 0.1°, the ratio to 0.01.

## 5. The limits, and what kind of limit each is
| Sign | Limit | Kind of limit | Source |
|---|---|---|---|
| Profile angle | 176° | **Published reference limit:** "in individuals without clubbing, values … do not exceed" it | Myers & Farquhar, JAMA 2001;286(3):341-7 |
| Hyponychial angle | 192° | Published reference limit (same sentence) | Myers & Farquhar 2001 |
| Depth ratio | 1.0 | Published reference limit (same sentence) | Myers & Farquhar 2001 |

- **These are reference limits, not diagnostic criteria.** They describe people without clubbing; they don't say that someone above them has a disease.
- **They were set by measuring fingers directly** (casts, silhouettes, calipers). Whether they carry over exactly to a phone photo's outline is an assumption the app's own testing has to check, and has not yet checked on clubbed fingers.
- **"Measure again" margin:** ±3° on the angles, ±0.05 on the ratio. This is the app's own choice, set to roughly how far one assessment moves between days (section 7). It is not a published number.
  - **Ratio margin changed on Nov 26, 2026 (spec 2026-11-26):** it was ±0.03, about half of the measured ±0.055–0.061.
  - The app works out a saved result's verdict again from its readings each time it's shown, so older results are now judged with ±0.05. None of the saved results had a ratio between 0.95 and 0.97, or between 1.03 and 1.05, so none changed.

## 6. The result
With each sign's value from section 4:
- **Above:** value > limit. A value exactly at the limit is not above.
- **Near:** value within the margin of the limit, either side, edges included.

| Result | Rule |
|---|---|
| **Worth discussing** | 2 or 3 signs above |
| **Measure again** | Exactly 1 sign above; or 2 or more signs near or above |
| **Typical** | Anything else |
| **Couldn't check** | No sign could be measured |

- **Why 2 of 3:** one noisy sign can't raise a flag alone.
- **This is the app's own screening rule.** It is not published and has not been tested for how well it detects clubbing.

## 7. How steady the numbers are (from our own captures)
Re-worked on Nov 16, 2026 from every saved capture that passes the checks in section 2 (61 photos, 23 sittings; `Tools/accuracy-lab repeatability`).

**Nov 26 re-check with 14 later photos** (Oct 17 – Nov 15, same person; 75 photos, 10 across-days sittings in all):
- **Depth ratio across days:** ±0.061 (it was ±0.055). This supports the ±0.05 margin.
- **Profile angle across days:** ±4.5° (it was ±3.1°). This rise comes from the cuticle-placement problem in section 9, not from the finger.

| Sign | One photo vs its sitting's average (SD) | One assessment vs that person's average across days (SD) | 95% range for an assessment |
|---|---|---|---|
| Profile angle | 1.7° (50 photos, 12 sittings) | 1.6° (7 sittings, 1 person) | about ±3° |
| Hyponychial angle | 1.7° | 1.3° (7 sittings, 1 person) | about ±2.5° |
| Depth ratio | 0.015 | 0.028 (7 sittings, 1 person) | about ±0.055 |

- **The across-days figures come from one person.** They need more people before they are quoted as general.
- **The "± 3°" the app shows** uses `Repeatability.range95` (3.2° / 4.4° / 0.057, from 12 sittings of the same person in October, before the straight-finger check existed).

## 8. Descriptive extras (never used for the result)
- **Estimated percentile:** where a value sits among healthy fingers, worked out from a published average and spread, **assuming a bell curve**.
  - Profile angle: 168.3 ± 3.6° (Bentley, Moore & Shwachman, Lancet 1976; children and young adults).
  - Hyponychial angle: 178.87 ± 4.70° (Husarik et al., Swiss Med Wkly 2002; 123 healthy people).
  - Depth ratio: none (no published average and spread we could verify).
  - A higher percentile means closer to the limit. It is not a better score.
- **Nail Vitals Index (experimental):** the average of the two angles' z-scores (value minus the published average, divided by the published spread). 0 is the published healthy average. It has no limit, no validation and no clinical meaning; it only describes.

## 9. Known limitations
- **No real clubbed finger has been measured.** The only "clubbed" tests are computer-drawn shapes. So nothing here shows how well the app detects clubbing.
- **The cuticle is taken as the deepest point of the dip in the outline,** which may not be exactly where a person would mark it. Hand labels placed as three dots read about 3° higher than the app; measured the app's way (fitted lines between the same dots) the gap is about 1.6° on 4 photos, which is within chance.
- **A photo is a flat view of a round finger.** Turning the hand, tilting the fingertip toward the camera or bending the finger changes the outline. The checks in section 2 limit this but don't remove it; it is the main source of spread between repeat photos.
- **The joints come from hand pose,** whose DIP joint moves by a few percent between photos. Window lengths (0.12 L) move with it.
- **Cuticle placement can jump (found Nov 26).** When the skin just behind the cuticle has a small ledge, the "straight stretches" rule can reject the real dip and measure its shoulder instead.
  - **Size of the error:** about 20°.
  - **How often:** 2 of 75 checked photos, both in one sitting (Oct 20). A third photo (Nov 12) has two dips of similar depth.
  - **Effect on the result:** the middle of 3 readings limits the damage, but a sitting where 2 of 3 photos jump would report the shoulder.
  - **Fixed Nov 27 (spec 2026-11-27):** the "Clear cuticle fold" check in section 2 asks for another photo when the dip is ambiguous. It caught both Oct 20 photos and the Nov 12 two-dip photo, and rejected no other checked photo (`2026-11-27-cuticle-check-criteria.md`).
- **One phone model** (iPhone 14 Pro) and a small number of people, mostly one, have been tested. Skin tone, age and sex were not recorded for most.
- **The 2-of-3 rule and the margins are the app's own choices.**

## 10. Test cases
| What | Where |
|---|---|
| Angle maths on drawn fingers with known angles (150°–200°), mirrored, reversed and rotated outlines | `Tools/angle-harness` (output must match `expected.txt`) |
| Limits, margins, the 2-of-3 rule, middle values, rounding, percentiles, the index | `Tools/signs-harness`, checks named `spec…` |
| The same photos through the same code on the Mac | `Tools/photo-lab` |
| Spread within and between sittings; trying a changed method on every saved capture | `Tools/accuracy-lab` |
