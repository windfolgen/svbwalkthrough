# LeadingSingularity Package — Architecture & Algorithms (v4.0)

A self-contained Wolfram Language package for **conformal four-point multi-loop leading singularity analysis**, **inner-structure classification**, **conformal numerator splitting**, and **principled integrated rational-prefactor completion**.

---

## 1. Module Architecture & Loading Hierarchy

The package is organized into five strictly layered `.wl` modules plus two bundled conformal integrand basis files (`threeloopint.m` with 15 three-loop integrals; `fourloopint.m` with 412 four-loop integrals). Every module resolves sibling files via `DirectoryName[ExpandFileName[$InputFileName]]` with zero external repository dependencies:

```
LeadingSingularity.wl              (Layer 0 — classic maximal-cut, Gram7, 6D & Assist engine)
   ▲
InnerStructure.wl                  (Layer 1 — power counting, basis match, 3L pinches, Twin-Pair core audit)
   ▲                  ▲
RepairedLS6D.wl   NumeratorSplits.wl   (Layer 2 — repaired zero-silent-drop 6D cuts; conformal splits & ranking)
   ▲                  ▲
LeadingSingularityIntegrated.wl    (Layer 3 — integrated prefactor completion, composition & LeadingSingularityAnalyze)
```

### Namespace & Symbol Discipline
- Kinematic and graph symbols `{u, v, d, z, zz, x}` always reside in `Global\``, where $u = z\bar{z}$, $v = (1-z)(1-\bar{z})$, and $d = z - \bar{z}$ satisfies $d^2 = (1 - u - v)^2 - 4uv$.
- All internal helper functions live strictly inside module-private contexts (`LSInnerPrivate\``, `LSNumeratorPrivate\``, `LSRepairedPrivate\``, `LSIntegratedPrivate\``) so loading the entire stack introduces zero private symbol leaks into `Global\``.
- Loading `LeadingSingularityIntegrated.wl` loads all five modules in the correct order and exposes every public API cleanly.

---

## 2. Inner-Structure Analysis (`InnerStructure.wl`)

`InnerStructure.wl` inspects the graph topology, conformal weights, symmetry group, lower-loop pinch descendants, and non-rational core subgraphs of any conformal integrand (including polynomial-numerator `PolyNum` split remainders) in milliseconds without executing maximal cuts.

### 2.1 Conformal Power Counting & 4D UV/IR Finiteness (`LSPowerCounting`)
Given a four-point integrand $I(x_1, x_2, x_3, x_4) = \int \prod_{v \in V_{\text{loop}}} \mathrm{d}^4 x_v \, \frac{N(x)}{D(x)}$:
- **Conformal weights:** Each internal loop vertex $v \in V_{\text{loop}}$ must have net denominator-minus-numerator degree $w(v) = \deg_D(v) - \deg_N(v) = 4$ for 4D conformal invariance; external legs $\{1,2,3,4\}$ carry the standard conformal weights.
- **Exact 4D UV/IR finiteness test:** Every nonempty subset $S \subseteq V_{\text{loop}}$ of size $r = |S|$ is checked against the internal-cluster UV bound $E_{\text{net}}(S) \le 2r - 3$ (for $r \ge 2$) and the single-external-pin IR/collinear pinch bound $E_{\text{net}}(S \cup \{e\}) \le 2r - 1$ for every $e \in \{1,2,3,4\}$ (for $r \ge 1$). Across `fourloopint.m`, this partitions the 412 basis integrals into exactly **330 finite** and **82 divergent** integrals (and **15/15 finite** on `threeloopint.m`).

### 2.2 Canonical Basis Matching & Crossing Pullbacks (`LSBasisMatch`, `LSExternalSymmetries`, `LSPullbackUVD`, `LSPullbackChart`)
- **`LSBasisMatch[integrand]`:** Vectorized $S_4 \times S_L$ canonical graph matcher against `threeloopint.m` (15/15 exact) and `fourloopint.m` (412/412 exact), returning `<|"Matched", "LoopOrder", "BasisID", "Chart", "Factor", "Permutation"|>`.
- **Crossing chart convention:** The six $S_3$ crossing charts act on $(u, v)$ and conformal prefactors $\Phi(u, v, d)$ as:

| Chart | External perm $\sigma$ | $(u', v')$ | Conformal factor $\mu_\sigma$ | Signed $d$ pullback $d'$ |
|---|---|---|---|---|
| `"id"` | `{1,2,3,4}` | $(u, v)$ | $1$ | $+d$ |
| `"W"` | `{3,2,1,4}` | $(v, u)$ | $1$ | $-d$ |
| `"C"` | `{1,3,2,4}` | $(1/u, v/u)$ | $1/u$ | $-d/u$ |
| `"S"` | `{2,1,3,4}` | $(u/v, 1/v)$ | $1/v$ | $-d/v$ |
| `"WC"` | `{3,1,2,4}` | $(v/u, 1/u)$ | $1/u$ | $+d/u$ |
| `"SC"` | `{2,3,1,4}` | $(1/v, u/v)$ | $1/v$ | $+d/v$ |

- **`LSExternalSymmetries[integrand]`:** Computes the exact external-leg symmetry subgroup $G_{\mathrm{ext}} \le S_4$ (including pure-external factor ratios for `PolyNum` split remainders), `LoopAutomorphismOrder`, `ExtSymOrder`, and minimal $S_3$ right-coset representatives `MinimalS3FrameCosets`.
- **`LSFactorizedComponents[integrand]`:** Finds the connected components of $V_{\text{loop}}$ induced by all loop-loop edges (both denominator and numerator), identifying all **33 / 412** factorized integrals.

### 2.3 Three-Loop Pinch & Box-Deletion Inheritance (`LS3LPinchAudit`, `LS3PtSubgraphs`)
When an internal vertex $v$ pinches onto an external leg $e$ (`Pinch3L`), a double propagator collapses (`PinchDoubleProp`), or a pure 4-valent box loop integrates out (`BoxDel3L`), the four-loop integral inherits lower-weight rational prefactor structure from a three-loop parent in `threeloopint.m`:
- `LS3LPinchAudit` enumerates all `Pinch3L`, `PinchDoubleProp`, and `BoxDel3L` descendants, matches each to its canonical 3-loop basis ID and crossing chart via `LSBasisMatch`, and pulls back the exact 3-loop weight-6 (`W6Prefactors`) and weight-5 (`W5Prefactors`) prefactor spans from the bundled 15-integral 3-loop table (including the 7-dimensional weight-6 span of `3L#15`).
- Also reports `Has2LoopLadderContraction` and `SharedPinNumerators` (verified 412/412 identical to `LSBootstrapPrediction`).
- `LS3PtSubgraphs` detects 2-loop and 3-loop conformal 3-point subgraphs (`Conformal3Pt`) and hidden 2-loop double-pole motifs (`MotifA`, `MotifB`).

### 2.4 Universal Twin-Pair Numerator-Kill Theorem (`LSCoreSubgraphAudit`)
Every non-rational four-loop four-point integral in the 412 basis is governed by one or more of the four minimal numerator-free core topologies:
- **Elliptic cores:** $I_{26}$ (elliptic curve family with $j$-invariant orbit $\rho \in \{u/v^2, v/u^2, uv\}$) and $I_{29}$ (elliptic curve family with $j$-invariant orbit $\lambda \in \{u, v, v/u\}$).
- **Algebraic one-fold cores:** $I_{33}$ (6 crossed charts with square-root radicands $\sqrt{(u-v)^2 - 4v}$ and $S_3$ images) and $I_{34}$ (3 crossed charts, star topology).

A naive denominator-subgraph check produces false positives on $I_{29}$ and $I_{34}$ whenever a numerator factor vanishes identically on the core's maximal cut. The **Universal Twin-Pair Numerator-Kill Theorem** gives an exact, parameter-free graph criterion with **zero integral-ID hardcoding**:

> **Definition (Twin Pairs of a Core $C$).** For a numerator-free core graph $C$ with loop vertices $V_{\text{loop}}(C)$ and denominator edges $E_{\text{den}}(C)$, a pair of non-adjacent loop vertices $\{a, b\} \notin E_{\text{den}}(C)$ is a **twin pair** of $C$ if $a$ and $b$ have identical denominator neighborhoods in $C$: $N_C(a) = N_C(b)$.
>
> Auto-derived directly from `fourloopint.m`:
> - $\operatorname{Twin}(I_{26}) = \emptyset$, $\operatorname{Twin}(I_{33}) = \emptyset$;
> - $\operatorname{Twin}(I_{29}) = \{\{5, 6\}, \{7, 8\}\}$;
> - $\operatorname{Twin}(I_{34}) = \{\{7, 8\}\}$.

> **Theorem (Twin-Pair Numerator Kill).** On the maximal cut of an embedding $\phi: C \hookrightarrow G$, twin loop vertices $\{a, b\} \in \operatorname{Twin}(C)$ share the same four on-shell propagator pins and therefore coalesce to the same point in the double-box / star cut geometry ($x_{\phi(a),\phi(b)}^2 = 0$). Consequently, an embedding $\phi$ is **killed** if and only if the numerator of $G$ contains a twin-pair edge $x_{\phi(a),\phi(b)}^2$ (or, for a polynomial numerator `PolyNum`, vanishes identically under the twin-coincidence substitution $x_{\phi(a),\phi(b)}^2 \to 0$ and $x_{\phi(b),w}^2 \to x_{\phi(a),w}^2$).

`LSCoreSubgraphAudit[integrand]` enumerates all denominator embeddings $(\sigma_{\text{ext}}, \sigma_{\text{loop}})$ of $\{I_{26}, I_{29}, I_{33}, I_{34}\}$, classifies each embedding as surviving or killed (`KillReason -> "TwinPairNumerator"`), and reports surviving crossing charts and orbits (`I26`: `C/id, S/WC, SC/W`; `I29`/`I34`: `S/id, W/WC, C/SC`; `I33`: all 6 charts). Across all **314** audited four-loop integrals, this achieves **100.0% precision and 100.0% recall (0 FP, 0 FN)** on all four cores (`I26`: 32/32, `I29`: 7/7 eliminating 10 finite FPs, `I33`: 27/27, `I34`: 12/12 eliminating 4 finite FPs).

### 2.5 Unified Structural Summary (`LSInnerStructure`)
`LSInnerStructure[integrand, opts]` combines `LSPowerCounting`, `LSBasisMatch`, `LSFactorizedComponents`, `LSExternalSymmetries`, `LS3LPinchAudit`, `LS3PtSubgraphs`, `LSCoreSubgraphAudit`, and (optionally `"IncludeSplits" -> True`, `"RankSplits" -> True`, `"IncludeParentSplits" -> True`) numerator-split diagnostics into a single `Association`. Across the full 412-integral basis, `LSInnerStructure` completes in **10.99 seconds**.

---

## 3. Conformal Numerator Splits (`NumeratorSplits.wl`)

Given a numerator monomial containing two disjoint edge factors $x_{ac}^2 x_{bd}^2$ (or a multi-pair product), rewriting
$$x_{ac}^2 x_{bd}^2 = \bigl(x_{ac}^2 x_{bd}^2 - x_{ad}^2 x_{bc}^2 - x_{ab}^2 x_{cd}^2\bigr) + x_{ad}^2 x_{bc}^2 + x_{ab}^2 x_{cd}^2$$
decomposes a finite conformal integral into a finite polynomial-numerator remainder plus simpler basis integrals (often isolating an elliptic/algebraic core or splitting a graph with non-minimal poles into simpler children).

### Public Functions
- **`LSNumeratorSplit[integrand, recipe, opts]`:** Applies a specified single-pair or multi-pair recipe (supports `"Operation" -> "Product" | "Add"`), verifies 4D finiteness of the remainder and every child term via `LSPowerCounting`, and matches every child to its canonical `BasisID`, crossing `Chart`, and conformal `Factor`.
- **`LSNumeratorSplits[integrand, opts]`:** Discovers all finite conformal splits up to `"MaxPairs" -> 1` (or `2`). Across `fourloopint.m`, discovers **1,303 verified single-pair finite splits** across **258 splittable finite graphs** in **11.46 seconds**.
- **`LSRankNumeratorSplits[integrand | splitsList, opts]`:** Ranks splits purely structurally (zero integral-ID hardcoding) using `LSCoreSubgraphAudit` and loop-numerator degree — prioritizing splits that isolate minimal numerator-free cores ($I_{26}, I_{29}, I_{33}, I_{34}$), separate mixed cores, or reduce core multiplicity.
- **`LSParentSplits[integrand | basisID]`:** Lazily indexes all 1,303 single-pair splits across `fourloopint.m` and returns every parent split in which the target integral appears as a child term (for instance, `I285 -> 2 I254` and `I257 -> I254(S)/v + I139(SC)/v` for `I254`, or `I361 -> 2 I284` for `I284`).
- **`LSIntegratedSplit[integrand, recipe, opts]`:** Runs integrated prefactor prediction on the split remainder and children and composes them via `LSIntegratedCompose` (forwarding `"CloseUnderParentSymmetry" -> True` when requested).

---

## 4. Repaired Zero-Silent-Drop 6D & Case-1 Engine (`RepairedLS6D.wl`)

`RepairedLS6D.wl` fixes all silent truncation and starvation failure modes of fixed-timeout cut pipelines while preserving strict purity of raw cut residues (integrated prefactor lifts remain strictly in `LeadingSingularityIntegrated.wl`):

### Key Algorithmic Upgrades
1. **Core-Guided Targeted Cuts FIRST:** Before scanning generic 6D configurations, `LeadingSingularities6DRepaired` queries `LSCoreSubgraphAudit`:
   - `CoreI33` targets every surviving $I_{33}$ embedding directly in Pattern 3 (`I361` extracts all **6/6** crossed $I_{33}$ algebraic cuts in **`0.24 s`** rather than starving behind generic loops!).
   - `CoreI34` targets every surviving $I_{34}$ star embedding directly in Pattern 5.
   - Immediately followed by PolyNum-guarded Pattern 4 (`allBipSplits` including $K_4$, symbolic quartic $j$-invariant classifier, hyperelliptic and algebraic curves) and Pattern 6c ($I_{29}$).
2. **Complete 16-Pattern 6D Superset & Proportional Budget Scheduling:**
   - Restores all patterns across 3-loop (`P1`, `P3`) and 4-loop (`P1`, `P2`, `P2b`, `P2c`, `P2d` $\mathbb{P}^3$ quadric, `P3`/`3d`/`8`, `P3b`, `P3c`, `P3e` null-line chain, `P4`, `P4r`, `P5` Star + Star-Surface2, `P6a`, `P6b`, `P6c`, `P6d` coupled degree-4 box pair with fixed `ExtNumMap` + `PolyNum` guard, `P7a` `TwoBox4Ext6D`, `P7b` `OneBox4Ext6D`), plus non-bipartite algebraic curve detection and adaptive `MaxWeightDrop -> 4` retry.
   - Eliminates hardwired `0.6 s–1.5 s` micro-timeouts that silently dropped valid cuts on deep graphs (`I247, I259, I261, I355, I284, I361`).
   - Case-1 + Gram7 uses round-robin permutation ordering with Stage-1A budget donation.
3. **Exact Symbolic Speedups:**
   - Exact symmetry orbit reduction ($G_{\text{full}}$ for rational/algebraic patterns; $G_{V_4}$ for elliptic patterns so $j$-invariants stay exact),
   - Two-prime modular-screened + exact-verified `PrefactorBasis`,
   - Exact double-pole & $\deg D = \deg N$ infinity residue fast paths, Fubini variable-order reduction, and $z \leftrightarrow \bar{z}$ conjugation deduplication.
4. **Truthful Completeness Diagnostics:** Every report exposes `IsProvenComplete`, `HadTimeout`, `HadTruncation`, `TruncatedPatterns6D`, `TimedOutSubsteps6D`, `HiddenCoreWarnings` (comparing `LSCoreSubgraphAudit` against actually extracted algebraic/elliptic cuts), plus `LSStandardAlphabetDenQ` / `LSFilterStandardAlphabet` for the standard 8-letter conformal alphabet $\{u, v, d, u-1, v-1, u-v, u+v-1, 1+u-v, 1-u+v\}$.

### Public Entry Points
- `LeadingSingularitiesRepaired[integrand, opts]` *(alias `RepairedLeadingSingularities`)*
- `LeadingSingularities6DRepaired[integrand, opts]` *(alias `RepairedLeadingSingularities6D`)*
- `LeadingSingularitySumRepaired[terms, opts]` *(alias `RepairedLeadingSingularitySum`)*
- `LSStandardAlphabetDenQ`, `LSFilterStandardAlphabet`, `LSCutReportToJSON`, `LSBasisIntegrand`

---

## 5. Integrated Rational Prefactor Completion (`LeadingSingularityIntegrated.wl`)

Raw maximal cuts capture residues on codimension-$4L$ contours, whereas the integrated transcendental function can require additional rational prefactors at the same or lower transcendental weight (from endpoint divided differences, Gram-determinant relations, wall residue towers, 3-loop pinch inheritance, or algebraic collapse walls). `LeadingSingularityIntegrated.wl` implements a purely structural, **zero-integral-ID-hardcoding** completion algebra with strict provenance tracking (`IntegratedProvenance`) and strict separation between bare rational spans (`IntegratedBarePrefactorsByWeightDrop`), full spans including period-only lifts (`IntegratedPrefactorsByWeightDrop`), and `IntegratedPeriodOnlyAdditions`.

### Completion Modes (`"Completion" -> "Endpoint" | "Full" | "Complete"`)
1. **`"Endpoint"`:**
   - **Divided-difference endpoint splitting** (`DividedDifference`): expands single-variable endpoint poles $1/z$, $1/(1-z)$, $1/\bar{z}$, $1/(1-\bar{z})$ via $(f(z)-f(\bar{z}))/d$ (`1/u`, `1/v`, `1`).
   - **Bilinear & polynomial reduction** (`Bilinear`, `Polynomial`): reduces $z/d^2 = (1+u-v)/(2d^2) + 1/(2d)$ and symmetric polynomial shifts.
   - **Gram-determinant completion** (`Gram`, `GramWithPin`, **Rule 1**): triggers whenever any high-weight Gram seed or order-$\ge 2$ pole in $d$ appears (`orderAt[early, d] >= 2`), offering $\{1/d, 1/d^2, u/d^2, v/d^2\}$ at drops $\{1,2\}$ and $1/d$ at drop $3$.
2. **`"Full"` *(default)*:** Everything in `"Endpoint"` plus:
   - **Wall principal-part, regular, derivative, Euler-jet & reflected-pin towers** (`WallPrincipalPart`, `WallRegular`, `WallDerivative`, `EulerJet`, `RetainedPole`, `MixedPole`, `RegularPart`, `ReflectedPins`) on walls $w \in \{u-1, v-1, u-v\}$.
   - **Rule 2 (`WallTransverse`):** Quadratic-wall transverse numerator lift when a weight-drop wall carries order-$\ge 2$ denominator factors (closes $I_{191}$ weight-7 transverse sector).
   - **Rule 3 (`GramPowerDescent`):** Exact $/d^3$ weight-descent tower whenever a graph exhibits a $1/d^3$ leading cut (closes $I_{258}$ weight-7 $/d^3$ span).
   - **Rule 4 (`Pinch3LInheritance`, `BoxDel3LInheritance`, `MixedEndpointPole`):** Inherits pulled-back weight-6/weight-5 rational prefactors from matched 3-loop pinch / box-deletion parents via `LS3LPinchAudit` (including `3L#13` at drop 0, closing $I_{63}$ and $I_{286}$), and separates mixed $\{0,1\}$ endpoint poles by partial fractions $1/(z(1-z)) = 1/z + 1/(1-z)$ (closing all 6 grades of $I_{329}$ and both grades of $I_{238}$).
   - **Rule 5 (`AlgebraicWallEulerJet`):** For graphs with a surviving $I_{33}$ core embedding in chart $c$, homogenizes the pulled-back canonical $I_{33}$ radicand $(u-v)^2 - 4v$ to derive the exact algebraic collapse wall ($u-v$ for `id`/`W`, $v-1$ for `C`/`WC`, $u-1$ for `S`/`SC`) and generates the associated cubic-wall Euler-jet descent tower (closing $I_{249}$ weights 8, 7, 6).
3. **`"Complete"`:** Everything in `"Full"` plus `TwoLoopLadder`, `TwoBox4ExtGram` (closes $I_{170}$ and $I_{258}$ weight-6), `ExtSymClosure`, and advisory `CubicPoleRemainderWarnings` (never mixed into bare spans).
4. **Opt-in Divergent Diagnostic (`"IncludeDivergentDiagnostic" -> False`):** When explicitly set to `True` on a 4-loop integral that fails `LSPowerCounting[g]["IsFinite4D"]` and has a $1/d$ seed, offers $1/d$ across drops $\{0,1,2,3\}$ (`DivergentDiagnostic`), closing **16/16** $\epsilon$-regulated series while leaving every finite 4-loop integral and every 3-loop control strictly invariant.

### Composition & Parent-Symmetry Closure (`LSIntegratedCompose`)
`LSIntegratedCompose[basePred, {{termPred, chart, multiplier}, ...}, opts]` pulls back every child/parent prefactor space by `(chart, multiplier)`, sums rational spans at each weight drop with exact rank reduction, and — when `"CloseUnderParentSymmetry" -> True` with `"ParentGraph" -> g` — closes every weight drop under the exact external symmetry group $G_{\mathrm{ext}}(g)$ computed by `LSExternalSymmetries[g]`.

---

## 6. Classic Engine Architecture (`LeadingSingularity.wl`)

`LeadingSingularity.wl` remains 100% backwards-compatible and organized into seven sections:
1. **Position-Space Algebra & Core Utilities:** `x, V, VD, V2, SD, ShowV2, PerfectSquareOut`, `FastPSO`, `ReduceModD2`, `MergeDuplicateSqrts`, `ToUVD`, `ToZZ`, `ZZToUVD`, `ZZToV2Format`, `PrefactorBasis`, `DeduplicateBranchList`, and `ClassifyEllipticJ` (identifying the $I_{26}$ and $I_{29}$ $S_3$-orbits and flagging any non-constant curve outside them as `"NEW_ELLIPTIC"`).
2. **Core Cut Helpers:** `Jacob`, `AdmissibleCutQ`, `ResolveCondition` (with the exact Midpoint-Linearity Theorem), `ReOrganize`, and `ResolveOrder` (with general polynomial numerator support).
3. **Derivative-Residue & Conformal Subgraph Engine:** `DerivResCP3`, `DerivRes4Cut`, `DerivRes4CutInverted`, `RationalSqrtSeries`, `DetectMotifA`, `DetectMotifB`, and `Detect3PtConformalSubgraphs`.
4. **Degree-$\ge 5$ Vertex Cutting & 6D Embedding-Space Engine:** Direct & deferred 7-point Gram solver (`ResolveDeferredGram`, `TwoBoxRootDuality`) plus the 6D embedding-space frame `ExtX6D`, `ProjectiveCutMeasure6D`, bounded geometry cache `$LSGeoCache` (`ClearLSCaches[]`, `LSCacheStats[]`), `IteratedResidues6D`, `QuarticJInvariant`, `LoopAutomorphisms6D`, `ExternalSymmetries6D`, and `LeadingSingularities6D` (with the Pattern-6d `ExtNumMap` + `PolyNum` guard fix).
5. **Unified One-Loop Cutter:** `CutOneLoopExtended` (8-element branch state with 4D conformal pinch double-pole extraction) plus the backwards-compatible 5-argument `CutOneLoop` wrapper.
6. **Unified Drivers:** `RunBranchesLoop`, `FinalizeBranchRecord`, `LSComputeCore`, `LeadingSingularities`, `LeadingSingularitiesExtended`, `LSBootstrapPrediction`, `LSBootstrapContainsQ`, and `LSBootstrapJetTest`.
7. **AI/Automation Wrapper:** `LeadingSingularityAssist` preserving all 15 original keys (`Status`, `NumLeadingSingularities`, `LeadingSingularities`, `Summary`, `LoopVariables`, `SolvingOrder`, `Milestones`, `HasHigherPole`, `HigherPoleUncancelled`, `HigherPoleRecords`, `HasPossibleElliptic`, `EllipticCutInfo`, `Warnings`, `Info`, `FullLog`) and adding structured extended keys (`LeadingSingularitiesByWeightDrop`, `PrefactorsByWeightDrop`, `WeightDropPrefactors`, `MaxWeightDrop`, `HasWeightDrop`, `Degree5CutUsed`, `Degree5Method`, `HigherPoleMotifs`, `AlgebraicLeadingSingularities`, `AlgebraicCurves`, `EllipticChannels`, `EllipticFamilies`, `HasVerifiedElliptic`, `HyperellipticChannels`, `UnresolvedMultiloopCut`, `Timing`).

---

## 7. Independently Verified Benchmark Summary

All benchmarks below were verified using exact rational linear algebra over $\mathbb{Q}[z,\bar{z}]$ (`python-flint`) with `OMP_NUM_THREADS=1` and `$HistoryLength = 0`:

### 7.1 Integrated Prefactor Completion (329 Audited Integrals: 15 3L + 314 4L)

| Configuration | 3L Controls (15) | Finite Whole (225) | Isolated Components (65) | Regulated (16) |
|---|---:|---:|---:|---:|
| Classic upstream (`LeadingSingularity.wl` + `LSBootstrapPrediction`) | 15 / 15 | 180 / 225 | 34 / 65 | 10 / 16 |
| `LSIntegratedPrediction` (`"Endpoint"`, `IncDiv=False`) | **15 / 15** *(+0 rank)* | 217 / 225 | 44 / 65 | 13 / 16 |
| `LSIntegratedPrediction` (`"Full"`, `IncDiv=False`) | **15 / 15** *(+0 rank)* | **225 / 225** | 51 / 65 | 13 / 16 |
| `LSIntegratedPrediction` (`"Full"`, `IncDiv=True`) | **15 / 15** *(+0 rank)* | **225 / 225** *(identical rank)* | 51 / 65 | **16 / 16** |
| `LSIntegratedPrediction` (`"Complete"`, `IncDiv=False / True`) | **15 / 15** *(+0 rank)* | **225 / 225** | 53 / 65 | 13 / 16 · **16 / 16** |
| `+ RepairedLS6D` (`TimeLimit -> 60`, pure standalone) | **15 / 15** | **225 / 225** | **58 / 65** *(closes `I247, I259, I261, I284, I361`)* | 13 / 16 · **16 / 16** |
| `+ RepairedLS6D` (`TimeLimit -> 60`, union w/ classic) | **15 / 15** | **225 / 225** | **59 / 65** *(+ closes `I355`)* | 13 / 16 · **16 / 16** |
| `+ 1-Pair Splits` (`LSIntegratedCompose`, `CloseUnderParentSymmetry -> True`) | **15 / 15** | **225 / 225** | **65 / 65 (100%)** *(closes `I213, I254, I274, I302, I331, I337` + `I355` pure)* | 13 / 16 · **16 / 16** |

### 7.2 Inner-Structure Audit (All 412 4L Basis Integrals, `10.99 s`) & Live Core Detection

- **Twin-Pair Theorem precision & recall across all 314 audited integrals:**
  - `I26`: **32 / 32 TP, 0 FP, 0 FN** (100% / 100%; 60 surviving across 412)
  - `I29`: **7 / 7 TP, 0 FP, 0 FN** (100% / 100%; 13 surviving & 19 all-killed across 412; raises survey precision from 37.5% to 100.0%)
  - `I33`: **27 / 27 TP, 0 FP, 0 FN** (100% / 100%; 52 surviving across 412; 52/52 exact chart-orbit agreement across direct decompositions)
  - `I34`: **12 / 12 TP, 0 FP, 0 FN** (100% / 100%; 21 surviving & 6 all-killed across 412)
- **Live `RepairedLS6D` verification (20 benchmark graphs including `I26, I29, I33, I34, I156, I253, I260, I297, I361` and all 12 hard component graphs):** **20 / 20** empty `HiddenCoreWarnings`, **0** elliptic false positives, `I361` extracts **6/6** crossed $I_{33}$ algebraic cuts (`CoreI33` in `0.24 s`) + $I_{26}$ elliptic (`IsProvenComplete = True` in `38.9 s`), and `I297` detects **both** $I_{26} + I_{29}$ elliptic + $I_{33}$ algebraic (`IsProvenComplete = True` in `22.6 s`).
- **Master Standalone Regression Suite (`tests/run_all_tests.wls`):** **5 / 5 suites passing (218 / 218 assertions)**, hygiene gate **CLEAN** across all 13 `.wl`/`.wls` files.
