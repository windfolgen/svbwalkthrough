# Leading Singularity Package (Extended Edition)

A Mathematica package for computing the **leading singularities** of planar and
nonplanar multi-loop conformal integrands via the method of maximal cuts,
extended with:

1. **Derivative-Residue Leading Singularities** ($\Delta W \ge 1$ weight-drop
   prefactors from uncancelled higher poles, via covariant $\mathbb{CP}^3 + Q_5 = 0$
   residues, exact 5-point conformal inversion, and hidden 2-loop Motif A /
   Motif B double-pole subgraphs).
2. **Degree-$\ge 5$ Vertex Cutting** ([arXiv:2607.11645](https://arxiv.org/abs/2607.11645),
   Sec. 2.1.2):
   - **Direct & Deferred 7-Point Gram Identity Solver** ($\det G_7 = 0$ and
     2-box-root duality directly in the `V2[x[a,b]]` algebra), solving both
     3-loop all-degree-5 topologies (e.g. $I^{(3)}_{15}$) and mid-calculation
     unsolved-ratio branches (e.g. $I^{(4)}_{240}$);
   - **Exact 6D Embedding-Space Chart Solver** (`LeadingSingularities6D`) for
     all-degree-$\ge 5$ four-loop topologies, extracting rational leading
     singularities, algebraic $\sqrt{Q_2}$ leading singularities, and distinct
     elliptic quartic channels with $j$-invariants.
3. **Efficiency & Reliability Upgrades**: canonical branch deduplication across
   loop steps, duplicate square-root merging ($\lambda^2 \to P$), removal of
   sibling-aborting `Throw[{}]`, general polynomial numerator support,
   memoized 6D chart primitives, `"Quiet" -> True` fast mode, and per-substep
   timeouts.

> **This package assists leading singularity analysis and preserves full
> backwards compatibility** with the original `LeadingSingularities` and
> `LeadingSingularityAssist` interfaces, diagnostic colour severities
> (**Red** Error, **Magenta** Serious, **Pink** Mild), and `summary_3L.wl` /
> `summary_4L.wl` report scripts.

## Entry points

### 1. `LeadingSingularities[integrand, opts]` — human-facing & backwards-compatible

Prints a coloured diagnostic trace (unless `"Quiet" -> True` or
`"outputlevel" -> 0`) and returns the **list of weight-preserving ($\Delta W = 0$)
leading singularities** in `V2[x[1,3]] * V2[x[2,4]]` format. Pass
`"ReturnByWeightDrop" -> True` (or `"outputlevel" -> 3`) to return the full
structured `Association` across all weight drops $\Delta W \ge 0$.

```mathematica
Get["LeadingSingularity.wl"];
ints3 = Get["threeloopint.m"];
ints4 = Get["fourloopint.m"];

(* Classic DeltaW = 0 list (now also solves all-degree >= 5 like I3_15 & I4_257) *)
LeadingSingularities[ints3[[15]]]

(* Silent fast mode for batch runs *)
LeadingSingularities[ints4[[264]], "Quiet" -> True]
```

### 2. `LeadingSingularitiesExtended[integrand, opts]` — structured $\Delta W \ge 0$ output

Convenience wrapper for `LeadingSingularities[integrand, "ReturnByWeightDrop" -> True, opts]`.
Returns an `Association` containing:
- `"Weight0"` — classic $\Delta W = 0$ list (in `V2` format)
- `"ByWeightDrop"` — `<|0 -> {...}, 1 -> {...}, ...|>` in `V2` format
- `"PrefactorsByWeightDrop"` — normalized conformal prefactors $\Phi(u, v, d)$ by $\Delta W$
- `"WeightDropLeadingSingularities"` — all $\Delta W \ge 1$ entries
- `"Degree5CutUsed"`, `"Degree5Method"` — `"None"` / `"Gram7"` / `"Gram7(MidCut)"` / `"Chart6D"`
- `"HigherPoleMotifs"` — detected 2-loop Motif A / Motif B subgraphs
- `"AlgebraicLeadingSingularities"` — any $\sqrt{Q_2}$ algebraic leading singularities
- `"EllipticChannels"` — distinct elliptic quartic curves with test-point $j$-invariants
- `"Timing"` — wall-clock runtime in seconds

```mathematica
res = LeadingSingularitiesExtended[ints4[[264]], "Quiet" -> True];
res["PrefactorsByWeightDrop"]
(* <|0 -> {1/d, v/(d*(-1 + u + v))}, 1 -> {1/d, 1/v, (-1 + u + v)/(d*v), (1 - u + v)/(d*v)}|> *)
```

### 3. `LeadingSingularityAssist[integrand, opts]` — AI & automation wrapper

Captures the diagnostic trace and structured extended outputs in a **single pass**.
Preserves all 15 original keys (`"Status"`, `"NumLeadingSingularities"`,
`"LeadingSingularities"`, `"Summary"`, `"LoopVariables"`, `"SolvingOrder"`,
`"Milestones"`, `"HasHigherPole"`, `"HigherPoleUncancelled"`,
`"HigherPoleRecords"`, `"HasPossibleElliptic"`, `"EllipticCutInfo"`,
`"Warnings"`, `"Info"`, `"FullLog"`) and adds:

| new key | meaning |
|---|---|
| `"LeadingSingularitiesByWeightDrop"` | `<|DeltaW -> {raw V2 LS...}|>` |
| `"PrefactorsByWeightDrop"` | `<|DeltaW -> {normalized Phi(u,v,d)...}|>` |
| `"WeightDropPrefactors"` | subset of `"PrefactorsByWeightDrop"` with $\Delta W \ge 1$ |
| `"MaxWeightDrop"` | maximum weight drop found (`0` for pure integrals) |
| `"HasWeightDrop"` | `True` if any $\Delta W \ge 1$ prefactor was extracted |
| `"Degree5CutUsed"` / `"Degree5Method"` | whether degree-5 Gram7 / 6D chart cutting was used |
| `"HigherPoleMotifs"` | list of detected Motif A / Motif B 2-loop double-pole subgraphs |
| `"AlgebraicLeadingSingularities"` | algebraic $\sqrt{Q_2}$ leading singularities |
| `"EllipticChannels"` | distinct elliptic quartic channels (degree $\ge 3$) with $j$-invariants |
| `"Timing"` | wall-clock seconds |

## Options

| option | default | meaning |
|---|---|---|
| `deBug` | `False` | extra internal diagnostics |
| `"outputlevel"` | `2` | `0` = silent $\Delta W=0$ list, `1` = Step-1 cutlist, `2` = $\Delta W=0$ list, `3` = full extended Association |
| `"external"` | `{1, 2, 3, 4}` | external vertex labels |
| `"order"` | `0` | loop-ordering preference (`0` = default, `1` = reversed) |
| `"DerivativeResidues"` | `True` | extract $\Delta W \ge 1$ prefactors from uncancelled higher poles |
| `"IncludeMotifs"` | `True` | seed hidden 2-loop Motif A / Motif B double-pole subgraphs |
| `"MaxWeightDrop"` | `2` | maximum weight drop $\Delta W$ tracked |
| `"Degree5Gram"` | `True` | enable degree-$\ge 5$ vertex cutting (Gram7 + 6D chart + mid-cut ratios) |
| `"Degree5Mode"` | `Automatic` | `Automatic` (Gram7 for $\le 3$ loops, Chart6D for 4 loops), `"Gram7"`, `"Chart6D"`, or `"Both"` |
| `"DeduplicateBranches"` | `True` | canonical deduplication of identical intermediate branches |
| `"TryAllOrders"` | `Automatic` | automatically retry alternate `"order"` when default returns `{}` |
| `"ReturnByWeightDrop"` | `False` | if `True`, `LeadingSingularities` returns the extended Association |
| `"SubstepTimeLimit"` | `3` | per-substep `TimeConstrained` limit (seconds) for Gram7 / 6D chart ops |
| `"Quiet"` | `False` | suppress `Print` trace for fast batch execution |

## Utility functions

- `ToUVD[expr]` — converts raw `V2`-format LS into conformal $\Phi(u,v,d) = x_{13}^2 x_{24}^2\,\mathrm{LS}$ with $d = \sqrt{(1-u-v)^2 - 4uv}$.
- `ToZZ[expr]` — converts `V2` or $(u,v,d)$ expressions into $(z, \bar z)$ (`z, zz`).
- `ZZToUVD[expr]` / `ZZToV2Format[expr]` — converts 6D-chart $(z, \bar z)$ residues back to $(u, v, d)$ or `V2` format.
- `PrefactorBasis[list]` — extracts a $\mathbb{Q}$-linearly independent basis of rational prefactors.
- `LeadingSingularities6D[integrand, opts]` — direct access to the 6D embedding-space chart solver.

## Files

| file | purpose |
|---|---|
| `LeadingSingularity.wl` | the extended package (algebra + core + derivative-residue + degree-5 Gram7/6D + Assist wrapper) |
| `threeloopint.m` | 3-loop integrand basis (15 integrands) |
| `fourloopint.m` | 4-loop integrand basis (412 integrands) |
| `summary_3L.wl` / `summary_4L.wl` | generate JHEP-formatted LaTeX/PDF reports |
| `leadingsingularity.md` | detailed algorithm & architecture documentation |
