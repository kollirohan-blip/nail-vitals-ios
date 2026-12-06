# Pose correction for the nail angle: rules written before testing (Dec 5, 2026)

## What is being tried
Correct each nail-angle reading for the pose that hand pose already measures on every photo:
- hand turn (knuckle spread);
- fingertip bend (DIP flexion);
- fingertip tilt toward or away from the camera (apparent finger length ÷ thickness);
- camera distance (the finger's share of the frame).

On Nov 16 these looked real but small: 15–25% of the spread within a sitting (`2026-11-16-precision-findings.md`, section 2). They weren't adopted because only about 50 checked photos existed.

## How it is fitted
- **Within sittings only:** each sitting gets its own baseline, so differences between people can't leak into the slopes.
- **Fit set:** photos up to Oct 15, 2026 that pass today's checks (the Nov 16 set).
- **Centred** on the fit set's middle pose, so an ordinary pose gets no correction.
- **Each factor's correction is capped at ±3°,** so an unusual pose can't be pushed far.
- **Only factors whose slope keeps the same sign** in both halves of the fit set (first-timers Sep 29–30 vs everything later) are kept.

## Test set (not used for fitting)
- Photos from Oct 17, 2026 on, plus **every December repeat scan**.
- The decision is made only once the December scans are in: at least 4 new sittings.

## Pass if all of these hold
1. **Across days:** on the test set, the SD of sitting middles drops by at least 15% with the correction.
2. **Within a sitting:** on the test set, the SD doesn't rise by more than 5%.
3. **Healthy volunteers:** no checked photo becomes "worth discussing", and the average nail angle moves by 1° or less.
4. **Simulated fingers:** the clubbing ladder's three rules still pass. The simulated fingers have neutral pose, so the correction should be about 0.
5. **Signs agree:** every kept factor's slope has the same sign in the fit set and the test set.

## If it fails
Nothing changes in the app. The result is recorded here either way, along with whether the correction explains the Oct 20 low sitting (156° against the usual ~167°).

## If it passes
- The method version goes from 1 to 2.
- Results from different method versions aren't compared in History (already built in, `Signs/Provenance.swift`).
- The "What we've tested so far" numbers are recomputed with method 2.

---

## Outcome (Dec 5, same evening): fails; nothing changes in the app

**How it was run:**
- All 121 volunteer captures were re-outlined with today's code (`captures/_cache/all-2026-12-05`).
- `accuracy-lab posedata` (new) exported every photo's reading, checks and pose factors.
- Fitted in Python (scratch script; the method is described here).
- Photos passing today's checks and the cuticle check: 72. Fit set: 61 photos in 23 sittings. Test set: 11 photos in 4 sittings.

**Slopes, within sittings, fit set:**

| Factor | Slope | t | Sign in the two halves (Sep 29–30 \| Oct 1–15) |
|---|---|---|---|
| Hand turn (knuckle spread) | −5.3° per unit ± 4.5 | −1.2 | **+3.7 \| −5.3 (flips)** |
| Fingertip bend | −0.20° per degree ± 0.23 | −0.9 | **+0.23 \| −0.06 (flips)** |
| Length ÷ thickness (tilt) | +3.3 ± 2.2 | +1.5 | **−1.2 \| +5.2 (flips)** |
| Finger's share of the frame | −23.5 ± 10.0 | −2.4 | −72 \| −2 (same sign; alone, it flips: −60 \| +7) |

- **Rule 5 fails:** no factor keeps a stable sign.

**What the correction would do anyway (all four factors, fitted on the fit set):**

| | Without | With |
|---|---|---|
| Within a sitting, fit set, leave-one-sitting-out | 1.72° | 1.69° |
| Between sittings, P1, leave-one-sitting-out | 1.59° | **2.15° (worse)** |
| Within a sitting, test set | 1.13° | **1.41° (worse)** |
| All P1 sittings, 95% range | ±7.6° | **±7.9° (worse)** |
| Healthy average | 166.5° | 166.4° |

**Oct 20 is not a pose effect:**
- The correction moves that sitting by only 0.3° (156.6° → 156.3°).
- Its fingertip bend (−6.4°, −6.7°) and hand turn (0.26–0.27) were matched or exceeded by P1's own Oct 5, 2:35 PM sitting (bend −6.7° to −6.9°, turn 0.22–0.35), which read 167.7°–169.2°, a normal value.

**Where the ±7.6° comes from:** almost all of it is that one sitting.
- **Without Oct 20:** P1's 9 sitting middles have an SD of 2.10°, a 95% range of ±4.1°.
- **Oct 20 can't be dropped:** it passed every check, and Rohan's own dots agreed with the app.
- **The December repeat scans** will show whether it was a one-off.

**Hypothesis for later, not adopted and not tested:** the sharper fold that day may come from how the fingertip was pressed or held, in a way hand pose can't see.
