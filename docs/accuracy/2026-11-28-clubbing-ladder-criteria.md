# Clubbing ladder: the rules, written before running it

Written Nov 27, 2026, before the ladder was built or run. **This is a computer simulation:** designed finger shapes, not people, and it's always described that way.

## What it is
- **The shapes:** the two 3D-print designs (`~/Downloads/NailVitals-3D-print/healthy-side-profile.csv` and `clubbed-side-profile.csv`), blended in 11 steps from fully healthy (t = 0) to fully clubbed (t = 1).
  - Both designs have the cuticle at u = 11 mm and the DIP crease at u = 0. The blend keeps those landmarks in place, so the shape changes smoothly between them.
- **"True" values at each step:** the app's own definitions measured at the designed cuticle on the clean outline. This is the same method that gave the designs' published values (healthy 167.2° / 178.4° / 0.83; clubbed no dip / 199.5° / 1.16).
  - A profile reading of 180° or more counts as "no dip" (Lovibond's obliterated angle).
- **App readings at each step:** the full automatic measurement, with nothing hand-placed:
  - finding the cuticle;
  - the no-dip path;
  - the clear-cuticle check;
  - the three signs.
- **Two paths:**
  1. **Geometry:** the outline goes straight to the measuring code, at 3 finger sizes (0.85×, 1×, 1.15×). It gets realistic outline wobble (about ±1 px) and joint positions moved by up to 3% of the finger length. 21 photos per size per step, grouped into assessments of 3.
  2. **Rendered photos:** each shape drawn as a skin-coloured standing finger on a light background (slightly blurred, with sensor-like noise), measured by `photo-lab --model right`. This is the full Apple Vision path, the same one the app uses for model fingers. 3 photos per size per step.

## Rules (all must pass, geometry path)
| # | Rule |
|---|---|
| 1 | At every step, the app's average value is within ±3° (angles) / ±0.05 (ratio) of the true value. Where the true profile is "no dip", the app must also report "no dip". |
| 2 | No step whose three true values are all typical (each at or below its limit) gives a "worth discussing" assessment. |
| 3 | Every step with 2 or more true values past their limits gives "worth discussing" in every assessment. |

## Reported either way
- **The rendered-photo path against the same rules.** It's reported, not pass/fail, because rendering is itself an approximation.
- **Where along the ladder "measure again" and "worth discussing" begin,** and how sharp the switch is.
- **How many photos the clear-cuticle check turned away at each step.**

## What this can and can't show
- **It can show** that the measuring code tracks the designed shapes and switches where the published limits say it should.
- **It can't show** how well the app detects clubbing in people. Only real clubbed fingers can.

## Outcome (Nov 27, 2026): every rule passed
- **Geometry path (693 photos, 231 assessments):**
  - Rule 1: every step's average within ±3° / ±0.05; every "no dip" step read as "no dip".
  - Rule 2: the all-typical steps gave no "worth discussing".
  - Rule 3: every 2-of-3 step gave "worth discussing" in all 105 assessments.
- **Rendered photos (99, Apple Vision):** all measured; the same three rules hold.
- **Full results and the chart:** `2026-11-28-clubbing-ladder.md`.
