# Earlier Local Gram & Factorized Reductions (`I329`, `I345`, `I347`, `I357`)

This directory promotes the four nonplanar four-loop basis integrals from the 12-integral "earlier local / Gram-reduced" class (`I26, I29, I110, I112, I113, I117, I120, I142, I329, I345, I347, I357`) that were not previously stored under [`anc/`](../../../../anc/README.md), ensuring that all **269 / 269** basis integrals of the finite four-loop nonplanar $\mathcal{N}=4$ SYM correlator are self-contained inside this repository.

All four expressions are in the **canonical `anc/4Loop_int_basis.m` `(u, v)` external-leg ordering** and reduce exactly to finite `HyperlogProcedures` integrals in `anc/4Loop_integral_results_by_hyperlog.m`.

## Files

| Integral(s) | Files | Description & Verification |
|---|---|---|
| **$I_{329}, I_{345}, I_{357}$** | [`I329_I345_I357.mpl`](I329_I345_I357.mpl) · [`I329_I345_I357.json`](I329_I345_I357.json) | Exact linear Gram/reflection identities expressing $I_{329}, I_{345}, I_{357}$ over **63** direct finite hyperlogarithm basis integrals (`63/63` in `anc/4Loop_integral_results_by_hyperlog.m`). Verified against canonical direct-graph Trillo Monte Carlo at $(0.3, 0.4)$ ($z = -0.22, -0.52, +0.21$) and $(0.6, 0.8)$ ($z = -0.71, -0.30, +0.64$). |
| **$I_{347}$** | [`I347_factorized_maple.txt`](I347_factorized_maple.txt) · [`I347_factorized_svmpl.m`](I347_factorized_svmpl.m) · [`I347_in_known_integrals_reduced.m`](I347_in_known_integrals_reduced.m) | Exact linear Gram identity over **13** direct finite hyperlogarithm basis integrals (`13/13` in `anc/4Loop_integral_results_by_hyperlog.m`) together with its compact factorized svMPL form in both Maple (`HyperlogProcedures 0.8`) and Wolfram Language syntax. Verified against canonical direct-graph Trillo Monte Carlo at $(0.3, 0.4)$ ($z = -0.36$) and $(0.6, 0.3)$ ($z = -0.29$). |

## Usage

- **Maple (`HyperlogProcedures 0.8`):** Keep `z` and `zz` unassigned, load `HyperlogProcedures`, and read `I329_I345_I357.mpl` (or parse `I347_factorized_maple.txt`). Convert moving letters (`zz`, `1/zz`) to ordinary hyperlogarithms symbolically before point evaluation.
- **Wolfram Language:** Load `I347_factorized_svmpl.m` (or the basis-reduction formula `I347_in_known_integrals_reduced.m`) with `Get` while keeping `z, zz` and formal `I[...]` / `f[...]` symbols unassigned.
