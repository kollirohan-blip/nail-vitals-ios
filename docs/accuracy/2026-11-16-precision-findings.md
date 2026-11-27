# Clubbing measurement: what limits its precision, and what was tried

Nov 16–17, 2026. Every number here was produced by `Tools/accuracy-lab` from the saved captures (107 unique photos, Sep 29 – Oct 15, 2026). Nothing was typed in from memory. To re-run: see `Tools/accuracy-lab/README.md`.

## Summary
- **The current method (method 1) stays.** Ten other ways of placing the cuticle and reading the angle were tried on the real photos. The best was 4% steadier, which is too little to justify re-working every study number.
- **The quality checks added on Oct 11 matter most.** Applied to the old photos, they cut the spread between repeat photos by a third.
- **What's left is mostly how the finger is held,** not the software. The outline step causes about a fifth of the remaining spread.
- **The "app reads 3° below hand labels" gap is explained.** It comes from two different ways of drawing the angle, not from an error.
- **One rule looks too narrow:** the "measure again" margin on the depth ratio (±0.03) is about half of how far an assessment really moves (±0.055). Not changed; it's the team's call.

## 1. Where the spread comes from
Spread = standard deviation (SD) of the profile angle among repeat photos in one sitting (same person, within 4 minutes).

| Photos included | Photos | Sittings with repeats | SD within a sitting |
|---|---|---|---|
| Everything the old app accepted | 79 | 18 | 2.56° |
| Only photos passing today's checks (straight finger, plain background) | 50 | 12 | **1.72°** |

**What the 1.72° is made of:**
| Source | How it was measured | Size |
|---|---|---|
| The outline step (mask) | Each photo outlined 7 times on slightly shifted crops; SD across the 7 | 0.74° (about 18% of the variance) |
| Hand turn, fingertip tilt, finger bend, as far as hand pose can see them | Regression within sittings | about 15–25% of the variance |
| How the finger is held, in ways the app can't currently see | The remainder | most of it |

**Other signs, same photos:** hyponychial angle 1.71° within a sitting (outline step 0.36°); depth ratio 0.015 (outline step 0.004).

**Across days** (one person, 7 sittings, each sitting's middle value): profile angle SD 1.59°, hyponychial 1.26°, depth ratio 0.028.

## 2. Things that move a reading (within sittings, today's checks applied, 51 photos)
| Factor | Effect on the profile angle | Strength of evidence |
|---|---|---|
| **Hand turned** (knuckle spread, 0.05–0.38 in these photos) | −8.7° per unit (± 3.7) | About 2.3 standard errors |
| **Fingertip bent toward the palm** (DIP bend) | −0.48° per degree (± 0.20) | About 2.4 |
| **Apparent finger length ÷ thickness** (drops when the fingertip tilts toward or away from the camera) | +4.5° per unit (± 1.9) | About 2.3; the direction and size match what tilt geometry predicts |
| **Camera distance** (finger's share of the frame, 27%–45%) | −0.29° per % (± 0.08) pooled, but **not consistent between people**: none for the person with the most photos (+0.07 ± 0.09, 33 photos); −0.60 ± 0.14 in the untagged Sep 29–30 photos (13 photos) | Mixed. The October guess of +0.3 to +0.5° per % is **not supported**. |

- **Practice matters more than any of these.** With today's checks applied, the practiced user's repeat photos spread by about 1.0° within a sitting (33 photos). The first-time users of Sep 29–30 spread by about 2.5° (13 photos). The pooled 1.72° mixes the two.
- **Hand turn and the depth ratio:** +0.11 per unit of spread (± 0.03), about 4 standard errors. Across the allowed range of turn that is about 0.04, more than the ratio's ±0.03 margin. The effect is clear for the one person with many sittings and not yet visible in the others (too few photos).
- **Tightening the turn limit doesn't help:** limiting knuckle spread to 0.30 keeps 92% of photos but the spread stays at 1.8°.
- **Corrections were not adopted.** Each effect is real-looking but small, and the photos held back for checking (Oct 6 on) include only 6 that pass today's checks. A correction fitted on this little data could make new people's readings worse. They stay as candidates until more people are scanned. Every reading already stores these factors, so a correction can be tested later on the same data.

## 3. Methods tried against the rules written beforehand
Rules: `2026-11-16-profile-angle-v2-criteria.md`. "Spread vs method 1" is the ratio of within-sitting SDs with a 95% range from re-drawing the sittings 2,000 times (below 1 = steadier).

| Method | What it does differently | Spread vs method 1 (today's checks) | Outcome |
|---|---|---|---|
| Two curved pieces joined at the cuticle, fitted to the whole nail side | Finds the cuticle as the best join; reads the angle from the pieces | SD 5.5° against 2.25° | **Rejected.** Real outlines aren't two simple curves. |
| Two straight pieces joined at the cuticle | Same, straight pieces | SD 2.9° against 2.25° | **Rejected.** |
| Bottom of the dip by a fitted parabola, one window size | Smooths the single deepest sample | ×0.97 to ×0.99 | Tiny gain |
| Centre of the dip, various window sizes | Uses the dip's centre of mass | ×0.93 to ×1.06 | No clear gain |
| **Bottom of the dip by a fitted parabola, averaged over three window sizes** | The best candidate | **×0.90 to ×0.99** (about 4% steadier; across days 1.46° against 1.59°) | **Not adopted:** a 4% gain doesn't justify re-deriving every published number |
| Window sizes set by finger thickness instead of joint spacing | Removes hand pose's joint jitter from the window length | ×0.87 to ×1.09 | No clear gain |
| Middle or average of 7 outlines per photo | Averages out the outline step | 1.72° → 1.81° within a sitting | **Rejected.** No gain. |

- **Picking the deepest point does not pull readings low** on real photos: the standard outline's reading differs from the average of 7 outlines by +0.04°.
- **The synthetic test overstates noise.** Its fingers are a quarter the size of real photos, with ±1 px jitter. That is where its 2–3° low readings come from.

## 4. The gap with hand labels
On 9 hand-labelled photos, the labeller's three dots give an angle about 2.6° higher than the app.

| Step | Average on those 9 photos |
|---|---|
| The labeller's three dots (snapped to the outline) | 169.8° |
| Three points from the outline at the labeller's own cuticle and distances | 169.6° (reproduces each label within 0.6°) |
| Fitted lines over the same stretches, same cuticle | 168.3° (**1.3° lower**: the fold is rounded, so a line from the corner itself is flatter than a line along the nail) |
| The app (deepest point of the dip, 0.12 L stretches) | 167.2° (another 1.1° lower: a different cuticle position) |

- **So the gap is two definitions, not an error.** Three dots and two fitted lines measure slightly different things.
- **For the rater study:** `photo-lab --report` now also lists each rater as "<name>+lines", measured the app's way between the rater's own dots. On the 4 photos with both, the app is 1.6° below the rater (95% limits −3.7° to +0.5°), against 3.0° below with three dots.

## 5. What would actually make it steadier
In order of expected gain:
1. **Seeing the finger's pose in 3D** (the iPhone 14 Pro's depth sensor), so tilt and turn can be checked or corrected. This is the only route that attacks the largest part of the spread. It is a new capture pipeline and is untested.
2. **More people's repeat sittings** with today's checks, so the turn and bend corrections in section 2 can be confirmed or dropped.
3. **Five readings per assessment instead of three** when a result is near a limit. Expected gain across days: about 9%.

## 6. What changed in the app as a result
- **Nothing in the measurement itself.**
- **Each saved result now records** the method version, spec version, limits, margins and how readings were combined (`Signs/Provenance.swift`). History won't compare results made by different method versions.
- **A written spec** of every number: `measurement-spec.md`.
- **24 new automated checks** for the spec's rules and the records.
- **Wording:** "How accurate is this?" is now "What we've tested so far"; percentiles are labelled as estimates; the Nail Vitals Index is labelled experimental.

## 7. Open questions for the team
- ~~**Depth ratio margin:** widen ±0.03 to about ±0.05?~~ **Done Nov 26** (team's decision). The re-check with 14 later photos gave ±0.061 across days (10 sittings, one person), so ±0.05 is in line.
- **Which "±" to quote:** the app shows "± 3°". Re-worked today it is ±3.1° (one person, 7 sittings, today's checks). The deck's ±3.4° used two people. All round to **about ±3°**; quote it that way.

## 8. Nov 26 addendum: cuticle placement can jump
14 later photos from the phone (Oct 17 – Nov 15) were added as a fresh check (`accuracy-lab ambiguity`).
- **On 73 of 75 checked photos, method 1 measures the bottom of the dip:** the median gap between its reading and the deepest reading along the nail side is 0.0°.
- **On 2 photos (both Oct 20, 4:42 PM) it measured the shoulder,** about 20° above the dip (172° against 148–152°). Two other photos from the same sitting read 156–157°, so that sitting jumped by 15°. On one of them the phone read 157.7° and the Mac 171.1°.
- **Why:** a small ledge in the skin just behind the cuticle (the outline steps about 3 px in one sample) makes the "both stretches straight" rule reject the real dip, so the next-best point on its shoulder wins. Slightly different outlines flip the choice.
- **What it means:** a rare failure, but a large one, and it inflates the across-days spread (profile ±3.1° → ±4.5° with these photos).
- **Planned fix:** recognise the ambiguity (a much deeper reading next to the chosen one, or two separate dips) and ask for another photo instead of reporting either number. Rules to write before testing: no accepted reading more than 5° above the deepest point; retakes on at most 5% of good photos.
