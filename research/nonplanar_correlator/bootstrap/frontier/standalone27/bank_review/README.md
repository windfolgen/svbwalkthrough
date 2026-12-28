# Checking the nonplanar integral bank

Start with the [numerical index](../../../../build/full_solutions/README.md). The [catalogue](../../../../build/full_solutions/catalogue.json) connects each graph to its formula, summary, optional grade archive and benchmark rows. The [survey](../../../all_122_ls_v3_complete.json) fixes the 122 indices. The graph exponents for independent numerical tests come from [basis.json](../../../../sources/basis.json).

## Quick verification

Run these commands from this directory with Python 3.10 or later and assertions enabled.

~~~bash
python3 check_bank.py
python3 check_bank.py --export work/maple_local
~~~

The first command uses only the standard library. It checks coverage, all source hashes, grade decompression, literal Maple imports, point coordinates, numerical tolerances and signed errors. It checks the saved replay results. Use the calculation below to regenerate them.

The second command writes a **new directory** of Maple sources. It resolves the twenty literal `read` instructions against that directory. The bank retains the original paths, including historical references to research logs outside this package. Load HyperlogProcedures 0.8 with `z` and `zz` unassigned. Load I231 before its evaluation helper. The I53 file contains a bare expression to pass to `Convert` after reading it as text.

The [support files](support/) are unmodified copies. I284 uses five sources from `research/planar_correlator_table/manuscript_svmpl/build`. The I53 expression for I361 comes from `bootstrap/frontier/wave_upgrade/results`. The I26 and I29 formulas come from the elliptic release's `anc` directory. These support files are excluded from the graph count.

## Reproducing the calculations

The review used Python 3.12, python-flint 0.9, SymPy 1.14, NumPy 2.5, SciPy 1.18, Maple 2023, HyperlogProcedures 0.8 and the Trillo v0 interface. Set `MAPLE` and `TRILLO` to their executable paths and `HYPERLOG_DIR` to the directory containing `HyperlogProcedures` if the workstation defaults differ. Use a fresh work directory for a new run. The numerical integrations reuse matching files already in `work/mc`. These commands use Bash, GNU timeout and a per-process virtual memory cap in KiB. Run the larger Maple jobs sequentially.

~~~bash
set -e
ulimit -c 0
ulimit -Sv 8200000
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
mkdir -p work/tmp
export TMPDIR="$PWD/work/tmp"
python3 native.py work/native
python3 compare.py work/compare.json
python3 load_maple.py
python3 radial.py work/radial
python3 kernels.py work/kernels
python3 maple.py work/batch 146 57 269 182 257 217
python3 rays.py work/maple 34
for k in 0 1
do
    python3 rays.py work/maple "$k" 22 1
    python3 rays.py work/maple "$k" 32 2
done
python3 repeat.py 137,0,400000,0 146,0,400000,0 269,0,400000,0 269,1,400000,0 \
                  285,0,400000,0 285,1,400000,0 346,1,400000,0 361,0,400000,0
python3 catalogue.py work work/stage
~~~

The last step writes a candidate index and catalogue to `work/stage`. Compare numerical results within tolerance. Maple can return different tiny imaginary residuals on successive runs. Trillo sampling errors are estimates, and the sampling runs are separate from the algebraic checks.

## What was tested

1. [Native words](native.py) regenerates coefficients from 3,113 triangular systems, checks adjacent wedges exactly with [tensor272.py](../tensor272.py) and projects by residues at fixed `zz`. There are 8,855,340 nontrivial wedge groups. Of the 122 grade archives, 120 supply differential systems, I257 supplies native words without systems, and I146 supplies projected words only. The legacy internal IDs 9111 and 9132 refer to I111 and I132.
2. [Maple comparison](compare.py) reconstructs the graded numerators, period terms and prefactors from the stored data. It includes the separate weight-seven terms and I240's additional grade. [Maple loading](load_maple.py) checks that the exported files define the expected names and that the helper sources load in the required order.
3. [Radial continuation](radial.py) evaluates the native differential systems with a power-log series at the origin and successive Taylor expansions on two deformed contours. The truncation orders are 37 and 42. Explicit legacy weight-seven addends use Maple. [Full numerator evaluation](maple.py) covers I146, I257 and the factorized I269, with I57, I182 and I217 as controls. [Ray integration](rays.py) uses the I33 and I34 kernels, including a transformed HPL expansion for I34. Its 80- and 120-node results agree within 10⁻¹⁰. The difference from the stored 22-node I34 values is retained.
4. [Differential kernels](kernels.py) reconstructs I145 with its archived finite-start term at cutoffs 1,250 and 12,000. It regenerates the I26 scalar series from K145 and integrates along fixed imaginary part of 1/z. I58 uses the 161 ζ(7)/4 boundary constant and the new I145 values. The two runs use 32 and 44 nodes for I58.
5. [Assembly](assembly.py) checks graph values using the stored child integrals and transformations. For I258 the I34 crossings are taken from I148. [Direct integrations](repeat.py) repeat all six stored points with absolute deviations of at least three quoted errors and two additional points flagged in earlier investigations. Seeds and input hashes are recorded with each repeat.

For a stored formula value F and complex replay R the comparison scale is `abs(R-F)/max(1,abs(F))`. The catalogue separates formula values from recombined graph totals. Its `recorded_checks` list refers to the original summaries. The review did not refit each OPE system or recompute every child integral and boundary constant. Exact coefficient agreement, numerical agreement and ansatz completeness are distinct claims.
