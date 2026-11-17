# Profile angle, method 2: the rules it must pass

Written Nov 16, 2026, **before** any new method was run on the saved photos. A new way of measuring the profile (nail) angle replaces the current one only if it passes every rule below. If it fails one, it is recorded as tried and the current method stays.

## Why a new method is being tried
- **The current method (method 1)** picks the point on the nail side where the outline bends the most, then reads the angle between two short straight fits either side of it.
- **Known weak spots:**
  - Picking the *largest* bend favours spots where outline noise happens to add to the bend, which pulls readings low. On the existing synthetic test (jagged outline, curved nail) a true 170° reads 166.7–168.5°.
  - Hand labels on 4 sharp photos read about 3° higher than the app.
  - The marker's position moves between repeat photos, and the angle moves with it.

## The rules (all must pass)
| # | Test | Pass if |
|---|---|---|
| 1 | **Synthetic fingers with a known angle** (jagged ±1 px outline, nail curved 8°, true angles 150–176°) | Average error within ±1.0° at every size tested, and the spread between trials no larger than method 1's |
| 2 | **Repeat photos in one sitting** (real photos, same person, taken within 4 minutes) | Pooled spread (SD) no larger than method 1's |
| 3 | **Same finger on different days** (real photos; spread of each sitting's middle value) | SD no larger than method 1's |
| 4 | **Hand-labelled photos** | Average gap between the app and the label smaller than method 1's |
| 5 | **Healthy photos** | No healthy sitting comes out "worth discussing" (2 of 3 signs past their limit) |
| 6 | **Failures** | Gives a reading on at least as many photos as method 1 |

## How the photos are split
- **For choosing settings:** photos taken up to Oct 5, 2026.
- **Held back for the final check:** photos from Oct 6 onward (a second person on Oct 6, three other people on Oct 12–15) and anything taken later. Settings are not changed after looking at these.

## What does not change
- The limits (176°, 192°, 1.0), the ±3° "measure again" band and the 2-of-3 rule.
- Each stored result records which method measured it, so old and new results are never silently mixed.

## Outcome (Nov 17, 2026)
**Method 1 stays.** Full results: `2026-11-16-precision-findings.md`.
- **Best candidate:** the bottom of the dip found by a fitted parabola, averaged over three window sizes.
- **Rules 2 and 3 (spread):** passed, narrowly. About 4% steadier within a sitting (95% range ×0.90 to ×0.99) and 1.46° against 1.59° across days.
- **Rule 4 (hand labels):** the gap shrank by about 0.3°. Most of the gap turned out to be a difference in how the angle is drawn, not an error.
- **Rules 1, 5 and 6:** not run, because the candidate was dropped first.
- **Why it was dropped:** a 4% gain is too small to justify re-working every study number and mixing two method versions in people's histories.
- **Held-back photos:** only 6 pass today's checks, too few to confirm any setting. They were not used to choose anything.
