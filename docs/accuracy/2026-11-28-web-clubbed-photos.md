# Clubbed-finger photos from the internet

Nov 27, 2026. **Photos from the internet, small number, diagnosis not confirmed by us.**

## Where they came from
- **Source:** 10 openly licensed photos from Wikimedia Commons' "Nail clubbing" category: CC BY-SA, CC BY, CC0 or public domain.
- **Storage:** in `captures/web-clubbed/` (git-ignored), with authors and licences in `credits.csv`.
- **Not used:** of the category's 13 photos, one front view, a second photo of the same patient's hands, and one very small image.
- **Handling:** measured on the Mac with `photo-lab`, the app's own code. No points were placed by hand, and the photos weren't sent anywhere.

## What the app does with them
These photos weren't taken for the app. They're mostly views of the back of the hand or several fingers, not one finger raised side-on. The app's checks refuse to measure a hand in the wrong pose, and that's what happened.

| Photo | What the app does |
|---|---|
| w01 | Retake: hand turned toward the camera |
| w02 | Couldn't measure: no hand found (a cropped single finger) |
| w03 | Retake: hand turned |
| w04 | Retake: hand turned, and blurry |
| w05 | Retake: hand turned (and the raised finger is the middle finger) |
| w06 | **Measured:** nail angle 174.3°, fingertip angle 195.0°, ratio 0.997. **Measure again**: one sign past its limit, two close to theirs |
| w07 | Retake: hand turned (the clear-cuticle check would also refuse it) |
| w08 | Retake: hand turned |
| w09 | Couldn't measure: no outline found |
| w10 | Retake: hand turned |

- **The only photo in a usable pose (w06) wasn't called typical.**
- **No photo of a clubbed finger came out "typical".** The checks turned away every photo they couldn't measure properly.

## For diagnosis only: readings if the turned-hand check were skipped
Not what the app shows. Listed to see what the measuring code would have said.

| Result | Photos |
|---|---|
| Worth discussing (no dip, fingertip angle 196–202°) | w01, w03, w08 |
| Worth discussing, but on the middle finger | w05 |
| Typical, with nonsense values (e.g. fingertip angle 140°, ratio 0.18), so the outline was wrong | w04, w10 |
| Turned away by the clear-cuticle check (the reading sat 21° above the dip) | w07 |

- **Why the checks matter:** the two "typical" readings come with impossible values. That's exactly what the turned-hand and clear-cuticle checks exist to stop.
- **The outline-only path doesn't fit these photos.** It's built for printed model fingers on a stand, not for hands, so it isn't used for them.

## What this means
- **Internet photos can't measure how well the app detects clubbing.** They aren't in the app's pose.
- **They do show the safety checks working on real clubbed hands:** no wrong "typical" result reached the screen.
- **The next physical test is the 3D prints.** After that, real clubbed fingers scanned in the app's pose.

**Second batch (Nov 30):** 47 photos from published case reports. None gave a result that counts; see `2026-11-30-openi-clubbed-photos.md`.
