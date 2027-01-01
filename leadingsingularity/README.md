# Leading Singularity Package (v4.0 — Unified Inner Structure, Repaired 6D Cuts & Integrated Prefactor Completion)

A self-contained Wolfram Language package for analyzing **multi-loop four-point conformal Feynman integrands** (`threeloopint.m` 15-integral 3-loop basis and `fourloopint.m` 412-integral 4-loop basis). It combines five cleanly layered standalone modules:

1. **`LeadingSingularity.wl`** — Core maximal-cut engine (`LeadingSingularities`, `LeadingSingularitiesExtended`, `LeadingSingularityAssist`, `LSBootstrapPrediction`, `LSBootstrapContainsQ`, `LSBootstrapJetTest`) preserving 100% backwards compatibility with classic interfaces and `summary_3L.wl` / `summary_4L.wl`.
2. **`InnerStructure.wl`** — Structural graph & subgraph analyzer: exact 4D UV/IR power counting (`LSPowerCounting`), canonical $S_4 \times S_L$ basis matching (`LSBasisMatch`), factorized component decomposition (`LSFactorizedComponents`), exact external symmetry group $G_{\mathrm{ext}} \le S_4$ and crossing pullbacks (`LSExternalSymmetries`, `LSPullbackUVD`, `LSPullbackChart`), 3-loop pinch & box-deletion inheritance (`LS3LPinchAudit`), conformal 3-point & higher-pole motif detection (`LS3PtSubgraphs`), and exact non-rational core-subgraph auditing (`LSCoreSubgraphAudit`) powered by the **Universal Twin-Pair Numerator-Kill Theorem** across $\{I_{26}, I_{29}, I_{33}, I_{34}\}$.
3. **`NumeratorSplits.wl`** — Conformal numerator-splitting algebra (`LSNumeratorSplit`, `LSNumeratorSplits`, `LSIntegratedSplit`) together with structural split ranking (`LSRankNumeratorSplits`) and a reverse parent-split index across the full 412-integral basis (`LSParentSplits`).
4. **`RepairedLS6D.wl`** — Zero-silent-drop 6D embedding-space & Case-1 maximal-cut engine (`LeadingSingularitiesRepaired`, `LeadingSingularities6DRepaired`, `LeadingSingularitySumRepaired`, `LSFilterStandardAlphabet`) with **core-guided targeted cuts first**, the complete 16-pattern 6D superset, proportional time budgets, loud completeness diagnostics (`IsProvenComplete`, `HiddenCoreWarnings`), and no micro-timeouts.
5. **`LeadingSingularityIntegrated.wl`** — Principled integrated rational-prefactor completion (`LSIntegratedPrediction`, `LSIntegratedCompose`, `LeadingSingularityIntegrated`) lifting raw leading singularities across transcendental weights via divided-difference endpoint splits, Gram/bilinear/wall towers, 3-loop pinch inheritance, algebraic collapse-wall Euler jets, and parent-symmetry-closed split composition — plus the unified single-call entry point **`LeadingSingularityAnalyze`**.

> **Zero external dependencies:** Every module loads sibling files relative to `DirectoryName[ExpandFileName[$InputFileName]]` and keeps kinematic variables `{u, v, d, z, zz, x}` in `Global\`` while isolating internal helpers inside private contexts.

---

## Quick Start

### 1. Unified One-Call Analysis (`LeadingSingularityAnalyze`)

Loading `LeadingSingularityIntegrated.wl` automatically loads all five sibling modules:

```mathematica
Get["LeadingSingularityIntegrated.wl"];
ints4 = Get["fourloopint.m"];

(* One-call structural + cut + integrated prefactor analysis *)
res = LeadingSingularityAnalyze[ints4[[361]], "Profile" -> "Standard", "TimeLimit" -> 60];

res["Summary"]                                             (* one-line human digest *)
res["InnerStructure"]["CoreSubgraphAudit"]["Summary"]      (* I26: 96 surviving, I33: 96 (6/6 charts), I29: 0 (12 killed) *)
res["InnerStructure"]["RankedSplits"][[1 ;; UpTo[3]]]      (* top-ranked conformal numerator splits *)
res["RawCuts"]["AlgebraicLeadingSingularities"]            (* all 6/6 crossed I33 algebraic cuts *)
res["RawCuts"]["EllipticFamilies"]                         (* {"I26"} *)
res["IntegratedPrefactors"]["IntegratedBarePrefactorsByWeightDrop"]
```

Available `"Profile"` presets for `LeadingSingularityAnalyze[integrand, opts]`:
- `"Fast"` — `InnerStructure` + 2-pass classic `LeadingSingularityAssist` (`26 s`) + `"Completion" -> "Full"`.
- `"Standard"` *(default)* — `InnerStructure` + `LeadingSingularitiesRepaired` (`60 s`, `MaxWeightDrop -> 3`) + `"Completion" -> "Full"`.
- `"Deep"` — `InnerStructure` + `LeadingSingularitiesRepaired` (`150 s`, `MultiFrame -> True`, `MaxWeightDrop -> 4`) + `"Completion" -> "Complete"`.
- `"Complete"` — `InnerStructure` + `LeadingSingularitiesRepaired` (`240 s`, `All6Frames -> True`, `MaxWeightDrop -> 4`) + `"Completion" -> "Complete"` + `MaxSplitPairs -> 2` (combine with `"IncludeSplits" -> True`, `"RankSplits" -> True`, `"IncludeParentSplits" -> True` for full split audit).

### 2. Pure Structural Analysis in Milliseconds (`LSInnerStructure`)

```mathematica
Get["InnerStructure.wl"];
ints4 = Get["fourloopint.m"];

st = LSInnerStructure[ints4[[297]]];
st["PowerCounting"]["IsFinite4D"]              (* True *)
st["BasisMatch"]                               (* <|Matched -> True, LoopOrder -> 4, BasisID -> 297, Chart -> "id", ...|> *)
st["CoreSubgraphAudit"]["Summary"]             (* surviving I26 (S/WC), I29 (S/id), I33 (C) *)
st["Pinch3LAudit"]["All3LParents"]             (* inherited 3-loop parent IDs & charts *)
```

### 3. Conformal Numerator Splits & Composition (`LSNumeratorSplits`, `LSRankNumeratorSplits`, `LSParentSplits`, `LSIntegratedSplit`)

```mathematica
Get["LeadingSingularityIntegrated.wl"];
ints4 = Get["fourloopint.m"];

(* Discover & rank all finite single-pair conformal numerator splits *)
ranked = LSRankNumeratorSplits[ints4[[213]]];
ranked[[1]]   (* {{16, 25}} -> I154(id)*(u/v) + I29(id), isolating the minimal elliptic core *)

(* Reverse index: find parent basis graphs whose numerator split contains I254 *)
LSParentSplits[ints4[[254]]]   (* includes I285 {{56, 12}} -> 2 I254 and I257 {{58, 14}} -> I254(S)/v + I139(SC)/v *)

(* Compose integrated prefactor spaces across a split with parent-symmetry closure *)
sp = LSIntegratedSplit[ints4[[361]], {{58, 12}}, "CloseUnderParentSymmetry" -> True];
sp["ComposedBarePrefactorsByWeightDrop"]
```

### 4. Classic Backwards-Compatible Entry Points (`LeadingSingularity.wl`)

All original entry points remain 100% intact:

```mathematica
Get["LeadingSingularity.wl"];
ints3 = Get["threeloopint.m"];
ints4 = Get["fourloopint.m"];

LeadingSingularities[ints3[[15]]]                                (* classic DeltaW = 0 V2 list *)
LeadingSingularitiesExtended[ints4[[264]], "Quiet" -> True]      (* structured DeltaW >= 0 Association *)
LeadingSingularityAssist[ints4[[283]]]                           (* all 15 original + extended keys *)
```

---

## Verified Benchmark Coverage (Exact Rational Arithmetic over $\mathbb{Q}[z,\bar{z}]$)

All numbers below were independently verified against exact rational span elimination over $\mathbb{Q}[z,\bar{z}]$ (`python-flint`) and the standalone regression suite (`tests/run_all_tests.wls`, **5/5 suites, 218/218 assertions passing, hygiene clean**):

### Integrated Rational Prefactor Coverage (3-Loop & 4-Loop Conformal Integrals)

| Category | Count | Classic Upstream | `Integrated` (`Endpoint`) | `Integrated` (`Full`) | `Integrated` (`Complete`) | `+ RepairedLS6D` (Pure / Union) | `+ 1-Pair Splits` (`CloseUnderParentSymmetry`) |
|---|---:|---:|---:|---:|---:|---:|---:|
| **3-loop controls** (`threeloopint.m`) | 15 | 15 / 15 | **15 / 15** *(0 added rank)* | **15 / 15** *(0 added rank)* | **15 / 15** *(0 added rank)* | **15 / 15** | **15 / 15** |
| **4-loop finite whole formulas** | 225 | 180 / 225 | 217 / 225 | **225 / 225 (100%)** | **225 / 225 (100%)** | **225 / 225 (100%)** | **225 / 225 (100%)** |
| **4-loop isolated components** *(remainders, bridges, coupled, rational parts)* | 65 | 34 / 65 | 44 / 65 | 51 / 65 | 53 / 65 | **58 / 65** *(pure)* · **59 / 65** *(union)* | **65 / 65 (100%)** |
| **4-loop $\epsilon$-regulated series** *(default / `"IncludeDivergentDiagnostic" -> True`)* | 16 | 10 / 16 | 13 / 16 | 13 / 16 · **16 / 16** | 13 / 16 · **16 / 16** | 13 / 16 · **16 / 16** | 13 / 16 · **16 / 16** |

> Enabling `"IncludeDivergentDiagnostic" -> True` touches **zero** finite 4-loop graphs (exact rank invariance across all 225 finite formulas and 65 isolated components) and **zero** 3-loop controls.

### Inner-Structure & Non-Rational Core Audit Across All 412 Four-Loop Integrals (`10.99 s` total)

- **412-basis structural partition:** `330` finite 4D, `82` divergent 4D, `33` factorized, `335` 3-loop-pinchable (`293` direct `Pinch3L`, `278` `BoxDel3L`), `258` splittable finite graphs yielding `1,303` verified single-pair splits (`11.46 s`).
- **Universal Twin-Pair Numerator-Kill Theorem (`LSCoreSubgraphAudit`) across all 314 audited 4-loop integrals:**

| Core | Surviving in 412 | All-Killed in 412 | Audited TP / FP / FN | Precision / Recall | Live `RepairedLS6D` Highlights |
|---|---:|---:|:---:|:---:|---|
| **`I26`** (elliptic) | 60 (45 finite) | 0 | **32 / 0 / 0** | **100% / 100%** | Exact $j$-invariant family match, 0 FP |
| **`I29`** (elliptic) | 13 (8 finite) | 19 | **7 / 0 / 0** | **100% / 100%** | Eliminates all 10 finite FPs (`I154, I156, I234, I253, I282, I284, I308, I343, I359, I361`) |
| **`I33`** (algebraic) | 52 (38 finite) | 0 | **27 / 0 / 0** | **100% / 100%** | `I361`: all **6/6** crossed charts in `0.24 s` (`CoreI33`); `I297`: `I33 + I26 + I29` |
| **`I34`** (algebraic) | 21 (14 finite) | 6 | **12 / 0 / 0** | **100% / 100%** | Eliminates all 4 finite FPs (`I129, I252, I311, I350`) |

---

## Running the Standalone Test Suite

From inside `leadingsingularity/`:

```bash
OMP_NUM_THREADS=1 wolframscript -file tests/run_all_tests.wls
```

Runs the standalone hygiene gate across all 13 `.wl`/`.wls` files plus all 5 isolated test suites (`test_backwards_compat.wls`, `test_inner_structure.wls`, `test_numerator_splits.wls`, `test_repaired_6d.wls`, `test_integrated_principles.wls`).

---

## Package Files

| File | Purpose |
|---|---|
| `LeadingSingularity.wl` | Classic maximal-cut engine (`LeadingSingularities`, `LeadingSingularitiesExtended`, `LeadingSingularityAssist`, `LSBootstrap*`) |
| `InnerStructure.wl` | Structural graph analysis, power counting, canonical basis match, 3L pinch inheritance, Twin-Pair core-subgraph audit |
| `NumeratorSplits.wl` | Conformal numerator splits (`LSNumeratorSplit`, `LSNumeratorSplits`, `LSRankNumeratorSplits`, `LSParentSplits`, `LSIntegratedSplit`) |
| `RepairedLS6D.wl` | Zero-silent-drop 6D & Case-1 cut engine with core-guided targeted cuts and loud completeness diagnostics |
| `LeadingSingularityIntegrated.wl` | Principled integrated prefactor completion, split composition, and unified `LeadingSingularityAnalyze` driver |
| `threeloopint.m` / `fourloopint.m` | 3-loop (15) and 4-loop (412) four-point conformal integrand bases |
| `tests/` | Standalone hygiene gate & 5 regression suites (`run_all_tests.wls`) |
| `summary_3L.wl` / `summary_4L.wl` | JHEP LaTeX/PDF report generators |
| `leadingsingularity.md` | Full mathematical & architectural documentation |

---

## Citation

All citations of this package and its results should refer to:

> Xuhang Jiang, *"Notes on the bootstrap of four-point conformal integrals"*, [arXiv:2607.11645](https://arxiv.org/abs/2607.11645) `[hep-th]`.

```bibtex
@article{Jiang:2026conformal,
    author        = "Jiang, Xuhang",
    title         = "{Notes on the bootstrap of four-point conformal integrals}",
    eprint        = "2607.11645",
    archivePrefix = "arXiv",
    primaryClass  = "hep-th",
    year          = "2026"
}
```
