REVIEW NOTE: AI-generated review findings.

# AT4 Part 1, SVHN MLP and CNN: review findings

**Basis.** Reviewed on 2026-11-03 from the review brief of the same date. The `assessments/at4-project/working/` code is not in this checkout, so every item that depends on a line of code is marked *verify in code* for the local session to close. Every number is from the brief's Reference section unless a source is named. The brief's Final run section was still pending at review time, so the test score is treated as unknown and step 3 gives the rule for reading it when it lands.

## Short version

| Step | Outcome |
|---|---|
| 1 Audit | Method is sound. No leakage path from test or validation into training or selection. Four items to verify in code, three operational fixes, none change the reported numbers. |
| 2 Noise | CNN: one robust positive lever (cutout), two robust negatives (inversion, no extra), everything else within noise. MLP: two robust positive levers (affine, standardisation) plus four robust ablations. Three MLP adopt decisions and two CNN "kept" decisions rest on within-noise results, all harmless. |
| 3 Gap | H4 contradicted. H3 partly supported but cannot explain the gap. H1 unknown until the test score. H2 supported in the one form never tested: SGD with a long schedule. The published WRN-16-8 figures are verified at 98.46 (dropout) and 98.70 (cutout), both at 160 SGD epochs. 98 on validation is reachable only if that recipe transfers. |
| 4 Runs | Rank 1 is a 24-minute SGD probe with a hard stop rule. Committed path is 4.6 GPU hours plus an 8-hour final run, inside the 22-hour budget. |
| 5 Decisions | Nine user decisions, led by whether a second submission run is acceptable under the test-once rule. |

## Step 1. Method audit

### Verdicts by area

| Area | Verdict | Finding | Effect on reported numbers | Fix |
|---|---|---|---|---|
| Crops | **Sound** | Digit counts match the official splits exactly (73,257 / 531,131 / 26,032), so no box was dropped. Test crops from ground-truth boxes mirror Format 2. One inconsistency: the PIL crop fills off-photo area with black (−1 after scaling) while every augmentation fills with mid-grey (0). | None. Edge digits carry the same black border in train, val and test, so it is a feature of the data, not a split bias. | None now. A re-crop with mid-grey overhang is cosmetic and not worth the window. |
| Validation split | **Sound, three verifications** | Grouping by photo is the right unit. Train-origin val as the sole metric is correct, and the 99.4 vs 96.6 origin gap on the first ResNet justifies it. (a) *Verify in code:* `make_split.py` keys held-out photos as (split, photo id) pairs, not bare ids, because ids restart per split. (b) *Verify in code:* `hf_crops.py` maps the official Format 2 crop index back to digitStruct order and photo id, so h0, h1 and h2 held out the same photos. (c) *Verify:* the baselines 79.66 / 88.91 and the first ResNet 96.6 were scored on v2, not v1. The timeline has v1, v2 and the baselines inside the same hour. | (a) If wrong, a slightly different split than described, no leak. (b) If wrong, h0, h1 and h2 are confounded, which changes no decision because they were within noise anyway. (c) If wrong, the report's baseline-to-final comparison mixes two val sets. | (c) Re-score the baselines on v2, under 5 GPU minutes. |
| Selection bias | **Minor, documented** | About 50 runs were scored on the same 11,031 digits, but recipe-level selection was light: the CNN adopted one lever, the MLP three. The submission uses fresh seeds 1 to 8, which removes the seed-level winner's curse. The greedy ensemble (97.39) was correctly left as reference only. | The submission val numbers are at most about 0.1 optimistic. The single test score is unaffected. | State in the report that all selection used validation and the test set was scored once. |
| Training data | **Sound** | 582,803 digits, 10.7% train-origin, judged on a 100% train-origin metric. The mismatch was tested (b3, −0.09, within noise), so no reweighting is right. Label 10 to 0 happens at crop time for every split. Extra-origin val (10,554 digits) is held out and never used, costing 2% of extra. | Negligible, about −0.02 by the e0 scaling (all of extra adds 0.5). | None, or fold extra-origin val into training under U7. |
| Training loop | **Sound, three notes** | Final-epoch scoring with no early stopping removes epoch-level selection on val. *Verify in code:* no augmentation on the val and test paths and `model.eval()` is set, so BatchNorm uses running stats (the shift-TTA experiment implies a separate eval path exists). *Verify in code:* OneCycleLR `total_steps` equals epochs × batches per epoch with `drop_last` consistent, otherwise the schedule ends above zero lr. Note: AdamW at wd 5e-4 is effectively unregularised (decoupled decay per step about 1.5e-6 at peak lr). It was tested and neutral (d0, d1, d2), but it is the single biggest departure from the published SVHN recipe. Note: the m23 four-decimal reproduction is an MLP run with no cudnn convolutions, so it says nothing about CNN run-to-run variance. | None found. | None. |
| Models | **Sound** | Parameter counts check (MLP: 3072×2048 + 2×2048² + 2048×10 = 14.7M). The MLP's per-image standardisation is parameter-free preprocessing and BatchNorm1d is standard in MLPs, so the "MLP stays an MLP" rule holds. Mixed affine strengths by seed parity are a diversity choice between two settings measured within noise of each other (m18, m25), not a tuned lever. Ensembles are uniform mean softmax with no val-fitted weights. | None. | Describe standardisation as preprocessing in the report (step 5, item 5). |
| Evaluation | **Sound, three operational fixes** | Test crops are loaded after all training and scored once. Per-model test accuracies printed in the same cell are fine as long as none feeds a decision. Fix 1: the notebook retrains 16 models over 2 h 55 min and the box has crashed once in this window. Fix 2: the confusion matrices and 20 errors are analysis after the single scoring, so nothing may change after them. Fix 3: `experiment_log_v2.csv` carries m23 twice (the crash-voided row and the rerun). | None. | Fix 1: save each model's `.pt` and val softmax as it finishes and skip retraining when the file exists, so a crash resumes. Test is still scored once, at the end. Fix 3: mark or drop the first m23 row so a report table built from the CSV does not double count. |

### Leakage check

| Path | Closed? | Evidence |
|---|---|---|
| Test into any choice | Yes | Test crops are first loaded in the final notebook cell, after all 16 models are trained. Shift TTA, crop pads and HF crops were all judged on val. |
| Val photos into training | Yes | 582,803 training + 11,031 train-origin val + 10,554 extra-origin val = 604,388 = 73,257 + 531,131. The arithmetic closes. |
| Val into distillation teachers | Yes | The 4 teacher ResNets were trained on the same training set. |
| Val into epoch choice | Yes | Final-epoch scoring only. |
| Val into ensemble weights | Yes | Uniform mean. Greedy selection kept as reference. |
| Same house number on both sides | Yes | Photo-grouped split. Adjacent street photos of one house are a property of SVHN itself and affect the official benchmark equally. |

## Step 2. Levers against noise

### Noise rule used

| | CNN | MLP |
|---|---|---|
| Seed spread in the brief | 0.07 (2 runs), 0.14 (3 runs), 0.14 (8 seeds) | 0.23 and 0.30 (2-run pairs), 0.02 and 0.05 |
| Implied seed SD | about 0.07 | about 0.12 |
| 2 SE, one run against a 2 to 3 run base mean | 0.16 | 0.30 |
| **Robust** | one seed with abs Δ ≥ 0.25, or 2+ seeds of one sign with mean abs Δ ≥ 0.15 and no overlap with the base runs | one seed with abs Δ ≥ 0.45, or 2+ seeds of one sign with mean abs Δ ≥ 0.20 and no overlap with the base runs |
| **Within noise** | anything smaller. "leans" marks 0.15 to 0.25 | anything smaller. "leans" marks 0.25 to 0.45 |
| **Confounded** | two changes at once, or a different base or val set | same |

Sampling noise (SE 0.16 on 11,031 digits) is shared by every run on the same val set and cancels in paired comparisons, so seed spread is the right yardstick, as the brief says.

### CNN levers

| Run | Δ | Grade | Note |
|---|---|---|---|
| b2_cutout20 | +0.21, 3-seed mean +0.27 | **robust** | b2, c0, d4 (96.84, 96.98, 96.87) all sit above both base-A runs (96.59, 96.66). The only adopted CNN lever, and it earns it. |
| b3_oversample4 | −0.09 | within noise | |
| b4_ema999 | +0.04 | within noise | |
| b5_pad00 | −0.14 | within noise | |
| b6_pad15 | −0.12 | within noise | |
| b7_epochs40 | +0.16 | within noise, leans + | The retest c5 on base B gave 0.00, so the combined evidence is within noise. |
| b8_wrn16_8 | −0.06 | within noise | Equal-epoch comparison. The published WRN gain needs the 160-epoch SGD schedule, untested (step 4, U1). |
| c1_affine | 0.00 | within noise | |
| c2_invert | −0.27 | **robust negative** | Just over 3 SE. Consistent with m16: polarity carries information. |
| c3_autoaug | −0.14 | within noise | |
| c4_wrn_drop | +0.04 | within noise | Two changes vs base B, but they are the published pair, so it answers "does the published model help at 20 epochs": no. |
| c5_cut_ep40 | 0.00 | within noise | |
| d0_wd01 | −0.04 | within noise | |
| d1_wd05 | +0.08 | within noise | |
| d2_wd1 | −0.08 | within noise | |
| d3_mixup02 | −0.16 | within noise, leans − | |
| e0_cnn_noextra | −0.51 | **robust negative** | Ablation. |
| h0_hf_cut | +0.02 vs b2 | within noise | Possibly confounded, see audit item (b). |
| h1_hf_cut_s43 | −0.23 vs c0 | within noise, leans − | Pair mean with h0 is −0.10. Same caveat. |

### MLP levers

| Run | Δ | Grade | Note |
|---|---|---|---|
| m1_mlp_drop3 | −0.45 | **robust negative** | |
| m2_mlp_w4096 (+ dropout 0.3) | −0.17 | confounded | Width and dropout changed together. m5 isolates width at 0.00. |
| m3_mlp_cut (+ dropout 0.3) | −2.35 | confounded, robust negative | Cutout alone is about −1.9 after m1's dropout effect. |
| m4_mlp_kd (+ dropout 0.3) | −0.88 | confounded, robust negative | KD and dropout changed together, on the raw-input recipe. |
| m5_mlp_w4096 | 0.00 | within noise | |
| m6_mlp_d5 | +0.13 | within noise | |
| m7_mlp_ep80 | −0.03 | within noise | |
| m8_mlp_affine | +0.24, 2-seed +0.23 | **robust (weak)** | m8, m13 (94.53, 94.51) both above m0, m14 (94.40, 94.17). About 2 SE. The weakest adopted lever. |
| m9_mlp_kd_t2 | +0.04 | within noise | |
| m10_mlp_noshift | −2.06 | **robust negative** | Ablation. |
| m11_mlp_noextra | −3.65 | **robust negative** | Ablation. |
| m12_mlp_small | −1.78 | **robust negative** | Ablation. |
| m15, m21 (standardisation) | +0.43, 2-seed | **robust** | 94.80, 95.10 both above 94.53, 94.51. The strongest MLP lever. |
| m16_mlp_abs | −1.66 | **robust negative** | |
| m17_mlp_shift3 | −0.39 | within noise, leans − | |
| m18_mlp_affine15 | +0.08 | within noise | |
| m19_mlp_ls0 | −0.21 | within noise | |
| m20_mlp_affine_ep80 | +0.29 | within noise, leans + | |
| h2_hf_mlp_std | +0.08 | within noise | Same mapping caveat as h0. |
| m22_mlp_std_affine15 | −0.26 | within noise, leans − | |
| m23, m24 (80 epochs on M15) | +0.05, 2-seed | within noise | |
| m25_mlp_std_aff15_ep80 | +0.12 | within noise | +0.38 vs m22 is one run against one run. |

### Decisions that rest on within-noise results

| Decision | Evidence | Assessment |
|---|---|---|
| MLP 80 epochs adopted | m20 +0.29 (leans +), m23/m24 +0.05 | Harmless, 5 min per model. Keep. The report should call it neutral to slightly positive, not a gain. |
| MLP affine 15 on even seeds | m18 +0.08, m25 +0.12, pair ensembles +0.16 to +0.21 over m23+m24 | The diversity rationale is reasonable. Report it as a diversity choice, not a measured lever. |
| Label smoothing kept | m19 −0.21 | Default kept. Fine. |
| Crop pad 0.3 kept | b5 −0.14, b6 −0.12 | Default kept. The report should say pad 0.3 is not worse, not that it is better. |
| Kaggle crops kept | h0 +0.02, h1 −0.23, h2 +0.08 | Default kept. Same wording. |
| Dropped: b3, b4, b7/c5, b8, c1, c3, c4, d0, d1, d2, d3, m5, m6, m7, m9, m17 | all within noise | Dropping is the correct default when no gain is shown. The report should describe these as "no measurable effect", not "hurt". Only c2, e0, m1, m3, m4, m10, m11, m12 and m16 may be described as harmful or essential. |

Ensemble note: the MLP ensemble gain (about +0.7) and the mixed-affine pair gain (+0.16 to +0.21) are each one pair against one pair and inside the 0.3 MLP noise individually, but the sign is consistent across all four pairs, and the submission run's 8-seed figure settles it.

## Step 3. CNN gap

### Verified reference points

Web-verified on 2026-11-03. The brief's recalled figures were correct.

| Source | Model and recipe | SVHN test error | Accuracy |
|---|---|---|---|
| Zagoruyko and Komodakis 2016, Wide Residual Networks, arXiv 1605.07146 | WRN-16-8, dropout 0.4, train plus extra, **no augmentation**, SGD Nesterov 0.9, lr 0.01 dropped ×0.1 at epochs 80 and 120, 160 epochs, batch 128, wd 5e-4 | 1.54% (1.81% without dropout) | 98.46 |
| DeVries and Taylor 2017, Cutout, arXiv 1708.04552 | Same model and schedule plus cutout 20×20. Cutout size chosen on a 10% held-out of training. | 1.30% | 98.70 |
| Netzer et al. 2011, SVHN dataset page | Extra is "somewhat less difficult". Train and test are not so described. | | |

Step counts: published 160 × 604,388 / 128 ≈ 755k. Here 20 × 582,803 / 256 ≈ 45k, and c5 at 40 epochs ≈ 91k.

### Gap accounting

| Comparison | Here, train-origin val | Published, official test | Gap |
|---|---|---|---|
| WRN-16-8 + dropout 0.4, single model | c4: 96.94, 20 AdamW epochs | 98.46, 160 SGD epochs | 1.5 |
| Best single ResNet | c0: 96.98 | | |
| 8 to 20 member ensemble | 97.19 to 97.21 | 98.70 single cutout WRN | 1.5 |

The same architecture scores 1.5 points lower here. Only three things differ: the optimiser and schedule, the evaluation set (H1), and the crops (ruled out by b5, b6, h0, h1).

### Hypotheses

| | Rating | Evidence for | Evidence against | Resolves with |
|---|---|---|---|---|
| H1 val harder than test | **Unknown**, prior leans against | Train-origin val is 2.5 points under extra-origin, so origin matters. | The dataset authors call only extra easier, so train-origin val and test come from the same pool and should sit together. | The Final run test score. SE(test, 26,032) ≈ 0.11, SE(val) ≈ 0.16, SE of the difference ≈ 0.19. Test minus val above +0.4 supports H1 and explains most of the gap. A difference inside ±0.4 contradicts it. |
| H2 under-training | **Supported** in the form "optimiser and schedule family". **Contradicted** in the form "more epochs of the same schedule" | The published recipe uses 16× the steps with SGD and coupled L2. The identical WRN-16-8 sits 1.5 under its published score (c4). The published WRN used no augmentation at all, so augmentation is not where the points are. Every regulariser here is neutral or negative (c1 0.00, c3 −0.14, d3 −0.16, d0 to d2, c4 +0.04), the signature of a model that is not overfitting. The 2 to 20 member ensemble gain is only 0.11, so the seeds share their errors, consistent with a shared recipe deficit. | c5 (40 epochs on B) 0.00 and b7 +0.16: doubling the AdamW OneCycle schedule does nothing. | U1 probe r0 (24 min). Also the zero-cost readout of final-epoch train loss and accuracy in `runs/c0*.json`: under 99% says under-fit, 99.5% or above says the gap is generalisation and the optimiser's implicit regularisation is the lever. Either way U1 is the test. |
| H3 data ceiling | **Partly supported**, cannot be the whole gap | 50 of 321 errors above 0.9 confidence (0.45% of val). Under-15-px digits at 8.2% error. w/h ≥ 1 at 20.8%. Ensemble plateau at 97.2. | The verified 1.30% published error on the official test uses the same box sources and 32-px crops, so the same small-digit problem is inside it. The hard floor is therefore under 1.3%, leaving at least 1.5 of the current 2.8 to 2.9 points recoverable unless H1 holds. The plateau proves the errors are shared, not that they are unfixable. | Same as H1 plus H2. |
| H4 crops | **Contradicted** | | b5 −0.14, b6 −0.12, h0 +0.02, h1 −0.23, h2 +0.08: four crop variants including the official one, all within noise. | Done. U2 (resolution) is the only untested crop dimension, and 37% of errors are under 20 px where no pixels exist to gain. |

### Is about 98% reachable within the rules?

- **On train-origin val, as the ensemble stands: no.** 97.2 is five sampling SE below 98, and twenty runs across every tested lever plateau at 97.21.
- **With U1: plausible, not assured.** The verified published recipe takes the same architecture family to 98.5 on test. If r0 to r2 move a single ResNet to about 97.5, an 8-seed ensemble lands at 97.8 to 98.0. Nothing in the AdamW results constrains this either way, because the optimiser was never varied. Call it a 35 to 45% chance.
- **The brief says "approximately 98%".** A documented 97.2 on val with the gap explained by the verified evidence above is defensible for an assessment, and the pending test score may land higher.

## Step 4. Next runs

### Verdicts on U1 to U10

| | Lever | Verdict | Reason |
|---|---|---|---|
| U1 | Published SGD schedule | **Try, rank 1**, staged on the ResNet before any WRN | The only untested lever that matches the published recipe. The 4.7 h WRN run is the last stage, not the first. |
| U2 | 48 or 64 px crops | **Drop** | 37% of errors are under 20 px with no pixels to gain. Needs a re-crop, 4.2 GB on the GPU, 2.25× per run and two code changes. The published 98.7 at 32 px shows resolution is not needed. |
| U3 | Per-image standardisation for the CNN | **Try, rank 3**, filler | 12 min, one flag. BatchNorm after the first conv already absorbs most of it, so expect 0 to +0.15. |
| U4 | Mixed-lever CNN ensemble | **Try at zero GPU cost** | Compare the submission's 8-seed ensemble val with 97.19. The lever runs are all neutral, so mixing them is more seeds under another name. |
| U5 | Distil into the final MLP | **Drop** | MLP target met (95.16 single, 95.5 ensemble). m4 −0.88 and m9 +0.04 on older recipes. 66 min at 80 epochs for a gain the report does not need. |
| U6 | 12 to 16 MLP members | **Drop** | Six members 95.55 vs three 95.52. |
| U7 | Train final models on val photos | **Not a run**, step 5 item 3 | Unmeasurable on val by construction. |
| U8 | Label-noise handling | **Drop** | 582k digits at 20 epochs show no overfitting signature, so noisy labels are not being memorised. The 50 confident errors are on val and must not be touched. |
| U9 | Multi-pad TTA | **Drop** | Shift TTA 96.64 to 96.58. Mixed-pad training 96.82 vs 96.94. Expect 0 ± 0.1. |
| U10 | SWA | **Drop** | EMA +0.04. OneCycle anneals to near zero, which already averages the late trajectory. |

Other levers considered and not proposed: label smoothing 0 for the CNN (m19 says smoothing helps the MLP), batch 128 (folded into U1 only if r0 fails at both learning rates), a CNN no-shift ablation (informational only).

### Ranked proposals

**0. Diagnostics, 0 GPU minutes, before anything else**

| Readout | Where | Decides |
|---|---|---|
| Final-epoch train loss and accuracy for c0 and c4 | `runs/c0_*.json`, `runs/c4_*.json` history | Under 99% train accuracy: under-fit, use lr 0.05 in r0. 99.5% or above: use lr 0.02 (published-scaled). |
| Error overlap across the base-B seeds | `models/cnn/{b2,c0,d4}_val.npz` through `ensemble_val.py` or a 10-line script | Share of ensemble errors that every member makes. Above 80% confirms the errors are systematic (H2 or H3), not seed noise. |
| U4 | the submission notebook's printed 8-seed ensemble val vs 97.19 | Seeds-only within 0.15 of 97.19: drop U4. |

**1. r0_sgd40, 24 min, rank 1**

Code change in `train_cnn.py`: add `--opt {adamw,sgd}` (default `adamw`), `--momentum` (0.9) and `--nesterov`. Under `sgd`, `--wd` becomes PyTorch SGD's coupled L2 term, which at 5e-4 matches the published recipe. Keep OneCycleLR. Its default `cycle_momentum=True` swings SGD momentum between 0.85 and 0.95, which is fine, and Nesterov needs momentum above 0 with dampening 0, which that satisfies. Peak lr 0.02 is the published 0.01 at batch 128 scaled to batch 256.

```json
{"name": "stage_r", "runs": [
  {"name": "r0_sgd40", "args": ["--opt", "sgd", "--momentum", "0.9", "--nesterov", "--lr", "0.02", "--cutout", "20", "--epochs", "40", "--notes", "lever: SGD Nesterov in place of AdamW at equal epochs to c5. Published SVHN recipes (WRN, cutout) use SGD with coupled L2 and 160 epochs. Tests H2 in its optimiser form."]}
]}
```

| Compare to | Expected | Confirms if | Rules out if |
|---|---|---|---|
| c5 96.90 (AdamW, 40 epochs) and the base B mean 96.90 | +0.2 to +0.6 if H2 holds, 0 ± 0.15 if not | ≥ 97.15 (3.5 SD) | ≤ 97.00. In between, run r0b at `--lr 0.05` (24 min) before deciding. |

**Stop rule.** If r0 and r0b both land at or under 97.00, the recipe family is at its ceiling for this window. Submit the pending run, log u3, and spend no more GPU on the CNN. This is a valid top-ranked outcome.

**2. r1_sgd80 and r2_sgd160, 48 + 96 min, rank 2, only after r0 confirms**

Use the lr that confirmed in r0 or r0b.

```json
{"name": "stage_r2", "runs": [
  {"name": "r1_sgd80", "args": ["--opt", "sgd", "--momentum", "0.9", "--nesterov", "--lr", "0.02", "--cutout", "20", "--epochs", "80", "--notes", "lever: SGD schedule length, 80 epochs. Maps the gain curve toward the published 160."]},
  {"name": "r2_sgd160", "args": ["--opt", "sgd", "--momentum", "0.9", "--nesterov", "--lr", "0.02", "--cutout", "20", "--epochs", "160", "--notes", "lever: SGD schedule length, 160 epochs, the published count."]}
]}
```

| Compare to | Expected | Continue if | Stop if |
|---|---|---|---|
| r1 vs r0, then r2 vs r1 | cumulative +0.4 to +1.0 over base B at 160 epochs | each step ≥ +0.15 over the previous | a step under +0.15: adopt the shorter schedule |

**3. u3_cnn_std, 12 min, rank 3, run in the gap after r0**

Code change: `--cnn-input raw|std` applying the MLP's per-image standardisation before the first conv.

```json
{"name": "stage_u", "runs": [
  {"name": "u3_cnn_std", "args": ["--cnn-input", "std", "--cutout", "20", "--notes", "lever: per-image standardisation for the CNN, which gave +0.43 on the MLP (m15, m21)."]}
]}
```

Expected 0 to +0.15. Confirms if ≥ 97.15, then a second seed (12 min). Rules out otherwise. If both r0 and u3 confirm, one combined run (24 min) before adoption.

**4. r4, second seed of the adopted config, 48 to 96 min, rank 4, required before any notebook change**

Same args as the adopted run plus `--seed 43`. Adopt only if the 2-seed mean is ≥ +0.30 over the base-B mean 96.90.

**5. r3_wrn_sgd, 282 min, rank 5, optional**

The verified cutout recipe exactly: `--arch wrn --wrn-depth 16 --wrn-width 8 --dropout 0.4 --opt sgd --momentum 0.9 --nesterov --lr 0.02 --cutout 20 --epochs 160`. Run only if r2 ≥ r1 + 0.15 (still gaining with epochs) and at least 13 h remain. Expected +0.2 to +0.5 over r2. It cannot go into an 8-member notebook (8 × 4.7 h), so adoption is step 5 item 6.

### Budget

| Item | GPU min | Cumulative h |
|---|---|---|
| Diagnostics, code for `--opt` and `--cnn-input` | 0 (about 30 min of the local session) | 0 |
| r0 | 24 | 0.4 |
| u3 | 12 | 0.6 |
| r1, r2 | 144 | 3.0 |
| r4 | 96 | 4.6 |
| Contingency: r0b, u3 second seed | 36 | 5.2 |
| Final run under U1 (8 CNN at 80 epochs, or 4 at 160, plus 8 MLP) | 464 | 12.9 |
| Optional r3 | 282 | 17.6 |
| Budget | | 22 |

Timeline from 21:45 on 2026-11-03: r0 done about 22:40, r1 and r2 about 01:20, r4 about 03:00, final run 03:00 to 11:00 on 2026-11-04, leaving 12 h for a crash or r3. Many short runs keep crash loss small, and the queue resumes at the first unfinished run.

## Step 5. User decisions

| # | Decision | Trade-off in one line |
|---|---|---|
| 1 | A second submission run if any lever is adopted | A second test evaluation against the test-once rule. Either stop at the pending run as final, or record its test score in the report as the first submission and justify the rerun on validation evidence only. 3 h, or 7.7 h under U1. |
| 2 | Notebook runtime under U1 | 8 CNN at 80 epochs or 4 at 160 both take the retrain-everything notebook from 3 h to about 8 h. 8 at 40 epochs (3.2 h of CNN) if r0 holds most of r2's gain. |
| 3 | U7, train the final models on the validation photos | +11k hard digits, expected +0.1 to +0.2 on test, unmeasurable on val, and the final models carry no val number. The report would show val from the held-out run and test from an all-data run. 3 h. Recommend no. |
| 4 | Stop if the pending test score lands at 97.8 or above | Saves the remaining window. The target is "approximately" 98 and the gap is explained by verified evidence. |
| 5 | Report wording for the MLP's per-image standardisation | Parameter-free preprocessing, so still an MLP. State it as preprocessing. MLP-Mixer or ResMLP need not be raised, the target is met. |
| 6 | Adopt r3 (WRN at 160 SGD epochs) if it wins | 4.7 h per member, so a 1 or 2 member CNN ensemble and a different notebook design. |
| 7 | Baseline re-score on v2 if they were on v1 | Changes the report's baseline numbers. 5 GPU min, no test evaluation. |
| 8 | Notebook checkpoint-and-resume edit | Operational, no method change. Needed before any rerun given one crash already. |
| 9 | README line on AI use | The folder README predates the instructor's permission. Align it with the report's declaration. |

### When the Final run lands

Fill in the H1 row with the rule in step 3. Test minus val above +0.4 means H1 explains most of the gap and U1 becomes optional. A difference inside ±0.4 means run r0.

## Sources for the verified reference points

- Zagoruyko and Komodakis, Wide Residual Networks: https://arxiv.org/abs/1605.07146
- DeVries and Taylor, Improved Regularization of Convolutional Neural Networks with Cutout: https://arxiv.org/abs/1708.04552
- SVHN split sizes and citation, TensorFlow Datasets catalog: https://www.tensorflow.org/datasets/catalog/svhn_cropped
- SVHN dataset page (extra "somewhat less difficult"), ufldl.stanford.edu/housenumbers, reached through a mirror
