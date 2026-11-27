# Clubbing ladder: designed shapes from healthy to clubbed (computer simulation)

Nov 27, 2026. Rules written beforehand: `2026-11-28-clubbing-ladder-criteria.md`. **Result: every rule passed, on both paths.**

**This is a simulation.** It uses designed finger shapes, not people. It shows that the measuring code tracks shapes of known geometry and switches where the published limits say it should. It can't show how well the app detects clubbing in people.

![Designed against measured, step by step](img/clubbing-ladder.svg)

## How it was made
- **The shapes:** the healthy and clubbed 3D-print designs, blended in 11 steps (t = 0 healthy, t = 1 clubbed).
  - The cuticle (u = 11 mm) and the DIP crease (u = 0) stay in place.
  - The ends reproduce the designs' published values: 167.1° / 178.4° / 0.831 and no dip / 199.6° / 1.159.
- **The two paths:**
  - **Geometry path:** 3 finger sizes, about ±1 px of edge wobble, joints moved by up to 3% of the finger length. 21 photos per size per step, 693 photos in all, grouped into assessments of 3.
  - **Rendered photos:** each step drawn as a skin-coloured standing finger on a light background (blurred and grainy), measured through Apple Vision with the app's model-finger path. 3 sizes × 3 photos per step, 99 photos in all.
- **Tool:** `Tools/clubbing-ladder` (`./build.sh`, then `./clubbing-ladder geometry`, `render`, `rendered`).

## Results, geometry path
| Step t | Designed: nail / fingertip / ratio | App (average) | Assessments: typical / measure again / worth discussing |
|---|---|---|---|
| 0.0 | 167.1° / 178.4° / 0.831 | 166.7° / 178.6° / 0.831 | 21 / 0 / 0 |
| 0.1 | 169.3° / 180.8° / 0.864 | 169.2° / 181.0° / 0.865 | 21 / 0 / 0 |
| 0.2 | 171.7° / 182.8° / 0.897 | 171.3° / 182.9° / 0.896 | 21 / 0 / 0 |
| 0.3 | 173.9° / 185.2° / 0.929 | 173.6° / 185.3° / 0.930 | 21 / 0 / 0 |
| 0.4 | 176.2° / 187.2° / 0.962 | 177.5° (no dip on 48%) / 188.1° / 0.965 | 0 / 21 / 0 |
| 0.5 | 178.4° / 189.5° / 0.995 | no dip on 98% / 191.6° / 1.002 | 0 / 3 / 18 |
| 0.6 | no dip / 191.4° / 1.028 | no dip / 193.4° / 1.035 | 0 / 0 / 21 |
| 0.7 | no dip / 193.7° / 1.061 | no dip / 195.8° / 1.069 | 0 / 0 / 21 |
| 0.8 | no dip / 195.6° / 1.094 | no dip / 197.2° / 1.103 | 0 / 0 / 21 |
| 0.9 | no dip / 197.5° / 1.127 | no dip / 199.0° / 1.137 | 0 / 0 / 21 |
| 1.0 | no dip / 199.6° / 1.159 | no dip / 201.1° / 1.171 | 0 / 0 / 21 |

- **Rule 1 (accuracy):** every step's average within ±3° / ±0.05, and every "no dip" step reported as "no dip". **Pass.**
  - The worst single photo was 6.7° off on the fingertip angle; the middle of 3 readings absorbs these.
- **Rule 2:** the all-typical steps (0.0–0.3) gave 84 typical assessments and no "worth discussing". **Pass.**
- **Rule 3:** the 2-of-3 steps (0.6–1.0) gave "worth discussing" in all 105 assessments. **Pass.**
- **No photo was turned away** by the clear-cuticle check (0 of 693).

## Results, rendered photos (full Apple Vision path)
- **All 99 photos were measured,** with none failed and none turned away.
- **Results by step:**
  - Steps 0.0–0.3: typical, 12 of 12 assessments.
  - Step 0.4: measure again, 3 of 3.
  - Step 0.5: 1 measure again and 2 worth discussing.
  - Steps 0.6–1.0: worth discussing, 15 of 15.
- **Every rule holds on this path too.**
- **One healthy-step photo (t = 0.1) misread as "no dip".** The middle-of-3 rule kept its assessment typical. This is why a result takes 3 readings.

## What the ladder shows
- **The switch happens where the limits put it.**
  - Typical while all three designed values are inside their limits.
  - Measure again once the nail angle passes 176°.
  - Worth discussing once 2 of 3 are past.
- **It leans toward caution near the limit.** A dip shallower than 4° (nail angle above about 176°) is read as "no dip", which counts as past the limit.
  - So at t = 0.5 (one sign past by design), 18 of 21 assessments already say "worth discussing".
  - That errs toward sending someone to a doctor, never toward missing clubbing. It's intended: Lovibond's sign is the disappearance of the dip.
- **The fingertip angle reads 1–2° high on the clubbed shapes,** inside the ±3° margin.

## Still to do
- **The 3D prints scanned on the phone:** first scans done Nov 27, see `2026-11-27-printed-sleeves.md`. The clubbed sleeve was flagged on all 3 photos. The healthy sleeve read "no dip" because hand pose placed the knuckle too close to the tip under the sleeve; with the knuckle at the crease it reads typical. The prints aren't close enough to real fingers to tune the app on, so nothing was changed for them.
- **Real clubbed fingers in the app's pose.** This is the only way to measure detection in people.
