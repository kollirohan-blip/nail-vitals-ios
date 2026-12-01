# Clubbed-finger photos from published case reports (Nov 30, 2026)

The second batch of clubbed photos from the internet, after `2026-11-28-web-clubbed-photos.md`.

**Read this as** photos taken by doctors for journal figures, run through the app's measuring code on the Mac. The clubbing in each was confirmed by the authors, not by us. Nothing here is a test on people with the app's camera.

## What was run
- **47 photos** from NIH Open-i (open-access case reports; CC BY, CC BY-NC or CC BY-NC-SA).
  - Files: `captures/web-clubbed/batch2-openi/` (git-ignored), with `credits.csv` (journal, caption, licence, source URL).
  - The tool's marked-up copies are in `annotated/` next to them.
  - Processed on the Mac only. Not viewed, not sent anywhere, not put in artifacts.
- **Path:** `photo-lab` on each photo (the app's own Detection code: hand pose, outline, `AngleAnalyzer`, signs, checks).
  - Where hand pose found no hand, the outline-only path (`--model right` and `--model left`) was tried too, as in the first batch.
- **Counts as a result** only if the app measures the photo and all of its photo checks pass.

## Results

| Outcome | Photos | What happened |
|---|---|---|
| Refused: hand turned | 33 | The back of the hand or nail faces the camera (knuckle spread past 0.42). The app asks for a retake. |
| No hand found | 7 | The outline-only path found no finger in 5 and gave a nonsense reading in 1 (nail angle 95°). It read the 7th, `o12`, as "worth discussing", but that photo fails the background check (23.3, needs 24) and shows several fingers lying flat. |
| Hand found, no reading | 2 | The app couldn't tell which side the nail was on. |
| Measured, photo checks failed | 3 | `o05` and `o06` failed "finger straight"; `o06` also failed the background check. `o27` failed "finger straight". `o06` and `o27` would have read "worth discussing". |
| Measured, photo checks passed | 2 | Both read "Typical". See below. |

**So no photo gives a result that counts.** The batch adds no evidence that the app detects clubbing, for or against.

## The two "Typical" readings
- **`o07`:** the clubbed finger is one small panel of a four-panel figure. The finger lies sideways (76° from upright), and the fingertip-to-knuckle distance is about 24 pixels, so the app has almost nothing to measure.
- **`o38`:** the finger lies sideways (89° from upright), and the measurement broke: fingertip angle 289°, and no thickness ratio could be worked out.
- **Neither photo could reach the clubbing measurement in the app.** It only measures from the live camera (the photo picker exists only in the two beta tests), and the camera won't take a photo unless:
  - the finger is within 18° of upright;
  - it fills 24–36% of the frame height (`GuidanceEngine`: target 0.30 ± 20%);
  - hand-pose confidence is at least 0.3.
- Across the 40 photos where a hand was found, the median finger lay 85° from upright. Only 2 photos (`o15`, `o28`) would meet the camera's size, upright and confidence rules, and the app refuses both as hand turned.

## Why journal photos don't work
- Doctors photograph clubbing from above (several fingers, nails facing the camera) or in a side view with the hand lying flat. The app needs one finger held upright and side-on, the way the live camera guides you.
- Many figures are multi-panel (an X-ray, a scan and the fingers), and Open-i serves them at about 512 pixels, so each finger is small.
- This matches the first batch (10 Wikimedia Commons photos: 9 refused, 1 "measure again").

## What we can and can't say
- **Can:** the app refuses photos it can't measure properly rather than guessing. 40 of 47 got no number at all, and the camera's own rules would stop the rest from being taken.
- **Can't:** that the app detects clubbing in these photos. Don't use this batch as accuracy evidence or put numbers from it on the landing page.
- **The clubbing evidence stays as it was:** the simulated fingers (all 120 clubbed steps flagged, all 96 healthy steps typical; `2026-11-28-clubbing-ladder.md`).
- **The only way to real clubbed results** is someone with clubbing scanned with the app's camera, with consent and a doctor's confirmation (master list B1).
