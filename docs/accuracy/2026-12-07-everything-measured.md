# Everything we've measured (Dec 7, 2026)

Every photo and scan done so far, re-run through today's app code on Dec 7. All the numbers are in one place, so the RSQ video, the deck and the judges' answers use the same ones.

- **Method:** `photo-lab` (the app's own Detection code), then the app's photo checks:
  - sharp photo, background contrast ≥ 24;
  - finger straight (DIP −7.5…2.5°, PIP −8…9°);
  - hand not turned;
  - clear cuticle fold (gap ≤ 5° and no two separate dips).
- **"Passed"** means the app would count the photo; any check failing means it asks for a retake.
- **The phone was pulled again today.** Nothing new since Nov 27 (10 captures, 3 sessions in History).

## At a glance

| What | How many | Result | What it can claim |
|---|---|---|---|
| Real photos of healthy fingers (app + texted) | 139 photos; 84 passed every check | 83 Typical, 1 Measure again, **0 flagged** | The healthy baseline; no false alarms |
| First-time users on a teammate's phone (Nov 26) | 9 adults, one assessment each | **9 of 9 Typical** | App results from new users. The photos aren't on the Mac, so they haven't been re-checked |
| Simulated fingers, healthy → clubbed | 792 (693 geometry + 99 rendered photos) | **120/120 clubbed flagged, 96/96 healthy Typical** | The maths tracks known shapes; flags where the published limits say |
| 3D-printed sleeves on a real finger (Nov 27) | 6 photos | Clubbed sleeve flagged 3/3; healthy sleeve "measure again" 3/3 (knuckle hidden under the plastic) | A check of the maths, not people. If shown, show both results |
| Clubbed photos from the internet | 57 (10 Wikimedia + 47 case reports) | No result that counts; the checks refused bad poses | The app refuses rather than guesses. Not accuracy evidence |
| Hand-placed labels | 9 photos | See section 6 | Agreement with a person's own measurement |

**"931 finger photos measured"** = 139 real + 792 simulated. It doesn't include the 9 first-time users (no photos on the Mac), the sleeves or the internet photos.

## 1. Healthy volunteers: 139 real photos

| | Count |
|---|---|
| App photos (124, from Sep 29 to Nov 27, 13 days) + texted photos (15) | 139 |
| Passed every check | **84** (75 app + 9 texted) |
| Retake reasons (a photo can have several) | bent 32, blurry 16, background 12, cuticle 7, turned 4 |
| Results of photos that passed | **83 Typical, 1 Measure again, 0 Worth discussing** |
| Would-be false alarms that a check caught | **2 of 2** (one turned hand on a poor background; one bent and turned) |

**The three signs, on the 84 photos that passed:**

| Sign | Ours (mean ± SD) | Range | Published healthy | Limit | Under the limit |
|---|---|---|---|---|---|
| Nail angle (Lovibond) | **166.4° ± 3.0** (n = 83) | 156.2–173.3° | 168.3° ± 3.6 (Bentley, Lancet 1976) | 176° | **83 of 83** (highest 2.7° below) |
| Fingertip angle (hyponychial) | **178.2° ± 3.2** | 170.1–187.0° | 178.9° ± 4.7 (Husarik 2002) | 192° | **84 of 84** |
| Thickness ratio | **0.82 ± 0.03** | 0.76–0.90 | below 1.0 (Myers & Farquhar, JAMA 2001) | 1.0 | **84 of 84** |

- **App photos only (75)** average 166.5° / 178.2° / 0.815. This is the "166.5°" on the app's card.
- **One photo read "no dip"** and got "measure again". Under the cuticle check, that counts as past the limit, so "measure again" is the safe answer.

**Repeatability (photos that passed, tagged people):**
- 28 sittings, 16 of them with 2+ photos.
- Within a sitting, the nail angle moves by an SD of **1.6°** pooled. For the practiced user (P1, 11 sittings), it's **1.1°**.

**By person (photos that passed):**

| Who | Photos | Days | Nail angle | Fingertip | Ratio |
|---|---|---|---|---|---|
| P1 | 47 | 8 | 166.2° | 177.5° | 0.817 |
| P2 | 6 | 3 | 166.3° | 177.2° | 0.803 |
| P3 | 2 | 1 | 163.7° | 177.3° | 0.796 |
| P4 | 1 | 1 | 168.9° | 178.1° | 0.802 |
| Untagged family sittings (Sep 29–30) | 19 | 2 | 167.3° | 180.4° | 0.816 |
| Texted photos | 9 | 9 | 165.5° | 177.7° | 0.836 |

**Skin tone (ITA° from a finger patch, approximate):**
- By person, the middle values run **light to brown**: P3 and P4 light, P2 intermediate, P1 and the family sittings brown.
- No photo was flagged at any tone.
- Single photos swing a lot with lighting (one person's photos span about 100 ITA points). Texted photos read darker still, so only the per-person range is claimed.

## 2. First-time users on a teammate's phone (Nov 26)
- **Who:** 9 adults, left index finger, coded F1–F9 (no names here). Consent from Rohan.
- **The app's own results:** **all 9 Typical.**
  - Nail angle 169.5° ± 4.0 (161.9–174.6°).
  - Fingertip 177.4° ± 4.7.
  - Ratio 0.82 ± 0.05.
- **Caveats:**
  - Scanned the day before the cuticle check shipped. That check turns away about 4% of photos and doesn't change the ones it accepts.
  - The photos are still on that phone. To re-check them on the Mac, plug the phone into the Mac (`Tools/pull-captures.sh`) or AirDrop them.

## 3. The healthy average per person (each person counted once)
Counting people rather than photos stops one practiced user's 47 photos from setting the average.

| Group | People | Nail angle | Fingertip | Ratio |
|---|---|---|---|---|
| Tagged volunteers (P1–P4) | 4 | 166.3° ± 2.1 | 177.5° ± 0.4 | 0.80 |
| First-time users (F1–F9) | 9 | 169.5° ± 4.0 | 177.4° ± 4.7 | 0.82 |
| **All identified volunteers** | **13** | **168.5° ± 3.8** | **177.5° ± 3.9** | **0.82 ± 0.04** |
| Published (Bentley 1976 / Husarik 2002) | | 168.3° ± 3.6 | 178.9° ± 4.7 | < 1.0 |

- **The 13-person average matches the published value** within 0.2° on the nail angle, with nearly the same spread.
- **It relies on the 9 first-time users' app results,** which haven't been re-checked on the Mac yet.
- **Not included:** the untagged family sittings and the texted photos, because we can't tell how many people they are.

## 4. Has it got tighter? (photos that passed the checks of the day)

| When | Photos | Nail angle | Fingertip | Ratio |
|---|---|---|---|---|
| Oct 2 (crop outline) | 40 | 167.0° ± 3.8 | 178.5° ± 4.4 | 0.825 |
| Oct 2 (blurry photos excluded) | 31 | 166.8° ± 3.5 | 179.0° ± 4.5 | 0.816 |
| **Dec 7 (all checks)** | **84** | **166.4° ± 3.0** | **178.2° ± 3.2** | **0.82 ± 0.03** |

- **Tighter: yes.**
  - Nearly 3× the photos, and the spread fell from ±3.8° to ±3.0° (nail angle) and from ±4.4° to ±3.2° (fingertip).
  - The checks did most of it: within a sitting, the spread went from 2.6° to 1.7° when they were added (Nov 16 findings).
- **The photo average moved 0.6° lower,** still within 2° of the published 168.3°.
- **Per person (section 3)** it lands at 168.5°.
- **The spread is smaller than the published studies',** partly because one person supplies over half the photos. Don't present that as better than published.

## 5. Clubbed shapes (simulation and prints)
- **Simulated ladder** (Nov 27, `2026-11-28-clubbing-ladder.md`): 11 steps, healthy to clubbed.
  - On the healthy steps, the app's average lands **within 0.1–0.4° of the true nail angle** (0.3° on average), within 0.2° on the fingertip angle and within 0.001 on the ratio.
  - All 120 clubbed assessments were flagged; all 96 healthy assessments were Typical.
- **Printed sleeves** (`2026-11-27-printed-sleeves.md`): the clubbed sleeve was flagged 3/3.
  - The healthy sleeve read "no dip" (measure again) 3/3, because hand pose can't see the knuckle under the plastic.
  - With the knuckle placed at the crease, both read correctly.

## 6. Agreement with a person's own measurement (Nov 16 findings)
- **9 hand-labelled photos:**
  - The labeller's three dots give about 2.6° more than the app. The gap comes from two definitions (dots vs fitted lines), not an error.
  - Measured the app's way between the labeller's own dots, the app is 1.6° below (4 photos).
  - Fingertip angle within 1.6°; ratio within 0.013.

## 7. Internet clubbed photos (57)
- **10 Wikimedia:** 9 refused (turned hand, no hand found), 1 "measure again".
- **47 case reports:** none gave a result that counts. 40 got no number at all; the camera's own rules would stop the rest.
- **What it shows:** the safety checks never let a wrong "typical" through. It is not detection evidence.

## Still to come
- **Real clubbed fingers** scanned in the app's pose (consent plus a doctor's confirmation). This is the only real detection test in people.
- **The 9 first-time users' photos** copied to the Mac, so they can be re-checked and their skin tone measured.
- **The December repeat scans,** for a ± figure on your own readings.
