# accuracy-lab

Tries measurement methods on every saved capture, without re-running Apple's Vision each time. It uses the app's own measuring code, so a result here is what the app would give on the same photos.

## Run it
1. **Cache the outlines** (once, and again after new captures are pulled). From the repo's `captures/` folder:
   ```bash
   ../nail-vitals-ios/Tools/photo-lab/photo-lab <capture folders> --dump _cache/<name> --no-annotated
   ```
   Add `--jitter 6` to also outline each photo 6 more times on slightly shifted crops (for the `jitter` report).
2. **Build:** `./build.sh`
3. **Reports:**
   | Command | What it prints |
   |---|---|
   | `./accuracy-lab real <cache folders> [-v]` | Each method's spread within sittings and across days, on all photos, on photos passing today's checks, and on the two halves of the split; where each method puts the cuticle; the hand-label comparison. `-v` adds one line per photo. |
   | `./accuracy-lab repeatability <cache folders> [--json file]` | The spreads the app and the notes quote, from photos passing today's checks. |
   | `./accuracy-lab jitter <jitter cache folder>` | How much a reading moves when only the outline is redone. |
   | `./accuracy-lab diagnose <cache folders> <name prefix>` | The reading at each position along the nail side, for chosen photos. |

## Rules
- **The cache lives under `captures/`,** which git ignores. It holds outlines and numbers, no photos.
- **Write the pass/fail rules before trying a new method** (see `docs/accuracy/2026-11-16-profile-angle-v2-criteria.md`), and keep some photos back for the final check.
- **Findings so far:** `docs/accuracy/2026-11-16-precision-findings.md`.
