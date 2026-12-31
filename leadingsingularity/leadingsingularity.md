# LeadingSingularity Module — Architecture & Algorithms

A self-contained Mathematica module (`LeadingSingularity.wl`) that computes
leading singularities of planar and nonplanar multi-loop conformal integrands
via maximal cuts, extended with **derivative-residue leading singularities**,
**degree-$\ge 5$ vertex cutting** ([arXiv:2607.11645](https://arxiv.org/abs/2607.11645),
Sec. 2.1.2), **exact conformal 3-point subgraph reduction**, and a **14-pattern
6D embedding-space cut & elliptic-curve classifier**. The original cut benchmark and the weight-resolved bootstrap comparison use different coverage criteria.

## Graded bootstrap prefactors for four-loop four-point graphs

Use the residue fields for cut calculations. When building an integrated ansatz, the
structured interfaces supply a second set of fields. For example, from this directory

```wolfram
Get["LeadingSingularity.wl"]
graphs = Get["fourloopint.m"];
r = LeadingSingularitiesExtended[graphs[[283]], "Complete" -> True, "MaxWeightDrop" -> 3];
r["PrefactorsByWeightDrop"]
r["BootstrapAdditionalPrefactorsByWeightDrop"]
r["BootstrapPeriodOnlyAdditions"]
r["BootstrapEvidence"]
```

The raw keys, including `"MaxWeightDrop"`, `"Details"` and the assist flag
`"HasWeightDrop"`, still describe computed cuts. `"BootstrapPrefactorsByWeightDrop"`
is the union of the cut list and an empirical trial space. Its integer key $k$
corresponds to weight $8-k$. `"BootstrapAdditionalPrefactorsByWeightDrop"`
contains the proposed additions alone. Use the new drop-three terms only in the
period lift. The residue search depth does not truncate these proposals. The default
list interface is unchanged. To revisit a saved cut with arbitrary external labels use
`LSBootstrapPrediction[integrand, rawPrefactorsByWeightDrop, ext]`. Pass the **raw**
association once. Feeding suggested terms back as cuts would manufacture seeds.

The rule tests whether $1/d$ is in a rational derivative span at drop one or two.
A second trigger is an internal numerator whose ends share at least four distinct
denominator neighbours, with $1/d$ in the top span. Either trigger permits $1/d$
at weights seven and six and in the period-only lift at five. If the derivative
trigger and such a numerator are both present, the rule also tries the even triplet
$(u+v-1,1+u-v,1-u+v)/d^2$ at seven and six when all three occur at eight.
Membership is a polynomial rank test over the rationals after substitution in
$z,\bar z$. The trigger is a graph heuristic. It makes no assertion about
additional derivative residues or about the function class of uncomputed graphs.

In the [graded regression](../research/nonplanar_correlator/bootstrap/frontier/ls_audit/README.md),
all 41 direct rational formulas fit the measured weight-eight spans, 32 fit the raw
lists at every occupied weight and 41 fit the proposed spans. The rule offers
additional terms on 20 graphs, including 11 where the raw result already suffices.
This is in-sample coverage. The earlier 50-formula benchmark below concerns the
original coverage metric and cannot establish graded completeness.


### Testing a transverse light-cone coefficient

For a rational top-weight basis, `LSBootstrapJetTest[fs, frame, y, targets, additions]` checks whether the same coefficient vector can reproduce all requested powers of a given word. Each row of `targets` is the list of coefficients at powers zero through the requested order for one maximal-length word. Each word has independent unknowns. Negative powers must cancel. Use exact rational input and split a mixed-parity list first. The supported frames are `"1234"`, `"1432"` and `"1324"`, with local coordinates $z_{\rm loc}=y$, $\bar z_{\rm loc}=U/y$. The calculation clears denominators and takes ranks over the rationals. The last argument is optional.

For I353 the coefficient of $H_{0001}$ at log power four vanishes at leading power in both native and crossed frames. The candidate first-order functions below come from [spin-transfer reconstruction](../research/nonplanar_correlator/bootstrap/frontier/transverse/README.md).

```wolfram
raw = LeadingSingularitiesExtended[graphs[[353]], "Complete" -> True, "Quiet" -> True];
fs = raw["PrefactorsByWeightDrop"][0];
parts = DeleteDuplicates[DeleteCases[Flatten[Table[
    Cancel[(a + sign (a /. d -> -d))/2], {a, fs}, {sign, {-1, 1}}]], 0]];
extra = {-u/(d (u-v))};
LSBootstrapJetTest[parts, "1234", y, {{0, 1/(24 (1-y))}}, extra]
LSBootstrapJetTest[parts, "1432", y, {{0, 1/(24 y (1-y))}}, extra]
f1 = 1/(24 (1-y));
f2 = (2 y^4 - 7 y^3 + 9 y^2 - 5 y + 2)/(24 y^2 (y-1)^2);
jet = {{0, f1, Cancel[f2 + (1/y - 1) D[f1, y]]}};
LSBootstrapJetTest[Append[parts, u v/(d (u-v)^2)], "1234", y, jet, extra]
```

The second-order input changes from fixed $Y=1-V$ to fixed $y$ using $Y=y+U(1/y-1)$. The first power alone allows both $R=uv/[d(u-v)^2]$ and $R_{\rm s}=-u/[d(u-v)]$. At the second power the former misses a term in $H_{0001}$ and the opposite term in $H_{0111}$. The [two-order test](../research/nonplanar_correlator/bootstrap/frontier/transfer/README.md) compares the reconstructed rational coefficients and independently checks the graph sequences in two finite fields.

For four-loop four-point graphs whose leading span contains $1/d$, $uv/[d(u-1)^2]$ and $uv(1+u)/[d(u-1)^3]$, the empirical bootstrap now proposes $R_{\rm s}$ when absent. The lower-weight proposals are unchanged. They include the constant, $1/d$ and the Gram triplet at weights seven and six, plus $1/(u-1),v/[d(u-1)],1/(u-1)^2$ at seven. Only I353 triggers in the 122-graph calibration. Read `raw["BootstrapEvidence"]["TransverseWordProposal"]` for the trigger and `raw["BootstrapPrefactorsByWeightDrop"]` for the trial. The raw cut output and residue traces are unchanged. The proposal addresses a necessary highest-length condition. The larger simultaneous fits use additional lower-weight directions and do not establish a full integral.

## Package Structure

`LeadingSingularity.wl` is organized into seven sections:

1. **Position-Space Algebra & Core Utilities** — preserves the original
   `x, V, VD, V2, SD, ShowV2, PerfectSquareOut` algebra and adds
   rational-square-extracting `FastPSO`, `ReduceModD2`, `MergeDuplicateSqrts`,
   `ToUVD`, `ToZZ`, `ZZToUVD`, `ZZToV2Format`, `PrefactorBasis`,
   `DeduplicateBranchList`, and the exact 2-point elliptic $j$-invariant
   classifier `ClassifyEllipticJ` (identifying the $I_{26}$ and $I_{29}$
   $S_3$-orbits and flagging any non-constant curve outside them as
   `"NEW_ELLIPTIC"`).
2. **Core Cut Helpers (Preserved & Bug-Fixed)** — `Jacob` (safe zero-determinant
   handling), `AdmissibleCutQ` (uses `Select` instead of `Complement` so
   repeated $\lambda$ square roots are counted), `ResolveCondition`,
   `ReOrganize`, and `ResolveOrder` (supports general polynomial numerators).
3. **Derivative-Residue & Conformal Subgraph Engine** — `DerivResCP3`,
   `DerivRes4Cut`, `DerivRes4CutInverted`, `RationalSqrtSeries`,
   `DetectMotifA`, `DetectMotifB`, and `Detect3PtConformalSubgraphs`.
4. **Degree-$\ge 5$ Vertex Cutting & 6D Embedding-Space Engine** —
   - *Mechanism 1 (pure `V2[x[a,b]]`)*: `GramMatrixV2`, `G5AsymMatrixV2`,
     `TwoBoxRootDuality`, `ResolveSingleDeferredGram`,
     `ResolvePairDeferredGram`, `ResolveDeferredGram`.
   - *Mechanism 2 (exact 6D embedding-space chart)*: `Dot6`, `Eta6`, `ExtX6D`,
     `ProjectiveCutMeasure6D`, `Curve3Pin6D`, `Surface2Pin6D`, `Fold3Pin16D`,
     `Curve3PinGeneral6D`, `BoxRoots6D`, bounded universal geometry caches
     (`$LSGeoCache`, `ClearLSCaches[]`, `LSCacheStats[]`, `BoxRootsC3C3`,
     `BoxRootsS2Only`, `BoxRootsS2C3`, `BoxRootsFold1`, `Fold3Pin16DMeasure`,
     `QuarticSymCached`), `EvalRatModSqrt`, `Res1Fast6D` (exact factored
     simple-pole & infinity-degree shortcuts), `IteratedResidues6D`,
     `Res2Simple`, `QuarticJInvariant`, `LoopAutomorphisms6D`,
     `DedupByLoopAuts6D`, and `LeadingSingularities6D`.
5. **Unified One-Loop Cutter** — `CutOneLoopExtended` (operating on 8-element
   branch states `{den, num, replam, remain, deltaW, deferred, knownRules, trace}`
   with 4D conformal pinch double-pole extraction) plus the backwards-compatible
   5-argument `CutOneLoop` wrapper.
6. **Unified Drivers** — `RunBranchesLoop` (with wall-clock budget and
   end-of-step dead-end alternate-loop rescue), `FinalizeBranchRecord`,
   `LSComputeCore` (automatic multi-order Case-1 $\to$ 6D fallback, `"TimeLimit"`
   support, and strict malformed-input / `Graph` validation),
   `LeadingSingularities`, and `LeadingSingularitiesExtended`.
7. **AI/Automation Wrapper** — `LeadingSingularityAssist` (single-pass capture
   using `` Internal`Bag ``, preserving all 15 original keys and returning
   structured extended keys for weight-drop prefactors, algebraic LS, verified
   elliptic channels/families, and hyperelliptic detection).

## Extension 1: Derivative-Residue Leading Singularities & Subgraph Reductions

When a maximal cut encounters an **uncancelled higher pole** (order $m \ge 2$),
taking the residue lowers the transcendental weight by $\Delta W = m - 1$ (or
$\Delta W = 1$ via integration-by-parts boundary terms). Instead of aborting
the cut loop with `Throw[{}]`, `CutOneLoopExtended` extracts the derivative
residues and `Continue[]`s so sibling $\Delta W = 0$ branches are preserved.

### Five Higher-Pole & Subgraph Mechanisms Handled

1. **Mechanism A (Uncancelled `Power[P(var), m]` in denominator)** &
   **Mechanism C (Vanishing 4-cut Jacobian $\det J = 0$)**:
   - On a 4-point loop (`Length[pts] == 4`), `DerivResCP3` works covariantly in
     $\mathbb{CP}^3$ with the embedding-space quadric
     $Q_5(Y) = \det(G)\,Y^T G^{-1} Y = 0$, extracting the Cauchy derivative
     residue ($\Delta W = m - 1$), the symmetric $Q_5$ IBP boundary ($\Delta W = 1$),
     and the antisymmetric $Q_5$ IBP boundary ($\Delta W = 1$), where
     $\operatorname{Disc}(Q)/\det G$ is an exact perfect square yielding rational
     prefactors (e.g. $1/v$ in $I^{(3)}_4, I^{(4)}_{264}$; $1/u$ in
     $I^{(3)}_{14}, I^{(4)}_{266}$).
   - If numerator cancellation lowers the true pole order to $m_{\text{true}} = 1$,
     the residue is emitted at $\Delta W + 0$ (zero false positives on cancelled
     higher poles such as $I^{(4)}_{66}$).
2. **Mechanism B (Remaining denominator / square root vanishes on 4-cut `sol`)**:
   - `DerivRes4Cut` applies rational series expansion (`RationalSqrtSeries`)
     under a 4-cut $\tau$-deformation.
   - For 5-point loops (4 cut pins + 1 uncut pin $x_b$, e.g. $I^{(4)}_{350}$),
     `DerivRes4CutInverted` performs an exact conformal inversion sending
     $x_b \to \infty$ ($x_{ij}^2 \mapsto x_{ij}^2/(x_{ib}^2 x_{jb}^2)$), restoring
     exact conformal invariance of $\det J(\tau)$ to all orders.
3. **4D Conformal Pinch Double-Pole Rule**:
   - When a reduced loop contains an explicit double propagator
     `V2[x[var, p]]^2` with `Length[select] <= 4` (e.g. Motif A 2-loop
     descendants $I^{(4)}_{54}, I^{(4)}_{159}, I^{(4)}_{289}$ and 4-pin box
     descendants $I^{(4)}_{107}, I^{(4)}_{224}$), `CutOneLoopExtended` extracts
     the spherical pinch residue $x_{\text{var}} \to x_p$ ($\Delta W \to \Delta W + 1$).
4. **Hidden 2-Loop Double-Pole Subgraphs (`DetectMotifA`, `DetectMotifB`)**:
   - **Motif A** (adjacent pair $(u, v)$ linked by $x_{uv}^2$ sharing 3 common
     pins, swapped extra edges/numerators, or 4 common pins paired with a
     denominator edge $(p, q)$ as in $I^{(4)}_{269}$): collapses $(u, v)$ on the
     null conic with $\Delta W = 1$.
   - **Motif B** (non-adjacent pair $(u, v)$ sharing 4 pins containing at least
     one denominator pin edge and swapped extra edges, e.g. $I^{(4)}_{92},
     I^{(4)}_{250}, I^{(4)}_{321}$): seeds the shared 4-pin box-pair cut.
5. **Exact Iterated Conformal 3-Point Subgraph Reduction (`Detect3PtConformalSubgraphs`)**:
   - By 3-point conformal uniqueness, any $k$-loop subgraph $S$ ($k \ge 2$)
     whose incident edges touch only $S$ and 3 boundary vertices $\{a,b,c\}$
     with net conformal weights $(w_a, w_b, w_c)$ integrates to
     $C_S\,x_{ab}^{-\alpha} x_{ac}^{-\beta} x_{bc}^{-\gamma}$ with
     $\alpha = (w_a+w_b-w_c)/2$, $\beta = (w_a+w_c-w_b)/2$,
     $\gamma = (w_b+w_c-w_a)/2$ and $\Delta W \to \Delta W + 1$.
   - Applied iteratively, this resolves 3-loop 3-point periods ($I^{(4)}_{43},
     I^{(4)}_{86} \mapsto 1/d$ at $\Delta W = 1$) and chained 2+2-loop periods
     ($I^{(4)}_{102} \mapsto 1/v$ at $\Delta W = 2$).

## Extension 2: Degree-$\ge 5$ Vertex Cutting & 6D Embedding-Space Solver

### Mechanism 1: Direct & Deferred 7-Point Gram Identity Solver (`V2` Algebra)

When cutting a vertex $v$ of degree $\ge 5$ on 4 propagators $\{p_1, p_2, p_3, p_4\}$,
leftover homogeneous ratios $x_{v q_1}^2 / x_{v q_2}^2$ are deferred and resolved
to a fixed point by `ResolveDeferredGram` via 7-point Gram determinants
$\det G_7 = 0$ (`ResolveSingleDeferredGram`) and coupled pair duality
`TwoBoxRootDuality` (`ResolvePairDeferredGram`).

### Mechanism 2: Exact 6D Embedding-Space Chart Engine (`LeadingSingularities6D`)

Using the canonical 6D embedding-space frame $X_1=(1,0,0,0,0,0)$,
$X_2=(1,z\bar{z},z,\bar{z},0,0)$, $X_3=(1,1,1,1,0,0)$, $X_4=(0,1,0,0,0,0)$,
the exact choice-invariant projective cut measure `ProjectiveCutMeasure6D`,
exact $S_4$ loop automorphism pruning (`DedupByLoopAuts6D`), and adaptive
higher-pole residue extraction (`IteratedResidues6D`, automatic `MaxWeightDrop -> 4`
retry when $\Delta W \le 2$ is empty), `LeadingSingularities6D` covers all 11
four-loop internal topologies (including all 12 $K_4$ graphs and all 59
all-degree-$\ge 5$ graphs) via **13 patterns**:

- **Pattern 1**: All 4 vertices on 3-pin curves `Curve3Pin6D` (sub-budgeted so
  elliptic detectors are never starved).
- **Pattern 2 / 2b / 2c / 2d**:
  - `2`: Bipartite 2 `Curve3Pin6D` + 2 `BoxRoots6D`.
  - `2b`: Cascade diamond (2 `Curve3Pin6D` + 2 sequential `BoxRoots6D`).
  - `2c`: `NullEdgeS2P` — 2 `Surface2Pin6D` linked by a cut internal edge with
    boost gauge $b_D = 1$, reducing to a 2-variable chart with two automatic
    perfect-square `BoxRoots6D` (resolves $I^{(4)}_{170}, I^{(4)}_{337},
    I^{(4)}_{383}, I^{(4)}_{386}$ in $< 0.3\,\text{s}$).
  - `2d`: Degenerate matching-box-pair projective $\mathbb{P}^3$ quadric
    integral $\int_{\mathbb{P}^3} \omega_3 (v^T C v)/(v^T H v)^3 \mapsto
    \operatorname{Tr}(C H^{-1})/\sqrt{\det H}$ (resolves $I^{(4)}_{215}
    \mapsto 1/(d u)$ at $\Delta W = 1$).
- **Pattern 3 / 3b / 3c / 3d / 3e**:
  - `3` & `3d`: Bipartite 1 `Curve3Pin6D` + 1 `Surface2Pin6D` + 2 `BoxRoots6D`
    (both residue orders `{aC, bC}` and `{bC, aC}` evaluated in `Pattern 3`).
  - `3b`: 3 `Curve3Pin6D` + 1 `BoxRoots6D` (e.g. $I^{(4)}_{191}, I^{(4)}_{288}$).
  - `3c`: 2 `Curve3Pin6D` + 1 `Surface2Pin6D` (iterating over all internal cut
    edges `vCut` and all 4 `Curve3Pin6D` skip choices via the universal cache
    `Surface2CutC3Cached`) + 1 `BoxRoots6D` — recovers both algebraic $I_{33}$
    cuts and all rational prefactors on Paw/cut-surface topologies ($I^{(4)}_{146},
    I^{(4)}_{240}, I^{(4)}_{247}, I^{(4)}_{352}$).
  - `3e`: General null-line chain (`Curve3Pin6D` $\to$ `Curve3PinGeneral6D`
    $\to$ `Curve3PinGeneral6D` $\to$ `BoxRoots6D`) with `int3` edge subsetting
    to avoid $K_4$ mutually-null collapse (resolves $I^{(4)}_{184}, I^{(4)}_{362},
    I^{(4)}_{397}$).
- **Pattern 4, Pattern 4r & Pattern 6c (Verified Elliptic, Hyperelliptic & 3-Var Rational Detectors)**:
  - `4`: Fast 2-point numeric-screened $I_{26}$ / general elliptic quartic and
    hyperelliptic ($\deg \ge 5$) detector + non-bipartite algebraic curve detector.
  - `4r`: Bipartite 2 `Surface2Pin6D` + 2 rational `BoxRoots6D` 3-variable
    $\Delta W = 0$ residue pass (disjoint external pin-pair choices prioritized
    first), recovering missing Gram-squared prefactors such as $-(u-1)/d^2$ on
    $I^{(4)}_{257}$ in $\sim 0.04\,\text{s}$.
  - `6c`: Fast 2-point numeric-screened matching-box-pair $I_{29}$ elliptic
    detector with numerator-cancellation guards (`hasABNum`, `hasCDNum` so
    non-elliptic cancellations like $I^{(4)}_{154}, I^{(4)}_{156}, I^{(4)}_{253}$
    never produce false $I_{29}$ tags).
  - Every detected quartic is classified at two exact rational test points by
    `ClassifyEllipticJ` into the exact $S_3$-orbits of $I_{26}$
    ($j_Q(\rho) = -(1 - 16\rho + 16\rho^2)^3 / (27\rho^4(16\rho - 1))$,
    $\rho \in \{u/v^2, v/u^2, u v\}$), $I_{29}$
    ($j_Q(\lambda) = 256(1 - \lambda + \lambda^2)^3 / (27\lambda^2(1-\lambda)^2)$,
    $\lambda \in \{u, v, v/u\}$), or `"NEW_ELLIPTIC"`.
- **Pattern 5**: Star $K_{1,3}$ solver using cached `Fold3Pin16DMeasure` and
  `BoxRootsFold1` (arbitrary external pin $e \in \{1..4\}$) + 3 `BoxRoots6D`
  leaves with `EvalRatModSqrt` and exact 4-point $z \leftrightarrow \bar{z}$
  parity closure (resolves $I^{(4)}_{34}, I^{(4)}_{52}, I^{(4)}_{124},
  I^{(4)}_{148}$ and unlocks algebraic LS on 14 star-containing topologies).
- **Pattern 6a, 6b & 6d**:
  - `6a` & `6b`: Matching-box-pair rational/algebraic solvers (2 `Curve3Pin6D`
    and `Surface2Pin6D` + `EvalRatModSqrt`, resolving $I^{(4)}_{63},
    I^{(4)}_{154}, I^{(4)}_{156}, I^{(4)}_{213}, I^{(4)}_{405}$). Rational
    perfect-square branches ($q_0 \in \mathbb{Q}$) bypass `Sqrt[q0] -> sqS`
    substitution, and equal-root (`fSame`) squared propagators are restricted to
    $\Delta W = 0$ to eliminate chart-dependent derivative-residue artifacts.
  - `6d` (`CoupledBoxPair6D`): Exact 6D solver for adjacent degree-4 box pairs
    $(v_1, v_2)$ sharing an internal neighbor $v_C$ (using the full 4$\times$4
    Gram matrix including non-null diagonals $P\cdot P \ne 0$ and verified
    boost-invariant gauge $t_R \to 1$), recovering missing weight-8 leading
    singularities such as $(1 - u - 2v - uv + v^2)/(d(v-1)^3)$ on $I^{(4)}_{184}$.

### Audit Hardening Highlights (v3.1)

- **Exact Midpoint-Linearity Theorem in `ResolveCondition`**: Homogeneous
  quadratics $a y^2 + b y w + c w^2$ with external discriminant $\Delta$ permit
  midpoint substitution $2ay+bw=0$ if and only if the remaining uncut
  denominator depends at most on $w$ and the numerator has degree $\le 1$ in $y$.
  Preserves all genuine $1/d^2$ cuts ($I_{66}, I_{336}, I_{113}, I_{173}, I_{212}, I_{34}$)
  while completely eliminating spurious $1/(d^2(1\pm u\pm v))$ midpoint poles
  ($I_{232}, I_{254}, I_{262}, I_{311}$).
- **Clean Active-Vertex `Gram7` & Singular-Rule Hygiene**:
  `ResolveSingleDeferredGram` builds 7-point Gram sets from `activePts` first
  (avoiding Step-1 vertex contamination; $\sim 10\times$ speedup on 4-loop
  `Gram7(MidCut)`), `ComposeCutRules` drops singular $1/0$ rules rather than
  keeping stale denominators, and `Complete -> True` runs `Gram7(MidCut)` with
  `DerivativeResidues -> False`, external-pin tie-broken loop permutations, and
  a dedicated `HasCase1WD` flag into 6D so mixed-weight integrals retain both
  `w0` and `wd` (unlocking genuine weight-8 prefactors on $I_{191}, I_{230},
  I_{265}, I_{283}, I_{288}, I_{292}, I_{302}, I_{352}, I_{354}$).
- **Generalized `Gen-2c` & Exhaustive Subsetting**: `Pattern 2c` iterates over
  all valid internal-pin subsets `Subsets[iAAll]` / `Subsets[iBAll]` with exact
  boost-fixed Jacobian `jD0 /. sol /. bD -> 1` (recovering all 16 `w0` terms on
  $I_{259}$ with 0 spurious terms), and `Pattern 2b/3b/3c/3e/5` remove fixed
  `UpTo[k]` truncations and add full variable orderings in `Exhaustive6D` mode.
- **Canonical Algebraic `ZZToUVD`**: Pre-reduces symmetric products of
  $\sqrt{z}, \sqrt{\bar{z}}, \sqrt{z-1}, \sqrt{\bar{z}-1}$ and clears negative
  exponents from radicands (`Sqrt[1/v]` $\to$ `1/Sqrt[v]`), eliminating
  duplicate algebraic entries and nested `Sqrt[1 \pm d + u - v]` blow-ups.

All $(z, \bar{z})$ residues are closed under the exact 4-point external graph
symmetry group (`ExternalSymmetries6D`, `CloseUnderExtSymsZZ` with Möbius
conformal Jacobian factors), reduced modulo $d^2 = 1-2u+u^2-2v-2uv+v^2$
(`ReduceModD2`, `ZZToUVD`), canonicalized for radicand sign (`NormalizePrefactorSign`),
converted to a $\mathbb{Q}$-independent basis (`PrefactorBasis`), and returned
alongside classic `V2[x[1,3]]*V2[x[2,4]]` format (`ZZToV2Format`).

## Stability, Memory Hygiene & Options

- **Bounded Universal 6D Geometry Cache (`$LSGeoCache`)**: Caches the finite
  universal 4-point 6D geometry tables (`BoxRootsC3C3`, `BoxRootsS2Only`,
  `BoxRootsS2C3`, `BoxRootsFold1`, `Fold3Pin16DMeasure`, `QuarticSymCached`,
  `Surface2CutC3Cached`) capped at 1,000 entries (~3 MB across the entire 412
  four-loop basis; peak kernel RAM `196–281 MB`). Use `LSCacheStats[]` to
  inspect and `ClearLSCaches[]` to reset.
- **Zero Symbol Leaks & Zero Unevaluated `Factor` Leaks**: All symbolic chart
  and series dummy variables use fixed inert package symbols (`$lsSurfA`,
  `$lsSurfAD`, `$lsTR`, `$lsTau`, `$lsTInv`, `$lsS`, `$lsY1..$lsY4`,
  `$lsTV1..$lsTV6`) rather than `Unique[...]` or leaky `Module` variables;
  `RationalizeSqrtExpr`, `CanonicalizeLS`, and `Res1Fast6D` strictly reject
  unevaluated `Factor`/`Together` heads produced by degenerate `1/0` poles.
- **Options & Edge-Case Safety**: `"TimeLimit" -> Automatic` (or numeric
  seconds) is supported uniformly across `LeadingSingularities`,
  `LeadingSingularitiesExtended`, and `LeadingSingularityAssist` alongside
  `"Case1TimeLimit"`, `"TimeBudget6D"`, `"SubstepTimeLimit"`, `"Degree5Mode"`
  (`Automatic` runs fast Case-1 + bounded `Gram7(MidCut)` complement when
  unsolved degree-5 vertices appear mid-cut + `"Chart6D"` for 4-point 3-loop &
  4-loop integrals, and `"Gram7"` for $>4$-point), `"Exhaustive6D"`, and
  `"Complete" -> True` (maximum-recall mode combining fast Case-1, bounded
  `Gram7(MidCut)`, `TryAllOrders -> True`, and `Exhaustive6D -> True` —
  designed for wider cut coverage, with time-limited stages that can return different subsets on repeat runs). Malformed, non-monomial, zero, or
  under-degree inputs return `$Failed` / `Status -> "Failed"` with zero messages.

## Verified 3-Loop & 4-Loop Coverage (`threeloopint.m`, `fourloopint.m`)

Fresh end-to-end verification of the audited v3.1 module across all **15**
3-loop integrals (`threeloopint.m`, default mode, total `2.45 s`, `I3_15`
recovers all 7 `w0` prefactors), all **412** conformal 4-loop integrals
(`fourloopint.m`, default `LeadingSingularityAssist[integrand]`, 6 balanced
workers, wall `273.7 s`, total CPU `1466.4 s`, median `0.79 s`, mean `3.56 s`,
p90 `11.65 s`, p95 `13.47 s`, max `19.52 s`, peak worker RAM `189–217 MB`),
all **50** banked nonplanar solutions, **31** planar correlator roster
integrals, and **147** legacy `cut_catalogue.json` entries:

| Scope | Resolved / Recall | Empty / Fails | Leaks | Verified Elliptic | New Elliptic / Hyperelliptic |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **All `threeloopint.m` (15, Default)** | **15 / 15 (100%)** | 0 / 0 | 0 | 0 | 0 / 0 |
| **All `fourloopint.m` (412, Default)** | **412 / 412 (100%)** | 0 / 0 | 0 | 63 (`54` $I_{26}$, `5` $I_{29}$, `4` $I_{26}+I_{29}$) | 0 / 0 |
| **Banked nonplanar solutions (50, Default & Complete)** | **50 / 50 (100%)** | 0 / 0 | 0 | 100% family match | 0 / 0 |
| **Strict pure-rational banked zero-spurious (38)** | **38 / 38 (100%)** | 0 extra `w0` | 0 | — | — |
| **All 122 nonplanar (Complete, 72 remaining)** | **122 / 122 (100%)** | 0 / 0 | 0 | 25 rem. (`19` $I_{26}$, `4` $I_{29}$, `2` $I_{26}+I_{29}$) | 0 / 0 |
| **Planar correlator roster (31, Complete)** | **31 / 31 (100%)** | 0 / 0 | 0 | `u * I260`: 5/5 direct torus LS | 0 / 0 |
| **Legacy `cut_catalogue.json` (147, Default)** | **145 / 147** (2 legacy bugs fixed: $I_{50}, I_{262}$) | 0 / 0 | 0 | — | — |

Breakdown of all 412 integrals (Default mode): 117 pure $\Delta W = 0$ rational,
132 mixed $\Delta W = 0$ + $\Delta W \ge 1$ rational, 70 pure higher-pole
($\Delta W \ge 1$), 30 non-elliptic algebraic (43 total with algebraic LS), and
63 verified elliptic (all belonging strictly to the $I_{26}$ and $I_{29}$
elliptic curve families; zero unresolved multi-loop cuts, zero bad tokens,
zero load warnings, zero package symbol leaks, and zero non-standard `w0`
denominators across all 412 integrals).

## Warning Colour Classification & `LeadingSingularityAssist` Keys

Preserved identically from the original package:
- **Red** `{1,0,0}`: Error; **Magenta** `{1,0,1}`: Serious; **Pink** `{1,0.5,0.5}`: Mild;
  **Orange/Blue/Cyan/Green**: Info.
- `LeadingSingularityAssist` preserves all 15 original keys (`Status`,
  `NumLeadingSingularities`, `LeadingSingularities`, `Summary`, `LoopVariables`,
  `SolvingOrder`, `Milestones`, `HasHigherPole`, `HigherPoleUncancelled`,
  `HigherPoleRecords`, `HasPossibleElliptic`, `EllipticCutInfo`, `Warnings`,
  `Info`, `FullLog`) and adds structured extended keys:
  `LeadingSingularitiesByWeightDrop`, `PrefactorsByWeightDrop`,
  `WeightDropPrefactors`, `MaxWeightDrop`, `HasWeightDrop`, `Degree5CutUsed`,
  `Degree5Method`, `HigherPoleMotifs`, `AlgebraicLeadingSingularities`,
  `AlgebraicCurves`, `EllipticChannels`, `EllipticFamilies`, `HasVerifiedElliptic`,
  `HyperellipticChannels`, `UnresolvedMultiloopCut`, and `Timing`.
