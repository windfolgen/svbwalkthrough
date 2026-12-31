(*===========================================================================*)
(*  Leading Singularity Package (Extended Edition)                           *)
(*                                                                           *)
(*  PURPOSE                                                                  *)
(*  Computes leading singularities of planar and nonplanar multi-loop        *)
(*  conformal integrands via the method of maximal cuts, extended with:      *)
(*    1. Derivative-Residue Leading Singularities (weight-drop prefactors    *)
(*       DeltaW >= 1 from uncancelled higher poles via covariant CP^3+Q5     *)
(*       residues, 5-point conformal inversion, and hidden 2-loop Motif A/B  *)
(*       double-pole subgraphs).                                             *)
(*    2. Degree >= 5 Vertex Cutting (arXiv:2607.11645 Sec. 2.1.2):           *)
(*       - Direct & Deferred 7-Point Gram Identity solver (det G_7 = 0 and   *)
(*         2-box-root duality in pure V2[x[a,b]] algebra), including         *)
(*         mid-calculation unsolved-ratio resolution;                        *)
(*       - Exact 6D Embedding-Space Chart solver (3-pin curves, 2-pin        *)
(*         surfaces, 6D box roots, rational/algebraic LS, and elliptic       *)
(*         quartic j-invariant detection) for all-degree >= 5 topologies.    *)
(*    3. Canonical branch deduplication, duplicate square-root merging,      *)
(*       general polynomial numerator support, and bounded substep timeouts  *)
(*       for fast, reliable batch evaluation.                                *)
(*                                                                           *)
(*  ENTRY POINTS                                                             *)
(*  - LeadingSingularities[integrand, opts]                                  *)
(*      Backwards-compatible human-facing driver. Returns the list of        *)
(*      weight-preserving (DeltaW = 0) leading singularities by default      *)
(*      (or the full structured Association with "ReturnByWeightDrop"->True  *)
(*      or "outputlevel" -> 3).                                              *)
(*  - LeadingSingularitiesExtended[integrand, opts]                          *)
(*      Convenience wrapper returning the full structured Association        *)
(*      including all DeltaW >= 0 prefactors, algebraic LS, and elliptic     *)
(*      channels.                                                            *)
(*  - LeadingSingularityAssist[integrand, opts]                              *)
(*      AI/automation wrapper capturing all diagnostics + structured         *)
(*      DeltaW >= 0 leading singularities, higher-pole motifs, degree-5      *)
(*      metadata, algebraic LS, and elliptic channels in a single pass.      *)
(*===========================================================================*)


(* ========================================================================= *)
(*  SECTION 1: POSITION-SPACE ALGEBRA & CORE UTILITIES                       *)
(*  (Preserved directly from original LeadingSingularity.wl + extensions)    *)
(* ========================================================================= *)

(* The position coordinates *)
Unprotect[x];
ClearAll[x];
x[a_, a_] := 0;
x /: x[a_] - x[b_] := x[a, b];
x /: x[a_, b_] - x[c_, b_] := x[a, c];
x /: x[a_, b_] - x[a_, c_] := x[c, b];
x /: x[a_, b_] + x[b_, c_] := x[a, c];
x /: x[a_, b_] + x[c_, a_] := x[c, b];
x[a_, b_] /; (! OrderedQ[{a, b}]) :=
    Signature[{a, b}]*x[Sequence @@ (Sort[{a, b}])];
Protect[x];

Unprotect[V, VD, V2, SD];
ClearAll[V, VD, V2, SD];
SetAttributes[VD, Orderless];
V /: V[a_]*V[b_] := VD[a, b];
V /: Power[V[a_], n_ /; (EvenQ[n])] := Power[V2[a], n/2];
V[Times[n_, x[a__]]] := Times[n]*V[x[a]];
VD[0, a_] := 0;
VD[a_, a_] := V2[a];
VD[a_, b_] /; (b =!= a) :=
    If[MatchQ[Evaluate[(a - b)], x[__] | -x[__]],
        -1/2*(V2[a - b] - V2[a] - V2[b]),
        If[MatchQ[Evaluate[(a + b)], x[__] | -x[__]],
            1/2*(V2[a + b] - V2[a] - V2[b]), SD[a, b]]];
V2[0] := 0;
V2[-a_] := V2[a];
Protect[V, VD, V2, SD];

ClearAll[ShowV2];
ShowV2[exp_] := exp /. {HoldPattern[V2[x[a_, b_]]] :>
    \!\(\*SubsuperscriptBox[\(x\), \(a, b\), \(2\)]\)};

ClearAll[PerfectSquareOut]; (* split the perfect square out of a square root *)
PerfectSquareOut[expr_] := Module[{exp, list, sl = {}, nsl = {}},
    exp = expr // Factor;
    If[exp === 0, Return[{1, 0}]];
    If[Head[exp] === Power,
        If[MatchQ[exp, Power[_, _?EvenQ]],
            Return[{exp /. {Power[z_, n_] :> Power[z, n/2]}, 1}],
            Return[{exp /. {Power[z_, n_] :> Power[z, Quotient[n, 2]]},
                    exp /. {Power[z_, n_] :> z}}]]];
    If[Head[exp] === Times, list = List @@ exp, Return[{1, exp}]];
    Do[
        If[MatchQ[list[[i]], Power[_, _]],
            AppendTo[sl,
                list[[i]] /. {Power[z_, n_] :> Power[z, Quotient[n, 2]]}];
            AppendTo[nsl,
                list[[i]] /. {Power[z_, n_] :> Power[z, Mod[n, 2]]}],
            If[NumericQ[list[[i]]], AppendTo[sl, Sqrt[list[[i]]]],
                AppendTo[nsl, list[[i]]]]
        ], {i, 1, Length[list]}];
    Return[{Times @@ sl, Times @@ nsl}];
];

(* --- Internal algebraic & formatting helpers --- *)
ClearAll[
    $LSQuiet, lsPrint, StripNumeric, FactorToList, FastPSO,
    VarsOfVertex, NbrsOfVertex, MergeDuplicateSqrts,
    LSUVRules, ToUVD, ToZZ, ZZToUVD, ZZToV2Format,
    RationalizeSqrtExpr, CanonicalizeLS, NormalizePrefactorSign,
    PrefactorBasis, CanonicalBranchKey, DeduplicateBranchList
];

$LSQuiet = False;
lsPrint[args___] := If[! TrueQ[$LSQuiet], Print[args]; Null, Null];

StripNumeric[list_List] := DeleteCases[list, _?NumericQ];

FactorToList[expr_] := Module[{f = Factor[expr]},
    If[f === 0, Return[{0}]];
    If[NumericQ[f], Return[{}]];
    If[Head[f] === Times, StripNumeric[List @@ f], {f}]
];

(* Fast perfect-square extraction for rational expressions (including exact rational numbers!) *)
FastPSO[expr_] := Module[{f, num, den, sq = 1, nsq = 1, cn, cd, sn = 1, sd = 1, rn = 1, rd = 1, sgn = 1},
    f = Factor[expr];
    If[f === 0, Return[{1, 0}]];
    num = Numerator[f]; den = Denominator[f];
    Do[
        If[IntegerQ[p[[1]]] && OddQ[p[[2]]],
            cn = p[[1]]; If[cn < 0, sgn *= -1; cn = -cn];
            Do[sn *= fi[[1]]^Quotient[fi[[2]], 2]; rn *= fi[[1]]^Mod[fi[[2]], 2], {fi, FactorInteger[cn]}];
            sq *= p[[1]]^Quotient[p[[2]], 2] * sn;
            nsq *= rn; sn = 1; rn = 1,
            sq *= p[[1]]^Quotient[p[[2]], 2];
            If[OddQ[p[[2]]], nsq *= p[[1]]]
        ];
    , {p, FactorList[num]}];
    Do[
        If[IntegerQ[p[[1]]] && OddQ[p[[2]]],
            cd = p[[1]]; If[cd < 0, sgn *= -1; cd = -cd];
            Do[sd *= fi[[1]]^Quotient[fi[[2]], 2]; rd *= fi[[1]]^Mod[fi[[2]], 2], {fi, FactorInteger[cd]}];
            sq /= p[[1]]^Quotient[p[[2]], 2] * sd;
            nsq /= rd; sd = 1; rd = 1,
            sq /= p[[1]]^Quotient[p[[2]], 2];
            If[OddQ[p[[2]]], nsq /= p[[1]]]
        ];
    , {p, FactorList[den]}];
    nsq = sgn * nsq;
    If[NumericQ[nsq], {Factor[sq], nsq}, {Factor[sq], Factor[nsq]}]
];

(* Extract all V2[x[a,b]] symbols involving vertex v *)
VarsOfVertex[expr_, v_] := DeleteDuplicates@Cases[
    {expr}, HoldPattern[V2[x[a_, v]]] | HoldPattern[V2[x[v, a_]]], Infinity
];

(* Extract all neighboring vertices connected to v in expr *)
NbrsOfVertex[expr_, v_] := DeleteDuplicates[
    Cases[VarsOfVertex[expr, v], HoldPattern[V2[x[a_, v]]] | HoldPattern[V2[x[v, a_]]] :> a]
];

(* Merge duplicate Subscript[\[Lambda], tag] factors: Sqrt[P]*Sqrt[P] -> P *)
MergeDuplicateSqrts[denList_List, replam_List] := Module[
    {nonLam = {}, lamCounts = <||>, item, base, p, pairs, rem, poly},
    Do[
        item = denList[[i]];
        Which[
            MatchQ[item, Subscript[\[Lambda], _]],
                lamCounts[item] = Lookup[lamCounts, item, 0] + 1,
            MatchQ[item, Power[Subscript[\[Lambda], _], _Integer?Positive]],
                base = item[[1]]; p = item[[2]];
                lamCounts[base] = Lookup[lamCounts, base, 0] + p,
            True,
                AppendTo[nonLam, item]
        ],
        {i, Length[denList]}
    ];
    KeyValueMap[
        Function[{lamSym, cnt},
            pairs = Quotient[cnt, 2];
            rem = Mod[cnt, 2];
            If[pairs > 0,
                poly = lamSym /. replam;
                If[poly =!= lamSym,
                    Do[nonLam = Join[nonLam, FactorToList[poly]], {pairs}],
                    AppendTo[nonLam, lamSym^(2*pairs)]
                ]
            ];
            If[rem == 1, AppendTo[nonLam, lamSym]]
        ],
        lamCounts
    ];
    FactorToList[Times @@ nonLam]
];

LSUVRules = {
    V2[x[1, 2]] -> u*V2[x[1, 3]]*V2[x[2, 4]]/V2[x[3, 4]],
    V2[x[1, 4]] -> v*V2[x[1, 3]]*V2[x[2, 4]]/V2[x[2, 3]]
};

(* Normalize sign and numeric prefactor of a conformal expression, including canonical sign inside Sqrt[...] *)
NormalizePrefactorSign[expr_] := Module[{e = Factor[expr], norm},
    If[e === 0, Return[0]];
    (* Canonicalize sign of polynomial radicands: Sqrt[-P] -> Sqrt[P] up to overall constant I *)
    If[! FreeQ[e, Power[_, Rational[_, 2]]],
        e = e /. Power[base_ /; ! NumericQ[base], Rational[n_, 2]] :> Module[
            {b = Factor[base], leadNum},
            leadNum = Quiet@First[Select[
                If[Head[Expand[b]] === Plus, List @@ Expand[b], {Expand[b]}],
                True &
            ]];
            If[Head[b] === Times && NumericQ[b[[1]]] && b[[1]] < 0,
                b = Factor[-b],
                Module[{eb = Expand[b], firstTerm},
                    firstTerm = If[Head[eb] === Plus, First[eb], eb];
                    If[(NumericQ[firstTerm] && firstTerm < 0) ||
                       (Head[firstTerm] === Times && NumericQ[firstTerm[[1]]] && firstTerm[[1]] < 0),
                        b = Factor[-b]
                    ];
                ];
            ];
            Power[b, Rational[n, 2]]
        ];
    ];
    norm = If[Head[e] === Times,
        Times @@ DeleteCases[List @@ e, _?NumericQ],
        If[NumericQ[e], 1, e]
    ];
    norm = Factor[norm];
    If[Head[norm] === Times && NumericQ[norm[[1]]] && norm[[1]] < 0, norm = -norm];
    norm
];

(* Rationalize d out of denominators and reduce modulo d^2 = 1 - 2u + u^2 - 2v - 2uv + v^2 *)
ReduceModD2[expr_] := Module[{d2pol, sub, pD, rest, num, den, n0, n1, d0, d1, bot, out},
    sub = Factor[expr];
    If[sub === 0 || ! FreeQ[sub, Power[_, Rational[_, 2]]] || FreeQ[sub, d], Return[sub]];
    d2pol = 1 - 2*u + u^2 - 2*v - 2*u*v + v^2;
    pD = Exponent[Denominator[sub], d] - Exponent[Numerator[sub], d];
    (* Pull out pure powers of d when denominator is monomial in d *)
    rest = Factor[sub * d^pD];
    If[FreeQ[Denominator[rest], d],
        num = PolynomialRemainder[Expand[Numerator[rest]], d^2 - d2pol, d];
        Return[Factor[num / Denominator[rest]] * d^(-pD)]
    ];
    sub = Together[sub];
    num = PolynomialRemainder[Expand[Numerator[sub]], d^2 - d2pol, d];
    den = PolynomialRemainder[Expand[Denominator[sub]], d^2 - d2pol, d];
    n0 = Factor[Coefficient[num, d, 0]]; n1 = Factor[Coefficient[num, d, 1]];
    d0 = Factor[Coefficient[den, d, 0]]; d1 = Factor[Coefficient[den, d, 1]];
    Which[
        d1 === 0 && d0 =!= 0,
            out = Factor[(n0 + n1*d) / d0],
        d0 === 0 && d1 =!= 0,
            out = Factor[(n0 + n1*d) / d1] / d,
        True,
            bot = Factor[d0^2 - d1^2 * d2pol];
            If[bot === 0, Return[Factor[expr]]];
            out = Factor[((n0*d0 - n1*d1*d2pol) + (n1*d0 - n0*d1)*d) / bot]
    ];
    (* Simplify d^2 = d2pol in numerator if exact factorization collapses *)
    Factor[out /. d2pol -> d^2]
];

(* Convert raw V2-format LS expression to conformal Phi(u, v, d) = x13^2 x24^2 * LS *)
ToUVD[expr_] := Module[{d2pol, raw},
    d2pol = 1 - 2*u + u^2 - 2*v - 2*u*v + v^2;
    raw = Factor[expr * V2[x[1, 3]] * V2[x[2, 4]]];
    raw = raw /. {
        Power[e_, Rational[n_, 2]] :> Module[{pso = FastPSO[e /. d2pol -> d^2]},
            (pso[[1]] * If[pso[[2]] === 1, 1, Sqrt[pso[[2]]]])^n
        ]
    };
    raw = Factor[raw /. {d2pol -> d^2, Sqrt[d^2] -> d}];
    raw = raw /. {Power[d^2, Rational[n_, 2]] :> d^n};
    raw = Factor[raw /. {
        Sqrt[1 - 2*u + u^2 - 2*v - 2*u*v + v^2] -> d,
        Power[1 - 2*u + u^2 - 2*v - 2*u*v + v^2, r_] :> d^(2*r)
    }];
    If[! FreeQ[raw, V2],
        raw = Factor[raw /. {V2[x[1, 3]] -> 1, V2[x[2, 4]] -> 1, V2[x[3, 4]] -> 1, V2[x[2, 3]] -> 1}]
    ];
    raw = Factor[raw];
    If[FreeQ[raw, Power[_, Rational[_, 2]]],
        raw = ReduceModD2[raw],
        (* Reduce rational prefactor outside Sqrt[...] mod d^2 - d2pol *)
        raw = Module[{facs = If[Head[raw] === Times, List @@ raw, {raw}], ratP, sqP},
            sqP = Times @@ Select[facs, ! FreeQ[#, Power[_, Rational[_, 2]]] &];
            ratP = ReduceModD2[Times @@ Select[facs, FreeQ[#, Power[_, Rational[_, 2]]] &]];
            Factor[ratP * sqP]
        ]
    ];
    Factor[raw]
];

(* Convert (u, v, d) or V2-format expression to (z, zz) *)
ToZZ[expr_] := Module[{e},
    e = If[! FreeQ[expr, V2], ToUVD[expr], expr];
    e = e /. {u -> z*zz, v -> (1 - z)*(1 - zz), d -> z - zz};
    e = e /. Power[base_, Rational[n_, 2]] :> Module[{pso = FastPSO[base]},
        (pso[[1]] * If[pso[[2]] === 1, 1, Sqrt[pso[[2]]]])^n
    ];
    Factor[e]
];

(* Reduce single-sqrt algebraic expression modulo $lsS^2 = q0 *)
RationalizeSqrtExpr[expr_, q_] := Module[{S = $lsS, sub, rat, num, den, n0, n1, d0, d1, bot, pso, q0, sqFactor, r0, r1},
    If[! FreeQ[expr, Factor | Together | Cancel | ComplexInfinity | Indeterminate | DirectedInfinity | $Failed | $Aborted],
        Return[$Failed]
    ];
    pso = FastPSO[q];
    sqFactor = pso[[1]];
    q0 = pso[[2]];
    If[sqFactor === 0 || q0 === 0, Return[$Failed]];
    sub = expr /. {
        Power[base_, Rational[n_, 2]] /; Factor[base - q] === 0 :> (sqFactor * S)^n,
        Power[base_, Rational[n_, 2]] /; Factor[base + q] === 0 :> (I * sqFactor * S)^n
    };
    If[! FreeQ[sub, Power[_, Rational[_, 2]]], Return[$Failed]];
    rat = Quiet@Together[sub];
    If[! FreeQ[rat, Together | Factor | ComplexInfinity | Indeterminate | DirectedInfinity], Return[$Failed]];
    If[! PolynomialQ[Numerator[rat], S] || ! PolynomialQ[Denominator[rat], S], Return[$Failed]];
    num = PolynomialRemainder[Numerator[rat], S^2 - q0, S];
    den = PolynomialRemainder[Denominator[rat], S^2 - q0, S];
    n0 = Coefficient[num, S, 0]; n1 = Coefficient[num, S, 1];
    d0 = Coefficient[den, S, 0]; d1 = Coefficient[den, S, 1];
    bot = Quiet@Factor[d0^2 - d1^2 * q0];
    If[bot === 0 || ! FreeQ[bot, Factor | S | ComplexInfinity | Indeterminate | DirectedInfinity], Return[$Failed]];
    r0 = Quiet@Factor[(n0*d0 - n1*d1*q0)/bot];
    r1 = Quiet@Factor[(n1*d0 - n0*d1)/bot];
    If[! FreeQ[{r0, r1}, Factor | S | ComplexInfinity | Indeterminate | DirectedInfinity], Return[$Failed]];
    {r0, r1, q0}
];

CanonicalizeLS[expr_] := Module[{sqs, res, r0, r1, q0, f},
    If[expr === 0 || ! FreeQ[expr, Factor | Together | Cancel | ComplexInfinity | Indeterminate | DirectedInfinity | $Failed | $Aborted],
        Return[0]
    ];
    f = Quiet@Factor[expr];
    If[f === 0 || ! FreeQ[f, Factor | ComplexInfinity | Indeterminate | DirectedInfinity], Return[0]];
    If[FreeQ[f, Power[_, Rational[_, 2]]], Return[f]];
    sqs = DeleteDuplicates@Cases[f, Power[base_, Rational[_, 2]] :> Factor[base], Infinity];
    If[Length[sqs] == 1,
        res = RationalizeSqrtExpr[f, sqs[[1]]];
        If[ListQ[res],
            {r0, r1, q0} = res;
            Return[Quiet@Factor[r0] + Quiet@Factor[r1 * q0] / Sqrt[q0]]
        ];
    ];
    f
];

(* Convert rational or algebraic Phi(z, zz) to clean conformal Phi(u, v, d) *)
ZZToUVD[expr_] := Module[{f, d2pol, pD, rest, sub, num, den, n0, n1, d0, d1, bot, out},
    f = Factor[expr];
    If[f === 0, Return[0]];
    d2pol = 1 - 2*u + u^2 - 2*v - 2*u*v + v^2;
    If[! FreeQ[f, Power[_, Rational[_, 2]]],
        (* Pre-reduce symmetric sqrt products/sums of Sqrt[z], Sqrt[zz], Sqrt[z-1], Sqrt[zz-1]
           (e.g. (Sqrt[z]+Sqrt[zz])^2 = 1+u-v+2*Sqrt[u], (Sqrt[z]-Sqrt[zz])*(Sqrt[z]+Sqrt[zz]) = d)
           so Pattern 5 algebraic LS (I90, I148) simplify to clean Sqrt[u], Sqrt[v], Sqrt[u*v]
           instead of unreduced nested Sqrt[1 +/- d + u - v]! *)
        If[! FreeQ[f, Power[z | zz | -1 + z | -1 + zz | 1 - z | 1 - zz | Power[z | zz | -1 + z | -1 + zz, -1], Rational[_, 2]]],
            Module[{sZ, sZb, s1Z, s1Zb, tmp, nT, dT, redPoly},
                tmp = f /. {
                    Power[Power[b_, -1], Rational[n_, 2]] :> Power[b, Rational[-n, 2]],
                    Power[a_ * Power[b_, -1], Rational[n_, 2]] :> Power[a, Rational[n, 2]] * Power[b, Rational[-n, 2]]
                };
                tmp = tmp /. {
                    Power[z, Rational[n_, 2]] :> sZ^n,
                    Power[zz, Rational[n_, 2]] :> sZb^n,
                    Power[-1 + z, Rational[n_, 2]] :> s1Z^n,
                    Power[-1 + zz, Rational[n_, 2]] :> s1Zb^n,
                    Power[1 - z, Rational[n_, 2]] :> (I*s1Z)^n,
                    Power[1 - zz, Rational[n_, 2]] :> (I*s1Zb)^n
                };
                tmp = Together[tmp];
                redPoly[p_] := Module[{q = Expand[p]},
                    q = PolynomialRemainder[q, sZ^2 - z, sZ];
                    q = PolynomialRemainder[q, sZb^2 - zz, sZb];
                    q = PolynomialRemainder[q, s1Z^2 - (z - 1), s1Z];
                    q = PolynomialRemainder[q, s1Zb^2 - (zz - 1), s1Zb];
                    q = Expand[q] /. {
                        sZ * sZb -> Sqrt[z * zz],
                        s1Z * s1Zb -> Sqrt[(1 - z) * (1 - zz)]
                    };
                    q
                ];
                nT = redPoly[Numerator[tmp]];
                dT = redPoly[Denominator[tmp]];
                If[FreeQ[{nT, dT}, sZ | sZb | s1Z | s1Zb] && dT =!= 0,
                    f = Factor[nT / dT];
                ];
            ];
        ];
        (* Algebraic LS: replace symmetric polynomials in (z, zz) with (u, v), combine sqrt products, AND reduce mod d^2 *)
        sub = f /. {z -> (1 + u - v + d)/2, zz -> (1 + u - v - d)/2};
        (* Combine products of square roots (e.g. Sqrt[z-1]*Sqrt[zz-1] -> Sqrt[v]) before reducing mod d^2 *)
        sub = sub //. {
            Power[a_, Rational[1, 2]] * Power[b_, Rational[1, 2]] :> Power[Factor[a * b], Rational[1, 2]],
            Power[a_, Rational[-1, 2]] * Power[b_, Rational[-1, 2]] :> Power[Factor[a * b], Rational[-1, 2]]
        };
        sub = sub /. Power[base_, Rational[n_, 2]] :>
            Module[{bRed = ReduceModD2[base], bNum, bDen, psoB},
                bNum = Numerator[bRed]; bDen = Denominator[bRed];
                psoB = FastPSO[Factor[bNum * bDen] /. d2pol -> d^2];
                ((psoB[[1]] / bDen) * If[psoB[[2]] === 1, 1, Power[psoB[[2]], Rational[1, 2]]])^n
            ];
        sub = Factor[sub];
        If[FreeQ[sub, Power[_, Rational[_, 2]]], Return[ReduceModD2[sub]]];
        Module[{facs = If[Head[sub] === Times, List @@ sub, {sub}], sqP, ratP},
            sqP = Times @@ (Function[fc,
                If[FreeQ[fc, Power[_, Rational[_, 2]]], 1,
                    If[FreeQ[fc, d], fc, Factor[fc /. d^2 -> d2pol]]
                ]
            ] /@ facs);
            ratP = ReduceModD2[Times @@ Select[facs, FreeQ[#, Power[_, Rational[_, 2]]] &]];
            Return[Factor[(ratP * sqP) /. d2pol -> d^2]]
        ]
    ];
    pD = Exponent[Denominator[f], z - zz] - Exponent[Numerator[f], z - zz];
    rest = Factor[f * (z - zz)^pD];
    sub = Together[rest /. {z -> (1 + u - v + d)/2, zz -> (1 + u - v - d)/2}];
    num = PolynomialRemainder[Expand[Numerator[sub]], d^2 - d2pol, d];
    den = PolynomialRemainder[Expand[Denominator[sub]], d^2 - d2pol, d];
    n0 = Factor[Coefficient[num, d, 0]]; n1 = Factor[Coefficient[num, d, 1]];
    d0 = Factor[Coefficient[den, d, 0]]; d1 = Factor[Coefficient[den, d, 1]];
    Which[
        d1 === 0,
            out = Factor[(n0 + n1*d) / d0] * d^(-pD),
        d0 === 0,
            out = Factor[(n0 + n1*d) / d1] * d^(-pD - 1),
        True,
            bot = Factor[d0^2 - d1^2 * d2pol];
            If[bot === 0, Return[f]];
            out = Factor[((n0*d0 - n1*d1*d2pol) + (n1*d0 - n0*d1)*d) / bot] * d^(-pD)
    ];
    Factor[out /. d2pol -> d^2]
];

(* Canonical elliptic curve j-invariant classifier at two independent rational test points!
   Uses QuarticJInvariant convention j_Q = 256*I2^3 / (4*I2^3 - J3^2) = j_std / 27. *)
$LSEllTestPt1 = {z -> 2/5, zz -> 3/7};
$LSEllTestPt2 = {z -> 3/7, zz -> 5/11};

EllipticOrbitJValues[pt_List] := Module[{u0, v0, jI26, jI29},
    u0 = (z * zz) /. pt;
    v0 = ((1 - z) * (1 - zz)) /. pt;
    jI26[rho_] := -((1 - 16*rho + 16*rho^2)^3 / (27 * rho^4 * (16*rho - 1)));
    jI29[lam_] := (256 * (1 - lam + lam^2)^3) / (27 * lam^2 * (1 - lam)^2);
    <|
        "I26" -> Association[
            "I26(u/v^2)" -> jI26[u0 / v0^2],
            "I26(v/u^2)" -> jI26[v0 / u0^2],
            "I26(u*v)"   -> jI26[u0 * v0]
        ],
        "I29" -> Association[
            "I29(v)"   -> jI29[v0],
            "I29(u)"   -> jI29[u0],
            "I29(v/u)" -> jI29[v0 / u0]
        ]
    |>
];

$LSEllOrbits1 = EllipticOrbitJValues[$LSEllTestPt1];
$LSEllOrbits2 = EllipticOrbitJValues[$LSEllTestPt2];

ClassifyEllipticJ[j1_, j2_: None] := Module[{match = None},
    If[! NumericQ[j1] || j1 === Indeterminate, Return[<|"Family" -> "Degenerate", "Channel" -> "Degenerate"|>]];
    If[j2 =!= None && NumericQ[j2] && j1 === j2,
        Return[<|"Family" -> "Constant", "Channel" -> "Constant"|>]
    ];
    (* Check I26 orbit *)
    KeyValueMap[Function[{lbl, val1},
        If[j1 === val1 && (j2 === None || j2 === $LSEllOrbits2["I26"][lbl]),
            match = <|"Family" -> "I26", "Channel" -> lbl|>
        ]
    ], $LSEllOrbits1["I26"]];
    If[match =!= None, Return[match]];
    (* Check I29 orbit *)
    KeyValueMap[Function[{lbl, val1},
        If[j1 === val1 && (j2 === None || j2 === $LSEllOrbits2["I29"][lbl]),
            match = <|"Family" -> "I29", "Channel" -> lbl|>
        ]
    ], $LSEllOrbits1["I29"]];
    If[match =!= None, Return[match]];
    <|"Family" -> "NEW_ELLIPTIC", "Channel" -> "NEW_ELLIPTIC"|>
];

(* Convert Phi(z, zz) back to classic LeadingSingularities format with V2[x[1,3]]*V2[x[2,4]] *)
ZZToV2Format[expr_] := Module[{uvd, d2pol, out},
    d2pol = 1 - 2*u + u^2 - 2*v - 2*u*v + v^2;
    uvd = ZZToUVD[expr];
    out = uvd /. {Power[d, k_Integer] :> Power[d2pol, k/2], d -> Sqrt[d2pol]};
    Factor[out / (V2[x[1, 3]] * V2[x[2, 4]])]
];

(* Extract a clean Q-linearly independent basis from a list of rational prefactors *)
PrefactorBasis[lsList_List] := Module[{ratList, zList, pts, mat, rr, piv},
    ratList = DeleteDuplicates@Select[lsList, # =!= 0 && FreeQ[#, Power[_, Rational[_, 2]]] &];
    If[ratList === {}, Return[{}]];
    zList = ToZZ /@ ratList;
    pts = Table[{z -> Prime[2 k + 3]/Prime[2 k + 4], zz -> Prime[2 k + 5]/Prime[2 k + 6]},
                {k, 1, Max[30, Length[zList] + 8]}];
    mat = Transpose[Table[Quiet[zList /. p], {p, pts}]];
    If[! FreeQ[mat, ComplexInfinity | Indeterminate | DirectedInfinity],
        pts = Table[{z -> Prime[2 k + 17]/Prime[2 k + 18], zz -> Prime[2 k + 23]/Prime[2 k + 24]},
                    {k, 1, Max[30, Length[zList] + 8]}];
        mat = Transpose[Table[Quiet[zList /. p], {p, pts}]];
    ];
    rr = RowReduce[Transpose[mat]];
    piv = Flatten[FirstPosition[#, 1] & /@ Select[rr, AnyTrue[#, # =!= 0 &] &]];
    ratList[[piv]]
];

(* Canonical key for deduplicating identical intermediate branches *)
CanonicalBranchKey[br_List] := Module[
    {denL = br[[1]], numL = br[[2]], rep = br[[3]], rem = br[[4]],
     dW = br[[5]], def = br[[6]], usedRep},
    usedRep = SortBy[Select[rep, ! FreeQ[{denL, numL}, #[[1]]] &], First];
    {Sort[Factor /@ denL], Sort[Factor /@ numL], usedRep, Sort[rem], dW, Sort[def]}
];

DeduplicateBranchList[branches_List] :=
    DeleteDuplicatesBy[branches, CanonicalBranchKey];


(* ========================================================================= *)
(*  SECTION 2: ORIGINAL CORE CUT HELPERS (PRESERVED & BUG-FIXED)             *)
(* ========================================================================= *)

(* The Jacobian factor after cut for one loop momentum *)
ClearAll[Jacob];
Options[Jacob] = {"outputlevel" -> 1};
Jacob[list_, v_, OptionsPattern[]] :=
Module[{vlist, R, pow, rep, tem, jac, tag, y, sol, sim, result, detJ},
    If[OptionValue["outputlevel"] > 1,
        lsPrint["        Calculating Jacobians for loop: ", Subscript[x, v]]];
    If[Length[list] =!= 4 || Count[FreeQ[#, v] & /@ list, False] =!= 4,
        lsPrint["four conditions needed for cut of the loop: ", x[v]];
        Return[$Failed]];
    vlist = Cases[list, V2[a_ /; (! FreeQ[{a}, v])], Infinity] // DeleteDuplicates;
    If[Length[vlist] < 4, Return[$Failed]];
    If[OptionValue["outputlevel"] > 1,
        lsPrint["        The four conditions are: ", list // ShowV2]];
    rep = Thread@Rule[vlist, R*vlist];
    pow = Exponent[#, R] & /@ (list /. rep);
    If[AnyTrue[pow, (# =!= 1) &],
        lsPrint["        the Jacbian need to be calculated by hand: ", list]];
    rep = Thread@Rule[vlist,
        vlist /. {x -> y} /. {V2[y[a_, v]] :> -2 V[x[a, v]],
            V2[y[v, a_]] :> 2 V[x[v, a]]}];
    tem = list /. rep;
    sol = Quiet[Solve[Thread@Equal[list, 0], vlist]];
    If[sol === {} || Head[sol] === Solve, Return[$Failed]];
    sol = sol[[1]];
    jac = Table[tem[[i]]*tem[[j]] // Expand, {i, 1, Length[tem]}, {j, 1, Length[tem]}] /. sol // Expand;
    sim = Det[jac - DiagonalMatrix[Diagonal[jac]]] // Factor;
    If[OptionValue["outputlevel"] > 1,
        lsPrint["        The corresponding Jacobian matrix is: ",
            MatrixForm[jac // Factor // ShowV2]]];
    tag = ((Cases[#, HoldPattern[x[a_, v] | x[v, a_]] -> a, Infinity] //
            DeleteDuplicates) & /@ list) /. {{a_} :> a} // DeleteDuplicates;
    detJ = Det[jac] // Factor;
    If[detJ === 0, Return[{Subscript[\[Lambda], tag], {1, 0}}]];
    result = PerfectSquareOut[detJ];
    If[FreeQ[result[[1]], V2],
        Return[{Subscript[\[Lambda], tag], {result[[1]],
            Plus @@ {(sim/result[[1]]^2 // Factor),
                -((sim - detJ)/result[[1]]^2 // Factor)}}}],
        Return[{Subscript[\[Lambda], tag], result}]];
];

(* Bug-fixed AdmissibleCutQ: uses Select instead of Complement so duplicate \[Lambda] tags are preserved *)
ClearAll[AdmissibleCutQ];
Options[AdmissibleCutQ] = {deBug -> False};
AdmissibleCutQ[cut_, var_, replambda_, OptionsPattern[]] :=
Module[{temint, temhint, vlist, powint, powhint, rep, R},
    temint = DeleteCases[cut, _?(! FreeQ[#, \[Lambda]] &)];
    temhint = Select[cut, ! FreeQ[#, \[Lambda]] &] /. replambda;
    vlist = Cases[Join[temint, temhint],
        HoldPattern[V2[x[_, var]]] | HoldPattern[V2[x[var, _]]],
        Infinity] // DeleteDuplicates;
    If[OptionValue[deBug],
        lsPrint["temint: ", temint];
        lsPrint["temhint: ", temhint];
        lsPrint["vlist: ", vlist]];
    If[Length[vlist] < 4, Return[False]];
    rep = Thread@Rule[vlist, R*vlist];
    powint = Exponent[#, R] & /@ (temint /. rep);
    powhint = Floor[(Exponent[#, R]/2)] & /@ (temhint /. rep);
    If[Total[powint] + Total[powhint] < 4, Return[False]];
    Return[True];
];

(* ResolveCondition: deals with quadratic polynomials in intermediate steps *)
ClearAll[ResolveCondition];
Options[ResolveCondition] = {"num" -> 1, "remDen" -> {}};
ResolveCondition[list_, var_, OptionsPattern[]] :=
Module[{pow, vlist, nvlist, R, rep, pos, result, dis, a, tem, tag,
        replam, sys, sol, exp, remDen = OptionValue["remDen"], otherDenVars, numDegY},
    result = list;
    vlist = Cases[list,
        HoldPattern[V2[x[_, var]]] | HoldPattern[V2[x[var, _]]],
        Infinity] // DeleteDuplicates;
    nvlist = Cases[{OptionValue["num"]},
        HoldPattern[V2[x[_, var]]] | HoldPattern[V2[x[var, _]]],
        Infinity] // DeleteDuplicates;
    rep = Thread@Rule[vlist, R*vlist];
    pow = Exponent[#, R] & /@ (list /. rep);
    If[Max[pow] < 2, Return[{result, {}, {}, 1}]];
    If[Count[pow, 2] == 1,
        pos = Position[pow, 2][[1, 1]];
        sys = Thread@Equal[Delete[list, pos], 0];
        sol = Quiet[Solve[sys, vlist]];
        If[sol === {} || Head[sol] === Solve, Return[{result, {}, {}, 1}]];
        sol = sol[[1]];
        exp = list[[pos]] /. sol // Factor;
        vlist = Cases[{exp},
            HoldPattern[V2[x[_, var]]] | HoldPattern[V2[x[var, _]]],
            Infinity] // DeleteDuplicates;
        If[vlist === {}, Return[{result, {}, {}, 1}]];
        If[Intersection[nvlist, vlist] === {},
            lsPrint[Style["        variabels do not exist in the numerator. solve either one: ", Magenta], vlist],
            vlist = Intersection[nvlist, vlist];
            lsPrint[Style["        solve variable: ", Magenta], vlist];
        ];
        a = Coefficient[exp, vlist[[1]], 2];
        dis = PerfectSquareOut[Discriminant[exp, vlist[[1]]]];
        If[FreeQ[dis[[2]], var] && ! FreeQ[dis[[1]], var],
            (* Exact midpoint theorem for homogeneous quadratic a*y^2 + b*y*w + c*w^2 (w = dis[[1]]):
               (N(r_+) + N(r_-))/Sqrt[D] = 2*N(-b/(2a))/Sqrt[D] holds iff N(y, w)/remDen(y, w) is linear
               in y/w, i.e., no uncut denominator factor depends on y (only pure powers of w = dis[[1]] allowed)
               AND num has degree <= 1 in y! Otherwise substituting D[exp, y] = 2*a*y + b*w = 0 creates
               spurious midpoint poles 1/(1 +/- u +/- v) (I232, I254, I262, I311). *)
            otherDenVars = DeleteCases[
                Cases[remDen /. sol,
                    HoldPattern[V2[x[_, var]]] | HoldPattern[V2[x[var, _]]],
                    Infinity] // DeleteDuplicates,
                dis[[1]]
            ];
            numDegY = Exponent[Expand[OptionValue["num"] /. sol], vlist[[1]]];
            If[otherDenVars =!= {} || numDegY > 1 ||
               ! FreeQ[remDen /. sol, HoldPattern[Plus[___, _?(! FreeQ[#, dis[[1]]] &), ___]]],
                Return[{list, {}, {}, 1}]
            ];
        ];
        result[[pos]] = D[exp, vlist[[1]]];
        tem = List @@ (Times @@ Join[result, {dis[[1]]}]) // DeleteCases[#, _?NumericQ] &;
        tag = {Cases[dis[[2]], HoldPattern[x[a_, b_]] -> {a, b}, Infinity] // Flatten // DeleteDuplicates,
            Hash[dis[[2]], "Expression"]};
        replam = Rule[Subscript[\[Lambda], tag], dis[[2]]];
        tem = Append[tem, Subscript[\[Lambda], tag]] //
            GatherBy[#, (FreeQ[#, HoldPattern[x[_, var]] | HoldPattern[x[var, _]]]) &] & //
            SortBy[#, (FreeQ[#, HoldPattern[x[_, var]] | HoldPattern[x[var, _]]]) &] &;
        Return[{tem[[1]], Drop[tem, 1] // Flatten, {replam}, a}],
        lsPrint[Style["        2 or more quadratic polynomials!", Red], " list: ", list];
        Return[{result, {}, {}, 1}]
    ]
];

(* Reorganize the square roots involved *)
ClearAll[ReOrganize];
ReOrganize[tem2_] := Module[{rl, sl, nsl},
    If[tem2 === {}, Return[{{}, {}}]];
    rl = tem2[[All, 1]];
    sl = tem2[[All, 2]];
    nsl = PerfectSquareOut[Times @@ sl];
    rl = Append[rl, nsl[[1]]];
    nsl = If[Head[nsl[[2]]] === Times, List @@ nsl[[2]], {nsl[[2]]}];
    Return[{rl, nsl // DeleteCases[#, _?NumericQ] &}];
];

(* Bug-fixed ResolveOrder: safely supports polynomial numerators *)
ClearAll[ResolveOrder];
Options[ResolveOrder] = {"order" -> 0};
ResolveOrder[den_, num_, loops_, OptionsPattern[]] :=
Module[{numMonos, numlabel, denlabel, slist, order},
    numMonos = Select[num, FreeQ[#, Plus] &];
    numlabel = Cases[{#}, HoldPattern[x[a_, b_]] -> {a, b}, Infinity] & /@ numMonos // Flatten[#, 1] &;
    denlabel = Cases[den, Subscript[\[Lambda], a_] :> (a // Flatten), Infinity];
    slist = Reap[
        Do[
            If[AnyTrue[denlabel, ContainsAll[#, numlabel[[j]]] &],
                Sow[numlabel[[j]]]]
            , {j, 1, Length[numlabel]}]
    ][[2]];
    If[slist === {},
        lsPrint["       There may be no solvable order of variables:", "den: ", den, "num: ", num];
        slist = {},
        slist = slist[[1]]];
    order = Table[{
        Count[FreeQ[#, loops[[i]]] & /@ num, False],
        -Count[FreeQ[#, loops[[i]]] & /@ slist, False],
        -Count[FreeQ[#, loops[[i]]] & /@ denlabel, False],
        loops[[i]]
    }, {i, 1, Length[loops]}] // SortBy[#, {First, #[[2]] &, #[[3]] &}] &;
    If[OptionValue["order"] == 0, Return[order[[All, -1]]], Return[order[[All, -1]] // Reverse]];
];


(* ========================================================================= *)
(*  SECTION 3: DERIVATIVE-RESIDUE ENGINE (COVARIANT CP^3 + Q5 & 5-PT INV)    *)
(* ========================================================================= *)

ClearAll[
    GramMatrix4, QuadricQ5, GramDetAt, RationalSqrtSeries,
    MakeBranchFromExpr, DerivResCP3, DerivRes4CutInverted, DerivRes4Cut,
    DetectMotifA, DetectMotifB, Detect3PtConformalSubgraphs
];

GramMatrix4[pts_List] := Table[
    If[i == j, 0, V2[x[pts[[i]], pts[[j]]]]],
    {i, 4}, {j, 4}
];

(* Covariant 5-point embedding-space quadric Q5(Y) = det(G) * Y^T G^{-1} Y *)
QuadricQ5[pts_List, yvars_List] := Module[{G, detG, adjG},
    G = GramMatrix4[pts];
    detG = Factor[Det[G]];
    If[detG === 0, Return[{0, 0}]];
    adjG = Factor[detG * Inverse[G]];
    {detG, Factor[yvars . adjG . yvars]}
];

(* Exact Gram determinant Det[(df_i/dx_v).(df_j/dx_v)] evaluated at arbitrary sol *)
GramDetAt[flist_List, v_, sol_List] := Module[{vlist, y, rep, tem, jac},
    vlist = Cases[flist, V2[a_ /; (! FreeQ[{a}, v])], Infinity] // DeleteDuplicates;
    rep = Thread@Rule[vlist,
        vlist /. {x -> y} /. {V2[y[a_, v]] :> -2 V[x[a, v]], V2[y[v, a_]] :> 2 V[x[v, a]]}];
    tem = flist /. rep;
    jac = Table[(tem[[i]]*tem[[j]] // Expand) /. sol, {i, 1, Length[tem]}, {j, 1, Length[tem]}];
    Det[jac] // Factor
];

(* Safe rational expansion of 1/Sqrt[expr(tau)] around tau = 0 *)
RationalSqrtSeries[expr_, tau_, maxOrd_Integer] := Module[
    {ser0, ord, c0, pso, deltaSer, invSqrtSer},
    If[Factor[expr] === 0, Return[$Zero]];
    ser0 = Series[expr, {tau, 0, maxOrd + 4}];
    If[Head[ser0] === SeriesData,
        ord = ser0[[4]] / ser0[[6]];
        If[! IntegerQ[ord] || OddQ[ord], Return[$BranchPoint]];
        c0 = Factor[SeriesCoefficient[ser0, ord]];
        If[c0 === 0, Return[$Zero]];
        pso = PerfectSquareOut[c0];
        deltaSer = Series[Factor[Normal[ser0] / (c0 * tau^ord)] - 1, {tau, 0, maxOrd}];
        invSqrtSer = Series[(1 + deltaSer)^(-1/2), {tau, 0, maxOrd}];
        <|"HalfOrder" -> ord/2, "PS" -> pso[[1]], "NS" -> pso[[2]], "Series" -> invSqrtSer|>,
        c0 = Factor[expr];
        pso = PerfectSquareOut[c0];
        <|"HalfOrder" -> 0, "PS" -> pso[[1]], "NS" -> pso[[2]],
          "Series" -> SeriesData[tau, 0, {1}, 0, maxOrd + 1, 1]|>
    ]
];

(* Build canonical 8-element branch from ratExpr * Prod(1/Sqrt[extraSqrts]) *)
MakeBranchFromExpr[ratExpr_, extraSqrts_List, replam_List, remain_List, deltaW_Integer,
    deferred_List, knownRules_List, trace_String, maxDW_Integer : 2] := Module[
    {f, numE, denE, numList, denList, newRep = replam, sqItem, pso, tag, lamSym},
    If[deltaW > maxDW, Return[Nothing]];
    f = Factor[ratExpr];
    If[f === 0 || ! FreeQ[f, ComplexInfinity | Indeterminate | DirectedInfinity], Return[Nothing]];
    numE = Numerator[f];
    denE = Denominator[f];
    numList = If[Head[numE] === Times, StripNumeric[List @@ numE], If[NumericQ[numE], {}, {numE}]];
    denList = If[Head[denE] === Times, StripNumeric[List @@ denE], If[NumericQ[denE], {}, {denE}]];
    Do[
        sqItem = extraSqrts[[i]];
        pso = PerfectSquareOut[sqItem];
        If[pso[[2]] === 0, Return[Nothing, Module]];
        If[! NumericQ[pso[[1]]], denList = Join[denList, FactorToList[pso[[1]]]]];
        If[! NumericQ[pso[[2]]],
            tag = {Cases[pso[[2]], HoldPattern[x[a_, b_]] -> {a, b}, Infinity] // Flatten // DeleteDuplicates,
                   Hash[pso[[2]], "Expression"]};
            lamSym = Subscript[\[Lambda], tag];
            If[! MemberQ[Keys[newRep], lamSym], AppendTo[newRep, lamSym -> pso[[2]]]];
            AppendTo[denList, lamSym]
        ],
        {i, Length[extraSqrts]}
    ];
    denList = MergeDuplicateSqrts[denList, newRep];
    Module[{ratDen = Select[denList, FreeQ[#, \[Lambda]] &],
            lamDen = Select[denList, ! FreeQ[#, \[Lambda]] &], canc},
        canc = Cancel[(Times @@ numList) / (Times @@ ratDen)];
        numList = FactorToList[Numerator[canc]];
        denList = Join[FactorToList[Denominator[canc]], lamDen];
    ];
    newRep = Select[newRep, ! FreeQ[{denList, numList}, #[[1]]] &];
    {denList, numList, newRep, remain, deltaW, deferred, knownRules, trace}
];

(* Covariant CP^3 + Q5 = 0 higher-pole derivative-residue engine for 4-point loops *)
DerivResCP3[g1_, g2_, P_, var_, pts_List, fullDen_List, fullNum_, replam_List,
    remain_List, deltaW_Integer, deferred_List, knownRules_List, traceTag_String, maxDW_Integer : 2] := Module[
    {ySyms, toY, g1Y, g2Y, PY, detG, Q5, linVars, freeVars, solLin, J2,
     sVar, tVar, POnLine, ratDenExpr, numOnLine, ratDenOnLine,
     ratFull, lamFull, pso, poly, polyL,
     extraConstDen = {}, remSqrtPolys = {}, fHom, QHom, evalChart},

    If[Length[pts] =!= 4, Return[{}]];
    ySyms = {$lsY1, $lsY2, $lsY3, $lsY4};
    toY = Thread[Table[V2[x[pts[[k]], var]], {k, 4}] -> ySyms];

    g1Y = Factor[g1 /. toY];
    g2Y = Factor[g2 /. toY];
    PY  = Factor[P /. toY];
    If[! FreeQ[{g1Y, g2Y}, var] || Total[Exponent[g1Y, #] & /@ ySyms] == 0, Return[{}]];

    solLin = None;
    Do[
        Module[{pair = Subsets[ySyms, {2}][[idx]], mat, d},
            mat = Outer[D, {g1Y, g2Y}, pair];
            d = Factor[Det[mat]];
            If[d =!= 0 && FreeQ[d, Alternatives @@ ySyms],
                linVars = pair;
                freeVars = Complement[ySyms, pair];
                J2 = d;
                solLin = Solve[{g1Y == 0, g2Y == 0}, linVars][[1]];
                Break[];
            ]
        ],
        {idx, Length[Subsets[ySyms, {2}]]}
    ];
    If[solLin === None, Return[{}]];

    {sVar, tVar} = freeVars;
    POnLine = Factor[PY /. solLin];
    If[POnLine === 0, Return[{}]];

    {detG, Q5} = QuadricQ5[pts, ySyms];
    If[detG === 0, Return[{}]];
    QHom = Factor[Q5 /. solLin];

    ratFull = Times @@ Select[fullDen, FreeQ[#, \[Lambda]] &];
    lamFull = Select[fullDen, ! FreeQ[#, \[Lambda]] &];
    ratDenExpr = Cancel[(ratFull /. toY) / (g1Y * g2Y)];
    numOnLine = Factor[(fullNum /. toY) /. solLin];
    ratDenOnLine = Factor[ratDenExpr /. solLin];
    If[ratDenOnLine === 0, Return[{}]];
    Do[
        poly = (lamFull[[k]] /. replam) /. toY;
        If[FreeQ[poly, Alternatives @@ ySyms],
            AppendTo[extraConstDen, lamFull[[k]]],
            polyL = Factor[poly /. solLin];
            If[polyL === 0, Return[{}, Module]];
            pso = PerfectSquareOut[polyL];
            ratDenOnLine = Factor[ratDenOnLine * pso[[1]]];
            If[! NumericQ[pso[[2]]], AppendTo[remSqrtPolys, pso[[2]]]]
        ],
        {k, Length[lamFull]}
    ];

    fHom = Factor[numOnLine / (J2 * ratDenOnLine)];
    If[fHom === 0, Return[{}]];

    evalChart[fixedVar_, coordVar_, chartLabel_] := Module[
        {Pchart, fChart, Qchart, sqCharts, pRoot, tau = $lsTau, maxOrd = 6,
         ratSer, sqDataList, totalHalfOrd = 0, extraPS = 1, extraNSList = {},
         combSer, mTrue, cNeg1, cNeg2, Qp, Qpp, discQ, brList = {},
         extraDenFactor = Times @@ extraConstDen},

        Pchart = Factor[POnLine /. fixedVar -> 1];
        If[FreeQ[Pchart, coordVar], Return[{}]];
        pRoot = Quiet[Solve[Pchart == 0, coordVar]];
        If[pRoot === {} || Head[pRoot] === Solve, Return[{}]];
        pRoot = coordVar /. pRoot[[1]];

        fChart = Factor[fHom /. fixedVar -> 1];
        Qchart = Factor[QHom /. fixedVar -> 1];
        sqCharts = Factor[# /. fixedVar -> 1] & /@ remSqrtPolys;

        ratSer = Series[fChart /. coordVar -> pRoot + tau, {tau, 0, maxOrd}];
        sqDataList = RationalSqrtSeries[# /. coordVar -> pRoot + tau, tau, maxOrd] & /@ sqCharts;
        If[MemberQ[sqDataList, $Zero | $BranchPoint], Return[{}]];

        combSer = ratSer;
        Do[
            totalHalfOrd += sqDataList[[k]]["HalfOrder"];
            extraPS = Factor[extraPS * sqDataList[[k]]["PS"]];
            If[! NumericQ[sqDataList[[k]]["NS"]], AppendTo[extraNSList, sqDataList[[k]]["NS"]]];
            combSer = Series[combSer * sqDataList[[k]]["Series"], {tau, 0, maxOrd}],
            {k, Length[sqDataList]}
        ];
        combSer = Series[combSer * tau^(-totalHalfOrd) / extraPS, {tau, 0, maxOrd}];

        mTrue = If[Head[combSer] === SeriesData, -(combSer[[4]] / combSer[[6]]), 0];
        If[! IntegerQ[mTrue] || mTrue <= 0, Return[{}]];

        cNeg1 = Factor[SeriesCoefficient[combSer, -1]];
        cNeg2 = If[mTrue >= 2, Factor[SeriesCoefficient[combSer, -2]], 0];

        (* Simple pole after cancellation -> weight-preserving (deltaW + 0) *)
        If[mTrue == 1,
            If[cNeg1 =!= 0,
                AppendTo[brList, MakeBranchFromExpr[
                    cNeg1 / extraDenFactor,
                    Join[{detG}, extraNSList], replam, Complement[remain, {var}],
                    deltaW, deferred, knownRules, traceTag <> ":simple(" <> chartLabel <> ")", maxDW
                ]]
            ];
            Return[brList]
        ];

        (* Genuine uncancelled higher pole (mTrue >= 2) *)
        If[cNeg1 =!= 0 && deltaW + (mTrue - 1) <= maxDW,
            AppendTo[brList, MakeBranchFromExpr[
                cNeg1 / extraDenFactor,
                Join[{detG}, extraNSList], replam, Complement[remain, {var}],
                deltaW + (mTrue - 1), deferred, knownRules,
                traceTag <> ":CauchyDP(" <> chartLabel <> ",m=" <> ToString[mTrue] <> ")", maxDW
            ]]
        ];

        (* Covariant Q5 = 0 IBP boundary branches *)
        If[cNeg2 =!= 0 && extraNSList === {} && deltaW + 1 <= maxDW,
            Qp = Factor[Qchart /. coordVar -> pRoot];
            Qpp = Factor[D[Qchart, coordVar] /. coordVar -> pRoot];
            Which[
                Exponent[Qchart, coordVar] == 2 && Qp =!= 0,
                    discQ = Factor[Discriminant[Qchart, coordVar]];
                    If[Qpp =!= 0,
                        AppendTo[brList, MakeBranchFromExpr[
                            (cNeg2 * Qpp / Qp) / extraDenFactor,
                            {detG}, replam, Complement[remain, {var}],
                            deltaW + 1, deferred, knownRules, traceTag <> ":Q5Sym(" <> chartLabel <> ")", maxDW
                        ]]
                    ];
                    If[discQ =!= 0,
                        Module[{ratio = Factor[discQ / detG], psoR},
                            psoR = PerfectSquareOut[ratio];
                            If[psoR[[2]] === 1,
                                AppendTo[brList, MakeBranchFromExpr[
                                    (cNeg2 * psoR[[1]] / Qp) / extraDenFactor,
                                    {}, replam, Complement[remain, {var}],
                                    deltaW + 1, deferred, knownRules, traceTag <> ":Q5AntiRat(" <> chartLabel <> ")", maxDW
                                ]],
                                AppendTo[brList, MakeBranchFromExpr[
                                    (cNeg2 * psoR[[1]] / Qp) / extraDenFactor,
                                    {Factor[1 / psoR[[2]]]}, replam, Complement[remain, {var}],
                                    deltaW + 1, deferred, knownRules, traceTag <> ":Q5AntiAlg(" <> chartLabel <> ")", maxDW
                                ]]
                            ]
                        ]
                    ],
                Exponent[Qchart, coordVar] == 2 && Qp === 0 && Qpp =!= 0,
                    Module[{otherFactor = Factor[Qchart / (coordVar - pRoot)], t2},
                        t2 = coordVar /. Solve[otherFactor == 0, coordVar][[1]];
                        AppendTo[brList, MakeBranchFromExpr[
                            (-cNeg2 / (t2 - pRoot)) / extraDenFactor,
                            {detG}, replam, Complement[remain, {var}],
                            deltaW + 1, deferred, knownRules, traceTag <> ":Q5OtherRoot(" <> chartLabel <> ")", maxDW
                        ]]
                    ],
                Exponent[Qchart, coordVar] == 1 && Qp =!= 0,
                    Module[{t1 = coordVar /. Solve[Qchart == 0, coordVar][[1]]},
                        AppendTo[brList, MakeBranchFromExpr[
                            (-cNeg2 / (t1 - pRoot)) / extraDenFactor,
                            {detG}, replam, Complement[remain, {var}],
                            deltaW + 1, deferred, knownRules, traceTag <> ":Q5LinRoot(" <> chartLabel <> ")", maxDW
                        ]]
                    ],
                True,
                    Null
            ]
        ];
        brList
    ];

    Module[{out = Join[evalChart[sVar, tVar, "c1"], evalChart[tVar, sVar, "c2"]]},
        Clear[evalChart];
        out
    ]
];

(* Exact conformal-inversion 4-cut tau-deformation around 5th point invPt *)
DerivRes4CutInverted[sys4_List, defIdx_Integer, mult_Integer, var_, invPt_, remDen_List,
    remNum_, replam_List, remain_List, deltaW_Integer, deferred_List, knownRules_List,
    traceTag_String, maxDW_Integer : 2] := Module[
    {cutPts, tau = $lsTau, eqs, solTau, detJTau, invRule, detJInv, detJData,
     invFacDen, numNoB, denNoB, ratRemDen, lamRemDen, constLam = {}, varLamPolys = {},
     baseSer, combSer, totalHalfOrd = 0, extraPS = 1, extraNSList = {},
     mTrue, cNeg1, maxOrd = 4, extraDenFactor, temvar},

    If[! AllTrue[sys4, MatchQ[#, HoldPattern[V2[x[_, var]]] | HoldPattern[V2[x[var, _]]]] &],
        Return[{}]
    ];
    cutPts = Cases[sys4, HoldPattern[x[a_, var] | x[var, a_]] -> a, Infinity];
    If[Length[DeleteDuplicates[cutPts]] =!= 4 || MemberQ[cutPts, invPt], Return[{}]];

    temvar = sys4;
    eqs = Table[sys4[[j]] == If[j == defIdx, tau, 0], {j, 4}];
    solTau = Solve[eqs, temvar][[1]];

    invRule = HoldPattern[V2[x[i_, j_]]] /; (i =!= invPt && j =!= invPt) :>
        V2[x[i, j]] / (V2[x[i, invPt]] * V2[x[j, invPt]]);

    detJTau = GramDetAt[sys4, var, solTau];
    detJInv = Factor[detJTau /. invRule];
    detJData = RationalSqrtSeries[detJInv, tau, maxOrd];
    If[detJData === $Zero || detJData === $BranchPoint, Return[{}]];

    ratRemDen = Times @@ Select[remDen, FreeQ[#, \[Lambda]] &];
    lamRemDen = Select[remDen, ! FreeQ[#, \[Lambda]] &];
    Do[
        If[FreeQ[lamRemDen[[k]], var] && FreeQ[lamRemDen[[k]] /. replam, var],
            AppendTo[constLam, lamRemDen[[k]]],
            AppendTo[varLamPolys, lamRemDen[[k]] /. replam]
        ],
        {k, Length[lamRemDen]}
    ];
    If[varLamPolys =!= {}, Return[{}]];

    invFacDen = Product[V2[x[cutPts[[j]], invPt]]^(If[j == defIdx, mult, 1]), {j, 4}];
    Module[{subInv = Join[
            Table[sys4[[j]] -> If[j == defIdx, tau, 0] * V2[x[cutPts[[j]], invPt]], {j, 4}],
            {V2[x[invPt, var]] -> 1, V2[x[var, invPt]] -> 1}
        ]},
        numNoB = Factor[remNum /. subInv];
        denNoB = Factor[(ratRemDen /. subInv) * invFacDen];
    ];
    If[numNoB === 0 || denNoB === 0 || ! FreeQ[{numNoB, denNoB}, var], Return[{}]];

    baseSer = Series[(numNoB / denNoB) * tau^(-mult), {tau, 0, maxOrd}];
    totalHalfOrd = detJData["HalfOrder"];
    extraPS = detJData["PS"];
    If[! NumericQ[detJData["NS"]], AppendTo[extraNSList, detJData["NS"]]];
    combSer = Series[baseSer * detJData["Series"] * tau^(-totalHalfOrd) / extraPS, {tau, 0, maxOrd}];

    mTrue = If[Head[combSer] === SeriesData, -(combSer[[4]] / combSer[[6]]), 0];
    If[! IntegerQ[mTrue] || mTrue <= 0 || deltaW + (mTrue - 1) > maxDW, Return[{}]];
    cNeg1 = Factor[SeriesCoefficient[combSer, -1]];
    If[cNeg1 === 0, Return[{}]];

    extraDenFactor = Times @@ constLam;
    {MakeBranchFromExpr[
        cNeg1 / extraDenFactor,
        extraNSList, replam, Complement[remain, {var}],
        deltaW + (mTrue - 1), deferred, knownRules,
        traceTag <> ":4CutInv(m=" <> ToString[mTrue] <> ")", maxDW
    ]}
];

(* General 4-cut tau-deformation engine (dispatches to exact 5-point conformal inversion when applicable) *)
DerivRes4Cut[sys4_List, defIdx_Integer, extraPower_Integer, var_, remDen_List, remNum_,
    replam_List, remain_List, deltaW_Integer, deferred_List, knownRules_List,
    traceTag_String, maxDW_Integer : 2] := Module[
    {temvar, tau = $lsTau, eqs, solAll, solTau, detJTau, detJData,
     ratRemDen, lamRemDen, constLam = {}, varLamPolys = {},
     numTau, ratDenTau, maxOrd = 5, baseSer, sqDataList,
     totalHalfOrd = 0, extraPS = 1, extraNSList = {},
     combSer, mTrue, cNeg1, extraDenFactor, ptsAll, cutPts, extraPts},

    If[Length[sys4] =!= 4, Return[{}]];
    temvar = Cases[sys4, HoldPattern[V2[x[_, var]]] | HoldPattern[V2[x[var, _]]], Infinity] // DeleteDuplicates;
    If[Length[temvar] < 4, Return[{}]];

    ptsAll = DeleteDuplicates[Join[
        Cases[sys4, HoldPattern[x[a_, var] | x[var, a_]] -> a, Infinity],
        Cases[remDen, HoldPattern[x[a_, var] | x[var, a_]] -> a, Infinity],
        Cases[remNum, HoldPattern[x[a_, var] | x[var, a_]] -> a, Infinity]
    ]];
    cutPts = DeleteDuplicates[Cases[sys4, HoldPattern[x[a_, var] | x[var, a_]] -> a, Infinity]];
    extraPts = Complement[ptsAll, cutPts];
    If[Length[cutPts] == 4 && Length[extraPts] == 1,
        Module[{invRes = DerivRes4CutInverted[sys4, defIdx, extraPower, var, extraPts[[1]],
                  remDen, remNum, replam, remain, deltaW, deferred, knownRules, traceTag, maxDW]},
            If[invRes =!= {}, Return[invRes]]
        ]
    ];

    eqs = Table[sys4[[j]] == If[j == defIdx, tau, 0], {j, 4}];
    solAll = Quiet[Solve[eqs, temvar]];
    If[solAll === {} || Head[solAll] === Solve, Return[{}]];
    solTau = solAll[[1]];

    detJTau = GramDetAt[sys4, var, solTau];
    detJData = RationalSqrtSeries[detJTau, tau, maxOrd];
    If[detJData === $Zero || detJData === $BranchPoint, Return[{}]];

    ratRemDen = Times @@ Select[remDen, FreeQ[#, \[Lambda]] &];
    lamRemDen = Select[remDen, ! FreeQ[#, \[Lambda]] &];
    Do[
        If[FreeQ[lamRemDen[[k]], var] && FreeQ[lamRemDen[[k]] /. replam, var],
            AppendTo[constLam, lamRemDen[[k]]],
            AppendTo[varLamPolys, lamRemDen[[k]] /. replam]
        ],
        {k, Length[lamRemDen]}
    ];

    numTau = Factor[remNum /. solTau];
    ratDenTau = Factor[ratRemDen /. solTau];
    If[numTau === 0 || ratDenTau === 0, Return[{}]];
    If[! FreeQ[{numTau, ratDenTau, detJTau}, HoldPattern[x[_, var]] | HoldPattern[x[var, _]]],
        Return[{}]
    ];

    sqDataList = Prepend[
        RationalSqrtSeries[Factor[# /. solTau], tau, maxOrd] & /@ varLamPolys,
        detJData
    ];
    If[MemberQ[sqDataList, $Zero | $BranchPoint], Return[{}]];

    baseSer = Series[(numTau / ratDenTau) * tau^(-extraPower), {tau, 0, maxOrd}];
    combSer = baseSer;
    Do[
        totalHalfOrd += sqDataList[[k]]["HalfOrder"];
        extraPS = Factor[extraPS * sqDataList[[k]]["PS"]];
        If[! NumericQ[sqDataList[[k]]["NS"]], AppendTo[extraNSList, sqDataList[[k]]["NS"]]];
        combSer = Series[combSer * sqDataList[[k]]["Series"], {tau, 0, maxOrd}],
        {k, Length[sqDataList]}
    ];
    combSer = Series[combSer * tau^(-totalHalfOrd) / extraPS, {tau, 0, maxOrd}];

    mTrue = If[Head[combSer] === SeriesData, -(combSer[[4]] / combSer[[6]]), 0];
    If[! IntegerQ[mTrue] || mTrue <= 0 || deltaW + (mTrue - 1) > maxDW, Return[{}]];

    cNeg1 = Factor[SeriesCoefficient[combSer, -1]];
    If[cNeg1 === 0, Return[{}]];

    extraDenFactor = Times @@ constLam;
    {MakeBranchFromExpr[
        cNeg1 / extraDenFactor,
        extraNSList, replam, Complement[remain, {var}],
        deltaW + (mTrue - 1), deferred, knownRules,
        traceTag <> ":4CutTau(m=" <> ToString[mTrue] <> ")", maxDW
    ]}
];

(* Helper: extract edge multiset from a monomial product/power of x[a,b] *)
ExtractEdgeMultiset[expr_] := Flatten[
    Replace[
        If[Head[expr] === Times, List @@ expr, {expr}],
        {Power[HoldPattern[x[a_, b_]], k_Integer?Positive] :> ConstantArray[Sort[{a, b}], k],
         HoldPattern[x[a_, b_]] :> {Sort[{a, b}]},
         _ -> {}},
        {1}
    ],
    1
];

(* Hidden 2-loop double-pole subgraphs: Motif A (3-pin conic, swapped-num conic, 4-pin paired conic) *)
DetectMotifA[integrand_, external_List] := Module[
    {denE, numE, loops, nbrs, nnbrs, branches = {}, motifNames = {}},
    denE = ExtractEdgeMultiset[Denominator[integrand]];
    numE = ExtractEdgeMultiset[Numerator[integrand]];
    loops = Complement[DeleteDuplicates[Flatten[Join[denE, numE]]], external];
    nbrs[v_] := Sort[Cases[denE, {v, a_} | {a_, v} :> a]];
    nnbrs[v_] := Sort[Cases[numE, {v, a_} | {a_, v} :> a]];

    Do[
        Module[{u = loops[[i]], v = loops[[j]], nu, nv, comm,
                extraDenU, extraDenV, extraNumU, extraNumV,
                remDenE, remNumE, a, b, c, newDen, newNum, remLoops, label},
            If[! MemberQ[denE, Sort[{u, v}]], Continue[]];
            nu = DeleteCases[nbrs[u], v];
            nv = DeleteCases[nbrs[v], u];
            comm = Intersection[nu, nv];
            If[Length[comm] < 3, Continue[]];

            extraDenU = Complement[nu, comm];
            extraDenV = Complement[nv, comm];
            extraNumU = nnbrs[u];
            extraNumV = nnbrs[v];

            (* Case A1 (pure 3-pin conic triangle) & Case A2 (swapped-numerator 3-pin conic double pole) *)
            If[Length[comm] == 3 &&
               ((extraDenU === {} && extraDenV === {} && extraNumU === {} && extraNumV === {}) ||
                (extraDenU === extraNumV && extraDenV === extraNumU && Length[extraDenU] == 1)),
                {a, b, c} = comm;
                remDenE = Select[denE, FreeQ[#, u | v] &];
                remNumE = Select[numE, FreeQ[#, u | v] &];
                newDen = Join[V2[x @@ #] & /@ remDenE, {V2[x[a, b]], V2[x[a, c]], V2[x[b, c]]}];
                newNum = V2[x @@ #] & /@ remNumE;
                Module[{canc = Cancel[(Times @@ newNum) / (Times @@ newDen)]},
                    newNum = FactorToList[Numerator[canc]];
                    newDen = FactorToList[Denominator[canc]];
                ];
                remLoops = Complement[loops, {u, v}];
                label = "MotifA(" <> ToString[u] <> "," <> ToString[v] <> ";{" <>
                    StringRiffle[ToString /@ comm, ","] <> "})";
                AppendTo[motifNames, label];
                AppendTo[branches, {newDen, newNum, {}, remLoops, 1, {}, {}, label}];
            ];

            (* Case A3 (4-pin paired conic double pole, e.g. I4_269) *)
            If[Length[comm] == 4 && extraDenU === {} && extraDenV === {} &&
               Length[extraNumU] == 1 && Length[extraNumV] == 1,
                Module[{q = extraNumU[[1]], p = extraNumV[[1]], detC},
                    If[MemberQ[denE, Sort[{p, q}]] &&
                       ContainsAll[nbrs[p], comm] && ContainsAll[nbrs[q], comm],
                        detC = Factor[Det[GramMatrix4[comm]]];
                        remDenE = Select[denE, FreeQ[#, u | v] &];
                        remNumE = Select[numE, FreeQ[#, u | v] &];
                        newDen = Join[V2[x @@ #] & /@ remDenE, FactorToList[detC]];
                        newNum = Join[V2[x @@ #] & /@ remNumE, {V2[x[p, q]]}];
                        Module[{canc = Cancel[(Times @@ newNum) / (Times @@ newDen)]},
                            newNum = FactorToList[Numerator[canc]];
                            newDen = FactorToList[Denominator[canc]];
                        ];
                        remLoops = Complement[loops, {u, v}];
                        label = "MotifA4Pin(" <> ToString[u] <> "," <> ToString[v] <> ";{" <>
                            StringRiffle[ToString /@ comm, ","] <> "})";
                        AppendTo[motifNames, label];
                        AppendTo[branches, {newDen, newNum, {}, remLoops, 1, {}, {}, label}];
                        If[DeleteCases[nbrs[p], q] === comm && DeleteCases[nbrs[q], p] === comm,
                            AppendTo[branches, {newDen, newNum, {}, remLoops, 0, {}, {},
                                "4PinSimple(" <> ToString[u] <> "," <> ToString[v] <> ")"}];
                        ];
                    ]
                ]
            ];
        ],
        {i, Length[loops]}, {j, i + 1, Length[loops]}
    ];
    <|"Branches" -> branches, "Motifs" -> motifNames|>
];

(* Hidden 2-loop double-pole subgraph: Motif B (shared 4-pin box pair with internal pin edge, e.g. I4_250) *)
DetectMotifB[integrand_, external_List] := Module[
    {denE, numE, loops, nbrs, nnbrs, branches = {}, motifNames = {}},
    denE = ExtractEdgeMultiset[Denominator[integrand]];
    numE = ExtractEdgeMultiset[Numerator[integrand]];
    loops = Complement[DeleteDuplicates[Flatten[Join[denE, numE]]], external];
    nbrs[v_] := Sort[Cases[denE, {v, a_} | {a_, v} :> a]];
    nnbrs[v_] := Sort[Cases[numE, {v, a_} | {a_, v} :> a]];

    Do[
        Module[{u = loops[[i]], v = loops[[j]], nu, nv, comm, pinEdges,
                extraDenU, extraDenV, extraNumU, extraNumV,
                remDenE, remNumE, detP, newDen, newNum, remLoops, label},
            If[MemberQ[denE, Sort[{u, v}]] || MemberQ[numE, Sort[{u, v}]], Continue[]];
            nu = nbrs[u];
            nv = nbrs[v];
            comm = Intersection[nu, nv];
            If[Length[comm] =!= 4, Continue[]];
            pinEdges = Select[Subsets[comm, {2}], MemberQ[denE, Sort[#]] &];
            If[pinEdges === {}, Continue[]];

            extraDenU = Complement[nu, comm];
            extraDenV = Complement[nv, comm];
            extraNumU = nnbrs[u];
            extraNumV = nnbrs[v];

            If[extraDenU === extraNumV && extraDenV === extraNumU,
                detP = Factor[Det[GramMatrix4[comm]]];
                remDenE = Select[denE, FreeQ[#, u | v] &];
                remNumE = Select[numE, FreeQ[#, u | v] &];
                newDen = Join[V2[x @@ #] & /@ remDenE, FactorToList[detP]];
                newNum = V2[x @@ #] & /@ remNumE;
                Module[{canc = Cancel[(Times @@ newNum) / (Times @@ newDen)]},
                    newNum = FactorToList[Numerator[canc]];
                    newDen = FactorToList[Denominator[canc]];
                ];
                remLoops = Complement[loops, {u, v}];
                label = "MotifB(" <> ToString[u] <> "," <> ToString[v] <> ";{" <>
                    StringRiffle[ToString /@ comm, ","] <> "})";
                AppendTo[motifNames, label];
                AppendTo[branches, {newDen, newNum, {}, remLoops, 0, {}, {}, label}];
            ];
        ],
        {i, Length[loops]}, {j, i + 1, Length[loops]}
    ];
    <|"Branches" -> branches, "Motifs" -> motifNames|>
];

(* Exact Conformal 3-Point Subgraph Reduction (k-loop 3-point periods, k >= 2, iterated):
   By exact 3-point conformal uniqueness, any k-loop subgraph S whose incident edges
   touch only S and 3 boundary vertices {a, b, c} with net conformal weights (wa, wb, wc)
   integrates to C_S * x[a,b]^-alpha * x[a,c]^-beta * x[b,c]^-gamma with DeltaW -> DeltaW + 1.
   Resolves 3-loop periods (I43, I86) and iterated 2+2-loop periods (I102). *)
Detect3PtConformalSubgraphs[integrand_, external_List, maxDW_Integer : 4] := Module[
    {denE0, numE0, loops0, branches = {}, motifNames = {}, seenStates = <||>, queue = {},
     reduceStep},
    denE0 = ExtractEdgeMultiset[Denominator[integrand]];
    numE0 = ExtractEdgeMultiset[Numerator[integrand]];
    loops0 = Sort@Complement[DeleteDuplicates[Flatten[Join[denE0, numE0]]], external];

    reduceStep[denE_List, numE_List, loops_List, dw_Integer, depth_Integer, traceLbl_String] := Module[
        {sSize, sub, subDen, subNum, bdy, a, b, c, wa, wb, wc, al, be, ga,
         remDen, remNum, addDen, addNum, canc, newDenE, newNumE, remLoops, lbl, stateKey},
        If[dw >= maxDW || Length[loops] < 2, Return[Null]];
        Do[
            Do[
                subDen = Select[denE, MemberQ[sub, #[[1]]] || MemberQ[sub, #[[2]]] &];
                subNum = Select[numE, MemberQ[sub, #[[1]]] || MemberQ[sub, #[[2]]] &];
                If[subDen === {}, Continue[]];
                bdy = Sort@Complement[DeleteDuplicates[Flatten[Join[subDen, subNum]]], sub];
                If[Length[bdy] =!= 3, Continue[]];
                {a, b, c} = bdy;
                wa = Count[subDen, e_ /; MemberQ[e, a]] - Count[subNum, e_ /; MemberQ[e, a]];
                wb = Count[subDen, e_ /; MemberQ[e, b]] - Count[subNum, e_ /; MemberQ[e, b]];
                wc = Count[subDen, e_ /; MemberQ[e, c]] - Count[subNum, e_ /; MemberQ[e, c]];
                If[OddQ[wa + wb + wc], Continue[]];
                al = (wa + wb - wc) / 2;
                be = (wa + wc - wb) / 2;
                ga = (wb + wc - wa) / 2;
                If[al < 0 || be < 0 || ga < 0 || al + be + ga < 1, Continue[]];
                remDen = Select[denE, FreeQ[#, Alternatives @@ sub] &];
                remNum = Select[numE, FreeQ[#, Alternatives @@ sub] &];
                addDen = Join[
                    ConstantArray[Sort[{a, b}], al],
                    ConstantArray[Sort[{a, c}], be],
                    ConstantArray[Sort[{b, c}], ga]
                ];
                canc = Cancel[(Times @@ (x @@@ remNum)) / (Times @@ (x @@@ Join[remDen, addDen]))];
                If[canc === 0, Continue[]];
                newNumE = ExtractEdgeMultiset[Numerator[canc]];
                newDenE = ExtractEdgeMultiset[Denominator[canc]];
                remLoops = Complement[loops, sub];
                lbl = If[traceLbl === "", "", traceLbl <> "+"] <>
                    "Conf3Pt(" <> StringRiffle[ToString /@ sub, ","] <> ";{" <>
                    StringRiffle[ToString /@ bdy, ","] <> "})";
                stateKey = {Sort[newDenE], Sort[newNumE], remLoops, dw + 1};
                If[! KeyExistsQ[seenStates, stateKey],
                    seenStates[stateKey] = True;
                    (* Emit k >= 3 or iterated reductions (single k=2 Motif A is already handled by DetectMotifA) *)
                    If[sSize >= 3 || depth >= 1 || remLoops === {},
                        Module[{dList = FactorToList[Denominator[canc] /. HoldPattern[x[p_, q_]] :> V2[x[p, q]]],
                                nList = FactorToList[Numerator[canc] /. HoldPattern[x[p_, q_]] :> V2[x[p, q]]]},
                            AppendTo[motifNames, lbl];
                            AppendTo[branches, {dList, nList, {}, remLoops, dw + 1, {}, {}, lbl}];
                        ];
                    ];
                    If[remLoops =!= {},
                        reduceStep[newDenE, newNumE, remLoops, dw + 1, depth + 1, lbl];
                    ];
                ];
            , {sub, Subsets[loops, {sSize}]}];
        , {sSize, 2, Min[4, Length[loops]]}];
    ];

    reduceStep[denE0, numE0, loops0, 0, 0, ""];
    <|"Branches" -> branches, "Motifs" -> motifNames|>
];


(* ========================================================================= *)
(*  SECTION 4: DEGREE >= 5 VERTEX CUTTING ENGINE (arXiv:2607.11645 Sec 2.1.2)*)
(*  Mechanism 1: Direct & Deferred 7-Point Gram Identity Solver (V2 algebra) *)
(*  Mechanism 2: Exact 6D Embedding-Space Chart Solver                       *)
(* ========================================================================= *)

ClearAll[
    GramMatrixV2, G5AsymMatrixV2, TwoBoxRootDuality, ComposeCutRules,
    ResolveSingleDeferredGram, ResolvePairDeferredGram, ResolveDeferredGram,
    Dot6, Eta6, ExtX6D, Xp6D, Xm6D, G4Mat6D,
    Curve3Pin6DCached, Curve3Pin6D, Surface2Pin6DCached, Surface2Pin6D,
    Fold3Pin16DCached, Fold3Pin16D, ProjectiveCutMeasure6D, Curve3PinGeneral6D,
    EvalRatModSqrt, BoxRoots6D,
    $LSGeoCache, ClearLSCaches, LSCacheStats,
    BoxRootsC3C3, BoxRootsS2Only, BoxRootsS2C3, BoxRootsFold1,
    Fold3Pin16DMeasure, QuarticSymCached,
    QuarticJInvariant, IteratedResidues, Res2Simple, Res1Fast6D, IteratedResidues6D,
    ParseConformalIntegrand, EvalUncutEdges6D, LoopAutomorphisms6D, DedupByLoopAuts6D,
    LeadingSingularities6D
];

(* --- Mechanism 1: Pure V2[x[a,b]] 7-Point Gram Identity Solver --- *)

GramMatrixV2[pts_List] := Table[
    If[i == j, 0, V2[x[pts[[i]], pts[[j]]]]],
    {i, Length[pts]}, {j, Length[pts]}
];

G5AsymMatrixV2[p4_List, a_, b_] := Module[{m = GramMatrixV2[p4], ua, ub},
    ua = V2[x[a, #]] & /@ p4;
    ub = V2[x[b, #]] & /@ p4;
    Join[{Prepend[ua, V2[x[a, b]]]}, MapThread[Prepend, {m, ub}]]
];

(* Exact 2-box-root duality identity when v1, v2 are opposite box roots of p4 *)
TwoBoxRootDuality[p4_List, a_, b_, rules_List] := Module[{D4, Bab, D6, psoDisc, discExpr, roots},
    D4 = Factor[Det[GramMatrixV2[p4]] /. rules];
    If[D4 === 0, Return[$Failed]];
    If[a === b,
        Bab = Factor[Det[GramMatrixV2[Append[p4, a]]] /. rules];
        Return[{Factor[-Bab / (2 D4)]}]
    ];
    Bab = Factor[Det[G5AsymMatrixV2[p4, a, b]] /. rules];
    D6 = Factor[Det[GramMatrixV2[Join[p4, {a, b}]]] /. rules];
    discExpr = Factor[-D6 / D4];
    psoDisc = PerfectSquareOut[discExpr];
    If[psoDisc[[2]] === 0, Return[{Factor[Bab / (2 D4)]}]];
    If[psoDisc[[2]] === 1 || NumericQ[psoDisc[[2]]],
        roots = {Factor[(Bab / D4 + psoDisc[[1]] * Sqrt[psoDisc[[2]]]) / 2],
                 Factor[(Bab / D4 - psoDisc[[1]] * Sqrt[psoDisc[[2]]]) / 2]};
        Return[DeleteDuplicates[roots]]
    ];
    {<|"Wsum" -> Factor[Bab / D4], "Wdiff2" -> discExpr, "D4" -> D4, "D6" -> D6, "Bab" -> Bab|>}
];

ComposeCutRules[oldRules_List, newRules_List] := Module[{updated},
    updated = Table[
        With[{lhs = r[[1]], rhs = Quiet[r[[2]] /. newRules]},
            If[FreeQ[rhs, ComplexInfinity | Indeterminate | DirectedInfinity],
                lhs -> Factor[rhs],
                Nothing
            ]
        ], {r, oldRules}];
    Join[updated, newRules]
];

(* Resolve a single deferred vertex v via det G_7 = 0.
   Eliminated vertices may participate in s7 (needed e.g. for I3_15 Cut 2),
   but any ratioExpr leaking an eliminated vertex is rejected (prevents I4_240 leakage). *)
ResolveSingleDeferredGram[br_List, v_, ext_List, timeLim_ : 3] := Module[
    {cutl = br[[1]], numl = br[[2]], replam = br[[3]], remain = br[[4]],
     deltaW = br[[5]], deferred = br[[6]], rules = br[[7]], trace = br[[8]],
     allExpr, remNbrs, q1, q2, activePts, allPts, elimPts, base, extras, s7List,
     forbVars, forbPat, applyRatio, hasElimQ},

    allExpr = Join[cutl, numl, Values[replam]];
    remNbrs = NbrsOfVertex[allExpr, v];
    If[remNbrs === {},
        Return[{{cutl, numl, replam, remain, deltaW, DeleteCases[deferred, v], rules, trace}}]
    ];
    If[Length[remNbrs] =!= 2, Return[{}]];
    {q1, q2} = remNbrs;

    activePts = DeleteDuplicates@Join[ext, remain, deferred];
    allPts = DeleteDuplicates@Join[activePts,
        Cases[{allExpr, Keys[rules], Values[rules]}, HoldPattern[x[a_, b_]] :> Sequence[a, b], Infinity]
    ];
    elimPts = Complement[allPts, activePts];
    hasElimQ[expr_] := elimPts =!= {} &&
        ! FreeQ[expr, HoldPattern[x[a_, b_]] /; MemberQ[elimPts, a] || MemberQ[elimPts, b]];

    Module[{cutWithV, activeCutWithV, baseAct, extrasAct, s7Act, s7Full},
        cutWithV = DeleteDuplicates@Cases[Keys[rules],
            HoldPattern[V2[x[a_, v]]] | HoldPattern[V2[x[v, a_]]] :> a];
        (* Prioritize 7-point Gram sets built purely from activePts (excluding already-eliminated
           Step-1 vertices from initRules that would contaminate s7 on 4-loop Case-1 graphs like I230/I265!),
           then fall back to s7 sets using elimPts (needed for 3-loop I3_15 where |activePts| < 7). *)
        activeCutWithV = Intersection[cutWithV, activePts];
        baseAct = DeleteDuplicates[Join[{v, q1, q2}, activeCutWithV]];
        extrasAct = Complement[activePts, baseAct];
        s7Act = Which[
            Length[baseAct] == 7, {baseAct},
            Length[baseAct] < 7 && Length[baseAct] + Length[extrasAct] >= 7,
                Join[baseAct, #] & /@ Subsets[extrasAct, {7 - Length[baseAct]}],
            Length[baseAct] > 7,
                Join[{v, q1, q2}, #] & /@ Subsets[Complement[baseAct, {v, q1, q2}], {4}],
            True, {}
        ];
        base = DeleteDuplicates[Join[{v, q1, q2}, cutWithV]];
        extras = Complement[allPts, base];
        s7Full = Which[
            Length[base] == 7, {base},
            Length[base] < 7 && Length[base] + Length[extras] >= 7,
                Join[base, #] & /@ Subsets[extras, {7 - Length[base]}],
            Length[base] > 7,
                Join[{v, q1, q2}, #] & /@ Subsets[Complement[base, {v, q1, q2}], {4}],
            True, {}
        ];
        s7List = If[s7Act =!= {}, s7Act, s7Full];
    ];
    forbVars = DeleteCases[
        V2[x[v, #]] & /@ DeleteCases[allPts, v],
        V2[x[v, q1]] | V2[x[v, q2]]
    ];
    forbPat = Alternatives @@ forbVars;

    applyRatio[ratioExpr_] := Module[{rRule, nRep, rat, n1, d1, rkPat = Alternatives @@ Keys[rules]},
        If[ratioExpr === 0 || hasElimQ[ratioExpr] || (Keys[rules] =!= {} && ! FreeQ[ratioExpr, rkPat]), Return[Nothing]];
        rRule = {V2[x[v, q1]] -> ratioExpr * V2[x[v, q2]]};
        nRep = Table[r[[1]] -> Factor[r[[2]] /. rRule], {r, replam}];
        rat = Quiet@Factor[((Times @@ numl)/(Times @@ cutl)) /. rRule];
        If[rat === 0 || ! FreeQ[rat, ComplexInfinity | Indeterminate | DirectedInfinity], Return[Nothing]];
        n1 = If[Head[Numerator[rat]] === Times, List @@ Numerator[rat], {Numerator[rat]}];
        d1 = If[Head[Denominator[rat]] === Times, List @@ Denominator[rat], {Denominator[rat]}];
        n1 = StripNumeric[n1]; d1 = StripNumeric[d1];
        nRep = Select[nRep, ! FreeQ[{d1, n1}, #[[1]]] &];
        If[! FreeQ[{d1, n1, Values[nRep]}, v], Return[Nothing]];
        {d1, n1, nRep, remain, deltaW, DeleteCases[deferred, v],
         ComposeCutRules[rules, rRule], trace <> "|Gram7(v=" <> ToString[v] <> ")"}
    ];

    Module[{linRatios = {}, quadRatios = {}, g7, facs, cleanFacs, ratSym, poly, deg, rSols, disc, psoD,
            rkPat = Alternatives @@ Keys[rules]},
        Do[
            g7 = TimeConstrained[Quiet@Factor[Det[GramMatrixV2[s7]] /. rules], timeLim, $Failed];
            If[g7 === $Failed || g7 === 0 || ! FreeQ[g7, ComplexInfinity | Indeterminate] ||
               (Keys[rules] =!= {} && ! FreeQ[g7, rkPat]), Continue[]];
            facs = FactorList[Numerator[g7]][[All, 1]];
            cleanFacs = Select[facs,
                ! FreeQ[#, V2[x[v, q1]]] && ! FreeQ[#, V2[x[v, q2]]] && FreeQ[#, forbPat] &
            ];
            Do[
                poly = Factor[fac /. V2[x[v, q1]] -> ratSym * V2[x[v, q2]]];
                poly = Cancel[poly / V2[x[v, q2]]^Exponent[poly, V2[x[v, q2]]]];
                If[! FreeQ[poly, V2[x[v, q2]]], Continue[]];
                deg = Exponent[poly, ratSym];
                If[deg == 1,
                    rSols = Select[Factor /@ (ratSym /. Solve[poly == 0, ratSym]), ! hasElimQ[#] &];
                    linRatios = Join[linRatios, rSols];
                ,
                    If[deg == 2,
                        disc = Factor[Discriminant[poly, ratSym]];
                        psoD = PerfectSquareOut[disc];
                        If[psoD[[2]] === 1 || FreeQ[psoD[[2]], Alternatives @@ Join[remain, deferred, elimPts]],
                            Module[{c2 = Coefficient[poly, ratSym, 2], c1 = Coefficient[poly, ratSym, 1], sr, qSols},
                                sr = If[psoD[[2]] === 1, psoD[[1]], psoD[[1]] * Sqrt[psoD[[2]]]];
                                qSols = Select[{Factor[(-c1 + sr)/(2 c2)], Factor[(-c1 - sr)/(2 c2)]}, ! hasElimQ[#] &];
                                quadRatios = Join[quadRatios, qSols];
                            ];
                        ];
                    ];
                ];
            , {fac, cleanFacs}];
            If[linRatios =!= {}, Break[]];
        , {s7, s7List}];
        If[linRatios =!= {}, Return[DeleteDuplicates[applyRatio /@ DeleteDuplicates[linRatios]]]];
        If[quadRatios =!= {}, Return[DeleteDuplicates[applyRatio /@ DeleteDuplicates[quadRatios]]]];
    ];
    {}
];

(* Resolve a pair of deferred vertices {v1, v2} sharing numerator edge V2[x[v1, v2]] *)
ResolvePairDeferredGram[br_List, {v1_, v2_}, ext_List, timeLim_ : 3] := Module[
    {cutl = br[[1]], numl = br[[2]], replam = br[[3]], remain = br[[4]],
     deltaW = br[[5]], deferred = br[[6]], rules = br[[7]], trace = br[[8]],
     allExpr, n1, n2, p1, p2, activePts, allPts, elimPts, base, extras, s7List,
     forbVars, forbPat, g7, facs, cleanFacs, R, poly, rVal, applyPairRatio, cut1, cut2, hasElimQ},

    allExpr = Join[cutl, numl, Values[replam]];
    If[FreeQ[numl, V2[x[v1, v2]]], Return[{}]];
    n1 = DeleteCases[NbrsOfVertex[allExpr, v1], v2];
    n2 = DeleteCases[NbrsOfVertex[allExpr, v2], v1];
    If[Length[n1] =!= 1 || Length[n2] =!= 1, Return[{}]];
    p1 = n1[[1]]; p2 = n2[[1]];

    activePts = DeleteDuplicates@Join[ext, remain, deferred];
    allPts = DeleteDuplicates@Join[activePts,
        Cases[{allExpr, Keys[rules], Values[rules]}, HoldPattern[x[a_, b_]] :> Sequence[a, b], Infinity]
    ];
    elimPts = Complement[allPts, activePts];
    hasElimQ[expr_] := elimPts =!= {} &&
        ! FreeQ[expr, HoldPattern[x[a_, b_]] /; MemberQ[elimPts, a] || MemberQ[elimPts, b]];

    applyPairRatio[ratioExpr_] := Module[{rRule, rat, nn, dd, nRep},
        If[hasElimQ[ratioExpr], Return[Nothing]];
        rRule = {V2[x[v1, v2]] -> ratioExpr * V2[x[v1, p1]] * V2[x[v2, p2]]};
        rat = Quiet@Factor[((Times @@ numl)/(Times @@ cutl)) /. rRule];
        If[rat === 0 || ! FreeQ[rat, ComplexInfinity | Indeterminate | DirectedInfinity], Return[Nothing]];
        nn = StripNumeric[If[Head[Numerator[rat]] === Times, List @@ Numerator[rat], {Numerator[rat]}]];
        dd = StripNumeric[If[Head[Denominator[rat]] === Times, List @@ Denominator[rat], {Denominator[rat]}]];
        nRep = Select[replam, ! FreeQ[{dd, nn}, #[[1]]] &];
        If[! FreeQ[{dd, nn, Values[nRep]}, v1 | v2], Return[Nothing]];
        Module[{lamSqRules},
            lamSqRules = Table[Factor[r[[2]]] -> r[[1]]^2, {r, nRep}];
            rat = Factor[(Times @@ nn /. lamSqRules) / (Times @@ dd)];
            nn = StripNumeric[If[Head[Numerator[rat]] === Times, List @@ Numerator[rat], {Numerator[rat]}]];
            dd = StripNumeric[If[Head[Denominator[rat]] === Times, List @@ Denominator[rat], {Denominator[rat]}]];
            nRep = Select[nRep, ! FreeQ[{dd, nn}, #[[1]]] &];
        ];
        {dd, nn, nRep, remain, deltaW, DeleteCases[deferred, v1 | v2],
         ComposeCutRules[rules, rRule], trace <> "|Gram7Pair(" <> ToString[v1] <> "," <> ToString[v2] <> ")"}
    ];

    cut1 = Sort@Cases[rules, Rule[HoldPattern[V2[x[a_, v1]]] | HoldPattern[V2[x[v1, a_]]], 0] :> a];
    cut2 = Sort@Cases[rules, Rule[HoldPattern[V2[x[a_, v2]]] | HoldPattern[V2[x[v2, a_]]], 0] :> a];
    If[Length[cut1] == 4 && cut1 === cut2 && p1 === p2,
        Module[{wList = TwoBoxRootDuality[cut1, p1, p2, rules]},
            If[ListQ[wList] && Length[wList] == 1 && FreeQ[wList[[1]], Association],
                Return[DeleteDuplicates[{applyPairRatio[Factor[1 / wList[[1]]]]}]]
            ];
        ];
    ];

    base = DeleteDuplicates[{v1, v2, p1, p2}];
    extras = Complement[allPts, base];
    s7List = If[Length[base] + Length[extras] >= 7,
        Join[base, #] & /@ Subsets[extras, {7 - Length[base]}], {}
    ];
    forbVars = DeleteCases[
        Join[V2[x[v1, #]] & /@ DeleteCases[allPts, v1], V2[x[v2, #]] & /@ DeleteCases[allPts, v2]],
        V2[x[v1, v2]] | V2[x[v1, p1]] | V2[x[v2, p2]]
    ];
    forbPat = Alternatives @@ forbVars;

    Module[{rkPat = Alternatives @@ Keys[rules]},
    Do[
        g7 = TimeConstrained[Quiet@Factor[Det[GramMatrixV2[s7]] /. rules], timeLim, $Failed];
        If[g7 === $Failed || g7 === 0 || ! FreeQ[g7, ComplexInfinity | Indeterminate] ||
           (Keys[rules] =!= {} && ! FreeQ[g7, rkPat]), Continue[]];
        facs = FactorList[Numerator[g7]][[All, 1]];
        cleanFacs = Select[facs,
            ! FreeQ[#, V2[x[v1, v2]]] && ! FreeQ[#, V2[x[v1, p1]]] && ! FreeQ[#, V2[x[v2, p2]]] && FreeQ[#, forbPat] &
        ];
        Do[
            poly = Factor[fac /. V2[x[v1, v2]] -> R * V2[x[v1, p1]] * V2[x[v2, p2]]];
            poly = Cancel[poly / (V2[x[v1, p1]] * V2[x[v2, p2]])];
            If[FreeQ[poly, V2[x[v1, p1]] | V2[x[v2, p2]]] && Exponent[poly, R] == 1,
                rVal = Factor[R /. Solve[poly == 0, R][[1]]];
                If[rVal =!= 0 && ! hasElimQ[rVal] && (Keys[rules] === {} || FreeQ[rVal, rkPat]),
                    Return[DeleteDuplicates[{applyPairRatio[rVal]}], Module]
                ];
            ];
        , {fac, cleanFacs}];
    , {s7, s7List}];
    ];
    {}
];

(* Fixed-point deferred Gram resolution pass on an 8-element branch *)
ResolveDeferredGram[br_List, ext_List : {1, 2, 3, 4}, timeLim_ : 3] := Module[
    {queue = {br}, done = {}, cur, defs, resolved, didAny, guard = 0},
    While[queue =!= {} && guard < 32,
        guard++;
        cur = First[queue]; queue = Rest[queue];
        defs = cur[[6]];
        If[defs === {}, AppendTo[done, cur]; Continue[]];
        didAny = False;
        Do[
            resolved = ResolveSingleDeferredGram[cur, v, ext, timeLim];
            If[resolved =!= {},
                queue = Join[queue, resolved];
                didAny = True;
                Break[];
            ];
        , {v, defs}];
        If[didAny, Continue[]];
        Do[
            resolved = ResolvePairDeferredGram[cur, pr, ext, timeLim];
            If[resolved =!= {},
                queue = Join[queue, resolved];
                didAny = True;
                Break[];
            ];
        , {pr, Subsets[defs, {2}]}];
        If[didAny, Continue[]];
        AppendTo[done, cur];
    ];
    done
];


(* --- Mechanism 2: Exact 6D Embedding-Space Chart Solver --- *)

Dot6[a_, b_] := a[[1]] b[[2]] + a[[2]] b[[1]] - a[[3]] b[[4]] - a[[4]] b[[3]] - a[[5]] b[[6]] - a[[6]] b[[5]];
Eta6 = {{0, 1, 0, 0, 0, 0}, {1, 0, 0, 0, 0, 0}, {0, 0, 0, -1, 0, 0},
        {0, 0, -1, 0, 0, 0}, {0, 0, 0, 0, 0, -1}, {0, 0, 0, 0, -1, 0}};
ExtX6D = {
    {1, 0, 0, 0, 0, 0},       (* X1 *)
    {1, z*zz, z, zz, 0, 0},   (* X2 *)
    {1, 1, 1, 1, 0, 0},       (* X3 *)
    {0, 1, 0, 0, 0, 0}        (* X4 *)
};
Xp6D = {0, 0, 0, 0, 1, 0};
Xm6D = {0, 0, 0, 0, 0, 1};

G4Mat6D[pts_List] := Table[If[i == j, 0, Dot6[pts[[i]], pts[[j]]]], {i, 4}, {j, 4}];

Curve3Pin6DCached[skip_Integer] := Curve3Pin6DCached[skip] = Module[{Y, y1, y2, y3, y4, y5, eqs, sol},
    Y = {y1, y2, y3, y4, y5, $lsCurveT};
    eqs = Join[
        Table[Dot6[Y, ExtX6D[[i]]] == If[i == skip, 1, 0], {i, 1, 4}],
        {Dot6[Y, Y] == 0}
    ];
    sol = Solve[eqs, {y1, y2, y3, y4, y5}][[1]];
    Factor[Y /. sol]
];
Curve3Pin6D[skip_Integer, t_] := Curve3Pin6DCached[skip] /. $lsCurveT -> t;

Surface2Pin6DCached[{i_Integer, j_Integer}] := Surface2Pin6DCached[{i, j}] = Catch@Module[
    {Y, y1, y2, y3, y4, eqs, det, sol, freeV, allV},
    allV = {y1, y2, y3, y4};
    Y = {y1, y2, y3, y4, y1*y2 - y3*y4, 1};
    eqs = {Dot6[Y, ExtX6D[[i]]] == 0, Dot6[Y, ExtX6D[[j]]] == 0};
    Do[
        det = Factor[Det[D[{Dot6[Y, ExtX6D[[i]]], Dot6[Y, ExtX6D[[j]]]}, {pair}]]];
        If[det =!= 0,
            sol = Solve[eqs, pair][[1]];
            freeV = Complement[allV, pair];
            Throw[{Factor[Y /. sol /. Thread[freeV -> {$lsSurfA, $lsSurfB}]], det}];
        ];
    , {pair, Subsets[allV, {2}]}];
    $Failed
];
Surface2Pin6D[{i_Integer, j_Integer}, a_, b_] := Surface2Pin6DCached[{i, j}] /. {$lsSurfA -> a, $lsSurfB -> b};

(* 1-pin 3-fold in 6D embedding space for arbitrary external pin e in {1,2,3,4} *)
Fold3Pin16DCached[e_Integer] := Fold3Pin16DCached[e] = Catch@Module[
    {Y, y1, y2, y3, y4, eq, allV, d, sol, freeV},
    allV = {y1, y2, y3, y4};
    Y = {y1, y2, y3, y4, y1*y2 - y3*y4, 1};
    eq = Dot6[Y, ExtX6D[[e]]];
    Do[
        d = Factor[D[eq, v]];
        If[d =!= 0,
            sol = Solve[eq == 0, v][[1]];
            freeV = Complement[allV, {v}];
            Throw[{Factor[Y /. sol /. Thread[freeV -> {$lsFoldA, $lsFoldB, $lsFoldC}]], d}];
        ];
    , {v, allV}];
    $Failed
];
Fold3Pin16D[e_Integer, a_, b_, c_] := Fold3Pin16DCached[e] /. {$lsFoldA -> a, $lsFoldB -> b, $lsFoldC -> c};

(* Exact choice-invariant projective 6D cut measure for k-pin (4-k)-parameter charts *)
ProjectiveCutMeasure6D[Y_List, pins_List, params_List] := Catch@Module[
    {k = Length[pins], m = Length[params], dYs, covs, basis = IdentityMatrix[6], num, den},
    If[k + m =!= 4, Throw[$Failed]];
    dYs = Table[D[Y, p], {p, params}];
    covs = Join[{Y}, pins] . Eta6;
    Do[
        den = Factor[Det[covs[[All, cols]]]];
        If[den =!= 0,
            num = Factor[Det[Join[{Y}, dYs, basis[[cols]]]]];
            Throw[Factor[num / den]]
        ];
    , {cols, Subsets[Range[6], {k + 1}]}];
    $Failed
];

(* Generalized 3-pin null curve in 6D for arbitrary null vectors {P1, P2, P3}
   Detects degenerate 2-null-line conics ("NullLine") and smooth rational conics ("SmoothConic"). *)
Options[Curve3PinGeneral6D] = {"NullLinesOnly" -> False};
Curve3PinGeneral6D[{P1_, P2_, P3_}, t_, OptionsPattern[]] := Module[
    {M, ns, v1, v2, v3, y, q, c1, c2, c3, fl, lins, curves = {}, diag, idx0, vec, g, lam},
    M = {P1, P2, P3} . Eta6;
    ns = Factor /@ NullSpace[M];
    If[Length[ns] =!= 3, Return[{}]];
    {v1, v2, v3} = ns;
    y = c1*v1 + c2*v2 + c3*v3;
    q = Factor[Dot6[y, y]];
    If[q === 0, Return[{}]];
    fl = FactorList[Numerator[Together[q]]];
    lins = Select[fl[[2 ;; All, 1]],
        PolynomialQ[#, {c1, c2, c3}] &&
        Exponent[# /. {c1 -> lam*c1, c2 -> lam*c2, c3 -> lam*c3}, lam] == 1 &
    ];
    If[Length[lins] == 2,
        Do[
            Module[{sol = First@Quiet@Solve[lin == 0, {c1, c2, c3}], freeV, pr},
                freeV = Complement[{c1, c2, c3}, Keys[sol]];
                pr = Join[sol /. {freeV[[1]] -> 1, freeV[[2]] -> t}, {freeV[[1]] -> 1, freeV[[2]] -> t}];
                vec = Factor[y /. pr];
                vec = Factor[vec * (Times @@ DeleteDuplicates[Denominator /@ vec])];
                g = PolynomialGCD @@ vec; If[g =!= 0 && g =!= 1, vec = Factor[vec / g]];
                AppendTo[curves, <|"Y" -> vec, "Type" -> "NullLine"|>]
            ];
        , {lin, lins}];
        Return[curves]
    ];
    If[TrueQ[OptionValue["NullLinesOnly"]], Return[{}]];
    diag = {Coefficient[q, c1, 2], Coefficient[q, c2, 2], Coefficient[q, c3, 2]};
    idx0 = FirstPosition[diag, 0, None];
    If[idx0 =!= None,
        idx0 = First[idx0];
        Module[{cVar = {c1, c2, c3}[[idx0]], oVars = Delete[{c1, c2, c3}, idx0], sol},
            sol = First@Solve[(q /. {oVars[[1]] -> 1, oVars[[2]] -> t}) == 0, cVar];
            vec = Factor[y /. sol /. {oVars[[1]] -> 1, oVars[[2]] -> t}];
            vec = Factor[vec * (Times @@ DeleteDuplicates[Denominator /@ vec])];
            g = PolynomialGCD @@ vec; If[g =!= 0 && g =!= 1, vec = Factor[vec / g]];
            Return[{<|"Y" -> vec, "Type" -> "SmoothConic"|>}];
        ];
    ];
    {}
];

(* Exact rational even-part reduction modulo sqSym^2 = q0 *)
EvalRatModSqrt[expr_, sqSym_, q0_] := Module[{rat, n, d, n0, n1, d0, d1, bot},
    rat = Together[expr];
    If[rat === 0, Return[0]];
    n = PolynomialRemainder[Numerator[rat], sqSym^2 - q0, sqSym];
    d = PolynomialRemainder[Denominator[rat], sqSym^2 - q0, sqSym];
    n0 = Coefficient[n, sqSym, 0]; n1 = Coefficient[n, sqSym, 1];
    d0 = Coefficient[d, sqSym, 0]; d1 = Coefficient[d, sqSym, 1];
    bot = Factor[d0^2 - d1^2 * q0];
    If[bot === 0, Return[$Failed]];
    Factor[(n0*d0 - n1*d1*q0) / bot]
];

Options[BoxRoots6D] = {"AllowSqrt" -> False};
BoxRoots6D[P4_List, OptionsPattern[]] := Module[{ns, uV, vV, a, b, c, disc, pso, sr, Ys, g4d, psoG},
    g4d = Factor[Det[G4Mat6D[P4]]];
    If[g4d === 0, Return[$Failed]];
    psoG = FastPSO[g4d];
    If[! OptionValue["AllowSqrt"] && psoG[[2]] =!= 1 && ! NumericQ[psoG[[2]]],
        Return[<|"NonSquareG4" -> psoG[[2]], "G4Det" -> g4d|>]
    ];
    ns = Factor /@ NullSpace[P4 . Eta6];
    If[Length[ns] =!= 2, Return[$Failed]];
    {uV, vV} = ns;
    uV = Factor[uV * (Times @@ DeleteDuplicates[Denominator /@ uV])];
    vV = Factor[vV * (Times @@ DeleteDuplicates[Denominator /@ vV])];
    a = Factor[Dot6[vV, vV]]; b = Factor[2*Dot6[uV, vV]]; c = Factor[Dot6[uV, uV]];
    If[a === 0,
        Ys = {vV, Factor[b*uV - c*vV]},
        disc = Factor[b^2 - 4*a*c]; pso = FastPSO[disc];
        If[! OptionValue["AllowSqrt"] && pso[[2]] =!= 1 && ! NumericQ[pso[[2]]],
            Return[<|"NonSquareDisc" -> pso[[2]], "G4Det" -> g4d|>]
        ];
        sr = pso[[1]] * Sqrt[pso[[2]]];
        Ys = {Factor[2*a*uV + (-b + sr)*vV], Factor[2*a*uV + (-b - sr)*vV]};
    ];
    Ys = Table[
        Module[{g = PolynomialGCD @@ y}, If[g =!= 0 && g =!= 1, Factor[y / g], y]],
        {y, Ys}
    ];
    <|"Roots" -> Ys, "G4Det" -> g4d, "Jac" -> psoG[[1]] * Sqrt[psoG[[2]]], "G4PSO" -> psoG|>
];

(* Bounded universal 6D geometry cache (finite tables <= 1000 entries across all 4-pt topologies) *)
$LSGeoCache = <||>;
ClearLSCaches[] := ($LSGeoCache = <||>; Null);
LSCacheStats[] := <|"Entries" -> Length[$LSGeoCache], "ByteCount" -> ByteCount[$LSGeoCache]|>;

BoxRootsC3C3[skC_Integer, skD_Integer, sub_List, t_, allowSqrt_ : False, timeLim_ : 3] := Module[
    {key = {"C3C3", skC, skD, sub, TrueQ[allowSqrt]}, val},
    If[KeyExistsQ[$LSGeoCache, key],
        Return[$LSGeoCache[key] /. $lsTR -> t]
    ];
    val = TimeConstrained[
        BoxRoots6D[Join[ExtX6D[[sub]], {Curve3Pin6D[skC, 1], Curve3Pin6D[skD, $lsTR]}],
            "AllowSqrt" -> TrueQ[allowSqrt]],
        timeLim, $Failed
    ];
    If[val =!= $Failed && Length[$LSGeoCache] < 1000, $LSGeoCache[key] = val];
    val /. $lsTR -> t
];

BoxRootsS2Only[subC_List, subB3_List, a_, b_, timeLim_ : 3] := Module[
    {key = {"S2Only", subC, subB3}, val, YC},
    If[KeyExistsQ[$LSGeoCache, key],
        Return[$LSGeoCache[key] /. {$lsSurfA -> a, $lsSurfB -> b}]
    ];
    YC = Surface2Pin6D[subC, $lsSurfA, $lsSurfB][[1]];
    val = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subB3]], {YC}]], timeLim, $Failed];
    If[val =!= $Failed && Length[$LSGeoCache] < 1000, $LSGeoCache[key] = val];
    val /. {$lsSurfA -> a, $lsSurfB -> b}
];

BoxRootsS2C3[subC_List, skD_Integer, subA2_List, a_, b_, timeLim_ : 3] := Module[
    {key = {"S2C3", subC, skD, subA2}, val, YC, YD},
    If[KeyExistsQ[$LSGeoCache, key],
        Return[$LSGeoCache[key] /. {$lsSurfA -> a, $lsSurfB -> b}]
    ];
    YC = Surface2Pin6D[subC, $lsSurfA, $lsSurfB][[1]];
    YD = Curve3Pin6D[skD, 1];
    val = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subA2]], {YC, YD}]], timeLim, $Failed];
    If[val =!= $Failed && Length[$LSGeoCache] < 1000, $LSGeoCache[key] = val];
    val /. {$lsSurfA -> a, $lsSurfB -> b}
];

(* Universal 6D cache for Surface2Pin(sub3, a, b) cut by Dot6[Y3, Curve3Pin(sk, tVal)] == 0 *)
ClearAll[Surface2CutC3Cached];
Surface2CutC3Cached[sk_Integer, sub3_List, isUnitT_ : True, tVar_ : $lsTR, aVar_ : $lsSurfA, bVar_ : $lsSurfB] := Module[
    {key = {"S2CutC3", sk, sub3, TrueQ[isUnitT]}, val, Y30, j30, Yc, eq3, fl, lins, out = {}, tSym},
    If[KeyExistsQ[$LSGeoCache, key],
        Return[$LSGeoCache[key] /. {$lsTR -> tVar, $lsSurfA -> aVar, $lsSurfB -> bVar}]
    ];
    tSym = If[TrueQ[isUnitT], 1, $lsTR];
    {Y30, j30} = Surface2Pin6D[sub3, $lsSurfA, $lsSurfB];
    j30 = ProjectiveCutMeasure6D[Y30, ExtX6D[[sub3]], {$lsSurfA, $lsSurfB}];
    Yc = Curve3Pin6D[sk, tSym];
    eq3 = Factor[Dot6[Y30, Yc]];
    fl = FactorList[Numerator[Together[eq3]]][[2 ;; All, 1]];
    lins = Select[fl, PolynomialQ[#, {$lsSurfA, $lsSurfB}] && (Exponent[#, $lsSurfB] == 1 || Exponent[#, $lsSurfA] == 1) &];
    Do[
        Module[{sV = If[Exponent[lf, $lsSurfB] == 1, $lsSurfB, $lsSurfA],
                rV = If[Exponent[lf, $lsSurfB] == 1, $lsSurfA, $lsSurfB], sol, j3cut, Y3},
            sol = First@Quiet@Solve[lf == 0, sV];
            j3cut = Factor[D[eq3, sV] /. sol];
            If[j3cut =!= 0,
                Y3 = Factor[Y30 /. sol];
                AppendTo[out, <|"Y3" -> Y3, "j30" -> j30, "j3cut" -> j3cut, "rV" -> rV|>];
            ];
        ];
    , {lf, lins}];
    val = out;
    If[Length[$LSGeoCache] < 1000, $LSGeoCache[key] = val];
    val /. {$lsTR -> tVar, $lsSurfA -> aVar, $lsSurfB -> bVar}
];

Fold3Pin16DMeasure[e0_Integer, s_, t_] := Module[
    {key = {"Fold1M", e0}, val, Y0raw, j0, Y0},
    If[KeyExistsQ[$LSGeoCache, key],
        Return[$LSGeoCache[key] /. {$lsFoldA -> s, $lsFoldB -> t}]
    ];
    Y0raw = Fold3Pin16D[e0, $lsFoldA, $lsFoldB, $lsR];
    If[Y0raw === $Failed, Return[$Failed]];
    j0 = Factor[ProjectiveCutMeasure6D[Y0raw[[1]], {ExtX6D[[e0]]}, {$lsFoldA, $lsFoldB, $lsR}] /. $lsR -> 1];
    Y0 = Factor[Y0raw[[1]] /. $lsR -> 1];
    val = {Y0, j0};
    If[Length[$LSGeoCache] < 1000, $LSGeoCache[key] = val];
    val /. {$lsFoldA -> s, $lsFoldB -> t}
];

BoxRootsFold1[e0_Integer, sub3_List, s_, t_, timeLim_ : 3] := Module[
    {key = {"Fold1BR", e0, sub3}, val, ym},
    If[KeyExistsQ[$LSGeoCache, key],
        Return[$LSGeoCache[key] /. {$lsFoldA -> s, $lsFoldB -> t}]
    ];
    ym = Fold3Pin16DMeasure[e0, $lsFoldA, $lsFoldB];
    If[ym === $Failed, Return[$Failed]];
    val = TimeConstrained[BoxRoots6D[Join[ExtX6D[[sub3]], {ym[[1]]}], "AllowSqrt" -> True], timeLim, $Failed];
    If[val =!= $Failed && Length[$LSGeoCache] < 1000, $LSGeoCache[key] = val];
    val /. {$lsFoldA -> s, $lsFoldB -> t}
];

QuarticSymCached[sC_List, sD_List, sA_List, sB_List, aDVar_] := Module[
    {key = {"QuarticSym", sC, sD, sA, sB}, val},
    If[KeyExistsQ[$LSGeoCache, key],
        Return[$LSGeoCache[key] /. $lsSurfAD -> aDVar]
    ];
    val = TimeConstrained[Module[
        {aC, bC, YC, JC, YD, JD, pA, pB, solP, sqs, q},
        {YC, JC} = Surface2Pin6D[sC, aC, bC];
        {YD, JD} = Surface2Pin6D[sD, $lsSurfAD, 1];
        pA = FastPSO[Det[G4Mat6D[Join[ExtX6D[[sA]], {YC, YD}]]]];
        pB = FastPSO[Det[G4Mat6D[Join[ExtX6D[[sB]], {YC, YD}]]]];
        If[pA[[2]] =!= 1 || pB[[2]] =!= 1, Return[None]];
        solP = Quiet@Solve[{pA[[1]] == 0, pB[[1]] == 0}, {aC, bC}];
        If[! ListQ[solP] || Length[solP] =!= 2, Return[None]];
        sqs = DeleteDuplicates@Cases[Factor[aC /. solP[[1]]],
            Power[base_ /; ! FreeQ[base, $lsSurfAD], Rational[1, 2]] :> base, Infinity];
        If[sqs === {}, Return[None]];
        q = FastPSO[sqs[[1]]][[2]];
        If[Exponent[q, $lsSurfAD] >= 3, q, None]
    ], 2, None];
    If[Length[$LSGeoCache] < 1000, $LSGeoCache[key] = val];
    val /. $lsSurfAD -> aDVar
];

QuarticJInvariant[poly_, var_] := Module[{e, dC, c, b, a, I2, J3, den},
    {e, dC, c, b, a} = Table[Coefficient[poly, var, k], {k, 0, 4}];
    I2 = 12*a*e - 3*b*dC + c^2;
    J3 = 72*a*c*e + 9*b*c*dC - 27*a*dC^2 - 27*e*b^2 - 2*c^3;
    den = Factor[4*I2^3 - J3^2];
    If[den === 0, Return[Indeterminate]];
    Factor[256 * I2^3 / den]
];

IteratedResidues[expr_, {}, timeLim_ : 3] := {Factor[expr]};
IteratedResidues[expr_, vars_List, timeLim_ : 3] := Module[
    {v = First[vars], rest = Rest[vars], facs, poles, resList = {}, r},
    facs = Select[FactorList[Denominator[expr]][[All, 1]], ! FreeQ[#, v] &];
    poles = DeleteDuplicates[Join[{0, Infinity},
        Flatten[If[Exponent[#, v] == 1, v /. Quiet@Solve[# == 0, v], {}] & /@ facs]
    ]];
    Do[
        r = TimeConstrained[Quiet@Factor[Residue[expr, {v, p}]], timeLim, $Failed];
        If[r =!= $Failed && r =!= 0 && FreeQ[r, ComplexInfinity | Indeterminate | DirectedInfinity | Residue],
            resList = Join[resList, IteratedResidues[r, rest, timeLim]];
        ];
    , {p, poles}];
    DeleteDuplicates[resList]
];

Res2Simple[f2_, {v1_, v2_}, timeLim_ : 3] := Module[
    {tStart = AbsoluteTime[], facs, degMap, d1, d2, res = {}, sol, J, fC, val, rem, perLim, lam},
    facs = Select[FactorList[Denominator[f2]][[All, 1]], ! FreeQ[#, v1 | v2] &];
    If[Length[facs] < 2, Return[{}]];
    degMap = AssociationMap[
        If[PolynomialQ[#, {v1, v2}], Exponent[# /. {v1 -> lam*v1, v2 -> lam*v2}, lam], 99] &,
        facs
    ];
    Do[
        rem = timeLim - (AbsoluteTime[] - tStart);
        If[rem <= 0.02, Break[]];
        d1 = degMap[pr[[1]]]; d2 = degMap[pr[[2]]];
        If[Min[d1, d2] > 2 || Max[d1, d2] > 3, Continue[]];
        perLim = Min[0.45, rem];
        sol = TimeConstrained[Quiet@Solve[Thread[pr == 0], {v1, v2}], perLim, {}];
        If[ListQ[sol],
            Do[
                rem = timeLim - (AbsoluteTime[] - tStart);
                If[rem <= 0.02, Break[]];
                If[Length[s] == 2 && FreeQ[Values[s], v1 | v2],
                    J = Factor[Det[D[pr, {{v1, v2}}]] /. s];
                    If[J =!= 0,
                        fC = Cancel[f2 * (Times @@ pr)];
                        val = TimeConstrained[Quiet@Factor[Together[(fC /. s) / J]], Min[0.45, rem], $Failed];
                        If[val =!= $Failed && val =!= 0 && FreeQ[val, ComplexInfinity | Indeterminate | DirectedInfinity | Factor],
                            AppendTo[res, CanonicalizeLS[val]];
                        ];
                    ];
                ];
            , {s, sol}];
        ];
    , {pr, Subsets[facs, {2}]}];
    DeleteDuplicates[res]
];

(* Higher-pole-aware fast 1-variable Laurent residue extractor for 6D charts:
   - Evaluates simple linear poles and simple/holomorphic infinity poles directly in factored form
     (exact, 10-50x faster than Series); uses Series for higher poles (mult >= 2) and non-polynomials.
   - Always extracts coordinate-invariant Cauchy residue c_{-1} (preserves DeltaW).
   - At higher poles (order m >= 2) where c_{-1} == 0 (pure higher pole) OR at the final
     integration variable (when dw + m - 1 <= maxDW), extracts leading derivative-residue c_{-m}.
   - Also extracts simple quadratic poles (producing algebraic Sqrt[...] LS on the last variable). *)
Res1Fast6D[expr_, v_, isLast_ : False, maxDW_ : 2, timeLim_ : 2] := Module[
    {ex, num, den, flFull, quadFacs, res0 = {}, hp = <||>, alg = {},
     f, mult, lead, p, otherDen, ser, ord, c1, cm, tInv = $lsTInv, degN, degD, needSeriesInf = True},
    ex = TimeConstrained[Quiet@Factor[expr], timeLim, $Failed];
    If[ex === $Failed || ex === 0 || ! FreeQ[ex, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
        Return[<|"w0" -> {}, "hp" -> <||>, "alg" -> {}|>]
    ];
    num = Numerator[ex];
    den = Denominator[ex];
    flFull = FactorList[den];
    Do[
        {f, mult} = flFull[[idx]];
        If[PolynomialQ[f, v] && Exponent[f, v] == 1,
            lead = Coefficient[f, v, 1];
            p = Factor[-Coefficient[f, v, 0] / lead];
            If[mult === 1,
                (* Fast exact simple-pole Cauchy residue directly in factored form *)
                otherDen = Times @@ (Power[#[[1]] /. v -> p, #[[2]]] & /@ Delete[flFull, idx]);
                c1 = If[otherDen === 0, $Failed,
                    TimeConstrained[Quiet@Factor[(num /. v -> p) / (lead * otherDen)], timeLim, $Failed]
                ];
                If[c1 =!= $Failed && FreeQ[c1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                    If[c1 =!= 0, AppendTo[res0, c1]];
                    Continue[]
                ];
            ];
            (* Higher pole (mult >= 2) or fallback: exact Laurent expansion *)
            ser = TimeConstrained[Quiet@Series[ex, {v, p, 0}], timeLim, $Failed];
            If[Head[ser] === SeriesData && IntegerQ[ser[[6]]] && ser[[6]] == 1,
                ord = -ser[[4]];
                If[IntegerQ[ord] && ord >= 1,
                    c1 = TimeConstrained[Quiet@Factor[SeriesCoefficient[ser, -1]], timeLim, $Failed];
                    If[c1 =!= $Failed && c1 =!= 0 && FreeQ[c1, ComplexInfinity | Indeterminate | DirectedInfinity],
                        AppendTo[res0, c1]
                    ];
                    If[ord >= 2,
                        Do[
                            cm = TimeConstrained[Quiet@Factor[SeriesCoefficient[ser, -j]], timeLim, $Failed];
                            If[cm =!= $Failed && cm =!= 0 && FreeQ[cm, ComplexInfinity | Indeterminate | DirectedInfinity],
                                hp[j - 1] = Append[Lookup[hp, j - 1, {}], cm]
                            ];
                        , {j, 2, Min[ord, maxDW + 1]}];
                    ];
                ];
            ];
        ];
    , {idx, 2, Length[flFull]}];
    (* Residue at v = Infinity: exact degree shortcut for holomorphic & simple poles *)
    If[PolynomialQ[num, v] && PolynomialQ[den, v],
        degN = Exponent[num, v];
        degD = Exponent[den, v];
        Which[
            degD - degN >= 2,
                needSeriesInf = False,
            degD - degN == 1,
                needSeriesInf = False;
                c1 = TimeConstrained[Quiet@Factor[-Coefficient[num, v, degN] / Coefficient[den, v, degD]], timeLim, $Failed];
                If[c1 =!= $Failed && c1 =!= 0 && FreeQ[c1, ComplexInfinity | Indeterminate | DirectedInfinity],
                    AppendTo[res0, c1]
                ]
        ];
    ];
    If[needSeriesInf,
        ser = TimeConstrained[Quiet@Series[-(1 / tInv^2) * (ex /. v -> 1 / tInv), {tInv, 0, 0}], timeLim, $Failed];
        If[Head[ser] === SeriesData && IntegerQ[ser[[6]]] && ser[[6]] == 1,
            ord = -ser[[4]];
            If[IntegerQ[ord] && ord >= 1,
                c1 = TimeConstrained[Quiet@Factor[SeriesCoefficient[ser, -1]], timeLim, $Failed];
                If[c1 =!= $Failed && c1 =!= 0 && FreeQ[c1, ComplexInfinity | Indeterminate | DirectedInfinity],
                    AppendTo[res0, c1]
                ];
                If[ord >= 2,
                    Do[
                        cm = TimeConstrained[Quiet@Factor[SeriesCoefficient[ser, -j]], timeLim, $Failed];
                        If[cm =!= $Failed && cm =!= 0 && FreeQ[cm, ComplexInfinity | Indeterminate | DirectedInfinity],
                            hp[j - 1] = Append[Lookup[hp, j - 1, {}], cm]
                        ];
                    , {j, 2, Min[ord, maxDW + 1]}];
                ];
            ];
        ];
    ];
    (* Simple irreducible quadratic poles -> algebraic LS on final variable! *)
    If[isLast,
        quadFacs = Select[flFull[[2 ;; All]],
            PolynomialQ[#[[1]], v] && Exponent[#[[1]], v] == 2 && #[[2]] == 1 &
        ][[All, 1]];
        Do[
            Module[{solQ = Quiet@Solve[qf == 0, v], r1, qd, fC, val},
                If[ListQ[solQ] && Length[solQ] == 2,
                    r1 = v /. solQ[[1]];
                    qd = Factor[D[qf, v] /. v -> r1];
                    If[qd =!= 0,
                        fC = Cancel[ex * qf];
                        val = TimeConstrained[Quiet@CanonicalizeLS[(fC /. v -> r1) / qd], timeLim, $Failed];
                        If[val =!= $Failed && val =!= 0 && FreeQ[val, ComplexInfinity | Indeterminate | DirectedInfinity | v],
                            If[FreeQ[val, Power[_, Rational[_, 2]]],
                                AppendTo[res0, Factor[val]],
                                AppendTo[alg, val]
                            ];
                        ];
                    ];
                ];
            ];
        , {qf, quadFacs}];
    ];
    <|"w0" -> DeleteDuplicates[res0], "hp" -> Map[DeleteDuplicates, hp], "alg" -> DeleteDuplicates[alg]|>
];

(* Iterated residue engine tracking DeltaW and algebraic LS with bounded state explosion *)
IteratedResidues6D[expr_, {}, timeLim_ : 2, maxDW_ : 2] := Module[{c = CanonicalizeLS[expr]},
    If[c === 0 || ! FreeQ[c, ComplexInfinity | Indeterminate | DirectedInfinity],
        <|"ByWeightDrop" -> <||>, "Algebraic" -> {}|>,
        If[FreeQ[c, Power[_, Rational[_, 2]]],
            <|"ByWeightDrop" -> <|0 -> {Factor[c]}|>, "Algebraic" -> {}|>,
            <|"ByWeightDrop" -> <||>, "Algebraic" -> {c}|>
        ]
    ]
];
IteratedResidues6D[expr_, vars_List, timeLim_ : 2, maxDW_ : 2] := Module[
    {tStart = AbsoluteTime[], nv = Length[vars], states = {{0, Factor[expr]}}, nextStates,
     algOut = {}, out = <||>, v, dw, ex, r, iv, budget = Min[4., Max[0.35, timeLim * 1.5]], rem},
    If[expr === 0 || expr === $Failed, Return[<|"ByWeightDrop" -> <||>, "Algebraic" -> {}|>]];
    Do[
        If[AbsoluteTime[] - tStart > budget, Break[]];
        v = vars[[iv]];
        nextStates = {};
        Do[
            rem = budget - (AbsoluteTime[] - tStart);
            If[rem <= 0.02, Break[]];
            {dw, ex} = st;
            r = Res1Fast6D[ex, v, iv == nv, maxDW - dw, Min[timeLim, 1.5, rem]];
            Do[AppendTo[nextStates, {dw, val}], {val, r["w0"]}];
            KeyValueMap[Function[{ddw, vals},
                If[dw + ddw <= maxDW,
                    Do[AppendTo[nextStates, {dw + ddw, val}], {val, vals}]
                ]
            ], r["hp"]];
            If[iv == nv && r["alg"] =!= {}, algOut = Join[algOut, r["alg"]]];
        , {st, states}];
        states = DeleteDuplicates[nextStates];
        If[Length[states] > 64, states = Take[SortBy[states, {#[[1]], LeafCount[#[[2]]]} &], 64]];
    , {iv, 1, nv}];
    If[nv == 0 || Length[vars] > 0,
        Do[
            {dw, ex} = st;
            If[ex =!= 0 && FreeQ[ex, Alternatives @@ vars] && FreeQ[ex, ComplexInfinity | Indeterminate | DirectedInfinity],
                Module[{c = CanonicalizeLS[ex]},
                    If[FreeQ[c, Power[_, Rational[_, 2]]],
                        out[dw] = Append[Lookup[out, dw, {}], Factor[c]],
                        AppendTo[algOut, c]
                    ];
                ];
            ];
        , {st, states}];
    ];
    <|"ByWeightDrop" -> Map[DeleteDuplicates, out], "Algebraic" -> DeleteDuplicates[algOut]|>
];

ParseConformalIntegrand[integrand_, ext_List : {1, 2, 3, 4}] := Module[
    {relabel, exprRel, num, numExp, den, numList, denList, extNum, extDen, intNum, intDen, loops,
     numVerts, extPref, extDenMap, extNumMap, intDenAdj, intNumAdj, sExt},
    (* Map arbitrary 4-element external list to {1, 2, 3, 4} internally *)
    relabel = If[ext === {1, 2, 3, 4}, {},
        Thread[ext -> {1, 2, 3, 4}]
    ];
    exprRel = If[relabel === {}, integrand,
        integrand /. HoldPattern[x[a_, b_]] :> x[a /. relabel, b /. relabel]
    ];
    sExt[a_, b_] := Dot6[ExtX6D[[a]], ExtX6D[[b]]];
    num = Numerator[exprRel]; den = Denominator[exprRel];
    numExp = Expand[num];
    denList = Flatten[(If[Head[den] === Times, List @@ den, {den}]) /. Power[e_, k_] :> ConstantArray[e, k]];
    denList = Cases[denList, HoldPattern[x[a_, b_]] :> Sort[{a, b}]];
    extDen = Select[denList, Max[#] <= 4 &];
    intDen = Select[denList, Max[#] > 4 &];
    If[Head[numExp] === Plus,
        numVerts = DeleteDuplicates@Flatten@Cases[numExp, HoldPattern[x[a_, b_]] :> {a, b}, Infinity];
        loops = Sort@Complement[DeleteDuplicates@Join[numVerts, Flatten[denList]], {1, 2, 3, 4}];
        extPref = Factor[1 / (Times @@ (sExt @@@ extDen))];
        extDenMap = Association @@ Table[v -> Sort@Cases[intDen, {e_, v} /; e <= 4 :> e], {v, loops}];
        extNumMap = Association @@ Table[v -> {}, {v, loops}];
        intDenAdj = Association @@ Table[v -> Sort@Cases[intDen, {a_, b_} /; (a == v && b > 4) || (b == v && a > 4) :> If[a == v, b, a]], {v, loops}];
        intNumAdj = Association @@ Table[v -> {}, {v, loops}];
        Return[<|
            "Loops" -> loops,
            "ExtPref" -> extPref,
            "ExtDenMap" -> extDenMap,
            "ExtNumMap" -> extNumMap,
            "IntDenEdges" -> Select[intDen, Min[#] > 4 &],
            "IntNumEdges" -> {},
            "IntDenAdj" -> intDenAdj,
            "IntNumAdj" -> intNumAdj,
            "PolyNum" -> numExp
        |>]
    ];
    numList = Flatten[(If[Head[num] === Times, List @@ num, {num}]) /. Power[e_, k_] :> ConstantArray[e, k]];
    numList = Cases[numList, HoldPattern[x[a_, b_]] :> Sort[{a, b}]];
    loops = Sort@Complement[DeleteDuplicates@Flatten[Join[numList, denList]], {1, 2, 3, 4}];
    extNum = Select[numList, Max[#] <= 4 &];
    intNum = Select[numList, Max[#] > 4 &];
    extPref = Factor[(Times @@ (sExt @@@ extNum)) / (Times @@ (sExt @@@ extDen))];
    extDenMap = Association @@ Table[v -> Sort@Cases[intDen, {e_, v} /; e <= 4 :> e], {v, loops}];
    extNumMap = Association @@ Table[v -> Sort@Cases[intNum, {e_, v} /; e <= 4 :> e], {v, loops}];
    intDenAdj = Association @@ Table[v -> Sort@Cases[intDen, {a_, b_} /; (a == v && b > 4) || (b == v && a > 4) :> If[a == v, b, a]], {v, loops}];
    intNumAdj = Association @@ Table[v -> Sort@Cases[intNum, {a_, b_} /; (a == v && b > 4) || (b == v && a > 4) :> If[a == v, b, a]], {v, loops}];
    <|
        "Loops" -> loops,
        "ExtPref" -> extPref,
        "ExtDenMap" -> extDenMap,
        "ExtNumMap" -> extNumMap,
        "IntDenEdges" -> Select[intDen, Min[#] > 4 &],
        "IntNumEdges" -> Select[intNum, Min[#] > 4 &],
        "IntDenAdj" -> intDenAdj,
        "IntNumAdj" -> intNumAdj
    |>
];

EvalUncutEdges6D[info_Association, YMap_Association, cutExtMap_Association, cutIntEdges_List] := Module[
    {numProd = info["ExtPref"], denProd = 1, remIntDen, cutIntSorted},
    If[KeyExistsQ[info, "PolyNum"],
        numProd *= (info["PolyNum"] /. HoldPattern[x[a_, b_]] :>
            Dot6[If[a <= 4, ExtX6D[[a]], YMap[a]], If[b <= 4, ExtX6D[[b]], YMap[b]]]);
        Do[
            Do[denProd *= Dot6[YMap[v], ExtX6D[[e]]], {e, Complement[info["ExtDenMap"][v], Lookup[cutExtMap, v, {}]]}];
        , {v, info["Loops"]}],
        Do[
            Do[denProd *= Dot6[YMap[v], ExtX6D[[e]]], {e, Complement[info["ExtDenMap"][v], Lookup[cutExtMap, v, {}]]}];
            Do[numProd *= Dot6[YMap[v], ExtX6D[[e]]], {e, info["ExtNumMap"][v]}];
        , {v, info["Loops"]}];
        Do[numProd *= Dot6[YMap[e[[1]]], YMap[e[[2]]]], {e, info["IntNumEdges"]}];
    ];
    cutIntSorted = Sort /@ cutIntEdges;
    remIntDen = info["IntDenEdges"];
    Do[
        With[{pos = FirstPosition[remIntDen, ce]},
            If[! MissingQ[pos], remIntDen = Delete[remIntDen, pos]]
        ];
    , {ce, cutIntSorted}];
    Do[denProd *= Dot6[YMap[e[[1]]], YMap[e[[2]]]], {e, remIntDen}];
    Factor[numProd / denProd]
];

(* Exact loop-vertex automorphism group of a 4-loop conformal integrand (fixes externals 1..4) *)
LoopAutomorphisms6D[info_Association] := Module[
    {loops = info["Loops"], extD = info["ExtDenMap"], extN = info["ExtNumMap"],
     intD = Sort /@ info["IntDenEdges"], intN = Sort /@ info["IntNumEdges"],
     intDS, intNS, auts = {}},
    If[KeyExistsQ[info, "PolyNum"], Return[{AssociationThread[loops, loops]}]];
    If[Length[loops] > 4, Return[{AssociationThread[loops, loops]}]];
    intDS = Sort[intD]; intNS = Sort[intN];
    Do[
        Module[{mp = AssociationThread[loops, perm]},
            If[AllTrue[loops, extD[#] === extD[mp[#]] && extN[#] === extN[mp[#]] &] &&
               Sort[Sort /@ (intD /. mp)] === intDS &&
               Sort[Sort /@ (intN /. mp)] === intNS,
                AppendTo[auts, mp]
            ];
        ];
    , {perm, Permutations[loops]}];
    If[auts === {}, {AssociationThread[loops, loops]}, auts]
];

DedupByLoopAuts6D[items_List, auts_List] := Module[{seen = <||>, out = {}},
    Do[
        Module[{canon = First@Sort[Table[item /. mp, {mp, auts}]]},
            If[! KeyExistsQ[seen, canon],
                seen[canon] = True;
                AppendTo[out, item];
            ];
        ];
    , {item, items}];
    out
];

(* Exact 4-point external-permutation symmetry group G_ext <= S_4 of a conformal integrand.
   Returns list of <|"Perm" -> perm, "Mobius" -> {z -> ..., zz -> ...}, "Ratio" -> R(z, zz)|>
   such that Phi(z, zz) = Ratio * Phi(Mobius(z, zz)) is an exact identity of the integral. *)
ClearAll[ExternalSymmetries6D, CloseUnderExtSymsZZ];
ExternalSymmetries6D[integrand_, ext_List : {1, 2, 3, 4}] := Module[
    {relabel, exprRel, info, loops, extD, extN, intD, intN, sExt,
     num, den, numL, denL, eNum, eDen, evalE, ePrefOrig, out = {}, seen = <||>},
    If[Length[ext] =!= 4, Return[{}]];
    relabel = If[ext === {1, 2, 3, 4}, {}, Thread[ext -> {1, 2, 3, 4}]];
    exprRel = If[relabel === {}, integrand,
        integrand /. HoldPattern[x[a_, b_]] :> x[a /. relabel, b /. relabel]
    ];
    info = ParseConformalIntegrand[exprRel, {1, 2, 3, 4}];
    loops = info["Loops"];
    If[Length[loops] > 4, Return[{}]];
    extD = info["ExtDenMap"]; extN = info["ExtNumMap"];
    intD = Sort[Sort /@ info["IntDenEdges"]];
    intN = Sort[Sort /@ info["IntNumEdges"]];
    sExt[a_, b_] := Dot6[ExtX6D[[a]], ExtX6D[[b]]];
    num = Numerator[exprRel]; den = Denominator[exprRel];
    numL = Cases[Flatten[(If[Head[num] === Times, List @@ num, {num}]) /. Power[e_, k_] :> ConstantArray[e, k]],
        HoldPattern[x[a_, b_]] :> Sort[{a, b}]];
    denL = Cases[Flatten[(If[Head[den] === Times, List @@ den, {den}]) /. Power[e_, k_] :> ConstantArray[e, k]],
        HoldPattern[x[a_, b_]] :> Sort[{a, b}]];
    eNum = Select[numL, Max[#] <= 4 &];
    eDen = Select[denL, Max[#] <= 4 &];
    evalE[p_] := Factor[(Times @@ (sExt[p[[#[[1]]]], p[[#[[2]]]]] & /@ eNum)) /
                        (Times @@ (sExt[p[[#[[1]]]], p[[#[[2]]]]] & /@ eDen))];
    ePrefOrig = evalE[{1, 2, 3, 4}];
    Do[
        Module[{mp = AssociationThread[{1, 2, 3, 4}, perm], ok, uS, vS, mob, rat, key},
            ok = AnyTrue[Permutations[loops], Function[lp,
                With[{lmp = Join[mp, AssociationThread[loops, lp]]},
                    Sort[Sort /@ (intD /. lmp)] === intD &&
                    Sort[Sort /@ (intN /. lmp)] === intN &&
                    AllTrue[loops, Sort[extD[#] /. mp] === extD[lmp[#]] &] &&
                    AllTrue[loops, Sort[extN[#] /. mp] === extN[lmp[#]] &]
                ]
            ]];
            If[ok,
                uS = Factor[(sExt[perm[[1]], perm[[2]]] * sExt[perm[[3]], perm[[4]]]) /
                            (sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
                vS = Factor[(sExt[perm[[1]], perm[[4]]] * sExt[perm[[2]], perm[[3]]]) /
                            (sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
                mob = Which[
                    Factor[uS - z*zz] === 0 && Factor[vS - (1 - z)*(1 - zz)] === 0, {z -> z, zz -> zz},
                    Factor[uS - (1 - z)*(1 - zz)] === 0 && Factor[vS - z*zz] === 0, {z -> 1 - z, zz -> 1 - zz},
                    Factor[uS - 1/(z*zz)] === 0 && Factor[vS - (1 - z)*(1 - zz)/(z*zz)] === 0, {z -> 1/z, zz -> 1/zz},
                    Factor[uS - (1 - z)*(1 - zz)/(z*zz)] === 0 && Factor[vS - 1/(z*zz)] === 0, {z -> 1 - 1/z, zz -> 1 - 1/zz},
                    Factor[uS - z*zz/((1 - z)*(1 - zz))] === 0 && Factor[vS - 1/((1 - z)*(1 - zz))] === 0, {z -> z/(z - 1), zz -> zz/(zz - 1)},
                    Factor[uS - 1/((1 - z)*(1 - zz))] === 0 && Factor[vS - z*zz/((1 - z)*(1 - zz))] === 0, {z -> 1/(1 - z), zz -> 1/(1 - zz)},
                    True, None
                ];
                If[mob =!= None,
                    rat = Factor[(ePrefOrig * sExt[1, 3] * sExt[2, 4]) /
                                 (evalE[perm] * sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
                    key = {mob, rat};
                    If[! KeyExistsQ[seen, key],
                        seen[key] = True;
                        AppendTo[out, <|"Perm" -> perm, "Mobius" -> mob, "Ratio" -> rat|>];
                    ];
                ];
            ];
        ];
    , {perm, Permutations[{1, 2, 3, 4}]}];
    out
];

CloseUnderExtSymsZZ[exprs_List, extSyms_List] := Module[{out = exprs, img, tStart = AbsoluteTime[]},
    If[exprs === {} || Length[extSyms] <= 1, Return[exprs]];
    Do[
        If[AbsoluteTime[] - tStart > 3.0, Break[]];
        If[tr["Mobius"] === {z -> z, zz -> zz} && tr["Ratio"] === 1, Continue[]];
        Do[
            If[AbsoluteTime[] - tStart > 3.0, Break[]];
            img = TimeConstrained[Quiet@CanonicalizeLS[tr["Ratio"] * (ex /. tr["Mobius"])], 0.4, $Aborted];
            If[img =!= 0 && FreeQ[img, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity | $Failed | $Aborted],
                AppendTo[out, img];
            ];
        , {ex, exprs}];
    , {tr, extSyms}];
    DeleteDuplicates[out]
];

Options[LeadingSingularities6D] = {
    "External" -> {1, 2, 3, 4},
    "RunPattern1" -> True,
    "RunPattern2" -> True,
    "RunPattern3" -> True,
    "RunPattern4" -> True,
    "RunPattern5" -> True,
    "RunPattern6" -> True,
    "Exhaustive6D" -> False,
    "ExhaustiveDescent" -> False,
    "Complete" -> False,
    "HasCase1W0" -> False,
    "HasCase1Any" -> False,
    "HasCase1WD" -> False,
    "MaxWeightDrop" -> 2,
    "MaxCurve3Combos" -> 32,
    "SamplePermsP1" -> Automatic,
    "SubstepTimeLimit" -> 2,
    "TimeBudget" -> 12
};

LeadingSingularities6D[integrand_, OptionsPattern[]] := Module[
    {t0 = AbsoluteTime[], info, loops, nL, ratByDW = <||>, algLS = {}, ellCurves = {},
     algCurves = {}, hyperCurves = {}, collectLS, collectRes6D, extMap, skipChoices,
     tLim = OptionValue["SubstepTimeLimit"], timeBudget = OptionValue["TimeBudget"],
     maxDW = OptionValue["MaxWeightDrop"],
     exhaustive = TrueQ[OptionValue["Exhaustive6D"]] || TrueQ[OptionValue["Complete"]],
     exhaustiveDescent = TrueQ[OptionValue["ExhaustiveDescent"]],
     hasCase1W0 = TrueQ[OptionValue["HasCase1W0"]],
     hasCase1Any = TrueQ[OptionValue["HasCase1Any"]],
     hasCase1WD = TrueQ[OptionValue["HasCase1WD"]],
     inBudget, remBudget, auts, extSyms, bipSplits = {}, allBipSplits = {},
     aC = $lsSurfA, bC = $lsSurfB, aD = $lsSurfAD, bD = $lsSurfBD, tR = $lsTR,
     a5 = $lsA5, b5 = $lsB5, a6 = $lsA6, sSt = $lsFoldA, tSt = $lsFoldB, sqS = $lsSqS},

    If[Length[OptionValue["External"]] =!= 4, Return[$Failed]];
    info = ParseConformalIntegrand[integrand, OptionValue["External"]];
    loops = info["Loops"]; nL = Length[loops];
    extMap = info["ExtDenMap"];
    auts = LoopAutomorphisms6D[info];
    extSyms = ExternalSymmetries6D[integrand, OptionValue["External"]];
    inBudget = Function[AbsoluteTime[] - t0 < timeBudget];
    remBudget = Function[Min[tLim, First[{##}, Infinity], Max[0.2, timeBudget - (AbsoluteTime[] - t0)]]];

    collectLS = Function[Module[{args = {##}, list, dw, c, fc},
        list = args[[1]];
        dw = If[Length[args] >= 2, args[[2]], 0];
        Do[
            c = CanonicalizeLS[r];
            If[c =!= 0 && FreeQ[c, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity | $Failed | $Aborted],
                If[FreeQ[c, Power[_, Rational[_, 2]]],
                    fc = Quiet@Factor[c];
                    If[fc =!= 0 && FreeQ[fc, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                        ratByDW[dw] = Append[Lookup[ratByDW, dw, {}], fc]
                    ],
                    AppendTo[algLS, c]
                ];
            ];
        , {r, list}];
    ]];

    collectRes6D = Function[res,
        KeyValueMap[Function[{dw, vals},
            If[vals =!= {}, collectLS[vals, dw]]
        ], Lookup[res, "ByWeightDrop", <||>]];
        If[Lookup[res, "Algebraic", {}] =!= {}, collectLS[res["Algebraic"], 0]];
    ];

    (* =================================================================== *)
    (* PATTERN 1: All vertices on Curve3Pin6D (bounded to <= 1/3 budget!)  *)
    (* =================================================================== *)
    If[OptionValue["RunPattern1"] && inBudget[] && AllTrue[loops, Length[extMap[#]] >= 3 &],
        skipChoices = Table[
            If[Length[extMap[v]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v]]}, {1, 2, 3, 4}],
            {v, loops}
        ];
        Module[{combos = Tuples[skipChoices], tVars, perms, YMap, cutExt, f, permMode,
                seenCmb = <||>, dedupCmb = {},
                effMaxCombos = If[exhaustive, Max[128, OptionValue["MaxCurve3Combos"]], OptionValue["MaxCurve3Combos"]],
                tP1End = AbsoluteTime[] + If[exhaustive, Min[5.5, timeBudget * 0.35], Min[3., timeBudget / 3.]]},
            (* Deduplicate skip combos modulo loop automorphisms *)
            Do[
                Module[{assoc = AssociationThread[loops, cmb], canon},
                    canon = First@Sort[Table[Table[assoc[mp[v]], {v, loops}], {mp, auts}]];
                    If[! KeyExistsQ[seenCmb, canon], seenCmb[canon] = True; AppendTo[dedupCmb, cmb]];
                ];
            , {cmb, combos}];
            combos = dedupCmb;
            permMode = OptionValue["SamplePermsP1"];
            If[permMode === Automatic,
                permMode = If[exhaustive || Length[combos] <= 8, All, "Cyclic"]
            ];
            If[Length[combos] > effMaxCombos,
                combos = Take[combos, UpTo[effMaxCombos]];
            ];
            tVars = If[nL <= 6, Take[{$lsTV1, $lsTV2, $lsTV3, $lsTV4, $lsTV5, $lsTV6}, nL],
                Table[Symbol["$lsTV" <> ToString[k]], {k, nL}]];
            perms = If[permMode === "Cyclic",
                Table[RotateLeft[Rest[tVars], k], {k, 0, Max[0, nL - 2]}],
                Permutations[Rest[tVars]]
            ];
            Do[
                If[AbsoluteTime[] > tP1End || ! inBudget[], Break[]];
                YMap = Association @@ Table[
                    loops[[k]] -> Curve3Pin6D[cmb[[k]], If[k == 1, 1, tVars[[k]]]],
                    {k, nL}
                ];
                cutExt = Association @@ Table[
                    loops[[k]] -> DeleteCases[{1, 2, 3, 4}, cmb[[k]]],
                    {k, nL}
                ];
                f = TimeConstrained[
                    Quiet@Factor[EvalUncutEdges6D[info, YMap, cutExt, {}] / ((z - zz)^nL * (Times @@ Rest[tVars]))],
                    Min[tLim, Max[0.3, tP1End - AbsoluteTime[]]], $Failed
                ];
                If[f =!= $Failed && f =!= 0 && FreeQ[f, ComplexInfinity | Indeterminate],
                    Do[
                        If[AbsoluteTime[] > tP1End || ! inBudget[], Break[]];
                        collectRes6D[IteratedResidues6D[f, pm, Min[tLim, Max[0.3, tP1End - AbsoluteTime[]]], maxDW]];
                    , {pm, perms}];
                ];
            , {cmb, combos}];
        ];
    ];

    (* =================================================================== *)
    (* 3-LOOP PATTERN 3: 1 Curve3 + 1 Surface2 + 1 BoxRoots6D              *)
    (* =================================================================== *)
    If[nL == 3 && OptionValue["RunPattern3"] && inBudget[],
        Module[{tP3L3End = AbsoluteTime[] + If[(Lookup[ratByDW, 0, {}] =!= {} || hasCase1W0) && ! exhaustive,
                    Min[1.5, timeBudget / 4.], Min[5., timeBudget / 2.]],
                seenF2 = <||>, rem3},
            Do[
                If[AbsoluteTime[] > tP3L3End || ! inBudget[], Break[]];
                Module[{vA = perm[[1]], vB = perm[[2]], vC = perm[[3]], skipBs, YB, YC, JC, brA, YA, f2, cutExt, cutInt},
                    If[! (MemberQ[info["IntDenAdj"][vA], vB] && MemberQ[info["IntDenAdj"][vA], vC]), Continue[]];
                    If[Length[extMap[vB]] < 3 || Length[extMap[vC]] < 2 || Length[extMap[vA]] < 2, Continue[]];
                    skipBs = If[Length[extMap[vB]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vB]]}, {1, 2, 3, 4}];
                    Do[
                        If[AbsoluteTime[] > tP3L3End || ! inBudget[], Break[]];
                        YB = Curve3Pin6D[skB, 1];
                        Do[
                            If[AbsoluteTime[] > tP3L3End || ! inBudget[], Break[]];
                            {YC, JC} = Surface2Pin6D[subC, aC, bC];
                            Do[
                                If[AbsoluteTime[] > tP3L3End || ! inBudget[], Break[]];
                                rem3 = Min[tLim, Max[0.2, Min[tP3L3End - AbsoluteTime[], timeBudget - (AbsoluteTime[] - t0)]]];
                                brA = BoxRootsS2C3[subC, skB, subA, aC, bC, rem3];
                                If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Continue[]];
                                cutExt = <|vA -> subA, vB -> DeleteCases[{1, 2, 3, 4}, skB], vC -> subC|>;
                                cutInt = {Sort[{vA, vB}], Sort[{vA, vC}]};
                                Do[
                                    If[AbsoluteTime[] > tP3L3End || ! inBudget[], Break[]];
                                    rem3 = Min[tLim, Max[0.2, Min[tP3L3End - AbsoluteTime[], timeBudget - (AbsoluteTime[] - t0)]]];
                                    YA = brA["Roots"][[rA]];
                                    f2 = TimeConstrained[
                                        Quiet@Factor[EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC|>, cutExt, cutInt] /
                                            ((z - zz) * JC * brA["Jac"])],
                                        rem3, $Failed
                                    ];
                                    If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate] &&
                                       ! KeyExistsQ[seenF2, f2] && ! KeyExistsQ[seenF2, -f2],
                                        seenF2[f2] = True;
                                        collectLS[Res2Simple[f2, {aC, bC}, Min[0.6, rem3]], 0];
                                        If[AbsoluteTime[] <= tP3L3End && inBudget[],
                                            collectRes6D[IteratedResidues6D[f2, {aC, bC}, Min[1., rem3], maxDW]]
                                        ];
                                    ];
                                , {rA, 1, 2}];
                            , {subA, Subsets[extMap[vA], {2}]}];
                        , {subC, Subsets[extMap[vC], {2}]}];
                    , {skB, skipBs}];
                ];
            , {perm, DedupByLoopAuts6D[Permutations[loops], auts]}];
        ];
    ];

    (* =================================================================== *)
    (* 4-LOOP TOPOLOGY ENGINE (ALL 11 FOUR-LOOP TOPOLOGIES!)               *)
    (* =================================================================== *)
    If[nL == 4,
        (* Precompute bipartite splits (both strict non-adjacent A,B AND general K_4 splits) *)
        Module[{nonAdjPairs, allPairs},
            nonAdjPairs = Select[Subsets[loops, {2}], ! MemberQ[info["IntDenEdges"], Sort[#]] &];
            bipSplits = Table[{pr, Complement[loops, pr]}, {pr, nonAdjPairs}];
            bipSplits = Select[bipSplits,
                With[{A = #[[1, 1]], B = #[[1, 2]], C = #[[2, 1]], D = #[[2, 2]]},
                    SubsetQ[info["IntDenAdj"][A], {C, D}] && SubsetQ[info["IntDenAdj"][B], {C, D}]
                ] &
            ];
            bipSplits = DedupByLoopAuts6D[bipSplits, auts];
            (* General 2+2 splits where every cross edge A-C, A-D, B-C, B-D exists (includes K_4!) *)
            allPairs = Subsets[loops, {2}];
            allBipSplits = Select[Table[{pr, Complement[loops, pr]}, {pr, allPairs}],
                With[{A = #[[1, 1]], B = #[[1, 2]], C = #[[2, 1]], D = #[[2, 2]]},
                    SubsetQ[info["IntDenAdj"][A], {C, D}] && SubsetQ[info["IntDenAdj"][B], {C, D}]
                ] &
            ];
            allBipSplits = DedupByLoopAuts6D[allBipSplits, auts];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 4: Fast 2-Point Numeric-Screened I26 / General Elliptic *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern4"] && inBudget[],
            Module[{Xn1 = ExtX6D /. $LSEllTestPt1, Xn2 = ExtX6D /. $LSEllTestPt2,
                    seenJ1 = <||>, seenHyper = <||>,
                    evalQuarticAtPt, reconSymQuartic},
                evalQuarticAtPt[pt_, Xn_, sC_, sD_, sA_, sB_] := Module[
                    {YC, JC, YD, JD, pA, pB, solP, sqs, out = {}},
                    {YC, JC} = Surface2Pin6D[sC, aC, bC] /. pt;
                    {YD, JD} = Surface2Pin6D[sD, aD, 1] /. pt;
                    pA = FastPSO[Det[G4Mat6D[Join[Xn[[sA]], {YC, YD}]]]];
                    pB = FastPSO[Det[G4Mat6D[Join[Xn[[sB]], {YC, YD}]]]];
                    If[pA[[2]] =!= 1 || pA[[1]] === 0 || pB[[2]] =!= 1 || pB[[1]] === 0, Return[{}]];
                    If[FreeQ[Factor[pA[[1]] / pB[[1]]], aC | bC | aD], Return[{}]];
                    solP = TimeConstrained[Quiet@Solve[{pA[[1]] == 0, pB[[1]] == 0}, {aC, bC}], 1, {}];
                    If[! ListQ[solP] || Length[solP] =!= 2, Return[{}]];
                    sqs = DeleteDuplicates@Cases[Factor[aC /. solP[[1]]],
                        Power[base_ /; ! FreeQ[base, aD], Rational[1, 2]] :> base, Infinity];
                    Do[
                        Module[{q = FastPSO[qs][[2]], deg},
                            deg = Exponent[q, aD];
                            If[deg >= 3, AppendTo[out, {deg, q}]];
                        ];
                    , {qs, sqs}];
                    out
                ];
                reconSymQuartic[sC_, sD_, sA_, sB_] := QuarticSymCached[sC, sD, sA, sB, aD];

                Do[
                    If[! inBudget[], Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            YC1, JC1, YD1, JD1, psoAMap, psoBMap, solP, sqs, q, deg, j1, res2, j2, cls},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2 ||
                           Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        Do[
                            If[! inBudget[], Break[]];
                            {YC1, JC1} = Surface2Pin6D[subC, aC, bC] /. $LSEllTestPt1;
                            {YD1, JD1} = Surface2Pin6D[subD, aD, 1] /. $LSEllTestPt1;
                            psoAMap = Select[
                                AssociationMap[FastPSO[Det[G4Mat6D[Join[Xn1[[#]], {YC1, YD1}]]]] &, Subsets[extMap[vA], {2}]],
                                #[[2]] === 1 && #[[1]] =!= 0 &
                            ];
                            If[psoAMap === <||>, Continue[]];
                            psoBMap = Select[
                                AssociationMap[FastPSO[Det[G4Mat6D[Join[Xn1[[#]], {YC1, YD1}]]]] &, Subsets[extMap[vB], {2}]],
                                #[[2]] === 1 && #[[1]] =!= 0 &
                            ];
                            If[psoBMap === <||>, Continue[]];
                            Do[
                                If[FreeQ[Factor[psoAMap[subA][[1]] / psoBMap[subB][[1]]], aC | bC | aD], Continue[]];
                                solP = TimeConstrained[Quiet@Solve[{psoAMap[subA][[1]] == 0, psoBMap[subB][[1]] == 0}, {aC, bC}], 1, {}];
                                If[ListQ[solP] && Length[solP] == 2,
                                    sqs = DeleteDuplicates@Cases[Factor[aC /. solP[[1]]],
                                        Power[base_ /; ! FreeQ[base, aD], Rational[1, 2]] :> base, Infinity];
                                    Do[
                                        q = FastPSO[qs][[2]];
                                        deg = Exponent[q, aD];
                                        Which[
                                            deg == 3 || deg == 4,
                                                j1 = QuarticJInvariant[q, aD];
                                                If[NumericQ[j1] && ! KeyExistsQ[seenJ1, j1],
                                                    (* Verify at 2nd independent test point to reject constants! *)
                                                    res2 = evalQuarticAtPt[$LSEllTestPt2, Xn2, subC, subD, subA, subB];
                                                    j2 = If[res2 =!= {} && (res2[[1, 1]] == 3 || res2[[1, 1]] == 4),
                                                        QuarticJInvariant[res2[[1, 2]], aD], None];
                                                    cls = ClassifyEllipticJ[j1, j2];
                                                    If[cls["Family"] =!= "Constant" && cls["Family"] =!= "Degenerate",
                                                        seenJ1[j1] = True;
                                                        AppendTo[ellCurves, <|
                                                            "Type" -> "BipartiteBoxPair",
                                                            "Split" -> sp, "SubA" -> subA, "SubB" -> subB,
                                                            "SubC" -> subC, "SubD" -> subD, "Deg" -> deg,
                                                            "Quartic" -> reconSymQuartic[subC, subD, subA, subB],
                                                            "QuarticAtTestPt" -> q,
                                                            "jAtTestPt" -> j1, "jAtTestPt2" -> j2,
                                                            "CurveFamily" -> cls["Family"],
                                                            "CurveChannel" -> cls["Channel"]
                                                        |>];
                                                    ];
                                                ],
                                            deg >= 5,
                                                If[! KeyExistsQ[seenHyper, {deg, subC, subD, subA, subB}],
                                                    seenHyper[{deg, subC, subD, subA, subB}] = True;
                                                    AppendTo[hyperCurves, <|
                                                        "Type" -> "Hyperelliptic", "Deg" -> deg, "Genus" -> Floor[(deg - 1)/2],
                                                        "Split" -> sp, "SubA" -> subA, "SubB" -> subB,
                                                        "SubC" -> subC, "SubD" -> subD, "PolyAtTestPt" -> q
                                                    |>];
                                                ],
                                            deg == 2,
                                                AppendTo[algCurves, <|"Split" -> sp, "SubA" -> subA, "SubB" -> subB,
                                                    "SubC" -> subC, "SubD" -> subD, "Deg" -> deg, "Quadratic" -> q|>];
                                        ];
                                    , {qs, sqs}];
                                ];
                            , {subA, Keys[psoAMap]}, {subB, Keys[psoBMap]}];
                        , {subC, Subsets[extMap[vC], {2}]}, {subD, Subsets[extMap[vD], {2}]}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 6c: Matching-Box-Pair I29-type Elliptic Curve Detector  *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern6"] && OptionValue["RunPattern4"] && inBudget[],
            Module[{Xn1 = ExtX6D /. $LSEllTestPt1, Xn2 = ExtX6D /. $LSEllTestPt2, seenJ1 = <||>},
                Do[seenJ1[e["jAtTestPt"]] = True, {e, ellCurves}];
                Do[
                    If[! inBudget[], Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            commAB, hasCDNum, hasABNum},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        (* If x[vA, vB] is in IntNumEdges, Dot6[r1, r2] ~ g4 cancels 1/g4 completely (I154, I156, I253)! *)
                        hasABNum = MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]];
                        If[hasABNum, Continue[]];
                        (* If x[vC, vD] is in IntNumEdges, it cancels the aC = aD simple pole in I154/I156! *)
                        hasCDNum = MemberQ[Sort /@ info["IntNumEdges"], Sort[{vC, vD}]];
                        Do[
                            If[! inBudget[], Break[]];
                            Module[{YC1, JC1, YD1, JD1, g41, psoG, disc1, psoD, linFacs, solAC, aC0, q1, deg1, j1,
                                    YC2, JC2, YD2, JD2, g42, disc2, psoD2, lf2, solAC2, q2, j2, cls, cdDot},
                                {YC1, JC1} = Surface2Pin6D[subC, aC, bC] /. $LSEllTestPt1;
                                {YD1, JD1} = Surface2Pin6D[subD, aD, 1] /. $LSEllTestPt1;
                                g41 = Factor[Det[G4Mat6D[Join[Xn1[[subAB]], {YC1, YD1}]]]];
                                If[g41 === 0 || Exponent[g41, bC] =!= 2, Continue[]];
                                psoG = FastPSO[g41];
                                If[psoG[[2]] === 1, Continue[]];
                                disc1 = Factor[Discriminant[g41, bC]];
                                If[disc1 === 0, Continue[]];
                                psoD = FastPSO[disc1];
                                linFacs = Select[FactorList[Numerator[Together[psoD[[1]]]]][[2 ;; All, 1]],
                                    PolynomialQ[#, aC] && Exponent[#, aC] == 1 &];
                                cdDot = Factor[Dot6[YC1, YD1]];
                                Do[
                                    (* Check if x[vC, vD] in numerator cancels this linear pole! *)
                                    If[hasCDNum && Factor[PolynomialRemainder[Numerator[Together[cdDot]], lf, aC]] === 0,
                                        Continue[]
                                    ];
                                    solAC = Quiet@Solve[lf == 0, aC];
                                    If[! ListQ[solAC] || solAC === {}, Continue[]];
                                    aC0 = aC /. solAC[[1]];
                                    q1 = FastPSO[Factor[psoD[[2]] /. aC -> aC0]][[2]];
                                    deg1 = Exponent[q1, aD];
                                    If[deg1 == 3 || deg1 == 4,
                                        j1 = QuarticJInvariant[q1, aD];
                                        If[NumericQ[j1] && ! KeyExistsQ[seenJ1, j1],
                                            (* Verify at 2nd independent test point! *)
                                            {YC2, JC2} = Surface2Pin6D[subC, aC, bC] /. $LSEllTestPt2;
                                            {YD2, JD2} = Surface2Pin6D[subD, aD, 1] /. $LSEllTestPt2;
                                            g42 = Factor[Det[G4Mat6D[Join[Xn2[[subAB]], {YC2, YD2}]]]];
                                            j2 = None;
                                            If[g42 =!= 0 && Exponent[g42, bC] == 2,
                                                disc2 = Factor[Discriminant[g42, bC]];
                                                psoD2 = FastPSO[disc2];
                                                lf2 = Select[FactorList[Numerator[Together[psoD2[[1]]]]][[2 ;; All, 1]],
                                                    PolynomialQ[#, aC] && Exponent[#, aC] == 1 &];
                                                Do[
                                                    solAC2 = Quiet@Solve[l2 == 0, aC];
                                                    If[ListQ[solAC2] && solAC2 =!= {},
                                                        q2 = FastPSO[Factor[psoD2[[2]] /. aC -> (aC /. solAC2[[1]])]][[2]];
                                                        If[Exponent[q2, aD] == deg1,
                                                            j2 = QuarticJInvariant[q2, aD]; Break[]
                                                        ];
                                                    ];
                                                , {l2, lf2}];
                                            ];
                                            cls = ClassifyEllipticJ[j1, j2];
                                            If[cls["Family"] =!= "Constant" && cls["Family"] =!= "Degenerate",
                                                seenJ1[j1] = True;
                                                AppendTo[ellCurves, <|
                                                    "Type" -> "MatchingBoxPair",
                                                    "Split" -> sp, "SubA" -> subAB, "SubB" -> subAB,
                                                    "SubC" -> subC, "SubD" -> subD, "Deg" -> deg1,
                                                    "Quartic" -> None, "QuarticAtTestPt" -> q1,
                                                    "jAtTestPt" -> j1, "jAtTestPt2" -> j2,
                                                    "CurveFamily" -> cls["Family"],
                                                    "CurveChannel" -> cls["Channel"]
                                                |>];
                                            ];
                                        ];
                                    ];
                                , {lf, linFacs}];
                            ];
                        , {subAB, Subsets[commAB, {2}]}, {subC, Subsets[extMap[vC], {2}]}, {subD, Subsets[extMap[vD], {2}]}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 4r: Bipartite 2 Surface2Pin + 2 Rational BoxRoots       *)
        (* Placed right after Pattern 4/6c so Pattern 3 never starves it!  *)
        (* Extracts weight-preserving rational/alg residues (e.g. (u-1)/d^2 *)
        (* on I257!).                                                      *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern4"] && bipSplits =!= {} && inBudget[],
            Module[{seenP4r = <||>,
                    tP4rEnd = AbsoluteTime[] + If[exhaustive, Min[5., timeBudget * 0.25], Min[2.2, timeBudget * 0.20]],
                    remP4r},
                remP4r = Function[Min[tLim, Max[0.2, Min[tP4rEnd - AbsoluteTime[], timeBudget - (AbsoluteTime[] - t0)]]]];
                Do[
                    If[AbsoluteTime[] > tP4rEnd || ! inBudget[], Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            YC, jC, YD0, jD, YD, brAM, brBM, cutExt, cutInt, raw},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2 ||
                           Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        (* Sort {subC, subD} by disjointness FIRST: disjoint pairs run in ~0.04s each
                           and carry the d^2 Gram-pole residues (e.g. (u-1)/d^2 on I257)! *)
                        Module[{cdPairs = SortBy[
                                Tuples[{Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}],
                                Length[Intersection[#[[1]], #[[2]]]] &
                            ]},
                        Do[
                            If[AbsoluteTime[] > tP4rEnd || ! inBudget[], Break[]];
                            Module[{subC = cdPr[[1]], subD = cdPr[[2]]},
                            {YC, jC} = Surface2Pin6D[subC, aC, bC];
                            jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                            {YD0, jD} = Surface2Pin6D[subD, aD, bD];
                            jD = Factor[ProjectiveCutMeasure6D[YD0, ExtX6D[[subD]], {aD, bD}] /. bD -> 1];
                            YD = Factor[YD0 /. bD -> 1];
                            brAM = Select[AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], {YC, YD}]], Min[0.6, remP4r[]], $Failed] &,
                                Subsets[extMap[vA], {2}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                            If[brAM === <||>, Continue[]];
                            brBM = Select[AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], {YC, YD}]], Min[0.6, remP4r[]], $Failed] &,
                                Subsets[extMap[vB], {2}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                            If[brBM === <||>, Continue[]];
                            Module[{abPairs = SortBy[Tuples[{Keys[brAM], Keys[brBM]}], Length[Intersection[#[[1]], #[[2]]]] &]},
                            Do[
                                If[AbsoluteTime[] > tP4rEnd || ! inBudget[], Break[]];
                                Module[{subA = abPr[[1]], subB = abPr[[2]]},
                                cutExt = <|vA -> subA, vB -> subB, vC -> subC, vD -> subD|>;
                                cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                Do[
                                    If[AbsoluteTime[] > tP4rEnd || ! inBudget[], Break[]];
                                    raw = TimeConstrained[Quiet@Factor[
                                        EvalUncutEdges6D[info, <|vA -> brAM[subA]["Roots"][[rA]], vB -> brBM[subB]["Roots"][[rB]], vC -> YC, vD -> YD|>, cutExt, cutInt] *
                                        jC * jD / (brAM[subA]["Jac"] * brBM[subB]["Jac"])
                                    ], Min[0.6, remP4r[]], $Failed];
                                    If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                       ! KeyExistsQ[seenP4r, raw] && ! KeyExistsQ[seenP4r, -raw],
                                        seenP4r[raw] = True;
                                        If[AbsoluteTime[] <= tP4rEnd && inBudget[],
                                            collectRes6D[IteratedResidues6D[raw, {bC, aC, aD}, Min[0.6, remP4r[]], 0]]
                                        ];
                                        If[AbsoluteTime[] <= tP4rEnd && inBudget[],
                                            collectRes6D[IteratedResidues6D[raw, {aC, bC, aD}, Min[0.6, remP4r[]], 0]]
                                        ];
                                        If[exhaustive && AbsoluteTime[] <= tP4rEnd && inBudget[],
                                            collectRes6D[IteratedResidues6D[raw, {aD, aC, bC}, Min[0.6, remP4r[]], 0]]
                                        ];
                                    ];
                                , {rA, 1, 2}, {rB, 1, 2}];
                                ];
                            , {abPr, abPairs}];
                            ];
                            ];
                        , {cdPr, cdPairs}];
                        ];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 2: Bipartite 2 Curve3 + 2 BoxRoots6D (I284, I285, I361) *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern2"] && inBudget[],
            Module[{seenF1 = <||>,
                    tP2End = AbsoluteTime[] + If[(Lookup[ratByDW, 0, {}] =!= {} || hasCase1W0) && ! exhaustive,
                        Min[2.5, timeBudget * 0.25], Min[6., timeBudget * 0.5]]},
                Do[
                    If[AbsoluteTime[] > tP2End || ! inBudget[], Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            skCs, skDs, YC, YD, brAMap, brBMap, brA, brB, YA, YB, cutExt, cutInt, f1, rem2},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3 ||
                           Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tP2End || ! inBudget[], Break[]];
                            YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                            rem2 = Min[remBudget[], Max[0.2, tP2End - AbsoluteTime[]]];
                            brAMap = AssociationMap[
                                BoxRootsC3C3[skC, skD, #, tR, False, rem2] &,
                                Subsets[extMap[vA], {2}]
                            ];
                            brBMap = AssociationMap[
                                BoxRootsC3C3[skC, skD, #, tR, False, rem2] &,
                                Subsets[extMap[vB], {2}]
                            ];
                            Do[
                                If[AbsoluteTime[] > tP2End || ! inBudget[], Break[]];
                                brA = brAMap[subA]; brB = brBMap[subB];
                                If[! (AssociationQ[brA] && KeyExistsQ[brA, "Roots"] &&
                                      AssociationQ[brB] && KeyExistsQ[brB, "Roots"]), Continue[]];
                                cutExt = <|vA -> subA, vB -> subB,
                                           vC -> DeleteCases[{1, 2, 3, 4}, skC],
                                           vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
                                cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                Do[
                                    If[AbsoluteTime[] > tP2End || ! inBudget[], Break[]];
                                    rem2 = Min[remBudget[], Max[0.2, tP2End - AbsoluteTime[]]];
                                    YA = brA["Roots"][[rA]]; YB = brB["Roots"][[rB]];
                                    f1 = TimeConstrained[
                                        Quiet@Factor[EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] /
                                            ((z - zz)^2 * tR * brA["Jac"] * brB["Jac"])],
                                        rem2, $Failed
                                    ];
                                    If[f1 =!= $Failed && f1 =!= 0 && FreeQ[f1, Factor | ComplexInfinity | Indeterminate] &&
                                       ! KeyExistsQ[seenF1, f1] && ! KeyExistsQ[seenF1, -f1],
                                        seenF1[f1] = True;
                                        collectRes6D[IteratedResidues6D[f1, {tR}, rem2, maxDW]];
                                    ];
                                , {rA, 1, 2}, {rB, 1, 2}];
                            , {subA, Keys[brAMap]}, {subB, Keys[brBMap]}];
                        , {skC, skCs}, {skD, skDs}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 6a: Matching-Box-Pair with 2 Curve3 (I213, I405!)       *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern6"] && inBudget[],
            Module[{seenF6a = <||>},
                Do[
                    If[! inBudget[], Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            commAB, skCs, skDs, YC, YD, br, g4, q0, r1, r2, cutExt, cutInt, hasABDen,
                            fOpp, fSame, evalPair, rem6a},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        hasABDen = MemberQ[Sort /@ info["IntDenEdges"], Sort[{vA, vB}]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[! inBudget[], Break[]];
                            YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                            Do[
                                If[! inBudget[], Break[]];
                                rem6a = remBudget[];
                                br = BoxRootsC3C3[skC, skD, subAB, tR, True, rem6a];
                                If[! AssociationQ[br] || ! KeyExistsQ[br, "Roots"], Continue[]];
                                g4 = br["G4Det"]; q0 = br["G4PSO"][[2]];
                                Module[{isRat6a = (q0 === 1 || NumericQ[q0])},
                                    If[isRat6a && ! hasABDen, Continue[]]; (* already handled by Pattern 2 if non-adjacent! *)
                                    {r1, r2} = If[isRat6a, br["Roots"], br["Roots"] /. Sqrt[q0] -> sqS];
                                    cutExt = <|vA -> subAB, vB -> subAB,
                                               vC -> DeleteCases[{1, 2, 3, 4}, skC],
                                               vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
                                    cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                    evalPair[YA_, YB_] := Quiet@EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] /
                                        ((z - zz)^2 * tR * g4);
                                    rem6a = remBudget[];
                                    fOpp = TimeConstrained[
                                        Quiet@If[isRat6a, Factor[evalPair[r1, r2] + evalPair[r2, r1]],
                                            EvalRatModSqrt[evalPair[r1, r2] + evalPair[r2, r1], sqS, q0]],
                                        rem6a, $Failed
                                    ];
                                    If[fOpp =!= $Failed && fOpp =!= 0 && FreeQ[fOpp, Factor | ComplexInfinity | Indeterminate] &&
                                       ! KeyExistsQ[seenF6a, fOpp] && ! KeyExistsQ[seenF6a, -fOpp],
                                        seenF6a[fOpp] = True;
                                        If[inBudget[], collectRes6D[IteratedResidues6D[fOpp, {tR}, remBudget[], maxDW]]];
                                    ];
                                    If[! hasABDen && inBudget[],
                                        rem6a = remBudget[];
                                        fSame = TimeConstrained[
                                            Quiet@If[isRat6a, Factor[evalPair[r1, r1] + evalPair[r2, r2]],
                                                EvalRatModSqrt[evalPair[r1, r1] + evalPair[r2, r2], sqS, q0]],
                                            rem6a, $Failed
                                        ];
                                        If[fSame =!= $Failed && fSame =!= 0 && FreeQ[fSame, Factor | ComplexInfinity | Indeterminate] &&
                                           ! KeyExistsQ[seenF6a, fSame] && ! KeyExistsQ[seenF6a, -fSame],
                                            seenF6a[fSame] = True;
                                            (* Only Cauchy DeltaW=0 on fSame (squared uncut props on r1=r2 create chart-dependent higher-pole artifacts!) *)
                                            If[inBudget[], collectRes6D[IteratedResidues6D[fSame, {tR}, remBudget[], 0]]];
                                        ];
                                    ];
                                ];
                            , {subAB, Subsets[commAB, {2}]}];
                        , {skC, skCs}, {skD, skDs}];
                    ];
                , {sp, allBipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 2b: Cascade Diamond 2 Curve3 + 2 Sequential BoxRoots    *)
        (* (Solves I280, I283, I288!)                                      *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern2"] && inBudget[],
            Module[{orders = DedupByLoopAuts6D[Permutations[loops], auts],
                    seen2b = <||>,
                    tP2bEnd = AbsoluteTime[] + If[exhaustive, Min[5., timeBudget * 0.3],
                        If[! hasCase1W0 && Lookup[ratByDW, 0, {}] === {}, Min[3., timeBudget * 0.25], Min[1.5, timeBudget * 0.15]]],
                    dw2b = If[exhaustiveDescent || (ratByDW === <||> && ! hasCase1WD), maxDW, 0]},
                Do[
                    If[AbsoluteTime[] > tP2bEnd || ! inBudget[], Break[]];
                    Module[{vC = ord[[1]], vD = ord[[2]], vA = ord[[3]], vB = ord[[4]],
                            adj = info["IntDenAdj"], skCs, skDs, YC, YD, brA, YA, brB, YB,
                            intAAll, intBAll, intASubs, intBSubs, cutExt, cutInt, f1, rem2b},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3, Continue[]];
                        If[! MemberQ[adj[vA], vB], Continue[]]; (* cascade requires edge A-B! *)
                        intAAll = Intersection[adj[vA], {vC, vD}];
                        intBAll = Intersection[adj[vB], {vA, vC, vD}];
                        intASubs = Select[Reverse[Subsets[intAAll]],
                            With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vA]]] &];
                        intBSubs = Select[Reverse[Subsets[intBAll]],
                            MemberQ[#, vA] && With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vB]]] &];
                        If[intASubs === {} || intBSubs === {}, Continue[]];
                        If[! exhaustive, intASubs = Take[intASubs, UpTo[2]]; intBSubs = Take[intBSubs, UpTo[2]]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tP2bEnd || ! inBudget[], Break[]];
                            YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                            Module[{yCD = <|vC -> YC, vD -> YD|>},
                                Do[
                                    If[AbsoluteTime[] > tP2bEnd || ! inBudget[], Break[]];
                                    Module[{needExtA = 4 - Length[intA]},
                                        Do[
                                            If[AbsoluteTime[] > tP2bEnd || ! inBudget[], Break[]];
                                            rem2b = Min[remBudget[], Max[0.2, tP2bEnd - AbsoluteTime[]]];
                                            brA = If[Length[intA] == 2 && Length[subA] == 2,
                                                BoxRootsC3C3[skC, skD, subA, tR, False, rem2b],
                                                TimeConstrained[BoxRoots6D[Join[ExtX6D[[subA]], Lookup[yCD, intA]]], rem2b, $Failed]
                                            ];
                                            If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Continue[]];
                                            Do[
                                                If[AbsoluteTime[] > tP2bEnd || ! inBudget[], Break[]];
                                                YA = brA["Roots"][[rA]];
                                                Module[{yCDA = Append[yCD, vA -> YA]},
                                                    Do[
                                                        If[AbsoluteTime[] > tP2bEnd || ! inBudget[], Break[]];
                                                        Module[{needExtB = 4 - Length[intB]},
                                                            Do[
                                                                If[AbsoluteTime[] > tP2bEnd || ! inBudget[], Break[]];
                                                                rem2b = Min[remBudget[], Max[0.2, tP2bEnd - AbsoluteTime[]]];
                                                                brB = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subB]], Lookup[yCDA, intB]]], rem2b, $Failed];
                                                                If[! AssociationQ[brB] || ! KeyExistsQ[brB, "Roots"], Continue[]];
                                                                cutExt = <|vC -> DeleteCases[{1, 2, 3, 4}, skC],
                                                                           vD -> DeleteCases[{1, 2, 3, 4}, skD],
                                                                           vA -> subA, vB -> subB|>;
                                                                cutInt = DeleteDuplicates@Join[
                                                                    Sort[{vA, #}] & /@ intA,
                                                                    Sort[{vB, #}] & /@ intB
                                                                ];
                                                                Do[
                                                                    If[AbsoluteTime[] > tP2bEnd || ! inBudget[], Break[]];
                                                                    YB = brB["Roots"][[rB]];
                                                                    rem2b = Min[remBudget[], Max[0.2, tP2bEnd - AbsoluteTime[]]];
                                                                    f1 = TimeConstrained[
                                                                        Quiet@Factor[EvalUncutEdges6D[info, Append[yCDA, vB -> YB], cutExt, cutInt] /
                                                                            ((z - zz)^2 * tR * brA["Jac"] * brB["Jac"])],
                                                                        rem2b, $Failed
                                                                    ];
                                                                    If[f1 =!= $Failed && f1 =!= 0 && FreeQ[f1, Factor | ComplexInfinity | Indeterminate] &&
                                                                       ! KeyExistsQ[seen2b, f1] && ! KeyExistsQ[seen2b, -f1],
                                                                        seen2b[f1] = True;
                                                                        collectRes6D[IteratedResidues6D[f1, {tR}, rem2b, dw2b]];
                                                                    ];
                                                                , {rB, 1, 2}];
                                                            , {subB, Subsets[extMap[vB], {needExtB}]}];
                                                        ];
                                                    , {intB, intBSubs}];
                                                ];
                                            , {rA, 1, 2}];
                                        , {subA, Subsets[extMap[vA], {needExtA}]}];
                                    ];
                                , {intA, intASubs}];
                            ];
                        , {skC, skCs}, {skD, skDs}];
                    ];
                , {ord, orders}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 3b: 3 Curve3 + 1 BoxRoots6D (I191, I288!)               *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern3"] && inBudget[],
            Module[{cands = DedupByLoopAuts6D[loops, auts], seen3b = <||>,
                    tP3bEnd = AbsoluteTime[] + If[exhaustive, Min[4., timeBudget * 0.25],
                        If[! hasCase1W0 && Lookup[ratByDW, 0, {}] === {}, Min[2.5, timeBudget * 0.2], Min[1.2, timeBudget * 0.12]]],
                    dw3b = If[exhaustiveDescent || (ratByDW === <||> && ! hasCase1WD), maxDW, 0]},
                Do[
                    If[AbsoluteTime[] > tP3bEnd || ! inBudget[], Break[]];
                    Module[{vB = v4, others = Complement[loops, {v4}], adjB, intBAll, intBSubs,
                            skList, t2 = $lsT2, t3 = $lsT3, Y1, Y2, Y3, yMap3, brB, YB, cutExt, cutInt, f2, remB},
                        If[! AllTrue[others, Length[extMap[#]] >= 3 &], Continue[]];
                        adjB = info["IntDenAdj"][vB];
                        intBAll = Intersection[adjB, others];
                        intBSubs = Select[Reverse[Subsets[intBAll]],
                            With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vB]]] &];
                        If[intBSubs === {}, Continue[]];
                        If[! exhaustive, intBSubs = Take[intBSubs, UpTo[2]]];
                        skList = Table[
                            If[Length[extMap[v]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v]]}, {1, 2, 3, 4}],
                            {v, others}
                        ];
                        Do[
                            If[AbsoluteTime[] > tP3bEnd || ! inBudget[], Break[]];
                            Y1 = Curve3Pin6D[cmb[[1]], 1];
                            Y2 = Curve3Pin6D[cmb[[2]], t2];
                            Y3 = Curve3Pin6D[cmb[[3]], t3];
                            yMap3 = AssociationThread[others, {Y1, Y2, Y3}];
                            Do[
                                If[AbsoluteTime[] > tP3bEnd || ! inBudget[], Break[]];
                                Module[{needExtB = 4 - Length[intB]},
                                    Do[
                                        If[AbsoluteTime[] > tP3bEnd || ! inBudget[], Break[]];
                                        remB = Min[remBudget[], Max[0.2, tP3bEnd - AbsoluteTime[]]];
                                        brB = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subB]], Lookup[yMap3, intB]]], remB, $Failed];
                                        If[! AssociationQ[brB] || ! KeyExistsQ[brB, "Roots"], Continue[]];
                                        cutExt = Append[
                                            AssociationThread[others, DeleteCases[{1, 2, 3, 4}, #] & /@ cmb],
                                            vB -> subB
                                        ];
                                        cutInt = Sort[{vB, #}] & /@ intB;
                                        Do[
                                            If[AbsoluteTime[] > tP3bEnd || ! inBudget[], Break[]];
                                            YB = brB["Roots"][[rB]];
                                            remB = Min[remBudget[], Max[0.2, tP3bEnd - AbsoluteTime[]]];
                                            f2 = TimeConstrained[
                                                Quiet@Factor[EvalUncutEdges6D[info, Append[yMap3, vB -> YB], cutExt, cutInt] /
                                                    ((z - zz)^3 * t2 * t3 * brB["Jac"])],
                                                remB, $Failed
                                            ];
                                            If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate] &&
                                               ! KeyExistsQ[seen3b, f2] && ! KeyExistsQ[seen3b, -f2],
                                                seen3b[f2] = True;
                                                collectLS[Res2Simple[f2, {t2, t3}, Min[0.6, remB]], 0];
                                                If[AbsoluteTime[] <= tP3bEnd && inBudget[],
                                                    collectRes6D[IteratedResidues6D[f2, {t2, t3}, Min[1., remB], dw3b]]
                                                ];
                                                If[AbsoluteTime[] <= tP3bEnd && inBudget[],
                                                    collectRes6D[IteratedResidues6D[f2, {t3, t2}, Min[1., remB], dw3b]]
                                                ];
                                            ];
                                        , {rB, 1, 2}];
                                    , {subB, Subsets[extMap[vB], {needExtB}]}];
                                ];
                            , {intB, intBSubs}];
                        , {cmb, Take[Tuples[skList], UpTo[If[exhaustive, 256, 24]]]}];
                    ];
                , {v4, cands}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 3 & 3d: Bipartite 1 Curve3 + 1 Surface2 + 2 BoxRoots    *)
        (*   3:  vB on (3 ext, 1 int), vA on (2 ext, 2 int)                *)
        (*   3d: BOTH vA, vB on (2 ext, 2 int) -> pigeonhole square! (I58) *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern3"] && inBudget[],
            Module[{p3Orders, p3dOrders, seenF2 = <||>,
                    tP3End = AbsoluteTime[] + If[(Lookup[ratByDW, 0, {}] =!= {} || hasCase1W0) && ! exhaustive,
                        Min[5.0, timeBudget * 0.45], Min[7., timeBudget * 0.65]],
                    remP3},
                remP3 = Function[Min[tLim, Max[0.2, Min[tP3End - AbsoluteTime[], timeBudget - (AbsoluteTime[] - t0)]]]];
                p3Orders = DedupByLoopAuts6D[Flatten[Table[
                    With[{A = sp[[1, 1]], B = sp[[1, 2]], C = sp[[2, 1]], D = sp[[2, 2]]},
                        {{A, B, C, D}, {A, B, D, C}, {B, A, C, D}, {B, A, D, C}}
                    ], {sp, bipSplits}], 1], auts];
                Do[
                    If[AbsoluteTime[] > tP3End || ! inBudget[], Break[]];
                    Module[{vA = ord[[1]], vB = ord[[2]], vC = ord[[3]], vD = ord[[4]],
                            skDs, YD, YC, JC, brBMap, brAMap, brB, brA, YA, YB, cutExt, cutInt, f2},
                        If[Length[extMap[vD]] < 3 || Length[extMap[vC]] < 2 ||
                           Length[extMap[vB]] < 3 || Length[extMap[vA]] < 2, Continue[]];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tP3End || ! inBudget[], Break[]];
                            {YC, JC} = Surface2Pin6D[subC, aC, bC];
                            brBMap = Select[
                                AssociationMap[
                                    BoxRootsS2Only[subC, #, aC, bC, remP3[]] &,
                                    Subsets[extMap[vB], {3}]
                                ],
                                AssociationQ[#] && KeyExistsQ[#, "Roots"] &
                            ];
                            If[brBMap === <||>, Continue[]];
                            Do[
                                If[AbsoluteTime[] > tP3End || ! inBudget[], Break[]];
                                YD = Curve3Pin6D[skD, 1];
                                brAMap = Select[
                                    AssociationMap[
                                        BoxRootsS2C3[subC, skD, #, aC, bC, remP3[]] &,
                                        Subsets[extMap[vA], {2}]
                                    ],
                                    AssociationQ[#] && KeyExistsQ[#, "Roots"] &
                                ];
                                If[brAMap === <||>, Continue[]];
                                Do[
                                    If[AbsoluteTime[] > tP3End || ! inBudget[], Break[]];
                                    brA = brAMap[subA2]; brB = brBMap[subB3];
                                    cutExt = <|vA -> subA2, vB -> subB3, vC -> subC, vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
                                    cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}]};
                                    Do[
                                        If[AbsoluteTime[] > tP3End || ! inBudget[], Break[]];
                                        YA = brA["Roots"][[rA]]; YB = brB["Roots"][[rB]];
                                        Module[{remB = remP3[]},
                                            f2 = TimeConstrained[
                                                Quiet@Factor[EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] /
                                                    ((z - zz) * JC * brA["Jac"] * brB["Jac"])],
                                                remB, $Failed
                                            ];
                                            If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate] &&
                                               ! KeyExistsQ[seenF2, f2] && ! KeyExistsQ[seenF2, -f2],
                                                seenF2[f2] = True;
                                                collectLS[Res2Simple[f2, {aC, bC}, Min[0.6, remB]], 0];
                                                If[AbsoluteTime[] <= tP3End && inBudget[],
                                                    collectRes6D[IteratedResidues6D[f2, {aC, bC}, Min[1.0, remP3[]],
                                                        If[Lookup[ratByDW, 0, {}] === {} && ! hasCase1W0, Min[1, maxDW], 0]]]
                                                ];
                                                If[AbsoluteTime[] <= tP3End && inBudget[],
                                                    collectRes6D[IteratedResidues6D[f2, {bC, aC}, Min[1.0, remP3[]], 0]]
                                                ];
                                            ];
                                        ];
                                    , {rA, 1, 2}, {rB, 1, 2}];
                                , {subB3, Keys[brBMap]}, {subA2, Keys[brAMap]}];
                            , {skD, skDs}];
                        , {subC, Subsets[extMap[vC], {2}]}];
                    ];
                , {ord, p3Orders}];

                (* Pattern 3d: 1 Curve3(t=1) + 1 Surface2(a,b) + 2 Box(2 ext, 2 int) *)
                If[inBudget[],
                Module[{tP3dEnd = AbsoluteTime[] + If[exhaustive, Min[4., timeBudget * 0.25],
                            If[! hasCase1W0 && Lookup[ratByDW, 0, {}] === {}, Min[2.5, timeBudget * 0.2], Min[1.2, timeBudget * 0.12]]],
                        dw3d = If[exhaustiveDescent || (ratByDW === <||> && ! hasCase1WD), maxDW, 0]},
                p3dOrders = DedupByLoopAuts6D[Flatten[Table[
                    With[{A = sp[[1, 1]], B = sp[[1, 2]], C = sp[[2, 1]], D = sp[[2, 2]]},
                        {{A, B, C, D}, {A, B, D, C}}
                    ], {sp, bipSplits}], 1], auts];
                Do[
                    If[AbsoluteTime[] > tP3dEnd || ! inBudget[], Break[]];
                    Module[{vA = ord[[1]], vB = ord[[2]], vC = ord[[3]], vD = ord[[4]],
                            skDs, YD, YC, JC, brAMap, brBMap, brA, brB, YA, YB, cutExt, cutInt, f2},
                        If[Length[extMap[vD]] < 3 || Length[extMap[vC]] < 2 ||
                           Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tP3dEnd || ! inBudget[], Break[]];
                            {YC, JC} = Surface2Pin6D[subC, aC, bC];
                            Do[
                                If[AbsoluteTime[] > tP3dEnd || ! inBudget[], Break[]];
                                YD = Curve3Pin6D[skD, 1];
                                brAMap = Select[
                                    AssociationMap[
                                        BoxRootsS2C3[subC, skD, #, aC, bC, Min[remBudget[], Max[0.2, tP3dEnd - AbsoluteTime[]]]] &,
                                        Subsets[extMap[vA], {2}]
                                    ],
                                    AssociationQ[#] && KeyExistsQ[#, "Roots"] &
                                ];
                                If[brAMap === <||>, Continue[]];
                                brBMap = Select[
                                    AssociationMap[
                                        BoxRootsS2C3[subC, skD, #, aC, bC, Min[remBudget[], Max[0.2, tP3dEnd - AbsoluteTime[]]]] &,
                                        Subsets[extMap[vB], {2}]
                                    ],
                                    AssociationQ[#] && KeyExistsQ[#, "Roots"] &
                                ];
                                If[brBMap === <||>, Continue[]];
                                Do[
                                    If[AbsoluteTime[] > tP3dEnd || ! inBudget[], Break[]];
                                    brA = brAMap[subA]; brB = brBMap[subB];
                                    cutExt = <|vA -> subA, vB -> subB, vC -> subC, vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
                                    cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                    Do[
                                        If[AbsoluteTime[] > tP3dEnd || ! inBudget[], Break[]];
                                        YA = brA["Roots"][[rA]]; YB = brB["Roots"][[rB]];
                                        Module[{remB = Min[remBudget[], Max[0.2, tP3dEnd - AbsoluteTime[]]]},
                                            f2 = TimeConstrained[
                                                Quiet@Factor[EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] /
                                                    ((z - zz) * JC * brA["Jac"] * brB["Jac"])],
                                                remB, $Failed
                                            ];
                                            If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate] &&
                                               ! KeyExistsQ[seenF2, f2] && ! KeyExistsQ[seenF2, -f2],
                                                seenF2[f2] = True;
                                                collectLS[Res2Simple[f2, {aC, bC}, Min[0.6, remB]], 0];
                                                If[AbsoluteTime[] <= tP3dEnd && inBudget[], collectRes6D[IteratedResidues6D[f2, {aC, bC}, Min[1., remB], dw3d]]];
                                                If[AbsoluteTime[] <= tP3dEnd && inBudget[], collectRes6D[IteratedResidues6D[f2, {bC, aC}, Min[1., remB], dw3d]]];
                                            ];
                                        ];
                                    , {rA, 1, 2}, {rB, 1, 2}];
                                , {subA, Keys[brAMap]}, {subB, Keys[brBMap]}];
                            , {skD, skDs}];
                        , {subC, Subsets[extMap[vC], {2}]}];
                    ];
                , {ord, p3dOrders}];
                ];
                ];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 5: Star K_{1,3} Solver (I34, I52, I124, I148!)          *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern5"] && inBudget[],
            Module[{starCenters = Select[loops, Length[info["IntDenAdj"][#]] == 3 && Length[extMap[#]] >= 1 &],
                    collectP5, collectResP5, seenP5 = <||>,
                    tP5End = AbsoluteTime[] + If[(Lookup[ratByDW, 0, {}] =!= {} || hasCase1W0) && ! exhaustive,
                        Min[2.5, timeBudget * 0.25], Min[5., timeBudget * 0.45]],
                    remP5},
                remP5 = Function[Min[tLim, Max[0.2, Min[tP5End - AbsoluteTime[], timeBudget - (AbsoluteTime[] - t0)]]]];
                (* Close Pattern 5 residues under exact 4-point scalar parity z <-> zz
                   (the gauge-fixing r=1 in Fold3Pin16D breaks y3 <-> y4 on single charts). *)
                collectP5 = Function[Module[{args = {##}, list, dw},
                    list = args[[1]];
                    dw = If[Length[args] >= 2, args[[2]], 0];
                    collectLS[Join[list, list /. {z -> zz, zz -> z}], dw]
                ]];
                collectResP5 = Function[res,
                    KeyValueMap[Function[{dw, vals},
                        If[vals =!= {}, collectP5[vals, dw]]
                    ], Lookup[res, "ByWeightDrop", <||>]];
                    If[Lookup[res, "Algebraic", {}] =!= {}, collectP5[res["Algebraic"], 0]];
                ];
                starCenters = DedupByLoopAuts6D[starCenters, auts];
                Do[
                    If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                    Module[{v0 = vc, leaves = Complement[loops, {vc}], ym, Y0, j0, brMaps, brList,
                            gProd, psoP, cutExt, cutInt, raw2, allSubs},
                        If[! AllTrue[leaves, Length[extMap[#]] >= 3 &], Continue[]];
                        Do[
                            If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                            ym = Fold3Pin16DMeasure[e0, sSt, tSt];
                            If[ym === $Failed, Continue[]];
                            {Y0, j0} = ym;
                            brMaps = Table[
                                AssociationMap[
                                    BoxRootsFold1[e0, #, sSt, tSt, remP5[]] &,
                                    Subsets[extMap[vl], {3}]
                                ],
                                {vl, leaves}
                            ];
                            allSubs = Tuples[Keys /@ brMaps];
                            Do[
                                If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                                brList = MapThread[#1[#2] &, {brMaps, subs}];
                                If[! AllTrue[brList, AssociationQ[#] && KeyExistsQ[#, "Roots"] &], Continue[]];
                                gProd = Factor[Times @@ (#["G4Det"] & /@ brList)];
                                psoP = FastPSO[gProd];
                                If[psoP[[2]] =!= 1 && ! NumericQ[psoP[[2]]], Continue[]];
                                cutExt = Append[AssociationThread[leaves, subs], v0 -> {e0}];
                                cutInt = Sort[{v0, #}] & /@ leaves;
                                (* Identify distinct non-square radicands among the 3 leaves *)
                                Module[{nsqs = (#["G4PSO"][[2]] &) /@ brList, nonTriv, q0},
                                    nonTriv = DeleteDuplicates@Select[nsqs, # =!= 1 && ! NumericQ[#] &];
                                    If[Length[nonTriv] == 0,
                                        (* All 3 leaves rational! *)
                                        Do[
                                            If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                                            Module[{yMap = Append[AssociationThread[leaves,
                                                    MapThread[#1["Roots"][[#2]] &, {brList, rIdx}]], v0 -> Y0],
                                                    rem5 = remP5[]},
                                                raw2 = TimeConstrained[Quiet@Factor[
                                                    EvalUncutEdges6D[info, yMap, cutExt, cutInt] * j0 /
                                                    (Times @@ (#["Jac"] & /@ brList))
                                                ], rem5, $Failed];
                                                If[raw2 =!= $Failed && raw2 =!= 0 && FreeQ[raw2, Factor | ComplexInfinity | Indeterminate] &&
                                                   ! KeyExistsQ[seenP5, raw2] && ! KeyExistsQ[seenP5, -raw2],
                                                    seenP5[raw2] = True;
                                                    collectP5[Res2Simple[raw2, {sSt, tSt}, Min[0.5, rem5]], 0];
                                                    If[AbsoluteTime[] <= tP5End && inBudget[],
                                                        collectResP5[IteratedResidues6D[raw2, {sSt, tSt}, Min[0.9, remP5[]], maxDW]]
                                                    ];
                                                    If[AbsoluteTime[] <= tP5End && inBudget[],
                                                        collectResP5[IteratedResidues6D[raw2, {tSt, sSt}, Min[0.9, remP5[]], maxDW]]
                                                    ];
                                                ];
                                            ];
                                        , {rIdx, Tuples[{1, 2}, 3]}];
                                    , If[Length[nonTriv] == 1,
                                        (* Exactly 2 leaves share the same sqrt q0, 3rd leaf is rational! *)
                                        q0 = nonTriv[[1]];
                                        Module[{ratIdx = First@Position[nsqs, _?(# === 1 || NumericQ[#] &), {1}][[1]],
                                                pairIdx, rMats},
                                            pairIdx = Complement[{1, 2, 3}, {ratIdx}];
                                            rMats = Table[brList[[k]]["Roots"] /. Sqrt[q0] -> sqS, {k, 3}];
                                            Do[
                                                If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                                                Do[
                                                    If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                                                    Module[{yM1, yM2, f1, f2, comb, rem5 = remP5[]},
                                                        yM1 = <|v0 -> Y0, leaves[[ratIdx]] -> rMats[[ratIdx, r0]],
                                                                leaves[[pairIdx[[1]]]] -> rMats[[pairIdx[[1]], rp[[1]]]],
                                                                leaves[[pairIdx[[2]]]] -> rMats[[pairIdx[[2]], rp[[2]]]]|>;
                                                        yM2 = <|v0 -> Y0, leaves[[ratIdx]] -> rMats[[ratIdx, r0]],
                                                                leaves[[pairIdx[[1]]]] -> rMats[[pairIdx[[1]], 3 - rp[[1]]]],
                                                                leaves[[pairIdx[[2]]]] -> rMats[[pairIdx[[2]], 3 - rp[[2]]]]|>;
                                                        f1 = EvalUncutEdges6D[info, yM1, cutExt, cutInt] * j0 / (psoP[[1]] * Sqrt[psoP[[2]]]);
                                                        f2 = EvalUncutEdges6D[info, yM2, cutExt, cutInt] * j0 / (psoP[[1]] * Sqrt[psoP[[2]]]);
                                                        comb = TimeConstrained[Quiet@EvalRatModSqrt[f1 + f2, sqS, q0], rem5, $Failed];
                                                        If[comb =!= $Failed && comb =!= 0 && FreeQ[comb, Factor | ComplexInfinity | Indeterminate] &&
                                                           ! KeyExistsQ[seenP5, comb] && ! KeyExistsQ[seenP5, -comb],
                                                            seenP5[comb] = True;
                                                            collectP5[Res2Simple[comb, {sSt, tSt}, Min[0.5, rem5]], 0];
                                                            If[AbsoluteTime[] <= tP5End && inBudget[],
                                                                collectResP5[IteratedResidues6D[comb, {sSt, tSt}, Min[0.9, remP5[]], maxDW]]
                                                            ];
                                                            If[AbsoluteTime[] <= tP5End && inBudget[],
                                                                collectResP5[IteratedResidues6D[comb, {tSt, sSt}, Min[0.9, remP5[]], maxDW]]
                                                            ];
                                                        ];
                                                    ];
                                                , {rp, {{1, 1}, {1, 2}}}];
                                            , {r0, 1, 2}];
                                        ];
                                    ]];
                                ];
                            , {subs, If[exhaustive, allSubs, Take[allSubs, UpTo[16]]]}];
                        , {e0, extMap[v0]}];
                        (* Fast 1-variable Star-Surface2 complement when star center v0 has >= 2 ext pins *)
                        If[Length[extMap[v0]] >= 2 && AbsoluteTime[] <= tP5End && inBudget[],
                            Do[
                                If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                                Module[{Y0s, j0s, brS2, allS2, cutExtS, cutIntS, rawS0, rawS1, ratioS, lamS},
                                    {Y0s, j0s} = Surface2Pin6D[sub0, aC, bC];
                                    j0s = ProjectiveCutMeasure6D[Y0s, ExtX6D[[sub0]], {aC, bC}];
                                    brS2 = Table[
                                        AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], {Y0s}]], Min[0.8, remP5[]], $Failed] &,
                                            Subsets[extMap[vl], {3}]],
                                        {vl, leaves}
                                    ];
                                    allS2 = Tuples[Keys /@ brS2];
                                    Do[
                                        If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                                        Module[{bL = MapThread[#1[#2] &, {brS2, s2}]},
                                            If[! AllTrue[bL, AssociationQ[#] && KeyExistsQ[#, "Roots"] &], Continue[]];
                                            cutExtS = Append[AssociationThread[leaves, s2], v0 -> sub0];
                                            cutIntS = Sort[{v0, #}] & /@ leaves;
                                            Do[
                                                If[AbsoluteTime[] > tP5End || ! inBudget[], Break[]];
                                                Module[{yMS = Append[AssociationThread[leaves, MapThread[#1["Roots"][[#2]] &, {bL, rIdx}]], v0 -> Y0s]},
                                                    rawS0 = TimeConstrained[Quiet@Factor[
                                                        EvalUncutEdges6D[info, yMS, cutExtS, cutIntS] * j0s / (Times @@ (#["Jac"] & /@ bL))
                                                    ], Min[0.6, remP5[]], $Failed];
                                                    If[rawS0 === $Failed || rawS0 === 0 || ! FreeQ[rawS0, Factor | ComplexInfinity | Indeterminate], Continue[]];
                                                    ratioS = Quiet@Factor[(rawS0 /. {aC -> lamS*aC, bC -> lamS*bC}) / rawS0];
                                                    If[ratioS =!= lamS^(-2), Continue[]];
                                                    rawS1 = Quiet@Factor[rawS0 /. bC -> 1];
                                                    If[rawS1 =!= 0 && FreeQ[rawS1, Factor | ComplexInfinity | Indeterminate] &&
                                                       ! KeyExistsQ[seenP5, rawS1] && ! KeyExistsQ[seenP5, -rawS1],
                                                        seenP5[rawS1] = True;
                                                        collectRes6D[IteratedResidues6D[rawS1, {aC}, Min[0.8, remP5[]], maxDW]];
                                                    ];
                                                ];
                                            , {rIdx, Tuples[{1, 2}, 3]}];
                                        ];
                                    , {s2, If[exhaustive, allS2, Take[allS2, UpTo[16]]]}];
                                ];
                            , {sub0, Subsets[extMap[v0], {2}]}];
                        ];
                    ];
                , {vc, starCenters}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* HEAVIER 3-VARIABLE PATTERNS (2c, 2d, 3c, 6b, 3e):               *)
        (* Run automatically when no DeltaW=0 / no LS found yet            *)
        (* (or when Exhaustive6D -> True), within TimeBudget!              *)
        (* --------------------------------------------------------------- *)
        If[OptionValue["RunPattern2"] && ((! hasCase1W0 && Lookup[ratByDW, 0, {}] === {}) || exhaustive) && inBudget[],
            (* PATTERN 2c (Generalized Gen-2c / NullEdgeS2P):
               2 Surface2 vertices (vC, vD) joined by cut edge x[C,D]=0 with exact SO(1,1) boost gauge bD=1,
               plus 2 rational BoxRoots vertices (vA, vB) choosing ANY valid subset of internal pins in {vC, vD}!
               Verified badBoost=0, gauge-invariant, 0 spurious on all banked benchmarks; solves I170, I259, I265, I337, I383, I386! *)
            Module[{spList2c, seen2c = <||>,
                    tP2cEnd = AbsoluteTime[] + If[exhaustive, Min[7., timeBudget * 0.30], Min[2.5, timeBudget * 0.25]],
                    rem2c},
                rem2c = Function[Min[tLim, Max[0.2, Min[tP2cEnd - AbsoluteTime[], timeBudget - (AbsoluteTime[] - t0)]]]];
                spList2c = DedupByLoopAuts6D[
                    Flatten[Table[
                        With[{ed = Sort[e], r2 = Complement[loops, e]},
                            {{ed, r2}}
                        ],
                        {e, info["IntDenEdges"]}
                    ], 1],
                    auts
                ];
                Do[
                    If[AbsoluteTime[] > tP2cEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                    Module[{vC = sp[[1, 1]], vD = sp[[1, 2]], vA = sp[[2, 1]], vB = sp[[2, 2]],
                            adj = info["IntDenAdj"], iAAll, iBAll, iASubs, iBSubs, cdPairs2c,
                            YC, jC, YD0, jD0, eqCD, fl, linFacs},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2, Continue[]];
                        iAAll = Intersection[adj[vA], {vC, vD}];
                        iBAll = Intersection[adj[vB], {vC, vD}];
                        iASubs = Select[Reverse[Subsets[iAAll]],
                            With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vA]]] &];
                        iBSubs = Select[Reverse[Subsets[iBAll]],
                            With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vB]]] &];
                        If[iASubs === {} || iBSubs === {}, Continue[]];
                        cdPairs2c = SortBy[
                            Tuples[{Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}],
                            Length[Intersection[#[[1]], #[[2]]]] &
                        ];
                        If[! exhaustive, cdPairs2c = Take[cdPairs2c, UpTo[9]]];
                        Do[
                            If[AbsoluteTime[] > tP2cEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                            Module[{subC = cdPr[[1]], subD = cdPr[[2]]},
                                {YC, jC} = Surface2Pin6D[subC, aC, bC];
                                jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                                {YD0, jD0} = Surface2Pin6D[subD, aD, bD];
                                jD0 = ProjectiveCutMeasure6D[YD0, ExtX6D[[subD]], {aD, bD}];
                                eqCD = Factor[Dot6[YC, YD0]];
                                If[eqCD === 0, Continue[]];
                                fl = FactorList[Numerator[Together[eqCD]]][[2 ;; All, 1]];
                                linFacs = Select[fl, PolynomialQ[#, aD] && Exponent[#, aD] == 1 &];
                                Do[
                                    If[AbsoluteTime[] > tP2cEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                    Module[{sol, jCD, YD, jD1, freeV = {aC, bC}, yCD, brACache = <||>, brBCache = <||>},
                                        sol = First@Quiet@Solve[lf == 0, aD];
                                        jCD = Factor[(D[eqCD, aD] /. sol) /. bD -> 1];
                                        If[jCD === 0, Continue[]];
                                        YD = Factor[(YD0 /. sol) /. bD -> 1];
                                        jD1 = Factor[(jD0 /. sol) /. bD -> 1];
                                        yCD = <|vC -> YC, vD -> YD|>;
                                        (* Precompute BoxRoots6D per (intSubset, extSubset) *)
                                        Do[
                                            If[AbsoluteTime[] > tP2cEnd || ! inBudget[], Break[]];
                                            Module[{neA = 4 - Length[iAs], mpA},
                                                mpA = Select[AssociationMap[
                                                    TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], Lookup[yCD, iAs]]], Min[0.5, rem2c[]], $Failed] &,
                                                    Subsets[extMap[vA], {neA}]
                                                ], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                                                If[mpA =!= <||>, brACache[iAs] = mpA];
                                            ];
                                        , {iAs, iASubs}];
                                        If[brACache === <||>, Continue[]];
                                        Do[
                                            If[AbsoluteTime[] > tP2cEnd || ! inBudget[], Break[]];
                                            Module[{neB = 4 - Length[iBs], mpB},
                                                mpB = Select[AssociationMap[
                                                    TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], Lookup[yCD, iBs]]], Min[0.5, rem2c[]], $Failed] &,
                                                    Subsets[extMap[vB], {neB}]
                                                ], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                                                If[mpB =!= <||>, brBCache[iBs] = mpB];
                                            ];
                                        , {iBs, iBSubs}];
                                        If[brBCache === <||>, Continue[]];
                                        Do[
                                            If[AbsoluteTime[] > tP2cEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                            Module[{brAM = brACache[iAs], brBM = brBCache[iBs], cutExt, cutInt},
                                                Do[
                                                    If[AbsoluteTime[] > tP2cEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                                    cutExt = <|vC -> subC, vD -> subD, vA -> subA, vB -> subB|>;
                                                    cutInt = DeleteDuplicates@Join[{Sort[{vC, vD}]}, Sort[{vA, #}] & /@ iAs, Sort[{vB, #}] & /@ iBs];
                                                    Do[
                                                        If[AbsoluteTime[] > tP2cEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                                        Module[{YA = brAM[subA]["Roots"][[rA]], YB = brBM[subB]["Roots"][[rB]], raw, r2s,
                                                                remB = rem2c[], dw2c = If[exhaustiveDescent || (ratByDW === <||> && ! hasCase1WD), maxDW, 0]},
                                                            raw = TimeConstrained[Quiet@Factor[
                                                                EvalUncutEdges6D[info, <|vC -> YC, vD -> YD, vA -> YA, vB -> YB|>, cutExt, cutInt] *
                                                                jC * jD1 / (jCD * brAM[subA]["Jac"] * brBM[subB]["Jac"])
                                                            ], Min[0.6, remB], $Failed];
                                                            If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                               ! KeyExistsQ[seen2c, raw] && ! KeyExistsQ[seen2c, -raw],
                                                                seen2c[raw] = True;
                                                                r2s = TimeConstrained[Res2Simple[raw, freeV, Min[0.6, remB]], Min[0.8, remB], {}];
                                                                If[ListQ[r2s] && r2s =!= {}, collectLS[r2s, 0]];
                                                                If[AbsoluteTime[] <= tP2cEnd && inBudget[] && (exhaustive || Lookup[ratByDW, 0, {}] === {}),
                                                                    collectRes6D[IteratedResidues6D[raw, freeV, Min[1.0, rem2c[]], dw2c]];
                                                                ];
                                                                If[AbsoluteTime[] <= tP2cEnd && inBudget[] && (exhaustive || ratByDW === <||>),
                                                                    collectRes6D[IteratedResidues6D[raw, Reverse[freeV], Min[1.0, rem2c[]], dw2c]];
                                                                ];
                                                            ];
                                                        ];
                                                    , {rA, 1, 2}, {rB, 1, 2}];
                                                , {subA, Keys[brAM]}, {subB, Keys[brBM]}];
                                            ];
                                        , {iAs, Keys[brACache]}, {iBs, Keys[brBCache]}];
                                    ];
                                , {lf, linFacs}];
                            ];
                        , {cdPr, cdPairs2c}];
                    ];
                , {sp, spList2c}];
            ];
        ];

        (* PATTERN 2d: Degenerate Matching-Box-Pair Projective P^3 Quadric Integral (I215!)
           When vA shares 2 ext pins with vC, vB shares 2 ext pins with vD, and (vC, vD) is an
           internal edge, G4_A and G4_B collapse to (YC.YD)^2, giving a homogeneous P^3 quadric
           integral Int (v^T C v) / (v^T H v)^3 -> Tr[C . H^{-1}] / Sqrt[Det[H]] (DeltaW = 1). *)
        If[OptionValue["RunPattern2"] && ((! hasCase1Any && ratByDW === <||>) || exhaustive) && inBudget[],
            Module[{cdEdges = DedupByLoopAuts6D[Sort /@ info["IntDenEdges"], auts]},
                Do[
                    If[! inBudget[] || (! exhaustive && ratByDW =!= <||>), Break[]];
                    Module[{vC = ed[[1]], vD = ed[[2]], rem2 = Complement[loops, ed], vA, vB,
                            commAC, commBD, YC, jC, YD, jD, gA, gB, psoA, psoB, cutExt, cutInt,
                            f4, v4 = {aC, bC, aD, bD}, Dp, Np, H, Cmat, detH, psoH, qVal},
                        {vA, vB} = rem2;
                        If[! (SubsetQ[info["IntDenAdj"][vA], {vC, vD}] && SubsetQ[info["IntDenAdj"][vB], {vC, vD}]),
                            Continue[]
                        ];
                        Do[
                            {vA, vB} = pairAB;
                            commAC = Intersection[extMap[vA], extMap[vC]];
                            commBD = Intersection[extMap[vB], extMap[vD]];
                            If[Length[commAC] < 2 || Length[commBD] < 2, Continue[]];
                            Do[
                                If[! inBudget[] || (! exhaustive && ratByDW =!= <||>), Break[]];
                                {YC, jC} = Surface2Pin6D[subC, aC, bC];
                                jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                                {YD, jD} = Surface2Pin6D[subD, aD, bD];
                                jD = ProjectiveCutMeasure6D[YD, ExtX6D[[subD]], {aD, bD}];
                                gA = Factor[Det[G4Mat6D[Join[ExtX6D[[subC]], {YC, YD}]]]];
                                gB = Factor[Det[G4Mat6D[Join[ExtX6D[[subD]], {YC, YD}]]]];
                                psoA = FastPSO[gA]; psoB = FastPSO[gB];
                                If[psoA[[2]] =!= 1 || psoB[[2]] =!= 1 || psoA[[1]] === 0 || psoB[[1]] === 0, Continue[]];
                                cutExt = <|vC -> subC, vD -> subD, vA -> subC, vB -> subD|>;
                                cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                f4 = TimeConstrained[Quiet@Factor[
                                    EvalUncutEdges6D[info, <|vC -> YC, vD -> YD, vA -> YC, vB -> YD|>, cutExt, cutInt] *
                                    jC * jD / (psoA[[1]] * psoB[[1]])
                                ], tLim, $Failed];
                                If[f4 === $Failed || f4 === 0 || ! FreeQ[f4, Factor | ComplexInfinity | Indeterminate], Continue[]];
                                Dp = Factor[Numerator[Together[Dot6[YC, YD]]]];
                                Np = Factor[f4 * Dp^3];
                                (* Verify Dp and Np are homogeneous quadratic polynomials in v4 = {aC, bC, aD, bD} *)
                                If[PolynomialQ[Dp, v4] && PolynomialQ[Np, v4] &&
                                   Total[Exponent[Dp, #] & /@ v4] >= 2 &&
                                   Factor[(Dp /. Thread[v4 -> $lsR * v4]) / ($lsR^2 * Dp)] === 1 &&
                                   Factor[(Np /. Thread[v4 -> $lsR * v4]) / ($lsR^2 * Np)] === 1,
                                    H = Factor[Table[D[D[Dp, v4[[i]]], v4[[j]]], {i, 4}, {j, 4}] / 2];
                                    Cmat = Factor[Table[D[D[Np, v4[[i]]], v4[[j]]], {i, 4}, {j, 4}] / 2];
                                    detH = Factor[Det[H]];
                                    If[detH =!= 0,
                                        psoH = FastPSO[detH];
                                        qVal = Factor[Tr[Cmat . Inverse[H]] / (psoH[[1]] * Sqrt[psoH[[2]]])];
                                        If[qVal =!= 0 && FreeQ[qVal, ComplexInfinity | Indeterminate],
                                            collectLS[{qVal}, 1];
                                        ];
                                    ];
                                ];
                            , {subC, If[exhaustive, Subsets[commAC, {2}], Take[Subsets[commAC, {2}], UpTo[2]]]},
                              {subD, If[exhaustive, Subsets[commBD, {2}], Take[Subsets[commBD, {2}], UpTo[2]]]}];
                        , {pairAB, {{vA, vB}, {vB, vA}}}];
                    ];
                , {ed, cdEdges}];
            ];
        ];

        If[OptionValue["RunPattern3"] && inBudget[],
            (* PATTERN 3c: 2 Curve3 + 1 Surface2(cut 1 int edge) + 1 BoxRoots6D
               Recovers I131, I231, I146, I240, I247 (both I33 cuts!), and all 9/9 of I352! *)
            Module[{orders = DedupByLoopAuts6D[Permutations[loops], auts],
                    seen3c = <||>, br4Cache = <||>,
                    tP3cEnd = AbsoluteTime[] + If[exhaustive, Min[12., timeBudget * 0.45], Min[3.5, timeBudget * 0.30]],
                    dw3c = If[exhaustiveDescent || (ratByDW === <||> && ! hasCase1WD), maxDW, 0], rem3c},
                rem3c = Function[Min[tLim, Max[0.2, Min[tP3cEnd - AbsoluteTime[], timeBudget - (AbsoluteTime[] - t0)]]]];
                Do[
                    If[AbsoluteTime[] > tP3cEnd || ! inBudget[], Break[]];
                    Module[{v1 = ord[[1]], v2 = ord[[2]], v3 = ord[[3]], v4 = ord[[4]],
                            adj = info["IntDenAdj"], int3, int4All, int4Subs, sk1s, sk2s,
                            Y1, Y2, cuts3, br4, cutExt, cutInt, raw, freeV},
                        If[v1 > v2, Continue[]]; (* v1 <-> v2 symmetric via tR -> 1/tR since vCut iterates all int3 *)
                        If[Length[extMap[v1]] < 3 || Length[extMap[v2]] < 3 || Length[extMap[v3]] < 2, Continue[]];
                        int3 = Intersection[adj[v3], {v1, v2}];
                        If[int3 === {}, Continue[]];
                        int4All = Intersection[adj[v4], {v1, v2, v3}];
                        int4Subs = Select[Reverse[Subsets[int4All]],
                            With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[v4]]] &];
                        If[int4Subs === {}, Continue[]];
                        If[! exhaustive, int4Subs = Take[int4Subs, UpTo[2]]];
                        sk1s = If[Length[extMap[v1]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v1]]}, {1, 2, 3, 4}];
                        sk2s = If[Length[extMap[v2]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v2]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tP3cEnd || ! inBudget[], Break[]];
                            Y1 = Curve3Pin6D[sk1, 1]; Y2 = Curve3Pin6D[sk2, tR];
                            Module[{y12 = <|v1 -> Y1, v2 -> Y2|>},
                                Do[
                                    If[AbsoluteTime[] > tP3cEnd || ! inBudget[], Break[]];
                                    Module[{isUnit = (vCut === v1), skCut = If[vCut === v1, sk1, sk2]},
                                        Do[
                                            If[AbsoluteTime[] > tP3cEnd || ! inBudget[], Break[]];
                                            cuts3 = Surface2CutC3Cached[skCut, sub3, isUnit, tR, aC, bC];
                                            Do[
                                                If[AbsoluteTime[] > tP3cEnd || ! inBudget[], Break[]];
                                                Module[{Y3 = c3["Y3"], j30 = c3["j30"], j3cut = c3["j3cut"], rV = c3["rV"], y123},
                                                    freeV = {rV, tR};
                                                    y123 = Append[y12, v3 -> Y3];
                                                    Do[
                                                        If[AbsoluteTime[] > tP3cEnd || ! inBudget[], Break[]];
                                                        Module[{needExt4 = 4 - Length[int4]},
                                                            Do[
                                                                If[AbsoluteTime[] > tP3cEnd || ! inBudget[], Break[]];
                                                                Module[{remB = rem3c[], brKey = {sub4, Lookup[y123, int4]}},
                                                                    br4 = If[KeyExistsQ[br4Cache, brKey],
                                                                        br4Cache[brKey],
                                                                        br4Cache[brKey] = TimeConstrained[BoxRoots6D[Join[ExtX6D[[sub4]], Lookup[y123, int4]]], remB, $Failed]
                                                                    ];
                                                                    If[! AssociationQ[br4] || ! KeyExistsQ[br4, "Roots"], Continue[]];
                                                                    cutExt = <|v1 -> DeleteCases[{1, 2, 3, 4}, sk1],
                                                                               v2 -> DeleteCases[{1, 2, 3, 4}, sk2],
                                                                               v3 -> sub3, v4 -> sub4|>;
                                                                    cutInt = DeleteDuplicates@Prepend[Sort[{v4, #}] & /@ int4, Sort[{v3, vCut}]];
                                                                    Do[
                                                                        If[AbsoluteTime[] > tP3cEnd || ! inBudget[], Break[]];
                                                                        remB = rem3c[];
                                                                        raw = TimeConstrained[Quiet@Factor[
                                                                            EvalUncutEdges6D[info, Append[y123, v4 -> br4["Roots"][[r4]]], cutExt, cutInt] *
                                                                            j30 / ((z - zz)^2 * tR * j3cut * br4["Jac"])
                                                                        ], remB, $Failed];
                                                                        If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                                           ! KeyExistsQ[seen3c, raw] && ! KeyExistsQ[seen3c, -raw],
                                                                            seen3c[raw] = True;
                                                                            collectLS[Res2Simple[raw, freeV, Min[0.6, remB]], 0];
                                                                            If[AbsoluteTime[] <= tP3cEnd && inBudget[],
                                                                                collectRes6D[IteratedResidues6D[raw, freeV, Min[1.0, rem3c[]], dw3c]]
                                                                            ];
                                                                            If[AbsoluteTime[] <= tP3cEnd && inBudget[],
                                                                                collectRes6D[IteratedResidues6D[raw, Reverse[freeV], Min[1.0, rem3c[]], dw3c]]
                                                                            ];
                                                                        ];
                                                                    , {r4, 1, 2}];
                                                                ];
                                                            , {sub4, Subsets[extMap[v4], {needExt4}]}];
                                                        ];
                                                    , {int4, int4Subs}];
                                                ];
                                            , {c3, cuts3}];
                                        , {sub3, Subsets[extMap[v3], {2}]}];
                                    ];
                                , {vCut, int3}];
                            ];
                        , {sk1, sk1s}, {sk2, sk2s}];
                    ];
                , {ord, orders}];
            ];
        ];

        If[OptionValue["RunPattern6"] && ((! hasCase1W0 && Lookup[ratByDW, 0, {}] === {}) || exhaustive) && inBudget[],
            (* PATTERN 6b: Matching-Box-Pair with Surface2Pin + EvalRatModSqrt (I154, I156, I63, I180, I211!) *)
            Module[{tP6bEnd = AbsoluteTime[] + If[hasCase1Any || ratByDW =!= <||>,
                        Min[2.0, timeBudget * 0.2], Min[5., timeBudget * 0.45]]},
                Do[
                    If[AbsoluteTime[] > tP6bEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            commAB, hasABDen, YC, jC, YD, jD, br, g4, q0, r1, r2, cutExt, cutInt, evalPair, fOpp, fSame, rem6b},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        hasABDen = MemberQ[Sort /@ info["IntDenEdges"], Sort[{vA, vB}]];
                        Do[
                            If[AbsoluteTime[] > tP6bEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                            rem6b = Min[remBudget[], Max[0.2, tP6bEnd - AbsoluteTime[]]];
                            {YC, jC} = Surface2Pin6D[subC, aC, bC];
                            jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                            {YD, jD} = Surface2Pin6D[subD, aD, 1];
                            jD = ProjectiveCutMeasure6D[Surface2Pin6D[subD, aD, bD][[1]], ExtX6D[[subD]], {aD, bD}] /. bD -> 1;
                            br = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subAB]], {YC, YD}], "AllowSqrt" -> True], rem6b, $Failed];
                            If[! AssociationQ[br] || ! KeyExistsQ[br, "Roots"], Continue[]];
                            g4 = br["G4Det"]; q0 = br["G4PSO"][[2]];
                            Module[{isRat6b = (q0 === 1 || NumericQ[q0])},
                                {r1, r2} = If[isRat6b, br["Roots"], br["Roots"] /. Sqrt[q0] -> sqS];
                                cutExt = <|vA -> subAB, vB -> subAB, vC -> subC, vD -> subD|>;
                                cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                evalPair = Function[{YA, YB}, Quiet@EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] *
                                    jC * jD / g4];
                                rem6b = Min[remBudget[], Max[0.2, tP6bEnd - AbsoluteTime[]]];
                                fOpp = TimeConstrained[
                                    Quiet@If[isRat6b, Factor[evalPair[r1, r2] + evalPair[r2, r1]],
                                        EvalRatModSqrt[evalPair[r1, r2] + evalPair[r2, r1], sqS, q0]],
                                    rem6b, $Failed
                                ];
                                If[fOpp =!= $Failed && fOpp =!= 0 && FreeQ[fOpp, Factor | ComplexInfinity | Indeterminate],
                                    (* Only run IteratedResidues6D if denominator factors cleanly (not trapped in irreducible g4)! *)
                                    If[Length[FactorList[Denominator[fOpp]]] <= 8,
                                        Module[{dw6b = If[exhaustiveDescent || (ratByDW === <||> && ! hasCase1Any), maxDW, 0]},
                                            If[AbsoluteTime[] <= tP6bEnd && inBudget[],
                                                collectRes6D[IteratedResidues6D[fOpp, {bC, aC, aD}, Min[remBudget[1.2], Max[0.2, tP6bEnd - AbsoluteTime[]]], dw6b]]
                                            ];
                                            If[AbsoluteTime[] <= tP6bEnd && inBudget[] && (exhaustive || Lookup[ratByDW, 0, {}] === {}),
                                                collectRes6D[IteratedResidues6D[fOpp, {aC, bC, aD}, Min[remBudget[1.2], Max[0.2, tP6bEnd - AbsoluteTime[]]], dw6b]]
                                            ];
                                            If[exhaustive && AbsoluteTime[] <= tP6bEnd && inBudget[],
                                                collectRes6D[IteratedResidues6D[fOpp, {aD, aC, bC}, Min[remBudget[1.2], Max[0.2, tP6bEnd - AbsoluteTime[]]], dw6b]]
                                            ];
                                        ];
                                    ];
                                ];
                                If[! hasABDen && AbsoluteTime[] <= tP6bEnd && inBudget[] && (exhaustive || Lookup[ratByDW, 0, {}] === {}),
                                    rem6b = Min[remBudget[], Max[0.2, tP6bEnd - AbsoluteTime[]]];
                                    fSame = TimeConstrained[
                                        Quiet@If[isRat6b, Factor[evalPair[r1, r1] + evalPair[r2, r2]],
                                            EvalRatModSqrt[evalPair[r1, r1] + evalPair[r2, r2], sqS, q0]],
                                        rem6b, $Failed
                                    ];
                                    If[fSame =!= $Failed && fSame =!= 0 && FreeQ[fSame, Factor | ComplexInfinity | Indeterminate],
                                        If[Length[FactorList[Denominator[fSame]]] <= 8 && AbsoluteTime[] <= tP6bEnd && inBudget[],
                                            (* Only Cauchy DeltaW=0 on fSame: squared propagators on YA=YB produce chart-dependent DeltaW>=1 artifacts *)
                                            collectRes6D[IteratedResidues6D[fSame, {bC, aC, aD}, Min[remBudget[1.2], Max[0.2, tP6bEnd - AbsoluteTime[]]], 0]];
                                            If[exhaustive && AbsoluteTime[] <= tP6bEnd && inBudget[],
                                                collectRes6D[IteratedResidues6D[fSame, {aD, aC, bC}, Min[remBudget[1.2], Max[0.2, tP6bEnd - AbsoluteTime[]]], 0]];
                                            ];
                                        ];
                                    ];
                                ];
                            ];
                        , {subAB, If[exhaustive, Subsets[commAB, {2}], Take[Subsets[commAB, {2}], UpTo[2]]]},
                          {subC, If[exhaustive, Subsets[extMap[vC], {2}], Take[Subsets[extMap[vC], {2}], UpTo[2]]]},
                          {subD, If[exhaustive, Subsets[extMap[vD], {2}], Take[Subsets[extMap[vD], {2}], UpTo[2]]]}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* PATTERN 6d: Coupled Adjacent Degree-4 Box Pair Solver (I184!)
           When two adjacent degree-4 loops (v1, v2) share an internal neighbor vC and carry no
           numerator edges, integrating v1 -> v2 yields a linear hyperplane P.Y_{v2}=0 with exact
           true 4x4 Gram determinant (including P.P on the diagonal!), reducing the 4-loop integral
           to an exact 2-variable Surface2 x Curve3 integral (boost-gauge-fixed t7 -> 1) where
           IteratedResidues6D extracts both DeltaW=0 Cauchy residues (e.g. (1-u-2v-uv+v^2)/(d*(v-1)^3)
           on I184) and DeltaW >= 1 derivative-residues! *)
        If[OptionValue["RunPattern6"] && inBudget[],
            Module[{adj = info["IntDenAdj"], d4Pure, seen6d = <||>,
                    tP6dEnd = AbsoluteTime[] + If[exhaustive, Min[3.0, timeBudget * 0.15], Min[1.5, timeBudget * 0.12]]},
                d4Pure = If[KeyExistsQ[info, "PolyNum"], {},
                    Select[loops, Length[extMap[#]] + Length[adj[#]] == 4 &&
                        FreeQ[info["IntNumEdges"], #] && Lookup[info["ExtNumMap"], #, {}] === {} &]];
                If[Length[d4Pure] >= 2,
                    Do[
                        If[AbsoluteTime[] > tP6dEnd || ! inBudget[], Break[]];
                        Module[{v1 = pr[[1]], v2 = pr[[2]], pins1, pins2, rem2, common, vD, p1, p2, q1, q2},
                            If[! MemberQ[adj[v1], v2], Continue[]];
                            pins1 = Join[extMap[v1], adj[v1]];
                            pins2 = Join[extMap[v2], adj[v2]];
                            rem2 = Complement[loops, {v1, v2}];
                            common = Intersection[pins1, pins2, rem2];
                            If[common === {}, Continue[]];
                            Do[
                                If[AbsoluteTime[] > tP6dEnd || ! inBudget[], Break[]];
                                vD = First@Complement[rem2, {vC}];
                                {p1, p2} = Complement[pins1, {v2, vC}];
                                {q1, q2} = Complement[pins2, {v1, vC}];
                                Do[
                                    If[AbsoluteTime[] > tP6dEnd || ! inBudget[], Break[]];
                                    Module[{vSurf = cfg[[1]], vCurv = cfg[[2]], sks},
                                        If[Length[extMap[vSurf]] < 2 || Length[extMap[vCurv]] < 3, Continue[]];
                                        sks = If[Length[extMap[vCurv]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vCurv]]}, {1, 2, 3, 4}];
                                        Do[
                                            If[AbsoluteTime[] > tP6dEnd || ! inBudget[], Break[]];
                                            Module[{Ycurv, jCurv, Ysurf, jSurf, yMap, getV, Pvec, vecs4, g4, pso,
                                                    cutExt, cutInt, raw0, raw1, ratio, lam6d, rem6d},
                                                Ycurv = Curve3Pin6D[sk, tR];
                                                jCurv = ProjectiveCutMeasure6D[Ycurv, Delete[ExtX6D, sk], {tR}];
                                                {Ysurf, jSurf} = Surface2Pin6D[subS, a5, b5];
                                                jSurf = ProjectiveCutMeasure6D[Ysurf, ExtX6D[[subS]], {a5, b5}];
                                                yMap = <|vSurf -> Ysurf, vCurv -> Ycurv|>;
                                                getV[ix_] := If[ix <= 4, ExtX6D[[ix]], yMap[ix]];
                                                Pvec = Dot6[getV[p1], getV[vC]] * getV[p2] - Dot6[getV[p2], getV[vC]] * getV[p1];
                                                vecs4 = {getV[q1], getV[q2], getV[vC], Pvec};
                                                rem6d = Min[remBudget[], Max[0.2, tP6dEnd - AbsoluteTime[]]];
                                                g4 = TimeConstrained[Factor[Det[Table[Dot6[vecs4[[ii]], vecs4[[jj]]], {ii, 4}, {jj, 4}]]], Min[0.8, rem6d], $Failed];
                                                If[g4 === $Failed || g4 === 0, Continue[]];
                                                pso = FastPSO[g4];
                                                If[pso[[2]] =!= 1 && ! NumericQ[pso[[2]]], Continue[]];
                                                cutExt = <|v1 -> extMap[v1], v2 -> extMap[v2],
                                                           vSurf -> subS, vCurv -> DeleteCases[{1, 2, 3, 4}, sk]|>;
                                                cutInt = Select[info["IntDenEdges"], ! FreeQ[#, v1 | v2] &];
                                                raw0 = TimeConstrained[Quiet@Factor[
                                                    EvalUncutEdges6D[info, yMap, cutExt, cutInt] * jSurf * jCurv / (pso[[1]] * Sqrt[pso[[2]]])
                                                ], Min[0.8, rem6d], $Failed];
                                                If[raw0 === $Failed || raw0 === 0 || ! FreeQ[raw0, Factor | ComplexInfinity | Indeterminate | DirectedInfinity], Continue[]];
                                                ratio = Quiet@Factor[(raw0 /. {tR -> tR / lam6d, a5 -> lam6d * a5, b5 -> lam6d * b5}) / raw0];
                                                If[ratio =!= lam6d^(-1), Continue[]];
                                                raw1 = Quiet@Factor[(tR * raw0) /. tR -> 1];
                                                If[raw1 =!= 0 && FreeQ[raw1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                   ! KeyExistsQ[seen6d, raw1] && ! KeyExistsQ[seen6d, -raw1],
                                                    seen6d[raw1] = True;
                                                    Module[{dw6d = If[exhaustiveDescent || (ratByDW === <||> && ! hasCase1Any), maxDW, 0]},
                                                        collectRes6D[IteratedResidues6D[raw1, {a5, b5}, Min[0.8, rem6d], dw6d]];
                                                        If[AbsoluteTime[] <= tP6dEnd && inBudget[],
                                                            collectRes6D[IteratedResidues6D[raw1, {b5, a5}, Min[0.8, rem6d], dw6d]];
                                                        ];
                                                    ];
                                                ];
                                            ];
                                        , {sk, sks}, {subS, Subsets[extMap[vSurf], {2}]}];
                                    ];
                                , {cfg, {{vC, vD}, {vD, vC}}}];
                            , {vC, common}];
                        ];
                    , {pr, Subsets[d4Pure, {2}]}];
                ];
            ];
        ];

        If[OptionValue["RunPattern3"] && ((! hasCase1W0 && ratByDW === <||>) || exhaustive) && inBudget[],
            (* PATTERN 3e: General Null-Line Chain C3P -> NullLine -> NullLine -> BoxRoots (I184, I293, I307, I362, I397!) *)
            Module[{orders = DedupByLoopAuts6D[Permutations[loops], auts],
                    tP3eEnd = AbsoluteTime[] + If[hasCase1Any, Min[2.5, timeBudget * 0.25], Min[6., timeBudget * 0.5]]},
                Do[
                    If[AbsoluteTime[] > tP3eEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                    Module[{v1 = ord[[1]], v2 = ord[[2]], v3 = ord[[3]], v4 = ord[[4]],
                            adj = info["IntDenAdj"], int2, int3All, int4All, int4Subs, needE2,
                            sk1s, Y1, j1, c2, c3, Y2, j2, Y3, j3, br4, cutExt, cutInt, raw, t2 = $lsT2, t3 = $lsT3},
                        If[Length[extMap[v1]] < 3, Continue[]];
                        int2 = Intersection[adj[v2], {v1}];
                        int3All = Intersection[adj[v3], {v1, v2}];
                        int4All = Intersection[adj[v4], {v1, v2, v3}];
                        needE2 = 3 - Length[int2];
                        int4Subs = Select[Reverse[Subsets[int4All]],
                            With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[v4]]] &];
                        If[Length[int2] < 1 || Length[int3All] < 1 ||
                           needE2 < 1 || needE2 > Length[extMap[v2]] ||
                           int4Subs === {}, Continue[]];
                        If[! exhaustive, int4Subs = Take[int4Subs, UpTo[2]]];
                        sk1s = If[Length[extMap[v1]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v1]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tP3eEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                            Y1 = Curve3Pin6D[sk1, tR];
                            j1 = ProjectiveCutMeasure6D[Y1, Delete[ExtX6D, sk1], {tR}];
                            Do[
                                If[AbsoluteTime[] > tP3eEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                Module[{pins2 = Join[ExtX6D[[sub2]], {Y1}]},
                                    c2 = TimeConstrained[Curve3PinGeneral6D[pins2, t2, "NullLinesOnly" -> True], 0.8, {}];
                                    If[c2 === {}, Continue[]];
                                    Do[
                                        If[AbsoluteTime[] > tP3eEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                        Y2 = b2["Y"];
                                        j2 = ProjectiveCutMeasure6D[Y2, pins2, {t2}];
                                        If[j2 === $Failed, Continue[]];
                                        Module[{y12 = <|v1 -> Y1, v2 -> Y2|>},
                                            (* Try 1-edge and 2-edge subsets of int3All so K_4 avoids mutually-null collapse! *)
                                            Do[
                                                If[AbsoluteTime[] > tP3eEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                                Module[{needE3 = 3 - Length[int3]},
                                                    If[needE3 < 1 || needE3 > Length[extMap[v3]], Continue[]];
                                                    Do[
                                                        If[AbsoluteTime[] > tP3eEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                                        Module[{pins3 = Join[ExtX6D[[sub3]], Lookup[y12, int3]]},
                                                            c3 = TimeConstrained[Curve3PinGeneral6D[pins3, t3, "NullLinesOnly" -> True], 0.8, {}];
                                                            If[c3 === {}, Continue[]];
                                                            Do[
                                                                If[AbsoluteTime[] > tP3eEnd || ! inBudget[] || (! exhaustive && Lookup[ratByDW, 0, {}] =!= {}), Break[]];
                                                                Y3 = b3["Y"];
                                                                j3 = ProjectiveCutMeasure6D[Y3, pins3, {t3}];
                                                                If[j3 === $Failed, Continue[]];
                                                                Module[{y123 = Append[y12, v3 -> Y3]},
                                                                    Do[
                                                                        If[AbsoluteTime[] > tP3eEnd || ! inBudget[], Break[]];
                                                                        Module[{needE4 = 4 - Length[int4]},
                                                                            Do[
                                                                                If[AbsoluteTime[] > tP3eEnd || ! inBudget[], Break[]];
                                                                                Module[{remE = Min[remBudget[], Max[0.2, tP3eEnd - AbsoluteTime[]]]},
                                                                                    br4 = TimeConstrained[BoxRoots6D[Join[ExtX6D[[sub4]], Lookup[y123, int4]]], remE, $Failed];
                                                                                    If[! AssociationQ[br4] || ! KeyExistsQ[br4, "Roots"], Continue[]];
                                                                                    cutExt = <|v1 -> DeleteCases[{1, 2, 3, 4}, sk1], v2 -> sub2, v3 -> sub3, v4 -> sub4|>;
                                                                                    cutInt = DeleteDuplicates@Join[
                                                                                        {Sort[{v2, v1}]},
                                                                                        Sort[{v3, #}] & /@ int3,
                                                                                        Sort[{v4, #}] & /@ int4
                                                                                    ];
                                                                                    Do[
                                                                                        If[AbsoluteTime[] > tP3eEnd || ! inBudget[], Break[]];
                                                                                        remE = Min[remBudget[], Max[0.2, tP3eEnd - AbsoluteTime[]]];
                                                                                        raw = TimeConstrained[Quiet@Factor[
                                                                                            EvalUncutEdges6D[info, Append[y123, v4 -> br4["Roots"][[r4]]], cutExt, cutInt] *
                                                                                            j1 * j2 * j3 / br4["Jac"]
                                                                                        ], remE, $Failed];
                                                                                        If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                                                            collectRes6D[IteratedResidues6D[raw, {t3, t2, tR}, remE, maxDW]];
                                                                                            If[AbsoluteTime[] <= tP3eEnd && inBudget[],
                                                                                                collectRes6D[IteratedResidues6D[raw, {t2, t3, tR}, Min[remBudget[], Max[0.2, tP3eEnd - AbsoluteTime[]]], maxDW]]
                                                                                            ];
                                                                                            If[exhaustive && AbsoluteTime[] <= tP3eEnd && inBudget[],
                                                                                                collectRes6D[IteratedResidues6D[raw, {tR, t3, t2}, Min[remBudget[], Max[0.2, tP3eEnd - AbsoluteTime[]]], maxDW]]
                                                                                            ];
                                                                                        ];
                                                                                    , {r4, 1, 2}];
                                                                                ];
                                                                            , {sub4, If[exhaustive, Subsets[extMap[v4], {needE4}], Take[Subsets[extMap[v4], {needE4}], UpTo[2]]]}];
                                                                        ];
                                                                    , {int4, int4Subs}];
                                                                ];
                                                            , {b3, c3}];
                                                        ];
                                                    , {sub3, If[exhaustive, Subsets[extMap[v3], {needE3}], Take[Subsets[extMap[v3], {needE3}], UpTo[2]]]}];
                                                ];
                                            , {int3, Subsets[int3All, {1, Min[2, Length[int3All]]}]}];
                                        ];
                                    , {b2, c2}];
                                ];
                            , {sub2, If[exhaustive, Subsets[extMap[v2], {needE2}], Take[Subsets[extMap[v2], {needE2}], UpTo[2]]]}];
                        , {sk1, sk1s}];
                    ];
                , {ord, orders}];
            ];
        ];

        (* Non-bipartite 4-loop algebraic curve detector (e.g. I4_240 I33 crossings) *)
        If[OptionValue["RunPattern4"] && ellCurves === {} && algCurves === {} && inBudget[],
            Module[{v2ext = DedupByLoopAuts6D[Select[loops, Length[extMap[#]] == 2 &], auts]},
                Do[
                    If[! inBudget[], Break[]];
                    Module[{vC = v2, Y6, J6, nbrsC = info["IntDenAdj"][v2], v8cand},
                        {Y6, J6} = Surface2Pin6D[extMap[vC], a6, 1];
                        v8cand = Select[nbrsC,
                            Length[extMap[#]] + Length[info["IntDenAdj"][#]] == 4 &&
                            Length[info["IntDenAdj"][#]] == 2 &];
                        Do[
                            Module[{v5 = First@DeleteCases[info["IntDenAdj"][v8], vC], v7, Y5, J5, p8, p7, s56, s5rem, sols, sq, q},
                                v7 = First@Complement[loops, {vC, v8, v5}];
                                Do[
                                    {Y5, J5} = Surface2Pin6D[sub5, a5, b5];
                                    p8 = FastPSO[Det[G4Mat6D[Join[ExtX6D[[extMap[v8]]], {Y5, Y6}]]]];
                                    If[p8[[2]] =!= 1 || p8[[1]] === 0, Continue[]];
                                    s56 = Factor[Dot6[Y5, Y6]];
                                    s5rem = If[Complement[extMap[v5], sub5] === {}, 0,
                                        Factor[Dot6[Y5, ExtX6D[[First@Complement[extMap[v5], sub5]]]]]];
                                    Do[
                                        If[eq2 === 0, Continue[]];
                                        sols = TimeConstrained[Quiet@Solve[{p8[[1]] == 0, eq2 == 0}, {a5, b5}], tLim, {}];
                                        If[ListQ[sols] && Length[sols] == 2,
                                            sq = DeleteDuplicates@Cases[Factor[a5 /. sols[[1]]],
                                                Power[base_ /; ! FreeQ[base, a6], Rational[1, 2]] :> base, Infinity];
                                            If[sq =!= {},
                                                q = FastPSO[sq[[1]]][[2]];
                                                Do[
                                                    p7 = FastPSO[Det[G4Mat6D[Join[ExtX6D[[sub7]], {Y6}]]]];
                                                    If[p7[[2]] === 1 && p7[[1]] =!= 0,
                                                        Do[
                                                            Module[{radAt = FastPSO[q /. rt]},
                                                                If[radAt[[2]] =!= 0 && radAt[[2]] =!= 1 && ! NumericQ[radAt[[2]]],
                                                                    AppendTo[algCurves, <|"Type" -> "Algebraic-1fold",
                                                                        "Radicand" -> radAt[[2]], "Sub5" -> sub5, "Sub7" -> sub7|>];
                                                                ];
                                                            ];
                                                        , {rt, Quiet@Solve[p7[[1]] == 0, a6]}];
                                                    ];
                                                , {sub7, Subsets[extMap[v7], {3}]}];
                                            ];
                                        ];
                                    , {eq2, {s5rem, s56}}];
                                , {sub5, Subsets[extMap[v5], {2}]}];
                            ];
                        , {v8, v8cand}];
                    ];
                , {v2, v2ext}];
            ];
        ];
    ];

    (* Adaptive higher-pole fallback (DeltaW = 3..4): retry if nothing resolved OR ExhaustiveDescent -> True *)
    If[(exhaustiveDescent || (! hasCase1Any && ratByDW === <||> && algLS === {} && ellCurves === {} && hyperCurves === {})) &&
       maxDW < 4 && (AbsoluteTime[] - t0 < timeBudget - 1),
        Module[{retryRes = LeadingSingularities6D[integrand,
                "External" -> OptionValue["External"],
                "RunPattern1" -> OptionValue["RunPattern1"],
                "RunPattern2" -> OptionValue["RunPattern2"],
                "RunPattern3" -> OptionValue["RunPattern3"],
                "RunPattern4" -> False,
                "RunPattern5" -> OptionValue["RunPattern5"],
                "RunPattern6" -> OptionValue["RunPattern6"],
                "Exhaustive6D" -> exhaustive,
                "ExhaustiveDescent" -> exhaustiveDescent,
                "MaxWeightDrop" -> 4,
                "SubstepTimeLimit" -> tLim,
                "TimeBudget" -> Max[2, timeBudget - (AbsoluteTime[] - t0)]]},
            If[AssociationQ[retryRes],
                ratByDW = Merge[
                    {ratByDW, Lookup[retryRes, "ByWeightDrop", <||>]},
                    DeleteDuplicates[Flatten[#, 1]] &
                ];
                algLS = DeleteDuplicates@Join[algLS, Lookup[retryRes, "AlgebraicLS", {}]];
                ellCurves = Join[ellCurves, Lookup[retryRes, "EllipticCurves", {}]];
                hyperCurves = DeleteDuplicates@Join[hyperCurves, Lookup[retryRes, "HyperellipticCurves", {}]];
            ];
        ];
    ];

    Module[{cleanByDW = Map[DeleteDuplicates[Factor /@ CloseUnderExtSymsZZ[#, extSyms]] &, KeySort[ratByDW]],
            closedAlg = DeleteDuplicates[CloseUnderExtSymsZZ[algLS, extSyms]],
            uniqEll = DeleteDuplicatesBy[ellCurves, #["jAtTestPt"] &]},
        <|
            "RationalLS" -> Lookup[cleanByDW, 0, {}],
            "ByWeightDrop" -> cleanByDW,
            "AlgebraicLS" -> closedAlg,
            "EllipticCurves" -> uniqEll,
            "EllipticFamilies" -> DeleteDuplicates[Lookup[#, "CurveFamily", "Unknown"] & /@ uniqEll],
            "HyperellipticCurves" -> hyperCurves,
            "AllEllipticCount" -> Length[ellCurves],
            "AlgebraicCurves" -> DeleteDuplicatesBy[algCurves, Lookup[#, "Radicand", Lookup[#, "Quadratic", #]] &],
            "Timing" -> Round[AbsoluteTime[] - t0, 0.01]
        |>
    ]
];


(* ========================================================================= *)
(*  SECTION 5: UNIFIED CutOneLoop (STANDARD + DERIV-RESIDUE + DEFERRED GRAM) *)
(* ========================================================================= *)

ClearAll[CutOneLoopExtended, CutOneLoop];

Options[CutOneLoopExtended] = {
    deBug -> False,
    "DerivativeResidues" -> True,
    "MaxWeightDrop" -> 2,
    "Degree5Gram" -> True,
    "External" -> {1, 2, 3, 4},
    "SubstepTimeLimit" -> 3
};

(* Extended one-loop cutter operating on 8-element branch:
   {cutlist, numlist, replambda, remain, deltaW, deferred, knownRules, trace} *)
CutOneLoopExtended[branch_List, var_, OptionsPattern[]] := Module[
    {cutlistIn = branch[[1]], numlistIn = branch[[2]], replambda = branch[[3]],
     remain = branch[[4]], deltaW = branch[[5]], deferred = branch[[6]],
     knownRules = branch[[7]], traceIn = branch[[8]],
     useDR = TrueQ[OptionValue["DerivativeResidues"]],
     maxDW = OptionValue["MaxWeightDrop"],
     useDeg5 = TrueQ[OptionValue["Degree5Gram"]],
     ext = OptionValue["External"],
     tLim = OptionValue["SubstepTimeLimit"],
     cutlist, select, subset, i, jacob, tem, temvar, tem1, tem2, tem22,
     tem3, den, num, sol, temsol, sys, const, j, k, l, s, tag,
     replam, result, num1, den1, temsys, temsys1, temsys2, sqrt,
     mark, temmark, temnum, checksol, checkps, ptsConnected,
     highFacs, otherLinFacs, brCP3, br4Cut, emitBranch},

    cutlist = MergeDuplicateSqrts[cutlistIn, replambda];

    lsPrint["    cut ", cutlist, " for ", Subscript[x, var],
        ". numerator: ", Style[Times @@ numlistIn, RGBColor[0.4, 0.53, 1.]]];

    ptsConnected = DeleteDuplicates[Join[
        Cases[Select[cutlist, ! FreeQ[#, var] &], HoldPattern[x[a_, var] | x[var, a_]] -> a, Infinity],
        Cases[Select[cutlist, ! FreeQ[#, \[Lambda]] &] /. replambda, HoldPattern[x[a_, var] | x[var, a_]] -> a, Infinity],
        Cases[numlistIn, HoldPattern[x[a_, var] | x[var, a_]] -> a, Infinity]
    ]];

    select = Select[cutlist, Not@FreeQ[#, var] &];
    subset = Select[Subsets[select, {1, Min[4, Length[select]]}],
        AdmissibleCutQ[#, var, replambda] &
    ];

    (* Also allow 3-subsets when one non-lambda factor has total degree >= 2 in var (e.g. P2(x7) in I3_15 Cut 1) *)
    If[useDeg5,
        Module[{Rdeg, degInVar, quadSelect, extraSub},
            degInVar[e_] := Module[{vs = VarsOfVertex[e, var]},
                If[vs === {}, 0, Exponent[e /. Thread[vs -> Rdeg * vs], Rdeg]]
            ];
            quadSelect = Select[select, FreeQ[#, \[Lambda]] && degInVar[#] >= 2 &];
            If[quadSelect =!= {},
                extraSub = Select[Subsets[select, {3}],
                    IntersectingQ[#, quadSelect] && Length[VarsOfVertex[Join[#, (# /. replambda)], var]] >= 4 &
                ];
                subset = DeleteDuplicates[Join[subset, extraSub]];
            ];
        ];
    ];

    lsPrint["    totally ", Length[subset], " cases:"];

    (* Helper to emit a newly cut branch, running deferred Gram7 resolution if var remained *)
    emitBranch[dL_List, nL_List, rL_List, csol_List, newTrace_String] := Module[
        {prunedRep, newDef, newRules, st, resolved},
        prunedRep = Select[rL, ! FreeQ[{dL, nL}, #[[1]]] &];
        If[! FreeQ[{dL, nL, Values[prunedRep]}, HoldPattern[x[_, var]] | HoldPattern[x[var, _]]],
            If[! useDeg5,
                $LSHadUnsolvedDeg5 = True;
                lsPrint[Style["        the loop momentum has not been totally solved: ", Red],
                    Subscript[x, var], " sol: ", csol];
                Return[Null];
            ];
            newDef = DeleteDuplicates[Append[deferred, var]];
            newRules = ComposeCutRules[knownRules, csol];
            st = {dL, nL, prunedRep, Complement[remain, {var}], deltaW, newDef, newRules, newTrace};
            resolved = ResolveDeferredGram[st, ext, tLim];
            Scan[Sow, resolved];
        ,
            newRules = ComposeCutRules[knownRules, csol];
            st = {dL, nL, prunedRep, Complement[remain, {var}], deltaW, deferred, newRules, newTrace};
            If[deferred =!= {} && useDeg5,
                resolved = ResolveDeferredGram[st, ext, tLim];
                Scan[Sow, resolved],
                lsPrint[Style["        the remaining expression is ", Blue],
                    TableForm[{Times @@ dL, Times @@ nL}]];
                Sow[st]
            ];
        ];
    ];

    result = Reap[
        Do[
            lsPrint[Style["        case ", Orange, 15], i, ": ", subset[[i]]];
            tem1 = DeleteCases[subset[[i]], _?(! FreeQ[#, \[Lambda]] &)];
            tem2 = Select[subset[[i]], ! FreeQ[#, \[Lambda]] &] /. replambda;
            tem3 = (Cases[{#}, HoldPattern[V2[x[_, var]]] | HoldPattern[V2[x[var, _]]], Infinity] // DeleteDuplicates) & /@ Join[tem1, tem2];
            temvar = Flatten[tem3] // DeleteDuplicates;
            If[Length[temvar] < 4,
                lsPrint["        variable not enough. temvar: ", temvar];
                Continue[]];

            (* Split linear vs degree >= 2 polynomial factors in tem1 *)
            Module[{repR, Rdeg, degs, linTem1, quadTem1},
                repR = Thread@Rule[temvar, Rdeg*temvar];
                degs = Exponent[#, Rdeg] & /@ (tem1 /. repR);
                linTem1 = Pick[tem1, degs, _?(# <= 1 &)];
                quadTem1 = Pick[tem1, degs, _?(# >= 2 &)];

                sys = linTem1;
                If[OptionValue[deBug], lsPrint["temvar: ", temvar]; lsPrint["initial sys: ", sys]];
                sol = If[sys === {}, {}, Quiet[Solve[Thread@Equal[sys, 0], temvar]]];
                If[sol === {} && sys =!= {}, Continue[]];
                sol = If[sol === {}, {}, sol[[1]]];

                const = {};
                checksol = {};

                If[quadTem1 =!= {},
                    Module[{qSub = Factor /@ (quadTem1 /. sol), qFacs, varQ, constQ},
                        If[MemberQ[qSub, 0], Continue[]];
                        qFacs = Flatten[FactorToList /@ qSub];
                        varQ = Select[qFacs, IntersectingQ[VarsOfVertex[#, var], temvar] &];
                        constQ = Complement[qFacs, varQ];
                        const = Join[const, constQ];
                        If[AnyTrue[varQ, MatchQ[#, Power[_, _?(# > 1 &)]] &] && checksol === {},
                            checksol = sol
                        ];
                        sys = Join[sys, varQ];
                        sol = Quiet[Solve[Thread@Equal[sys, 0], temvar]];
                        If[sol === {} || Head[sol] === Solve, Continue[]];
                        sol = If[Length[sol] > 1, (SortBy[sol, LeafCount])[[1]], sol[[1]]];
                    ]
                ];
            ];

            k = 1;
            While[Length[sol] < 4 && k < 5 && tem2 =!= {},
                tem22 = PerfectSquareOut /@ (tem2 /. sol);
                If[MemberQ[tem22, {1, 0}],
                    lsPrint[Style["        square root is 0", Magenta],
                        " need less cut for the polynomial under square root: ", Short[tem2, 20]];
                    s = 1;
                    While[MemberQ[tem22, {1, 0}] && s < Length[sol],
                        tem22 = PerfectSquareOut /@ (tem2 /. Drop[sol, -s]);
                        checksol = Drop[sol, -s];
                        s = s + 1;
                    ];
                    If[MemberQ[tem22, {1, 0}],
                        lsPrint[Style["        something is wrong! this square root is 0 from the beginning: ", Red],
                            Complement[subset[[i]], tem1]];
                        Break[]];
                ];
                tem2 = ReOrganize[tem22];
                checkps = Select[tem2[[1]], IntersectingQ[VarsOfVertex[#, var], temvar] &];
                If[Not@FreeQ[Times @@ checkps // Factor, Power[_, _?(# > 1 &)], {0, 1}] && checksol === {},
                    lsPrint["        double pole find!", " checkps: ", checkps, " sol: ", sol];
                    checksol = sol;
                ];
                const = Join[const, Select[tem2[[1]], Not@IntersectingQ[VarsOfVertex[#, var], temvar] &]];
                If[Complement[tem2[[1]], const] === {}, tem2 = tem2[[2]]; Break[]];
                sys = Join[sys, checkps];
                sol = Quiet[Solve[Thread@Equal[sys, 0], temvar]];
                If[sol === {} || Head[sol] === Solve,
                    lsPrint[Style["        no solution! check the system: ", Red], sys, " temvar: ", temvar];
                    Break[],
                    sol = If[Length[sol] > 1,
                        lsPrint["        multiple solutions exist! pick up the simpler one: ", (SortBy[sol, LeafCount])[[1]]];
                        (SortBy[sol, LeafCount])[[1]],
                        sol[[1]]]
                ];
                tem2 = DeleteCases[tem2[[2]], _?NumericQ];
                k = k + 1;
            ];

            If[Length[sol] < 4 && tem2 =!= {},
                $LSHadUnresolvedMultiLoop = True;
                lsPrint[Style["        the condition is not enough for ", Red], Subscript[x, var], ". sys : ", sys];
                lsPrint[Style["        original square root is: ", Cyan],
                    Complement[subset[[i]], tem1] /. replambda /. sol // Factor];
                lsPrint[Style["        the remaining square root is: ", Cyan], tem2];
                lsPrint[Style["        you may need to consider cutting two loops in the same time or this is a elliptic cut!", Cyan],
                    " cut list: ", cutlist];
                Continue[]
            ];

            replam = replambda;
            sys = Join[sys, const];
            If[OptionValue[deBug], lsPrint["sys: ", sys]];
            If[tem2 =!= {},
                If[Not@FreeQ[tem2, HoldPattern[x[_, var]]] || Not@FreeQ[tem2, HoldPattern[x[var, _]]],
                    lsPrint[Style["        this case need to be solved by hand!", Red], " sys: ", sys, " square root: ", tem2];
                    Continue[]
                ];
                lsPrint[Style["        additional square roots present: ", RGBColor[0.52, 0.54, 1.]], Sqrt[ShowV2[tem2]]];
                tag = ({Cases[#, HoldPattern[x[a_, b_]] -> {a, b}, Infinity] // Flatten // DeleteDuplicates,
                        Hash[#, "Expression"]}) & /@ tem2;
                replam = Join[replam, Thread@Rule[Subscript[\[Lambda], #] & /@ tag, tem2]];
                sys = Join[sys, Subscript[\[Lambda], #] & /@ tag];
            ];

            num = Times @@ numlistIn;
            If[checksol =!= {},
                Module[{numChk = Factor[num /. checksol]},
                    If[numChk === 0 && ((Times @@ Complement[select, subset[[i]]] /. checksol) =!= 0),
                        lsPrint[Style["        this cut is 0. check it: ", Magenta],
                            "sys: ", sys, " select: ", select, "numerator: ", Times @@ numlistIn];
                        Continue[]
                    ];
                    If[numChk =!= 0,
                        lsPrint["        numerator simplified from ", Times @@ numlistIn, " to ", numChk];
                        num = numChk];
                ]
            ];

            den = Times @@ Select[FactorToList[Times @@ sys], MatchQ[#, Power[_, _?(# > 1 &)]] &];
            If[den =!= 1,
                lsPrint["        higher power pole encountered, it should be cancelled by numerator: ", den]];
            tem = Cancel[num / den];
            num = Numerator[tem];
            den = Factor[(Times @@ sys) * Denominator[tem] / den];
            If[NumericQ[den] || den === 0,
                lsPrint[Style["        the numerator cancels most of the denominator. cut condition is not enough: ", Red], tem];
                Continue[]];
            sys = FactorToList[den];

            temsys = sys // Flatten // StripNumeric //
                GatherBy[#, FreeQ[#, HoldPattern[x[_, var]] | HoldPattern[x[var, _]]] &] & //
                SortBy[#, FreeQ[#, HoldPattern[x[_, var]] | HoldPattern[x[var, _]]] &] &;
            If[OptionValue[deBug], lsPrint["temsys: ", temsys]];
            If[temsys === {} || FreeQ[temsys[[1]], var], Continue[]];

            (* MECHANISM (A): Uncancelled higher power Power[P(var), m] (m >= 2)
               Replaces destructive Throw[{}] with Derivative-Residue extraction + Continue[]! *)
            highFacs = Select[temsys[[1]], MatchQ[#, Power[_, _?(# >= 2 &)]] &];
            If[highFacs =!= {},
                lsPrint[" higher pole not cancelled: ", temsys[[1]]];
                If[useDR && deltaW < maxDW,
                    otherLinFacs = Complement[temsys[[1]], highFacs];
                    Which[
                        Length[ptsConnected] == 4 && Length[highFacs] == 1 && Length[otherLinFacs] == 2,
                            Module[{Pbase = highFacs[[1, 1]], g1 = otherLinFacs[[1]], g2 = otherLinFacs[[2]], fullDenForCP3},
                                fullDenForCP3 = Join[Complement[cutlist, subset[[i]]], temsys[[1]], Flatten[Drop[temsys, 1]]];
                                brCP3 = DerivResCP3[g1, g2, Pbase, var, ptsConnected, fullDenForCP3, num,
                                    replam, remain, deltaW, deferred, knownRules,
                                    traceIn <> "|x" <> ToString[var] <> ":MechA", maxDW];
                                Scan[Sow, brCP3];
                            ],
                        Length[highFacs] == 1 && Length[otherLinFacs] == 3,
                            Module[{Pbase = highFacs[[1, 1]], pMult = highFacs[[1, 2]],
                                    sys4 = Append[otherLinFacs, highFacs[[1, 1]]],
                                    remDen4 = Join[Complement[cutlist, subset[[i]]], Flatten[Drop[temsys, 1]]]},
                                br4Cut = DerivRes4Cut[sys4, 4, pMult, var, remDen4, num,
                                    replam, remain, deltaW, deferred, knownRules,
                                    traceIn <> "|x" <> ToString[var] <> ":MechA4", maxDW];
                                Scan[Sow, br4Cut];
                            ],
                        Length[highFacs] == 1 && Length[otherLinFacs] == 2,
                            Module[{Pbase = highFacs[[1, 1]], pMult = highFacs[[1, 2]],
                                    remPool = Select[Complement[cutlist, subset[[i]]], ! FreeQ[#, var] && FreeQ[#, \[Lambda]] &]},
                                Do[
                                    Module[{sys4 = Join[otherLinFacs, {remPool[[r]], Pbase}],
                                            remDen4 = Join[DeleteCases[Complement[cutlist, subset[[i]]], remPool[[r]], 1, 1],
                                                           Flatten[Drop[temsys, 1]]]},
                                        br4Cut = DerivRes4Cut[sys4, 4, pMult, var, remDen4, num,
                                            replam, remain, deltaW, deferred, knownRules,
                                            traceIn <> "|x" <> ToString[var] <> ":MechAPull", maxDW];
                                        Scan[Sow, br4Cut];
                                    ],
                                    {r, Length[remPool]}
                                ];
                            ],
                        True, Null
                    ];
                ];
                Continue[];
            ];

            If[Length[temsys[[1]]] < 4,
                Module[{repR, Rdeg, pows},
                    repR = Thread@Rule[temvar, Rdeg*temvar];
                    pows = Exponent[#, Rdeg] & /@ (temsys[[1]] /. repR);
                    If[Max[pows] < 2, Continue[]];
                ];
                tem = ResolveCondition[temsys[[1]], var, "num" -> num,
                    "remDen" -> (Join[Complement[cutlist, subset[[i]]], Flatten[Drop[temsys, 1]]] /. replam)];
                temsys[[1]] = tem[[1]];
                temsys1 = Subsets[tem[[1]], {4}];
                temsys2 = Join[Flatten[Drop[temsys, 1]], tem[[2]]];
                replam = Join[replam, tem[[3]]];
                num = num * tem[[4]];
                lsPrint[Style["        the cut condition has been resolved!", Magenta], " sys: ", tem],
                temsys1 = Subsets[temsys[[1]], {4}];
                temsys2 = Flatten[Drop[temsys, 1]];
            ];
            lsPrint["        the condition of cuts can be further split into: ", ShowV2[temsys1]];
            lsPrint["        the constant term is ", Times @@ temsys2];

            temnum = num;
            Do[
                sys = temsys1[[l]];
                sol = Quiet[Solve[Thread@Equal[sys, 0], temvar]];
                If[sol === {} || Head[sol] === Solve, Continue[]];
                sol = sol[[1]];

                jacob = Jacob[sys, var, "outputlevel" -> If[$LSQuiet, 0, 2]];

                (* MECHANISM (C): Vanishing Jacobian Det[jac] === 0 on sol *)
                If[jacob === $Failed || jacob[[2, 2]] === 0,
                    lsPrint["        higher pole not cancelled (vanishing Jacobian)!"];
                    If[useDR && deltaW < maxDW,
                        If[Length[ptsConnected] == 4,
                            Module[{ySyms = {$lsY1, $lsY2, $lsY3, $lsY4}, toY, sysY, pairs},
                                toY = Thread[Table[V2[x[ptsConnected[[m]], var]], {m, 4}] -> ySyms];
                                sysY = Factor /@ (sys /. toY);
                                pairs = Subsets[Range[4], {2}];
                                Do[
                                    Module[{pIdx = pairs[[pi]], oIdx, g1 = sys[[pairs[[pi, 1]]]], g2 = sys[[pairs[[pi, 2]]]],
                                            mat, sol2 = None, o1, o2, fullDenC},
                                        oIdx = Complement[Range[4], pIdx];
                                        Do[
                                            mat = Outer[D, {sysY[[pIdx[[1]]]], sysY[[pIdx[[2]]]]}, Subsets[ySyms, {2}][[si]]];
                                            If[Factor[Det[mat]] =!= 0,
                                                sol2 = Solve[{sysY[[pIdx[[1]]]] == 0, sysY[[pIdx[[2]]]] == 0}, Subsets[ySyms, {2}][[si]]][[1]];
                                                Break[];
                                            ],
                                            {si, 6}
                                        ];
                                        If[sol2 === None, Continue[]];
                                        o1 = Factor[sysY[[oIdx[[1]]]] /. sol2];
                                        o2 = Factor[sysY[[oIdx[[2]]]] /. sol2];
                                        If[o1 =!= 0 && o2 =!= 0 && FreeQ[Factor[o1 / o2], Alternatives @@ ySyms],
                                            fullDenC = Join[Complement[cutlist, subset[[i]]], temsys[[1]], temsys2];
                                            brCP3 = DerivResCP3[g1, g2, sys[[oIdx[[1]]]], var, ptsConnected, fullDenC, temnum,
                                                replam, remain, deltaW, deferred, knownRules,
                                                traceIn <> "|x" <> ToString[var] <> ":MechC", maxDW];
                                            If[brCP3 =!= {}, Scan[Sow, brCP3]; Break[]];
                                        ];
                                    ],
                                    {pi, Length[pairs]}
                                ];
                            ];
                        ,
                            Module[{remDenC = Join[Complement[cutlist, subset[[i]]], temsys2, Complement[temsys[[1]], sys]]},
                                Do[
                                    br4Cut = DerivRes4Cut[sys, di, 1, var, remDenC, temnum,
                                        replam, remain, deltaW, deferred, knownRules,
                                        traceIn <> "|x" <> ToString[var] <> ":MechC4", maxDW];
                                    If[br4Cut =!= {}, Scan[Sow, br4Cut]; Break[]],
                                    {di, 4}
                                ];
                            ];
                        ];
                    ];
                    Continue[];
                ];

                replam = Join[replam, {Rule[jacob[[1]], jacob[[2, 2]]]}];
                den = Join[
                    Complement[cutlist, subset[[i]]],
                    {jacob[[1]], jacob[[2, 1]]},
                    temsys2,
                    Complement[temsys[[1]], sys]
                ];
                num = temnum;
                If[OptionValue[deBug], lsPrint["den: ", den]; lsPrint["num: ", num]];

                tem1 = DeleteCases[den, _?(! FreeQ[#, \[Lambda]] &)];
                tem2 = Cases[den, _?(! FreeQ[#, \[Lambda]] &)];
                tem1 = Join[tem1, DeleteCases[tem2, _?(! FreeQ[#, var] &)]];
                sqrt = Cases[tem2, _?(! FreeQ[#, var] &)] /. replam;
                tem2 = PerfectSquareOut /@ (sqrt /. sol);

                If[MemberQ[tem2, {1, 0}],
                    mark = 0;
                    lsPrint[Style["        square root is 0", Magenta],
                        " be careful of the expression under square root: ", sqrt],
                    mark = 1;
                    If[Not@FreeQ[tem2[[All, 2]], HoldPattern[x[_, var]] | HoldPattern[x[var, _]]],
                        lsPrint[Style["        the loop momentum has not been totally solved: ", Red],
                            Subscript[x, var], " sol: ", sol, " remaining expression under square root: ", tem2];
                        Continue[]
                    ];
                    tem1 = Join[tem1, tem2[[All, 1]]];
                    tem3 = DeleteCases[tem2[[All, 2]], _?NumericQ];
                    If[tem3 =!= {},
                        tag = ({Cases[#, HoldPattern[x[a_, b_]] -> {a, b}, Infinity] // Flatten // DeleteDuplicates,
                                Hash[#, "Expression"]}) & /@ tem3;
                        replam = Join[replam, Thread@Rule[Subscript[\[Lambda], #] & /@ tag, tem3]];
                        tem1 = Join[tem1, Subscript[\[Lambda], #] & /@ tag];
                    ];
                ];
                den = Times @@ tem1;
                tem = Factor[{num, den * mark} /. sol];

                If[tem === {0, 0},
                    lsPrint[Style["        indeterminant encountered! the solving order is important: ", Pink]];
                    tem1 = Subsets[sys, {3}];
                    Do[
                        temsol = Quiet[Solve[Thread@Equal[tem1[[j]], 0], temvar]];
                        If[temsol === {} || Head[temsol] === Solve, Continue[]];
                        temsol = temsol[[1]];
                        If[mark === 0,
                            tem2 = PerfectSquareOut /@ (sqrt /. temsol);
                            If[MemberQ[tem2, {1, 0}],
                                temmark = 0,
                                temmark = Times @@ (tem2[[All, 1]]);
                                tem3 = DeleteCases[tem2[[All, 2]], _?NumericQ];
                                If[tem3 =!= {},
                                    tag = ({Cases[#, HoldPattern[x[a_, b_]] -> {a, b}, Infinity] // Flatten // DeleteDuplicates,
                                            Hash[#, "Expression"]}) & /@ tem3;
                                    replam = Join[replam, Thread@Rule[Subscript[\[Lambda], #] & /@ tag, tem3]];
                                    temmark = temmark * (Times @@ (Subscript[\[Lambda], #] & /@ tag))
                                ];
                            ],
                            temmark = 1
                        ];
                        tem = Factor[{num, den * temmark} /. temsol];
                        If[tem === {0, 0}, Continue[]];
                        If[MatchQ[tem, {_, 0}],
                            If[useDR && deltaW < maxDW,
                                Module[{missIdx = FirstPosition[sys, First[Complement[sys, tem1[[j]]]]][[1]],
                                        remDenB = Join[Complement[cutlist, subset[[i]]], temsys2, Complement[temsys[[1]], sys]]},
                                    br4Cut = DerivRes4Cut[sys, missIdx, 1, var, remDenB, temnum,
                                        replam, remain, deltaW, deferred, knownRules,
                                        traceIn <> "|x" <> ToString[var] <> ":MechB00", maxDW];
                                    Scan[Sow, br4Cut];
                                ];
                            ];
                            Continue[]
                        ];
                        lsPrint[Style["            one solving order identified: ", Pink], temsol];
                        tem = Factor[tem[[1]] / tem[[2]]];
                        If[tem === 0 || ((Numerator[tem] /. sol) === 0 && (Denominator[tem] /. sol) =!= 0),
                            lsPrint["        this cut is 0."];
                            Continue[]
                        ];
                        num1 = FactorToList[Numerator[tem]];
                        den1 = FactorToList[Denominator[tem]];
                        emitBranch[den1, num1, replam, sol, traceIn <> "|x" <> ToString[var]],
                        {j, Length[tem1]}
                    ];
                    Continue[];
                ];

                (* MECHANISM (B): remaining den/sqrt vanishes on sol while num != 0 *)
                If[tem[[2]] === 0,
                    lsPrint["        higher pole not canceled!"];
                    If[useDR && deltaW < maxDW,
                        Module[{remDenB = Join[Complement[cutlist, subset[[i]]], temsys2, Complement[temsys[[1]], sys]]},
                            Do[
                                br4Cut = DerivRes4Cut[sys, di, 1, var, remDenB, temnum,
                                    replam, remain, deltaW, deferred, knownRules,
                                    traceIn <> "|x" <> ToString[var] <> ":MechB", maxDW];
                                If[br4Cut =!= {}, Scan[Sow, br4Cut]],
                                {di, 4}
                            ];
                        ];
                    ];
                    Continue[];
                ];

                tem = Factor[tem[[1]] / tem[[2]]];
                If[tem === 0, lsPrint["        this cut is 0."]; Continue[]];
                num1 = FactorToList[Numerator[tem]];
                den1 = FactorToList[Denominator[tem]];
                emitBranch[den1, num1, replam, sol, traceIn <> "|x" <> ToString[var]],
                {l, Length[temsys1]}
            ],
            {i, Length[subset]}
        ];
    ][[2]];

    result = If[result =!= {}, result[[1]], {}];

    (* 4D Conformal Pinch Double-Pole Reduction:
       When cutlist contains an explicit double pole V2[x[var, p]]^2 and Length[select] <= 4
       (e.g. Motif A 2-loop reduced integrals I54, I159, I289), take the conformal spherical
       pinch residue x_var -> x_p (DeltaW -> DeltaW + 1). *)
    If[useDR && deltaW < maxDW && Length[select] <= 4,
        Module[{dpFacs},
            dpFacs = Select[select,
                MatchQ[#, Power[HoldPattern[V2[x[a_, b_]]], 2] /; (a === var || b === var)] &
            ];
            Do[
                Module[{base = dp[[1]], pPt, remD, subRule, nSub, dSub, canc, nNew, dNew, repNew},
                    pPt = If[base[[1, 1]] === var, base[[1, 2]], base[[1, 1]]];
                    remD = DeleteCases[cutlist, dp, 1, 1];
                    subRule = {HoldPattern[x[var, q_]] :> x[pPt, q], HoldPattern[x[q_, var]] :> x[q, pPt]};
                    dSub = Factor[(Times @@ remD) /. subRule];
                    nSub = Factor[(Times @@ numlistIn) /. subRule];
                    repNew = Select[(#[[1]] -> Factor[#[[2]] /. subRule]) & /@ replambda,
                        ! FreeQ[{dSub, nSub}, #[[1]]] &];
                    If[dSub =!= 0 && nSub =!= 0 && FreeQ[{dSub, nSub, Values[repNew]}, var] &&
                       FreeQ[{dSub, nSub}, ComplexInfinity | Indeterminate],
                        canc = Cancel[nSub / dSub];
                        nNew = FactorToList[Numerator[canc]];
                        dNew = FactorToList[Denominator[canc]];
                        lsPrint["        4D conformal pinch double-pole residue x_", var, " -> x_", pPt,
                            " (DeltaW -> ", deltaW + 1, ")"];
                        AppendTo[result, {dNew, nNew, repNew, Complement[remain, {var}], deltaW + 1, deferred,
                            knownRules, traceIn <> "|x" <> ToString[var] <> ":Pinch(" <> ToString[pPt] <> ")"}];
                    ];
                ];
            , {dp, dpFacs}];
        ];
    ];

    result
];

(* Backwards-compatible 5-argument CutOneLoop wrapper *)
Options[CutOneLoop] = {deBug -> True, "DerivativeResidues" -> False, "Degree5Gram" -> False};
CutOneLoop[cutlist_, numlist_, var_, replambda_, remain_, OptionsPattern[]] := Module[{out},
    out = CutOneLoopExtended[
        {cutlist, numlist, replambda, remain, 0, {}, {}, "CutOneLoop"}, var,
        deBug -> OptionValue[deBug],
        "DerivativeResidues" -> OptionValue["DerivativeResidues"],
        "Degree5Gram" -> OptionValue["Degree5Gram"]
    ];
    (* Return classic 4-tuples {den, num, replam, remain} *)
    Take[#, 4] & /@ Select[out, #[[5]] == 0 && #[[6]] === {} &]
];


(* ========================================================================= *)
(*  SECTION 6: UNIFIED DRIVER (LSComputeCore, LeadingSingularities, Assist)  *)
(* ========================================================================= *)

ClearAll[
    RunBranchesLoop, FinalizeBranchRecord, LSComputeCore,
    LeadingSingularities, LeadingSingularitiesExtended
];

(* Run a list of 8-element branches to completion with bounded wall-clock budget *)
RunBranchesLoop[initBranches_List, optOrder_, opts_List] := Module[
    {active = initBranches, done = {}, unfinished = {}, next, step = 1,
     dedup = TrueQ["DeduplicateBranches" /. opts],
     useDeg5 = TrueQ["Degree5Gram" /. opts],
     ext = "External" /. opts,
     tLim = "SubstepTimeLimit" /. opts,
     loopLim = Replace["LoopTimeLimit", Append[opts, "LoopTimeLimit" -> 6]],
     orderOverride = "OrderOverride" /. opts,
     tStart = AbsoluteTime[], timedOut = False,
     br, temcut, temnum, temrep, rem, dW, def, kr, tr,
     counts, pos, chosenLoop, res},

    While[active =!= {} && step <= 8,
        If[AbsoluteTime[] - tStart > loopLim,
            timedOut = True;
            unfinished = Join[unfinished, active];
            Break[];
        ];
        If[dedup, active = DeduplicateBranchList[active]];
        lsPrint["    remaining loops: ",
            DeleteDuplicates[Flatten[active[[All, 4]]]],
            " length of remaining term: ", Length[active]];
        lsPrint[Style["Step ", 18], step + 1, " : cut the ",
            Switch[step + 1, 2, "2nd", 3, "3rd", _, ToString[step + 1] <> "-th"],
            " loop variable. "];
        next = {};
        Do[
            If[AbsoluteTime[] - tStart > loopLim,
                timedOut = True;
                unfinished = Join[unfinished, active[[l ;; All]]];
                Break[];
            ];
            br = active[[l]];
            {temcut, temnum, temrep, rem, dW, def, kr, tr} = br;
            If[rem === {},
                If[def === {},
                    AppendTo[done, br],
                    If[useDeg5,
                        Module[{fin = ResolveDeferredGram[br, ext, tLim]},
                            Do[
                                If[f[[6]] === {}, AppendTo[done, f], AppendTo[unfinished, f]],
                                {f, fin}
                            ];
                        ],
                        AppendTo[unfinished, br]
                    ]
                ];
                Continue[]
            ];
            temcut = MergeDuplicateSqrts[temcut, temrep];
            lsPrint[Style["the ", Orange, 15],
                Switch[l, 1, "1st", 2, "2nd", 3, "3rd", _, ToString[l] <> "-th"], " cut:"];
            counts = SortBy[
                Table[{Count[FreeQ[#, rem[[i]]] & /@ temcut, False], rem[[i]]}, {i, Length[rem]}],
                First
            ];
            If[Max[counts[[All, 1]]] < 4,
                lsPrint[Style["    the cut condition may be not enough!", Magenta], " cutlist: ", Take[br, 4]]];
            chosenLoop = Which[
                ListQ[orderOverride] && step <= Length[orderOverride] && MemberQ[rem, orderOverride[[step]]],
                    orderOverride[[step]],
                (pos = FirstPosition[counts[[All, 1]], 4]) =!= Missing["NotFound"],
                    counts[[pos[[1]], 2]],
                True,
                    ResolveOrder[temcut, temnum, rem, "order" -> optOrder][[1]]
            ];
            res = TimeConstrained[
                CutOneLoopExtended[
                    {temcut, temnum, temrep, rem, dW, def, kr, tr}, chosenLoop,
                    deBug -> (deBug /. opts),
                    "DerivativeResidues" -> ("DerivativeResidues" /. opts),
                    "MaxWeightDrop" -> ("MaxWeightDrop" /. opts),
                    "Degree5Gram" -> useDeg5,
                    "External" -> ext,
                    "SubstepTimeLimit" -> tLim
                ],
                Max[1.5, Min[tLim * 2, loopLim - (AbsoluteTime[] - tStart) + 0.5]],
                $TimedOut
            ];
            If[res === $TimedOut || ! ListQ[res],
                timedOut = True;
                AppendTo[unfinished, br];
                Continue[];
            ];
            If[res === {},
                lsPrint[Style["    no cut detected for loop ", Red], Subscript[x, chosenLoop]];
                AppendTo[unfinished, br];
            ];
            next = Join[next, res],
            {l, Length[active]}
        ];
        (* End-of-step dead-end rescue: ONLY when the entire step produced 0 surviving
           branches and 0 finished branches (avoids wasting 3-6s on dead branches when
           other branches at this step already succeeded! Fixes I10, I11, I79, I92,
           I107, I224, I321, I333 with 0ms overhead on I55, I73, I99, I121, I148, I301). *)
        If[next === {} && done === {} && ! timedOut && ! ListQ[orderOverride] &&
           (AbsoluteTime[] - tStart < loopLim),
            Do[
                If[AbsoluteTime[] - tStart >= loopLim, Break[]];
                br = active[[l]];
                {temcut, temnum, temrep, rem, dW, def, kr, tr} = br;
                If[Length[rem] <= 1, Continue[]];
                temcut = MergeDuplicateSqrts[temcut, temrep];
                counts = SortBy[
                    Table[{Count[FreeQ[#, rem[[i]]] & /@ temcut, False], rem[[i]]}, {i, Length[rem]}],
                    First
                ];
                chosenLoop = If[(pos = FirstPosition[counts[[All, 1]], 4]) =!= Missing["NotFound"],
                    counts[[pos[[1]], 2]],
                    ResolveOrder[temcut, temnum, rem, "order" -> optOrder][[1]]
                ];
                Module[{altLoops = Complement[counts[[All, 2]], {chosenLoop}], altRes},
                    Do[
                        If[AbsoluteTime[] - tStart >= loopLim, Break[]];
                        altRes = TimeConstrained[
                            CutOneLoopExtended[
                                {temcut, temnum, temrep, rem, dW, def, kr, tr}, altL,
                                deBug -> (deBug /. opts),
                                "DerivativeResidues" -> ("DerivativeResidues" /. opts),
                                "MaxWeightDrop" -> ("MaxWeightDrop" /. opts),
                                "Degree5Gram" -> useDeg5,
                                "External" -> ext,
                                "SubstepTimeLimit" -> tLim
                            ],
                            Max[0.8, Min[tLim * 1.5, loopLim - (AbsoluteTime[] - tStart) + 0.2]],
                            $TimedOut
                        ];
                        If[ListQ[altRes] && altRes =!= {},
                            next = Join[next, altRes];
                            Break[];
                        ];
                    , {altL, altLoops}];
                ];
            , {l, Length[active]}];
        ];
        If[timedOut, Break[]];
        lsPrint["    number of cut got: ", Length[next]];
        active = next;
        step++;
    ];
    done = Join[done, Select[active, #[[4]] === {} && #[[6]] === {} &]];
    If[dedup, done = DeduplicateBranchList[done]];
    <|"Finished" -> done, "Unfinished" -> unfinished, "TimedOut" -> timedOut|>
];

(* Finalize an 8-element branch into raw V2-format LS + normalized (u, v, d) prefactor *)
FinalizeBranchRecord[br_List] := Module[
    {denL = br[[1]], numL = br[[2]], rep = br[[3]], dW = br[[5]], tr = br[[8]],
     temnum, temrep, temcut, rawV2, uvd, norm, d2pol},
    d2pol = 1 - 2*u + u^2 - 2*v - 2*u*v + v^2;
    temnum = (Times @@ numL) /. LSUVRules;
    temrep = Thread@Rule[
        Keys[rep],
        (#[[1]] * Sqrt[#[[2]]]) & /@ (PerfectSquareOut /@ (Values[rep] /. LSUVRules))
    ];
    temcut = ((Times @@ denL) /. temrep) /. LSUVRules;
    If[Factor[temcut] === 0,
        lsPrint["    higher poles not canceled through Jacobian factor! ", Take[br, 4]];
        Return[Nothing]
    ];
    rawV2 = Factor[temnum / temcut];
    If[rawV2 === 0 || ! FreeQ[rawV2, ComplexInfinity | Indeterminate | DirectedInfinity],
        Return[Nothing]
    ];
    uvd = ToUVD[rawV2];
    If[uvd === 0 || ! FreeQ[uvd, V2], Return[Nothing]];
    (* Ensure rawV2 has no V2 trapped inside Sqrt (100% compatible with summary_3L/4L) *)
    If[! FreeQ[Factor[rawV2 * V2[x[1, 3]] * V2[x[2, 4]]], V2],
        rawV2 = Factor[(uvd /. {Power[d, k_Integer] :> Power[d2pol, k/2], d -> Sqrt[d2pol]}) /
                       (V2[x[1, 3]] * V2[x[2, 4]])];
    ];
    norm = NormalizePrefactorSign[uvd];
    <|"RawV2" -> rawV2, "Prefactor" -> norm, "UVD" -> uvd, "DeltaW" -> dW,
      "RepLambda" -> rep, "Trace" -> tr|>
];

Options[LeadingSingularities] = {
    deBug -> False,
    "outputlevel" -> 2,
    "external" -> {1, 2, 3, 4},
    "order" -> 0,
    "DerivativeResidues" -> True,
    "IncludeMotifs" -> True,
    "MaxWeightDrop" -> 2,
    "Degree5Gram" -> True,
    "Degree5Mode" -> Automatic,
    "DeduplicateBranches" -> True,
    "TryAllOrders" -> Automatic,
    "ReturnByWeightDrop" -> False,
    "TimeLimit" -> Automatic,
    "SubstepTimeLimit" -> 2,
    "Case1TimeLimit" -> 6,
    "TimeBudget6D" -> 12,
    "AlwaysRun6D" -> False,
    "Exhaustive6D" -> False,
    "ExhaustiveDescent" -> False,
    "Complete" -> False,
    "Quiet" -> False
};

(* A bootstrap proposal is not a cut. Keep all residue fields and traces intact.
   This separate, empirical rule concerns four-point, four-loop rational sectors.
   Its depth is independent of MaxWeightDrop, which limits the residue search.
   Drop 3 additions are intended only for a period lift, not a bare ansatz. *)
ClearAll[LSBootstrapContainsQ, LSBootstrapPrediction];
LSBootstrapContainsQ[fs_List, target_] := Module[
    {rat, polys, common, coeff, mon, mat},
    rat = DeleteDuplicates@Select[fs, FreeQ[#, Power[_, Rational[_, 2]]] &];
    If[rat === {}, Return[False]];
    If[MemberQ[rat, target] || MemberQ[rat, -target], Return[True]];
    polys = Cancel /@ (ToZZ /@ Append[rat, target]);
    If[!AllTrue[polys, PolynomialQ[Numerator[#], {z, zz}] &&
         PolynomialQ[Denominator[#], {z, zz}] &&
         Complement[Variables[{Numerator[#], Denominator[#]}], {z, zz}] === {} &],
       Return[False]];
    common = Fold[PolynomialLCM, 1, Denominator /@ polys];
    coeff = Association[CoefficientRules[Cancel[common #], {z, zz}]] & /@ polys;
    mon = Union @@ (Keys /@ coeff);
    mat = Table[Lookup[row, Key[ex], 0], {row, coeff}, {ex, mon}];
    MatrixRank[mat] === MatrixRank[Most[mat]]
];

(* Necessary top-word test for a rational bootstrap basis. The local coordinates
   are zlocal=y, zbarlocal=t/y. Each target {g0,...,gm} is one independently
   supplied maximal-length word coefficient through order t^m. Impose all
   earlier cancellations with the SAME coefficients before testing order m.
   No raw residues, weights or defaults change. *)
ClearAll[LSBootstrapJetTest];
LSBootstrapJetTest[fs_List, frame_String, y_Symbol, targets_List, additions_List : {}] := Module[
    {t, sub, top, candidates, images, orders, lowest, pieces, take, test, before, after, valid},
    If[targets === {} || !AllTrue[targets, ListQ[#] && Length[#] > 0 &] ||
       !TrueQ[SameQ @@ (Length /@ targets)] || !FreeQ[{u, v, d, z, zz}, y], Return[$Failed]];
    sub = Switch[frame,
        "1234", {z -> y, zz -> t/y},
        "1432", {z -> 1-y, zz -> 1-t/y},
        "1324", {z -> 1/y, zz -> y/t},
        _, Return[$Failed]];
    valid[r_, vars_] := With[{q = Together[r]},
        PolynomialQ[Numerator[q], vars] && PolynomialQ[Denominator[q], vars] &&
        Complement[Variables[{Numerator[q], Denominator[q]}], vars] === {} &&
        FreeQ[q, _Real | _Complex | Indeterminate | _DirectedInfinity]];
    If[!AllTrue[Flatten[targets], valid[#, {y}] &], Return[$Failed]];
    top = Length[First[targets]] - 1;
    candidates = Join[fs, additions];
    images = (Together[ToZZ[#] /. sub] &) /@ candidates;
    If[!AllTrue[images, valid[#, {t, y}] &], Return[$Failed]];
    orders = (If[# === 0, 0, Exponent[Numerator[#], t, Min] -
        Exponent[Denominator[#], t, Min]] &) /@ images;
    lowest = Min[0, Sequence @@ orders];
    pieces = (Function[q, Table[Together[SeriesCoefficient[q, {t, 0, j}]],
        {j, lowest, top}]]) /@ images;
    take = Join[pieces, (Join[ConstantArray[0, -lowest], #] &) /@ targets];
    test[n_] := Module[{rows, m, r, bad, i, pol, den, a},
        rows = Join @@ Table[
            a = Join[Take[take, n], Take[take, -Length[targets]]][[All, i]];
            den = Fold[PolynomialLCM, 1, Denominator /@ (Cancel /@ a)];
            pol = (Together[den #] &) /@ a;
            Table[Coefficient[pol, y, j], {j, 0, Max[0, Exponent[#, y] & /@ pol]}],
            {i, 1, top - lowest + 1}];
        m = If[n > 0, rows[[All, 1 ;; n]], {}];
        r = If[n == 0, 0, MatrixRank[m]];
        bad = Select[Range[Length[targets]], Function[j,
            MatrixRank[rows[[All, Append[Range[n], n+j]]]] > r]];
        <|"Compatible" -> (bad === {}), "Rank" -> r, "AugmentedRank" -> MatrixRank[rows],
          "FailedTargets" -> bad|>];
    before = test[Length[fs]];
    after = If[additions === {}, before, test[Length[candidates]]];
    <|"Frame" -> frame, "ThroughPower" -> top, "Basis" -> before, "WithAdditions" -> after,
      "TrialAdditions" -> additions, "Status" -> "NecessaryWordTestOnly"|>
];


LSBootstrapPrediction[integrand_, byDrop_Association, ext_List : {1,2,3,4}] := Module[
    {den, num, loops, neighbors, shared = {}, top, seeded = False, useGram = False,
     proposed = byDrop, extra = <||>, directions, gram, add, cand, k,
     transverse = False, trial, vec},
    den = Cases[Denominator[integrand], x[a_, b_] :> {a, b}, {0, Infinity}];
    num = Cases[Numerator[integrand], x[a_, b_] :> {a, b}, {0, Infinity}];
    loops = Complement[Flatten[{den, num}], ext];
    top = Lookup[byDrop, 0, {}];
    If[Length[ext] == 4 && Length[loops] == 4,
        neighbors[j_] := DeleteCases[Union @@ Select[den, MemberQ[#, j] &], j];
        shared = Select[num, SubsetQ[loops, #] &&
            Length[Intersection @@ (neighbors /@ #)] >= 4 &];
        seeded = AnyTrue[{1, 2}, LSBootstrapContainsQ[Lookup[byDrop, #, {}], 1/d] &];
        If[seeded || (shared =!= {} && LSBootstrapContainsQ[top, 1/d]),
            gram = {(u+v-1)/d^2, (1+u-v)/d^2, (1-u+v)/d^2};
            useGram = seeded && shared =!= {} && AllTrue[gram, LSBootstrapContainsQ[top, #] &];
            directions = If[useGram, Prepend[gram, 1/d], {1/d}];
            Do[
                cand = Lookup[byDrop, k, {}];
                add = Select[If[k == 3, {1/d}, directions], !LSBootstrapContainsQ[cand, #] &];
                If[add =!= {},
                    AssociateTo[extra, k -> add];
                    AssociateTo[proposed, k -> Join[cand, add]]],
                {k, 1, 3}];
        ];
        (* Two-order transverse-word proposal for a double and triple pole
           at u = 1. Only the integrated trial changes. A direct cut for
           the extra direction is not known. See LSBootstrapJetTest. *)
        transverse = Length[top] >= 3 && AllTrue[
            {1/d, u v/(d (u-1)^2), u v (1+u)/(d (u-1)^3)},
            LSBootstrapContainsQ[top, #] &] &&
            !LSBootstrapContainsQ[top, -u/(d (u-v))];
        If[transverse,
            trial = {1/d, 1, (u+v-1)/d^2, (1+u-v)/d^2, (1-u+v)/d^2};
            Do[
                cand = Lookup[proposed, k, {}];
                Do[If[!LSBootstrapContainsQ[cand, vec],
                    AppendTo[cand, vec];
                    AssociateTo[extra, k -> Append[Lookup[extra, k, {}], vec]]],
                    {vec, Switch[k,
                        0, {-u/(d (u-v))},
                        1, Join[trial, {1/(u-1), v/(d (u-1)), 1/(u-1)^2}],
                        2, trial]}];
                AssociateTo[proposed, k -> cand],
                {k, 0, 2}];
        ];
    ];
    <|"BootstrapPrefactorsByWeightDrop" -> KeySort[proposed],
      "BootstrapAdditionalPrefactorsByWeightDrop" -> extra,
      "BootstrapPeriodOnlyAdditions" -> KeyTake[extra, {3}],
      "BootstrapEvidence" -> <|"Status" -> "EmpiricalAnsatz", "DerivativeSeed" -> seeded,
        "SharedPinNumerators" -> shared, "GramDescent" -> useGram,
        "TransverseWordProposal" -> transverse|>|>
];


Options[LSComputeCore] = Options[LeadingSingularities];

LSComputeCore[integrand_, opts : OptionsPattern[]] := Block[
    {$LSQuiet = TrueQ[OptionValue["Quiet"]] || OptionValue["outputlevel"] === 0,
     $LSHadUnresolvedMultiLoop = False,
     $LSHadUnsolvedDeg5 = False},
    Module[
        {ext = OptionValue["external"], optOrder = OptionValue["order"],
         useDR = TrueQ[OptionValue["DerivativeResidues"]],
         useMotifs = TrueQ[OptionValue["IncludeMotifs"]],
         maxDW = OptionValue["MaxWeightDrop"],
         useDeg5 = TrueQ[OptionValue["Degree5Gram"]],
         deg5Mode = OptionValue["Degree5Mode"],
         dedup = TrueQ[OptionValue["DeduplicateBranches"]],
         tryAll = OptionValue["TryAllOrders"],
         timeLim = OptionValue["TimeLimit"],
         tLim = OptionValue["SubstepTimeLimit"],
         case1Lim = OptionValue["Case1TimeLimit"],
         budget6D = OptionValue["TimeBudget6D"],
         always6D = TrueQ[OptionValue["AlwaysRun6D"]],
         exhaustive6D = TrueQ[OptionValue["Exhaustive6D"]] || TrueQ[OptionValue["ExhaustiveDescent"]],
         exhaustiveDescent = TrueQ[OptionValue["ExhaustiveDescent"]],
         completeMode = TrueQ[OptionValue["Complete"]],
         optList = Flatten[{opts}],
         edgeden, edgenum, graph, agraph, loops, cutlist, numlist,
         tem, initDegs, pos, tem1, tem2, remain, k, jacob, replambda = {},
         initRules = {}, stdStarts = {}, motifStarts = {}, detectedMotifs = {},
         runOpts, runRes, finished = {}, finalized = {},
         deg5Used = False, deg5Method = "None", hadUnfinished = False, sixDExecuted = False,
         sixDRes = None, algLS = {}, ellChannels = {}, ellFamilies = {},
         hyperChannels = {}, algCurves = {},
         byDW, rawByDW, prefByDW, w0V2, wdV2, maxDWFound, tStart = AbsoluteTime[],
         invoke6D},

        If[completeMode,
            exhaustive6D = True;
            always6D = True;
            If[! MemberQ[optList, Rule["TryAllOrders", _]], tryAll = True];
            If[! MemberQ[optList, Rule["Degree5Mode", _]], deg5Mode = "Both"];
            If[! MemberQ[optList, Rule["SubstepTimeLimit", _]], tLim = Max[tLim, 2.5]];
            If[! MemberQ[optList, Rule["Case1TimeLimit", _]], case1Lim = Max[case1Lim, 18]];
            If[! MemberQ[optList, Rule["TimeBudget6D", _]], budget6D = Max[budget6D, 26]];
        ];

        If[NumericQ[timeLim] && timeLim > 0,
            If[! MemberQ[optList, Rule["Case1TimeLimit", _]],
                case1Lim = If[Length[ext] == 4,
                    If[completeMode, Min[18., Max[1., timeLim * 0.55]], Min[8., Max[1., timeLim * 0.35]]],
                    Max[1., timeLim / 2.]]
            ];
            If[! MemberQ[optList, Rule["TimeBudget6D", _]],
                budget6D = Max[1., timeLim]
            ];
            If[! MemberQ[optList, Rule["SubstepTimeLimit", _]],
                tLim = Min[tLim, Max[0.5, timeLim / 3.]]
            ];
        ];

        If[integrand === 0 || integrand === $Failed || integrand === $Aborted ||
           Head[Denominator[integrand]] === Plus || Head[Numerator[integrand]] === Plus,
            lsPrint["The denominator or numerator should be monomial!"];
            Return[<|"Failed" -> True|>]
        ];

        edgeden = UndirectedEdge @@@ Cases[Denominator[integrand], HoldPattern[x[_, _]], Infinity];
        edgenum = UndirectedEdge @@@ Cases[Numerator[integrand], HoldPattern[x[_, _]], Infinity];
        If[edgeden === {},
            lsPrint["No propagator factors x[a, b] found in denominator!"];
            Return[<|"Failed" -> True|>]
        ];
        Module[{allVerts = DeleteDuplicates[Flatten[List @@@ Join[edgeden, edgenum]]],
                denVerts = DeleteDuplicates[Flatten[List @@@ edgeden]]},
            graph = Graph[allVerts, Join[edgeden, edgenum], VertexLabels -> "Name",
                VertexStyle -> Thread@Rule[Intersection[ext, allVerts], Red],
                EdgeStyle -> Thread@Rule[edgenum, Dashed]];
            If[! GraphQ[graph],
                lsPrint["Invalid integrand graph!"];
                Return[<|"Failed" -> True|>]
            ];
            If[! $LSQuiet,
                lsPrint["denom graph: ",
                    Graph[denVerts, edgeden, VertexLabels -> "Name",
                        VertexStyle -> Thread@Rule[Intersection[ext, denVerts], Red]]];
            ];
        ];
        loops = Sort@Complement[VertexList[graph], ext];
        If[loops === {},
            lsPrint["No loop variables found in integrand!"];
            Return[<|"Failed" -> True|>]
        ];
        lsPrint["the loop variables are ", Subscript[x, #] & /@ loops];

        cutlist = (V2 /@ edgeden) /. {UndirectedEdge -> x};
        numlist = If[Head[Numerator[integrand]] === Times,
            List @@ Numerator[integrand], {Numerator[integrand]}] /. {HoldPattern[x[a_, b_]] :> V2[x[a, b]]};

        tem = VertexDegree[graph, #] & /@ loops;
        initDegs = tem;
        If[Min[initDegs] < 4,
            lsPrint["the input is wrong! degree of ",
                Subscript[x, #] & /@ (Position[tem, Min[tem], 1] // Flatten),
                " is not enough!"];
            Return[<|"Failed" -> True|>]
        ];

        (* Detect hidden 2-loop double-pole subgraphs (Motif A & Motif B) and conformal 3-point subgraphs *)
        If[useDR && useMotifs && maxDW >= 1,
            Module[{mA = DetectMotifA[integrand, ext], mB = DetectMotifB[integrand, ext],
                    m3 = Detect3PtConformalSubgraphs[integrand, ext, maxDW]},
                detectedMotifs = Join[mA["Motifs"], mB["Motifs"], m3["Motifs"]];
                motifStarts = Join[mA["Branches"], mB["Branches"], m3["Branches"]];
                If[mA["Motifs"] =!= {},
                    lsPrint["    higher pole not cancelled (Motif A 2-loop conic double pole): ", mA["Motifs"]];
                ];
                If[mB["Motifs"] =!= {},
                    lsPrint["    Motif B (shared 4-pin box pair) detected: ", mB["Motifs"]];
                ];
                If[m3["Motifs"] =!= {},
                    lsPrint["    Conformal 3-point subgraph(s) detected: ", m3["Motifs"]];
                ];
            ];
        ];

        runOpts = {
            deBug -> OptionValue[deBug],
            "DerivativeResidues" -> useDR,
            "MaxWeightDrop" -> maxDW,
            "Degree5Gram" -> (useDeg5 && (deg5Mode === "Gram7" || deg5Mode === "Both" || Length[ext] =!= 4)),
            "DeduplicateBranches" -> dedup,
            "External" -> ext,
            "SubstepTimeLimit" -> tLim,
            "LoopTimeLimit" -> case1Lim,
            "OrderOverride" -> Automatic
        };

        (* Helper to invoke the 6D Embedding-Space Engine and merge metadata *)
        invoke6D = Function[If[! sixDExecuted && Length[ext] == 4,
            sixDExecuted = True;
            deg5Used = True;
            deg5Method = If[deg5Method === "None", "Chart6D",
                If[StringContainsQ[deg5Method, "Chart6D"], deg5Method, deg5Method <> "+Chart6D"]];
            Module[{effBudget6D = If[NumericQ[timeLim] && timeLim > 0,
                        Min[budget6D, Max[0.5, timeLim - (AbsoluteTime[] - tStart)]],
                        budget6D]},
                sixDRes = LeadingSingularities6D[integrand,
                    "External" -> ext,
                    "SubstepTimeLimit" -> tLim,
                    "TimeBudget" -> effBudget6D,
                    "MaxWeightDrop" -> maxDW,
                    "HasCase1W0" -> (Select[finished, #[[5]] == 0 &] =!= {}),
                    "HasCase1Any" -> (finished =!= {}),
                    "HasCase1WD" -> (Select[finished, #[[5]] > 0 &] =!= {}),
                    "Exhaustive6D" -> exhaustive6D,
                    "ExhaustiveDescent" -> exhaustiveDescent,
                    "Complete" -> completeMode];
            ];
            If[AssociationQ[sixDRes],
                algLS = DeleteDuplicates@Join[algLS, NormalizePrefactorSign /@ (ZZToUVD /@ sixDRes["AlgebraicLS"])];
                ellChannels = sixDRes["EllipticCurves"];
                ellFamilies = Lookup[sixDRes, "EllipticFamilies", {}];
                hyperChannels = Lookup[sixDRes, "HyperellipticCurves", {}];
                algCurves = sixDRes["AlgebraicCurves"];
                If[ellChannels =!= {},
                    lsPrint[Style["        verified elliptic cut detected by 6D chart: ", Cyan],
                        Length[ellChannels], " distinct channel(s), families=", ellFamilies];
                ];
            ];
        ]];

        (* Always run fast Motif A/B branches FIRST (so heavy stdStarts cannot block Motif A/B!) *)
        If[motifStarts =!= {},
            Module[{mRes = RunBranchesLoop[motifStarts, optOrder,
                    ReplaceRule[runOpts, "LoopTimeLimit" -> Min[3, case1Lim]]]},
                finished = Join[finished, mRes["Finished"]];
            ];
        ];

        pos = Position[tem, 4, 1] // Flatten;

        (* --- CASE 1: At least one degree-4 loop exists (standard Step 1) --- *)
        If[pos =!= {},
            tem1 = loops[[pos]];
            If[Length[pos] == 1,
                lsPrint[Style["Step", 18], " 1: integrate ", Subscript[x, tem1[[1]]], " first."],
                agraph = VertexDelete[graph, ext];
                tem2 = SortBy[{Length[Intersection[VertexComponent[agraph, {#}, 1], tem1]], #} & /@ tem1, First];
                remain = tem2[[All, 2]];
                k = 1;
                tem1 = Reap[
                    While[remain =!= {} && k < 5,
                        Sow[remain[[1]]];
                        remain = Complement[remain, VertexComponent[agraph, {remain[[1]]}, 1]];
                        k = k + 1;
                    ]
                ][[2, 1]];
                lsPrint[Style["Step", 18], " 1: integrate ", Subscript[x, #] & /@ tem1, " first."]
            ];
            Do[
                tem = Select[cutlist, ! FreeQ[#, tem1[[i]]] &];
                If[Length[tem] =!= 4,
                    lsPrint["    something is wrong! the condition for ", Subscript[x, tem1[[i]]], " is not 4"]];
                initRules = Join[initRules, Thread[tem -> 0]];
                cutlist = DeleteCases[cutlist, _?(MemberQ[tem, #] &)];
                jacob = Jacob[tem, tem1[[i]], "outputlevel" -> If[$LSQuiet, 0, 2]];
                AppendTo[replambda, Rule[jacob[[1]], jacob[[2, 2]]]];
                cutlist = (FactorList[#][[All, 1]] & /@
                    Join[cutlist, {jacob[[1]], jacob[[2, 1]]}]) // Flatten // StripNumeric;
                , {i, 1, Length[tem1]}
            ];
            If[OptionValue["outputlevel"] == 1,
                Return[<|"Failed" -> False, "Step1Output" -> {cutlist, numlist, replambda}|>]
            ];

            stdStarts = {{cutlist, numlist, replambda, Complement[loops, tem1], 0, {}, initRules, "Std"}};
            Module[{effCase1Lim = If[Max[initDegs] >= 7, Min[3, case1Lim],
                        If[Length[ext] == 4 && deg5Mode === "Both", Min[3.5, case1Lim * 0.5], case1Lim]],
                    firstPassDeg5 = If[Length[ext] == 4 && deg5Mode === "Both", False,
                        Lookup[runOpts, "Degree5Gram", False]]},
                runRes = RunBranchesLoop[stdStarts, optOrder,
                    ReplaceRule[runOpts, {"Degree5Gram" -> firstPassDeg5, "LoopTimeLimit" -> effCase1Lim}]];
                finished = Join[finished, runRes["Finished"]];
                If[dedup, finished = DeduplicateBranchList[finished]];
                hadUnfinished = (runRes["Unfinished"] =!= {} || TrueQ[runRes["TimedOut"]] || runRes["Finished"] === {});
            ];

            (* Check if mid-calculation Gram7 was used on any branch *)
            If[AnyTrue[finished, StringContainsQ[#[[8]], "Gram7"] &],
                deg5Used = True; deg5Method = "Gram7(MidCut)";
            ];

            Module[{sawUnsolvedDeg5 = TrueQ[$LSHadUnsolvedDeg5],
                    altCutoff = If[NumericQ[timeLim] && timeLim > 0,
                        If[completeMode, Min[case1Lim, timeLim * 0.44], Min[3., timeLim * 0.4]],
                        If[completeMode, case1Lim, 3.]],
                    altLim, remL = stdStarts[[1, 4]]},

                (* Automatic / explicit alternate loop-order fallback when primary order yields empty
                   OR hit an unresolved multi-loop/elliptic branch (unlocks algebraic LS on I132, I249, I274!) *)
                If[(tryAll === True) || (tryAll === Automatic &&
                    (Select[finished, #[[5]] == 0 &] === {} || TrueQ[$LSHadUnresolvedMultiLoop]) &&
                    AbsoluteTime[] - tStart < altCutoff),
                    altLim = Min[2.5, case1Lim, Max[0.5, case1Lim - (AbsoluteTime[] - tStart)]];
                    Module[{altRes = RunBranchesLoop[stdStarts, If[optOrder == 0, 1, 0],
                            ReplaceRule[runOpts, {"Degree5Gram" -> False, "LoopTimeLimit" -> altLim}]]},
                        sawUnsolvedDeg5 = sawUnsolvedDeg5 || TrueQ[$LSHadUnsolvedDeg5];
                        If[altRes["Finished"] =!= {},
                            finished = Join[finished, altRes["Finished"]];
                            If[dedup, finished = DeduplicateBranchList[finished]];
                        ];
                    ];
                ];

                (* Fast all-permutations scan of <= 3 remaining loops (at most 6 perms, Degree5Gram -> False):
                   recovers alternate Case-1 double-pole branches (e.g. v/(d*(u-v)^2), v/(d*(v-1)^2) on I230, I280!)
                   and replaces the single reversed-order fallback when finished === {}. *)
                If[Length[remL] >= 2 && Length[remL] <= 3 &&
                   (completeMode || tryAll === True || finished === {} || Select[finished, #[[5]] == 0 &] === {}) &&
                   AbsoluteTime[] - tStart < altCutoff,
                    Module[{tPermEnd = AbsoluteTime[] + Min[2.5, Max[0.5, case1Lim - (AbsoluteTime[] - tStart)]],
                            pRes},
                        Do[
                            If[AbsoluteTime[] > tPermEnd || AbsoluteTime[] - tStart >= case1Lim, Break[]];
                            pRes = RunBranchesLoop[stdStarts, optOrder,
                                ReplaceRule[runOpts, {
                                    "Degree5Gram" -> False,
                                    "DerivativeResidues" -> If[exhaustiveDescent || finished === {}, useDR, False],
                                    "LoopTimeLimit" -> Min[1.0, Max[0.3, tPermEnd - AbsoluteTime[]]],
                                    "SubstepTimeLimit" -> Min[0.8, tLim],
                                    "OrderOverride" -> pm
                                }]];
                            sawUnsolvedDeg5 = sawUnsolvedDeg5 || TrueQ[$LSHadUnsolvedDeg5];
                            If[pRes["Finished"] =!= {},
                                finished = Join[finished, pRes["Finished"]];
                                If[dedup, finished = DeduplicateBranchList[finished]];
                            ];
                        , {pm, Permutations[remL]}];
                    ];
                ];

                (* Bounded Gram7(MidCut) complement whenever Automatic mode hit an unsolved degree-5 vertex
                   mid-cut in Case 1 OR Complete/Both mode wants both fast Case-1 and Gram7(MidCut):
                   - Primary order (recovers I247, I253, I254, I265 v/(d*(u-v)), I267, I324, I352!)
                   - Alternate order in Complete/Both mode (recovers I302 (1+d-u-v)/(d*v) & (-1+d+u+v)/(d*v)!)
                   - Remaining-loop perms with Gram7 in Complete mode when unsolved deg-5 was hit (recovers I230!) *)
                If[useDeg5 && Length[ext] == 4 &&
                   ((deg5Mode === "Both") || (deg5Mode === Automatic && sawUnsolvedDeg5)) &&
                   (AbsoluteTime[] - tStart < If[deg5Mode === "Both", case1Lim * 0.90, Min[3., case1Lim * 0.5]]),
                    Module[{g7Lim = If[deg5Mode === "Both", Min[11.0, Max[1., case1Lim * 0.58]],
                                Min[3.5, case1Lim * 0.55]], g7Res},
                        g7Res = RunBranchesLoop[stdStarts, optOrder,
                            ReplaceRule[runOpts, {"Degree5Gram" -> True,
                                "DerivativeResidues" -> If[exhaustiveDescent, useDR, If[completeMode, False, If[finished === {}, useDR, False]]],
                                "LoopTimeLimit" -> g7Lim,
                                "SubstepTimeLimit" -> If[completeMode, Min[2.5, tLim], Min[1.5, tLim]]}]];
                        sawUnsolvedDeg5 = sawUnsolvedDeg5 || TrueQ[$LSHadUnsolvedDeg5];
                        If[g7Res["Finished"] =!= {},
                            finished = Join[finished, g7Res["Finished"]];
                            If[dedup, finished = DeduplicateBranchList[finished]];
                            If[AnyTrue[finished, StringContainsQ[#[[8]], "Gram7"] &],
                                deg5Used = True; deg5Method = "Gram7(MidCut)";
                            ];
                        ];
                    ];
                    If[(deg5Mode === "Both" || completeMode) && (tryAll === True) &&
                       AbsoluteTime[] - tStart < case1Lim * 0.92,
                        Module[{altG7Lim = Min[4.5, Max[0.8, case1Lim - (AbsoluteTime[] - tStart)]], g7AltRes},
                            g7AltRes = RunBranchesLoop[stdStarts, If[optOrder == 0, 1, 0],
                                ReplaceRule[runOpts, {"Degree5Gram" -> True,
                                    "DerivativeResidues" -> If[exhaustiveDescent, useDR, If[completeMode, False, If[finished === {}, useDR, False]]],
                                    "LoopTimeLimit" -> altG7Lim,
                                    "SubstepTimeLimit" -> Min[2.0, tLim]}]];
                            If[g7AltRes["Finished"] =!= {},
                                finished = Join[finished, g7AltRes["Finished"]];
                                If[dedup, finished = DeduplicateBranchList[finished]];
                                If[AnyTrue[finished, StringContainsQ[#[[8]], "Gram7"] &],
                                    deg5Used = True; deg5Method = "Gram7(MidCut)";
                                ];
                            ];
                        ];
                    ];
                    If[completeMode && (sawUnsolvedDeg5 || Max[initDegs] >= 5) && Length[remL] >= 2 && Length[remL] <= 3 &&
                       AbsoluteTime[] - tStart < case1Lim + 2.0,
                        Module[{tPG7End = AbsoluteTime[] + Min[7.0, Max[3.5, case1Lim - (AbsoluteTime[] - tStart)]],
                                sortedRem, rrPerms, pg7Res},
                            (* Order remaining loops by smallest cutlist degree, tie-broken by fewest external pins,
                               then round-robin first element so fast low-ext-pin starts (e.g. vertex 8 on I230) run first! *)
                            sortedRem = SortBy[remL, Function[v, {
                                Count[cutlist, _?(! FreeQ[#, v] &)],
                                Count[cutlist, V2[x[a_, b_]] /; (a === v || b === v) && MemberQ[ext, If[a === v, b, a]]],
                                v
                            }]];
                            rrPerms = If[Length[sortedRem] == 3,
                                With[{a = sortedRem[[1]], b = sortedRem[[2]], c = sortedRem[[3]]},
                                    {{a, b, c}, {b, a, c}, {c, a, b}, {a, c, b}, {b, c, a}, {c, b, a}}
                                ],
                                Permutations[sortedRem]
                            ];
                            Do[
                                If[AbsoluteTime[] > tPG7End, Break[]];
                                pg7Res = RunBranchesLoop[stdStarts, optOrder,
                                    ReplaceRule[runOpts, {
                                        "Degree5Gram" -> True,
                                        "DerivativeResidues" -> If[exhaustiveDescent, useDR, False],
                                        "LoopTimeLimit" -> Min[2.8, Max[0.8, tPG7End - AbsoluteTime[]]],
                                        "SubstepTimeLimit" -> Min[1.5, tLim],
                                        "OrderOverride" -> pm
                                    }]];
                                If[pg7Res["Finished"] =!= {},
                                    finished = Join[finished, pg7Res["Finished"]];
                                    If[dedup, finished = DeduplicateBranchList[finished]];
                                    If[AnyTrue[finished, StringContainsQ[#[[8]], "Gram7"] &],
                                        deg5Used = True; deg5Method = "Gram7(MidCut)";
                                    ];
                                ];
                            , {pm, rrPerms}];
                        ];
                    ];
                ];
            ];

            (* Automatic Case 1 -> 6D Chart Complement whenever Case 1 left unfinished/empty/timed-out,
               encountered an unresolved multi-loop/elliptic/degree-5 branch (e.g. I132, I249, I148),
               found no DeltaW = 0 LS, or AlwaysRun6D is True! *)
            If[useDeg5 && Length[ext] == 4 &&
               (always6D || finished === {} || Select[finished, #[[5]] == 0 &] === {} ||
                hadUnfinished || TrueQ[$LSHadUnresolvedMultiLoop] || TrueQ[$LSHadUnsolvedDeg5]),
                invoke6D[];
            ];
        ,
            (* --- CASE 2: All loop vertices have degree >= 5 (arXiv:2607.11645 Sec 2.1.2) --- *)
            If[! useDeg5,
                lsPrint["no loop variable can be integrated out first!"];
                Return[<|"Failed" -> True|>]
            ];
            deg5Used = True;
            lsPrint[Style["Step", 18], " 1: all loop vertices have degree >= 5 (",
                Thread[loops -> tem], "); activating degree-5 Gram / 6D chart solver."];

            Module[{effMode = deg5Mode, initDeg5, degOrderAsc, degOrderDesc, rAsc, rDesc},
                If[effMode === Automatic,
                    effMode = If[Length[ext] == 4, "Chart6D", "Gram7"]
                ];

                (* Mechanism 1: Pure V2[x[a,b]] Deferred 7-Point Gram Identity Solver *)
                If[effMode === "Gram7" || effMode === "Both",
                    deg5Method = If[effMode === "Both", "Gram7+Chart6D", "Gram7"];
                    initDeg5 = {{cutlist, numlist, {}, loops, 0, {}, {}, "Deg5Gram"}};
                    Module[{extDeg = Table[Count[cutlist, HoldPattern[V2[x[a_, v]] | V2[x[v, a_]]] /; MemberQ[ext, a]], {v, loops}]},
                        degOrderAsc = loops[[Ordering[Transpose[{-extDeg, tem}]]]];
                        degOrderDesc = Reverse[degOrderAsc];
                    ];
                    rAsc = RunBranchesLoop[initDeg5, optOrder,
                        ReplaceRule[runOpts, {"OrderOverride" -> degOrderAsc, "LoopTimeLimit" -> Min[3, case1Lim]}]];
                    rDesc = RunBranchesLoop[initDeg5, optOrder,
                        ReplaceRule[runOpts, {"OrderOverride" -> degOrderDesc, "LoopTimeLimit" -> Min[3, case1Lim]}]];
                    finished = Join[finished, rAsc["Finished"], rDesc["Finished"]];
                    If[dedup, finished = DeduplicateBranchList[finished]];
                ];

                (* Mechanism 2: Exact 6D Embedding-Space Chart Solver *)
                If[(effMode === "Chart6D" || effMode === "Both" ||
                    (effMode === "Gram7" && Select[finished, #[[5]] == 0 &] === {})) && Length[ext] == 4,
                    invoke6D[];
                ];
            ];
        ];

        (* If >4 externals, return raw cutlist as in original package *)
        If[Length[ext] > 4,
            Return[<|"Failed" -> False, "RawCutList" -> (Take[#, 4] & /@ finished)|>]
        ];

        lsPrint[Style["Last Step: ", 18],
            " expressing the leading singularities with u and v. ", "u=",
            ShowV2[(V2[x[1, 2]]*V2[x[3, 4]])/(V2[x[1, 3]]*V2[x[2, 4]])], "v=",
            ShowV2[(V2[x[1, 4]]*V2[x[2, 3]])/(V2[x[1, 3]]*V2[x[2, 4]])]];

        finalized = DeleteCases[FinalizeBranchRecord /@ finished, Nothing];

        (* Surface any algebraic LS discovered in Case 1 / Gram7 into AlgebraicLeadingSingularities too! *)
        Module[{case1Alg = Select[finalized, ! FreeQ[#["UVD"], Power[_, Rational[_, 2]]] &]},
            If[case1Alg =!= {},
                algLS = DeleteDuplicates@Join[algLS, #["Prefactor"] & /@ case1Alg];
            ];
        ];

        (* Merge ALL 6D chart rational LS (DeltaW = 0 AND DeltaW >= 1!) into finalized records *)
        If[AssociationQ[sixDRes],
            KeyValueMap[Function[{dwKey, lsListZ},
                If[lsListZ =!= {},
                    Module[{basisZ = PrefactorBasis[lsListZ], rUVD, rV2, rNorm},
                        Do[
                            rUVD = ZZToUVD[rz];
                            rV2 = ZZToV2Format[rz];
                            rNorm = NormalizePrefactorSign[rUVD];
                            AppendTo[finalized, <|
                                "RawV2" -> rV2, "Prefactor" -> rNorm, "UVD" -> rUVD,
                                "DeltaW" -> dwKey, "RepLambda" -> {}, "Trace" -> "Chart6D"
                            |>];
                        , {rz, basisZ}];
                    ];
                ];
            ], Lookup[sixDRes, "ByWeightDrop", <|0 -> Lookup[sixDRes, "RationalLS", {}]|>]];
        ];

        (* Exact 4-point external-symmetry closure across ALL merged rational & algebraic LS *)
        If[Length[ext] == 4,
            Module[{extSymsCore = ExternalSymmetries6D[integrand, ext]},
                If[Length[extSymsCore] > 1,
                    If[algLS =!= {},
                        Module[{algZZ = ToZZ /@ algLS, algCl},
                            algCl = CloseUnderExtSymsZZ[algZZ, extSymsCore];
                            algLS = DeleteDuplicates[Join[algLS, NormalizePrefactorSign /@ (ZZToUVD /@ algCl)]];
                        ];
                    ];
                    Module[{dwKeys = DeleteDuplicates[#["DeltaW"] & /@ finalized]},
                        Do[
                            Module[{curRecs = Select[finalized, #["DeltaW"] === dwk && FreeQ[#["UVD"], Power[_, Rational[_, 2]]] &],
                                    curZZ, clZZ, newBasis, existNorms, rUVD, rV2, rNorm},
                                If[curRecs =!= {},
                                    curZZ = DeleteDuplicates[ToZZ /@ (#["UVD"] & /@ curRecs)];
                                    clZZ = CloseUnderExtSymsZZ[curZZ, extSymsCore];
                                    newBasis = PrefactorBasis[clZZ];
                                    existNorms = AssociationThread[#["Prefactor"] & /@ curRecs -> True];
                                    Do[
                                        rUVD = ZZToUVD[rz];
                                        rNorm = NormalizePrefactorSign[rUVD];
                                        If[! KeyExistsQ[existNorms, rNorm],
                                            existNorms[rNorm] = True;
                                            rV2 = ZZToV2Format[rz];
                                            AppendTo[finalized, <|
                                                "RawV2" -> rV2, "Prefactor" -> rNorm, "UVD" -> rUVD,
                                                "DeltaW" -> dwk, "RepLambda" -> {}, "Trace" -> "ExtSymClosure"
                                            |>];
                                        ];
                                    , {rz, newBasis}];
                                ];
                            ];
                        , {dwk, dwKeys}];
                    ];
                ];
            ];
        ];

        byDW = GroupBy[finalized, #["DeltaW"] &];
        rawByDW = AssociationMap[
            DeleteDuplicates[#["RawV2"] & /@ byDW[#]] &,
            Sort[Keys[byDW]]
        ];
        prefByDW = AssociationMap[
            DeleteDuplicates[#["Prefactor"] & /@ byDW[#]] &,
            Sort[Keys[byDW]]
        ];

        w0V2 = Lookup[rawByDW, 0, {}];
        wdV2 = KeySelect[rawByDW, # > 0 &];
        maxDWFound = If[Keys[rawByDW] === {}, 0, Max[Keys[rawByDW]]];

        If[wdV2 =!= <||>,
            lsPrint[Style["    Derivative-residue leading singularities (DeltaW >= 1): ", RGBColor[0.15, 0.5, 0.2]],
                KeySelect[prefByDW, # > 0 &]];
        ];

        Join[LSBootstrapPrediction[integrand, prefByDW, ext], <|
            "Failed" -> False,
            "Weight0" -> w0V2,
            "ByWeightDrop" -> rawByDW,
            "PrefactorsByWeightDrop" -> prefByDW,
            "WeightDropLeadingSingularities" -> wdV2,
            "MaxWeightDrop" -> maxDWFound,
            "Degree5CutUsed" -> deg5Used,
            "Degree5Method" -> deg5Method,
            "HigherPoleMotifs" -> detectedMotifs,
            "AlgebraicLeadingSingularities" -> DeleteDuplicates[algLS],
            "EllipticChannels" -> ellChannels,
            "EllipticFamilies" -> ellFamilies,
            "HyperellipticChannels" -> hyperChannels,
            "HasVerifiedElliptic" -> (ellChannels =!= {}),
            "SixDExecuted" -> sixDExecuted,
            "HadUnfinishedCase1" -> hadUnfinished,
            "AlgebraicCurves" -> algCurves,
            "RepLambdas" -> DeleteDuplicates[#["RepLambda"] & /@ Select[finalized, #["DeltaW"] == 0 &]],
            "Details" -> finalized,
            "Timing" -> Round[AbsoluteTime[] - tStart, 0.01]
        |>]
    ]
];

(* Helper for replacing one or more rules inside an options list *)
ReplaceRule[rules_List, key_ -> val_] := Append[DeleteCases[rules, Rule[key, _]], key -> val];
ReplaceRule[rules_List, newRules_List] := Fold[ReplaceRule, rules, newRules];

LeadingSingularities[integrand_, opts : OptionsPattern[]] := Module[{core},
    core = LSComputeCore[integrand, opts];
    If[TrueQ[core["Failed"]], Return[$Failed]];
    If[KeyExistsQ[core, "Step1Output"], Return[core["Step1Output"]]];
    If[KeyExistsQ[core, "RawCutList"], Return[core["RawCutList"]]];
    If[TrueQ[OptionValue["ReturnByWeightDrop"]] || OptionValue["outputlevel"] === 3,
        Return[KeyDrop[core, {"Failed", "RepLambdas"}]]
    ];
    If[core["Weight0"] =!= {},
        If[OptionValue["outputlevel"] =!= 2 && OptionValue["outputlevel"] =!= 0,
            Return[{core["Weight0"], core["RepLambdas"]}],
            Return[core["Weight0"]]
        ],
        Return[{}]
    ]
];

Options[LeadingSingularitiesExtended] = Options[LeadingSingularities];
LeadingSingularitiesExtended[integrand_, opts : OptionsPattern[]] :=
    LeadingSingularities[integrand, "ReturnByWeightDrop" -> True, opts];


(* ========================================================================= *)
(*  SECTION 7: AI-FRIENDLY WRAPPER (LeadingSingularityAssist)                *)
(*  Preserves ALL 15 original keys + surfaces all extended results cleanly!  *)
(* ========================================================================= *)

ClearAll[LSAssistColorQ, LSAssistStringify, LSAssistClassify,
    LSAssistBag, LSAssistCapturePrint, LSAssistExtractFeatures,
    LeadingSingularityAssist];

Options[LeadingSingularityAssist] = Options[LeadingSingularities];

LSAssistColorQ[c_, {r_?NumericQ, g_?NumericQ, b_?NumericQ}] :=
    MatchQ[c, HoldPattern[RGBColor[rr_, gg_, bb_]] /;
        Abs[N[rr] - r] < 0.02 && Abs[N[gg] - g] < 0.02 && Abs[N[bb] - b] < 0.02] ||
    (c === Red && r === 1 && g === 0 && b === 0) ||
    (c === Magenta && r === 1 && g === 0 && b === 1) ||
    (c === Pink && r === 1 && g === 0.5 && b === 0.5);

LSAssistStringify[expr_] := Module[{s},
    s = ToString[expr /. {
            HoldPattern[Style[e_, ___]] :> e,
            HoldPattern[Graph[___]] :> "<graph>",
            HoldPattern[MatrixForm[___]] :> "<matrix>"},
        InputForm];
    If[StringLength[s] > 300,
        StringTake[s, 300] <> " <...>", s]
];

LSAssistClassify[args_List] := Module[{colors},
    colors = Cases[Flatten[{args}, 1],
        HoldPattern[Style[_, col_]] :> col, Infinity];
    Which[
        AnyTrue[colors, LSAssistColorQ[#, {1, 0, 0}] &], "Error",
        AnyTrue[colors, LSAssistColorQ[#, {1, 0, 1}] &], "Serious",
        AnyTrue[colors, LSAssistColorQ[#, {1, 0.5, 0.5}] &], "Mild",
        colors =!= {}, "Info",
        True, "Plain"]
];

LSAssistBag = Internal`Bag[];

LSAssistCapturePrint[args___] := (
    Internal`StuffBag[LSAssistBag,
        <|"Severity" -> LSAssistClassify[{args}],
          "Text" -> StringJoin[LSAssistStringify /@ {args}]|>];
    Null);

LSAssistExtractFeatures[records_] := Module[{
        hpRecs, hpUncancelled,
        ellMainRecs, ellSqRecs, ellInfo},
    hpRecs = Select[records,
        StringContainsQ[#["Text"], "double pole", IgnoreCase -> True] ||
        (StringContainsQ[#["Text"], "higher", IgnoreCase -> True] &&
         StringContainsQ[#["Text"], "pole", IgnoreCase -> True]) &];
    hpUncancelled = AnyTrue[hpRecs,
        StringContainsQ[#["Text"], "not cancel", IgnoreCase -> True] &];
    ellMainRecs = Select[records,
        StringContainsQ[#["Text"], "elliptic", IgnoreCase -> True] ||
        StringContainsQ[#["Text"], "cutting two loops", IgnoreCase -> True] &];
    ellSqRecs = Select[records,
        StringContainsQ[#["Text"], "original square root is", IgnoreCase -> True] ||
        StringContainsQ[#["Text"], "remaining square root is", IgnoreCase -> True] &];
    ellInfo = Join[ellSqRecs, ellMainRecs];

    <|"HasHigherPole" -> hpRecs =!= {},
      "HigherPoleUncancelled" -> hpUncancelled,
      "HigherPoleRecords" -> hpRecs,
      "HasPossibleElliptic" -> ellMainRecs =!= {},
      "EllipticCutInfo" -> ellInfo|>
];

LeadingSingularityAssist[integrand_, opts : OptionsPattern[]] :=
Module[{core, records, status, lsVal, nLS, warnings, infoRecs,
        loopVarRecs, orderRecs, milestones, fullLog, summary, features,
        byDW, prefByDW, wdPref, maxDW, deg5Used, deg5Method, motifs, algLS, algCurv, ellCh,
        ellFams, hyperCh, hasVerEll, sixDExec, unresMulti, hasPossEll},
    LSAssistBag = Internal`Bag[];
    Block[{Print = LSAssistCapturePrint},
        core = Quiet@LSComputeCore[integrand, "Quiet" -> False, opts];
    ];
    records = Internal`BagPart[LSAssistBag, All];
    LSAssistBag = Internal`Bag[];
    fullLog = StringRiffle[Map[#["Text"] &, records], "\n"];

    {status, lsVal} = Which[
        ! AssociationQ[core] || TrueQ[core["Failed"]] || core === $Aborted, {"Failed", {}},
        KeyExistsQ[core, "Step1Output"], {"Success", core["Step1Output"]},
        KeyExistsQ[core, "RawCutList"], {"Success", core["RawCutList"]},
        core["Weight0"] === {}, {"Empty", {}},
        ListQ[core["Weight0"]], {"Success", core["Weight0"]},
        True, {"Unknown", {}}];
    nLS = If[ListQ[lsVal], Length[lsVal], 0];

    byDW = If[AssociationQ[core], Lookup[core, "ByWeightDrop", <||>], <||>];
    prefByDW = If[AssociationQ[core], Lookup[core, "PrefactorsByWeightDrop", <||>], <||>];
    wdPref = KeySelect[prefByDW, # > 0 &];
    maxDW = If[AssociationQ[core], Lookup[core, "MaxWeightDrop", 0], 0];
    deg5Used = If[AssociationQ[core], Lookup[core, "Degree5CutUsed", False], False];
    deg5Method = If[AssociationQ[core], Lookup[core, "Degree5Method", "None"], "None"];
    motifs = If[AssociationQ[core], Lookup[core, "HigherPoleMotifs", {}], {}];
    algLS = If[AssociationQ[core], Lookup[core, "AlgebraicLeadingSingularities", {}], {}];
    algCurv = If[AssociationQ[core], Lookup[core, "AlgebraicCurves", {}], {}];
    ellCh = If[AssociationQ[core], Lookup[core, "EllipticChannels", {}], {}];
    ellFams = If[AssociationQ[core], Lookup[core, "EllipticFamilies", {}], {}];
    hyperCh = If[AssociationQ[core], Lookup[core, "HyperellipticChannels", {}], {}];
    hasVerEll = (ellCh =!= {});
    sixDExec = If[AssociationQ[core], TrueQ[Lookup[core, "SixDExecuted", False]], False];

    warnings = Select[records, MemberQ[{"Error", "Serious", "Mild"}, #["Severity"]] &];
    infoRecs = Select[records, #["Severity"] === "Info" &];
    loopVarRecs = Select[records, StringContainsQ[#["Text"], "loop variables are"] &];
    orderRecs = Select[records,
        StringContainsQ[#["Text"], "integrate"] && ! StringContainsQ[#["Text"], "remaining"] &];
    milestones = Select[records,
        StringContainsQ[#["Text"],
            "Step" | "number of cut got" | "remaining loops" |
            "Last Step" | "the remaining expression is"] &];

    features = LSAssistExtractFeatures[records];
    unresMulti = features["HasPossibleElliptic"] && ! hasVerEll && ! (sixDExec && (nLS > 0 || algLS =!= {} || wdPref =!= <||>));
    hasPossEll = hasVerEll || unresMulti;

    summary = "Status: " <> status <> If[status === "Success",
        " (" <> ToString[nLS] <> " leading singularities)", ""];
    If[wdPref =!= <||>,
        summary = summary <> " [DerivativeResidues: " <>
            StringRiffle[KeyValueMap["DeltaW=" <> ToString[#1] <> "(" <> ToString[Length[#2]] <> ")" &, wdPref], ", "] <> "]"];
    If[algLS =!= {},
        summary = summary <> " [Algebraic:" <> ToString[Length[algLS]] <> "]"];
    If[deg5Used,
        summary = summary <> " [Degree5:" <> deg5Method <> "]"];
    If[features["HasHigherPole"],
        summary = summary <> If[features["HigherPoleUncancelled"],
            " [HigherPole-Uncancelled]", " [HigherPole]"]];
    If[hasVerEll,
        summary = summary <> " [VerifiedElliptic:" <> ToString[Length[ellCh]] <> "ch:" <> StringRiffle[ellFams, "+"] <> "]",
        If[unresMulti, summary = summary <> " [PossibleElliptic]"]
    ];
    If[hyperCh =!= {},
        summary = summary <> " [Hyperelliptic:" <> ToString[Length[hyperCh]] <> "]"];

    <|(* Original 15 backwards-compatible keys *)
      "Status" -> status,
      "NumLeadingSingularities" -> nLS,
      "LeadingSingularities" -> lsVal,
      "Summary" -> summary,
      "LoopVariables" -> Map[#["Text"] &, loopVarRecs],
      "SolvingOrder" -> Map[#["Text"] &, orderRecs],
      "Milestones" -> Map[#["Text"] &, milestones],
      "HasHigherPole" -> features["HasHigherPole"],
      "HigherPoleUncancelled" -> features["HigherPoleUncancelled"],
      "HigherPoleRecords" -> features["HigherPoleRecords"],
      "HasPossibleElliptic" -> hasPossEll,
      "EllipticCutInfo" -> features["EllipticCutInfo"],
      "Warnings" -> warnings,
      "Info" -> infoRecs,
      "FullLog" -> fullLog,
      (* Extended keys *)
      "LeadingSingularitiesByWeightDrop" -> byDW,
      "PrefactorsByWeightDrop" -> prefByDW,
      "BootstrapPrefactorsByWeightDrop" -> If[AssociationQ[core], Lookup[core, "BootstrapPrefactorsByWeightDrop", <||>], <||>],
      "BootstrapAdditionalPrefactorsByWeightDrop" -> If[AssociationQ[core], Lookup[core, "BootstrapAdditionalPrefactorsByWeightDrop", <||>], <||>],
      "BootstrapPeriodOnlyAdditions" -> If[AssociationQ[core], Lookup[core, "BootstrapPeriodOnlyAdditions", <||>], <||>],
      "BootstrapEvidence" -> If[AssociationQ[core], Lookup[core, "BootstrapEvidence", <||>], <||>],
      "WeightDropPrefactors" -> wdPref,
      "MaxWeightDrop" -> maxDW,
      "HasWeightDrop" -> (wdPref =!= <||>),
      "Degree5CutUsed" -> deg5Used,
      "Degree5Method" -> deg5Method,
      "HigherPoleMotifs" -> motifs,
      "AlgebraicLeadingSingularities" -> algLS,
      "AlgebraicCurves" -> algCurv,
      "EllipticChannels" -> ellCh,
      "EllipticFamilies" -> ellFams,
      "HasVerifiedElliptic" -> hasVerEll,
      "HyperellipticChannels" -> hyperCh,
      "UnresolvedMultiloopCut" -> unresMulti,
      "Timing" -> If[AssociationQ[core], Lookup[core, "Timing", 0], 0]|>
];

(* Wave 12 Patch 7.4: Signed linear combination leading-singularity wrapper.
   Accepts terms = {{c1, num1, den1}, {c2, num2, den2}, ...} where num_i, den_i are
   monomials in x[a,b] (and external scalars). Forms common denominator D = PolynomialLCM
   and combined numerator N = Expand[Sum[c_i * num_i * D / den_i]] BEFORE extracting
   residues via the 6D chart/Laurent engine (preserving numerator cancellations such as
   R91458 = I145 - 2*I58). *)
ClearAll[LeadingSingularitySum];
Options[LeadingSingularitySum] = Options[LeadingSingularities6D];
LeadingSingularitySum[terms_List, opts : OptionsPattern[]] := Module[
    {dens, commonD, combinedN, numTerms, ext = OptionValue["External"],
     relabel, sExt, infoBase, baseRes, ratByDW = <||>, algLS = {}, t0 = AbsoluteTime[]},
    If[terms === {} || ! AllTrue[terms, ListQ[#] && Length[#] == 3 &],
        Return[<|"Failed" -> True, "Reason" -> "Expected {{c, num, den}, ...}"|>]
    ];
    dens = #[[3]] & /@ terms;
    commonD = Fold[PolynomialLCM, 1, dens];
    combinedN = Expand@Total@Table[
        terms[[i, 1]] * terms[[i, 2]] * Cancel[commonD / terms[[i, 3]]],
        {i, Length[terms]}
    ];
    If[combinedN === 0,
        Return[<|"ZeroIntegrand" -> True, "CommonDenom" -> commonD, "CombinedNum" -> 0,
                 "ByWeightDrop" -> <||>, "AlgebraicLS" -> {}, "Timing" -> 0.|>]
    ];
    (* Wave 12F: evaluate combinedN / commonD directly inside the 6D chart engine
       so numerator cancellations occur BEFORE taking any residue! *)
    baseRes = LeadingSingularities6D[combinedN / commonD,
        "External" -> ext,
        "Exhaustive6D" -> True,
        "ExhaustiveDescent" -> OptionValue["ExhaustiveDescent"],
        "MaxWeightDrop" -> OptionValue["MaxWeightDrop"],
        "SubstepTimeLimit" -> OptionValue["SubstepTimeLimit"],
        "TimeBudget" -> OptionValue["TimeBudget"]];
    relabel = If[ext === {1, 2, 3, 4}, {}, Thread[ext -> {1, 2, 3, 4}]];
    <|
        "CommonDenom" -> commonD,
        "CombinedNum" -> combinedN,
        "CombinedNumFactored" -> Factor[combinedN],
        "NumTerms" -> Length[If[Head[combinedN] === Plus, List @@ combinedN, {combinedN}]],
        "ByWeightDrop" -> Lookup[baseRes, "ByWeightDrop", <||>],
        "AlgebraicLS" -> Lookup[baseRes, "AlgebraicLS", {}],
        "EllipticCurves" -> Lookup[baseRes, "EllipticCurves", {}],
        "HasVerifiedElliptic" -> (Lookup[baseRes, "EllipticCurves", {}] =!= {}),
        "Result6D" -> baseRes,
        "Timing" -> Round[AbsoluteTime[] - t0, 0.01]
    |>
];
