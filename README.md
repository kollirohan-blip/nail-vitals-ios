# Nail Vitals

An iPhone app that checks for **finger clubbing** from one side-view photo of a finger.

Clubbing is a change in the shape of the fingertip and nail that can be a sign of lung or heart disease. Doctors usually judge it by eye. Nail Vitals measures three published signs of it instead: the **Lovibond angle**, the **hyponychial angle** and the **depth ratio**.

**It's a screening aid, not a diagnosis.**

- **Website:** https://kollirohan-blip.github.io/nailvitals/
- **Demo video:** https://youtu.be/oGMdpsyL3q8
- **Built with:** Swift and SwiftUI, Apple Vision hand-pose detection, HL7 FHIR export and VoiceOver support

## How it works

1. **Finds the finger.** Apple Vision locates the hand and the fingertip joints in the photo.
2. **Measures it.** The app traces the finger's outline and measures the three clubbing signs from it.
3. **Checks the photo first.** Shots that are blurry, badly framed or badly lit are rejected before any result is shown.
4. **Keeps only numbers.** The history stores the measurements and never the photos. Results can be exported as HL7 FHIR.

## How it was tested

These figures come from [`Signs/validation.json`](nail-vitals-ios/NailVitals/NailVitals/NailVitals/Signs/validation.json).

- **Healthy volunteers:** 139 photos. 84 passed every photo check, and none of those were flagged.
- **Skin tones:** light to brown (by ITA°).
- **Average nail angle:** 166.5°. The published average is 168.3°.
- **Simulated fingers:** 11 steps from healthy to clubbed. All 120 clubbed fingers were flagged, and all 96 healthy ones were rated typical.

The method is written up in [`docs/accuracy/`](docs/accuracy/), starting with [`measurement-spec.md`](docs/accuracy/measurement-spec.md).

## Where things are

| Path | What it holds |
|---|---|
| [`nail-vitals-ios/`](nail-vitals-ios/README.md) | The Xcode project, the app source and the measuring tools |
| [`docs/accuracy/`](docs/accuracy/) | The measurement spec and the accuracy write-ups |
| [`docs/superpowers/`](docs/superpowers/) | The v2 design spec and build plans |
| `server/gemini-proxy/` | The Cloudflare Worker behind the app's Q&A assistant. Its keys are kept as Worker secrets, never in this repo. |

The `captures/` and `testset/` folders hold photos and are never committed.
