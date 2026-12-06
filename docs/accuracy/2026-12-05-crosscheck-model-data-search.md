# Cross-check model: is there enough training data? (Dec 5, 2026)

**The idea:** a trained image model double-checks the geometry before a result is given. When the two disagree, the app says "Measure again". This doc is step 1: what photos exist to train it.

## What exists

| Source | Images | Labels | Licence | View | Can we get it? |
|---|---|---|---|---|---|
| Wang et al., Int J Med Sci 2026 | 1,956 clubbed + 1,744 normal | Angle thresholds; no confirmed diagnoses | Compiled set **not released** | "Lateral or oblique" | No |
| Hsu et al., Diagnostics 2024 | 221 originals (1,768 after augmentation) | Not stated | The cited link looks wrong | Not stated | No |
| Roboflow "Clubbing" (IRWANs Workspace) | 783, **clubbing only (no normals)** | 1 class, segmentation | Says CC BY 4.0; file names like "Screen-Shot-2021-…" suggest web screenshots | Unknown (not viewed) | Needs a Roboflow account, and has 0 published versions |
| Roboflow / Kaggle "nail disease" sets (3.8k–7.3k) | 6 classes incl. clubbing | Web-scraped | Uploader-declared | Mostly nail from above (secondhand) | Needs an account |
| Hugging Face NailDx | 1,143 | Detection boxes, no class names | Says MIT (uploader) | Unknown | Yes, but the labels are unusable |
| Wikimedia Commons, "Nail clubbing" category | 16 (already on the Mac) | Category only | Open | Mixed | Done |
| NIH Open-i case reports | 47 (already on the Mac) | Case reports | Per article | Mixed; 0 of 47 gave a usable reading | Done |

- **No dataset anywhere has clinically confirmed labels.**
- **Open-licence side-view clubbed photos we can actually use:** about 60, all already on the Mac.

## The problem that decides it: shortcut learning
- **The setup:** almost every clubbed photo available is a web or journal photo. Our normal photos are our own phone photos.
- **What goes wrong:** a model trained on that learns "web photo vs phone photo", not "clubbed vs normal".
- **Why our planned test can't catch it:** "the model calls at least 95% of our healthy phone photos normal" would pass for the wrong reason.
- **To avoid it:** the normal photos must come from the same kind of source as the clubbed ones (rare in side view), or the model must see only the finger's outline. The outline route then reuses the input the geometry already measures, so it isn't an independent second opinion.

## Recommendation
- **Not for the RSQ (Dec 12).** There isn't enough clean data for a model that adds real evidence, and the obvious test would mislead.
- **Possible for State:** an outline-only model, if the 783-image Roboflow set is downloaded (Rohan's account), with these steps:
  - write the rules before training;
  - use normal photos from matching sources;
  - test on people the model never saw.
- **Use now:** "We looked at every public clubbing dataset. None has clinically confirmed labels, and the largest isn't released." This is due diligence a judge will respect.

Searched: Hugging Face API, Wikimedia Commons API, Roboflow Universe (built-in browser, text only), and both papers' pages. No finger photos were viewed.
