# SVB Walkthrough — Bootstrap Feynman Integrals

This project implements a **bootstrap method for computing multi-loop Feynman integrals** via leading singularities. Given an integrand, a leading singularity, and an ansatz of transcendental functions, the pipeline computes the exact coefficients via series expansion, boundary conditions, and linear solving.

See [summary.md](summary.md) for the full technical overview and [init.md](init.md) for how to start working in this workspace.

---

## Citation

All citations of any code, packages (`leadingsingularity/`, bootstrap workflow modules), datasets, ancillary files, or analytic integral results in this repository should refer to **[arXiv:2607.11645](https://arxiv.org/abs/2607.11645)**:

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

*(Machine-readable citation metadata is also provided in [`CITATION.cff`](CITATION.cff).)*

---

## Four-Loop Nonplanar Correlator Integrals (`269 / 269`) & Full Basis Coverage (`298 / 412` Finite)

Release **`v3.0.0`** releases the complete analytic results for **all 269 / 269 distinct four-loop conformal basis integrals** appearing in the finite nonplanar $\mathcal{N}=4$ SYM four-point correlator (`17` $f$-graphs, `331` diagram orbits), together with `3` auxiliary planar bootstrap integrals (`I137, I143, I158`) and canonical external-leg chart corrections for `I173`, `I176`, and `I181` in `anc/fourloopPlanar32.{m,txt}`. Across the full 412-element master basis [`anc/4Loop_int_basis.m`](anc/4Loop_int_basis.m), this repository now provides **298 / 412 finite analytic integrals** (**314 / 412** including 16 $\epsilon$-regulated direct hyperlogarithms).

- **Standalone nonplanar technical report:** [nonplanar-four-loop-bootstrap.pdf](docs/nonplanar-four-loop-bootstrap.pdf) ([TeX sources](docs/nonplanar_four_loop_bootstrap/))
- **Nonplanar four-loop integral bank (`122 + 3 = 125`):** [research/nonplanar_correlator/build/full_solutions/README.md](research/nonplanar_correlator/build/full_solutions/README.md) · [Machine-readable catalogue](research/nonplanar_correlator/build/full_solutions/catalogue.json) · [Bank verifier & portable Maple exporter](research/nonplanar_correlator/bootstrap/frontier/standalone27/bank_review/README.md)
- **Independent 27-integral verification bank (Gemini neon):** [independent_bank_27/README.md](research/nonplanar_correlator/build/independent_bank_27/README.md) · [SHA-256 manifest](research/nonplanar_correlator/build/independent_bank_27/independent_bank_27_sha256_manifest.json) · [27/27 post-hoc comparison](research/nonplanar_correlator/build/independent_bank_27/posthoc_27_comparison_vs_banked.json)
- **Earlier local Gram / factorized reductions (`I329, I345, I347, I357`):** [local_gram_4/README.md](research/nonplanar_correlator/build/local_gram_4/README.md)

### Nonplanar four-loop correlator basis partition (`269 / 269`, zero open)

| Route | Basis integrals | Status | Where the analytic files live |
|---|---:|---|---|
| Planar correlator overlap | 31 | 31 / 31 | [`anc/fourloopPlanar32.m`](anc/fourloopPlanar32.m) (32 planar rows; $I_{49}$ appears twice) |
| Direct `HyperlogProcedures` | 104 | 104 / 104 | [`anc/4Loop_integral_results_by_hyperlog.m`](anc/4Loop_integral_results_by_hyperlog.m) |
| Earlier locally bootstrapped / Gram-reduced | 12 | 12 / 12 | $I_{26}, I_{29}, I_{110}, I_{112}, I_{113}, I_{117}, I_{120}, I_{142}$ in [`anc/`](anc/README.md); $I_{329}, I_{345}, I_{347}, I_{357}$ in [`local_gram_4/`](research/nonplanar_correlator/build/local_gram_4/README.md) |
| Nonplanar bootstrap survey | 122 | 122 / 122 | [`full_solutions/`](research/nonplanar_correlator/build/full_solutions/README.md) (`122` survey + `3` auxiliary planar $I_{137}, I_{143}, I_{158}$ = `125` summaries) |
| **Total distinct nonplanar correlator basis** | **269** | **269 / 269** | **100% closed (0 open)** |

*(Combined with the remaining 26 direct finite `HyperlogProcedures` basis integrals outside the nonplanar correlator and the 3 auxiliary planar solutions `I137, I143, I158`, the repository covers **298 / 412** finite basis integrals and **314 / 412** analytic basis integrals including the 16 $\epsilon$-regulated entries.)*

### Structure of the 122-integral nonplanar bootstrap corpus (plus `I137, I143, I158`)

| Functional family | Count | Highlights |
|---|---:|---|
| Pure weight-8 rational svMPLs | 29 | All lie in the universal `2g` space |
| Mixed-weight rational svMPLs | 32 | Includes $I_{156}$ (7 sectors), $I_{231}$, $I_{353}$, and the weight-5 heptet |
| Two-loop tensor factorization | 1 | $I_{269}$ |
| Algebraic one-folds ($I_{33}, I_{34}$) & algebraic splits | 28 | Includes $I_{148}$ (1 pure $W=8$ sector), $I_{191}$, $I_{258}$, $I_{261}$, $I_{288}$, $I_{306}$, $I_{312}$ |
| Pure-elliptic subtractions | 24 | 20 $I_{26}$-family + 4 $I_{29}$-family ($I_{213}, I_{170}, I_{63}, I_{286}$) |
| Mixed elliptic + algebraic hybrids & capstone | 8 | 7 $I_{26}/I_{29}+I_{33}$ hybrids + full-$S_3$ capstone $I_{361}$ (16 pure $W=8$ sectors) |
| **Nonplanar survey total** (+ 3 aux `I137, I143, I158`) | **122** (+3) | **125** summaries, **126** `.mpl` files, **122** `.json.gz` grade archives |

Key structural results established across the complete `122 / 122` corpus:

- **Universal `2g` Theorem (`122 / 122`, zero exceptions):** Every rational integral and subtraction remainder satisfies $\operatorname{rd}_{\{5,6,7\}} \le 2$ and $\operatorname{rd}_4 \le 4$ across all weights and transcendental grades. The sharper `OP5` restriction holds identically at $\zeta_3$ and $\zeta_7$ (`122 / 122`) and saturates to full `2g` exclusively at $\zeta_5$ ($I_{234}, I_{359}, I_{361}$) and $\zeta_3^2$ ($I_{361}$).
- **No new elliptic primitives:** All 24 pure-elliptic graphs, 7 mixed elliptic+algebraic hybrids, and the full-$S_3$ capstone $I_{361}$ reduce completely to the two previously known elliptic primitives $I_{26}$ and $I_{29}$ (plus the algebraic one-fold $I_{33}$), either via radial-kernel primitives (`K145SV`, `N58SV`) or via closed-form pole-free first-order differential operators ($\tilde{E}_{145}[I_{26}]$, $E_{302}[I_{26}^{(S)}]$, $\tilde{E}_{170}[I_{29}]$, $E_{63}[I_{29}]$).

### Canonical external-leg chart corrections for `I173`, `I176`, and `I181`

Exhaustive $S_4(\text{ext}) \times S_4(\text{int})$ ($576$-permutation) routing against [`anc/4Loop_int_basis.m`](anc/4Loop_int_basis.m) (caught during internal physics consistency checks and verified across all 39 planar+auxiliary integrals) proved that three legacy manuscript-notebook files in `anc/` (`fourloopI173.{m,txt}`, `fourloopI176.{m,txt}`, `fourloopI181.{m,txt}`, taken from `anc/integral_basis&partial_results.nb`) are expressed in non-canonical external-leg charts $F_i(z,\bar z)$, while `I117`, `I120`, and all other 36 / 39 planar+auxiliary integrals evaluate in the canonical `4Loop_int_basis.m` chart:

| Basis graph | Canonical `4Loop_int_basis.m` expression | Chart | Unconverted at $(0.25, 0.6)$ | Corrected at $(0.25, 0.6)$ | Independent Trillo MC at $(0.25, 0.6)$ |
|---|---|---|---:|---:|---:|
| $I_{173}$ | $F_{173}(1-z, 1-\bar z)$ | $W$ | 188.7463 | **182.2353** | $182.1312 \pm 0.1421$ ($+0.73\sigma$) |
| $I_{176}$ | $F_{176}(1/z, 1/\bar z) / u$ | $C$ | 147.2831 | **114.7610** | $114.6837 \pm 0.1322$ ($+0.58\sigma$) |
| $I_{181}$ | $F_{181}(1-z, 1-\bar z)$ | $W$ ($\equiv SC$) | 126.3603 | **180.8971** | $180.3287 \pm 0.2018$ ($+2.82\sigma$) |

Independent canonical Trillo checks at $(0.3, 0.4)$ and $(0.6, 0.3)$ confirm all three conversions ($I_{173}$: `211.9577` vs `212.3765 ± 0.2991` [$-1.40\sigma$] and `171.0500` vs `171.2219 ± 0.2427` [$-0.71\sigma$]; $I_{176}$: `138.7536` vs `139.0880 ± 0.3518` [$-0.95\sigma$] and `145.9161` vs `146.8862 ± 0.6387` [$-1.52\sigma$]; $I_{181}$: `177.0882` vs `176.7688 ± 0.3225` [$+0.99\sigma$] and `122.1988` vs `122.0362 ± 0.1929` [$+0.84\sigma$]). In `v3.0.0`, [`anc/fourloopPlanar32.m`](anc/fourloopPlanar32.m) and [`anc/fourloopPlanar32.txt`](anc/fourloopPlanar32.txt) apply these three canonical chart conversions automatically alongside `I212` (verified by [`tests/bootstrap/planar_anc.wls`](tests/bootstrap/planar_anc.wls)), while the standalone legacy files `anc/fourloopI{173,176,181}.{m,txt}` remain verbatim for manuscript compatibility.

---

## Independent Double-Check by GPT-6.3 and Gemini neon

All newly released four-loop analytic integrals were **independently double-checked by two separate AI-assisted research systems — GPT-6.3 and Gemini neon** — combining whole-bank exact algebraic auditing, a strictly quarantined `27 / 27` independent bootstrap of the final frontier integrals, desingularized one-fold quadrature analysis, and end-to-end verification of all `412` integral definitions and external-leg conventions.

### 1. Bank-Wide Algebraic & Numerical Audit (`125` summaries / `122` grade archives — GPT-6.3)

- Replayed all **3,113** triangular differential systems across **121** grade archives over $\mathbb{Q}$, checking **7,301,066** native word coefficients, **8,855,340** nontrivial adjacent wedge groups, **266,836** projected svMPL terms across **840** graded Maple numerator groups, and all **381** file SHA-256 hashes (`0` errors; `125 / 125` Maple load checks passed).
- Replayed all **251** stored Euclidean benchmark rows (max scaled formula difference `2.11 × 10⁻⁷` on $I_{34}$ from quadrature refinement; `< 2.1 × 10⁻¹⁰` on all other 124 integrals).
- Re-ran fresh 400,000-sample Trillo Monte Carlo integrations on all **6** stored rows with $|\Delta| \ge 3\sigma$ (`I137, I146, I269 [2 pts], I285 [2 pts]`) plus two flagged cases (`I346, I361`), resolving every single outlier to $|\Delta| \le 2.08\sigma$ (**`0 / 251`** outliers $> 3\sigma$ overall; max $2.98\sigma$).

### 2. Strictly Quarantined `27 / 27` Independent Frontier Bootstrap (GPT-6.3 vs. Gemini neon — `0` Discrepancies)

Starting from the shared 95-integral pre-Dec-27 baseline (`2026-12-27T04:28:00Z`), both systems independently bootstrapped all **27** remaining frontier integrals (`I58, I63, I145, I148, I156, I170, I191, I229, I234, I238, I253, I254, I258, I286, I288, I292, I294, I297, I302, I308, I324, I337, I343, I344, I346, I359, I361`):

- **GPT-6.3** (`20h 23m 39s`, [`full_solutions/`](research/nonplanar_correlator/build/full_solutions/README.md)): introduced radial-kernel primitives `K145SV` ($I_{145}$) and `N58SV` ($I_{58}$, with $161\zeta(7)/4$ boundary constant) and monomial-alphabet $\zeta_3^2$ lifting.
- **Gemini neon** (`41h 29m 17s`, [`independent_bank_27/`](research/nonplanar_correlator/build/independent_bank_27/README.md), cryptographically frozen at `2026-12-31T08:45:53Z` across 81 SHA-256-locked files prior to any cross-comparison): operated under mandatory Tier-1 three-challenger adversarial defense (`34` defense logs, `55` rounds, `~165` challenger audits), double cold execution, strictly canonical `(u,v)` charts on all `27 / 27` targets, and zero-cache 240-digit first-principles $\zeta_7$ tables, independently discovering **closed-form pole-free first-order differential operators** ($\tilde{E}_{145}[I_{26}]$, $E_{302}[I_{26}^{(S)}]$, $H_{\text{reg}}$, $G_{\text{reg}}$, $\tilde{E}_{170}[I_{29}]$, $E_{63}[I_{29}]$) requiring **zero** new radial-kernel primitives.
- **Forensic anti-contamination verdict (`CLEAN_NO_CODEX_CODE_OR_KNOWLEDGE_USED`):** Auditing `30` agent transcripts (`17,514` tool calls) and `186` post-Dec-27 scripts confirmed `0` file-content reads, `0` imports, and `0` copied code from GPT-6.3's post-Dec-27 bank or leading-singularity scripts — corroborated mathematically by distinct subtraction/elliptic architectures on `20 / 27` graphs, distinct sector counts on `17 / 27`, and distinct weight spectra on `8 / 27`.

| Cross-verification class | Count | Integrals | Verified agreement (`0` discrepancies) |
|---|---:|---|---|
| **Bit-for-bit exact rational symbol-word equality over $\mathbb{Q}(u,v,d)$ (all 5 grades)** | **12 / 27** | `I148, I156` (7 vs. 9 secs), `I191` (42 vs. 45 secs), `I229, I254, I258` (19 vs. 20 secs), `I288, I324, I343`, `I344, I359, I361` (16 secs, `235,650` words) | **0 mismatched words** across **973,804** (Gemini neon) vs. **976,493** (GPT-6.3) words (**1,950,297** combined); Maple remainder rel. diff `0.00e+00` to `6.0e-16` |
| **Exact $W$-crossing match** | **1 / 27** | `I234` ($\Delta_{234}(u,v) = B_{234}(v,u)$; 4 vs. 5 secs) | Maple rel. diff **`0.00e+00`** at $(0.4, 0.3)$ and **`1.31e-16`** at $(0.3, 0.6)$ (`1,031,289` / `1,051,039` words across these 13 targets) |
| **Distinct differential-operator vs. radial-kernel architectures** | **14 / 27** | `I63, I170, I286` ($I_{29}$); `I58, I145, I238, I292, I294, I302, I337, I346` ($I_{26}$); `I253` (35 vs. 59 secs), `I297, I308` (elliptic + $I_{33}$) | Fresh Maple full-$I_k$ agreement at common Euclidean points (including crossed charts `I297, I302, I337`): `1.2e-15`–`9.3e-10` ($I_{26}$/$I_{29}$), `5.9e-9`–`5.5e-7` ($I_{33}$ hybrids, 100% due to $I_{33}$ quadrature below) |
| **Total frontier cross-check** | **27 / 27** | All 27 remaining frontier targets | **0 discrepancies** (`1,799,211` vs. `1,775,559` total symbol words) |

### 3. Desingularized $s = t^p$ Quadrature Refinement for $I_{33}$ and $I_{34}$ (Gemini neon)

The post-hoc comparison revealed that **100%** of the $10^{-8}$–$9.5 \times 10^{-6}$ full-integral offsets on $I_{33}$- and $I_{34}$-containing graphs (`I361, I343, I359, I253, I324, I308, I297`; `I148, I258`) arose from unsubstituted $s=t$ 22-node Gauss–Legendre (`GL22`) quadrature of `I33_onefold.mpl` and `I34_onefold.mpl` hitting $\log^k(s)$ endpoint singularities as $s\to 0^+$, while every underlying svMPL remainder matched identically over $\mathbb{Q}$. Substituting $s = t^p$ ($p \in \{2, 4, 6\}$, $\mathrm{d}s = p\,t^{p-1}\mathrm{d}t$) eliminates the endpoint bias and yields 14-digit convergence:

- $I_{33}(0.3, 0.4) = \mathbf{80.991898700982}$ ($s=t^2$ GL96, agreeing with $s=t^4, t^6$ and Maple `I33CA/CM` to $10^{-13}$–$10^{-16}$) vs. plain $s=t$ GL22 `80.991907004306` (bias $+1.03\times 10^{-7}$).
- $I_{33}(10/3, 4/3) = \mathbf{15.987281748077}$ vs. plain $s=t$ GL22 `15.987289196065` (bias $+4.66\times 10^{-7}$).

### 4. External-Leg Convention & 412-Basis Integrity Audit (GPT-6.3 & Gemini neon)

- **GPT-6.3** identified the `I173` ($W$), `I176` ($C$ with $1/u$), and `I181` ($W$) external-leg chart mismatches against `anc/4Loop_int_basis.m` via exhaustive vertex-permutation routing and direct Trillo verification.
- **Gemini neon** independently re-verified all **412 / 412** master basis definitions (`anc/4Loop_int_basis.m` $\equiv$ `leadingsingularity/fourloopint.m` $\equiv$ `sources/basis.json`), all **331 / 331** nonplanar correlator orbits, all **39 / 39** planar+auxiliary integrals (evaluating all 6 $S_3$ crossings of `I173, I176, I181` at 3 Euclidean points and proving that `I173, I176, I181` are the **only** non-canonical charts among all 39 planar+auxiliary formulas), all **12 / 12** earlier local reductions (`I26, I29, I110, I112, I113, I117, I120, I142, I329, I345, I347, I357`), and patched [`anc/fourloopPlanar32.m`](anc/fourloopPlanar32.m) and [`anc/fourloopPlanar32.txt`](anc/fourloopPlanar32.txt) accordingly.

---

## Analytic Integral Map & Quick Loading (Maple & Wolfram)

| Dataset | Repository path | Contents |
|---|---|---|
| Master bases, planar 32, $I_{26}, I_{29}$ & direct hyperlogs | [`anc/`](anc/README.md) | `4Loop_int_basis.m` (`412`), `4Loop_integral_results_by_hyperlog.m` (`148` finite + `16` $\epsilon$-reg), `fourloopPlanar32.{m,txt}`, `fourloopPlanarPureBasis.m`, `fourloopI26.*`, `fourloopI29.*`, `sysgram.m` |
| Nonplanar four-loop bank (`122 + 3 = 125`) | [`research/nonplanar_correlator/build/full_solutions/`](research/nonplanar_correlator/build/full_solutions/README.md) | `126` `.mpl` files, `125` `_summary.json`, `122` `_grades.json.gz`, `catalogue.json` + `8` support `.mpl` files in [`bank_review/support/`](research/nonplanar_correlator/bootstrap/frontier/standalone27/bank_review/README.md) |
| Independent 27-integral bank (Gemini neon) | [`research/nonplanar_correlator/build/independent_bank_27/`](research/nonplanar_correlator/build/independent_bank_27/README.md) | `81` SHA-256-frozen files (strictly canonical `(u,v)` on all `27/27`, incl. `I234, I297, I302, I337`), `independent_bank_27_sha256_manifest.json`, `posthoc_27_comparison_vs_banked.json` |
| Earlier local Gram / factorized reductions (`4`) | [`research/nonplanar_correlator/build/local_gram_4/`](research/nonplanar_correlator/build/local_gram_4/README.md) | `I329_I345_I357.{mpl,json}`, `I347_factorized_{maple.txt,svmpl.m}`, `I347_in_known_integrals_reduced.m` |
| Technical reports (PDFs) | [`docs/`](docs/) | [`nonplanar-four-loop-bootstrap.pdf`](docs/nonplanar-four-loop-bootstrap.pdf) (**new in v3.0.0**), [`svMPL-four-loop-bootstrap.pdf`](docs/svMPL-four-loop-bootstrap.pdf), [`4_loop_integrals_section_4.pdf`](docs/4_loop_integrals_section_4.pdf) |

### Loading the Nonplanar Bank in Maple (`HyperlogProcedures 0.8`)

First export a local-path copy of all 134 Maple files (`126` bank + `8` support files, with all 20 literal `read` statements rewritten locally):

```bash
python3 research/nonplanar_correlator/bootstrap/frontier/standalone27/bank_review/check_bank.py --export /path/to/local_maple_bank
```

Then in a fresh Maple session with `z` and `zz` unassigned (convert moving letters symbolically before point evaluation; for `I33_onefold.mpl` and `I34_onefold.mpl`, apply $s = t^2$ or $s = t^4$ in quadrature for 14-digit convergence):

```maple
currentdir("/path/to/HyperlogProcedures08"):
read "HyperlogProcedures":
bankDir := "/path/to/local_maple_bank":
read FileTools:-JoinPath([bankDir, "I156_svmpl.mpl"]):   # direct pure svMPL: I156SV
read FileTools:-JoinPath([bankDir, "I33_onefold.mpl"]):  # algebraic one-fold: I33Euclidean(z, zz)
read FileTools:-JoinPath([bankDir, "I34_onefold.mpl"]):  # algebraic one-fold: I34Euclidean(z, zz)
```

*Chart conventions in `full_solutions/`:* `121 / 125` integrals evaluate directly at canonical `(u, v)`; `I234` exchanges $(u,v) \leftrightarrow (v,u)$, and `I297, I302, I337` evaluate the formula at `(u, v)` for graph point `(u/v, 1/v)` (strictly canonical-`(u, v)` drop-ins for all four are provided in [`independent_bank_27/`](research/nonplanar_correlator/build/independent_bank_27/README.md)). Load `I231_svmpl.mpl` before `I231_eval_helpers.mpl`.

---

## The elliptic bootstrap of $I_{26}$

The four-loop scalar $I_{26}$ shows how to bootstrap an elliptic integral directly in single-valued multiple polylogarithms (svMPLs). Its cut fixes one final integration on a quartic curve. Graph boundary data and symmetries determine the weight-seven kernel $\mathcal K_7$ under that integral. The worked example recovers its 54 terms, including the period terms, from 2,746 rational equations and checks exact equality with the earlier full function. [Reproduce the $I_{26}$ bootstrap](runs/fourloopI26/README.md) · [Maple onefold](anc/fourloopI26.mpl) · [Wolfram .m](anc/fourloopI26.m) · [Plain text](anc/fourloopI26.txt)

The same scalar occurs in $I_{168}=2vI_{26}+R_{168}$. The $R_{168}$ benchmark recovers the four svMPL functions and tests 56 further coefficients of the original-channel OPE. For $R_{260}$, the leading singularities of the reduced graph give four prefactors in two inversion pairs. The bootstrap fits the weight-eight svMPL function and tests its period completion, 182 withheld angular coefficients of the reduced graph and three independent Euclidean integrations of the signed remainder. With the fitted $F$ and the $P_v$ shapes fixed, the coefficients of the cubic and quartic OPE logarithms at radial order two give the factor of two independently in both channels. A proof that the four prefactors and the svMPL space suffice for the uncut graph remains open. [Reproduce $R_{168}$](runs/fourloopR168/README.md) · [Reproduce $R_{260}$](runs/fourloopR260/README.md) · [Standalone report (PDF)](docs/svMPL-four-loop-bootstrap.pdf) A separate fit lets both pure functions in the four-prefactor ansatz vary. Its rank is 3,296 in the benchmark svMPL space, and the function multiplying the fifth prefactor passes the independent graph comparisons. [Joint fit and cut certificates](runs/fourloopR260/independent/)

## The elliptic bootstrap of $I_{29}$

The cut of $I_{29}$ has Legendre parameter $v$. At fixed $v$ the bootstrap gives a single elliptic integration with an explicit weight-seven svMPL kernel. Symmetries and the fishnet boundary expansion fix all 476 coefficients in the ansatz through 3,141 rational equations, leaving 92 nonzero terms. The kernel reproduces 315 further boundary coefficients held out of the fit, and a direct Euclidean integration of the graph checks the onefold. [Reproduce the $I_{29}$ bootstrap and checks](runs/fourloopI29/README.md) · [Maple onefold](anc/fourloopI29.mpl) · [Wolfram .m](anc/fourloopI29.m) · [Plain text](anc/fourloopI29.txt)

Gromov, Kazakov and Korchemsky gave an exact conformal-block representation of this graph in 2018. In our normalization the coefficient of $\xi^8$ in their reduced two-magnon correlator is $u I_{29}(u,v)$, where $\xi$ is the fishnet coupling. They identified the four-loop coefficient as elliptic and described its small-$z$ limit. [Fishnet graph, arXiv:1808.02688v1, Fig. 10](https://arxiv.org/pdf/1808.02688v1#page=26) · [Conformal-block sum, Eqs. (4.60)–(4.61)](https://arxiv.org/pdf/1808.02688v1#page=30) · [Four-loop discussion, §6.3](https://arxiv.org/pdf/1808.02688v1#page=38)

Borinsky and Schnetz denote the graphical function by $f_{\overline G_8}(z)$. In the frame $(0,z,1,\infty)$ their drawing gives $F=I_{29}/u$, with $u=z\bar z$. The legs at $0,z$ attach to the same two integration vertices, and $1,\infty$ attach to the other two. In $I_{26}$ all four external neighbor pairs are distinct. The coefficient of $\log^4 u$ as $u\to0$, $v\to1$ is $1/6$ for $F$ and $1/24$ for $I_{26}$. Chakraborty et al. also depict $\overline G_8$ as a conjecturally elliptic graphical function. [Borinsky and Schnetz, arXiv:2105.05015v1, Fig. 5](https://arxiv.org/pdf/2105.05015v1#page=23) · [Borinsky and Schnetz, arXiv:2206.10460v2, Eq. (20)](https://arxiv.org/pdf/2206.10460v2#page=30) · [Chakraborty et al., arXiv:2604.25739v2, Fig. 10](https://arxiv.org/pdf/2604.25739v2#page=57)

## Boundary conditions and linear constraints

The following names describe the calculation performed on the integral or its trial function. The section numbers refer to the companion *Technical Notes on the Four-Loop Conformal Integral Bootstrap*, §§1.1–1.4 (PDF pp. 2–13).

| Condition | What is imposed |
|---|---|
| Crossing symmetry under external-leg permutations | Project the trial functions onto the symmetry of the graph. For the six-image $I_{163}$ ansatz, the $S_3$ average removes 349 combinations that vanish identically before any boundary data are fitted. |
| Cancellation of spurious poles and logarithms | Expand at separated Euclidean points on $z=\bar z$ (the real diagonal) or $z\bar z=1$ (the unit circle). Poles from individual prefactors and forbidden logarithms must cancel in the complete integral. State the divisor explicitly, since the analogous condition for some $R_{260}$ sectors is at $v=1$. |
| Channel-by-channel OPE coefficients from expansion by regions | Permute the external legs and retain the graph's normalization. In that ordering write $L=\log U$, $Y=1-V$. At weighted order $N$, after extracting the leading $U^m$, keep $U^rY^bL^k$ with $2r+b\leq N$. A fixed-spin coefficient is the projection onto one angular harmonic at a specified radial and logarithmic order. |
| Cancellation of forbidden period constants and bounds on powers of $\log U$ | Continue the svMPLs into the specified OPE charts and compare each zeta or Euler-sum coefficient at each logarithmic power. The graph and its allowed period space specify which coefficients vanish. |
| Vanishing elliptic contour integral | For $I_{26}$ and $I_{29}$, regularity at both real-diagonal endpoints requires the integral of the kernel around the corresponding real oval to vanish. This condition concerns the integration path on the elliptic curve. |

Weighted order specifies a whole expansion through a given degree. An individual OPE check can select just one coefficient. For example, the two $I_{212}$ checks at $N=22,23$ are specifically the coefficients of $(1-v)^{22}\log^2u$ and $(1-v)^{23}\log^2u$ at leading power $u^0$. [Worked two-soft-region calculation](runs/fourloopI212/README.md) · [Weighted channel OPE examples](series_agent/WEIGHTED_BOOTSTRAP.md)

## Calculation workflows

| Calculation | Project skill and worked example |
|---|---|
| Determine an svMPL kernel under a final elliptic integration | [Elliptic onefold](project_skills/elliptic-svmpl-onefold/SKILL.md) · [Worked $I_{26}$ kernel](runs/fourloopI26/README.md) |
| Test a proposed svMPL function against exact graph boundaries | [svMPL graph boundaries](project_skills/svmpl-graph-boundaries/SKILL.md) · [Degree-two test of the factor of two in $R_{260}$](runs/fourloopR260/differential/README.md#an-exact-low-order-test-of-the-factor-of-two) |
| Derive a differential equation for the uncut graph and identify its source | [Uncut graph differential](project_skills/uncut-graph-differential/SKILL.md) · [Equation for the reduced four-loop graph](runs/fourloopR260/differential/README.md#the-uncut-differential-identity) |

## Planar four-loop bootstrap record

Of the 32 diagram entries in the planar correlator, 13 have bootstrap results, 13 have known direct integrations and 6 are products of lower-loop integrals. Row 14 uses the four-cut bootstrap of $R_{260}$ to assemble $I_{260}$. Throughout the index, “Bootstrap” means that the coefficients were determined within the stated ansatz. $I_{49}$ appears twice with different kinematic multipliers. [Planar index and diagrams (PDF)](docs/4_loop_integrals_section_4.pdf) · [Table 4 prefactors in ancillary order (TeX)](docs/table4_prefactors.tex)

Every planar basis integral has matching `.m` and `.txt` result files under `anc/`. The row index returns all 32 basis functions in the canonical `4Loop_int_basis.m` external ordering, with their correlator multipliers (applying the exact chart conversions to legacy `I173` [$W$], `I176` [$C$ with $1/u$], `I181` [$W$], and `I212` [$W$]). The collection also includes the common elliptic integral $I_{26}$, the finite remainders and the intermediate integrals. [Wolfram row index](anc/fourloopPlanar32.m) · [Plain-text row index](anc/fourloopPlanar32.txt) · [Individual files and usage](anc/README.md)

### Results in the pure-function basis

Each planar term $T_r$ includes the multiplier shown in the second column. In the expansion $T_r=\sum_i\mathfrak{l}_{ri}P_i$, the coefficient of each $P_i$ is its leading-singularity prefactor in the published manuscript ordering (note: rows 2, 4, and 6 — $I_{173}, I_{181}, I_{176}$ — retain their `anc/integral_basis&partial_results.nb` charts in `fourloopPlanarPureBasis.m` and `docs/4_loop_integrals_section_4.pdf`; use `anc/fourloopPlanar32.{m,txt}` for canonical `4Loop_int_basis.m` evaluation). We use $u=z\bar z$, $v=(1-z)(1-\bar z)$ and $d=z-\bar z$. The roots $y^2=(1-u)^2-4v$ and $y_C^2=(1-u)^2-4uv$ follow the sheets of their respective primitives, with $y_C(z,\bar z)=u\,y(1/z,1/\bar z)$. [All 48 functions and prefactors (Wolfram)](anc/fourloopPlanarPureBasis.m) · [Typeset results, PDF pages 8–9](docs/4_loop_integrals_section_4.pdf#page=8)

| Row | Planar term $T_r$ | Expansion $\sum_i\mathfrak{l}_{ri}P_i$ | Status |
|---:|---|---|---|
| 1 | $I_{175}$ | $\frac{P_{1}}{d}$ | Known |
| 2 | $I_{173}$ | $\frac{P_{2}}{d}+\frac{(u-v-1)P_{3}}{d^2}$ | Bootstrap |
| 3 | $I_{208}$ | $\frac{P_{4}}{d}$ | Known |
| 4 | $I_{181}$ | $\frac{P_{5}}{d}+\frac{P_{6}}{d(u-1)}$ | Bootstrap |
| 5 | $I_{174}$ | $\frac{P_{4}}{d}$ | Known |
| 6 | $I_{176}$ | $\frac{P_{7}}{d}+\frac{P_{8}}{d(u-1)}$ | Bootstrap |
| 7 | $\frac{1}{u}I_{233}$ | $\frac{P_{9}}{d(1-u)}+\frac{P_{10}}{d(1-v)}$<br>$+\frac{P_{11}}{d(1-u-v)}+\frac{P_{12}}{d^2}$ | Bootstrap |
| 8 | $vI_{140}$ | $\frac{v}{d^2}\left(P_{24}+\frac{P_{27}}{3}\right)$ | Product |
| 9 | $I_{187}$ | $\frac{P_{13}}{d}-\frac{P_{10}}{d(v-1)}$ | Known |
| 10 | $\frac{1}{v}I_{214}$ | $\frac{P_{14}}{d}+\frac{P_{15}}{d(u-1)}+\frac{P_{16}}{d(v-1)}+\frac{uP_{44}}{d\,y}$ | Bootstrap |
| 11 | $I_{246}$ | $\frac{2vP_{16}}{d(v-1)}+\frac{vP_{17}}{d^2}$ | Bootstrap |
| 12 | $I_{212}$ | $\frac{P_{18}}{d}+\frac{(v+1)P_{19}}{d(v-1)}$<br>$+\frac{u-v-1}{d^2}\left(P_{3}-\frac{P_{24}}{2}\right)$ | Bootstrap |
| 13 | $uI_{144}$ | $\frac{uP_{20}}{d(1-u)}+\frac{uP_{21}}{d(1-u+v)}+\frac{uP_{22}}{d^2}$ | Bootstrap |
| 14 | $\frac{u}{v}I_{260}$ | $\frac{uP_{23}+(v-1)P_{24}+P_{43}}{d^2}+\frac{P_{25}+uP_{26}}{d(u-1)}$<br>$-\frac{2uP_{44}}{d\,y}+\frac{2P_{45}}{d\,y_C}-\frac{2(P_{47}+P_{48})}{d}$ | Bootstrap |
| 15 | $\frac{v^2}{u}I_{49}$ | $\frac{vP_{27}}{d^2}$ | Product |
| 16 | $I_{3}$ | $\frac{P_{28}}{d}$ | Known |
| 17 | $I_{5}$ | $\frac{P_{29}}{d}$ | Known |
| 18 | $I_{39}$ | $\frac{vP_{30}}{d^2}$ | Product |
| 19 | $vI_{38}$ | $\frac{vP_{24}}{d^2}$ | Known |
| 20 | $I_{21}$ | $\frac{P_{31}}{d}$ | Known |
| 21 | $I_{37}$ | $\frac{vP_{16}}{d(v-1)}$ | Known |
| 22 | $\frac{v}{u}I_{27}$ | $\frac{vP_{32}}{d(v-1)}$ | Known |
| 23 | $\frac{v}{u}I_{49}$ | $\frac{P_{27}}{d^2}$ | Product |
| 24 | $I_{160}$ | $\frac{P_{1}}{d}$ | Known |
| 25 | $I_{167}$ | $\frac{2vP_{16}}{d(v-1)}+\frac{vP_{17}}{d^2}$ | Bootstrap |
| 26 | $I_{162}$ | $\frac{P_{33}}{d}+\frac{P_{32}}{d(v-1)}$ | Known |
| 27 | $I_{163}$ | $\frac{P_{34}}{d}+\frac{P_{35}}{d(u-1)}+\frac{uP_{36}}{d(u-v)}$<br>$+\frac{2P_{19}}{d(v-1)}+\frac{-2P_{3}+vP_{24}+uP_{37}}{d^2}$ | Bootstrap |
| 28 | $I_{164}$ | $\frac{P_{4}}{d}$ | Known |
| 29 | $\frac{u}{v}I_{133}$ | $\frac{u}{d^2}\left(P_{37}+\frac{P_{43}}{3}\right)$ | Product |
| 30 | $I_{168}$ | $\frac{vP_{38}}{d^2}+\frac{P_{39}}{d}+\frac{vP_{40}}{d(u-v)}$<br>$-\frac{vP_{41}}{d(v-1)}+\frac{2P_{46}}{d}$ | Bootstrap |
| 31 | $uI_{169}$ | $\frac{8vP_{19}}{d(v-1)}+\frac{vP_{42}}{d^2}$ | Bootstrap |
| 32 | $\frac{u}{v}I_{126}$ | $\frac{uP_{43}}{d^2}$ | Product |

At fixed external ordering, the 62 svMPL contributions span the 43 independent functions $P_1,\ldots,P_{43}$. Rows 10 and 21 share $P_{16}=P_v$. Rows 11 and 25 have identical expansions, giving $I_{246}=I_{167}$. [Exact comparison in six external orderings](runs/planarPureFunctions/README.md)

The five remaining functions $P_{44},\ldots,P_{48}$ are onefold primitives. The common scalar is $I_{26}=P_{46}/(dv)$. Removing $2P_{46}/d$ from row 30 gives $R_{168}$. For the signed remainder in row 14, $R_{260}(u,v)=vT_{14}(u,v)-T_{30}(u/v,1/v)-vT_{30}(v,u)$. [Definitions and evaluation conventions](anc/README.md#shared-pure-functions)

The labels below are indices in the [four-loop ancillary basis](anc/4Loop_int_basis.m).

| Bootstrapped integrals | Result or check |
|---|---|
| [I173](runs/fourloopI173/fourloopI173.txt), [I176](anc/fourloopI176.txt), [I181](anc/fourloopI181.txt) | Analytic expressions from the manuscript bootstrap. |
| [I163](runs/fourloopI163/README.md), [I167](runs/fourloopI167/README.md), [I169](runs/fourloopI169/README.md), [I246](runs/fourloopI246/README.md) | Constrained and weighted runs, including the I167 = I246 identity in the registered conventions. |
| [I212](anc/fourloopI212.mpl) | The [two-soft graph calculation](runs/fourloopI212/README.md) verifies the primary double logarithm through order 23, including four orders beyond the primary fit. |
| [$I_{110},I_{113},I_{142},J_{112}$](runs/fourloopAuxiliaries/README.md) | Independent svMPL fits to the four finite auxiliary graphs fix 2,784 word coefficients. The run explains their relations to $R_{168}$ and their role in a separate identity for $I_{260}$. |
| [I144](runs/fourloopI144/README.md) | The order-four graph boundary agrees in all 72 nonzero components in frame 1324, including 40 beyond the order-two overlap. |
| [I233](runs/fourloopI233/README.md) | The cubic logarithm agrees in 154 angular components through degrees 13, 12 and 12 in frames 1234, 4132 and 1324. |
| [I214](runs/fourloopI214/README.md) | The weight-eight symbol and its single-valued period completion are fixed within the tested ansatz. With the symbol fixed, orderings 1234 and 4132 predict all 3,123 omitted period equations in ordering 1324. |
| [I26](anc/fourloopI26.mpl), [R168](anc/fourloopR168.mpl), [I168](anc/fourloopI168.mpl) | A 54-term svMPL kernel gives the scalar onefold. Four prefactors give the finite subtraction in I168. |
| [R260](anc/fourloopR260.mpl), [I260](anc/fourloopI260.mpl) | The signed remainder agrees with the direct graph within 0.8 estimated standard errors at all three Euclidean points. The original $I_{260}$ agrees within 0.9 at the same points. |

The I144, I214 and I233 run directories contain the Wolfram and Maple expressions, the coefficient reconstruction and two numerical comparisons per integral.

For I214, 2,899 equations fix all 643 symbol coefficients. Enlarging the allowed positions of the two channel letters gives the same four tensors. The complete period fit has rank 832, equal to the dimension of the single-valued function space after identities among the words. The original basis integral has values 77.46214 and 73.16852 at `(u,v) = (0.3,0.4)` and `(0.6,0.8)`. Independent Trillo integrations give 77.45271 ± 0.06555 and 73.16953 ± 0.01926. The multiplier for its planar-correlator term is `1/v`.

---

## Prerequisites — Dependency Installation

### LiteRed2

LiteRed2 is a Mathematica package for multiloop IBP (Integration-By-Parts) reduction. The boundary condition agent (Skill 2) requires it.

- Repository: [https://github.com/rparnam/LiteRed2](https://github.com/rparnam/LiteRed2)
- Installation: clone the repository and add its directory to Mathematica's `$Path`.

```mathematica
(* Add to init.m or run before loading workflow *)
AppendTo[$Path, "/path/to/LiteRed2"];
```

Verify installation:
```mathematica
Get["LiteRed2`"];
Print[$Packages];  (* should include "LiteRed`" *)
```

### FiniteFlow *(Optional)*

FiniteFlow is a C++ library for numerical evaluation over finite fields and multivariate rational function reconstruction, with a Mathematica interface. **Not required** — the pipeline runs fine without it; a warning is printed but execution continues.

If you want to install it:
- Repository: [https://github.com/peraro/finiteflow](https://github.com/peraro/finiteflow)
- Requires: CMake, GMP, FLINT (or [flint-finiteflow-dep](https://github.com/peraro/flint-finiteflow-dep))

```bash
git clone https://github.com/peraro/finiteflow.git
cd finiteflow
cmake . && make install
```

On Apple Silicon Macs add `-DCMAKE_OSX_ARCHITECTURES=arm64` to the `cmake` command.

---

## Leading Singularity Analysis (`leadingsingularity/`)

The `leadingsingularity/` subfolder is a self-contained five-module Wolfram Language package (`v4.0`) for **inner-structure classification**, **conformal numerator splitting**, **zero-silent-drop 6D maximal cuts**, and **principled integrated rational-prefactor completion** of planar and nonplanar multi-loop four-point conformal integrands (`threeloopint.m` 15-integral 3-loop basis, `fourloopint.m` 412-integral 4-loop basis):

- **`LeadingSingularityAnalyze[integrand, opts]`** (`LeadingSingularityIntegrated.wl`) — unified single-call driver combining inner-structure analysis, maximal cuts (`"Fast"`, `"Standard"`, `"Deep"`, `"Complete"` profiles), and integrated rational-prefactor completion across all transcendental weights (achieving **15/15** 3-loop with 0 added rank, **225/225** finite whole formulas, **58–59/65** direct and **65/65** 1-pair split-assisted isolated components, and **13/16** / **16/16** regulated series).
- **`LSInnerStructure` / `LSCoreSubgraphAudit` / `LS3LPinchAudit`** (`InnerStructure.wl`) — exact 4D UV/IR power counting, canonical $S_4 \times S_L$ basis matching, factorized component decomposition, exact external symmetry group & crossing pullbacks, 3-loop pinch/box-deletion inheritance, and the **Universal Twin-Pair Numerator-Kill Theorem** across $\{I_{26}, I_{29}, I_{33}, I_{34}\}$ (**100% precision & 100% recall** across all 314 audited four-loop integrals; full 412-basis scan in `11 s`).
- **`LSNumeratorSplits` / `LSRankNumeratorSplits` / `LSParentSplits` / `LSIntegratedSplit`** (`NumeratorSplits.wl`) — finite conformal numerator splitting (`1,303` verified single-pair splits across `258` splittable finite basis graphs), structural split ranking, reverse parent-split lookup, and parent-symmetry-closed prefactor composition.
- **`LeadingSingularitiesRepaired` / `LeadingSingularities6DRepaired`** (`RepairedLS6D.wl`) — zero-silent-drop 6D embedding-space & Case-1 cut engine with core-guided targeted cuts first (`I361` recovers all `6/6` crossed $I_{33}$ algebraic cuts in `0.24 s`), the complete 16-pattern 6D superset, and loud completeness diagnostics (`IsProvenComplete`, `HiddenCoreWarnings`).
- **`LeadingSingularities` / `LeadingSingularitiesExtended` / `LeadingSingularityAssist`** (`LeadingSingularity.wl`) — 100% backwards-compatible classic drivers, `LSBootstrap*` utilities, and JHEP batch report scripts (`summary_3L.wl`, `summary_4L.wl`).
- **Standalone verification suite (`tests/run_all_tests.wls`):** 5 isolated regression suites (`218/218` assertions) + standalone hygiene gate.

See [leadingsingularity/README.md](leadingsingularity/README.md) for quick-start examples and benchmark tables, and [leadingsingularity/leadingsingularity.md](leadingsingularity/leadingsingularity.md) for the complete mathematical and architectural documentation.

---

## Function Series Expansion (User-Provided)

These are series expansion data for svMPL functions appearing in the ansatz, pre-calculated by the user using the Maple package **Hyperlogprocedures** and stored as text files under `data/`. The workflow's `series_agent.wl` (Skill 1) loads these files, applies the leading-singularity prefactor and kinematic substitutions, and produces the final per-run series coefficients.

For details on the Maple expansion procedure, see [project_skills/series_expansion/SKILL_hyperlog_series_expansion.md](project_skills/series_expansion/SKILL_hyperlog_series_expansion.md).

### Naming Convention

Each basis has **6 series expansion files** — one for each combination of:

| Limit | Suffix | Description |
|-------|--------|-------------|
| `z → 0` | `e0` | Expansion around z=0 |
| `z → 1` | `e1` | Expansion around z=1 |
| `z → ∞` | `einf` | Expansion at infinity |

× two variants per limit:

The `_inuv` / `_inuvp` distinction corresponds to the two S₄ permutations used at each limit point. They differ in how the cross-ratios `u`, `v` are transformed:

| Variant | Suffix | Permutation | Description |
|---------|--------|-------------|-------------|
| straight | `_inuv` | identity `{1,2,3,4}` | Direct expansion in `u`, `v` |
| permuted | `_inuvp` | `{2,1,3,4}` (`1↔2`) | Expansion after swapping external legs 1↔2 |

The full 6-expansion coordinate mappings (3 limits × 2 variants):

| # | Limit | Suffix | u → | v → | F |
|---|-------|--------|-----|-----|---|
| 1 | z→0, straight | `e0uv` (`_inuv`) | `u` | `v` | 1 |
| 2 | z→0, permuted | `e0uvp` (`_inuvp`) | `u/v` | `1/v` | v |
| 3 | z→∞, straight | `einfuv` (`_inuv`) | `1/u` | `v/u` | u |
| 4 | z→∞, permuted | `einfuvp` (`_inuvp`) | `v/u` | `1/u` | u |
| 5 | z→1, straight | `e1uv` (`_inuv`) | `1/v` | `u/v` | v |
| 6 | z→1, permuted | `e1uvp` (`_inuvp`) | `v` | `u` | 1 |

where `F` is the normalization factor from the permutation (see [summary.md](summary.md) for details).

### Current Basis Files in `data/`

#### 1. `allsvlist_fourloop.m` — SVHPLs up to weight 8

Pure single-valued harmonic polylogarithms. Used as the default SVHPL basis for all 4-loop runs.

Series expansion files:

| Limit | Straight (`_inuv`) | Permuted (`_inuvp`) |
|-------|--------------------|---------------------|
| z→0 (`e0`) | `allsvliste0_uptow8_inuv.txt` | `allsvliste0_uptow8_inuvp.txt` |
| z→1 (`e1`) | `allsvliste1_uptow8_inuv.txt` | `allsvliste1_uptow8_inuvp.txt` |
| z→∞ (`einf`) | `allsvlisteinf_uptow8_inuv.txt` | `allsvlisteinf_uptow8_inuvp.txt` |

*(Mirror-variant files with pole-order suffix: `allsvlist_fourloop_{e0,e1,einf}_{1,2}_order5.txt`)*

#### 2. `allsvlistmpl_threeloop.m` — svMPLs up to weight 6

Single-valued multiple polylogarithms. The **last two entries** introduce a new letter `\bar{z}` (complex conjugate of z) not present in the SVHPL basis.

Series expansion files:

| Limit | Straight (`_inuv`) | Permuted (`_inuvp`) |
|-------|--------------------|---------------------|
| z→0 (`e0`) | `allsvlistmpl_threeloope0_inuv.txt` | `allsvlistmpl_threeloope0_inuvp.txt` |
| z→1 (`e1`) | `allsvlistmpl_threeloope1_inuv.txt` | `allsvlistmpl_threeloope1_inuvp.txt` |
| z→∞ (`einf`) | `allsvlistmpl_threeloopeinf_inuv.txt` | `allsvlistmpl_threeloopeinf_inuvp.txt` |

#### 3. `allsvlistmpl_fourloop_invzz.m` — svMPLs up to weight 8

Single-valued MPLs extended to weight 8. The **last two entries** introduce a new letter `1/\bar{z}` (reciprocal of complex conjugate).

Series expansion files (`.m` for z-space basis, `.txt` for expanded series):

| Limit | Basis (`.m`) | Straight (`_inuv`) | Permuted (`_inuvp`) |
|-------|-------------|--------------------|---------------------|
| z→0 (`e0`) | `allsvlistmpl_fourloop_invzze0.m` | `...e0_inuv.txt` | `...e0_inuvp.txt` |
| z→1 (`e1`) | `allsvlistmpl_fourloop_invzze1.m` | `...e1_inuv.txt` | `...e1_inuvp.txt` |
| z→∞ (`einf`) | `allsvlistmpl_fourloop_invzzeinf.m` | `...einf_inuv.txt` | `...einf_inuvp.txt` |

#### 4. `allsvlistmpl_fourloophard.m` — svMPLs with `\bar{z}` letter

Single-valued MPLs for 4-loop hard-topology runs. The **last four entries** introduce the letter `\bar{z}` (complex conjugate of z).

Series expansion files (base only, no `_inuv`/`_inuvp` variants):

| Limit | Expansion File |
|-------|---------------|
| z→0 (`e0`) | `allsvlistmpl_fourloopharde0.txt` |
| z→1 (`e1`) | `allsvlistmpl_fourloopharde1.txt` |
| z→∞ (`einf`) | `allsvlistmpl_fourloophardeinf.txt` |

### Ansatz Files in `data/ansatz/`

These are **raw ansatz** basis files. The ansatz for each specific problem is constructed from them — typically by selecting a subset of entries or combining even/odd lists. Each is a Wolfram Language `.m` file containing a list of basis functions. The `input.wl` for a run imports the constructed ansatz via `Import`.

For a detailed recipe on how to construct parity-odd and parity-even SVMPL ansatz bases where the new letter (`zz` or `1/zz`) is restricted to the last N entries of the word, see [project_skills/ansatz_basis/SKILL.md](project_skills/ansatz_basis/SKILL.md). It covers the weight-6 (3-loop, N=2) reference construction from `data/reference_notebook/svbwalkthrough.wl` Section 3 and generalises it to weight 8 (4-loop, N=4) and to the `1/zz` letter.

| File | Description |
|------|-------------|
| `allsvlistevenans.m` | Parity-even ansatz of svHPLs under `z ↔ zz`, up to weight 8 |
| `allsvlistoddans.m` | Parity-odd ansatz of svHPLs under `z ↔ zz`, up to weight 8 |
| `svlistoddansatz_w8.m` | Parity-odd ansatz at weight 8 |
| `svlistevenansatz_w8.m` | Parity-even ansatz at weight 8 |
| `svmplevenansatz_threeloop.m` | Weight-6 parity-even ansatz with `zz` in the last two entries |
| `svmploddansatz_threeloop.m` | Weight-6 parity-odd ansatz with `zz` possibly in the last two entries |
| `svmplevenansatz_fourloophard_small.m` | Parity-even ansatz at weight 8 with `zz` possibly in the last four entries |
| `svmploddansatz_fourloophard_small.m` | Parity-odd ansatz at weight 8 with `zz` possibly in the last four entries |

### Alternative: match the boundary directly in z and zbar

This is an alternative **final series and matching procedure**. The published
`run.wl` scripts keep their existing workflows; this section does not introduce
a new execution option. The original `u,Y` and mirror-stage instructions below
remain applicable to those scripts.

#### Coordinate and expansion convention

Keep the names $z$ and $\bar z$ fixed (`zz` denotes $\bar z$ in the code). At the
origin,

$$
u=z\bar z,\qquad v=(1-z)(1-\bar z),\qquad Y=1-v=z+\bar z-z\bar z.
$$

For each channel, include its coordinate map and normalization from the table
above. Retain the svMPL expansion with **$\bar z$ expanded first**, and expand
the rational leading singularity in the same order. Multiply the complete
leading singularity, numerator and normalization before applying the final
cutoff. If the input already includes the leading singularity, apply it only
once. This matters for poles such as $(z-\bar z)^{-p}$.

Convert the known boundary $B(u,Y)$ to $B(z\bar z,z+\bar z-z\bar z)$, with the
corresponding map in other channels. Use the same formal logarithm and period
basis on both sides, for example $\ell=\log u$. Include the analytic logarithm
shifts associated with each channel or symmetry image before collecting
coefficients. Keep the branch convention of the supplied function series;
do not split logarithms into independent branches without justification.

The full expressions describe the same matching problem in different
coordinates. **Finite truncations are equivalent only when the retained
coefficients are determined by the available data on both sides.**

#### Retained terms and direct mirror constraints

Write a full ansatz column as a Laurent series
$\sum_{a,b} C_{ab}z^a\bar z^b$, at each formal logarithm/period monomial.
The seven ordinary benchmark cases used the following windows:

| Direct constraints | Keep powers in the original, fixed symbols |
|---|---|
| Standard | $a\le N,\ b\le0$ |
| Mirror | $a\le0,\ b\le N$ |

Here $N=3$ for the three-loop tests and $N=4$ for the four-loop tests.
**Retain every negative Laurent power within the chosen window**, including
poles that must cancel between ansatz columns. The lower powers follow from
the actual Laurent support, rather than an artificial cutoff at zero.

In this direct mirror test, both rows of the table use the **same
$\bar z$-first expansion of the full leading-singularity-times-svMPL column**.
Only the retained powers change. In particular, the mirror test does not
re-expand the leading singularity with $z$ first, regenerate the svMPL in the
opposite order, or exchange inverse square-root substitutions into `u,Y`.
The name *mirror* refers to the complementary coefficient window. The
implementation may exchange indices internally for extraction; the two
windows above give its meaning without renaming $z$ and $\bar z$.

Apply the selected window to the boundary as well. For a boundary regular in
$u,Y$, its known $u^0$ polynomial through $Y^N$ supplies the $z^a\bar z^0$
standard rows and the $z^0\bar z^b$ mirror rows; unwanted pole rows have zero
right-hand side. This observation requires control of the omitted boundary
terms, as explained next.

The recorded ordinary tests covered I5, I8, hard1, hard2, I41, I42 and I173.
For I173, standard rows had rank **221 of 304**; mirror-only rows had rank
**304**, and the combined system reproduced the saved solution exactly.
Thus mirror added **83** independent constraints after standard matching.
The other six cases were already uniquely fixed by standard rows. These
results validate those recorded systems; they do not certify the same window
for an arbitrary new boundary or ansatz.

#### How to choose a justified truncation

Choose a coefficient window from the **known boundary precision**, then work
backward through the complete rational prefactor to determine the required
raw svMPL depth. Both of the following conditions are needed:

1. **Boundary remainder:** if $R_B$ denotes all omitted boundary terms and
   $P_D$ selects the chosen window, establish $P_D(R_B)=0$. An unknown
   coefficient is not a zero right-hand side. Regular Taylor dependence in
   $u,Y$ is sufficient for the two leading-boundary windows above. If singular
   $Y$ dependence is possible, prove the needed bounds separately. For example,
   an unknown $u/Y^2$ term expands with $\bar z$ first as
   $\bar z/z+\cdots$ and contributes inside the mirror window, even though it
   is beyond the $u^0$ boundary at fixed $Y$.
2. **Ansatz remainder:** no omitted raw function coefficient may enter the
   chosen window after multiplication by the leading singularity,
   normalization or analytic logarithm shifts. For a window $a\le A,b\le B$,
   let $\nu$ be the lowest $\bar z$ power of the full rational factor **before
   any $z$ truncation**. Raw $\bar z$ degrees through $B-\nu$ can contribute.
   At these levels, the kernel's lowest $z$ powers determine how many positive
   raw $z$ degrees are needed. Conversely, negative raw $z$ powers require
   sufficiently many positive kernel powers. Obtain these bounds from the
   ordered Laurent expansion, including a justified lower support bound;
   observing a lower power in a finite cache alone is not a proof.

For instance,

$$
\frac{1}{z-\bar z}=\sum_{k\ge0}\frac{\bar z^k}{z^{k+1}}
\quad\text{in the chosen }\bar z\text{-first order}.
$$

Consequently, a positive raw $z$ degree can contribute to a retained zero or
negative $z$ degree. Truncating the bare svMPL to the final window before
including the leading singularity can lose necessary equations. Increasing
raw depth and checking stability is a useful additional check, but does not
replace the remainder bounds.

**Why not simply keep $a\le4,b\le4$?** That rectangle also requests mixed
positive powers absent from a leading-$u$ boundary. An unknown $c\,u$ changes
the $z\bar z$ coefficient. Even the unknown $c\,Y^5$ term changes the
$z^4\bar z$ coefficient by $5c$. For a boundary regular in $u,Y$, knowing all
$u^mY^n$ coefficients with $m,n\ge0$ and $2m+n\le8$ is a sufficient boundary
region for the full nonnegative rectangle through degree four in each variable. Matching Laurent pole
rows additionally requires their known cancellation or a specified singular
boundary. Sufficient raw ansatz depth must still be established independently.

#### Weighted boundaries and the I163/I169 distinction

For a weighted boundary with certified leading power $u^m$, the original
retained terms have the form $u^{m+r}Y^n$ with $0\le r\le\lfloor N/2\rfloor$
and $2r+n\le N$. A corresponding native calculation can factor out $u^m$
and expand in $\bar z/z$ and $z$, retaining ratio degree through
$\lfloor N/2\rfloor$ and $z$ degree through $N$. This keeps the names of the
original variables: a monomial $z^a\bar z^b$ after factoring out $u^m$ has
ratio degree $b$ and total degree $a+b$. Retain the required negative total
powers too. This construction needs analytic coordinate-unit and Laurent
support checks; a uniform rectangle in $z,\bar z$ does not encode the same
weighted precision.

The recorded I163/I169 alternative tests used this weighted construction and
exact parity identities of the **full** leading-singularity-times-numerator
columns to infer an opposite-order interpretation. They did **not** perform
the complementary-window mirror test in the preceding table. At matched
weighted precision that parity-derived check added no independent boundary
rank. I163 also needs the image-dependent shift of the logarithm ratio;
its intermediate columns differ from the original formal-log columns, while
the checked boundary solution spaces agree. Neither these checks nor the
ordinary mirror tests establish that arbitrary iterated expansions commute.

#### Matching and validation procedure

1. Load the same graph boundary and ansatz as the original calculation;
   reuse the designed IBP data.
2. Specify the channel maps, logarithm convention, coefficient windows and
   certified boundary/raw-series precision.
3. Construct each full column in the $\bar z$-first order and independently
   expand the boundary. Select standard and mirror coefficients as above.
4. Equate coefficients at each retained power, logarithm and period monomial.
   Include nonzero boundary monomials absent from all columns as contradiction
   rows, and include ansatz-only monomials with their known zero targets.
5. Solve the standard, mirror-only and combined systems independently; record
   their ranks, remaining parameters and exact residuals on every row. Apply
   any additional symmetry or regularity constraints consistently and report
   their contribution separately.
6. Compare the resulting solution space with the original method at compatible
   precision. For a benchmark, use its saved solution only for validation.
   Preserve the windows, input hashes and precision checks with the results.

The direct-matching experiments remain separate from the published workflow.
The new modules used by I163/I167/I169/I246 are described
[in the example classification below](#i163-i167-i169-and-i246); selecting
those modules does not select direct $z,\bar z$ matching.

---

## Quick Start: How to Write `input.wl`

Each bootstrap problem lives in `runs/<label>/`. To create a new problem, create a directory `runs/<label>/` with two files:

1. **`input.wl`** — defines the integrand, leading singularity, and ansatz
2. **`run.wl`** — bootstrap script (standard template, just change the label)

Place your ansatz `.m` file alongside `input.wl` in the same directory. Then run `run.wl` with Mathematica.

### `run.wl` Template

```mathematica
$HistoryLength = 0;

runDir   = DirectoryName[$InputFileName];
rootDir  = ParentDirectory[ParentDirectory[runDir]];
SetDirectory[rootDir];

Get[FileNameJoin[{rootDir, "workflow_engine.wl"}]];
Get[FileNameJoin[{rootDir, "input_parser.wl"}]];

label = "<your-label>";
order = 4;   (* 3 for 3-loop, 4 for 4-loop *)
yOrder = 5;  (* 4 for 3-loop, 5 for 4-loop *)

parsed = ParseInput[runDir];
If[parsed === $Failed, Print["Failed to parse input."]; Exit[1]];

SolveIntegrandSystem[rootDir, label, parsed, order, yOrder];
```

### Mirror Solve Stage (Optional)

When the standard solve (Stage 3) leaves free parameters — i.e. the boundary + series constraints are insufficient to fix all coefficients — the pipeline can optionally launch a **mirror solve stage** (Stage 4). This stage expands the ansatz using a **mirrored kinematic substitution** (z/zz square-root signs swapped relative to the standard `series_agent`), reaching the opposite Riemann sheet, which yields additional independent linear equations on the same coefficients.

The mirror stage is controlled entirely by the `$MirrorInputFilesOverride` setting in `run.wl`. If this variable is absent (or set to `None`), Stage 4 is disabled and the pipeline behaves exactly as before. If it is set, Stage 4 launches **only when** free parameters remain after the standard solve; if the standard solve fully determines all coefficients, Stage 4 is skipped automatically.

#### Important: Provide Mirror Series Expansion Files

The mirror stage uses a **different expansion algorithm** from the standard `series_agent.wl`. Instead of re-expanding the ansatz from scratch, it loads **pre-computed series expansion files** in which the leading-singularity factor is already baked into each ansatz element. These files are **not** the same as the `_inuv` / `_inuvp` series files used by the standard series agent — they are a separate set, one per leading singularity per limit point.

You must provide these files yourself. They can be readily calculated by the Maple package **Hyperlogprocedures** (the same tool used for the standard series files) — see [project_skills/series_expansion/SKILL_hyperlog_series_expansion.md](project_skills/series_expansion/SKILL_hyperlog_series_expansion.md) for the detailed procedure. The expected naming convention is:

```
svansatzw8_{ext}_{k}.txt
```

where `{ext}` ∈ `{e0, e1, einf}` (the three limit points, with the `p` variants `e0p/e1p/einfp` reusing the same file as their non-`p` counterpart), and `{k}` indexes the leading singularity (1, 2, …). Each file must contain a flat list of series-expanded ansatz elements whose total count matches the combined ansatz length; element ranges per leading singularity are sliced automatically using `lsOffsets` / `lsLengths` derived from `Length[lsConfigList]`.

#### Enabling the Mirror Stage

Add the `$MirrorInputFilesOverride` association to `run.wl`. Keys are ext types (`"e0"`, `"einf"`, `"e1"`); values are **lists of file paths**, one per leading singularity. The list length per ext must match `Length[lsConfigList]` (the number of leading singularities). The override is required because `config.wl` (loaded inside the engine) resets `$MirrorInputFiles` to `None`.

```mathematica
label = "fourloopI173";
order = 4;
yOrder = 5;

(* Mirror input files — enables the mirror solve stage (Stage 4).
   Keys are ext types (e0, einf, e1); values are lists of per-LS files.
   List length per ext must match the number of leading singularities
   (2 for this problem). Comment out or set to None to disable the mirror stage. *)
$MirrorInputFilesOverride = <|
  "e0"   -> {FileNameJoin[{rootDir, "data", "svansatzw8_e0_1.txt"}],
             FileNameJoin[{rootDir, "data", "svansatzw8_e0_2.txt"}]},
  "einf" -> {FileNameJoin[{rootDir, "data", "svansatzw8_einf_1.txt"}],
             FileNameJoin[{rootDir, "data", "svansatzw8_einf_2.txt"}]},
  "e1"   -> {FileNameJoin[{rootDir, "data", "svansatzw8_e1_1.txt"}],
             FileNameJoin[{rootDir, "data", "svansatzw8_e1_2.txt"}]}
|>;

parsed = ParseInput[runDir];
If[parsed === $Failed, Print["Failed to parse input."]; Exit[1]];

SolveIntegrandSystem[rootDir, label, parsed, order, yOrder];
```

Live example: [runs/fourloopI173/run.wl](runs/fourloopI173/run.wl)

#### What the Mirror Stage Does

1. For each of the 6 limits `{1, 6, 2, 3, 4, 5}` (configurable via `$MirrorLimits` in `config.wl`), loads the per-LS series files, combines them into a single 304-element list, and multiplies the leading-singularity prefactor (`addInZZ`) — unless `$MirrorMultiplyLSFactor = False`, in which case the factor is already in the input files.
2. Truncates in the natural expansion variable per limit type: `ptr=0` (e0/e0p) uses `{z,0,5},{zz,0,5}`; `ptr=1` (e1/e1p) uses `{z1,0,5},{zz1,0,5}` after shifting `z1=z-1, zz1=zz-1`; `ptr=2` (einf/einfp) uses `{z,Infinity,5},{zz,Infinity,5}`.
3. Substitutes the **mirrored** zrep (square-root signs swapped vs. standard `series_agent.wl`) to reach the opposite Riemann sheet, then series-expands in `{u,0,0},{Y,0,order}`.
4. Extracts linear equations in `c[_]` via `MonomialList`, audits the system (all coefficients must be rational, all variables must be `c[_Integer]`), merges with the partial system from Stage 3, and solves. If the full system fully determines all coefficients (free=0), exports `result.m` and `coeff_sol.m`.

#### Reference Run: fourloopI173

| Metric | Value |
|--------|-------|
| Leading singularities | 2 (simple + double pole) |
| Ansatz elements | 304 (135 odd + 169 even) |
| Standard solve (Stage 3) | fixed 221/304 (83 free remaining) |
| Mirror solve (Stage 4) | fixed additional 83 → 304/304 (free=0) |
| Mirror equations | 1658 (from 6 limits) |
| Partial equations | 329 |
| Total system | 1987 equations |
| Solved | 304/304 (free=0) — FULLY SOLVED |
| Stage 4 time | ~26 minutes |

---

## `input.wl` Patterns

### Pattern 1: Single Integrand, Simple Leading Singularity

The most common case: one integrand, one leading singularity, one ansatz.

```mathematica
integrand = (x[4,7]*x[5,6]-x[4,5]x[6,7]-x[4,6]x[5,7])/
  (x[1,5] x[1,6] x[2,5] x[2,7] x[3,6] x[3,7] x[4,5] x[4,6] x[4,8] x[5,7] x[5,8] x[6,7] x[6,8] x[7,8]);

leadingsingularity = 1/((z-zz)*(1-u));

ansatz = Import[FileNameJoin[{DirectoryName[$InputFileName], "fourloopI41ansatz.m"}]];

OrderY = 4;
```

Live example: [runs/fourloopI41/input.wl](runs/fourloopI41/input.wl)

### Pattern 2: Multi-Component Integrand (integrandlist + coeff)

When the integrand has multiple tensor components, use `integrandlist` with a coefficient list `coeff`:

```mathematica
integrandlist = {
  (x[3,6] x[4,5]) / (x[1,5] x[1,6] x[2,5] x[2,6] x[3,5] x[3,6] x[3,7] x[4,5] x[4,6] x[4,7] x[5,7] x[6,7]),
  (x[3,5] x[4,6]) / (x[1,5] x[1,6] x[2,5] x[2,6] x[3,5] x[3,6] x[3,7] x[4,5] x[4,6] x[4,7] x[5,7] x[6,7])
};

coeff = {1, 1};

leadingsingularity = 1/(z-zz)/(1-v);

ansatz = Import[FileNameJoin[{DirectoryName[$InputFileName], "threeloophard2_ans.m"}]];

OrderY = 3;
```

Live example: [runs/threeloophard2/input.wl](runs/threeloophard2/input.wl)

Coefficients can be expressions in `x[i,j]`:

```mathematica
integrandlist = {int1, int2};
coeff = {1, -1/2*(x[1,2]x[3,4]+x[1,3]x[2,4])};

leadingsingularity = 1/(z-zz);

ansatz = Import[FileNameJoin[{DirectoryName[$InputFileName], "fourloopI42ansatz.m"}]];

OrderY = 4;
```

Live example: [runs/fourloopI42/input.wl](runs/fourloopI42/input.wl)

### Pattern 3: Multiple Leading Singularities (leadingsingularity list + ansatz list)

When the integrand has multiple leading singularities, provide lists:

```mathematica
integrand = (x[1,8]x[3,7]x[2,4])/(x[2,5]x[3,5]x[5,7]x[5,8]x[1,6]x[4,6]x[6,7]x[6,8]x[1,7]x[2,7]x[3,8]x[4,8]x[7,8]);

leadingsingularity = {
  1/(z-zz),
  (u-v-1)/(z-zz)^2
};

ansatz = {
  Import[FileNameJoin[{DirectoryName[$InputFileName], "svlistoddansatz_w8.m"}]],
  Import[FileNameJoin[{DirectoryName[$InputFileName], "svlistevenansatz_w8.m"}]]
};

OrderY = 4;
```

Live example: [runs/fourloopI173/input.wl](runs/fourloopI173/input.wl)

### Pattern 4: Double Pole Leading Singularity

```mathematica
integrand = ((x[5,6]*x[3,4] - x[3,6]x[4,5] - x[3,5]x[4,6])/
  (x[5,1]x[5,2]x[5,3]x[5,4]x[6,1]x[6,2]x[6,3]x[6,4]x[6,7]x[5,7]x[7,3]x[7,4]));

leadingsingularity = 1/(z-zz)^2;

ansatz = Import[FileNameJoin[{DirectoryName[$InputFileName], "threeloophard1_ans.m"}]];

OrderY = 3;
```

Live example: [runs/threeloophard1/input.wl](runs/threeloophard1/input.wl)

### Pattern 5: Triple Pole Leading Singularity

```mathematica
integrand = (x[1,4] x[2,3]) / (
  x[1,5] x[1,6] x[1,7] x[2,5] x[2,6] x[2,7] x[3,5] x[3,6] x[3,7] x[4,5] x[4,6] x[4,7]);

leadingsingularity = v/(z-zz)^3;

ansatz = Import[FileNameJoin[{DirectoryName[$InputFileName], "threeloopoddansatz.m"}]];

OrderY = 3;
```

Live example: [runs/threeloopI8/input.wl](runs/threeloopI8/input.wl)

---

## `input.wl` Reference

### Required Variables

| Variable | Type | Description |
|----------|------|-------------|
| `integrand` | expression | Rational function of `x[i,j]`. **Required unless** using `integrandlist`. |
| `integrandlist` | list of expressions | Multiple tensor components. Use with `coeff`. |
| `coeff` | list of expressions | Coefficients for each `integrandlist` component. |
| `leadingsingularity` | expression | Leading singularity in terms of `z`, `zz`, `u`, `v`. |
| `ansatz` | list (from `Import`) | Ansatz basis — a flat list of `I[z,...]` and `f[...]` elements. |
| `OrderY` | integer | Y expansion order. Usually 3 for 3-loop, 4 for 4-loop. |

### Optional Multi-LS Variables

| Variable | Type | Description |
|----------|------|-------------|
| `leadingsingularitylist` | list | Multiple LS expressions (use with `ansatzlist`). |
| `ansatzlist` | list of lists | One ansatz per LS. |

### `run.wl` Variables

| Variable | Value | Description |
|----------|-------|-------------|
| `label` | string | Run name, matches the directory name under `runs/`. |
| `order` | 3 or 4 | Boundary/solve expansion order. 3 for 3-loop, 4 for 4-loop. |
| `yOrder` | 4 or 5 | Series Y expansion order. 4 for 3-loop, 5 for 4-loop. |

### Active Run Directories (for reference)

```
runs/
├── threeloopI5/       single integrand, simple LS (1/((z-zz)(1-v)))
├── threeloopI8/       single integrand, triple pole LS (v/(z-zz)³)
├── threeloophard1/    single integrand, double pole LS (1/(z-zz)²)
├── threeloophard2/    multi-component integrand
├── fourloopI41/       single integrand, simple LS (1/((z-zz)(1-u)))
├── fourloopI42/       multi-component integrand with coeff
├── fourloopI117/      4-loop single integrand
├── fourloopI120/      4-loop single integrand
├── fourloopI144/      three leading singularities, period-resolved bootstrap
├── fourloopI163/      constrained bootstrap
├── fourloopI167/      weighted bootstrap
├── fourloopI169/      weighted bootstrap
├── fourloopI214/      four leading singularities, including a square-root prefactor
├── fourloopI233/      four leading singularities, period-resolved bootstrap
├── fourloopI246/      weighted bootstrap
├── fourloopI173/      multi-LS (odd + even ansatz)
└── fourloopI6t/       4-loop single integrand
```

---

## Output Files: `<label>.txt` vs `result.m`

Each run directory under `runs/<label>/` contains two distinct result files produced at different stages of the pipeline. They are **not** interchangeable — `result.m` is an intermediate per-leading-singularity output, while `<label>.txt` is the final assembled integral.

### Difference

| File | Produced by | Content | LS prefactor? | Status |
|------|-------------|---------|---------------|--------|
| `result.m` | Coefficient solving ([Skill 3](project_skills/coefficient_solving/SKILL.md)) | **List** `{result_1, result_2, ...}` — one pure transcendental expression per leading singularity, with the LS prefactor stripped away during series expansion | **No** (stripped) | Intermediate |
| `<label>.txt` | Result assembly ([Skill 5](project_skills/result_assembly/SKILL.md)) | **Single expression** — the full reconstructed integral `Sum_k [ leadingsingularity_k * result_k ]`, with the LS prefactor reattached | **Yes** (reattached) | **Final physical result** |

The output filename matches the run directory name, e.g. `runs/fourloopI41/fourloopI41.txt`.

### Relationship

```
<label>.txt  =  Sum_k [ leadingsingularity_k * result.m[[k]] ]  /.  {u -> z*zz, v -> (1-z)*(1-zz)}
```

- **Single-LS runs** (e.g. `fourloopI41`, `fourloopI120`): `<label>.txt = leadingsingularity * result.m[[1]]` with `u,v` replaced by `z,zz`
- **Multi-LS runs** (e.g. `fourloopI173` with 2 leading singularities): `<label>.txt = LS_1 * result.m[[1]] + LS_2 * result.m[[2]]` with `u,v` replaced by `z,zz`

Before export, the kinematic cross-ratios `u`, `v` in the leading-singularity prefactor are replaced by the complex variables `z`, `zz` via `u -> z*zz`, `v -> (1-z)*(1-zz)`, so that `<label>.txt` is expressed entirely in `z, zz` (matching the `I[z,...]` basis symbols).

### Why two files?

`result.m` preserves the per-LS decomposition, which is useful for inspecting each leading singularity's contribution separately and for debugging the solver. `<label>.txt` is the complete integral ready for physics interpretation — it is the expression that would be compared against direct integration or literature results.

### Regenerating `<label>.txt`

The assembly is a lightweight post-processing step that does not re-run the solver. The script scans every subdirectory of `runs/`: it **skips** runs without `result.m` (not yet successfully solved), and **assembles** (or renews) `<label>.txt` for every run that has `result.m`. Existing `<label>.txt` files are overwritten with refreshed content.

```bash
MathKernel -noprompt -script project_skills/result_assembly/assemble_results.wl
```

The script is idempotent — re-running it refreshes all previously assembled outputs and picks up any newly solved runs without touching unsolved ones.

See [project_skills/result_assembly/SKILL.md](project_skills/result_assembly/SKILL.md) for the full assembly recipe and verification checklist.

---

## Ancillary Files for the Manuscript (`anc/`)

The `anc/` subfolder collects the ancillary files of the paper [arXiv:2607.11645](https://arxiv.org/abs/2607.11645). It contains the Mathematica input used to generate and display the results presented in the manuscript — the three-loop and four-loop integral bases, analytic results for the integrals analysed in the main text, and their numerical checks.

### Integral Bases

| File | Content |
|------|---------|
| `3Loop_int_basis.m` | The **15-element three-loop integral basis** used in the paper — a list of `{denominator, numerator}` pairs in the dual coordinates `x[i,j]` (same convention as `leadingsingularity/threeloopint.m`) |
| `4Loop_int_basis.m` | The **412-element four-loop integral basis** used in the paper, in the same `{denominator, numerator}` format (same convention as `leadingsingularity/fourloopint.m`) |

### Analytic Results

The [ancillary index](anc/README.md) lists all bootstrapped integrals, finite remainders and auxiliary functions, with the Maple loader and Wolfram argument conventions.

| File | Content |
|------|---------|
| `3Loop_integral_insvmpl.m` | Analytic results of the three-loop integrals expressed in the svMPL basis (`I[z, ...]` and `f[...]` symbols) |
| `4Loop_integral_results_by_hyperlog.m` | Analytic results of the four-loop integrals obtained by direct integration with the Maple package **Hyperlogprocedures**, including their ε-dependence |
| `fourloopI117.txt`, `fourloopI120.txt`, `fourloopI173.txt`, `fourloopI176.txt`, `fourloopI181.txt` | Bootstrap results for individual four-loop integrals analysed in the main text — one file per integral, in the same single-expression `z`, `zz` format as the `<label>.txt` output of the corresponding runs under `runs/` |

### Notebook and Identity System

| File | Content |
|------|---------|
| `integral_basis&partial_results.nb` | The main Mathematica notebook: displays the integral bases and partial results in a readable form, generates the **magic identities, symmetry identities and Gram identities** for three and four loops, and performs the numerical checks of the analytic results |
| `sysgram.m` | The four-loop **Gram-identity system** — a large list of linear relations among the basis integrals `I4[k][{σ}]` with permuted external legs `σ`, with rational-function coefficients in `z`, `zz` |

The notebook itself points back to this repository (`https://github.com/windfolgen/svbwalkthrough.git`) for the detailed bootstrap workflow, and its sections mirror the pipeline: helper functions (`drawGraph`, `GraphReduce`, the multi-leg vertex differential equation) followed by worked three-loop and four-loop examples.


## I163, I167, I169 and I246

The examples fall into the following workflow groups. The original run
scripts and calculation bodies retain their existing behavior.

| Examples under `runs/` | Workflow selected by `input.wl` | Additional modules and constraints |
|---|---|---|
| `threeloopI5`, `threeloopI8`, `threeloophard1`, `threeloophard2`, `fourloopI41`, `fourloopI42`, `fourloopI117`, `fourloopI120`, `fourloopI173`, `fourloopI6t` | Original workflow; no new `BootstrapMethod` selection | Existing boundary, series and coefficient agents, with the existing optional mirror stage where configured |
| [`fourloopI163`](runs/fourloopI163/README.md) | `"Constrained"` | Shared orbit/profile/constraint modules; crossing-symmetric basis, cancellation of spurious poles and logarithms on the diagonal and unit circle, and channel OPE data through weighted orders 2, 4 and 6 |
| [`fourloopI167`](runs/fourloopI167/README.md) | `"Weighted"` | Shared weighted boundary/series modules and exact constraint solver; crossing, maximal logarithms and channel OPE data through weighted orders 4 and 6, using the registered I167 = I246 identity |
| [`fourloopI169`](runs/fourloopI169/README.md) | `"Weighted"` | The same shared modules, with crossing, cancellation of spurious singularities on the diagonal and unit circle, channel OPE data through weighted orders 4 and 6 and deeper logarithm checks |
| [`fourloopI246`](runs/fourloopI246/README.md) | `"Weighted"` | The same shared modules, with crossing, maximal logarithms and channel OPE data through weighted orders 4 and 6 matched to the I246 graph |

All four new examples retain the standard `input.wl`, ansatz, `run.wl`,
`coeff_sol.m`, pure-numerator `result.m` and assembled `<label>.txt` layout.
Run them through the usual entry point, for example:

```sh
wolframscript -file runs/fourloopI163/run.wl
```

Both new modes feed the shared
[`constraint_agent`](constraint_agent/workflow.wl) and
[`solve_agent/constrained_solve.wl`](solve_agent/constrained_solve.wl).
Profiles supply the integral-specific data; the shared algorithms have no
integral-number branches. The runs reuse certified graph-boundary and function
series data, reconstruct equations, solve unknown coefficients and verify every
row. They do not read saved coefficient solutions to perform the solve.

These extensions are distinct from the alternative direct $z,\bar z$ matching
procedure documented in the series-expansion section above. See the
[extension guide](series_agent/WEIGHTED_BOOTSTRAP.md) for module interfaces and
how to add profiles, the [integration record](REVIEW.md) for scope and limits,
and the [regression instructions](tests/bootstrap/README.md) for validation.
