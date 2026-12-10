# Four-cut bootstrap of $R_{260}$

The signed remainder in the original basis is

$$
R_{260}(u,v)=uI_{260}(u,v)-I_{168}(u/v,1/v)-vI_{168}(v,u).
$$

## Leading singularities and the function ansatz

Write $s_{ij}=(x_i-x_j)^2$, $a=s_{58}s_{67}$, $b=s_{57}s_{68}$ and $c=s_{56}s_{78}$. After removing the common external factor, subtracting the two ladder squares from $uI_{260}$ gives $a/(bc)-1/b-1/c=(a-b-c)/(bc)$. Combining this difference with the known scalar, square-fishnet and $I_{214}$ terms gives the reduced graph $M$.

The measured leading singularities of $M$ span four rational prefactors. Inversion $C$ of both endpoints exchanges them in pairs, leaving two pure svMPL functions $F$ and $G$ to determine from the graph OPE and regularity. Writing $d=z-\bar z$, the ansatz is

$$
M=\mathfrak{l}_3 F+\mathfrak{l}_4 C(F)+\mathfrak{l}_5 G+\mathfrak{l}_6 C(G),
$$

with $(\mathfrak{l}_3,\mathfrak{l}_4,\mathfrak{l}_5,\mathfrak{l}_6)=(v/[d(u-1)],uv/[d(u-1)],v/[d(v-1)],uv/[d(u-v)])$. Let $P_v$ be the pure function multiplying $v/[d(v-1)]$ in $I_{214}$. The original reconstruction uses $G=2P_v$ and fits $F$. An independent fit allows both functions to vary and recovers the same pair within the specified svMPL space. In the native chart $F$ is the exchange-odd projection of a seed containing 1,162 weight-eight words, 166 weight-five words multiplied by $\zeta_3$, and the term $-848\zeta_3^2 I[z,0,1,0]$. [Maple formula for the remainder](../../anc/fourloopR260.mpl) · [Original integral](../../anc/fourloopI260.mpl)

The four prefactors exhaust every clean start containing eight exterior propagators. This includes all clean starts on twelve or more distinct original propagators. A clean start means that the selected divisors meet transversely at a generic point of the component and that no further polar divisor contains it. The remaining contour classes include starts with only seven exterior propagators and nontransverse intersections. [Cut proof and its scope](../../docs/svMPL-four-loop-bootstrap.pdf)

Within two independent copies of the 1,648-dimensional period-free svMPL space, the graph and regularity equations have full joint rank. At the final stage the fitted functions match all 290 available graph values modulo 1,000,003 and all 139 available modulo 1,000,033. The selected graph minor is nonsingular at both primes. Higher-weight inputs held fixed, there is also no homogeneous deformation in any of the three explicit-period spaces tested. Global completeness of the prefactors and words, and a rational verification of every inhomogeneous high-spin value, remain open. [Independent fit of both functions](independent/README.md)

On a common rational cut, the reduced graph $M$ has residue $\mathfrak{l}_5/24$ and $I_{214}$ has residue $\mathfrak{l}_5/48$. [Shared-contour calculation](independent/README.md#shared-rational-cut)

With the released $F$ and the $P_v$ shapes held fixed, the coefficients of the cubic and quartic OPE logarithms at radial order two fix the native and crossed normalizations independently to two. The two residuals have spin zero. Four held-out Euclidean boundary evaluations test the resulting signed graph. A fixed-$u$ differential equation for the uncut reduced graph eliminates the thirteen-propagator sector. The svMPL expression obeys the required diagonal boundary condition. Equality of the integrated source with the derivative of the bootstrapped expression remains open. [Differential identity and independent boundary tests](differential/README.md)

## Reproduce the coefficient and boundary checks

Run from the repository root with Python 3.10 or later, NumPy, SciPy and python-flint.

~~~sh
python runs/fourloopR260/weight_eight/bootstrap.py
OPENBLAS_NUM_THREADS=1 python runs/fourloopR260/weight_eight/verify.py
python runs/fourloopR260/periods/verify.py
python runs/fourloopR260/check_boundaries.py
python runs/fourloopR260/independent/check_shared_cut.py
OPENBLAS_NUM_THREADS=1 python runs/fourloopR260/independent/verify.py
~~~

- The **weight-eight fit** starts with 1,356 pivots from the light-cone and angular constraints. Eliminating them leaves 292 directions for the radial conditions. Solving at both primes and lifting to rational numbers reproduces the published function in all 92,885 ordinary product-word coordinates. The solve and the archived fit use different independent subsets of the 4,609 generators. The `ope_*.npz` files contain the kinematic equations in pivot form and the remaining radial equations. Their row labels give the log power, pole or graph constraint, radial degree, and row within that block. Exact substitution in the sparse rational light-cone table checks all 3,772 coordinates of the full generator list.
- The **function-space check** verifies 2,961 rational dependencies among the 4,609 generators and a nonzero rank-1,648 minor. The nonzero holomorphic length-eight coordinates recover all 1,162 coefficients of the native ancillary seed. The **period check** combines the fitted lower-weight seeds with the periods induced by weight eight in four external charts. [Period coefficients and fit record](fit.json)
- The **independent OPE check** compares frozen predictions for the reduced graph $M$ with graph coefficients reserved for this comparison. It tests the cubic logarithm at radial degree 21 and the quartic logarithm at degrees 25–28 in both channels. It also tests original-channel $\zeta_3\log^2 U$ at degrees 21–24. All 182 distinct angular coefficients agree modulo 1,000,003. The 102 repeated at 1,000,033 also agree. The formula digest identifies the PDF attachment named `R260HighLogs.mpl`. [Predictions and graph coefficients by degree and spin](boundary.json)

## Euclidean benchmarks

Each graph error below is the standard error over 32 independent scrambled Sobol sequences of $2^{20}$ points. At each point the signed and original graphs use the same scrambles. The original graph uses its own numerator. [Per-scramble data and crossed $I_{168}$ values](euclidean/graph.json)

| $(u,v)$ | Analytic $R_{260}$ | Direct signed graph | Analytic $I_{260}$ | Direct original graph |
|---|---:|---:|---:|---:|
| $(0.3,0.4)$ | −75.30492809 | $-75.30377\pm0.00698$ | 196.87494444 | $196.87992\pm0.01629$ |
| $(0.6,0.8)$ | −87.93492298 | $-87.94000\pm0.00645$ | 106.65808202 | $106.66210\pm0.00460$ |
| $(1/16,13/16)$ | −208.26753138 | $-208.31055\pm0.07049$ | 991.09211143 | $991.16286\pm0.13797$ |

To recompute the analytic $R_{260}$ values, use SymPy, mpmath and a C++17 compiler in addition to NumPy and SciPy. The evaluator converts the stored ordinary expansions into radial differential equations, continues the crossed $I_{214}$ primitive on two detours and checks their agreement. It also evaluates $R_{168}$ independently at its two comparison points.

~~~sh
OPENBLAS_NUM_THREADS=1 python runs/fourloopR260/euclidean/verify.py
~~~

<a id="where-the-gram-determinant-enters"></a>

## Independent check of the crossed-channel OPE of $I_{260}$

The Gram identity gives an exact alternative expansion of $I_{260}$ in 214 ordered integrals. Of these, 102 contribute to the leading quartic logarithm in the crossed channel. Their sum reproduces all eight harmonic-polylogarithm coefficients of $[U\log^4 U]I_{260}(V,U)$, where $U\to0$ and $Y=1-V$ is the angular variable. This checks the coefficient of the bootstrapped integral independently of the fit.

The explicit determinant calculation uses equation 540 (one-based) of the four-dimensional [Gram system](../../anc/sysgram.m). In conformal embedding space seven position vectors have a singular Gram matrix. The published system expresses the expanded distance identities in ordered integrals. Take `Get["anc/sysgram.m"][[540]]` as a zero relation, identify equivalent external orderings using the graph symmetries and magic identities, and multiply each ordered integral by $N_p=s_{p(1)p(3)}s_{p(2)p(4)}$, where $s_{ij}=(x_i-x_j)^2$. The coefficient of native $I_{260}$ is then $-2u(1+u-2v)/v$. Multiplying the equation by $-v/[2u(1+u-2v)]$ and moving the other terms across gives $I_{260}$ as a sum of 214 ordered integrals at generic kinematics. The raw relation has 279 distinct ordered terms. The source determinant vanishes pointwise on the symmetrized densities. The 214-term formula also uses identities between **integrated** graphs. The Wolfram expression `bI260FromGram[f,u,v]` takes `f[k,p,u,v]` to be the normalized graph of index `k` in ordering `p`. [Complete normalized right-hand side](gram_row_540.m)

A separate integral identity uses a specific mixed minor. Set $G_{ij}=X_i\cdot X_j=s_{ij}$ in embedding coordinates. On the 18-propagator graph $I_{284}^{2314}$, insert $\det G_{(2,3,4,5,8,6),(1,2,3,5,8,7)}$ in the numerator, with the same external normalization on every term. Reflecting $X_6$ through the span of $X_2,X_3,X_4,X_5,X_8$ preserves its propagators and reverses the determinant. Its integral thus vanishes. This is a six-by-six minor whose vanishing requires integration. Expanding it gives a separate 87-term relation involving $I_{260}$ and the finite auxiliary graphs.
