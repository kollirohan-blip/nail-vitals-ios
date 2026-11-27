# Printed sleeves scanned on the phone (Nov 27, 2026)

This is the first physical clubbed test: the two 3D-printed fingertip sleeves from `~/Downloads/NailVitals-3D-print/SPEC.md`, worn on Rohan's right index finger and scanned with the app.

**Read this as** printed models of known shape, one wearer, one afternoon. It checks the measuring pipeline end to end. It is not a test on patients.

## What was scanned
All the files are in `captures/phone-2026-11-27/` (git-ignored). The app's results are from the phone; the replays are from `photo-lab`.

- **Bare finger, for reference:** 1 assessment of 3 readings, at 16:35–16:36.
- **Healthy sleeve:** 3 photos. 1 on a light wall, 2 on a wooden table.
- **Clubbed sleeve:** 3 photos. 1 on the wall, 2 on the table; 1 of the table photos was taken in model-finger mode.
- **One more photo** was refused as "hand turned" (finger tilted 48°). That refusal is correct.

**Which sleeve is in which photo** was worked out from the outline. Each photo's outline was compared with both printed designs, with every size measured in units of the design's knuckle depth so camera distance cancels out:
- The clubbed photos match the clubbed design within 0.29–0.58 mm (root-mean-square).
- The healthy photos match the healthy design's depth within 0.5 mm at every point, and fit the clubbed design much worse (1.6–1.8 mm).

## Results
Designed values come from SPEC.md: healthy 167.2° / 178.4° / 0.83; clubbed no dip / 199.5° / 1.16.

| Photo | Sleeve | Nail angle | Fingertip angle | Thickness ratio | Result |
|---|---|---|---|---|---|
| 163552–163610 | none (bare finger) | 165.0 / 163.9 / 166.9° | 177.4 / 176.8 / 175.8° | 0.83 / 0.84 / 0.84 | Typical |
| 163956 | healthy | no dip | 190.8° | 0.97 | refused on the phone (low background contrast); replay: measure again |
| 164010 | healthy | no dip | 187.7° | 0.92 | Measure again |
| 164126 | healthy | no dip | 185.9° | 0.98 | Measure again |
| 163859 | clubbed | no dip | 202.6° | 1.13 | Worth discussing (replay) |
| 164037 | clubbed | no dip | 204.2° | 1.10 | refused on the phone (low background contrast); replay: worth discussing |
| 164048 | clubbed | no dip | 202.6° | 1.10 | Worth discussing |

- **Clubbed sleeve: flagged on all 3 photos.** No dip, as designed. The fingertip angle read 3–5° high and the ratio 0.03–0.07 low; every reading stayed well past its limit.
- **Healthy sleeve: read as "no dip" on all 3 photos**, so the app said "measure again" rather than "typical". It never said "worth discussing".
- **The bare finger matched its earlier readings** (Nov 15: 164–169° / 176–178° / 0.80–0.82).

## Why the healthy sleeve read "no dip"
- **The app looks for the cuticle between 0.25 and 0.65 of the distance from the fingertip to the last knuckle.** The knuckle comes from Apple's hand-pose model.
- **On the sleeve, hand pose can't see the knuckle crease**, which is under the plastic. It put the knuckle **4.6–6.1 mm toward the tip** from the sleeve's own crease line.
- **That shortened the distance,** so the sleeve's cuticle sat at **0.67–0.73** of it, just past the end of the search band. With nothing inside the band, the app reported no dip.
- **Check:** the same photos were replayed with the knuckle placed at the sleeve's crease. Everything else was left to the app.

| Photo | Nail angle | Fingertip angle | Thickness ratio | Result |
|---|---|---|---|---|
| 163956 healthy | 167.1° | 177.4° | 0.86 | Typical |
| 164010 healthy | 171.6° | 177.7° | 0.85 | Typical |
| 164126 healthy | 169.1° | 175.6° | 0.87 | Typical |
| 163859 clubbed | no dip | 193.6° | 1.17 | Worth discussing |
| 164048 clubbed | no dip | 203.0° | 1.16 | Worth discussing |

- **With the knuckle in the right place,** the healthy sleeve reads typical, within 4.4° / 2.8° / 0.04 of its designed values. The clubbed sleeve stays flagged, with its ratio within 0.01.
- **So the measuring maths reads both printed shapes correctly.** The miss on the healthy sleeve comes from where hand pose puts the knuckle on a covered finger.
- **The knuckle position affects all three signs,** because the fingertip angle and the ratio are measured from it too. That's why the healthy sleeve's fingertip angle and ratio also read high on the phone.

## Is this a problem on real fingers?
- **On Rohan's bare finger today,** the cuticle sat at about 0.5 of the fingertip-to-knuckle distance, well inside the band.
- **Across the earlier captures,** a few real readings sat at about 0.6. That is an approximate measure, because the app's exact fingertip point isn't saved. The band's end is closer to real cuticles than it looked, so it deserves a proper check.

## Decision: no app change because of the sleeves (Rohan, Nov 27)
- **The prints aren't close enough to a real finger** to tune the app on. They have no skin texture, no crease and no real nail, they're hollow plastic over a finger, and hand pose can't see the knuckle under them. Changing how real fingers are measured to suit a sleeve could make real readings worse.
- **What the sleeves can say:** with the knuckle in the right place, the app's maths reads both designed shapes correctly. Hand pose on a covered finger is a sleeve problem, not evidence about real fingers either way.
- **Wording:** "printed shapes of known geometry, scanned on the phone: a check of the measuring maths, not a test on people." If the sleeves are shown, both results are reported, including the healthy sleeve's miss and its cause.
- **The search band near real cuticles** (see above) is a separate question. Only real-finger photos can answer it.

## Other things this session showed
- **Background:** the beige sleeve on the wooden table and on the off-white wall was refused twice for low contrast. A plain white or dark background works better for the sleeves.
- **Model-finger mode with a sleeve on a real finger:** the "finger straight" check fails (3 of 4 checks), because that mode works out the joints from the outline of a standing model. Sleeves belong in a normal assessment.
