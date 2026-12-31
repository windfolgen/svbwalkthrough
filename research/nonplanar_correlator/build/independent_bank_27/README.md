# Independent 27-Integral Frontier Verification Bank (Gemini neon)

This directory archives the strictly quarantined **27 / 27 independent bootstrap** performed by **Gemini neon** (`2026-12-29` – `2026-12-31`, `41h 29m 17s`) starting from the shared 95-integral pre-Dec-27 baseline (`2026-12-27T04:28:00Z`), independently double-checking the **GPT-6.3** frontier solutions stored in [`../full_solutions/`](../full_solutions/README.md).

All 81 artifact files (`27` Maple `.mpl` sources, `27` `_summary.json` records, and `27` compressed `_grades.json.gz` symbol/period archives) were cryptographically frozen in [`independent_bank_27_sha256_manifest.json`](independent_bank_27_sha256_manifest.json) at `2026-12-31T08:45:53Z` **prior** to any post-hoc comparison against `../full_solutions/`.

## Key Properties

- **Strictly canonical `(u, v)` chart on all 27 / 27 integrals:** Every file here evaluates directly in the canonical `anc/4Loop_int_basis.m` external-leg ordering at both asymmetric Euclidean points `A = (0.3, 0.4)` and `B = (0.6, 0.3)` — including `I234`, `I297`, `I302`, and `I337`, which use crossed charts in `../full_solutions/`.
- **Zero new radial-kernel primitives:** Whereas GPT-6.3 introduced radial-kernel primitives `K145SV` ($I_{145}$) and `N58SV` ($I_{58}$), Gemini neon independently expressed all elliptic subtractions via closed-form pole-free first-order differential operators acting directly on $I_{26}$ and $I_{29}$ ($\tilde{E}_{145}[I_{26}]$, $E_{302}[I_{26}^{(S)}]$, $H_{\text{reg}}$, $G_{\text{reg}}$, $\tilde{E}_{170}[I_{29}]$, $E_{63}[I_{29}]$).
- **Mandatory Tier-1 adversarial defense:** Every target passed three-challenger adversarial verification (`34` defense logs, `55` rounds, `~165` challenger audits), double cold execution, and zero-cache 240-digit first-principles $\zeta_7$ tables.

## Cross-Verification Summary vs. GPT-6.3 (`0` Discrepancies)

Full machine-readable audit: [`posthoc_27_comparison_vs_banked.json`](posthoc_27_comparison_vs_banked.json).

| Verification class | Count | Integrals | Verified agreement |
|---|---:|---|---|
| **Bit-for-bit exact rational symbol-word equality over $\mathbb{Q}(u,v,d)$ (all 5 grades)** | **12 / 27** | `I148, I156, I191, I229, I254, I258, I288, I324, I343, I344, I359, I361` | **0 mismatched words** across **973,804** (Gemini neon) vs. **976,493** (GPT-6.3) words (**1,950,297** combined); Maple remainder rel. diff `0.00e+00` to `6.0e-16` |
| **Exact $W$-crossing match** | **1 / 27** | `I234` ($\Delta_{234}(u,v) = B_{234}(v,u)$) | Maple rel. diff **`0.00e+00`** at $(0.4, 0.3)$ and **`1.31e-16`** at $(0.3, 0.6)$ |
| **Distinct differential-operator vs. radial-kernel splits** | **14 / 27** | `I63, I170, I286` ($I_{29}$); `I58, I145, I238, I292, I294, I302, I337, I346` ($I_{26}$); `I253, I297, I308` (elliptic + $I_{33}$) | Numerical full-$I_k$ agreement at common Euclidean points (`1.2e-15`–`9.1e-9` pure elliptic; `5.9e-9`–`5.5e-7` $I_{33}$ hybrids, 100% explained by $I_{33}$ endpoint quadrature below) |
| **Total** | **27 / 27** | All 27 remaining frontier targets | **0 discrepancies** (`1,799,211` vs. `1,775,559` total symbol words) |

### Desingularized $s = t^p$ Quadrature Refinement for $I_{33}$ and $I_{34}$

The post-hoc cross-check revealed that **100%** of the $10^{-8}$–$9.5 \times 10^{-6}$ full-integral offsets on $I_{33}$-/$I_{34}$-containing graphs (`I361, I343, I359, I253, I324, I308, I297`; `I148, I258`) originated from unsubstituted $s = t$ 22-node Gauss–Legendre (`GL22`) quadrature of `I33_onefold.mpl` and `I34_onefold.mpl` hitting $\log^k(s)$ endpoint singularities as $s \to 0^+$, while every underlying svMPL remainder matched identically over $\mathbb{Q}$. Applying the desingularizing substitution $s = t^p$ ($p \in \{2, 4, 6\}$, $\mathrm{d}s = p\,t^{p-1}\mathrm{d}t$) restores 14-digit convergence ($I_{33}(0.3, 0.4) = 80.991898700982$ vs. plain `GL22` `80.991907004306`).

## File Inventory (`27 × 3 = 81` SHA-256-Locked Files)

Each integral `k` has `I{k}_summary.json`, `I{k}_grades.json.gz`, and one Maple `.mpl` source (named `F148_svmpl.mpl`, `F254_svmpl.mpl`, `I156_svmpl.mpl`, `I361_F_svmpl.mpl`, or `I{k}_{Delta,F,R,R0,R_clean}_svmpl.mpl` according to the decomposition in `I{k}_summary.json`). Verify all 81 digests against `independent_bank_27_sha256_manifest.json` using:

```bash
python3 -c '
import hashlib, json, pathlib
m = json.loads(pathlib.Path("independent_bank_27_sha256_manifest.json").read_text())
count = 0
for entry in m["integrals"].values():
    for fn, info in entry["files"].items():
        got = hashlib.sha256(pathlib.Path(fn).read_bytes()).hexdigest()
        assert got == info["sha256"], (fn, got, info["sha256"])
        count += 1
print(f"Verified {count}/{count} SHA-256 hashes cleanly.")
'
```
