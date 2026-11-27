# Cuticle check: the rules it must pass

Written Nov 26, 2026, **before** the check was built or run. If it fails a rule, it doesn't ship and the result is recorded here.

## Why
- **The current method picks the largest inward dip** among spots where both fitted stretches are straight. A small skin ledge just behind the cuticle can make the real dip fail the straightness rule, so the method measures the dip's shoulder instead.
- **On 2 of 75 checked photos** this read about 20° too high (Oct 20, 2026: 20261020-164248 and 20261020-164315). One more photo (20261112-184034) has two dips of similar depth. See `2026-11-16-precision-findings.md`, section 8.

## What the check does
For a reading with a dip (below 180°), it walks along the nail side between 0.35 and 0.75 of the distance from the DIP joint to the fingertip. At each spot it computes the reading the app's own definition would give: straight fits over 0.12 of the tip–DIP length either side.

The photo is **not counted** (the app asks for another) when either of these holds:
- **The reading is more than 5° above the deepest point** along the nail side.
- **The nail side has two separate dips:** two low points at least 0.08 of that distance apart, each below 176°, with a rise of 4° or more between them.

## Rules (all must pass)
| # | Test | Pass if |
|---|---|---|
| 1 | The two Oct 20 shoulder readings | Both rejected |
| 2 | The other photos that pass today's checks (73) | At most 5% rejected (3 or fewer) |
| 3 | Drawn fingers with known angles (`Tools/angle-harness`) | Output unchanged: the check never runs inside the angle code |
| 4 | A drawn finger with a skin ledge behind the cuticle | Rejected |
| 5 | Drawn normal fingers, 150°–175° | None rejected |
| 6 | Clubbed outlines with no dip (180° or more) | Never rejected; they keep the "180° or more" path |

## What doesn't change
- Readings that pass are exactly what they were. The method version stays 1; the spec version goes to 2026-11-27.
- The limits, the margins and the 2-of-3 rule.

## Outcome (Nov 27, 2026): passed, shipped
| # | Result |
|---|---|
| 1 | **Pass.** Both Oct 20 shoulder readings rejected: 23.9° and 19.3° above the deepest point. |
| 2 | **Pass.** 1 of the other 73 rejected (1.4%): 20261112-184034, which has two separate dips. Its reading sits on one of them, but the photo has no single clear cuticle. |
| 3 | **Pass.** angle-harness output identical to `expected.txt`. |
| 4 | **Pass.** A drawn finger shaped like the Oct 20 photo (skin falling steeply into the cuticle with a small step, then a gently rising nail): the angle code read 174.9° on the shoulder, the deepest point was 148.9°, and the check rejected it. With the step smoothed away, the angle code read the dip (155.5°) and the check passed. |
| 5 | **Pass.** Drawn fingers at 150°, 160°, 170° and 175° all passed, with readings within 1.5° of the true angle. |
| 6 | **Pass.** The check doesn't run for readings of 180° or more. |

- **Where it lives:** `Detection/CuticleCheck.swift`, a new "Clear cuticle fold" row in the checks panel, and the capture flow's retake message: "The fold where your nail meets the skin wasn't clear in this photo. Hold your finger straight, side-on, and take it again."
- **Tests:** 7 new checks in `Tools/signs-harness` (88 in all).
- **Re-run it:** `Tools/accuracy-lab/accuracy-lab ambiguity <cache folders>` prints the rule 1 and 2 results; `photo-lab` prints the check for each photo.
- **What it means for the numbers:** with these three photos turned away, the across-days spread on the later photos is no longer inflated by misplaced cuticles. Re-work the repeat ranges when more people's sittings are in.
