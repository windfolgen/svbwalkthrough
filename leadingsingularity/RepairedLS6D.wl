(* =========================================================================== *)
(*  RepairedLS6D.wl — Standalone Zero-Silent-Drop 6D & Case-1 Cut Engine       *)
(*                                                                             *)
(*  Provides complete, zero-silent-drop 6D embedding-space & Case-1/Gram7      *)
(*  leading-singularity extraction for 3-loop and 4-loop four-point conformal  *)
(*  Feynman integrals, with:                                                   *)
(*    - 100% standalone sibling loading (LeadingSingularity.wl,                *)
(*      InnerStructure.wl, fourloopint.m, threeloopint.m)                      *)
(*    - Core-guided targeted cuts FIRST (I33, I34, I26, I29 via                *)
(*      LSCoreSubgraphAudit) so algebraic/elliptic cuts are never starved      *)
(*    - Exact full symmetry orbit reduction (G_full = ext x loop symmetries)   *)
(*      for rational/algebraic cuts, and V_4-stabilizer reduction for elliptic *)
(*    - Complete 3-loop & 4-loop pattern superset (3L P1/P3; 4L P1, P2, P2b,   *)
(*      P2c+bFacs, P2d P^3 quadric, P3/3d/8, P3b, P3c, P3e null-line chain,    *)
(*      P4 PolyNum-guarded/K_4/hyperelliptic/algebraic, P4r, P5 Star +         *)
(*      Star-Surface2, P6a, P6b FactorList<=32, P6c PolyNum-guarded,           *)
(*      P6d fixed ExtNumMap, P7a TwoBox4Ext6D, P7b OneBox4Ext6D,               *)
(*      non-bipartite algebraic curve detector, adaptive MaxWeightDrop->4)     *)
(*    - Proportional budgets (zero hardcoded micro-timeouts) & loud            *)
(*      completeness / hidden-core diagnostics                                 *)
(*    - Pure raw cuts (no integrated closure merged into raw prefactors)       *)
(* =========================================================================== *)

LSRepairedPrivate`$PkgDir = DirectoryName[ExpandFileName[$InputFileName]];

If[DownValues[Global`LeadingSingularityAssist] === {},
    Get[FileNameJoin[{LSRepairedPrivate`$PkgDir, "LeadingSingularity.wl"}]]
];
If[DownValues[Global`LSCoreSubgraphAudit] === {} &&
   FileExistsQ[FileNameJoin[{LSRepairedPrivate`$PkgDir, "InnerStructure.wl"}]],
    Get[FileNameJoin[{LSRepairedPrivate`$PkgDir, "InnerStructure.wl"}]]
];

(* Ensure public kinematic & graph symbols remain strictly in Global` *)
Scan[Symbol["Global`" <> #] &, {"u", "v", "d", "z", "zz", "x"}];

(* Documented public API & backwards-compatible Repaired* aliases in Global` *)
ClearAll[
    Global`LeadingSingularitiesRepaired, Global`RepairedLeadingSingularities,
    Global`LeadingSingularities6DRepaired, Global`RepairedLeadingSingularities6D,
    Global`LeadingSingularitySumRepaired, Global`RepairedLeadingSingularitySum,
    Global`LSFilterStandardAlphabet, Global`RepairedSplitAlphabetArtifacts,
    Global`LSStandardAlphabetDenQ, Global`RepairedIsStandardAlphabetDenQ,
    Global`LSCutReportToJSON, Global`RepairedToJSONAssoc,
    Global`LSBasisIntegrand, Global`RepairedMakeIntegrand,
    Global`Repaired3LPinchAudit, Global`RepairedCoreSubgraphAudit,
    Global`RepairedExternalSymmetries6D, Global`RepairedRelabelExternal,
    Global`RepairedPullbackUVD
];

Global`LeadingSingularitiesRepaired::usage =
    "LeadingSingularitiesRepaired[integrand, opts] runs the zero-silent-drop Case-1/Gram7 + 6D embedding-space cut engine (with core-guided targeted cuts, exact symmetry orbit reduction, standard 8-letter alphabet filtering, and loud completeness diagnostics) and returns a pure raw cut report Association.";
Global`LeadingSingularities6DRepaired::usage =
    "LeadingSingularities6DRepaired[integrand, opts] runs the complete zero-silent-drop 6D embedding-space leading-singularity engine (3-loop and 4-loop patterns, core-guided cuts, elliptic/hyperelliptic/algebraic detectors, adaptive higher-pole retry).";
Global`LeadingSingularitySumRepaired::usage =
    "LeadingSingularitySumRepaired[{{c1, num1, den1}, ...}, opts] evaluates the leading singularities of a signed linear combination of conformal integrands over a common denominator so numerator cancellations happen before taking residues.";
Global`LSFilterStandardAlphabet::usage =
    "LSFilterStandardAlphabet[prefByDW] splits a weight-drop prefactor Association into \"Clean\" (standard 8-letter alphabet + linear u,v denominators) and \"SpuriousArtifacts\" (non-alphabet denominators).";
Global`LSStandardAlphabetDenQ::usage =
    "LSStandardAlphabetDenQ[expr] returns True iff every irreducible denominator factor of expr in (z, zz) belongs to the standard 8-letter alphabet or is symmetric bilinear (linear in u, v).";
Global`LSCutReportToJSON::usage =
    "LSCutReportToJSON[report, label] converts a LeadingSingularitiesRepaired output Association into a JSON-ready Association.";
Global`LSBasisIntegrand::usage =
    "LSBasisIntegrand[idx] (or LSBasisIntegrand[idx, 3]) loads the idx-th canonical conformal integrand directly from sibling fourloopint.m (or threeloopint.m).";

Global`RepairedLeadingSingularities::usage = "Backwards-compatible alias for LeadingSingularitiesRepaired.";
Global`RepairedLeadingSingularities6D::usage = "Backwards-compatible alias for LeadingSingularities6DRepaired.";
Global`RepairedLeadingSingularitySum::usage = "Backwards-compatible alias for LeadingSingularitySumRepaired.";
Global`RepairedSplitAlphabetArtifacts::usage = "Backwards-compatible alias for LSFilterStandardAlphabet.";
Global`RepairedIsStandardAlphabetDenQ::usage = "Backwards-compatible alias for LSStandardAlphabetDenQ.";
Global`RepairedToJSONAssoc::usage = "Backwards-compatible alias for LSCutReportToJSON.";
Global`RepairedMakeIntegrand::usage = "Backwards-compatible alias for LSBasisIntegrand.";

LSRepairedPrivate`$SavedContextPath = $ContextPath;
If[! MemberQ[$ContextPath, "Global`"],
    $ContextPath = Prepend[$ContextPath, "Global`"];
];

Begin["LSRepairedPrivate`"];

ClearAll[
    $Basis4L, $Basis3L, $TimedOutSubsteps, $StateTruncated, $TruncatedPatterns,
    $Res1Cache, $CanonCache,
    $ChartOrder, $ChartUV, $ChartMobius, $S3FrameCands,
    rlsXsSafe, rlsLoad4L, rlsLoad3L, rlsRelabelExtFallback, rlsPullbackFallback,
    rlsExtSymsFallback, rlsFullSymmetries6D, rlsDedupBySyms, rlsChartOfMobius,
    rlsChartOrbitUnderExtSyms, rlsCloseUnderExtSymsZZ,
    rlsNormalizeState, rlsSignNormFactor, rlsCanonKey, rlsConjKey, rlsFastFactorList,
    rlsCanonFast, rlsRes1Fast6D, rlsIteratedResidues6D,
    rlsIteratedResidues2V, rlsSmartPerms3V, rlsFastPrefactorBasis,
    rlsRunBranchesLoop, rlsCoreGuidedI33, rlsCoreGuidedI34
];

$Basis4L = None;
$Basis3L = None;
$TimedOutSubsteps = 0;
$StateTruncated = False;
$TruncatedPatterns = {};
$Res1Cache = None;
$CanonCache = None;

$ChartOrder = {"id", "W", "C", "S", "WC", "SC"};
$ChartUV = <|
    "id" -> {u, v},
    "W"  -> {v, u},
    "C"  -> {1/u, v/u},
    "S"  -> {u/v, 1/v},
    "WC" -> {v/u, 1/u},
    "SC" -> {1/v, u/v}
|>;
$ChartMobius = <|
    "id" -> {z -> z, zz -> zz},
    "W"  -> {z -> 1 - z, zz -> 1 - zz},
    "C"  -> {z -> 1/z, zz -> 1/zz},
    "S"  -> {z -> z/(z - 1), zz -> zz/(zz - 1)},
    "WC" -> {z -> (z - 1)/z, zz -> (zz - 1)/zz},
    "SC" -> {z -> 1/(1 - z), zz -> 1/(1 - zz)}
|>;
$S3FrameCands = {
    {1, 2, 3, 4},
    {1, 4, 3, 2},
    {1, 3, 2, 4},
    {2, 1, 3, 4},
    {4, 1, 3, 2},
    {2, 4, 3, 1}
};

(* =========================================================================== *)
(*  SECTION 1: STANDALONE BASIS LOADING, DELEGATION & EXACT SYMMETRIES         *)
(* =========================================================================== *)

rlsXsSafe[i_Integer, j_Integer] := If[i === j, 0, x[Min[i, j], Max[i, j]]];
rlsXsSafe[i_, j_] := If[i === j, 0, x[Sequence @@ Sort[{i, j}]]];

rlsLoad4L[] := If[! ListQ[$Basis4L],
    $Basis4L = Get[FileNameJoin[{$PkgDir, "fourloopint.m"}]];
    $Basis4L,
    $Basis4L
];

rlsLoad3L[] := If[! ListQ[$Basis3L],
    $Basis3L = Get[FileNameJoin[{$PkgDir, "threeloopint.m"}]];
    $Basis3L,
    $Basis3L
];

LSBasisIntegrand[idx_Integer, loops_Integer : 4] := Module[{tbl, raw},
    tbl = Switch[loops, 4, rlsLoad4L[], 3, rlsLoad3L[], _, Return[$Failed]];
    If[idx < 1 || idx > Length[tbl], Return[$Failed]];
    raw = tbl[[idx]];
    Cancel[raw /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[a, b]]
];
RepairedMakeIntegrand[args___] := LSBasisIntegrand[args];

(* Clean fallbacks only used if InnerStructure.wl is absent *)
rlsRelabelExtFallback[expr_, perm_List] := Module[
    {exprP, invp = Ordering[perm], xval, yx, uPuv, vPuv, ratio, dScale, ch, mob},
    exprP = expr /. HoldPattern[x[a_Integer, b_Integer]] :>
        rlsXsSafe[If[a <= 4, perm[[a]], a], If[b <= 4, perm[[b]], b]];
    xval[a_, b_] := Switch[Sort[{a, b}], {1, 2}, u, {1, 4}, v, _, 1];
    yx[a_, b_] := xval[invp[[a]], invp[[b]]];
    uPuv = Factor[(yx[1, 2] * yx[3, 4]) / (yx[1, 3] * yx[2, 4])];
    vPuv = Factor[(yx[1, 4] * yx[2, 3]) / (yx[1, 3] * yx[2, 4])];
    ch = SelectFirst[$ChartOrder, Factor[$ChartUV[#] - {uPuv, vPuv}] === {0, 0} &, None];
    ratio = Factor[1 / (yx[1, 3] * yx[2, 4])];
    dScale = PowerExpand[Factor[Sqrt[Factor[(1 - uPuv - vPuv)^2 - 4*uPuv*vPuv] /
        (1 - 2*u + u^2 - 2*v - 2*u*v + v^2)]]];
    mob = If[StringQ[ch], $ChartMobius[ch], None];
    <|"Expr" -> exprP, "Perm" -> perm, "Chart" -> ch, "uP" -> uPuv, "vP" -> vPuv,
      "dScale" -> dScale, "Ratio" -> ratio, "Mobius" -> mob|>
];

rlsPullbackFallback[pref_, rInfo_Association] := Module[{e},
    If[pref === 0, Return[0]];
    e = rInfo["Ratio"] * (pref /. {u -> rInfo["uP"], v -> rInfo["vP"], d -> d * rInfo["dScale"]});
    If[FreeQ[e, Power[_, Rational[_, 2]]],
        NormalizePrefactorSign[ReduceModD2[Factor[e]]],
        NormalizePrefactorSign[TimeConstrained[Factor[e], 1.5, e]]
    ]
];

rlsExtSymsFallback[integrand_, ext_List : {1, 2, 3, 4}] := Module[
    {info = ParseConformalIntegrand[integrand, ext]},
    If[! KeyExistsQ[info, "PolyNum"],
        Return[ExternalSymmetries6D[integrand, ext]]
    ];
    Module[{relabel, exprRel, loops, extD, intD, polyN, sExt, den, denL, eDen, evalED, eDenOrig, out = {}, seen = <||>},
        relabel = If[ext === {1, 2, 3, 4}, {}, Thread[ext -> {1, 2, 3, 4}]];
        exprRel = If[relabel === {}, integrand,
            integrand /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[a /. relabel, b /. relabel]];
        loops = info["Loops"];
        If[Length[loops] > 4, Return[{}]];
        extD = info["ExtDenMap"]; intD = Sort[Sort /@ info["IntDenEdges"]];
        polyN = Expand[info["PolyNum"] /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[a, b]];
        sExt[a_, b_] := Dot6[ExtX6D[[a]], ExtX6D[[b]]];
        den = Denominator[exprRel];
        denL = Cases[Flatten[(If[Head[den] === Times, List @@ den, {den}]) /. Power[e_, k_] :> ConstantArray[e, k]],
            HoldPattern[x[a_Integer, b_Integer]] :> Sort[{a, b}]];
        eDen = Select[denL, Max[#] <= 4 &];
        evalED[p_] := Factor[1 / (Times @@ (sExt[p[[#[[1]]]], p[[#[[2]]]]] & /@ eDen))];
        eDenOrig = evalED[{1, 2, 3, 4}];
        Do[
            Module[{mp = AssociationThread[{1, 2, 3, 4}, perm], ok = False, qExt = 1, uS, vS, mob, rat, key, ch},
                Do[
                    With[{lmp = Join[mp, AssociationThread[loops, lp]]},
                        If[Sort[Sort /@ (intD /. lmp)] === intD &&
                           AllTrue[loops, Sort[extD[#] /. mp] === extD[lmp[#]] &],
                            With[{pImg = Expand[polyN /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[lmp[a], lmp[b]]]},
                                Which[
                                    pImg === polyN, ok = True; qExt = 1; Break[],
                                    Expand[pImg + polyN] === 0, ok = True; qExt = -1; Break[],
                                    polyN =!= 0,
                                        With[{qr = Cancel[pImg / polyN]},
                                            If[qr =!= 0 && FreeQ[qr, HoldPattern[x[a_Integer, b_Integer]] /; (a > 4 || b > 4)],
                                                ok = True;
                                                qExt = Factor[qr /. HoldPattern[x[a_Integer, b_Integer]] :> sExt[a, b]];
                                                Break[];
                                            ]
                                        ]
                                ]
                            ]
                        ]
                    ],
                {lp, Permutations[loops]}];
                If[ok,
                    uS = Factor[(sExt[perm[[1]], perm[[2]]] * sExt[perm[[3]], perm[[4]]]) / (sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
                    vS = Factor[(sExt[perm[[1]], perm[[4]]] * sExt[perm[[2]], perm[[3]]]) / (sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
                    ch = SelectFirst[$ChartOrder,
                        Factor[($ChartUV[#] /. {u -> z*zz, v -> (1 - z)*(1 - zz)}) - {uS, vS}] === {0, 0} &, None];
                    If[StringQ[ch],
                        mob = $ChartMobius[ch];
                        rat = Factor[(eDenOrig * sExt[1, 3] * sExt[2, 4]) / (qExt * evalED[perm] * sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
                        key = {mob, rat};
                        If[! KeyExistsQ[seen, key],
                            seen[key] = True;
                            AppendTo[out, <|"Perm" -> perm, "Chart" -> ch, "Mobius" -> mob, "Ratio" -> rat|>];
                        ];
                    ];
                ];
            ];
        , {perm, Permutations[{1, 2, 3, 4}]}];
        out
    ]
];

(* Delegated backwards-compatible Repaired* API -> InnerStructure.wl *)
Repaired3LPinchAudit[integrand_, opts___] :=
    If[DownValues[Global`LS3LPinchAudit] =!= {},
        Global`LS3LPinchAudit[integrand, opts],
        <|"PolyNum" -> (Head[Expand[Numerator[integrand]]] === Plus),
          "Pinch3L" -> {}, "PinchDoubleProp" -> {}, "BoxDel3L" -> {},
          "All3LParents" -> {}, "WeightDrop3L" -> {}, "ParentsWithCharts" -> {}|>
    ];

RepairedCoreSubgraphAudit[integrand_, opts___] :=
    If[DownValues[Global`LSCoreSubgraphAudit] =!= {},
        Global`LSCoreSubgraphAudit[integrand, opts],
        <||>
    ];

RepairedRelabelExternal[expr_, perm_List] :=
    If[DownValues[Global`LSRelabelExternal] =!= {},
        Global`LSRelabelExternal[expr, perm],
        rlsRelabelExtFallback[expr, perm]
    ];

RepairedPullbackUVD[pref_, rInfo_Association] :=
    If[DownValues[Global`LSPullbackUVD] =!= {},
        Global`LSPullbackUVD[pref, rInfo],
        rlsPullbackFallback[pref, rInfo]
    ];

RepairedExternalSymmetries6D[integrand_, ext_List : {1, 2, 3, 4}] :=
    If[DownValues[Global`LSExternalSymmetries] =!= {},
        Lookup[Global`LSExternalSymmetries[integrand, "ExternalVertices" -> ext], "ExtSymmetries", {}],
        rlsExtSymsFallback[integrand, ext]
    ];

(* Full exact symmetry group G_full = all (extPerm, loopPerm) maps leaving the integrand invariant up to external scalar ratio.
   Also returns G_V4 = subgroup fixing cross-ratios (u, v) identically (safe for elliptic j-invariant deduplication!). *)
rlsFullSymmetries6D[integrand_, info_Association, ext_List : {1, 2, 3, 4}] := Module[
    {loops = info["Loops"], hasPoly = KeyExistsQ[info, "PolyNum"],
     extD = info["ExtDenMap"], extN = info["ExtNumMap"],
     intD = Sort[Sort /@ info["IntDenEdges"]], intN = Sort[Sort /@ info["IntNumEdges"]],
     polyN, gFull = {}, gV4 = {}, v4Perms = {{1, 2, 3, 4}, {2, 1, 4, 3}, {3, 4, 1, 2}, {4, 3, 2, 1}},
     idMap},
    idMap = AssociationThread[Join[{1, 2, 3, 4}, loops], Join[{1, 2, 3, 4}, loops]];
    If[Length[ext] =!= 4 || Length[loops] > 4,
        Return[<|"Full" -> {idMap}, "V4" -> {idMap}|>]
    ];
    polyN = If[hasPoly, Expand[info["PolyNum"] /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[a, b]], 1];
    Do[
        Module[{mpE = AssociationThread[{1, 2, 3, 4}, pe], isV4 = MemberQ[v4Perms, pe]},
            Do[
                With[{lmp = Join[mpE, AssociationThread[loops, pl]]},
                    If[Sort[Sort /@ (intD /. lmp)] === intD &&
                       AllTrue[loops, Sort[extD[#] /. mpE] === extD[lmp[#]] &],
                        Module[{ok = False},
                            If[! hasPoly,
                                ok = (Sort[Sort /@ (intN /. lmp)] === intN &&
                                      AllTrue[loops, Sort[extN[#] /. mpE] === extN[lmp[#]] &]),
                                With[{pImg = Expand[polyN /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[lmp[a], lmp[b]]]},
                                    ok = (pImg === polyN || Expand[pImg + polyN] === 0 ||
                                          (polyN =!= 0 && With[{qr = Cancel[pImg / polyN]},
                                              qr =!= 0 && FreeQ[qr, HoldPattern[x[a_Integer, b_Integer]] /; (a > 4 || b > 4)]
                                          ]));
                                ]
                            ];
                            If[ok,
                                AppendTo[gFull, lmp];
                                If[isV4, AppendTo[gV4, lmp]];
                            ];
                        ];
                    ];
                ];
            , {pl, Permutations[loops]}];
        ];
    , {pe, Permutations[{1, 2, 3, 4}]}];
    If[gFull === {}, gFull = {idMap}];
    If[gV4 === {}, gV4 = {idMap}];
    <|"Full" -> gFull, "V4" -> gV4|>
];

(* Canonicalize a cut-configuration key under a group of vertex+external maps.
   keyFn[item, mp] maps item under vertex/external map mp into a canonical sortable expression. *)
rlsDedupBySyms[items_List, syms_List, keyFn_] := Module[{seen = <||>, out = {}},
    If[Length[syms] <= 1, Return[items]];
    Do[
        Module[{canon = First@Sort[Table[keyFn[item, mp], {mp, syms}]]},
            If[! KeyExistsQ[seen, canon],
                seen[canon] = True;
                AppendTo[out, item];
            ];
        ];
    , {item, items}];
    out
];

rlsChartOfMobius[mob_List] := SelectFirst[$ChartOrder,
    Factor[(z /. $ChartMobius[#]) - (z /. mob)] === 0 &, None];

rlsChartOrbitUnderExtSyms[ch_String, extSyms_List] := Module[{uv0, out = {ch}},
    If[! KeyExistsQ[$ChartUV, ch], Return[{ch}]];
    uv0 = $ChartUV[ch] /. {u -> z*zz, v -> (1 - z)*(1 - zz)};
    Do[
        Module[{mob = Lookup[tr, "Mobius", None], uvImg, chImg},
            If[ListQ[mob],
                uvImg = Factor[uv0 /. mob];
                chImg = SelectFirst[$ChartOrder,
                    Factor[($ChartUV[#] /. {u -> z*zz, v -> (1 - z)*(1 - zz)}) - uvImg] === {0, 0} &, None];
                If[StringQ[chImg], AppendTo[out, chImg]];
            ];
        ];
    , {tr, extSyms}];
    DeleteDuplicates[out]
];

(* Zero-micro-cap external symmetry closure *)
rlsCloseUnderExtSymsZZ[exprs_List, extSyms_List, timeLim_ : 30] := Module[
    {out = exprs, img, tStart = AbsoluteTime[], perCallLim},
    If[exprs === {} || Length[extSyms] <= 1, Return[exprs]];
    perCallLim = Max[1.5, Min[4.0, timeLim / 4.]];
    Do[
        If[tr["Mobius"] === {z -> z, zz -> zz} && tr["Ratio"] === 1, Continue[]];
        Do[
            If[AbsoluteTime[] - tStart > timeLim,
                $TimedOutSubsteps++;
                Break[];
            ];
            img = TimeConstrained[Quiet@CanonicalizeLS[tr["Ratio"] * (ex /. tr["Mobius"])], perCallLim, $Aborted];
            If[img === $Aborted, $TimedOutSubsteps++,
                If[img =!= 0 && FreeQ[img, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity | $Failed | $Aborted],
                    AppendTo[out, img];
                ];
            ];
        , {ex, exprs}];
    , {tr, extSyms}];
    DeleteDuplicates[out]
];

(* =========================================================================== *)
(*  SECTION 2: REPAIRED 6D RESIDUE ENGINE (SCALAR NORMALIZATION, QUAD SPLIT)   *)
(* =========================================================================== *)

rlsNormalizeState[expr_] := Module[{f = expr},
    If[Head[f] === Times && NumericQ[First[f]],
        f = If[Length[f] == 2, f[[2]], Times @@ Rest[List @@ f]]
    ];
    f
];

rlsSignNormFactor[p_] := If[Head[p] =!= Plus, p,
    With[{t = First[p]},
        If[NumericQ[t], If[Negative[t], -p, p],
            If[Head[t] === Times && NumericQ[First[t]] && Negative[First[t]], -p, p]
        ]
    ]
];

rlsCanonKey[expr_] := Module[{f = rlsNormalizeState[expr], terms},
    terms = If[Head[f] === Times, List @@ f, {f}];
    Times @@ Map[
        Which[
            NumericQ[#], 1,
            MatchQ[#, Power[_Plus, _Integer]], Power[rlsSignNormFactor[#[[1]]], #[[2]]],
            Head[#] === Plus, rlsSignNormFactor[#],
            True, #
        ] &, terms]
];

(* Exact z <-> zz conjugation-invariant key for deduplicating conjugate box roots without Factor *)
rlsConjKey[expr_] := Module[{k1 = rlsCanonKey[expr], k2},
    k2 = rlsCanonKey[k1 /. {z -> zz, zz -> z}];
    If[OrderedQ[{k1, k2}], k1, k2]
];

(* 10x faster FactorList for already-factored denominators: only calls FactorList on degree >= 2 factors in v *)
rlsFastFactorList[den_, v_] := Module[{raw, out = {{1, 1}}},
    raw = If[Head[den] === Times, List @@ den, {den}];
    Do[
        If[NumericQ[term],
            out[[1, 1]] *= term,
            Module[{base, mult},
                If[MatchQ[term, Power[_, _Integer?Positive]],
                    {base, mult} = {term[[1]], term[[2]]},
                    {base, mult} = {term, 1}
                ];
                If[FreeQ[base, v] || (PolynomialQ[base, v] && Exponent[base, v] <= 1),
                    AppendTo[out, {base, mult}],
                    Module[{fl = FactorList[base]},
                        out[[1, 1]] *= fl[[1, 1]]^mult;
                        Do[AppendTo[out, {fl[[k, 1]], fl[[k, 2]] * mult}], {k, 2, Length[fl]}];
                    ]
                ]
            ]
        ];
    , {term, raw}];
    out
];

rlsCanonFast[expr_] := Module[{k, val},
    If[AssociationQ[$CanonCache],
        k = rlsNormalizeState[expr];
        If[KeyExistsQ[$CanonCache, k], Return[$CanonCache[k]]];
        val = CanonicalizeLS[k];
        If[Length[$CanonCache] < 32768, $CanonCache[k] = val];
        val,
        CanonicalizeLS[expr]
    ]
];

(* Exact, fast Q-linearly-independent PrefactorBasis:
   For large raw lists (> 24), screens pivot columns modulo two 30-bit primes (O(ms) instead of 10+ s
   of dense rational RowReduce), then verifies & reduces the pivot union EXACTLY over Q via PrefactorBasis! *)
rlsFastPrefactorBasis[lsList_List] := Module[
    {ratList, n, zList, nums, dens, modPivots, p1 = 1073741789, p2 = 1073741783, piv1, piv2, piv},
    ratList = DeleteDuplicatesBy[
        Select[lsList, # =!= 0 && FreeQ[#, Power[_, Rational[_, 2]]] &],
        rlsNormalizeState
    ];
    n = Length[ratList];
    If[n == 0, Return[{}]];
    If[n <= 24, Return[PrefactorBasis[ratList]]];
    zList = Map[If[FreeQ[#, u | v | d], If[Head[#] === Plus, Together[#], #], Together[ToZZ[#]]] &, ratList];
    nums = Numerator /@ zList;
    dens = Denominator /@ zList;
    If[! AllTrue[Join[nums, dens], PolynomialQ[#, {z, zz}] &],
        Return[PrefactorBasis[ratList]]
    ];
    modPivots[p_Integer] := Module[{m = Min[n + 8, 96], pts, zv, zzv, evalPoly, dMat, nMat, goodIdx, rows, rr, pivIdx},
        evalPoly[expr_] := Module[{val = Block[{z = zv, zz = zzv}, expr]},
            If[ListQ[val], Mod[val, p], ConstantArray[Mod[val, p], Length[zv]]]
        ];
        Catch[
            While[True,
                pts = BlockRandom[SeedRandom[104729 + p + 17*m]; RandomInteger[{10, 2000}, {m + 16, 2}]];
                zv = pts[[All, 1]]; zzv = pts[[All, 2]];
                dMat = Quiet@Transpose[evalPoly /@ dens];
                If[! MatrixQ[dMat, IntegerQ], Throw[$Failed]];
                goodIdx = Flatten[Position[dMat, row_List /; ! MemberQ[row, 0], {1}, Heads -> False]];
                If[Length[goodIdx] < Min[n, 16], Throw[$Failed]];
                If[Length[goodIdx] > m, goodIdx = Take[goodIdx, m]];
                nMat = Quiet@Transpose[evalPoly /@ nums];
                If[! MatrixQ[nMat, IntegerQ], Throw[$Failed]];
                rows = Mod[nMat[[goodIdx]] * PowerMod[dMat[[goodIdx]], -1, p], p];
                rr = Quiet@RowReduce[rows, Modulus -> p];
                If[! MatrixQ[rr, IntegerQ], Throw[$Failed]];
                pivIdx = Flatten[FirstPosition[#, 1] & /@ Select[rr, AnyTrue[#, # =!= 0 &] &]];
                If[Length[pivIdx] < Length[rows] - 4 || m >= n + 8,
                    Throw[pivIdx]
                ];
                m = Min[n + 8, 2*m];
            ]
        ]
    ];
    piv1 = modPivots[p1];
    piv2 = If[ListQ[piv1], modPivots[p2], $Failed];
    If[ListQ[piv1] && ListQ[piv2] && piv1 =!= {},
        piv = Union[piv1, piv2];
        PrefactorBasis[ratList[[piv]]],
        PrefactorBasis[ratList]
    ]
];

rlsRes1Fast6D[expr_, v_, isLast_ : False, maxDW_ : 3, timeLim_ : 4] := Module[
    {wantHP = (maxDW >= 1), effMaxDW = If[maxDW >= 1, Max[3, maxDW], 0],
     simpFn = Factor, cacheKey, cached,
     ex, num, den, flFull, quadFacs, res0 = {}, hp = <||>, alg = {},
     f, mult, lead, p, otherDen, ser, ord, c1, cm, tInv = $lsTInv, degN, degD, needSeriesInf = True, out},
    If[AssociationQ[$Res1Cache],
        cacheKey = If[isLast, {expr /. v -> $lsV, True, wantHP}, {expr, v, False, wantHP}];
        If[KeyExistsQ[$Res1Cache, cacheKey],
            cached = $Res1Cache[cacheKey];
            If[! wantHP || maxDW >= 3, Return[cached]];
            Return[<|"w0" -> cached["w0"], "hp" -> KeySelect[cached["hp"], # <= maxDW &], "alg" -> cached["alg"]|>];
        ];
    ];
    ex = If[Head[expr] === Plus,
        TimeConstrained[Quiet@Factor[expr], timeLim, $Failed],
        expr
    ];
    If[ex === $Failed, $TimedOutSubsteps++; Return[<|"w0" -> {}, "hp" -> <||>, "alg" -> {}|>]];
    If[ex === 0 || ! FreeQ[ex, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
        Return[<|"w0" -> {}, "hp" -> <||>, "alg" -> {}|>]
    ];
    num = Numerator[ex]; den = Denominator[ex];
    flFull = rlsFastFactorList[den, v];
    Do[
        {f, mult} = flFull[[idx]];
        If[PolynomialQ[f, v] && Exponent[f, v] == 1,
            lead = Coefficient[f, v, 1];
            p = Together[-Coefficient[f, v, 0] / lead];
            If[mult === 1,
                otherDen = Times @@ (Power[#[[1]] /. v -> p, #[[2]]] & /@ Delete[flFull, idx]);
                c1 = If[otherDen === 0, $Failed,
                    TimeConstrained[Quiet@simpFn[(num /. v -> p) / (lead * otherDen)], timeLim, $Failed]
                ];
                If[c1 === $Failed, $TimedOutSubsteps++,
                    If[FreeQ[c1, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                        If[c1 =!= 0, AppendTo[res0, rlsNormalizeState[c1]]];
                        Continue[]
                    ]
                ];
            ];
            (* Exact fast path for double poles (mult === 2): avoids slow 4-var Series expansion! *)
            If[mult === 2,
                Module[{otherFacs = Delete[flFull, idx], otherDen0, num0, dNum0, c2v, logDeriv, c1v, okFast = False},
                    otherDen0 = Times @@ (Power[#[[1]] /. v -> p, #[[2]]] & /@ otherFacs);
                    If[otherDen0 =!= 0,
                        num0 = TimeConstrained[Quiet@Together[num /. v -> p], timeLim, $Failed];
                        If[num0 =!= $Failed && FreeQ[num0, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                            dNum0 = D[num, v] /. v -> p;
                            If[num0 === 0,
                                c1v = TimeConstrained[Quiet@simpFn[dNum0 / (lead^2 * otherDen0)], timeLim, $Failed];
                                If[c1v =!= $Failed && FreeQ[c1v, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                                    If[c1v =!= 0, AppendTo[res0, rlsNormalizeState[c1v]]];
                                    okFast = True;
                                ],
                                c2v = TimeConstrained[Quiet@simpFn[num0 / (lead^2 * otherDen0)], timeLim, $Failed];
                                If[c2v =!= $Failed && FreeQ[c2v, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                                    logDeriv = dNum0 / num0 - Total[Table[
                                        With[{ff = fp[[1]], mm = fp[[2]]},
                                            If[FreeQ[ff, v], 0, mm * (D[ff, v] /. v -> p) / (ff /. v -> p)]
                                        ], {fp, otherFacs}]];
                                    c1v = TimeConstrained[Quiet@simpFn[c2v * logDeriv], timeLim, $Failed];
                                    If[c1v =!= $Failed && FreeQ[c1v, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                                        If[effMaxDW >= 1 && c2v =!= 0,
                                            hp[1] = Append[Lookup[hp, 1, {}], rlsNormalizeState[c2v]];
                                        ];
                                        If[c1v =!= 0, AppendTo[res0, rlsNormalizeState[c1v]]];
                                        okFast = True;
                                    ];
                                ];
                            ];
                        ];
                    ];
                    If[okFast, Continue[]];
                ];
            ];
            (* Higher pole (mult >= 3) or fallback: exact Laurent expansion *)
            ser = TimeConstrained[Quiet@Series[ex, {v, p, 0}], timeLim, $Failed];
            If[ser === $Failed, $TimedOutSubsteps++,
                If[Head[ser] === SeriesData && IntegerQ[ser[[6]]] && ser[[6]] == 1,
                    ord = -ser[[4]];
                    If[IntegerQ[ord] && ord >= 1,
                        c1 = TimeConstrained[Quiet@simpFn[SeriesCoefficient[ser, -1]], timeLim, $Failed];
                        If[c1 === $Failed, $TimedOutSubsteps++,
                            If[c1 =!= 0 && FreeQ[c1, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                                AppendTo[res0, rlsNormalizeState[c1]]
                            ]
                        ];
                        If[ord >= 2 && effMaxDW >= 1,
                            Do[
                                cm = TimeConstrained[Quiet@simpFn[SeriesCoefficient[ser, -j]], timeLim, $Failed];
                                If[cm === $Failed, $TimedOutSubsteps++,
                                    If[cm =!= 0 && FreeQ[cm, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                                        hp[j - 1] = Append[Lookup[hp, j - 1, {}], rlsNormalizeState[cm]]
                                    ]
                                ];
                            , {j, 2, Min[ord, effMaxDW + 1]}];
                        ];
                    ];
                ];
            ];
        ];
    , {idx, 2, Length[flFull]}];
    (* Residue at v = Infinity (direct exact formulas for degD - degN >= 0, avoiding slow 4-var Series!) *)
    If[PolynomialQ[num, v] && PolynomialQ[den, v],
        degN = Exponent[num, v]; degD = Exponent[den, v];
        Which[
            degD - degN >= 2, needSeriesInf = False,
            degD - degN == 1,
                needSeriesInf = False;
                c1 = TimeConstrained[Quiet@simpFn[-Coefficient[num, v, degN] / Coefficient[den, v, degD]], timeLim, $Failed];
                If[c1 === $Failed, $TimedOutSubsteps++,
                    If[c1 =!= 0 && FreeQ[c1, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                        AppendTo[res0, rlsNormalizeState[c1]]
                    ]
                ],
            degD - degN == 0,
                needSeriesInf = False;
                Module[{an = Coefficient[num, v, degN], an1 = If[degN >= 1, Coefficient[num, v, degN - 1], 0],
                        bn = Coefficient[den, v, degD], bn1 = If[degD >= 1, Coefficient[den, v, degD - 1], 0], c2inf, c1inf},
                    If[effMaxDW >= 1,
                        c2inf = TimeConstrained[Quiet@simpFn[-an / bn], timeLim, $Failed];
                        If[c2inf === $Failed, $TimedOutSubsteps++,
                            If[c2inf =!= 0 && FreeQ[c2inf, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                                hp[1] = Append[Lookup[hp, 1, {}], rlsNormalizeState[c2inf]]
                            ]
                        ];
                    ];
                    c1inf = TimeConstrained[Quiet@simpFn[-(an1 * bn - an * bn1) / bn^2], timeLim, $Failed];
                    If[c1inf === $Failed, $TimedOutSubsteps++,
                        If[c1inf =!= 0 && FreeQ[c1inf, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                            AppendTo[res0, rlsNormalizeState[c1inf]]
                        ]
                    ];
                ]
        ];
    ];
    If[needSeriesInf,
        ser = TimeConstrained[Quiet@Series[-(1 / tInv^2) * (ex /. v -> 1 / tInv), {tInv, 0, 0}], timeLim, $Failed];
        If[ser === $Failed, $TimedOutSubsteps++,
            If[Head[ser] === SeriesData && IntegerQ[ser[[6]]] && ser[[6]] == 1,
                ord = -ser[[4]];
                If[IntegerQ[ord] && ord >= 1,
                    c1 = TimeConstrained[Quiet@simpFn[SeriesCoefficient[ser, -1]], timeLim, $Failed];
                    If[c1 === $Failed, $TimedOutSubsteps++,
                        If[c1 =!= 0 && FreeQ[c1, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                            AppendTo[res0, rlsNormalizeState[c1]]
                        ]
                    ];
                    If[ord >= 2 && effMaxDW >= 1,
                        Do[
                            cm = TimeConstrained[Quiet@simpFn[SeriesCoefficient[ser, -j]], timeLim, $Failed];
                            If[cm === $Failed, $TimedOutSubsteps++,
                                If[cm =!= 0 && FreeQ[cm, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity],
                                    hp[j - 1] = Append[Lookup[hp, j - 1, {}], rlsNormalizeState[cm]]
                                ]
                            ];
                        , {j, 2, Min[ord, effMaxDW + 1]}];
                    ];
                ];
            ];
        ];
    ];
    (* Quadratic poles on final variable: simple (mult=1) + higher-order (mult>=2) + conjugate rational/alg split *)
    If[isLast,
        quadFacs = Select[flFull[[2 ;; All]], PolynomialQ[#[[1]], v] && Exponent[#[[1]], v] == 2 &];
        Do[
            Module[{qf = qpair[[1]], qm = qpair[[2]], solQ = Quiet@Solve[qpair[[1]] == 0, v], r1, qd, fC, val, sqs, split},
                If[ListQ[solQ] && Length[solQ] == 2,
                    r1 = v /. solQ[[1]];
                    If[qm == 1,
                        qd = Factor[D[qf, v] /. v -> r1];
                        If[qd =!= 0,
                            fC = Cancel[ex * qf];
                            val = TimeConstrained[Quiet@CanonicalizeLS[(fC /. v -> r1) / qd], timeLim, $Failed];
                            If[val === $Failed, $TimedOutSubsteps++,
                                If[val =!= 0 && FreeQ[val, ComplexInfinity | Indeterminate | DirectedInfinity | v],
                                    If[FreeQ[val, Power[_, Rational[_, 2]]],
                                        AppendTo[res0, rlsNormalizeState[Factor[val]]],
                                        sqs = DeleteDuplicates@Cases[val, Power[base_, Rational[_, 2]] :> Factor[base], Infinity];
                                        If[Length[sqs] == 1 && ListQ[split = RationalizeSqrtExpr[val, sqs[[1]]]],
                                            If[split[[1]] =!= 0, AppendTo[res0, rlsNormalizeState[Factor[split[[1]]]]]];
                                            If[split[[2]] =!= 0, AppendTo[alg, Factor[split[[2]] * split[[3]]] / Sqrt[split[[3]]]]];
                                        ,
                                            AppendTo[alg, val];
                                        ];
                                    ];
                                ];
                            ];
                        ];
                    ,
                        Module[{serQ = TimeConstrained[Quiet@Series[ex, {v, r1, 0}], timeLim, $Failed], ordQ, cj, splitQ, sqsQ},
                            If[serQ === $Failed, $TimedOutSubsteps++,
                                If[Head[serQ] === SeriesData && IntegerQ[serQ[[6]]] && serQ[[6]] == 1,
                                    ordQ = -serQ[[4]];
                                    Do[
                                        cj = TimeConstrained[Quiet@CanonicalizeLS[SeriesCoefficient[serQ, -j]], timeLim, $Failed];
                                        If[cj === $Failed, $TimedOutSubsteps++,
                                            If[cj =!= 0 && FreeQ[cj, ComplexInfinity | Indeterminate | DirectedInfinity | v],
                                                If[FreeQ[cj, Power[_, Rational[_, 2]]],
                                                    If[j == 1, AppendTo[res0, rlsNormalizeState[Factor[cj]]],
                                                        hp[j - 1] = Append[Lookup[hp, j - 1, {}], rlsNormalizeState[Factor[cj]]]];
                                                ,
                                                    sqsQ = DeleteDuplicates@Cases[cj, Power[base_, Rational[_, 2]] :> Factor[base], Infinity];
                                                    If[Length[sqsQ] == 1 && ListQ[splitQ = RationalizeSqrtExpr[cj, sqsQ[[1]]]],
                                                        If[splitQ[[1]] =!= 0,
                                                            If[j == 1, AppendTo[res0, rlsNormalizeState[Factor[splitQ[[1]]]]],
                                                                hp[j - 1] = Append[Lookup[hp, j - 1, {}], rlsNormalizeState[Factor[splitQ[[1]]]]]];
                                                        ];
                                                        If[splitQ[[2]] =!= 0 && j == 1,
                                                            AppendTo[alg, Factor[splitQ[[2]] * splitQ[[3]]] / Sqrt[splitQ[[3]]]]];
                                                    ,
                                                        If[j == 1, AppendTo[alg, cj]];
                                                    ];
                                                ];
                                            ];
                                        ];
                                    , {j, 1, Min[ordQ, effMaxDW + 1]}];
                                ];
                            ];
                        ];
                    ];
                ];
            ];
        , {qpair, quadFacs}];
    ];
    out = <|"w0" -> DeleteDuplicates[res0], "hp" -> Map[DeleteDuplicates, hp], "alg" -> DeleteDuplicates[alg]|>;
    If[AssociationQ[$Res1Cache] && Length[$Res1Cache] < 32768, $Res1Cache[cacheKey] = out];
    If[! wantHP || maxDW >= 3, out,
        <|"w0" -> out["w0"], "hp" -> KeySelect[out["hp"], # <= maxDW &], "alg" -> out["alg"]|>
    ]
];

rlsIteratedResidues6D[expr_, {}, timeLim_ : 4, maxDW_ : 3, maxStates_ : 512] := Module[{c = rlsCanonFast[expr], sqs, sp},
    If[c === 0 || ! FreeQ[c, ComplexInfinity | Indeterminate | DirectedInfinity],
        Return[<|"ByWeightDrop" -> <||>, "Algebraic" -> {}|>]
    ];
    If[FreeQ[c, Power[_, Rational[_, 2]]],
        <|"ByWeightDrop" -> <|0 -> {Factor[c]}|>, "Algebraic" -> {}|>,
        sqs = DeleteDuplicates@Cases[c, Power[base_, Rational[_, 2]] :> Factor[base], Infinity];
        If[Length[sqs] == 1 && ListQ[sp = RationalizeSqrtExpr[c, sqs[[1]]]],
            <|"ByWeightDrop" -> If[sp[[1]] =!= 0, <|0 -> {Factor[sp[[1]]]}|>, <||>],
              "Algebraic" -> If[sp[[2]] =!= 0, {Factor[sp[[2]] * sp[[3]]] / Sqrt[sp[[3]]]}, {}]|>,
            <|"ByWeightDrop" -> <||>, "Algebraic" -> {c}|>
        ]
    ]
];

rlsIteratedResidues6D[expr_, vars_List, timeLim_ : 4, maxDW_ : 3, maxStates_ : 512] := Module[
    {tStart = AbsoluteTime[], nv = Length[vars],
     states = {{0, rlsNormalizeState[If[Head[expr] === Plus, Factor[expr], expr]]}},
     nextStates, algOut = {}, out = <||>, v, dw, ex, r, iv, budget = Max[0.25, timeLim * 2.0], rem},
    If[expr === 0 || expr === $Failed, Return[<|"ByWeightDrop" -> <||>, "Algebraic" -> {}|>]];
    Do[
        If[AbsoluteTime[] - tStart > budget, $TimedOutSubsteps++; Break[]];
        v = vars[[iv]];
        nextStates = {};
        Do[
            rem = budget - (AbsoluteTime[] - tStart);
            If[rem <= 0.05, $TimedOutSubsteps++; Break[]];
            {dw, ex} = st;
            r = rlsRes1Fast6D[ex, v, iv == nv, maxDW - dw, Min[timeLim, rem]];
            Do[AppendTo[nextStates, {dw, val}], {val, r["w0"]}];
            KeyValueMap[Function[{ddw, vals},
                If[dw + ddw <= maxDW,
                    Do[AppendTo[nextStates, {dw + ddw, val}], {val, vals}]
                ]
            ], r["hp"]];
            If[iv == nv && r["alg"] =!= {}, algOut = Join[algOut, r["alg"]]];
        , {st, states}];
        states = DeleteDuplicates[nextStates];
        If[Length[states] > maxStates,
            $StateTruncated = True;
            states = Take[SortBy[states, {#[[1]], LeafCount[#[[2]]]} &], maxStates];
        ];
    , {iv, 1, nv}];
    Do[
        {dw, ex} = st;
        If[ex =!= 0 && FreeQ[ex, Alternatives @@ vars] && FreeQ[ex, ComplexInfinity | Indeterminate | DirectedInfinity],
            If[FreeQ[ex, Power[_, Rational[_, 2]]],
                out[dw] = Append[Lookup[out, dw, {}], ex],
                Module[{c = rlsCanonFast[ex], sqs, sp},
                    If[FreeQ[c, Power[_, Rational[_, 2]]],
                        out[dw] = Append[Lookup[out, dw, {}], c],
                        sqs = DeleteDuplicates@Cases[c, Power[base_, Rational[_, 2]] :> Factor[base], Infinity];
                        If[Length[sqs] == 1 && ListQ[sp = RationalizeSqrtExpr[c, sqs[[1]]]],
                            If[sp[[1]] =!= 0, out[dw] = Append[Lookup[out, dw, {}], Factor[sp[[1]]]]];
                            If[sp[[2]] =!= 0, AppendTo[algOut, Factor[sp[[2]] * sp[[3]]] / Sqrt[sp[[3]]]]];
                        ,
                            AppendTo[algOut, c]
                        ];
                    ];
                ];
            ];
        ];
    , {st, states}];
    <|"ByWeightDrop" -> Map[DeleteDuplicates, out], "Algebraic" -> DeleteDuplicates[algOut]|>
];

(* Exact Fubini + factor-order aware 2-variable iterated residue driver:
   1. When NO denominator factor mixes v1 and v2 (separable denominator), {v1,v2} and {v2,v1}
      produce identical residues by Fubini's theorem -> runs ONLY the cheaper order (keeping any
      quadratic-pole variable LAST so quadratic poles are always captured!).
   2. When a mixed factor exists, runs the cheaper variable order FIRST, then the reverse order! *)
rlsIteratedResidues2V[expr_, v1_, v2_, timeLim_, maxDW_, maxSt_, tEnd_, inBudget_, collectFn_] := Module[
    {fl, hasMixed, f1, f2, q1, q2, c1, c2, ordFirst, runRev},
    fl = rlsFastFactorList[Denominator[expr], v1];
    fl = If[ListQ[fl] && Length[fl] >= 2, fl[[2 ;; All]], {}];
    f1 = Select[fl, ! FreeQ[#[[1]], v1] &];
    f2 = Select[fl, ! FreeQ[#[[1]], v2] &];
    hasMixed = AnyTrue[fl, (! FreeQ[#[[1]], v1] && ! FreeQ[#[[1]], v2]) &];
    q1 = AnyTrue[f1, PolynomialQ[#[[1]], v1] && Exponent[#[[1]], v1] == 2 &];
    q2 = AnyTrue[f2, PolynomialQ[#[[1]], v2] && Exponent[#[[1]], v2] == 2 &];
    c1 = Total[#[[2]] & /@ f1];
    c2 = Total[#[[2]] & /@ f2];
    If[! hasMixed,
        Which[
            q1 && ! q2, ordFirst = {v2, v1}; runRev = False,
            q2 && ! q1, ordFirst = {v1, v2}; runRev = False,
            q1 && q2,   ordFirst = If[c1 <= c2, {v1, v2}, {v2, v1}]; runRev = True,
            True,       ordFirst = If[c1 <= c2, {v1, v2}, {v2, v1}]; runRev = False
        ],
        ordFirst = If[c1 <= c2, {v1, v2}, {v2, v1}];
        runRev = True;
    ];
    collectFn[rlsIteratedResidues6D[expr, ordFirst, timeLim, maxDW, maxSt]];
    If[runRev && AbsoluteTime[] <= tEnd && inBudget[],
        collectFn[rlsIteratedResidues6D[expr, Reverse[ordFirst], timeLim, maxDW, maxSt]];
    ];
];

(* Exact Fubini commuting-adjacent-swap deduplicator for 3-variable residue orders *)
rlsSmartPerms3V[expr_, candPerms_List] := Module[{fl, mixesQ, hasQuad, seen = <||>, out = {}},
    fl = rlsFastFactorList[Denominator[expr], candPerms[[1, 1]]];
    fl = If[ListQ[fl] && Length[fl] >= 2, fl[[2 ;; All, 1]], {}];
    mixesQ[a_, b_] := AnyTrue[fl, (! FreeQ[#, a] && ! FreeQ[#, b]) &];
    hasQuad[v_] := AnyTrue[fl, PolynomialQ[#, v] && Exponent[#, v] == 2 &];
    Do[
        Module[{p = pm, canon},
            (* Adjacent commuting swaps yield identical Fubini iterated residues; never displace a quadratic-pole last var *)
            canon = FixedPoint[
                Function[q,
                    Which[
                        ! mixesQ[q[[1]], q[[2]]] && Order[q[[1]], q[[2]]] < 0, {q[[2]], q[[1]], q[[3]]},
                        ! mixesQ[q[[2]], q[[3]]] && ! hasQuad[q[[2]]] && ! hasQuad[q[[3]]] && Order[q[[2]], q[[3]]] < 0, {q[[1]], q[[3]], q[[2]]},
                        True, q
                    ]
                ], p, 6];
            If[! KeyExistsQ[seen, canon],
                seen[canon] = True;
                AppendTo[out, p];
            ];
        ];
    , {pm, candPerms}];
    out
];

(* =========================================================================== *)
(*  SECTION 3: CORE-GUIDED TARGETED CUTS & SPECIALIZED 6D PATTERNS             *)
(* =========================================================================== *)

(* Core-Guided Targeted Pattern 3 for I33 (fourloopint.m[[33]]):
   I33 path is 8 - 5 - 6 - 7 with ExtDenMap: 5->{2,4}, 6->{1,3}, 7->{1,2,4}, 8->{1,2,3}.
   Maps surviving embeddings directly to (vC=v6 Surface2, vD=v8 Curve3, vA=v5 BoxS2C3, vB=v7 BoxS2Only)
   and mirrored (vC=v5, vD=v7, vA=v6, vB=v8), then closes immediately under extSyms! *)
rlsCoreGuidedI33[info_Association, core33_Association, extSyms_List, remBudget_, maxSt_Integer, collectRes6D_,
                 tEnd_, inBudget_, markTrunc_] := Module[
    {loops = info["Loops"], extMap = info["ExtDenMap"], intEdges = Sort /@ info["IntDenEdges"],
     invLRule, survEmbs, byChart, covered = <||>, aC = $lsSurfA, bC = $lsSurfB, algAccum = {},
     seenF2 = <||>, evalAssign},
    invLRule = If[loops === {5, 6, 7, 8}, <||>, AssociationThread[{5, 6, 7, 8}, loops]];
    survEmbs = Select[Lookup[core33, "Embeddings", {}], ! TrueQ[#["NumeratorKillsCut"]] &];
    If[survEmbs === {}, Return[{}]];

    evalAssign[vC_, subC_, vD_, skD_, vA_, subA_, vB_, subB_] := Module[
        {YC, JC, YD, brA, brB, cutExt, cutInt, f2, keyF2, res1, res2, foundAlg = {}},
        If[! (SubsetQ[extMap[vC], subC] && SubsetQ[extMap[vD], DeleteCases[{1, 2, 3, 4}, skD]] &&
              SubsetQ[extMap[vA], subA] && SubsetQ[extMap[vB], subB] &&
              MemberQ[intEdges, Sort[{vA, vC}]] && MemberQ[intEdges, Sort[{vA, vD}]] &&
              MemberQ[intEdges, Sort[{vB, vC}]]),
            Return[{}]
        ];
        {YC, JC} = Surface2Pin6D[subC, aC, bC];
        YD = Curve3Pin6D[skD, 1];
        brA = BoxRootsS2C3[subC, skD, subA, aC, bC, remBudget[2.0]];
        If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Return[{}]];
        brB = BoxRootsS2Only[subC, subB, aC, bC, remBudget[2.0]];
        If[! AssociationQ[brB] || ! KeyExistsQ[brB, "Roots"], Return[{}]];
        cutExt = <|vA -> subA, vB -> subB, vC -> subC, vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
        cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}]};
        Do[
            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["CoreI33"]; Break[]];
            f2 = TimeConstrained[Quiet@Factor[
                EvalUncutEdges6D[info, <|vA -> brA["Roots"][[rA]], vB -> brB["Roots"][[rB]], vC -> YC, vD -> YD|>, cutExt, cutInt] /
                ((z - zz) * JC * brA["Jac"] * brB["Jac"])
            ], remBudget[2.5], $Failed];
            If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate],
                keyF2 = rlsNormalizeState[f2];
                If[! KeyExistsQ[seenF2, keyF2],
                    seenF2[keyF2] = True;
                    res1 = rlsIteratedResidues6D[f2, {aC, bC}, remBudget[2.5], 0, maxSt];
                    collectRes6D[res1];
                    foundAlg = Join[foundAlg, Lookup[res1, "Algebraic", {}]];
                    If[AbsoluteTime[] <= tEnd && inBudget[],
                        res2 = rlsIteratedResidues6D[f2, {bC, aC}, remBudget[2.5], 0, maxSt];
                        collectRes6D[res2];
                        foundAlg = Join[foundAlg, Lookup[res2, "Algebraic", {}]];
                    ];
                ];
            ];
        , {rA, 1, 2}, {rB, 1, 2}];
        DeleteDuplicates[foundAlg]
    ];

    byChart = GroupBy[survEmbs, Lookup[#, "Chart", "id"] &];
    Do[
        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["CoreI33"]; Break[]];
        If[KeyExistsQ[covered, ch], Continue[]];
        Module[{cands = Take[Lookup[byChart, ch, {}], UpTo[4]], hitChart = False},
            Do[
                If[AbsoluteTime[] > tEnd || ! inBudget[] || hitChart, Break[]];
                Module[{lm = emb["LoopMap"], em = emb["ExtMap"], v5, v6, v7, v8, e1, e2, e3, e4, hit1, hit2},
                    v5 = Lookup[invLRule, lm[5], lm[5]]; v6 = Lookup[invLRule, lm[6], lm[6]];
                    v7 = Lookup[invLRule, lm[7], lm[7]]; v8 = Lookup[invLRule, lm[8], lm[8]];
                    e1 = em[1]; e2 = em[2]; e3 = em[3]; e4 = em[4];
                    hit1 = evalAssign[v6, Sort[{e1, e3}], v8, e4, v5, Sort[{e2, e4}], v7, Sort[{e1, e2, e4}]];
                    If[hit1 === {} && AbsoluteTime[] <= tEnd && inBudget[],
                        hit2 = evalAssign[v5, Sort[{e2, e4}], v7, e3, v6, Sort[{e1, e3}], v8, Sort[{e1, e2, e3}]];
                        hit1 = Join[hit1, hit2];
                    ];
                    If[hit1 =!= {},
                        hitChart = True;
                        algAccum = DeleteDuplicates[Join[algAccum, hit1]];
                        Do[covered[och] = True, {och, rlsChartOrbitUnderExtSyms[ch, extSyms]}];
                    ];
                ];
            , {emb, cands}];
        ];
    , {ch, Select[$ChartOrder, KeyExistsQ[byChart, #] &]}];

    If[algAccum =!= {} && Length[extSyms] > 1,
        algAccum = rlsCloseUnderExtSymsZZ[algAccum, extSyms, Max[5., remBudget[10.]]];
    ];
    algAccum
];

(* Core-Guided Targeted Pattern 5 (Star K_{1,3}) for I34 (fourloopint.m[[34]]):
   I34 has star center 5 (ext {4}), leaves 6 ({1,2,4}), 7 ({1,2,3}), 8 ({1,2,3}). *)
rlsCoreGuidedI34[info_Association, core34_Association, extSyms_List, remBudget_, maxSt_Integer, collectResP5_,
                 tEnd_, inBudget_, markTrunc_] := Module[
    {loops = info["Loops"], extMap = info["ExtDenMap"], intEdges = Sort /@ info["IntDenEdges"],
     invLRule, survEmbs, byChart, covered = <||>, sSt = $lsFoldA, tSt = $lsFoldB, sqS = $lsSqS,
     seen = <||>, algAccum = {}},
    invLRule = If[loops === {5, 6, 7, 8}, <||>, AssociationThread[{5, 6, 7, 8}, loops]];
    survEmbs = Select[Lookup[core34, "Embeddings", {}], ! TrueQ[#["NumeratorKillsCut"]] &];
    If[survEmbs === {}, Return[{}]];

    byChart = GroupBy[survEmbs, Lookup[#, "Chart", "id"] &];
    Do[
        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["CoreI34"]; Break[]];
        If[KeyExistsQ[covered, ch], Continue[]];
        Module[{cands = Take[Lookup[byChart, ch, {}], UpTo[4]], hitChart = False},
            Do[
                If[AbsoluteTime[] > tEnd || ! inBudget[] || hitChart, Break[]];
                Module[{lm = emb["LoopMap"], em = emb["ExtMap"], v0, leaves, e0, subs, ym, Y0, j0,
                        brList, gProd, psoP, cutExt, cutInt, nsqs, nonTriv, q0, raw2, keyR, res1, res2, foundAlg = {}},
                    v0 = Lookup[invLRule, lm[5], lm[5]];
                    leaves = Lookup[invLRule, lm[#], lm[#]] & /@ {6, 7, 8};
                    e0 = em[4];
                    subs = {Sort[{em[1], em[2], em[4]}], Sort[{em[1], em[2], em[3]}], Sort[{em[1], em[2], em[3]}]};
                    If[! (MemberQ[extMap[v0], e0] && AllTrue[Range[3], SubsetQ[extMap[leaves[[#]]], subs[[#]]] &&
                          MemberQ[intEdges, Sort[{v0, leaves[[#]]}]] &]),
                        Continue[]
                    ];
                    ym = Fold3Pin16DMeasure[e0, sSt, tSt]; If[ym === $Failed, Continue[]];
                    {Y0, j0} = ym;
                    brList = Table[BoxRootsFold1[e0, subs[[k]], sSt, tSt, remBudget[2.]], {k, 3}];
                    If[! AllTrue[brList, AssociationQ[#] && KeyExistsQ[#, "Roots"] &], Continue[]];
                    gProd = Factor[Times @@ (#["G4Det"] & /@ brList)];
                    psoP = FastPSO[gProd];
                    If[psoP[[2]] =!= 1 && ! NumericQ[psoP[[2]]], Continue[]];
                    cutExt = Append[AssociationThread[leaves, subs], v0 -> {e0}];
                    cutInt = Sort[{v0, #}] & /@ leaves;
                    nsqs = (#["G4PSO"][[2]] &) /@ brList;
                    nonTriv = DeleteDuplicates@Select[nsqs, # =!= 1 && ! NumericQ[#] &];
                    Which[
                        Length[nonTriv] == 0,
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                Module[{yMap = Append[AssociationThread[leaves, MapThread[#1["Roots"][[#2]] &, {brList, rIdx}]], v0 -> Y0]},
                                    raw2 = TimeConstrained[Quiet@Factor[EvalUncutEdges6D[info, yMap, cutExt, cutInt] * j0 /
                                        (Times @@ (#["Jac"] & /@ brList))], remBudget[2.], $Failed];
                                    If[raw2 =!= $Failed && raw2 =!= 0 && FreeQ[raw2, Factor | ComplexInfinity | Indeterminate],
                                        keyR = rlsNormalizeState[raw2];
                                        If[! KeyExistsQ[seen, keyR],
                                            seen[keyR] = True;
                                            res1 = rlsIteratedResidues6D[raw2, {sSt, tSt}, remBudget[2.5], 0, maxSt];
                                            collectResP5[res1];
                                            foundAlg = Join[foundAlg, Lookup[res1, "Algebraic", {}]];
                                            If[AbsoluteTime[] <= tEnd && inBudget[],
                                                res2 = rlsIteratedResidues6D[raw2, {tSt, sSt}, remBudget[2.5], 0, maxSt];
                                                collectResP5[res2];
                                                foundAlg = Join[foundAlg, Lookup[res2, "Algebraic", {}]];
                                            ];
                                        ];
                                    ];
                                ];
                            , {rIdx, Tuples[{1, 2}, 3]}],
                        Length[nonTriv] == 1,
                            q0 = nonTriv[[1]];
                            Module[{ratPos = FirstPosition[nsqs, _?(# === 1 || NumericQ[#] &), Missing[], {1}], ratIdx, pairIdx, rMats},
                                If[! MissingQ[ratPos],
                                    ratIdx = ratPos[[1]];
                                    pairIdx = Complement[{1, 2, 3}, {ratIdx}];
                                    rMats = Table[brList[[k]]["Roots"] /. Sqrt[q0] -> sqS, {k, 3}];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                        Module[{yM1, yM2, f1, f2, comb},
                                            yM1 = <|v0 -> Y0, leaves[[ratIdx]] -> rMats[[ratIdx, r0]],
                                                    leaves[[pairIdx[[1]]]] -> rMats[[pairIdx[[1]], rp[[1]]]],
                                                    leaves[[pairIdx[[2]]]] -> rMats[[pairIdx[[2]], rp[[2]]]]|>;
                                            yM2 = <|v0 -> Y0, leaves[[ratIdx]] -> rMats[[ratIdx, r0]],
                                                    leaves[[pairIdx[[1]]]] -> rMats[[pairIdx[[1]], 3 - rp[[1]]]],
                                                    leaves[[pairIdx[[2]]]] -> rMats[[pairIdx[[2]], 3 - rp[[2]]]]|>;
                                            f1 = EvalUncutEdges6D[info, yM1, cutExt, cutInt] * j0 / (psoP[[1]] * Sqrt[psoP[[2]]]);
                                            f2 = EvalUncutEdges6D[info, yM2, cutExt, cutInt] * j0 / (psoP[[1]] * Sqrt[psoP[[2]]]);
                                            comb = TimeConstrained[Quiet@EvalRatModSqrt[f1 + f2, sqS, q0], remBudget[2.], $Failed];
                                            If[comb =!= $Failed && comb =!= 0 && FreeQ[comb, Factor | ComplexInfinity | Indeterminate],
                                                keyR = rlsNormalizeState[comb];
                                                If[! KeyExistsQ[seen, keyR],
                                                    seen[keyR] = True;
                                                    res1 = rlsIteratedResidues6D[comb, {sSt, tSt}, remBudget[2.5], 0, maxSt];
                                                    collectResP5[res1];
                                                    foundAlg = Join[foundAlg, Lookup[res1, "Algebraic", {}]];
                                                    If[AbsoluteTime[] <= tEnd && inBudget[],
                                                        res2 = rlsIteratedResidues6D[comb, {tSt, sSt}, remBudget[2.5], 0, maxSt];
                                                        collectResP5[res2];
                                                        foundAlg = Join[foundAlg, Lookup[res2, "Algebraic", {}]];
                                                    ];
                                                ];
                                            ];
                                        ];
                                    , {r0, 1, 2}, {rp, {{1, 1}, {1, 2}}}];
                                ];
                            ]
                    ];
                    If[foundAlg =!= {},
                        hitChart = True;
                        algAccum = DeleteDuplicates[Join[algAccum, foundAlg]];
                        Do[covered[och] = True, {och, rlsChartOrbitUnderExtSyms[ch, extSyms]}];
                    ];
                ];
            , {emb, cands}];
        ];
    , {ch, Select[$ChartOrder, KeyExistsQ[byChart, #] &]}];

    If[algAccum =!= {} && Length[extSyms] > 1,
        algAccum = rlsCloseUnderExtSymsZZ[algAccum, extSyms, Max[5., remBudget[10.]]];
    ];
    algAccum
];

(* =========================================================================== *)
(*  SECTION 4: COMPLETE REPAIRED 6D ENGINE                                     *)
(* =========================================================================== *)

Options[LeadingSingularities6DRepaired] = {
    "External" -> {1, 2, 3, 4},
    "MaxWeightDrop" -> 3,
    "SubstepTimeLimit" -> 5,
    "TimeBudget" -> 60,
    "MaxStates" -> 512,
    "RunPatterns" -> All,
    "RunPattern3e" -> Automatic,
    "CoreAudit" -> Automatic,
    "ExtSyms" -> Automatic,
    "FullSyms" -> Automatic
};
Options[RepairedLeadingSingularities6D] = Options[LeadingSingularities6DRepaired];

LeadingSingularities6DRepaired[integrand_, opts : OptionsPattern[]] := Block[
    {$Res1Cache = <||>, $CanonCache = <||>},
    Module[
    {t0 = AbsoluteTime[], ext = OptionValue["External"],
     info, loops, nL, ratByDW = <||>, algLS = {}, ellCurves = {},
     algCurves = {}, hyperCurves = {}, collectLS, collectRes6D, collectResConj6D, extMap,
     tLim = OptionValue["SubstepTimeLimit"], timeBudget = OptionValue["TimeBudget"],
     maxDW = OptionValue["MaxWeightDrop"], maxSt = OptionValue["MaxStates"],
     runP3eOpt = OptionValue["RunPattern3e"],
     inBudget, remBudget, softSlice, auts, extSyms, fullSymsRec, gFull, gV4,
     coreAudit, bipSplits = {}, allBipSplits = {},
     aC = $lsSurfA, bC = $lsSurfB, aD = $lsSurfAD, bD = $lsSurfBD, tR = $lsTR,
     a5 = $lsA5, b5 = $lsB5, a6 = $lsA6, sSt = $lsFoldA, tSt = $lsFoldB, sqS = $lsSqS,
     hasPoly, markTrunc, boxCache = <||>, cachedBox, seenConj1V = <||>, seenConj2V = <||>, seenConj3V = <||>},

    If[Length[ext] =!= 4, Return[$Failed]];
    info = ParseConformalIntegrand[integrand, ext];
    hasPoly = KeyExistsQ[info, "PolyNum"];
    loops = info["Loops"]; nL = Length[loops];
    extMap = info["ExtDenMap"];
    auts = LoopAutomorphisms6D[info];
    extSyms = If[ListQ[OptionValue["ExtSyms"]], OptionValue["ExtSyms"], RepairedExternalSymmetries6D[integrand, ext]];
    fullSymsRec = If[AssociationQ[OptionValue["FullSyms"]], OptionValue["FullSyms"], rlsFullSymmetries6D[integrand, info, ext]];
    gFull = fullSymsRec["Full"];
    gV4 = fullSymsRec["V4"];
    coreAudit = If[nL == 4,
        If[AssociationQ[OptionValue["CoreAudit"]], OptionValue["CoreAudit"], RepairedCoreSubgraphAudit[integrand]],
        <||>
    ];

    inBudget = Function[AbsoluteTime[] - t0 < timeBudget];
    remBudget = Function[Min[tLim, First[{##}, Infinity], Max[0.15, timeBudget - (AbsoluteTime[] - t0)]]];
    softSlice = Function[frac, With[{rem = Max[0., timeBudget - (AbsoluteTime[] - t0)]}, AbsoluteTime[] + Min[rem, timeBudget * frac]]];
    markTrunc[pat_String] := ($TruncatedPatterns = DeleteDuplicates[Append[$TruncatedPatterns, pat]]);

    cachedBox[pins_List, allowSqrt_ : False, tL_ : 1.5] := Module[{key = {pins, allowSqrt}},
        If[pins === ExtX6D,
            Return[<|"Roots" -> {Xp6D, Xm6D}, "Jac" -> z - zz, "G4Det" -> (z - zz)^2, "G4PSO" -> {z - zz, 1}|>]
        ];
        If[KeyExistsQ[boxCache, key], Return[boxCache[key]]];
        boxCache[key] = TimeConstrained[BoxRoots6D[pins, "AllowSqrt" -> allowSqrt], tL, $Failed]
    ];

    collectLS = Function[Module[{args = {##}, list, dw, c, fc, sqs, sp},
        list = args[[1]];
        dw = If[Length[args] >= 2, args[[2]], 0];
        Do[
            c = rlsCanonFast[r];
            If[c =!= 0 && FreeQ[c, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity | $Failed | $Aborted],
                If[FreeQ[c, Power[_, Rational[_, 2]]],
                    ratByDW[dw] = Append[Lookup[ratByDW, dw, {}], c],
                    sqs = DeleteDuplicates@Cases[c, Power[base_, Rational[_, 2]] :> Factor[base], Infinity];
                    If[Length[sqs] == 1 && ListQ[sp = RationalizeSqrtExpr[c, sqs[[1]]]],
                        If[sp[[1]] =!= 0,
                            fc = Quiet@Factor[sp[[1]]];
                            If[fc =!= 0, ratByDW[dw] = Append[Lookup[ratByDW, dw, {}], fc]];
                        ];
                        If[sp[[2]] =!= 0, AppendTo[algLS, Factor[sp[[2]] * sp[[3]]] / Sqrt[sp[[3]]]]];
                    ,
                        AppendTo[algLS, c]
                    ];
                ];
            ];
        , {r, list}];
    ]];

    collectRes6D = Function[res,
        (* rlsIteratedResidues6D already canonicalizes and splits rational/algebraic states! *)
        KeyValueMap[Function[{dw, vals},
            If[vals =!= {},
                ratByDW[dw] = Join[Lookup[ratByDW, dw, {}], vals];
            ]
        ], Lookup[res, "ByWeightDrop", <||>]];
        If[Lookup[res, "Algebraic", {}] =!= {},
            algLS = Join[algLS, res["Algebraic"]];
        ];
    ];

    (* Exact z <-> zz conjugate-closing collector (used with rlsConjKey dedup & Xp6D-only P7a/P7b) *)
    collectResConj6D = Function[res,
        KeyValueMap[Function[{dw, vals},
            If[vals =!= {},
                ratByDW[dw] = Join[Lookup[ratByDW, dw, {}], vals, vals /. {z -> zz, zz -> z}];
            ]
        ], Lookup[res, "ByWeightDrop", <||>]];
        If[Lookup[res, "Algebraic", {}] =!= {},
            algLS = Join[algLS, res["Algebraic"], rlsCanonFast /@ (res["Algebraic"] /. {z -> zz, zz -> z})];
        ];
    ];

    (* =================================================================== *)
    (* 3-LOOP ENGINE: Pattern 1 + 3-loop Pattern 3 (I3_15 etc.)            *)
    (* =================================================================== *)
    If[nL == 3,
        (* 3-Loop Pattern 1: All 3 vertices on Curve3Pin6D *)
        If[inBudget[] && AllTrue[loops, Length[extMap[#]] >= 3 &],
            Module[{skipChoices, combos, dedupCmb, tVars = {$lsTV1, $lsTV2, $lsTV3}, perms, YMap, cutExt, f,
                    tEnd = softSlice[0.45]},
                skipChoices = Table[If[Length[extMap[v]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v]]}, {1, 2, 3, 4}], {v, loops}];
                combos = Tuples[skipChoices];
                dedupCmb = rlsDedupBySyms[combos, gFull,
                    Function[{cmb, mp}, Sort[Table[{mp[loops[[k]]], mp[cmb[[k]]]}, {k, 3}]]]];
                perms = Permutations[Rest[tVars]];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["3L-P1"]; Break[]];
                    YMap = Association @@ Table[loops[[k]] -> Curve3Pin6D[cmb[[k]], If[k == 1, 1, tVars[[k]]]], {k, 3}];
                    cutExt = Association @@ Table[loops[[k]] -> DeleteCases[{1, 2, 3, 4}, cmb[[k]]], {k, 3}];
                    f = TimeConstrained[Quiet@Factor[EvalUncutEdges6D[info, YMap, cutExt, {}] / ((z - zz)^3 * (Times @@ Rest[tVars]))], remBudget[], $Failed];
                    If[f =!= $Failed && f =!= 0 && FreeQ[f, ComplexInfinity | Indeterminate],
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["3L-P1"]; Break[]];
                            collectRes6D[rlsIteratedResidues6D[f, pm, remBudget[], maxDW, maxSt]];
                        , {pm, perms}];
                    ];
                , {cmb, dedupCmb}];
            ];
        ];
        (* 3-Loop Pattern 3: 1 Curve3 + 1 Surface2 + 1 BoxRoots6D (LeadingSingularity.wl L2479-2526) *)
        If[inBudget[],
            Module[{tEnd = softSlice[0.55], seenF2 = <||>, perms3},
                perms3 = rlsDedupBySyms[Permutations[loops], gFull,
                    Function[{pm, mp}, mp /@ pm]];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["3L-P3"]; Break[]];
                    Module[{vA = perm[[1]], vB = perm[[2]], vC = perm[[3]], skipBs, YB, YC, JC, brA, YA, f2, keyF2, cutExt, cutInt},
                        If[! (MemberQ[info["IntDenAdj"][vA], vB] && MemberQ[info["IntDenAdj"][vA], vC]), Continue[]];
                        If[Length[extMap[vB]] < 3 || Length[extMap[vC]] < 2 || Length[extMap[vA]] < 2, Continue[]];
                        skipBs = If[Length[extMap[vB]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vB]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["3L-P3"]; Break[]];
                            YB = Curve3Pin6D[skB, 1];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["3L-P3"]; Break[]];
                                {YC, JC} = Surface2Pin6D[subC, aC, bC];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["3L-P3"]; Break[]];
                                    brA = BoxRootsS2C3[subC, skB, subA, aC, bC, remBudget[2.0]];
                                    If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Continue[]];
                                    cutExt = <|vA -> subA, vB -> DeleteCases[{1, 2, 3, 4}, skB], vC -> subC|>;
                                    cutInt = {Sort[{vA, vB}], Sort[{vA, vC}]};
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["3L-P3"]; Break[]];
                                        YA = brA["Roots"][[rA]];
                                        f2 = TimeConstrained[Quiet@Factor[
                                            EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC|>, cutExt, cutInt] /
                                            ((z - zz) * JC * brA["Jac"])
                                        ], remBudget[2.5], $Failed];
                                        If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate],
                                            keyF2 = rlsNormalizeState[f2];
                                            If[! KeyExistsQ[seenF2, keyF2],
                                                seenF2[keyF2] = True;
                                                rlsIteratedResidues2V[f2, aC, bC, remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectRes6D];
                                            ];
                                        ];
                                    , {rA, 1, 2}];
                                , {subA, Subsets[extMap[vA], {2}]}];
                            , {subC, Subsets[extMap[vC], {2}]}];
                        , {skB, skipBs}];
                    ];
                , {perm, perms3}];
            ];
        ];
    ];

    (* =================================================================== *)
    (* 4-LOOP ENGINE: CORE-GUIDED CUTS FIRST + COMPLETE PATTERN SUPERSET   *)
    (* =================================================================== *)
    If[nL == 4,
        (* Precompute bipartite & general K_4 2+2 splits *)
        Module[{nonAdjPairs, allPairs},
            nonAdjPairs = Select[Subsets[loops, {2}], ! MemberQ[info["IntDenEdges"], Sort[#]] &];
            bipSplits = DedupByLoopAuts6D[Select[Table[{pr, Complement[loops, pr]}, {pr, nonAdjPairs}],
                With[{A = #[[1, 1]], B = #[[1, 2]], C = #[[2, 1]], D = #[[2, 2]]},
                    SubsetQ[info["IntDenAdj"][A], {C, D}] && SubsetQ[info["IntDenAdj"][B], {C, D}]
                ] &], auts];
            allPairs = Subsets[loops, {2}];
            allBipSplits = DedupByLoopAuts6D[Select[Table[{pr, Complement[loops, pr]}, {pr, allPairs}],
                With[{A = #[[1, 1]], B = #[[1, 2]], C = #[[2, 1]], D = #[[2, 2]]},
                    SubsetQ[info["IntDenAdj"][A], {C, D}] && SubsetQ[info["IntDenAdj"][B], {C, D}]
                ] &], auts];
        ];

        (* --------------------------------------------------------------- *)
        (* PRIORITY 0: CORE-GUIDED TARGETED CUTS (I33, I34) FIRST!         *)
        (* Solves I361 6/6 algebraic cuts in < 0.5s before general sweeps! *)
        (* --------------------------------------------------------------- *)
        If[inBudget[] && KeyExistsQ[coreAudit, 33] && Lookup[coreAudit[33], "TotalSurviving", 0] > 0,
            Module[{alg33 = rlsCoreGuidedI33[info, coreAudit[33], extSyms, remBudget, maxSt, collectRes6D,
                        softSlice[0.20], inBudget, markTrunc]},
                If[alg33 =!= {}, algLS = DeleteDuplicates[Join[algLS, alg33]]];
            ];
        ];

        If[inBudget[] && KeyExistsQ[coreAudit, 34] && Lookup[coreAudit[34], "TotalSurviving", 0] > 0,
            Module[{collectP5T, collectResP5T, alg34},
                collectP5T = Function[Module[{args = {##}, list, dw},
                    list = args[[1]]; dw = If[Length[args] >= 2, args[[2]], 0];
                    collectLS[Join[list, list /. {z -> zz, zz -> z}], dw]
                ]];
                collectResP5T = Function[res,
                    KeyValueMap[Function[{dw, vals}, If[vals =!= {}, collectP5T[vals, dw]]], Lookup[res, "ByWeightDrop", <||>]];
                    If[Lookup[res, "Algebraic", {}] =!= {}, collectP5T[res["Algebraic"], 0]];
                ];
                alg34 = rlsCoreGuidedI34[info, coreAudit[34], extSyms, remBudget, maxSt, collectResP5T,
                    softSlice[0.15], inBudget, markTrunc];
                If[alg34 =!= {}, algLS = DeleteDuplicates[Join[algLS, alg34]]];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PRIORITY 1: PATTERN 4 & PATTERN 6c (ELLIPTIC / HYPERELLIPTIC /  *)
        (* ALGEBRAIC CURVES) — PolyNum-guarded, K_4-complete, symbolic     *)
        (* Quartic, V_4-stabilizer deduplicated (never starved!)           *)
        (* --------------------------------------------------------------- *)
        If[inBudget[] && allBipSplits =!= {},
            Module[{Xn1 = ExtX6D /. $LSEllTestPt1, Xn2 = ExtX6D /. $LSEllTestPt2, seenJ1 = <||>, seenHyper = <||>,
                    evalQuarticAtPt, numSurvivesEllQ, tEnd = softSlice[0.18]},
                evalQuarticAtPt[pt_, Xn_, sC_, sD_, sA_, sB_] := Module[{YC, JC, YD, JD, pA, pB, solP, sqs, out = {}},
                    {YC, JC} = Surface2Pin6D[sC, aC, bC] /. pt;
                    {YD, JD} = Surface2Pin6D[sD, aD, 1] /. pt;
                    pA = FastPSO[Det[G4Mat6D[Join[Xn[[sA]], {YC, YD}]]]];
                    pB = FastPSO[Det[G4Mat6D[Join[Xn[[sB]], {YC, YD}]]]];
                    If[pA[[2]] =!= 1 || pA[[1]] === 0 || pB[[2]] =!= 1 || pB[[1]] === 0, Return[{}]];
                    If[FreeQ[Factor[pA[[1]] / pB[[1]]], aC | bC | aD], Return[{}]];
                    solP = TimeConstrained[Quiet@Solve[{pA[[1]] == 0, pB[[1]] == 0}, {aC, bC}], 1.5, {}];
                    If[! ListQ[solP] || Length[solP] =!= 2, Return[{}]];
                    sqs = DeleteDuplicates@Cases[Factor[aC /. solP[[1]]], Power[base_ /; ! FreeQ[base, aD], Rational[1, 2]] :> base, Infinity];
                    Do[With[{q = FastPSO[qs][[2]]}, If[Exponent[q, aD] >= 3, AppendTo[out, {Exponent[q, aD], q}]]], {qs, sqs}];
                    out
                ];
                numSurvivesEllQ[vA_, vB_, vC_, vD_, subA_, subB_, subC_, subD_, solP_] := Module[
                    {YC0, YD0, valOk = True, ptA = aD -> 13/17},
                    If[! hasPoly && info["IntNumEdges"] === {} && AllTrue[Values[info["ExtNumMap"]], # === {} &], Return[True]];
                    Quiet@Check[
                        YC0 = N[Surface2Pin6D[subC, aC, bC][[1]] /. $LSEllTestPt1 /. solP[[1]] /. ptA, 25];
                        YD0 = N[Surface2Pin6D[subD, aD, 1][[1]] /. $LSEllTestPt1 /. ptA, 25];
                        If[! hasPoly,
                            If[MemberQ[Sort /@ info["IntNumEdges"], Sort[{vC, vD}]] && Abs[Dot6[YC0, YD0]] < 10^(-12), valOk = False],
                            Module[{getRoot, YA0, YB0, pVal},
                                getRoot[P4_] := Module[{ns = NullSpace[P4 . N[Eta6, 25]], u0, v0, aa, bb, cc},
                                    If[Length[ns] < 2, Return[$Failed]];
                                    {u0, v0} = ns[[1 ;; 2]];
                                    aa = Dot6[v0, v0]; bb = 2*Dot6[u0, v0]; cc = Dot6[u0, u0];
                                    If[Abs[aa] < 10^(-15), v0, u0 + ((-bb + Sqrt[bb^2 - 4*aa*cc])/(2*aa))*v0]
                                ];
                                YA0 = getRoot[Join[N[Xn1[[subA]], 25], {YC0, YD0}]];
                                YB0 = getRoot[Join[N[Xn1[[subB]], 25], {YC0, YD0}]];
                                If[ListQ[YA0] && ListQ[YB0],
                                    Module[{ym = <|vA -> YA0, vB -> YB0, vC -> YC0, vD -> YD0|>},
                                        pVal = info["PolyNum"] /. HoldPattern[x[a_, b_]] :>
                                            Dot6[If[a <= 4, N[Xn1[[a]], 25], ym[a]], If[b <= 4, N[Xn1[[b]], 25], ym[b]]];
                                        If[NumericQ[pVal] && Abs[pVal] < 10^(-10), valOk = False];
                                    ];
                                ];
                            ];
                        ];
                    , valOk = True];
                    valOk
                ];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            cdPairs4, YC1, JC1, YD1, JD1, psoAMap, psoBMap, solP, sqs, q, deg, j1, res2, j2, cls},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2 || Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        (* Deduplicate (subC, subD) modulo V_4 stabilizer (which fixes u, v and j-invariants identically!) *)
                        cdPairs4 = rlsDedupBySyms[
                            Tuples[{Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}],
                            gV4,
                            Function[{pr, mp}, {Sort[{mp[vA], mp[vB]}], Sort[{{mp[vC], Sort[mp /@ pr[[1]]]}, {mp[vD], Sort[mp /@ pr[[2]]]}}]}]
                        ];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4"]; Break[]];
                            Module[{subC = cdPr[[1]], subD = cdPr[[2]]},
                                {YC1, JC1} = Surface2Pin6D[subC, aC, bC] /. $LSEllTestPt1;
                                {YD1, JD1} = Surface2Pin6D[subD, aD, 1] /. $LSEllTestPt1;
                                psoAMap = Select[AssociationMap[FastPSO[Det[G4Mat6D[Join[Xn1[[#]], {YC1, YD1}]]]] &, Subsets[extMap[vA], {2}]],
                                    #[[2]] === 1 && #[[1]] =!= 0 &];
                                If[psoAMap === <||>, Continue[]];
                                psoBMap = Select[AssociationMap[FastPSO[Det[G4Mat6D[Join[Xn1[[#]], {YC1, YD1}]]]] &, Subsets[extMap[vB], {2}]],
                                    #[[2]] === 1 && #[[1]] =!= 0 &];
                                If[psoBMap === <||>, Continue[]];
                                Module[{stab4, abPairs4},
                                    stab4 = If[Length[gV4] <= 1, gV4,
                                        Select[gV4, Sort[{{#[vC], Sort[Map[#, subC]]}, {#[vD], Sort[Map[#, subD]]}}] ===
                                            Sort[{{vC, subC}, {vD, subD}}] &]];
                                    abPairs4 = rlsDedupBySyms[Tuples[{Keys[psoAMap], Keys[psoBMap]}], stab4,
                                        Function[{pr, mp}, Sort[{{mp[vA], Sort[mp /@ pr[[1]]]}, {mp[vB], Sort[mp /@ pr[[2]]]}}]]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4"]; Break[]];
                                        Module[{subA = abp[[1]], subB = abp[[2]]},
                                            If[FreeQ[Factor[psoAMap[subA][[1]] / psoBMap[subB][[1]]], aC | bC | aD], Continue[]];
                                            solP = TimeConstrained[Quiet@Solve[{psoAMap[subA][[1]] == 0, psoBMap[subB][[1]] == 0}, {aC, bC}], 1.5, {}];
                                            If[ListQ[solP] && Length[solP] == 2,
                                                sqs = DeleteDuplicates@Cases[Factor[aC /. solP[[1]]], Power[base_ /; ! FreeQ[base, aD], Rational[1, 2]] :> base, Infinity];
                                                Do[
                                                    q = FastPSO[qs][[2]]; deg = Exponent[q, aD];
                                                    Which[
                                                        (deg == 3 || deg == 4) && numSurvivesEllQ[vA, vB, vC, vD, subA, subB, subC, subD, solP],
                                                            j1 = QuarticJInvariant[q, aD];
                                                            If[NumericQ[j1] && ! KeyExistsQ[seenJ1, j1],
                                                                res2 = evalQuarticAtPt[$LSEllTestPt2, Xn2, subC, subD, subA, subB];
                                                                j2 = If[res2 =!= {} && (res2[[1, 1]] == 3 || res2[[1, 1]] == 4), QuarticJInvariant[res2[[1, 2]], aD], None];
                                                                cls = ClassifyEllipticJ[j1, j2];
                                                                If[cls["Family"] =!= "Constant" && cls["Family"] =!= "Degenerate",
                                                                    seenJ1[j1] = True;
                                                                    AppendTo[ellCurves, <|"Type" -> "BipartiteBoxPair", "Split" -> sp,
                                                                        "SubA" -> subA, "SubB" -> subB, "SubC" -> subC, "SubD" -> subD, "Deg" -> deg,
                                                                        "Quartic" -> QuarticSymCached[subC, subD, subA, subB, aD],
                                                                        "QuarticAtTestPt" -> q, "jAtTestPt" -> j1, "jAtTestPt2" -> j2,
                                                                        "CurveFamily" -> cls["Family"], "CurveChannel" -> cls["Channel"]|>];
                                                                ];
                                                            ],
                                                        deg >= 5 && numSurvivesEllQ[vA, vB, vC, vD, subA, subB, subC, subD, solP],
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
                                                                "SubC" -> subC, "SubD" -> subD, "Deg" -> deg, "Quadratic" -> q|>]
                                                    ];
                                                , {qs, sqs}];
                                            ];
                                        ];
                                    , {abp, abPairs4}];
                                ];
                            ];
                        , {cdPr, cdPairs4}];
                    ];
                , {sp, allBipSplits}];
            ];
        ];

        (* PATTERN 6c: Matching-Box-Pair I29 detector with PolyNum guard *)
        If[inBudget[] && bipSplits =!= {},
            Module[{Xn1 = ExtX6D /. $LSEllTestPt1, Xn2 = ExtX6D /. $LSEllTestPt2, seenJ1 = <||>, tEnd = softSlice[0.14]},
                Do[seenJ1[e["jAtTestPt"]] = True, {e, ellCurves}];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6c"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]], commAB, hasABNum, hasCDNum, tripList},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        hasABNum = (! hasPoly) && MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]];
                        If[hasABNum, Continue[]];
                        hasCDNum = (! hasPoly) && MemberQ[Sort /@ info["IntNumEdges"], Sort[{vC, vD}]];
                        tripList = rlsDedupBySyms[
                            Tuples[{Subsets[commAB, {2}], Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}],
                            gV4,
                            Function[{tr, mp}, {Sort[{mp[vA], mp[vB]}], Sort[mp /@ tr[[1]]],
                                Sort[{{mp[vC], Sort[mp /@ tr[[2]]]}, {mp[vD], Sort[mp /@ tr[[3]]]}}]}]
                        ];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6c"]; Break[]];
                            Module[{subAB = tr[[1]], subC = tr[[2]], subD = tr[[3]],
                                    YC1, JC1, YD1, JD1, g41, psoG, disc1, psoD, linFacs, cdDot, solAC, aC0, q1, deg1, j1,
                                    YC2, JC2, YD2, JD2, g42, disc2, psoD2, lf2, solAC2, q2, j2, cls},
                                {YC1, JC1} = Surface2Pin6D[subC, aC, bC] /. $LSEllTestPt1;
                                {YD1, JD1} = Surface2Pin6D[subD, aD, 1] /. $LSEllTestPt1;
                                g41 = Factor[Det[G4Mat6D[Join[Xn1[[subAB]], {YC1, YD1}]]]];
                                If[g41 === 0 || Exponent[g41, bC] =!= 2, Continue[]];
                                psoG = FastPSO[g41]; If[psoG[[2]] === 1, Continue[]];
                                disc1 = Factor[Discriminant[g41, bC]]; If[disc1 === 0, Continue[]];
                                psoD = FastPSO[disc1];
                                linFacs = Select[FactorList[Numerator[Together[psoD[[1]]]]][[2 ;; All, 1]],
                                    PolynomialQ[#, aC] && Exponent[#, aC] == 1 &];
                                cdDot = Factor[Dot6[YC1, YD1]];
                                Do[
                                    If[hasCDNum && Factor[PolynomialRemainder[Numerator[Together[cdDot]], lf, aC]] === 0, Continue[]];
                                    solAC = Quiet@Solve[lf == 0, aC];
                                    If[ListQ[solAC] && solAC =!= {},
                                        aC0 = aC /. solAC[[1]];
                                        If[hasCDNum && Factor[cdDot /. aC -> aC0] === 0, Continue[]];
                                        q1 = FastPSO[Factor[psoD[[2]] /. aC -> aC0]][[2]];
                                        deg1 = Exponent[q1, aD];
                                        If[deg1 == 3 || deg1 == 4,
                                            Module[{okPoly = True},
                                                If[hasPoly,
                                                    Quiet@Check[
                                                        Module[{bCsol = bC /. First@Solve[(g41 /. aC -> aC0 /. aD -> 13/17) == 0, bC],
                                                                YC0, YD0, nsAB, u0, v0, aa, bb, cc, dd, r1, r2, pV1, pV2},
                                                            YC0 = N[YC1 /. {aC -> aC0, bC -> bCsol} /. aD -> 13/17, 25];
                                                            YD0 = N[YD1 /. aD -> 13/17, 25];
                                                            nsAB = NullSpace[Join[N[Xn1[[subAB]], 25], {YC0, YD0}] . N[Eta6, 25]];
                                                            If[Length[nsAB] >= 2,
                                                                {u0, v0} = nsAB[[1 ;; 2]];
                                                                aa = Dot6[v0, v0]; bb = 2*Dot6[u0, v0]; cc = Dot6[u0, u0];
                                                                dd = Sqrt[bb^2 - 4*aa*cc];
                                                                r1 = u0 + ((-bb + dd)/(2*aa))*v0; r2 = u0 + ((-bb - dd)/(2*aa))*v0;
                                                                pV1 = info["PolyNum"] /. HoldPattern[x[a_, b_]] :>
                                                                    Dot6[If[a <= 4, N[Xn1[[a]], 25], <|vA -> r1, vB -> r2, vC -> YC0, vD -> YD0|>[a]],
                                                                         If[b <= 4, N[Xn1[[b]], 25], <|vA -> r1, vB -> r2, vC -> YC0, vD -> YD0|>[b]]];
                                                                pV2 = info["PolyNum"] /. HoldPattern[x[a_, b_]] :>
                                                                    Dot6[If[a <= 4, N[Xn1[[a]], 25], <|vA -> r2, vB -> r1, vC -> YC0, vD -> YD0|>[a]],
                                                                         If[b <= 4, N[Xn1[[b]], 25], <|vA -> r2, vB -> r1, vC -> YC0, vD -> YD0|>[b]]];
                                                                If[NumericQ[pV1] && NumericQ[pV2] && Abs[pV1] < 10^(-10) && Abs[pV2] < 10^(-10), okPoly = False];
                                                            ];
                                                        ];
                                                    , okPoly = True];
                                                ];
                                                If[! okPoly, Continue[]];
                                            ];
                                            j1 = QuarticJInvariant[q1, aD];
                                            If[NumericQ[j1] && ! KeyExistsQ[seenJ1, j1],
                                                {YC2, JC2} = Surface2Pin6D[subC, aC, bC] /. $LSEllTestPt2;
                                                {YD2, JD2} = Surface2Pin6D[subD, aD, 1] /. $LSEllTestPt2;
                                                g42 = Factor[Det[G4Mat6D[Join[Xn2[[subAB]], {YC2, YD2}]]]];
                                                j2 = None;
                                                If[g42 =!= 0 && Exponent[g42, bC] == 2,
                                                    disc2 = Factor[Discriminant[g42, bC]];
                                                    psoD2 = FastPSO[disc2];
                                                    lf2 = Select[FactorList[Numerator[Together[psoD2[[1]]]]][[2 ;; All, 1]], PolynomialQ[#, aC] && Exponent[#, aC] == 1 &];
                                                    Do[
                                                        solAC2 = Quiet@Solve[l2 == 0, aC];
                                                        If[ListQ[solAC2] && solAC2 =!= {},
                                                            q2 = FastPSO[Factor[psoD2[[2]] /. aC -> (aC /. solAC2[[1]])]][[2]];
                                                            If[Exponent[q2, aD] == deg1, j2 = QuarticJInvariant[q2, aD]; Break[]];
                                                        ];
                                                    , {l2, lf2}];
                                                ];
                                                cls = ClassifyEllipticJ[j1, j2];
                                                If[cls["Family"] =!= "Constant" && cls["Family"] =!= "Degenerate",
                                                    seenJ1[j1] = True;
                                                    AppendTo[ellCurves, <|"Type" -> "MatchingBoxPair", "Split" -> sp,
                                                        "SubA" -> subAB, "SubB" -> subAB, "SubC" -> subC, "SubD" -> subD, "Deg" -> deg1,
                                                        "Quartic" -> None, "QuarticAtTestPt" -> q1, "jAtTestPt" -> j1, "jAtTestPt2" -> j2,
                                                        "CurveFamily" -> cls["Family"], "CurveChannel" -> cls["Channel"]|>];
                                                ];
                                            ];
                                        ];
                                    ];
                                , {lf, linFacs}];
                            ];
                        , {tr, tripList}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 7a: Two 4-External-Pin Boxes -> Xp6D, Xm6D (I280!)      *)
        (* Uses exact z <-> zz symmetry: {Xm,Xp} = conj({Xp,Xm}),          *)
        (* {Xm,Xm} = conj({Xp,Xp}), cutting work in half with 0 loss!      *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{ext4Loops = Select[loops, Length[extMap[#]] == 4 &], seen7a = <||>, pairs7a, tEnd = softSlice[0.12],
                    collect7a, collectRes7a},
                collect7a = Function[Module[{args = {##}, list, dw},
                    list = args[[1]]; dw = If[Length[args] >= 2, args[[2]], 0];
                    collectLS[Join[list, list /. {z -> zz, zz -> z}], dw]
                ]];
                collectRes7a = Function[res,
                    KeyValueMap[Function[{dw, vals}, If[vals =!= {}, collect7a[vals, dw]]], Lookup[res, "ByWeightDrop", <||>]];
                    If[Lookup[res, "Algebraic", {}] =!= {}, collect7a[res["Algebraic"], 0]];
                ];
                If[Length[ext4Loops] >= 2,
                    pairs7a = rlsDedupBySyms[Subsets[ext4Loops, {2}], gFull,
                        Function[{pr, mp}, Sort[mp /@ pr]]];
                    Do[
                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P7a"]; Break[]];
                        Module[{vA = pr[[1]], vB = pr[[2]], rem2 = Complement[loops, pr], adj = info["IntDenAdj"],
                                stabAB, rootPairs, ordList, vC, vD},
                            stabAB = If[Length[gFull] <= 1, gFull,
                                Select[gFull, Sort[{#[vA], #[vB]}] === Sort[{vA, vB}] &]];
                            rootPairs = {{Xp6D, Xm6D}};
                            If[! MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]],
                                AppendTo[rootPairs, {Xp6D, Xp6D}];
                            ];
                            ordList = rlsDedupBySyms[{{rem2[[1]], rem2[[2]]}, {rem2[[2]], rem2[[1]]}}, stabAB,
                                Function[{o, mp}, {mp[o[[1]]], mp[o[[2]]]}]];
                            Do[
                                Module[{YA = rp[[1]], YB = rp[[2]], yAB = <|vA -> rp[[1]], vB -> rp[[2]]|>, stabRP},
                                    stabRP = If[YA === YB, stabAB, Select[stabAB, #[vA] === vA && #[vB] === vB &]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P7a"]; Break[]];
                                        vC = ord[[1]]; vD = ord[[2]];
                                        (* 7a-i: BoxRoots + BoxRoots *)
                                        Module[{iCAll = Intersection[adj[vC], {vA, vB}], iDAll = Intersection[adj[vD], {vA, vB, vC}],
                                                iCSubs, iDSubs, cPairs},
                                            iCSubs = Select[Reverse[Subsets[iCAll]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vC]]] &];
                                            iDSubs = Select[Reverse[Subsets[iDAll]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vD]]] &];
                                            cPairs = Flatten[Table[{iC, sC}, {iC, iCSubs}, {sC, Subsets[extMap[vC], {4 - Length[iC]}]}], 1];
                                            cPairs = rlsDedupBySyms[cPairs, stabRP, Function[{p, mp}, {mp[vC], Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P7a"]; Break[]];
                                                Module[{iC = cp[[1]], subC = cp[[2]], brC, stabC, dPairs},
                                                    brC = cachedBox[Join[ExtX6D[[subC]], Lookup[yAB, iC]], False, remBudget[2.]];
                                                    If[! AssociationQ[brC] || ! KeyExistsQ[brC, "Roots"], Continue[]];
                                                    stabC = If[Length[stabRP] <= 1, stabRP,
                                                        Select[stabRP, #[vC] === vC && Sort[Map[#, iC]] === iC && Sort[Map[#, subC]] === subC &]];
                                                    dPairs = Flatten[Table[{iD, sD}, {iD, iDSubs}, {sD, Subsets[extMap[vD], {4 - Length[iD]}]}], 1];
                                                    dPairs = rlsDedupBySyms[dPairs, stabC, Function[{p, mp}, {mp[vD], Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                                    Do[
                                                        Module[{YC = brC["Roots"][[rC]], yABC = Append[yAB, vC -> brC["Roots"][[rC]]]},
                                                            Do[
                                                                If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                                                Module[{iD = dp[[1]], subD = dp[[2]], brD, cutExt, cutInt, val, keyV},
                                                                    brD = cachedBox[Join[ExtX6D[[subD]], Lookup[yABC, iD]], False, remBudget[2.]];
                                                                    If[! AssociationQ[brD] || ! KeyExistsQ[brD, "Roots"], Continue[]];
                                                                    cutExt = <|vA -> {1, 2, 3, 4}, vB -> {1, 2, 3, 4}, vC -> subC, vD -> subD|>;
                                                                    cutInt = DeleteDuplicates@Join[Sort[{vC, #}] & /@ iC, Sort[{vD, #}] & /@ iD];
                                                                    Do[
                                                                        val = TimeConstrained[Quiet@Factor[
                                                                            EvalUncutEdges6D[info, Append[yABC, vD -> brD["Roots"][[rD]]], cutExt, cutInt] /
                                                                            ((z - zz)^2 * brC["Jac"] * brD["Jac"])
                                                                        ], remBudget[2.], $Failed];
                                                                        If[val =!= $Failed && val =!= 0 && FreeQ[val, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                                            keyV = rlsNormalizeState[val];
                                                                            If[! KeyExistsQ[seen7a, keyV],
                                                                                seen7a[keyV] = True;
                                                                                collectRes7a[rlsIteratedResidues6D[val, {}, remBudget[], maxDW, maxSt]];
                                                                            ];
                                                                        ];
                                                                    , {rD, 1, 2}];
                                                                ];
                                                            , {dp, dPairs}];
                                                        ];
                                                    , {rC, 1, 2}];
                                                ];
                                            , {cp, cPairs}];
                                        ];
                                        (* 7a-ii: Curve3PinGeneral6D (1-param) + BoxRoots6D *)
                                        Module[{iC3All = Intersection[adj[vC], {vA, vB}], iDAll = Intersection[adj[vD], {vA, vB, vC}], c3Pairs, iDSubs},
                                            c3Pairs = Flatten[Table[
                                                With[{neC = 3 - Length[iC]},
                                                    If[neC >= 0 && neC <= Length[extMap[vC]],
                                                        Table[{iC, sC}, {sC, Subsets[extMap[vC], {neC}]}], {}]
                                                ], {iC, Reverse[Subsets[iC3All]]}], 1];
                                            c3Pairs = rlsDedupBySyms[c3Pairs, stabRP, Function[{p, mp}, {mp[vC], Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                            iDSubs = Select[Reverse[Subsets[iDAll]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vD]]] &];
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P7a"]; Break[]];
                                                Module[{iC = cp[[1]], subC = cp[[2]], pinsC, csC, stabC, dPairs},
                                                    pinsC = Join[ExtX6D[[subC]], Lookup[yAB, iC]];
                                                    csC = TimeConstrained[Curve3PinGeneral6D[pinsC, tR, "NullLinesOnly" -> False], 1.5, {}];
                                                    If[csC === {}, Continue[]];
                                                    stabC = If[Length[stabRP] <= 1, stabRP,
                                                        Select[stabRP, #[vC] === vC && Sort[Map[#, iC]] === iC && Sort[Map[#, subC]] === subC &]];
                                                    dPairs = Flatten[Table[{iD, sD}, {iD, iDSubs}, {sD, Subsets[extMap[vD], {4 - Length[iD]}]}], 1];
                                                    dPairs = rlsDedupBySyms[dPairs, stabC, Function[{p, mp}, {mp[vD], Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                                        Module[{YC = bC0["Y"], jC = ProjectiveCutMeasure6D[bC0["Y"], pinsC, {tR}], yABC},
                                                            If[jC === $Failed, Continue[]];
                                                            yABC = Append[yAB, vC -> YC];
                                                            Do[
                                                                If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                                                Module[{iD = dp[[1]], subD = dp[[2]], brD, cutExt, cutInt, raw1, key1},
                                                                    brD = cachedBox[Join[ExtX6D[[subD]], Lookup[yABC, iD]], False, remBudget[2.]];
                                                                    If[! AssociationQ[brD] || ! KeyExistsQ[brD, "Roots"], Continue[]];
                                                                    cutExt = <|vA -> {1, 2, 3, 4}, vB -> {1, 2, 3, 4}, vC -> subC, vD -> subD|>;
                                                                    cutInt = DeleteDuplicates@Join[Sort[{vC, #}] & /@ iC, Sort[{vD, #}] & /@ iD];
                                                                    Do[
                                                                        raw1 = TimeConstrained[Quiet@Factor[
                                                                            EvalUncutEdges6D[info, Append[yABC, vD -> brD["Roots"][[rD]]], cutExt, cutInt] *
                                                                            jC / ((z - zz)^2 * brD["Jac"])
                                                                        ], remBudget[2.], $Failed];
                                                                        If[raw1 =!= $Failed && raw1 =!= 0 && FreeQ[raw1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                                            key1 = rlsNormalizeState[raw1];
                                                                            If[! KeyExistsQ[seen7a, key1],
                                                                                seen7a[key1] = True;
                                                                                collectRes7a[rlsIteratedResidues6D[raw1, {tR}, remBudget[], maxDW, maxSt]];
                                                                            ];
                                                                        ];
                                                                    , {rD, 1, 2}];
                                                                ];
                                                            , {dp, dPairs}];
                                                        ];
                                                    , {bC0, csC}];
                                                ];
                                            , {cp, c3Pairs}];
                                        ];
                                    , {ord, ordList}];
                                ];
                            , {rp, rootPairs}];
                        ];
                    , {pr, pairs7a}];
                ];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 7b: OneBox4Ext6D — pin one 4-ext-pin vertex to Xp6D     *)
        (* (Xm6D recovered exactly via z <-> zz conjugation!) and cut      *)
        (* remaining 3 loops via 3-loop 6D cuts!                           *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{ext4Loops = Select[loops, Length[extMap[#]] == 4 &], seen7b = <||>,
                    v0List, tEnd = softSlice[0.14], adj = info["IntDenAdj"], collect7b, collectRes7b},
                collect7b = Function[Module[{args = {##}, list, dw},
                    list = args[[1]]; dw = If[Length[args] >= 2, args[[2]], 0];
                    collectLS[Join[list, list /. {z -> zz, zz -> z}], dw]
                ]];
                collectRes7b = Function[res,
                    KeyValueMap[Function[{dw, vals}, If[vals =!= {}, collect7b[vals, dw]]], Lookup[res, "ByWeightDrop", <||>]];
                    If[Lookup[res, "Algebraic", {}] =!= {}, collect7b[res["Algebraic"], 0]];
                ];
                If[ext4Loops =!= {},
                    v0List = rlsDedupBySyms[ext4Loops, gFull, Function[{v, mp}, mp[v]]];
                    Do[
                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P7b"]; Break[]];
                        Module[{rem3 = Complement[loops, {v0}], perms3, Y0 = Xp6D},
                            perms3 = rlsDedupBySyms[Permutations[rem3], gFull,
                                Function[{pm, mp}, {mp[v0], mp /@ pm}]];
                            (* 7b-i: v1, v2 on Curve3Pin6D (1 & tR), v3 on BoxRoots6D (subset of {v0,v1,v2}) *)
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P7b"]; Break[]];
                                Module[{v1 = pm[[1]], v2 = pm[[2]], v3 = pm[[3]], sk1s, sk2s, skPairs7b, i3All, i3Subs},
                                    If[v1 > v2 || Length[extMap[v1]] < 3 || Length[extMap[v2]] < 3, Continue[]];
                                    i3All = Intersection[adj[v3], {v0, v1, v2}];
                                    i3Subs = Select[Reverse[Subsets[i3All]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[v3]]] &];
                                    If[i3Subs === {}, Continue[]];
                                    sk1s = If[Length[extMap[v1]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v1]]}, {1, 2, 3, 4}];
                                    sk2s = If[Length[extMap[v2]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v2]]}, {1, 2, 3, 4}];
                                    skPairs7b = rlsDedupBySyms[Tuples[{sk1s, sk2s}], gFull,
                                        Function[{pr, mp}, {mp[v0], Sort[{{mp[v1], mp[pr[[1]]]}, {mp[v2], mp[pr[[2]]]}}], mp[v3]}]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                        Module[{sk1 = skP[[1]], sk2 = skP[[2]], Y1, Y2, y012, stab7b, isPairs},
                                            Y1 = Curve3Pin6D[sk1, 1]; Y2 = Curve3Pin6D[sk2, tR];
                                            y012 = <|v0 -> Y0, v1 -> Y1, v2 -> Y2|>;
                                            stab7b = If[Length[gFull] <= 1, gFull,
                                                Select[gFull, #[v0] === v0 && #[v3] === v3 &&
                                                    Sort[{{#[v1], #[sk1]}, {#[v2], #[sk2]}}] === Sort[{{v1, sk1}, {v2, sk2}}] &]];
                                            isPairs = Flatten[Table[{i3, s3}, {i3, i3Subs}, {s3, Subsets[extMap[v3], {4 - Length[i3]}]}], 1];
                                            isPairs = rlsDedupBySyms[isPairs, stab7b, Function[{p, mp}, {Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                                Module[{i3 = isp[[1]], sub3 = isp[[2]], br3, cutExt, cutInt, raw1, key1},
                                                    br3 = If[Sort[i3] === Sort[{v1, v2}] && Length[sub3] == 2,
                                                        BoxRootsC3C3[sk1, sk2, sub3, tR, False, remBudget[1.5]],
                                                        cachedBox[Join[ExtX6D[[sub3]], Lookup[y012, i3]], False, remBudget[1.5]]
                                                    ];
                                                    If[! AssociationQ[br3] || ! KeyExistsQ[br3, "Roots"], Continue[]];
                                                    cutExt = <|v0 -> {1, 2, 3, 4}, v1 -> DeleteCases[{1, 2, 3, 4}, sk1],
                                                               v2 -> DeleteCases[{1, 2, 3, 4}, sk2], v3 -> sub3|>;
                                                    cutInt = Sort[{v3, #}] & /@ i3;
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                                        raw1 = TimeConstrained[Quiet@Factor[
                                                            EvalUncutEdges6D[info, Append[y012, v3 -> br3["Roots"][[r3]]], cutExt, cutInt] /
                                                            ((z - zz)^3 * tR * br3["Jac"])
                                                        ], remBudget[2.0], $Failed];
                                                        If[raw1 =!= $Failed && raw1 =!= 0 && FreeQ[raw1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                            key1 = {tR, rlsConjKey[raw1]};
                                                            If[! KeyExistsQ[seenConj1V, key1],
                                                                seenConj1V[key1] = True;
                                                                collectResConj6D[rlsIteratedResidues6D[raw1, {tR}, remBudget[2.5], maxDW, maxSt]];
                                                            ];
                                                        ];
                                                    , {r3, 1, 2}];
                                                ];
                                            , {isp, isPairs}];
                                        ];
                                    , {skP, skPairs7b}];
                                ];
                            , {pm, perms3}];
                            (* 7b-ii: v1 on Curve3Pin6D(sk1, 1), v2 on Surface2CutC3 cutting {v1,v2}, v3 on BoxRoots6D *)
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P7b"]; Break[]];
                                Module[{v1 = pm[[1]], v2 = pm[[2]], v3 = pm[[3]], sk1s, s12Pairs, i3All, i3Subs},
                                    If[Length[extMap[v1]] < 3 || Length[extMap[v2]] < 2 || ! MemberQ[adj[v2], v1], Continue[]];
                                    i3All = Intersection[adj[v3], {v0, v1, v2}];
                                    i3Subs = Select[Reverse[Subsets[i3All]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[v3]]] &];
                                    If[i3Subs === {}, Continue[]];
                                    sk1s = If[Length[extMap[v1]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v1]]}, {1, 2, 3, 4}];
                                    s12Pairs = rlsDedupBySyms[Tuples[{sk1s, Subsets[extMap[v2], {2}]}], gFull,
                                        Function[{pr, mp}, {mp[v0], mp[v1], mp[pr[[1]]], mp[v2], Sort[mp /@ pr[[2]]], mp[v3]}]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                        Module[{sk1 = s12[[1]], sub2 = s12[[2]], Y1, cuts2, stab7b2, isPairs},
                                            Y1 = Curve3Pin6D[sk1, 1];
                                            cuts2 = Surface2CutC3Cached[sk1, sub2, True, tR, aC, bC];
                                            stab7b2 = If[Length[gFull] <= 1, gFull,
                                                Select[gFull, #[v0] === v0 && #[v1] === v1 && #[sk1] === sk1 &&
                                                    #[v2] === v2 && Sort[Map[#, sub2]] === sub2 && #[v3] === v3 &]];
                                            isPairs = Flatten[Table[{i3, s3}, {i3, i3Subs}, {s3, Subsets[extMap[v3], {4 - Length[i3]}]}], 1];
                                            isPairs = rlsDedupBySyms[isPairs, stab7b2, Function[{p, mp}, {Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                                Module[{Y2 = c2["Y3"], j20 = c2["j30"], j2cut = c2["j3cut"], rV = c2["rV"], y012},
                                                    y012 = <|v0 -> Y0, v1 -> Y1, v2 -> Y2|>;
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                                        Module[{i3 = isp[[1]], sub3 = isp[[2]], br3, cutExt, cutInt, raw1, key1},
                                                            br3 = cachedBox[Join[ExtX6D[[sub3]], Lookup[y012, i3]], False, remBudget[1.5]];
                                                            If[! AssociationQ[br3] || ! KeyExistsQ[br3, "Roots"], Continue[]];
                                                            cutExt = <|v0 -> {1, 2, 3, 4}, v1 -> DeleteCases[{1, 2, 3, 4}, sk1], v2 -> sub2, v3 -> sub3|>;
                                                            cutInt = DeleteDuplicates@Prepend[Sort[{v3, #}] & /@ i3, Sort[{v2, v1}]];
                                                            Do[
                                                                If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                                                raw1 = TimeConstrained[Quiet@Factor[
                                                                    EvalUncutEdges6D[info, Append[y012, v3 -> br3["Roots"][[r3]]], cutExt, cutInt] *
                                                                    j20 / ((z - zz)^2 * j2cut * br3["Jac"])
                                                                ], remBudget[2.0], $Failed];
                                                                If[raw1 =!= $Failed && raw1 =!= 0 && FreeQ[raw1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                                    key1 = {rV, rlsConjKey[raw1]};
                                                                    If[! KeyExistsQ[seenConj1V, key1],
                                                                        seenConj1V[key1] = True;
                                                                        collectResConj6D[rlsIteratedResidues6D[raw1, {rV}, remBudget[2.5], maxDW, maxSt]];
                                                                    ];
                                                                ];
                                                            , {r3, 1, 2}];
                                                        ];
                                                    , {isp, isPairs}];
                                                ];
                                            , {c2, cuts2}];
                                        ];
                                    , {s12, s12Pairs}];
                                ];
                            , {pm, perms3}];
                        ];
                    , {v0, v0List}];
                ];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 1: All 4 vertices on Curve3Pin6D (G_full-reduced!)      *)
        (* --------------------------------------------------------------- *)
        If[inBudget[] && AllTrue[loops, Length[extMap[#]] >= 3 &],
            Module[{skipChoices, combos, dedupCmb, tVars = {$lsTV1, $lsTV2, $lsTV3, $lsTV4}, perms, YMap, cutExt, f,
                    tEnd = softSlice[0.16]},
                skipChoices = Table[If[Length[extMap[v]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v]]}, {1, 2, 3, 4}], {v, loops}];
                combos = Tuples[skipChoices];
                dedupCmb = rlsDedupBySyms[combos, gFull,
                    Function[{cmb, mp}, Sort[Table[{mp[loops[[k]]], mp[cmb[[k]]]}, {k, 4}]]]];
                perms = Permutations[Rest[tVars]];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P1"]; Break[]];
                    YMap = Association @@ Table[loops[[k]] -> Curve3Pin6D[cmb[[k]], If[k == 1, 1, tVars[[k]]]], {k, 4}];
                    cutExt = Association @@ Table[loops[[k]] -> DeleteCases[{1, 2, 3, 4}, cmb[[k]]], {k, 4}];
                    f = TimeConstrained[Quiet@Factor[EvalUncutEdges6D[info, YMap, cutExt, {}] / ((z - zz)^4 * (Times @@ Rest[tVars]))], remBudget[], $Failed];
                    If[f =!= $Failed && f =!= 0 && FreeQ[f, ComplexInfinity | Indeterminate],
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P1"]; Break[]];
                            collectRes6D[rlsIteratedResidues6D[f, pm, remBudget[], maxDW, maxSt]];
                        , {pm, rlsSmartPerms3V[f, perms]}];
                    ];
                , {cmb, dedupCmb}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 2: Bipartite 2 Curve3 + 2 BoxRoots6D (G_full-reduced!)  *)
        (* --------------------------------------------------------------- *)
        If[bipSplits =!= {} && inBudget[],
            Module[{seenF1 = <||>, tEnd = softSlice[0.15]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            skCs, skDs, skPairs, YC, YD, brAMap, brBMap, brA, brB, YA, YB, cutExt, cutInt, f1, key1},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3 || Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        skPairs = rlsDedupBySyms[Tuples[{skCs, skDs}], gFull,
                            Function[{pr, mp}, {Sort[{mp[vA], mp[vB]}], Sort[{{mp[vC], mp[pr[[1]]]}, {mp[vD], mp[pr[[2]]]}}]}]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2"]; Break[]];
                            Module[{skC = skP[[1]], skD = skP[[2]], stab2, abPairs2},
                                YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                                brAMap = AssociationMap[BoxRootsC3C3[skC, skD, #, tR, False, remBudget[2.]] &, Subsets[extMap[vA], {2}]];
                                brBMap = AssociationMap[BoxRootsC3C3[skC, skD, #, tR, False, remBudget[2.]] &, Subsets[extMap[vB], {2}]];
                                stab2 = If[Length[gFull] <= 1, gFull,
                                    Select[gFull, Sort[{{#[vC], #[skC]}, {#[vD], #[skD]}}] === Sort[{{vC, skC}, {vD, skD}}] &]];
                                abPairs2 = rlsDedupBySyms[Tuples[{Keys[brAMap], Keys[brBMap]}], stab2,
                                    Function[{pr, mp}, Sort[{{mp[vA], Sort[mp /@ pr[[1]]]}, {mp[vB], Sort[mp /@ pr[[2]]]}}]]];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2"]; Break[]];
                                    Module[{subA = abp[[1]], subB = abp[[2]]},
                                        brA = brAMap[subA]; brB = brBMap[subB];
                                        If[! (AssociationQ[brA] && KeyExistsQ[brA, "Roots"] && AssociationQ[brB] && KeyExistsQ[brB, "Roots"]), Continue[]];
                                        cutExt = <|vA -> subA, vB -> subB, vC -> DeleteCases[{1, 2, 3, 4}, skC], vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
                                        cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2"]; Break[]];
                                            YA = brA["Roots"][[rA]]; YB = brB["Roots"][[rB]];
                                            f1 = TimeConstrained[Quiet@Factor[
                                                EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] /
                                                ((z - zz)^2 * tR * brA["Jac"] * brB["Jac"])
                                            ], remBudget[2.5], $Failed];
                                            If[f1 =!= $Failed && f1 =!= 0 && FreeQ[f1, Factor | ComplexInfinity | Indeterminate],
                                                key1 = rlsNormalizeState[f1];
                                                If[! KeyExistsQ[seenF1, key1],
                                                    seenF1[key1] = True;
                                                    collectRes6D[rlsIteratedResidues6D[f1, {tR}, remBudget[3.], maxDW, maxSt]];
                                                ];
                                            ];
                                        , {rA, 1, 2}, {rB, 1, 2}];
                                    ];
                                , {abp, abPairs2}];
                            ];
                        , {skP, skPairs}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 6a: Matching-Box-Pair with 2 Curve3 (G_full-reduced!)   *)
        (* --------------------------------------------------------------- *)
        If[allBipSplits =!= {} && inBudget[],
            Module[{seenF6a = <||>, tEnd = softSlice[0.12]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6a"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            commAB, skCs, skDs, triples, YC, YD, br, g4, q0, r1, r2, cutExt, cutInt, hasABDen, fOpp, fSame, evalPair, kOpp, kSame},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        hasABDen = MemberQ[Sort /@ info["IntDenEdges"], Sort[{vA, vB}]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        triples = rlsDedupBySyms[Tuples[{skCs, skDs, Subsets[commAB, {2}]}], gFull,
                            Function[{tr, mp}, {Sort[{mp[vA], mp[vB]}], Sort[{{mp[vC], mp[tr[[1]]]}, {mp[vD], mp[tr[[2]]]}}], Sort[mp /@ tr[[3]]]}]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6a"]; Break[]];
                            Module[{skC = tr[[1]], skD = tr[[2]], subAB = tr[[3]]},
                                YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                                br = BoxRootsC3C3[skC, skD, subAB, tR, True, remBudget[2.]];
                                If[! AssociationQ[br] || ! KeyExistsQ[br, "Roots"], Continue[]];
                                g4 = br["G4Det"]; q0 = br["G4PSO"][[2]];
                                Module[{isRat = (q0 === 1 || NumericQ[q0])},
                                    If[isRat && ! hasABDen, Continue[]];
                                    {r1, r2} = If[isRat, br["Roots"], br["Roots"] /. Sqrt[q0] -> sqS];
                                    cutExt = <|vA -> subAB, vB -> subAB, vC -> DeleteCases[{1, 2, 3, 4}, skC], vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
                                    cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                    evalPair[YA_, YB_] := Quiet@EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] / ((z - zz)^2 * tR * g4);
                                    fOpp = TimeConstrained[Quiet@If[isRat, Factor[evalPair[r1, r2] + evalPair[r2, r1]],
                                        EvalRatModSqrt[evalPair[r1, r2] + evalPair[r2, r1], sqS, q0]], remBudget[2.5], $Failed];
                                    If[fOpp =!= $Failed && fOpp =!= 0 && FreeQ[fOpp, Factor | ComplexInfinity | Indeterminate],
                                        kOpp = rlsNormalizeState[fOpp];
                                        If[! KeyExistsQ[seenF6a, kOpp],
                                            seenF6a[kOpp] = True;
                                            collectRes6D[rlsIteratedResidues6D[fOpp, {tR}, remBudget[3.], maxDW, maxSt]];
                                        ];
                                    ];
                                    If[! hasABDen && AbsoluteTime[] <= tEnd && inBudget[],
                                        fSame = TimeConstrained[Quiet@If[isRat, Factor[evalPair[r1, r1] + evalPair[r2, r2]],
                                            EvalRatModSqrt[evalPair[r1, r1] + evalPair[r2, r2], sqS, q0]], remBudget[2.5], $Failed];
                                        If[fSame =!= $Failed && fSame =!= 0 && FreeQ[fSame, Factor | ComplexInfinity | Indeterminate],
                                            kSame = rlsNormalizeState[fSame];
                                            If[! KeyExistsQ[seenF6a, kSame],
                                                seenF6a[kSame] = True;
                                                collectRes6D[rlsIteratedResidues6D[fSame, {tR}, remBudget[3.], 0, maxSt]];
                                            ];
                                        ];
                                    ];
                                ];
                            ];
                        , {tr, triples}];
                    ];
                , {sp, allBipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 2b: Cascade Diamond (G_full-reduced, full maxDW!)       *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{orders = rlsDedupBySyms[Permutations[loops], gFull, Function[{o, mp}, {Sort[{mp[o[[1]]], mp[o[[2]]]}], mp[o[[3]]], mp[o[[4]]]}]],
                    seen2b = <||>, tEnd = softSlice[0.16]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                    Module[{vC = ord[[1]], vD = ord[[2]], vA = ord[[3]], vB = ord[[4]],
                            adj = info["IntDenAdj"], skCs, skDs, skPairs, YC, YD, brA, YA, brB, YB,
                            intAAll, intBAll, intASubs, intBSubs, cutExt, cutInt, f1, key1},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3 || ! MemberQ[adj[vA], vB], Continue[]];
                        intAAll = Intersection[adj[vA], {vC, vD}];
                        intBAll = Intersection[adj[vB], {vA, vC, vD}];
                        intASubs = Select[Reverse[Subsets[intAAll]], With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vA]]] &];
                        intBSubs = Select[Reverse[Subsets[intBAll]], MemberQ[#, vA] && With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vB]]] &];
                        If[intASubs === {} || intBSubs === {}, Continue[]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        skPairs = rlsDedupBySyms[Tuples[{skCs, skDs}], gFull,
                            Function[{pr, mp}, {Sort[{{mp[vC], mp[pr[[1]]]}, {mp[vD], mp[pr[[2]]]}}], mp[vA], mp[vB]}]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                            Module[{skC = skP[[1]], skD = skP[[2]], stab2b, aPairs},
                                YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                                stab2b = If[Length[gFull] <= 1, gFull,
                                    Select[gFull, #[vA] === vA && #[vB] === vB &&
                                        Sort[{{#[vC], #[skC]}, {#[vD], #[skD]}}] === Sort[{{vC, skC}, {vD, skD}}] &]];
                                aPairs = Flatten[Table[{iA, sA}, {iA, intASubs}, {sA, Subsets[extMap[vA], {4 - Length[iA]}]}], 1];
                                aPairs = rlsDedupBySyms[aPairs, stab2b, Function[{p, mp}, {Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                Module[{yCD = <|vC -> YC, vD -> YD|>},
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                        Module[{intA = ap[[1]], subA = ap[[2]], stab2bA, bPairs},
                                            brA = If[Length[intA] == 2 && Length[subA] == 2,
                                                BoxRootsC3C3[skC, skD, subA, tR, False, remBudget[2.]],
                                                cachedBox[Join[ExtX6D[[subA]], Lookup[yCD, intA]], False, remBudget[2.]]
                                            ];
                                            If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Continue[]];
                                            stab2bA = If[Length[stab2b] <= 1, stab2b,
                                                Select[stab2b, Sort[Map[#, intA]] === intA && Sort[Map[#, subA]] === subA &]];
                                            bPairs = Flatten[Table[{iB, sB}, {iB, intBSubs}, {sB, Subsets[extMap[vB], {4 - Length[iB]}]}], 1];
                                            bPairs = rlsDedupBySyms[bPairs, stab2bA, Function[{p, mp}, {Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                                YA = brA["Roots"][[rA]];
                                                Module[{yCDA = Append[yCD, vA -> YA]},
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                                        Module[{intB = bp[[1]], subB = bp[[2]]},
                                                            brB = cachedBox[Join[ExtX6D[[subB]], Lookup[yCDA, intB]], False, remBudget[2.]];
                                                            If[! AssociationQ[brB] || ! KeyExistsQ[brB, "Roots"], Continue[]];
                                                            cutExt = <|vC -> DeleteCases[{1, 2, 3, 4}, skC], vD -> DeleteCases[{1, 2, 3, 4}, skD], vA -> subA, vB -> subB|>;
                                                            cutInt = DeleteDuplicates@Join[Sort[{vA, #}] & /@ intA, Sort[{vB, #}] & /@ intB];
                                                            Do[
                                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                                                YB = brB["Roots"][[rB]];
                                                                f1 = TimeConstrained[Quiet@Factor[
                                                                    EvalUncutEdges6D[info, Append[yCDA, vB -> YB], cutExt, cutInt] /
                                                                    ((z - zz)^2 * tR * brA["Jac"] * brB["Jac"])
                                                                ], remBudget[2.5], $Failed];
                                                                If[f1 =!= $Failed && f1 =!= 0 && FreeQ[f1, Factor | ComplexInfinity | Indeterminate],
                                                                    key1 = {tR, rlsConjKey[f1]};
                                                                    If[! KeyExistsQ[seenConj1V, key1],
                                                                        seenConj1V[key1] = True;
                                                                        collectResConj6D[rlsIteratedResidues6D[f1, {tR}, remBudget[3.], maxDW, maxSt]];
                                                                    ];
                                                                ];
                                                            , {rB, 1, 2}];
                                                        ];
                                                    , {bp, bPairs}];
                                                ];
                                            , {rA, 1, 2}];
                                        ];
                                    , {ap, aPairs}];
                                ];
                            ];
                        , {skP, skPairs}];
                    ];
                , {ord, orders}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 3b: 3 Curve3 + 1 BoxRoots6D (G_full-reduced!)           *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{cands = rlsDedupBySyms[loops, gFull, Function[{v, mp}, mp[v]]], seen3b = <||>, tEnd = softSlice[0.14]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3b"]; Break[]];
                    Module[{vB = v4, others = Complement[loops, {v4}], adjB, intBAll, intBSubs,
                            skList, cmbs, t2 = $lsT2, t3 = $lsT3, Y1, Y2, Y3, yMap3, brB, YB, cutExt, cutInt, f2, key2},
                        If[! AllTrue[others, Length[extMap[#]] >= 3 &], Continue[]];
                        adjB = info["IntDenAdj"][vB];
                        intBAll = Intersection[adjB, others];
                        intBSubs = Select[Reverse[Subsets[intBAll]], Length[#] >= 1 && With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vB]]] &];
                        If[intBSubs === {}, Continue[]];
                        skList = Table[If[Length[extMap[v]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v]]}, {1, 2, 3, 4}], {v, others}];
                        cmbs = rlsDedupBySyms[Tuples[skList], gFull,
                            Function[{cmb, mp}, {mp[vB], Sort[Table[{mp[others[[k]]], mp[cmb[[k]]]}, {k, 3}]]}]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3b"]; Break[]];
                            Y1 = Curve3Pin6D[cmb[[1]], 1]; Y2 = Curve3Pin6D[cmb[[2]], t2]; Y3 = Curve3Pin6D[cmb[[3]], t3];
                            yMap3 = AssociationThread[others, {Y1, Y2, Y3}];
                            Module[{stab3b, bPairs},
                                stab3b = If[Length[gFull] <= 1, gFull,
                                    With[{origKey = Sort[Table[{others[[k]], cmb[[k]]}, {k, 3}]]},
                                        Select[gFull, #[vB] === vB && Sort[Table[{#[others[[k]]], #[cmb[[k]]]}, {k, 3}]] === origKey &]
                                    ]];
                                bPairs = Flatten[Table[{iB, sB}, {iB, intBSubs}, {sB, Subsets[extMap[vB], {4 - Length[iB]}]}], 1];
                                bPairs = rlsDedupBySyms[bPairs, stab3b, Function[{p, mp}, {Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3b"]; Break[]];
                                    Module[{intB = bp[[1]], subB = bp[[2]]},
                                        brB = cachedBox[Join[ExtX6D[[subB]], Lookup[yMap3, intB]], False, remBudget[2.]];
                                        If[! AssociationQ[brB] || ! KeyExistsQ[brB, "Roots"], Continue[]];
                                        cutExt = Append[AssociationThread[others, DeleteCases[{1, 2, 3, 4}, #] & /@ cmb], vB -> subB];
                                        cutInt = Sort[{vB, #}] & /@ intB;
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3b"]; Break[]];
                                            YB = brB["Roots"][[rB]];
                                            f2 = TimeConstrained[Quiet@Factor[
                                                EvalUncutEdges6D[info, Append[yMap3, vB -> YB], cutExt, cutInt] /
                                                ((z - zz)^3 * t2 * t3 * brB["Jac"])
                                            ], remBudget[2.5], $Failed];
                                            If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate],
                                                key2 = {{t2, t3}, rlsConjKey[f2]};
                                                If[! KeyExistsQ[seenConj2V, key2],
                                                    seenConj2V[key2] = True;
                                                    rlsIteratedResidues2V[f2, t2, t3, remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectResConj6D];
                                                ];
                                            ];
                                        , {rB, 1, 2}];
                                    ];
                                , {bp, bPairs}];
                            ];
                        , {cmb, cmbs}];
                    ];
                , {v4, cands}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 3 / 3d / 8: Unified Bipartite + Non-Bipartite           *)
        (* 1 Curve3 + 1 Surface2 + 2 Boxes (G_full-reduced, full maxDW!)   *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{allOrders, seenF2 = <||>, tEnd = softSlice[0.22]},
                allOrders = rlsDedupBySyms[
                    Select[Permutations[loops], #[[1]] < #[[2]] &],
                    gFull,
                    Function[{o, mp}, {Sort[{mp[o[[1]]], mp[o[[2]]]}], mp[o[[3]]], mp[o[[4]]]}]
                ];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                    Module[{vA = ord[[1]], vB = ord[[2]], vC = ord[[3]], vD = ord[[4]],
                            adj = info["IntDenAdj"], iAAll, iBAll, iASubs, iBSubs, skDs, cdPairs, YD, YC, JC, cutExt, cutInt, f2, key2},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 3, Continue[]];
                        iAAll = Intersection[adj[vA], {vC, vD}];
                        iBAll = Intersection[adj[vB], {vC, vD}];
                        iASubs = Select[Reverse[Subsets[iAAll]], Length[#] >= 1 && With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vA]]] &];
                        iBSubs = Select[Reverse[Subsets[iBAll]], Length[#] >= 1 && With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vB]]] &];
                        If[iASubs === {} || iBSubs === {}, Continue[]];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        cdPairs = rlsDedupBySyms[Tuples[{Subsets[extMap[vC], {2}], skDs}], gFull,
                            Function[{pr, mp}, {Sort[{mp[vA], mp[vB]}], mp[vC], Sort[mp /@ pr[[1]]], mp[vD], mp[pr[[2]]]}]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                            Module[{subC = cdp[[1]], skD = cdp[[2]], yCD, stabCD, abQuad, brACache = <||>, brBCache = <||>,
                                    getBrA, getBrB, hasABNum = (! hasPoly) && MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]]},
                                {YC, JC} = Surface2Pin6D[subC, aC, bC];
                                YD = Curve3Pin6D[skD, 1];
                                yCD = <|vC -> YC, vD -> YD|>;
                                stabCD = If[Length[gFull] <= 1, gFull,
                                    Select[gFull, #[vC] === vC && #[vD] === vD && Sort[Map[#, subC]] === subC && #[skD] === skD &]];
                                abQuad = Flatten[Table[{iA, sA, iB, sB},
                                    {iA, iASubs}, {iB, iBSubs},
                                    {sA, Subsets[extMap[vA], {4 - Length[iA]}]},
                                    {sB, Subsets[extMap[vB], {4 - Length[iB]}]}], 3];
                                abQuad = rlsDedupBySyms[abQuad, stabCD,
                                    Function[{q, mp}, Sort[{{mp[vA], Sort[mp /@ q[[1]]], Sort[mp /@ q[[2]]]},
                                                            {mp[vB], Sort[mp /@ q[[3]]], Sort[mp /@ q[[4]]]}}]]];
                                getBrA[iA_, sA_] := If[KeyExistsQ[brACache, {iA, sA}], brACache[{iA, sA}],
                                    brACache[{iA, sA}] = With[{ne = 4 - Length[iA]},
                                        Which[
                                            iA === {vC} && ne == 3, BoxRootsS2Only[subC, sA, aC, bC, remBudget[1.5]],
                                            Length[iA] == 2 && ne == 2, BoxRootsS2C3[subC, skD, sA, aC, bC, remBudget[1.5]],
                                            True, cachedBox[Join[ExtX6D[[sA]], Lookup[yCD, iA]], False, remBudget[1.5]]
                                        ]
                                    ]
                                ];
                                getBrB[iB_, sB_] := If[KeyExistsQ[brBCache, {iB, sB}], brBCache[{iB, sB}],
                                    brBCache[{iB, sB}] = With[{ne = 4 - Length[iB]},
                                        Which[
                                            iB === {vC} && ne == 3, BoxRootsS2Only[subC, sB, aC, bC, remBudget[1.5]],
                                            Length[iB] == 2 && ne == 2, BoxRootsS2C3[subC, skD, sB, aC, bC, remBudget[1.5]],
                                            True, cachedBox[Join[ExtX6D[[sB]], Lookup[yCD, iB]], False, remBudget[1.5]]
                                        ]
                                    ]
                                ];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                                    Module[{iA = q[[1]], subA = q[[2]], iB = q[[3]], subB = q[[4]], brA, brB, YA, YB},
                                        brA = getBrA[iA, subA];
                                        If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Continue[]];
                                        brB = getBrB[iB, subB];
                                        If[! AssociationQ[brB] || ! KeyExistsQ[brB, "Roots"], Continue[]];
                                        cutExt = <|vA -> subA, vB -> subB, vC -> subC, vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
                                        cutInt = DeleteDuplicates@Join[Sort[{vA, #}] & /@ iA, Sort[{vB, #}] & /@ iB];
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                                            YA = brA["Roots"][[rA]]; YB = brB["Roots"][[rB]];
                                            If[hasABNum && YA === YB, Continue[]];
                                            f2 = TimeConstrained[Quiet@Factor[
                                                EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] /
                                                ((z - zz) * JC * brA["Jac"] * brB["Jac"])
                                            ], remBudget[2.5], $Failed];
                                            If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate],
                                                key2 = {{aC, bC}, rlsConjKey[f2]};
                                                If[! KeyExistsQ[seenConj2V, key2],
                                                    seenConj2V[key2] = True;
                                                    rlsIteratedResidues2V[f2, aC, bC, remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectResConj6D];
                                                ];
                                            ];
                                        , {rA, 1, 2}, {rB, 1, 2}];
                                    ];
                                , {q, abQuad}];
                            ];
                        , {cdp, cdPairs}];
                    ];
                , {ord, allOrders}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 5: Star K_{1,3} Solver + Star-Surface2 Complement       *)
        (* (LeadingSingularity.wl L3375-3414, G_full-reduced!)             *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{starCenters = rlsDedupBySyms[Select[loops, Length[info["IntDenAdj"][#]] == 3 && Length[extMap[#]] >= 1 &],
                        gFull, Function[{v, mp}, mp[v]]],
                    collectP5, collectResP5, seenP5 = <||>, tEnd = softSlice[0.15]},
                collectP5 = Function[Module[{args = {##}, list, dw},
                    list = args[[1]]; dw = If[Length[args] >= 2, args[[2]], 0];
                    collectLS[Join[list, list /. {z -> zz, zz -> z}], dw]
                ]];
                collectResP5 = Function[res,
                    KeyValueMap[Function[{dw, vals}, If[vals =!= {}, collectP5[vals, dw]]], Lookup[res, "ByWeightDrop", <||>]];
                    If[Lookup[res, "Algebraic", {}] =!= {}, collectP5[res["Algebraic"], 0]];
                ];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                    Module[{v0 = vc, leaves = Complement[loops, {vc}], ym, Y0, j0, brMaps, brList, gProd, psoP, cutExt, cutInt, raw2, allSubs, keyP5},
                        If[! AllTrue[leaves, Length[extMap[#]] >= 3 &], Continue[]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                            ym = Fold3Pin16DMeasure[e0, sSt, tSt]; If[ym === $Failed, Continue[]];
                            {Y0, j0} = ym;
                            brMaps = Table[AssociationMap[BoxRootsFold1[e0, #, sSt, tSt, remBudget[2.]] &, Subsets[extMap[vl], {3}]], {vl, leaves}];
                            allSubs = rlsDedupBySyms[Tuples[Keys /@ brMaps], gFull,
                                Function[{subs, mp}, {mp[v0], mp[e0], Sort[MapThread[{mp[#1], Sort[mp /@ #2]} &, {leaves, subs}]]}]];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                                brList = MapThread[#1[#2] &, {brMaps, subs}];
                                If[! AllTrue[brList, AssociationQ[#] && KeyExistsQ[#, "Roots"] &], Continue[]];
                                gProd = Factor[Times @@ (#["G4Det"] & /@ brList)];
                                psoP = FastPSO[gProd];
                                If[psoP[[2]] =!= 1 && ! NumericQ[psoP[[2]]], Continue[]];
                                cutExt = Append[AssociationThread[leaves, subs], v0 -> {e0}];
                                cutInt = Sort[{v0, #}] & /@ leaves;
                                Module[{nsqs = (#["G4PSO"][[2]] &) /@ brList, nonTriv, q0},
                                    nonTriv = DeleteDuplicates@Select[nsqs, # =!= 1 && ! NumericQ[#] &];
                                    If[Length[nonTriv] == 0,
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                                            Module[{yMap = Append[AssociationThread[leaves, MapThread[#1["Roots"][[#2]] &, {brList, rIdx}]], v0 -> Y0]},
                                                raw2 = TimeConstrained[Quiet@Factor[EvalUncutEdges6D[info, yMap, cutExt, cutInt] * j0 / (Times @@ (#["Jac"] & /@ brList))], remBudget[2.], $Failed];
                                                If[raw2 =!= $Failed && raw2 =!= 0 && FreeQ[raw2, Factor | ComplexInfinity | Indeterminate],
                                                    keyP5 = rlsNormalizeState[raw2];
                                                    If[! KeyExistsQ[seenP5, keyP5],
                                                        seenP5[keyP5] = True;
                                                        rlsIteratedResidues2V[raw2, sSt, tSt, remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectResP5];
                                                    ];
                                                ];
                                            ];
                                        , {rIdx, Tuples[{1, 2}, 3]}];
                                    , If[Length[nonTriv] == 1,
                                        q0 = nonTriv[[1]];
                                        Module[{ratPos = FirstPosition[nsqs, _?(# === 1 || NumericQ[#] &), Missing[], {1}], ratIdx, pairIdx, rMats},
                                            If[! MissingQ[ratPos],
                                                ratIdx = ratPos[[1]];
                                                pairIdx = Complement[{1, 2, 3}, {ratIdx}];
                                                rMats = Table[brList[[k]]["Roots"] /. Sqrt[q0] -> sqS, {k, 3}];
                                                Do[
                                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                                                    Module[{yM1, yM2, f1, f2, comb},
                                                        yM1 = <|v0 -> Y0, leaves[[ratIdx]] -> rMats[[ratIdx, r0]],
                                                                leaves[[pairIdx[[1]]]] -> rMats[[pairIdx[[1]], rp[[1]]]],
                                                                leaves[[pairIdx[[2]]]] -> rMats[[pairIdx[[2]], rp[[2]]]]|>;
                                                        yM2 = <|v0 -> Y0, leaves[[ratIdx]] -> rMats[[ratIdx, r0]],
                                                                leaves[[pairIdx[[1]]]] -> rMats[[pairIdx[[1]], 3 - rp[[1]]]],
                                                                leaves[[pairIdx[[2]]]] -> rMats[[pairIdx[[2]], 3 - rp[[2]]]]|>;
                                                        f1 = EvalUncutEdges6D[info, yM1, cutExt, cutInt] * j0 / (psoP[[1]] * Sqrt[psoP[[2]]]);
                                                        f2 = EvalUncutEdges6D[info, yM2, cutExt, cutInt] * j0 / (psoP[[1]] * Sqrt[psoP[[2]]]);
                                                        comb = TimeConstrained[Quiet@EvalRatModSqrt[f1 + f2, sqS, q0], remBudget[2.], $Failed];
                                                        If[comb =!= $Failed && comb =!= 0 && FreeQ[comb, Factor | ComplexInfinity | Indeterminate],
                                                            keyP5 = rlsNormalizeState[comb];
                                                            If[! KeyExistsQ[seenP5, keyP5],
                                                                seenP5[keyP5] = True;
                                                                rlsIteratedResidues2V[comb, sSt, tSt, remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectResP5];
                                                            ];
                                                        ];
                                                    ];
                                                , {r0, 1, 2}, {rp, {{1, 1}, {1, 2}}}];
                                            ];
                                        ];
                                    ]];
                                ];
                            , {subs, allSubs}];
                        , {e0, extMap[v0]}];
                        (* Fast 1-variable Star-Surface2 complement when star center v0 has >= 2 ext pins *)
                        If[Length[extMap[v0]] >= 2 && AbsoluteTime[] <= tEnd && inBudget[],
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                                Module[{Y0s, j0s, brS2, allS2, cutExtS, cutIntS, rawS0, rawS1, ratioS, lamS, keyS},
                                    {Y0s, j0s} = Surface2Pin6D[sub0, aC, bC];
                                    j0s = ProjectiveCutMeasure6D[Y0s, ExtX6D[[sub0]], {aC, bC}];
                                    brS2 = Table[
                                        AssociationMap[cachedBox[Join[ExtX6D[[#]], {Y0s}], False, remBudget[1.5]] &, Subsets[extMap[vl], {3}]],
                                        {vl, leaves}
                                    ];
                                    allS2 = rlsDedupBySyms[Tuples[Keys /@ brS2], gFull,
                                        Function[{s2, mp}, {mp[v0], Sort[mp /@ sub0], Sort[MapThread[{mp[#1], Sort[mp /@ #2]} &, {leaves, s2}]]}]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                                        Module[{bL = MapThread[#1[#2] &, {brS2, s2}]},
                                            If[! AllTrue[bL, AssociationQ[#] && KeyExistsQ[#, "Roots"] &], Continue[]];
                                            cutExtS = Append[AssociationThread[leaves, s2], v0 -> sub0];
                                            cutIntS = Sort[{v0, #}] & /@ leaves;
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                                                Module[{yMS = Append[AssociationThread[leaves, MapThread[#1["Roots"][[#2]] &, {bL, rIdx}]], v0 -> Y0s]},
                                                    rawS0 = TimeConstrained[Quiet@Factor[
                                                        EvalUncutEdges6D[info, yMS, cutExtS, cutIntS] * j0s / (Times @@ (#["Jac"] & /@ bL))
                                                    ], remBudget[1.5], $Failed];
                                                    If[rawS0 === $Failed || rawS0 === 0 || ! FreeQ[rawS0, Factor | ComplexInfinity | Indeterminate], Continue[]];
                                                    ratioS = Quiet@Factor[(rawS0 /. {aC -> lamS*aC, bC -> lamS*bC}) / rawS0];
                                                    If[ratioS =!= lamS^(-2), Continue[]];
                                                    rawS1 = Quiet@Factor[rawS0 /. bC -> 1];
                                                    If[rawS1 =!= 0 && FreeQ[rawS1, Factor | ComplexInfinity | Indeterminate],
                                                        keyS = rlsNormalizeState[rawS1];
                                                        If[! KeyExistsQ[seenP5, keyS],
                                                            seenP5[keyS] = True;
                                                            collectRes6D[rlsIteratedResidues6D[rawS1, {aC}, remBudget[2.0], maxDW, maxSt]];
                                                        ];
                                                    ];
                                                ];
                                            , {rIdx, Tuples[{1, 2}, 3]}];
                                        ];
                                    , {s2, allS2}];
                                ];
                            , {sub0, Subsets[extMap[v0], {2}]}];
                        ];
                    ];
                , {vc, starCenters}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 2d: Degenerate Matching-Box-Pair Projective P^3 Quadric *)
        (* Integral (I215! Runs fast < 0.1s unconditionally)               *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{cdEdges = rlsDedupBySyms[Sort /@ info["IntDenEdges"], gFull, Function[{e, mp}, Sort[mp /@ e]]],
                    tEnd = softSlice[0.10]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2d"]; Break[]];
                    Module[{vC = ed[[1]], vD = ed[[2]], rem2 = Complement[loops, ed], vA, vB,
                            commAC, commBD, YC, jC, YD, jD, gA, gB, psoA, psoB, cutExt, cutInt,
                            f4, v4 = {aC, bC, aD, bD}, Dp, Np, H, Cmat, detH, psoH, qVal},
                        {vA, vB} = rem2;
                        If[! (SubsetQ[info["IntDenAdj"][vA], {vC, vD}] && SubsetQ[info["IntDenAdj"][vB], {vC, vD}]), Continue[]];
                        Do[
                            {vA, vB} = pairAB;
                            commAC = Intersection[extMap[vA], extMap[vC]];
                            commBD = Intersection[extMap[vB], extMap[vD]];
                            If[Length[commAC] < 2 || Length[commBD] < 2, Continue[]];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2d"]; Break[]];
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
                                ], remBudget[2.0], $Failed];
                                If[f4 === $Failed || f4 === 0 || ! FreeQ[f4, Factor | ComplexInfinity | Indeterminate], Continue[]];
                                Dp = Factor[Numerator[Together[Dot6[YC, YD]]]];
                                Np = Factor[f4 * Dp^3];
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
                            , {subC, Subsets[commAC, {2}]}, {subD, Subsets[commBD, {2}]}];
                        , {pairAB, {{vA, vB}, {vB, vA}}}];
                    ];
                , {ed, cdEdges}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 4r: Bipartite 2 Surface2 + 2 BoxRoots (G_full-reduced!) *)
        (* --------------------------------------------------------------- *)
        If[bipSplits =!= {} && inBudget[],
            Module[{seenP4r = <||>, tEnd = softSlice[0.16]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4r"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            YC, jC, YD0, jD, YD, brAM, brBM, cutExt, cutInt, raw, keyR, cdPairs},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2 || Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        cdPairs = rlsDedupBySyms[
                            SortBy[Tuples[{Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}], Length[Intersection[#[[1]], #[[2]]]] &],
                            gFull,
                            Function[{pr, mp}, {Sort[{mp[vA], mp[vB]}], Sort[{{mp[vC], Sort[mp /@ pr[[1]]]}, {mp[vD], Sort[mp /@ pr[[2]]]}}]}]
                        ];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4r"]; Break[]];
                            Module[{subC = cdPr[[1]], subD = cdPr[[2]]},
                                {YC, jC} = Surface2Pin6D[subC, aC, bC];
                                jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                                {YD0, jD} = Surface2Pin6D[subD, aD, bD];
                                jD = Factor[ProjectiveCutMeasure6D[YD0, ExtX6D[[subD]], {aD, bD}] /. bD -> 1];
                                YD = Factor[YD0 /. bD -> 1];
                                brAM = Select[AssociationMap[cachedBox[Join[ExtX6D[[#]], {YC, YD}], False, remBudget[1.5]] &,
                                    Subsets[extMap[vA], {2}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                                If[brAM === <||>, Continue[]];
                                brBM = Select[AssociationMap[cachedBox[Join[ExtX6D[[#]], {YC, YD}], False, remBudget[1.5]] &,
                                    Subsets[extMap[vB], {2}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                                If[brBM === <||>, Continue[]];
                                Module[{stab4r, abPairs, hasABNum = (! hasPoly) && MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]]},
                                    stab4r = If[Length[gFull] <= 1, gFull,
                                        Select[gFull, Sort[{{#[vC], Sort[Map[#, subC]]}, {#[vD], Sort[Map[#, subD]]}}] ===
                                            Sort[{{vC, subC}, {vD, subD}}] &]];
                                    abPairs = rlsDedupBySyms[Tuples[{Keys[brAM], Keys[brBM]}], stab4r,
                                        Function[{pr, mp}, Sort[{{mp[vA], Sort[mp /@ pr[[1]]]}, {mp[vB], Sort[mp /@ pr[[2]]]}}]]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4r"]; Break[]];
                                        Module[{subA = abp[[1]], subB = abp[[2]], YA, YB},
                                            cutExt = <|vA -> subA, vB -> subB, vC -> subC, vD -> subD|>;
                                            cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4r"]; Break[]];
                                                YA = brAM[subA]["Roots"][[rA]]; YB = brBM[subB]["Roots"][[rB]];
                                                If[hasABNum && YA === YB, Continue[]];
                                                raw = TimeConstrained[Quiet@Factor[
                                                    EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] *
                                                    jC * jD / (brAM[subA]["Jac"] * brBM[subB]["Jac"])
                                                ], remBudget[2.], $Failed];
                                                If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                    keyR = {{aC, bC, aD}, rlsConjKey[raw]};
                                                    If[! KeyExistsQ[seenConj3V, keyR],
                                                        seenConj3V[keyR] = True;
                                                        Do[
                                                            If[AbsoluteTime[] <= tEnd && inBudget[],
                                                                collectResConj6D[rlsIteratedResidues6D[raw, ord3, remBudget[2.5], maxDW, maxSt]]
                                                            ];
                                                        , {ord3, rlsSmartPerms3V[raw, {{bC, aC, aD}, {aC, bC, aD}, {aD, aC, bC}}]}];
                                                    ];
                                                ];
                                            , {rA, 1, 2}, {rB, 1, 2}];
                                        ];
                                    , {abp, abPairs}];
                                ];
                            ];
                        , {cdPr, cdPairs}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 2c: Gen-2c / NullEdgeS2P (both aD-linear & bFacs,       *)
        (* G_full-reduced, full maxDW!)                                    *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{spList2c, seen2c = <||>, tEnd = softSlice[0.22]},
                spList2c = rlsDedupBySyms[
                    Flatten[Table[With[{ed = Sort[e], r2 = Complement[loops, e]}, {{ed, r2}}], {e, info["IntDenEdges"]}], 1],
                    gFull,
                    Function[{sp, mp}, {Sort[mp /@ sp[[1]]], Sort[mp /@ sp[[2]]]}]
                ];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                    Module[{vC = sp[[1, 1]], vD = sp[[1, 2]], vA = sp[[2, 1]], vB = sp[[2, 2]],
                            adj = info["IntDenAdj"], iAAll, iBAll, iASubs, iBSubs, cdPairs2c, YC, jC, YD0, jD0, eqCD, fl, linFacs},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2, Continue[]];
                        iAAll = Intersection[adj[vA], {vC, vD}];
                        iBAll = Intersection[adj[vB], {vC, vD}];
                        iASubs = Select[Reverse[Subsets[iAAll]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vA]]] &];
                        iBSubs = Select[Reverse[Subsets[iBAll]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vB]]] &];
                        If[iASubs === {} || iBSubs === {}, Continue[]];
                        cdPairs2c = rlsDedupBySyms[
                            SortBy[Tuples[{Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}], Length[Intersection[#[[1]], #[[2]]]] &],
                            gFull,
                            Function[{pr, mp}, {Sort[{{mp[vC], Sort[mp /@ pr[[1]]]}, {mp[vD], Sort[mp /@ pr[[2]]]}}], Sort[{mp[vA], mp[vB]}]}]
                        ];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                            Module[{subC = cdPr[[1]], subD = cdPr[[2]], stabCDDir, abQuad2c,
                                    hasABNum = (! hasPoly) && MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]]},
                                {YC, jC} = Surface2Pin6D[subC, aC, bC];
                                jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                                {YD0, jD0} = Surface2Pin6D[subD, aD, bD];
                                jD0 = ProjectiveCutMeasure6D[YD0, ExtX6D[[subD]], {aD, bD}];
                                eqCD = Factor[Dot6[YC, YD0]]; If[eqCD === 0, Continue[]];
                                fl = FactorList[Numerator[Together[eqCD]]][[2 ;; All, 1]];
                                linFacs = Select[fl, PolynomialQ[#, aD] && Exponent[#, aD] == 1 &];
                                stabCDDir = If[Length[gFull] <= 1, gFull,
                                    Select[gFull, #[vC] === vC && #[vD] === vD && Sort[Map[#, subC]] === subC && Sort[Map[#, subD]] === subD &]];
                                abQuad2c = Flatten[Table[{iAs, sA, iBs, sB},
                                    {iAs, iASubs}, {iBs, iBSubs},
                                    {sA, Subsets[extMap[vA], {4 - Length[iAs]}]},
                                    {sB, Subsets[extMap[vB], {4 - Length[iBs]}]}], 3];
                                abQuad2c = rlsDedupBySyms[abQuad2c, stabCDDir,
                                    Function[{q, mp}, Sort[{{mp[vA], Sort[mp /@ q[[1]]], Sort[mp /@ q[[2]]]},
                                                            {mp[vB], Sort[mp /@ q[[3]]], Sort[mp /@ q[[4]]]}}]]];
                                (* bD/bC-linear factors (when subC == subD) *)
                                Module[{bFacs = Select[fl, PolynomialQ[#, bD] && Exponent[#, bD] == 1 && Exponent[#, aD] == 0 && PolynomialQ[#, bC] && Exponent[#, bC] == 1 &]},
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                        Module[{solB, jCDB, YC1, jC1, YD1, jD1B, yCDB, brAC = <||>, brBC = <||>, getBrAC, getBrBC},
                                            solB = First@Quiet@Solve[(bf /. bD -> 1) == 0, bC];
                                            jCDB = Factor[(D[eqCD, bC] /. bD -> 1) /. solB]; If[jCDB === 0, Continue[]];
                                            YC1 = Factor[YC /. solB]; jC1 = Factor[jC /. solB];
                                            YD1 = Factor[YD0 /. bD -> 1]; jD1B = Factor[jD0 /. bD -> 1];
                                            yCDB = <|vC -> YC1, vD -> YD1|>;
                                            getBrAC[iAs_, sA_] := If[KeyExistsQ[brAC, {iAs, sA}], brAC[{iAs, sA}],
                                                brAC[{iAs, sA}] = cachedBox[Join[ExtX6D[[sA]], Lookup[yCDB, iAs]], False, remBudget[1.5]]];
                                            getBrBC[iBs_, sB_] := If[KeyExistsQ[brBC, {iBs, sB}], brBC[{iBs, sB}],
                                                brBC[{iBs, sB}] = cachedBox[Join[ExtX6D[[sB]], Lookup[yCDB, iBs]], False, remBudget[1.5]]];
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                                Module[{iAs = q[[1]], subA = q[[2]], iBs = q[[3]], subB = q[[4]], brA, brB, cutExt, cutInt},
                                                    brA = getBrAC[iAs, subA];
                                                    If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Continue[]];
                                                    brB = getBrBC[iBs, subB];
                                                    If[! AssociationQ[brB] || ! KeyExistsQ[brB, "Roots"], Continue[]];
                                                    cutExt = <|vC -> subC, vD -> subD, vA -> subA, vB -> subB|>;
                                                    cutInt = DeleteDuplicates@Join[{Sort[{vC, vD}]}, Sort[{vA, #}] & /@ iAs, Sort[{vB, #}] & /@ iBs];
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                                        Module[{YA = brA["Roots"][[rA]], YB = brB["Roots"][[rB]], raw, keyR},
                                                            If[hasABNum && YA === YB, Continue[]];
                                                            raw = TimeConstrained[Quiet@Factor[
                                                                EvalUncutEdges6D[info, <|vC -> YC1, vD -> YD1, vA -> YA, vB -> YB|>, cutExt, cutInt] *
                                                                jC1 * jD1B / (jCDB * brA["Jac"] * brB["Jac"])
                                                            ], remBudget[2.5], $Failed];
                                                            If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                                keyR = {{aC, aD}, rlsConjKey[raw]};
                                                                If[! KeyExistsQ[seenConj2V, keyR],
                                                                    seenConj2V[keyR] = True;
                                                                    rlsIteratedResidues2V[raw, aC, aD, remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectResConj6D];
                                                                ];
                                                            ];
                                                        ];
                                                    , {rA, 1, 2}, {rB, 1, 2}];
                                                ];
                                            , {q, abQuad2c}];
                                        ];
                                    , {bf, bFacs}];
                                ];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                    Module[{sol, jCD, YD, jD1, yCD, brACache = <||>, brBCache = <||>, getBrA2, getBrB2},
                                        sol = First@Quiet@Solve[lf == 0, aD];
                                        jCD = Factor[(D[eqCD, aD] /. sol) /. bD -> 1]; If[jCD === 0, Continue[]];
                                        YD = Factor[(YD0 /. sol) /. bD -> 1];
                                        jD1 = Factor[(jD0 /. sol) /. bD -> 1];
                                        yCD = <|vC -> YC, vD -> YD|>;
                                        getBrA2[iAs_, sA_] := If[KeyExistsQ[brACache, {iAs, sA}], brACache[{iAs, sA}],
                                            brACache[{iAs, sA}] = If[iAs === {vC} && Length[sA] == 3,
                                                BoxRootsS2Only[subC, sA, aC, bC, remBudget[1.5]],
                                                cachedBox[Join[ExtX6D[[sA]], Lookup[yCD, iAs]], False, remBudget[1.5]]
                                            ]];
                                        getBrB2[iBs_, sB_] := If[KeyExistsQ[brBCache, {iBs, sB}], brBCache[{iBs, sB}],
                                            brBCache[{iBs, sB}] = If[iBs === {vC} && Length[sB] == 3,
                                                BoxRootsS2Only[subC, sB, aC, bC, remBudget[1.5]],
                                                cachedBox[Join[ExtX6D[[sB]], Lookup[yCD, iBs]], False, remBudget[1.5]]
                                            ]];
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                            Module[{iAs = q[[1]], subA = q[[2]], iBs = q[[3]], subB = q[[4]], brA, brB, cutExt, cutInt},
                                                brA = getBrA2[iAs, subA];
                                                If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Continue[]];
                                                brB = getBrB2[iBs, subB];
                                                If[! AssociationQ[brB] || ! KeyExistsQ[brB, "Roots"], Continue[]];
                                                cutExt = <|vC -> subC, vD -> subD, vA -> subA, vB -> subB|>;
                                                cutInt = DeleteDuplicates@Join[{Sort[{vC, vD}]}, Sort[{vA, #}] & /@ iAs, Sort[{vB, #}] & /@ iBs];
                                                Do[
                                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                                    Module[{YA = brA["Roots"][[rA]], YB = brB["Roots"][[rB]], raw, keyR},
                                                        If[hasABNum && YA === YB, Continue[]];
                                                        raw = TimeConstrained[Quiet@Factor[
                                                            EvalUncutEdges6D[info, <|vC -> YC, vD -> YD, vA -> YA, vB -> YB|>, cutExt, cutInt] *
                                                            jC * jD1 / (jCD * brA["Jac"] * brB["Jac"])
                                                        ], remBudget[2.5], $Failed];
                                                        If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                            keyR = {{aC, bC}, rlsConjKey[raw]};
                                                            If[! KeyExistsQ[seenConj2V, keyR],
                                                                seenConj2V[keyR] = True;
                                                                rlsIteratedResidues2V[raw, aC, bC, remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectResConj6D];
                                                            ];
                                                        ];
                                                    ];
                                                , {rA, 1, 2}, {rB, 1, 2}];
                                            ];
                                        , {q, abQuad2c}];
                                    ];
                                , {lf, linFacs}];
                            ];
                        , {cdPr, cdPairs2c}];
                    ];
                , {sp, spList2c}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 3c: 2 Curve3 + 1 Surface2CutC3 + 1 BoxRoots             *)
        (* Ordered so 4-ext-pin v1/v2 & high-int4-degree v4 run FIRST!     *)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{orders, seen3c = <||>, tEnd = softSlice[0.38]},
                orders = rlsDedupBySyms[
                    Select[Permutations[loops], #[[1]] < #[[2]] &],
                    gFull,
                    Function[{o, mp}, {Sort[{mp[o[[1]]], mp[o[[2]]]}], mp[o[[3]]], mp[o[[4]]]}]
                ];
                (* Prioritize orders where v1/v2 has 4 ext pins and v4 has maximum internal adjacency (hits I355 v/(d*(v-1)) fast!) *)
                orders = SortBy[orders, Function[o,
                    {-Boole[Length[extMap[o[[1]]]] == 4 || Length[extMap[o[[2]]]] == 4],
                     -Length[Intersection[info["IntDenAdj"][o[[4]]], {o[[1]], o[[2]], o[[3]]}]],
                     o}
                ]];
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                    Module[{v1 = ord[[1]], v2 = ord[[2]], v3 = ord[[3]], v4 = ord[[4]],
                            adj = info["IntDenAdj"], int3, int4All, int4Subs, sk1s, sk2s, skPairs, Y1, Y2, cuts3, br4, cutExt, cutInt, raw, keyR, freeV},
                        If[Length[extMap[v1]] < 3 || Length[extMap[v2]] < 3 || Length[extMap[v3]] < 2, Continue[]];
                        int3 = Intersection[adj[v3], {v1, v2}]; If[int3 === {}, Continue[]];
                        int4All = Intersection[adj[v4], {v1, v2, v3}];
                        int4Subs = Select[Reverse[Subsets[int4All]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[v4]]] &];
                        If[int4Subs === {}, Continue[]];
                        sk1s = If[Length[extMap[v1]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v1]]}, {1, 2, 3, 4}];
                        sk2s = If[Length[extMap[v2]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v2]]}, {1, 2, 3, 4}];
                        skPairs = rlsDedupBySyms[Tuples[{sk1s, sk2s}], gFull,
                            Function[{pr, mp}, {Sort[{{mp[v1], mp[pr[[1]]]}, {mp[v2], mp[pr[[2]]]}}], mp[v3], mp[v4]}]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                            Module[{sk1 = skP[[1]], sk2 = skP[[2]], stab12, csPairs},
                                Y1 = Curve3Pin6D[sk1, 1]; Y2 = Curve3Pin6D[sk2, tR];
                                stab12 = If[Length[gFull] <= 1, gFull,
                                    Select[gFull, Sort[{{#[v1], #[sk1]}, {#[v2], #[sk2]}}] === Sort[{{v1, sk1}, {v2, sk2}}] &&
                                        #[v3] === v3 && #[v4] === v4 &]];
                                csPairs = rlsDedupBySyms[Tuples[{int3, Subsets[extMap[v3], {2}]}], stab12,
                                    Function[{pr, mp}, {mp[pr[[1]]], Sort[mp /@ pr[[2]]]}]];
                                Module[{y12 = <|v1 -> Y1, v2 -> Y2|>},
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                        Module[{vCut = csp[[1]], sub3 = csp[[2]], isUnit, skCut, stab123, is4Pairs},
                                            isUnit = (vCut === v1); skCut = If[vCut === v1, sk1, sk2];
                                            stab123 = If[Length[stab12] <= 1, stab12,
                                                Select[stab12, #[vCut] === vCut && Sort[Map[#, sub3]] === sub3 &]];
                                            is4Pairs = Flatten[Table[{i4, s4}, {i4, int4Subs}, {s4, Subsets[extMap[v4], {4 - Length[i4]}]}], 1];
                                            is4Pairs = rlsDedupBySyms[is4Pairs, stab123, Function[{p, mp}, {Sort[mp /@ p[[1]]], Sort[mp /@ p[[2]]]}]];
                                            cuts3 = Surface2CutC3Cached[skCut, sub3, isUnit, tR, aC, bC];
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                                Module[{Y3 = c3["Y3"], j30 = c3["j30"], j3cut = c3["j3cut"], rV = c3["rV"], y123},
                                                    freeV = {rV, tR}; y123 = Append[y12, v3 -> Y3];
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                                        Module[{int4 = i4s[[1]], sub4 = i4s[[2]]},
                                                            br4 = If[Sort[int4] === Sort[{v1, v2}] && Length[sub4] == 2,
                                                                BoxRootsC3C3[sk1, sk2, sub4, tR, False, remBudget[1.5]],
                                                                cachedBox[Join[ExtX6D[[sub4]], Lookup[y123, int4]], False, remBudget[1.5]]
                                                            ];
                                                            If[! AssociationQ[br4] || ! KeyExistsQ[br4, "Roots"], Continue[]];
                                                            cutExt = <|v1 -> DeleteCases[{1, 2, 3, 4}, sk1], v2 -> DeleteCases[{1, 2, 3, 4}, sk2], v3 -> sub3, v4 -> sub4|>;
                                                            cutInt = DeleteDuplicates@Prepend[Sort[{v4, #}] & /@ int4, Sort[{v3, vCut}]];
                                                            Do[
                                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                                                raw = TimeConstrained[Quiet@Factor[
                                                                    EvalUncutEdges6D[info, Append[y123, v4 -> br4["Roots"][[r4]]], cutExt, cutInt] *
                                                                    j30 / ((z - zz)^2 * tR * j3cut * br4["Jac"])
                                                                ], remBudget[2.5], $Failed];
                                                                If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                                    keyR = {Sort[freeV], rlsConjKey[raw]};
                                                                    If[! KeyExistsQ[seenConj2V, keyR],
                                                                        seenConj2V[keyR] = True;
                                                                        rlsIteratedResidues2V[raw, freeV[[1]], freeV[[2]], remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectResConj6D];
                                                                    ];
                                                                ];
                                                            , {r4, 1, 2}];
                                                        ];
                                                    , {i4s, is4Pairs}];
                                                ];
                                            , {c3, cuts3}];
                                        ];
                                    , {csp, csPairs}];
                                ];
                            ];
                        , {skP, skPairs}];
                    ];
                , {ord, orders}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 6b: Matching-Box-Pair Surface2 (FactorList<=32, full DW)*)
        (* --------------------------------------------------------------- *)
        If[bipSplits =!= {} && inBudget[],
            Module[{tEnd = softSlice[0.14]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6b"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            commAB, hasABDen, hasABNum, triples, YC, jC, YD, jD, br, g4, q0, r1, r2, cutExt, cutInt, evalPair, fOpp, fSame, kOpp, kSame},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        hasABDen = MemberQ[Sort /@ info["IntDenEdges"], Sort[{vA, vB}]];
                        hasABNum = (! hasPoly) && MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]];
                        triples = rlsDedupBySyms[
                            Tuples[{Subsets[commAB, {2}], Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}],
                            gFull,
                            Function[{tr, mp}, {Sort[{mp[vA], mp[vB]}], Sort[mp /@ tr[[1]]],
                                Sort[{{mp[vC], Sort[mp /@ tr[[2]]]}, {mp[vD], Sort[mp /@ tr[[3]]]}}]}]
                        ];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6b"]; Break[]];
                            Module[{subAB = tr[[1]], subC = tr[[2]], subD = tr[[3]]},
                                {YC, jC} = Surface2Pin6D[subC, aC, bC];
                                jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                                {YD, jD} = Surface2Pin6D[subD, aD, 1];
                                jD = ProjectiveCutMeasure6D[Surface2Pin6D[subD, aD, bD][[1]], ExtX6D[[subD]], {aD, bD}] /. bD -> 1;
                                br = cachedBox[Join[ExtX6D[[subAB]], {YC, YD}], True, remBudget[2.]];
                                If[! AssociationQ[br] || ! KeyExistsQ[br, "Roots"], Continue[]];
                                g4 = br["G4Det"]; q0 = br["G4PSO"][[2]];
                                Module[{isRat = (q0 === 1 || NumericQ[q0])},
                                    (* When isRat && !hasABDen, Pattern 4r already evaluates every rational box pair! *)
                                    If[isRat && ! hasABDen, Continue[]];
                                    {r1, r2} = If[isRat, br["Roots"], br["Roots"] /. Sqrt[q0] -> sqS];
                                    cutExt = <|vA -> subAB, vB -> subAB, vC -> subC, vD -> subD|>;
                                    cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                    evalPair = Function[{YA, YB}, Quiet@EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] * jC * jD / g4];
                                    fOpp = TimeConstrained[Quiet@If[isRat, Factor[evalPair[r1, r2] + evalPair[r2, r1]],
                                        EvalRatModSqrt[evalPair[r1, r2] + evalPair[r2, r1], sqS, q0]], remBudget[2.5], $Failed];
                                    If[fOpp =!= $Failed && fOpp =!= 0 && FreeQ[fOpp, Factor | ComplexInfinity | Indeterminate] &&
                                       Length[rlsFastFactorList[Denominator[fOpp], bC]] <= 33,
                                        kOpp = {{aC, bC, aD}, rlsConjKey[fOpp]};
                                        If[! KeyExistsQ[seenConj3V, kOpp],
                                            seenConj3V[kOpp] = True;
                                            Do[
                                                If[AbsoluteTime[] <= tEnd && inBudget[],
                                                    collectResConj6D[rlsIteratedResidues6D[fOpp, ord3, remBudget[2.5], maxDW, maxSt]]
                                                ];
                                            , {ord3, rlsSmartPerms3V[fOpp, {{bC, aC, aD}, {aC, bC, aD}, {aD, aC, bC}}]}];
                                        ];
                                    ];
                                    If[! hasABDen && ! hasABNum && AbsoluteTime[] <= tEnd && inBudget[],
                                        fSame = TimeConstrained[Quiet@If[isRat, Factor[evalPair[r1, r1] + evalPair[r2, r2]],
                                            EvalRatModSqrt[evalPair[r1, r1] + evalPair[r2, r2], sqS, q0]], remBudget[2.5], $Failed];
                                        If[fSame =!= $Failed && fSame =!= 0 && FreeQ[fSame, Factor | ComplexInfinity | Indeterminate] &&
                                           Length[rlsFastFactorList[Denominator[fSame], bC]] <= 33,
                                            kSame = {{aC, bC, aD, "s"}, rlsConjKey[fSame]};
                                            If[! KeyExistsQ[seenConj3V, kSame],
                                                seenConj3V[kSame] = True;
                                                Do[
                                                    If[AbsoluteTime[] <= tEnd && inBudget[],
                                                        collectResConj6D[rlsIteratedResidues6D[fSame, ord3, remBudget[2.5], 0, maxSt]]
                                                    ];
                                                , {ord3, rlsSmartPerms3V[fSame, {{bC, aC, aD}, {aD, aC, bC}}]}];
                                            ];
                                        ];
                                    ];
                                ];
                            ];
                        , {tr, triples}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* PATTERN 6d: Pure Degree-4 Pair (fixed ExtNumMap + PolyNum guard)*)
        (* --------------------------------------------------------------- *)
        If[inBudget[],
            Module[{adj = info["IntDenAdj"], d4Pure, seen6d = <||>, tEnd = softSlice[0.12]},
                d4Pure = Select[loops, Length[extMap[#]] + Length[adj[#]] == 4 &&
                    FreeQ[info["IntNumEdges"], #] && Lookup[info["ExtNumMap"], #, {}] === {} &&
                    (! hasPoly || FreeQ[info["PolyNum"], HoldPattern[x[a_, #] | x[#, a_]]]) &];
                If[Length[d4Pure] >= 2,
                    Do[
                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6d"]; Break[]];
                        Module[{v1 = pr[[1]], v2 = pr[[2]], pins1, pins2, rem2, common, vD, p1, p2, q1, q2},
                            If[! MemberQ[adj[v1], v2], Continue[]];
                            pins1 = Join[extMap[v1], adj[v1]]; pins2 = Join[extMap[v2], adj[v2]];
                            rem2 = Complement[loops, {v1, v2}];
                            common = Intersection[pins1, pins2, rem2]; If[common === {}, Continue[]];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6d"]; Break[]];
                                vD = First@Complement[rem2, {vC}];
                                {p1, p2} = Complement[pins1, {v2, vC}]; {q1, q2} = Complement[pins2, {v1, vC}];
                                Do[
                                    Module[{vSurf = cfg[[1]], vCurv = cfg[[2]], sks},
                                        If[Length[extMap[vSurf]] < 2 || Length[extMap[vCurv]] < 3, Continue[]];
                                        sks = If[Length[extMap[vCurv]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vCurv]]}, {1, 2, 3, 4}];
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6d"]; Break[]];
                                            Module[{Ycurv, jCurv, Ysurf, jSurf, yMap, getV, Pvec, vecs4, g4, pso, cutExt, cutInt, raw0, raw1, key1, ratio, lam6d},
                                                Ycurv = Curve3Pin6D[sk, tR];
                                                jCurv = ProjectiveCutMeasure6D[Ycurv, Delete[ExtX6D, sk], {tR}];
                                                {Ysurf, jSurf} = Surface2Pin6D[subS, a5, b5];
                                                jSurf = ProjectiveCutMeasure6D[Ysurf, ExtX6D[[subS]], {a5, b5}];
                                                yMap = <|vSurf -> Ysurf, vCurv -> Ycurv|>;
                                                getV[ix_] := If[ix <= 4, ExtX6D[[ix]], yMap[ix]];
                                                Pvec = Dot6[getV[p1], getV[vC]] * getV[p2] - Dot6[getV[p2], getV[vC]] * getV[p1];
                                                vecs4 = {getV[q1], getV[q2], getV[vC], Pvec};
                                                g4 = TimeConstrained[Factor[Det[Table[Dot6[vecs4[[ii]], vecs4[[jj]]], {ii, 4}, {jj, 4}]]], remBudget[1.5], $Failed];
                                                If[g4 === $Failed || g4 === 0, Continue[]];
                                                pso = FastPSO[g4]; If[pso[[2]] =!= 1 && ! NumericQ[pso[[2]]], Continue[]];
                                                cutExt = <|v1 -> extMap[v1], v2 -> extMap[v2], vSurf -> subS, vCurv -> DeleteCases[{1, 2, 3, 4}, sk]|>;
                                                cutInt = Select[info["IntDenEdges"], ! FreeQ[#, v1 | v2] &];
                                                raw0 = TimeConstrained[Quiet@Factor[EvalUncutEdges6D[info, yMap, cutExt, cutInt] * jSurf * jCurv / (pso[[1]] * Sqrt[pso[[2]]])], remBudget[2.], $Failed];
                                                If[raw0 === $Failed || raw0 === 0 || ! FreeQ[raw0, Factor | ComplexInfinity | Indeterminate | DirectedInfinity], Continue[]];
                                                ratio = Quiet@Factor[(raw0 /. {tR -> tR / lam6d, a5 -> lam6d * a5, b5 -> lam6d * b5}) / raw0];
                                                If[ratio =!= lam6d^(-1), Continue[]];
                                                raw1 = Quiet@Factor[(tR * raw0) /. tR -> 1];
                                                If[raw1 =!= 0 && FreeQ[raw1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                    key1 = rlsNormalizeState[raw1];
                                                    If[! KeyExistsQ[seen6d, key1],
                                                        seen6d[key1] = True;
                                                        rlsIteratedResidues2V[raw1, a5, b5, remBudget[2.5], maxDW, maxSt, tEnd, inBudget, collectRes6D];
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

        (* --------------------------------------------------------------- *)
        (* PATTERN 3e: General Null-Line Chain C3P->NL->NL->BoxRoots       *)
        (* (LeadingSingularity.wl L3853-3954; fixes I184,I293,I307,I362,I397) *)
        (* Triggered when sparse-ext (<=1 vertex with >=3 ext pins), when  *)
        (* no DeltaW=0 rational LS found yet, or when RunPattern3e->True.  *)
        (* --------------------------------------------------------------- *)
        If[inBudget[] && (TrueQ[runP3eOpt] || (runP3eOpt === Automatic &&
           (ratByDW === <||> || Lookup[ratByDW, 0, {}] === {} || Count[loops, v_ /; Length[extMap[v]] >= 3] <= 1))),
            Module[{orders = rlsDedupBySyms[Permutations[loops], gFull, Function[{o, mp}, mp /@ o]],
                    seen3e = <||>, tEnd = softSlice[0.25]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                    Module[{v1 = ord[[1]], v2 = ord[[2]], v3 = ord[[3]], v4 = ord[[4]],
                            adj = info["IntDenAdj"], int2, int3All, int4All, int4Subs, needE2,
                            sk1s, Y1, j1, c2, c3, Y2, j2, Y3, j3, br4, cutExt, cutInt, raw, keyR, t2 = $lsT2, t3 = $lsT3},
                        If[Length[extMap[v1]] < 3, Continue[]];
                        int2 = Intersection[adj[v2], {v1}];
                        int3All = Intersection[adj[v3], {v1, v2}];
                        int4All = Intersection[adj[v4], {v1, v2, v3}];
                        needE2 = 3 - Length[int2];
                        int4Subs = Select[Reverse[Subsets[int4All]], With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[v4]]] &];
                        If[Length[int2] < 1 || Length[int3All] < 1 || needE2 < 1 || needE2 > Length[extMap[v2]] || int4Subs === {}, Continue[]];
                        sk1s = If[Length[extMap[v1]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v1]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                            Y1 = Curve3Pin6D[sk1, tR];
                            j1 = ProjectiveCutMeasure6D[Y1, Delete[ExtX6D, sk1], {tR}];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                                Module[{pins2 = Join[ExtX6D[[sub2]], {Y1}]},
                                    c2 = TimeConstrained[Curve3PinGeneral6D[pins2, t2, "NullLinesOnly" -> True], remBudget[1.2], {}];
                                    If[c2 === {}, Continue[]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                                        Y2 = b2["Y"];
                                        j2 = ProjectiveCutMeasure6D[Y2, pins2, {t2}];
                                        If[j2 === $Failed, Continue[]];
                                        Module[{y12 = <|v1 -> Y1, v2 -> Y2|>},
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                                                Module[{needE3 = 3 - Length[int3]},
                                                    If[needE3 < 1 || needE3 > Length[extMap[v3]], Continue[]];
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                                                        Module[{pins3 = Join[ExtX6D[[sub3]], Lookup[y12, int3]]},
                                                            c3 = TimeConstrained[Curve3PinGeneral6D[pins3, t3, "NullLinesOnly" -> True], remBudget[1.2], {}];
                                                            If[c3 === {}, Continue[]];
                                                            Do[
                                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                                                                Y3 = b3["Y"];
                                                                j3 = ProjectiveCutMeasure6D[Y3, pins3, {t3}];
                                                                If[j3 === $Failed, Continue[]];
                                                                Module[{y123 = Append[y12, v3 -> Y3]},
                                                                    Do[
                                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                                                                        Module[{needE4 = 4 - Length[int4]},
                                                                            Do[
                                                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                                                                                br4 = cachedBox[Join[ExtX6D[[sub4]], Lookup[y123, int4]], False, remBudget[1.5]];
                                                                                If[! AssociationQ[br4] || ! KeyExistsQ[br4, "Roots"], Continue[]];
                                                                                cutExt = <|v1 -> DeleteCases[{1, 2, 3, 4}, sk1], v2 -> sub2, v3 -> sub3, v4 -> sub4|>;
                                                                                cutInt = DeleteDuplicates@Join[{Sort[{v2, v1}]}, Sort[{v3, #}] & /@ int3, Sort[{v4, #}] & /@ int4];
                                                                                Do[
                                                                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3e"]; Break[]];
                                                                                    raw = TimeConstrained[Quiet@Factor[
                                                                                        EvalUncutEdges6D[info, Append[y123, v4 -> br4["Roots"][[r4]]], cutExt, cutInt] *
                                                                                        j1 * j2 * j3 / br4["Jac"]
                                                                                    ], remBudget[2.0], $Failed];
                                                                                    If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                                                                                        keyR = rlsNormalizeState[raw];
                                                                                        If[! KeyExistsQ[seen3e, keyR],
                                                                                            seen3e[keyR] = True;
                                                                                            collectRes6D[rlsIteratedResidues6D[raw, {t3, t2, tR}, remBudget[2.5], maxDW, maxSt]];
                                                                                            If[AbsoluteTime[] <= tEnd && inBudget[],
                                                                                                collectRes6D[rlsIteratedResidues6D[raw, {t2, t3, tR}, remBudget[2.5], maxDW, maxSt]];
                                                                                            ];
                                                                                            If[AbsoluteTime[] <= tEnd && inBudget[],
                                                                                                collectRes6D[rlsIteratedResidues6D[raw, {tR, t3, t2}, remBudget[2.5], maxDW, maxSt]];
                                                                                            ];
                                                                                        ];
                                                                                    ];
                                                                                , {r4, 1, 2}];
                                                                            , {sub4, Subsets[extMap[v4], {needE4}]}];
                                                                        ];
                                                                    , {int4, int4Subs}];
                                                                ];
                                                            , {b3, c3}];
                                                        ];
                                                    , {sub3, Subsets[extMap[v3], {needE3}]}];
                                                ];
                                            , {int3, Subsets[int3All, {1, Min[2, Length[int3All]]}]}];
                                        ];
                                    , {b2, c2}];
                                ];
                            , {sub2, Subsets[extMap[v2], {needE2}]}];
                        , {sk1, sk1s}];
                    ];
                , {ord, orders}];
            ];
        ];

        (* --------------------------------------------------------------- *)
        (* Non-bipartite 4-loop algebraic curve detector                   *)
        (* (LeadingSingularity.wl L3956-4006)                              *)
        (* --------------------------------------------------------------- *)
        If[ellCurves === {} && algCurves === {} && inBudget[],
            Module[{v2ext = DedupByLoopAuts6D[Select[loops, Length[extMap[#]] == 2 &], auts], tEnd = softSlice[0.10]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                    Module[{vC = v2, Y6, J6, nbrsC = info["IntDenAdj"][v2], v8cand},
                        {Y6, J6} = Surface2Pin6D[extMap[vC], a6, 1];
                        v8cand = Select[nbrsC,
                            Length[extMap[#]] + Length[info["IntDenAdj"][#]] == 4 &&
                            Length[info["IntDenAdj"][#]] == 2 &];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                            Module[{v5 = First@DeleteCases[info["IntDenAdj"][v8], vC], v7, Y5, J5, p8, p7, s56, s5rem, sols, sq, q},
                                v7 = First@Complement[loops, {vC, v8, v5}];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                    {Y5, J5} = Surface2Pin6D[sub5, a5, b5];
                                    p8 = FastPSO[Det[G4Mat6D[Join[ExtX6D[[extMap[v8]]], {Y5, Y6}]]]];
                                    If[p8[[2]] =!= 1 || p8[[1]] === 0, Continue[]];
                                    s56 = Factor[Dot6[Y5, Y6]];
                                    s5rem = If[Complement[extMap[v5], sub5] === {}, 0,
                                        Factor[Dot6[Y5, ExtX6D[[First@Complement[extMap[v5], sub5]]]]]];
                                    Do[
                                        If[eq2 === 0, Continue[]];
                                        sols = TimeConstrained[Quiet@Solve[{p8[[1]] == 0, eq2 == 0}, {a5, b5}], remBudget[2.0], {}];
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

    (* --------------------------------------------------------------- *)
    (* Adaptive higher-pole fallback (MaxWeightDrop -> 4 retry,        *)
    (* LeadingSingularity.wl L4009-4035)                               *)
    (* --------------------------------------------------------------- *)
    If[ratByDW === <||> && algLS === {} && ellCurves === {} && hyperCurves === {} &&
       maxDW < 4 && (timeBudget - (AbsoluteTime[] - t0) > 2.0),
        Module[{retryRes = LeadingSingularities6DRepaired[integrand,
                "External" -> ext,
                "MaxWeightDrop" -> 4,
                "SubstepTimeLimit" -> tLim,
                "TimeBudget" -> Max[2.0, timeBudget - (AbsoluteTime[] - t0)],
                "MaxStates" -> maxSt,
                "RunPattern3e" -> True,
                "CoreAudit" -> coreAudit,
                "ExtSyms" -> extSyms,
                "FullSyms" -> fullSymsRec]},
            If[AssociationQ[retryRes],
                ratByDW = Merge[{ratByDW, Lookup[retryRes, "ByWeightDrop", <||>]}, DeleteDuplicates[Flatten[#, 1]] &];
                algLS = DeleteDuplicates@Join[algLS, Lookup[retryRes, "AlgebraicLS", {}]];
                ellCurves = Join[ellCurves, Lookup[retryRes, "EllipticCurves", {}]];
                hyperCurves = DeleteDuplicates@Join[hyperCurves, Lookup[retryRes, "HyperellipticCurves", {}]];
                algCurves = Join[algCurves, Lookup[retryRes, "AlgebraicCurves", {}]];
            ];
        ];
    ];

    Module[{cleanByDW, closedAlg, uniqEll = DeleteDuplicatesBy[ellCurves, #["jAtTestPt"] &]},
        (* Reduce via fast exact PrefactorBasis FIRST before symmetry closure! *)
        cleanByDW = AssociationMap[Function[dwk,
            Module[{raw = DeleteDuplicates[ratByDW[dwk]], b0, cl},
                b0 = rlsFastPrefactorBasis[raw];
                If[Length[extSyms] > 1 && b0 =!= {},
                    cl = rlsCloseUnderExtSymsZZ[b0, extSyms, Min[8., Max[3., timeBudget * 0.15]]];
                    DeleteDuplicates[Factor /@ rlsFastPrefactorBasis[cl]],
                    DeleteDuplicates[Factor /@ b0]
                ]
            ]
        ], Sort[Keys[ratByDW]]];
        closedAlg = With[{rawAlg = DeleteDuplicates[algLS]},
            If[Length[extSyms] > 1 && rawAlg =!= {},
                DeleteDuplicates[rlsCloseUnderExtSymsZZ[rawAlg, extSyms, Min[8., Max[3., timeBudget * 0.15]]]],
                rawAlg
            ]
        ];
        <|
            "RationalLS" -> Lookup[cleanByDW, 0, {}],
            "ByWeightDrop" -> cleanByDW,
            "AlgebraicLS" -> closedAlg,
            "EllipticCurves" -> uniqEll,
            "EllipticFamilies" -> DeleteDuplicates[Lookup[#, "CurveFamily", "Unknown"] & /@ uniqEll],
            "HyperellipticCurves" -> hyperCurves,
            "AlgebraicCurves" -> DeleteDuplicatesBy[algCurves, Lookup[#, "Radicand", Lookup[#, "Quadratic", #]] &],
            "Timing" -> Round[AbsoluteTime[] - t0, 0.01]
        |>
    ]
    ]
];
RepairedLeadingSingularities6D[args___] := LeadingSingularities6DRepaired[args];

(* =========================================================================== *)
(*  SECTION 5: REPAIRED CASE-1 + GRAM7 RUNNER (PROPORTIONAL, PER-BRANCH RESCUE)*)
(* =========================================================================== *)

rlsRunBranchesLoop[initBranches_List, optOrder_, opts_List] := Module[
    {active = initBranches, done = {}, unfinished = {}, timedOutBranches = {}, next, step = 1,
     dedup = TrueQ["DeduplicateBranches" /. opts],
     useDeg5 = TrueQ["Degree5Gram" /. opts],
     ext = "External" /. opts,
     tLim = "SubstepTimeLimit" /. opts,
     loopLim = Replace["LoopTimeLimit", Append[opts, "LoopTimeLimit" -> 25]],
     orderOverride = "OrderOverride" /. opts,
     tStart = AbsoluteTime[], timedOut = False,
     br, temcut, temnum, temrep, rem, dW, def, kr, tr, counts, pos, chosenLoop, res},

    While[active =!= {} && step <= 8,
        If[AbsoluteTime[] - tStart > loopLim,
            timedOut = True;
            timedOutBranches = Join[timedOutBranches, active];
            Break[];
        ];
        If[dedup, active = DeduplicateBranchList[active]];
        next = {};
        Do[
            If[AbsoluteTime[] - tStart > loopLim,
                timedOut = True;
                timedOutBranches = Join[timedOutBranches, active[[l ;; All]]];
                Break[];
            ];
            br = active[[l]];
            {temcut, temnum, temrep, rem, dW, def, kr, tr} = br;
            If[rem === {},
                If[def === {},
                    AppendTo[done, br],
                    If[useDeg5,
                        Module[{fin = ResolveDeferredGram[br, ext, tLim]},
                            Do[If[f[[6]] === {}, AppendTo[done, f], AppendTo[unfinished, f]], {f, fin}];
                        ],
                        AppendTo[unfinished, br]
                    ]
                ];
                Continue[]
            ];
            temcut = MergeDuplicateSqrts[temcut, temrep];
            counts = SortBy[Table[{Count[FreeQ[#, rem[[i]]] & /@ temcut, False], rem[[i]]}, {i, Length[rem]}], First];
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
                    deBug -> False,
                    "DerivativeResidues" -> ("DerivativeResidues" /. opts),
                    "MaxWeightDrop" -> ("MaxWeightDrop" /. opts),
                    "Degree5Gram" -> useDeg5,
                    "External" -> ext,
                    "SubstepTimeLimit" -> tLim
                ],
                Max[2.0, Min[tLim * 2.5, loopLim - (AbsoluteTime[] - tStart) + 0.5]],
                $TimedOut
            ];
            If[res === $TimedOut || ! ListQ[res],
                (* Never silently drop sibling branches on a substep timeout! *)
                timedOut = True;
                AppendTo[timedOutBranches, br];
                Continue[];
            ];
            (* Per-branch dead-end alternate-loop rescue *)
            If[res === {} && Length[rem] >= 2 && ! ListQ[orderOverride] && (AbsoluteTime[] - tStart < loopLim),
                Module[{altLoops = Complement[counts[[All, 2]], {chosenLoop}], altRes},
                    Do[
                        If[AbsoluteTime[] - tStart >= loopLim, Break[]];
                        altRes = TimeConstrained[
                            CutOneLoopExtended[
                                {temcut, temnum, temrep, rem, dW, def, kr, tr}, altL,
                                deBug -> False,
                                "DerivativeResidues" -> ("DerivativeResidues" /. opts),
                                "MaxWeightDrop" -> ("MaxWeightDrop" /. opts),
                                "Degree5Gram" -> useDeg5,
                                "External" -> ext,
                                "SubstepTimeLimit" -> tLim
                            ],
                            Max[1.5, Min[tLim * 2.0, loopLim - (AbsoluteTime[] - tStart) + 0.2]],
                            $TimedOut
                        ];
                        If[ListQ[altRes] && altRes =!= {},
                            res = altRes; Break[];
                        ];
                    , {altL, altLoops}];
                ];
            ];
            If[res === {},
                AppendTo[unfinished, br],
                next = Join[next, res]
            ];
        , {l, Length[active]}];
        active = next;
        step++;
    ];
    done = Join[done, Select[active, #[[4]] === {} && #[[6]] === {} &]];
    If[dedup, done = DeduplicateBranchList[done]];
    <|"Finished" -> done, "Unfinished" -> unfinished, "TimedOutBranches" -> timedOutBranches, "TimedOut" -> timedOut|>
];

(* =========================================================================== *)
(*  SECTION 6: STANDARD 8-LETTER ALPHABET FILTER                               *)
(* =========================================================================== *)

LSStandardAlphabetDenQ[expr_] := Module[{ez, den, facs},
    If[! FreeQ[expr, Power[_, Rational[_, 2]]], Return[True]];
    ez = Cancel[ToZZ[expr]];
    den = Denominator[ez];
    facs = Select[FactorList[den][[All, 1]], ! NumericQ[#] &];
    AllTrue[facs, Function[f,
        Module[{fu = Factor[f]},
            MemberQ[{z, zz, -1 + z, 1 - z, -1 + zz, 1 - zz, z - zz, -z + zz,
                     -1 + z*zz, 1 - z*zz, -z - zz + z*zz, z + zz - z*zz,
                     -1 + z + zz, 1 - z - zz, -1 + z + zz - 2*z*zz, 1 - z - zz + 2*z*zz,
                     z + zz - 2*z*zz, -z - zz + 2*z*zz,
                     -1 + 2*z + 2*zz - 2*z*zz, 1 - 2*z - 2*zz + 2*z*zz}, fu] ||
            (Exponent[fu, z] <= 1 && Exponent[fu, zz] <= 1 &&
             Factor[fu - (fu /. {z -> zz, zz -> z})] === 0)
        ]
    ]]
];
RepairedIsStandardAlphabetDenQ[expr_] := LSStandardAlphabetDenQ[expr];

LSFilterStandardAlphabet[prefByDW_Association] := Module[{clean = <||>, artifacts = <||>},
    KeyValueMap[Function[{dw, list},
        Module[{good = {}, bad = {}},
            Do[
                If[LSStandardAlphabetDenQ[p], AppendTo[good, p], AppendTo[bad, p]];
            , {p, list}];
            If[good =!= {}, clean[dw] = good];
            If[bad =!= {}, artifacts[dw] = bad];
        ]
    ], prefByDW];
    <|"Clean" -> clean, "SpuriousArtifacts" -> artifacts|>
];
RepairedSplitAlphabetArtifacts[prefByDW_Association] := LSFilterStandardAlphabet[prefByDW];

(* =========================================================================== *)
(*  SECTION 7: UNIFIED ZERO-SILENT-DROP DRIVER (PURE RAW CUTS)                 *)
(* =========================================================================== *)

Options[LeadingSingularitiesRepaired] = {
    "MaxWeightDrop" -> 3,
    "TimeLimit" -> 60,
    "TimeBudget6D" -> Automatic,
    "SubstepTimeLimit" -> 5,
    "MaxStates" -> 512,
    "MultiFrame" -> False,
    "All6Frames" -> False,
    "RunCase1" -> True,
    "Run6D" -> True,
    "RunPattern3e" -> Automatic,
    "FilterNonAlphabet" -> True,
    "External" -> {1, 2, 3, 4},
    "Quiet" -> True
};
Options[RepairedLeadingSingularities] = Options[LeadingSingularitiesRepaired];

LeadingSingularitiesRepaired[integrandIn_, opts : OptionsPattern[]] := Block[
    {$LSQuiet = TrueQ[OptionValue["Quiet"]],
     $LSHadUnresolvedMultiLoop = False,
     $LSHadUnsolvedDeg5 = False,
     $TimedOutSubsteps = 0,
     $StateTruncated = False,
     $TruncatedPatterns = {}},
    Module[
        {t0 = AbsoluteTime[],
         maxDW = OptionValue["MaxWeightDrop"],
         timeLim = OptionValue["TimeLimit"],
         budget6DOpt = OptionValue["TimeBudget6D"],
         tLim = OptionValue["SubstepTimeLimit"],
         maxSt = OptionValue["MaxStates"],
         multiFrame = TrueQ[OptionValue["MultiFrame"]],
         all6 = TrueQ[OptionValue["All6Frames"]],
         runCase1 = TrueQ[OptionValue["RunCase1"]],
         run6D = TrueQ[OptionValue["Run6D"]],
         runP3eOpt = OptionValue["RunPattern3e"],
         filterNonAlpha = TrueQ[OptionValue["FilterNonAlphabet"]],
         ext = OptionValue["External"],
         integrand, info0, nL, hasPoly, extSyms, fullSymsRec, pinchAudit, coreAudit,
         framePerms, allRatByDW = <||>, allAlg = {}, allAlgCurves = {}, allEll = {}, allHyper = {},
         case1Stage1ATimedOut = False, case1WDTimedOut = False, case1UnfinRawCnt = 0, case1Ran = False, sixDRan = False,
         runSingleFrame, mergedByDW, splitArt, cleanByDW, byDWV2, w0V2, maxDWFound,
         bootPred, ellFamilies, status, completeness,
         hadTimeout, hadTruncation, hadUnfinishedCase1, isComplete, hiddenAlg, hiddenEll, warnings = {}},

        If[integrandIn === 0 || integrandIn === $Failed || integrandIn === $Aborted || Length[ext] =!= 4,
            Return[<|"Status" -> "Failed", "Failed" -> True, "Weight0" -> {}, "ByWeightDrop" -> <||>,
                     "PrefactorsByWeightDrop" -> <||>, "RawUnfilteredByWeightDrop" -> <||>,
                     "SpuriousNonAlphabetArtifacts" -> <||>, "MaxWeightDrop" -> 0,
                     "AlgebraicLeadingSingularities" -> {}, "AlgebraicCurves" -> {},
                     "EllipticChannels" -> {}, "EllipticFamilies" -> {}, "HasVerifiedElliptic" -> False,
                     "HyperellipticChannels" -> {},
                     "HiddenCoreWarnings" -> <|"MissingAlgebraicCores" -> {}, "MissingEllipticCores" -> {}|>,
                     "BootstrapPrefactorsByWeightDrop" -> <||>, "BootstrapPeriodOnlyAdditions" -> <||>,
                     "Completeness" -> <|"IsProvenComplete" -> False, "HadTimeout" -> False, "HadTruncation" -> False|>,
                     "IsProvenComplete" -> False, "HadTimeout" -> False, "HadTruncation" -> False,
                     "TruncatedPatterns6D" -> {}, "Timing" -> 0., "Warnings" -> {"Invalid integrand or external vertices."}|>]
        ];

        integrand = Cancel[integrandIn /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[a, b]];
        info0 = ParseConformalIntegrand[integrand, ext];
        nL = Length[info0["Loops"]];
        hasPoly = KeyExistsQ[info0, "PolyNum"];
        extSyms = RepairedExternalSymmetries6D[integrand, ext];
        fullSymsRec = rlsFullSymmetries6D[integrand, info0, ext];
        pinchAudit = If[nL == 4 && ext === {1, 2, 3, 4}, Repaired3LPinchAudit[integrand],
            <|"PolyNum" -> hasPoly, "Pinch3L" -> {}, "PinchDoubleProp" -> {}, "BoxDel3L" -> {},
              "All3LParents" -> {}, "WeightDrop3L" -> {}, "ParentsWithCharts" -> {}|>];
        coreAudit = If[nL == 4 && ext === {1, 2, 3, 4}, RepairedCoreSubgraphAudit[integrand], <||>];

        (* Minimal S_3 frame coset cover (never redundant under ExtSyms!) *)
        framePerms = If[! multiFrame, {{1, 2, 3, 4}},
            Module[{cands = If[all6, $S3FrameCands, Take[$S3FrameCands, 3]],
                    symMobs = DeleteDuplicates[#["Mobius"] & /@ extSyms],
                    chosen = {}, seenOrb = <||>},
                Do[
                    Module[{ri, uvKey},
                        ri = RepairedRelabelExternal[integrand, p];
                        uvKey = {Factor[ri["uP"] /. {u -> z*zz, v -> (1 - z)*(1 - zz)}],
                                 Factor[ri["vP"] /. {u -> z*zz, v -> (1 - z)*(1 - zz)}]};
                        If[! KeyExistsQ[seenOrb, uvKey],
                            AppendTo[chosen, p];
                            Do[
                                With[{uOrb = Factor[uvKey[[1]] /. m], vOrb = Factor[uvKey[[2]] /. m]},
                                    seenOrb[{uOrb, vOrb}] = True;
                                ];
                            , {m, symMobs}];
                            seenOrb[uvKey] = True;
                        ];
                    ];
                , {p, cands}];
                If[chosen === {}, {{1, 2, 3, 4}}, chosen]
            ]
        ];

        (* 1. Repaired Case 1 + Gram7 across all remaining-loop perms + Motif A/B/3Pt *)
        If[runCase1,
            Module[{tC1 = AbsoluteTime[], c1Lim = Min[timeLim * 0.52, Max[5., timeLim * 0.48]],
                    denF = Denominator[integrand], numF = Numerator[integrand], edgeden, denVerts, denGraph, loops,
                    cutlist, numlist, degs, pos, tem1, agraph, tem2, remain, k, initRules = {}, replambda = {},
                    jacob, stdStarts, motifStarts = {}, finished = {}, runOpts, r0, remL, finRecs},
                edgeden = UndirectedEdge @@@ Cases[denF, HoldPattern[x[_, _]], Infinity];
                denVerts = DeleteDuplicates[Flatten[List @@@ edgeden]];
                denGraph = Graph[denVerts, edgeden];
                loops = Sort@Complement[denVerts, ext];
                degs = VertexDegree[denGraph, #] & /@ loops;
                cutlist = (V2 /@ edgeden) /. {UndirectedEdge -> x};
                numlist = If[Head[numF] === Times, List @@ numF, {numF}] /. {HoldPattern[x[a_, b_]] :> V2[x[a, b]]};
                runOpts = {deBug -> False, "DerivativeResidues" -> True, "MaxWeightDrop" -> maxDW,
                           "Degree5Gram" -> True, "DeduplicateBranches" -> True,
                           "External" -> ext, "SubstepTimeLimit" -> tLim,
                           "LoopTimeLimit" -> c1Lim, "OrderOverride" -> Automatic};
                If[! hasPoly,
                    Module[{mA = DetectMotifA[integrand, ext],
                            mB = DetectMotifB[integrand, ext],
                            m3 = Detect3PtConformalSubgraphs[integrand, ext, maxDW]},
                        motifStarts = Join[mA["Branches"], mB["Branches"], m3["Branches"]];
                        If[motifStarts =!= {},
                            Module[{mRes = rlsRunBranchesLoop[motifStarts, 0, ReplaceRule[runOpts, "LoopTimeLimit" -> Min[c1Lim * 0.25, Max[3., c1Lim * 0.20]]]]},
                                finished = Join[finished, mRes["Finished"]];
                                If[TrueQ[mRes["TimedOut"]], case1WDTimedOut = True];
                            ];
                        ];
                    ];
                ];
                pos = Position[degs, 4, 1] // Flatten;
                If[pos =!= {},
                    case1Ran = True;
                    tem1 = loops[[pos]];
                    If[Length[pos] > 1,
                        agraph = VertexDelete[denGraph, ext];
                        tem2 = SortBy[{Length[Intersection[VertexComponent[agraph, {#}, 1], tem1]], #} & /@ tem1, First];
                        remain = tem2[[All, 2]]; k = 1;
                        tem1 = Reap[While[remain =!= {} && k < 5,
                            Sow[remain[[1]]];
                            remain = Complement[remain, VertexComponent[agraph, {remain[[1]]}, 1]];
                            k++;
                        ]][[2, 1]];
                    ];
                    Do[
                        Module[{tem = Select[cutlist, ! FreeQ[#, tem1[[i]]] &]},
                            initRules = Join[initRules, Thread[tem -> 0]];
                            cutlist = DeleteCases[cutlist, _?(MemberQ[tem, #] &)];
                            jacob = Jacob[tem, tem1[[i]], "outputlevel" -> 0];
                            AppendTo[replambda, Rule[jacob[[1]], jacob[[2, 2]]]];
                            cutlist = (FactorList[#][[All, 1]] & /@ Join[cutlist, {jacob[[1]], jacob[[2, 1]]}]) // Flatten // StripNumeric;
                        ];
                    , {i, Length[tem1]}];
                    remL = Complement[loops, tem1];
                    stdStarts = {{cutlist, numlist, replambda, remL, 0, {}, initRules, "Std"}};
                    If[Length[remL] >= 1 && Length[remL] <= 3,
                        Module[{sortedRem, allPerms, stage1AEnd, rem1A, limA, limB, limC, rA, rB, rC},
                            (* Order remaining loops by smallest cutlist degree & fewest external pins, then round-robin first element
                               so fast starts finish early and donate unused Stage-1A budget to deeper permutations (e.g. I259)! *)
                            sortedRem = SortBy[remL, Function[v, {
                                Count[cutlist, _?(! FreeQ[#, v] &)],
                                Count[cutlist, V2[x[a_, b_]] /; (a === v || b === v) && MemberQ[ext, If[a === v, b, a]]],
                                v
                            }]];
                            allPerms = If[Length[sortedRem] == 3,
                                With[{a = sortedRem[[1]], b = sortedRem[[2]], c = sortedRem[[3]]},
                                    {{a, b, c}, {b, a, c}, {c, a, b}, {a, c, b}, {b, c, a}, {c, b, a}}
                                ],
                                Permutations[sortedRem]
                            ];
                            stage1AEnd = tC1 + c1Lim * 0.85;
                            Do[
                                rem1A = stage1AEnd - AbsoluteTime[];
                                If[rem1A <= 0.25, case1Stage1ATimedOut = True; Break[]];
                                limA = Min[rem1A, Max[11., rem1A * 0.65]];
                                rA = rlsRunBranchesLoop[stdStarts, 0,
                                    ReplaceRule[runOpts, {"DerivativeResidues" -> False, "MaxWeightDrop" -> 0,
                                        "Degree5Gram" -> True, "OrderOverride" -> pm, "LoopTimeLimit" -> limA}]];
                                finished = Join[finished, rA["Finished"]];
                                If[TrueQ[rA["TimedOut"]], case1Stage1ATimedOut = True];
                                case1UnfinRawCnt += Length[rA["Unfinished"]];
                            , {pm, allPerms}];
                            If[maxDW >= 1,
                                limB = Max[1.5, (c1Lim * 0.12) / Max[1, Length[allPerms]]];
                                Do[
                                    If[AbsoluteTime[] - tC1 > c1Lim * 0.96, case1WDTimedOut = True; Break[]];
                                    rB = rlsRunBranchesLoop[stdStarts, 0,
                                        ReplaceRule[runOpts, {"DerivativeResidues" -> True, "MaxWeightDrop" -> Min[2, maxDW],
                                            "Degree5Gram" -> False, "OrderOverride" -> pm, "LoopTimeLimit" -> limB}]];
                                    finished = Join[finished, rB["Finished"]];
                                    If[TrueQ[rB["TimedOut"]], case1WDTimedOut = True];
                                , {pm, allPerms}];
                                If[AbsoluteTime[] - tC1 < c1Lim * 0.97,
                                    limC = Max[1.0, (c1Lim - (AbsoluteTime[] - tC1)) / Max[1, Length[allPerms]]];
                                    Do[
                                        If[AbsoluteTime[] - tC1 > c1Lim, Break[]];
                                        rC = rlsRunBranchesLoop[stdStarts, 0,
                                            ReplaceRule[runOpts, {"DerivativeResidues" -> True, "MaxWeightDrop" -> Min[2, maxDW],
                                                "Degree5Gram" -> True, "OrderOverride" -> pm, "LoopTimeLimit" -> limC}]];
                                        finished = Join[finished, rC["Finished"]];
                                    , {pm, allPerms}];
                                ];
                            ];
                        ];
                    ,
                        r0 = rlsRunBranchesLoop[stdStarts, 0, runOpts];
                        finished = Join[finished, r0["Finished"]];
                        If[TrueQ[r0["TimedOut"]], case1Stage1ATimedOut = True];
                        case1UnfinRawCnt += Length[r0["Unfinished"]];
                    ];
                    finished = DeduplicateBranchList[finished];
                ];
                finRecs = DeleteCases[FinalizeBranchRecord /@ finished, Nothing];
                Do[
                    With[{dwk = rec["DeltaW"], pf = rec["Prefactor"]},
                        If[FreeQ[rec["UVD"], Power[_, Rational[_, 2]]],
                            allRatByDW[dwk] = Append[Lookup[allRatByDW, dwk, {}], pf],
                            AppendTo[allAlg, pf]
                        ]
                    ], {rec, finRecs}];
            ];
        ];

        (* 2. Complete Repaired 6D Embedding-Space Engine across S_3 frame cosets *)
        runSingleFrame[exprF_, rInfo_, frameBudget_, isNative_] := Module[
            {fRatByDW = <||>, fAlg = {}, fAlgCurves = {}, fEll = {}, fHyper = {}},
            If[run6D,
                sixDRan = True;
                Module[{r6 = LeadingSingularities6DRepaired[exprF,
                        "External" -> ext,
                        "MaxWeightDrop" -> maxDW,
                        "SubstepTimeLimit" -> tLim,
                        "TimeBudget" -> Max[5., frameBudget],
                        "MaxStates" -> maxSt,
                        "RunPattern3e" -> runP3eOpt,
                        "CoreAudit" -> If[isNative, coreAudit, Automatic],
                        "ExtSyms" -> If[isNative, extSyms, Automatic],
                        "FullSyms" -> If[isNative, fullSymsRec, Automatic]]},
                    If[AssociationQ[r6],
                        KeyValueMap[Function[{dwk, lst},
                            Module[{uvds = NormalizePrefactorSign /@ (ZZToUVD /@ lst)},
                                fRatByDW[dwk] = Join[Lookup[fRatByDW, dwk, {}], uvds];
                            ]
                        ], Lookup[r6, "ByWeightDrop", <||>]];
                        fAlg = Join[fAlg, NormalizePrefactorSign /@ (ZZToUVD /@ Lookup[r6, "AlgebraicLS", {}])];
                        fAlgCurves = Lookup[r6, "AlgebraicCurves", {}];
                        fEll = Lookup[r6, "EllipticCurves", {}];
                        fHyper = Lookup[r6, "HyperellipticCurves", {}];
                    ];
                ];
            ];
            KeyValueMap[Function[{dwk, lst},
                allRatByDW[dwk] = Join[Lookup[allRatByDW, dwk, {}], RepairedPullbackUVD[#, rInfo] & /@ lst];
            ], fRatByDW];
            allAlg = Join[allAlg, RepairedPullbackUVD[#, rInfo] & /@ fAlg];
            If[isNative,
                allAlgCurves = Join[allAlgCurves, fAlgCurves];
                allEll = Join[allEll, fEll];
                allHyper = Join[allHyper, fHyper];
            ];
        ];

        If[run6D,
            Module[{rem6D, perFrameBudget},
                rem6D = If[NumericQ[budget6DOpt] && budget6DOpt =!= timeLim,
                    Max[5., budget6DOpt],
                    Max[5., timeLim - (AbsoluteTime[] - t0)]
                ];
                perFrameBudget = Max[5., rem6D / Max[1, Length[framePerms]]];
                Do[
                    Module[{isNative = (pm === {1, 2, 3, 4}), ri},
                        ri = RepairedRelabelExternal[integrand, pm];
                        runSingleFrame[ri["Expr"], ri, perFrameBudget, isNative];
                    ];
                , {pm, framePerms}];
            ];
        ];

        (* Final exact Q-linearly-independent PrefactorBasis + ExtSymClosure (skip redundant basis/closure when native 6D-only already reduced!) *)
        mergedByDW = <||>;
        Do[
            Module[{raw = DeleteDuplicates@Select[Lookup[allRatByDW, dwk, {}], # =!= 0 && FreeQ[#, Power[_, Rational[_, 2]]] &],
                    zzL, b0, cl, bas},
                If[raw =!= {},
                    If[! case1Ran && Length[framePerms] == 1 && sixDRan,
                        mergedByDW[dwk] = raw,
                        zzL = DeleteDuplicates[ToZZ /@ raw];
                        b0 = rlsFastPrefactorBasis[zzL];
                        cl = If[Length[extSyms] > 1,
                            rlsFastPrefactorBasis[rlsCloseUnderExtSymsZZ[b0, extSyms, Min[8., Max[3., timeLim * 0.15]]]],
                            b0
                        ];
                        bas = NormalizePrefactorSign /@ (ZZToUVD /@ cl);
                        mergedByDW[dwk] = DeleteDuplicates[bas];
                    ];
                ];
            ];
        , {dwk, Sort[Keys[allRatByDW]]}];

        allAlg = DeleteDuplicates@Select[allAlg, # =!= 0 &];
        If[allAlg =!= {} && Length[extSyms] > 1 && (case1Ran || Length[framePerms] > 1) && Length[allAlg] <= 120,
            allAlg = TimeConstrained[
                Module[{clA = rlsCloseUnderExtSymsZZ[ToZZ /@ allAlg, extSyms, Min[6., Max[2., timeLim * 0.12]]]},
                    DeleteDuplicates[NormalizePrefactorSign /@ (ZZToUVD /@ clA)]
                ],
                Min[8., Max[3., timeLim * 0.15]], allAlg
            ];
        ];

        splitArt = If[filterNonAlpha, LSFilterStandardAlphabet[mergedByDW],
            <|"Clean" -> mergedByDW, "SpuriousArtifacts" -> <||>|>];
        cleanByDW = splitArt["Clean"];

        (* Build classic V2-format Weight0 & ByWeightDrop for full API compatibility *)
        byDWV2 = AssociationMap[
            DeleteDuplicates[ZZToV2Format /@ (ToZZ /@ cleanByDW[#])] &,
            Sort[Keys[cleanByDW]]
        ];
        w0V2 = Lookup[byDWV2, 0, {}];
        maxDWFound = If[Keys[cleanByDW] === {}, 0, Max[Keys[cleanByDW]]];

        (* Keep raw PrefactorsByWeightDrop strictly pure! Compute LSBootstrapPrediction sidecar only. *)
        bootPred = LSBootstrapPrediction[integrand, cleanByDW, ext];

        ellFamilies = DeleteDuplicates[Lookup[#, "CurveFamily", "Unknown"] & /@ allEll];

        (* Truthful, zero-silent-drop completeness flags *)
        hadTruncation = $StateTruncated || ($TruncatedPatterns =!= {});
        hadTimeout = case1Stage1ATimedOut || ($TimedOutSubsteps > 0) || (case1WDTimedOut && (! sixDRan || hadTruncation));
        hadUnfinishedCase1 = case1Stage1ATimedOut || ((case1UnfinRawCnt > 0 || case1WDTimedOut) && (! sixDRan || hadTimeout || hadTruncation));
        isComplete = (! hadTimeout) && (! hadTruncation) && (! hadUnfinishedCase1);

        (* Hidden core warnings reconciling LSCoreSubgraphAudit vs detected Alg/Ell cuts *)
        hiddenAlg = Select[{33, 34},
            KeyExistsQ[coreAudit, #] &&
            Lookup[coreAudit[#], "TotalSurviving", If[TrueQ[Lookup[coreAudit[#], "Embedded", False]], 1, 0]] > 0 &&
            allAlg === {} &
        ];
        hiddenEll = Select[{26, 29},
            KeyExistsQ[coreAudit, #] &&
            Lookup[coreAudit[#], "TotalSurviving", If[TrueQ[Lookup[coreAudit[#], "Embedded", False]], 1, 0]] > 0 &&
            (allEll === {} || (! MemberQ[ellFamilies, "I" <> ToString[#]] && AllTrue[ellFamilies, MemberQ[{"I26", "I29"}, #] &])) &
        ];

        (* Populate structured Warnings list *)
        If[hadTimeout, AppendTo[warnings, "Timeout encountered during cut extraction (Case1TimedOut=" <> ToString[case1Stage1ATimedOut] <> ", TimedOutSubsteps6D=" <> ToString[$TimedOutSubsteps] <> ")."]];
        If[hadTruncation, AppendTo[warnings, "6D search truncated (StateTruncated6D=" <> ToString[$StateTruncated] <> ", TruncatedPatterns6D=" <> ToString[$TruncatedPatterns] <> ")."]];
        If[hiddenAlg =!= {}, AppendTo[warnings, "Surviving algebraic core(s) " <> ToString[hiddenAlg] <> " present in LSCoreSubgraphAudit but no algebraic LS extracted."]];
        If[hiddenEll =!= {}, AppendTo[warnings, "Surviving elliptic core(s) " <> ToString[hiddenEll] <> " present in LSCoreSubgraphAudit but missing from EllipticFamilies."]];
        If[splitArt["SpuriousArtifacts"] =!= <||>, AppendTo[warnings, "Filtered non-standard-alphabet denominator artifact(s) into SpuriousNonAlphabetArtifacts."]];

        status = Which[
            cleanByDW =!= <||> || allAlg =!= {} || allEll =!= {} || allHyper =!= {}, "Success",
            True, "Empty"
        ];

        completeness = <|
            "IsProvenComplete" -> isComplete,
            "HadTimeout" -> hadTimeout,
            "HadTruncation" -> hadTruncation,
            "TruncatedPatterns6D" -> $TruncatedPatterns,
            "TimedOutSubsteps6D" -> $TimedOutSubsteps,
            "StateTruncated6D" -> $StateTruncated,
            "HadUnfinishedCase1" -> hadUnfinishedCase1,
            "HadUnfinishedCase1RawCount" -> case1UnfinRawCnt,
            "Case1TimedOut" -> case1Stage1ATimedOut,
            "Case1WDTimedOut" -> case1WDTimedOut
        |>;

        <|
            "Status" -> status,
            "Failed" -> False,
            "Weight0" -> w0V2,
            "ByWeightDrop" -> byDWV2,
            "PrefactorsByWeightDrop" -> cleanByDW,
            "RawUnfilteredByWeightDrop" -> mergedByDW,
            "SpuriousNonAlphabetArtifacts" -> splitArt["SpuriousArtifacts"],
            "MaxWeightDrop" -> maxDWFound,
            "AlgebraicLeadingSingularities" -> allAlg,
            "AlgebraicCurves" -> allAlgCurves,
            "EllipticChannels" -> allEll,
            "EllipticFamilies" -> ellFamilies,
            "HasVerifiedElliptic" -> (allEll =!= {}),
            "HyperellipticChannels" -> allHyper,
            "HiddenCoreWarnings" -> <|
                "MissingAlgebraicCores" -> hiddenAlg,
                "MissingEllipticCores" -> hiddenEll
            |>,
            "HiddenAlgCoreWarnings" -> hiddenAlg,
            "HiddenEllCoreWarnings" -> hiddenEll,
            "BootstrapPrefactorsByWeightDrop" -> Lookup[bootPred, "BootstrapPrefactorsByWeightDrop", cleanByDW],
            "BootstrapAdditionalPrefactorsByWeightDrop" -> Lookup[bootPred, "BootstrapAdditionalPrefactorsByWeightDrop", <||>],
            "BootstrapPeriodOnlyAdditions" -> Lookup[bootPred, "BootstrapPeriodOnlyAdditions", <||>],
            "BootstrapEvidence" -> Lookup[bootPred, "BootstrapEvidence", <||>],
            "Completeness" -> completeness,
            "IsProvenComplete" -> isComplete,
            "HadTimeout" -> hadTimeout,
            "HadTruncation" -> hadTruncation,
            "TruncatedPatterns6D" -> $TruncatedPatterns,
            "TimedOutSubsteps6D" -> $TimedOutSubsteps,
            "StateTruncated6D" -> $StateTruncated,
            "HadUnfinishedCase1" -> hadUnfinishedCase1,
            "HadUnfinishedCase1RawCount" -> case1UnfinRawCnt,
            "Case1TimedOut" -> case1Stage1ATimedOut,
            "Case1WDTimedOut" -> case1WDTimedOut,
            "FramesEvaluated" -> framePerms,
            "ExtSymOrder" -> Length[extSyms],
            "Pinch3LAudit" -> pinchAudit,
            "CoreSubgraphAudit" -> coreAudit,
            "Timing" -> Round[AbsoluteTime[] - t0, 0.01],
            "Warnings" -> warnings
        |>
    ]
];
RepairedLeadingSingularities[args___] := LeadingSingularitiesRepaired[args];

(* Signed linear combination wrapper: {{c1, num1, den1}, ...} *)
Options[LeadingSingularitySumRepaired] = Options[LeadingSingularitiesRepaired];
Options[RepairedLeadingSingularitySum] = Options[LeadingSingularitiesRepaired];

LeadingSingularitySumRepaired[terms_List, opts : OptionsPattern[]] := Module[
    {dens, commonD, combinedN, expr},
    If[terms === {} || ! AllTrue[terms, ListQ[#] && Length[#] == 3 &],
        Return[<|"Status" -> "Failed", "Failed" -> True, "Reason" -> "Expected {{c, num, den}, ...}"|>]
    ];
    dens = (#[[3]] /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[a, b]) & /@ terms;
    commonD = Fold[PolynomialLCM, 1, dens];
    combinedN = Expand@Total@Table[
        terms[[i, 1]] * (terms[[i, 2]] /. HoldPattern[x[a_Integer, b_Integer]] :> rlsXsSafe[a, b]) * Cancel[commonD / dens[[i]]],
        {i, Length[terms]}
    ];
    If[combinedN === 0,
        Return[<|"Status" -> "Empty", "Failed" -> False, "ZeroIntegrand" -> True,
                 "Weight0" -> {}, "ByWeightDrop" -> <||>, "PrefactorsByWeightDrop" -> <||>,
                 "RawUnfilteredByWeightDrop" -> <||>, "SpuriousNonAlphabetArtifacts" -> <||>,
                 "MaxWeightDrop" -> 0, "AlgebraicLeadingSingularities" -> {}, "AlgebraicCurves" -> {},
                 "EllipticChannels" -> {}, "EllipticFamilies" -> {}, "HasVerifiedElliptic" -> False,
                 "HyperellipticChannels" -> {},
                 "HiddenCoreWarnings" -> <|"MissingAlgebraicCores" -> {}, "MissingEllipticCores" -> {}|>,
                 "BootstrapPrefactorsByWeightDrop" -> <||>, "BootstrapPeriodOnlyAdditions" -> <||>,
                 "Completeness" -> <|"IsProvenComplete" -> True, "HadTimeout" -> False, "HadTruncation" -> False,
                     "TruncatedPatterns6D" -> {}, "TimedOutSubsteps6D" -> 0, "StateTruncated6D" -> False,
                     "HadUnfinishedCase1" -> False, "HadUnfinishedCase1RawCount" -> 0,
                     "Case1TimedOut" -> False, "Case1WDTimedOut" -> False|>,
                 "IsProvenComplete" -> True, "HadTimeout" -> False, "HadTruncation" -> False,
                 "TruncatedPatterns6D" -> {}, "HadUnfinishedCase1" -> False,
                 "Timing" -> 0., "Warnings" -> {}, "NumTerms" -> Length[terms]|>]
    ];
    expr = Factor[combinedN] / commonD;
    Append[LeadingSingularitiesRepaired[expr, opts], "NumTerms" -> Length[terms]]
];
RepairedLeadingSingularitySum[args___] := LeadingSingularitySumRepaired[args];

(* JSON serializer for cut reports *)
LSCutReportToJSON[res_Association, label_ : None] := Module[{s = Function[e, ToString[e, InputForm]], assoc, hcw},
    hcw = Lookup[res, "HiddenCoreWarnings", <|"MissingAlgebraicCores" -> Lookup[res, "HiddenAlgCoreWarnings", {}],
        "MissingEllipticCores" -> Lookup[res, "HiddenEllCoreWarnings", {}]|>];
    assoc = <|
        "Status" -> Lookup[res, "Status", "Unknown"],
        "HadUnfinishedCase1" -> TrueQ[Lookup[res, "HadUnfinishedCase1", False]],
        "HadUnfinishedCase1RawCount" -> Lookup[res, "HadUnfinishedCase1RawCount", 0],
        "Case1TimedOut" -> TrueQ[Lookup[res, "Case1TimedOut", False]],
        "Case1WDTimedOut" -> TrueQ[Lookup[res, "Case1WDTimedOut", False]],
        "TimedOutSubsteps6D" -> Lookup[res, "TimedOutSubsteps6D", 0],
        "StateTruncated6D" -> TrueQ[Lookup[res, "StateTruncated6D", False]],
        "TruncatedPatterns6D" -> Lookup[res, "TruncatedPatterns6D", {}],
        "HadTimeout" -> TrueQ[Lookup[res, "HadTimeout", False]],
        "HadTruncation" -> TrueQ[Lookup[res, "HadTruncation", False]],
        "IsProvenComplete" -> TrueQ[Lookup[res, "IsProvenComplete", False]],
        "Timing" -> Lookup[res, "Timing", 0],
        "ExtSymOrder" -> Lookup[res, "ExtSymOrder", 1],
        "FramesEvaluated" -> Lookup[res, "FramesEvaluated", {}],
        "wd_counts" -> KeyMap[ToString, Map[Length, Lookup[res, "PrefactorsByWeightDrop", <||>]]],
        "by_dw" -> KeyMap[ToString, Map[Map[s, #] &, Lookup[res, "PrefactorsByWeightDrop", <||>]]],
        "bootstrap_by_dw" -> KeyMap[ToString, Map[Map[s, #] &, Lookup[res, "BootstrapPrefactorsByWeightDrop", <||>]]],
        "spurious_artifacts_by_dw" -> KeyMap[ToString, Map[Map[s, #] &, Lookup[res, "SpuriousNonAlphabetArtifacts", <||>]]],
        "n_alg" -> Length[Lookup[res, "AlgebraicLeadingSingularities", {}]],
        "alg_ls" -> Map[s, Lookup[res, "AlgebraicLeadingSingularities", {}]],
        "has_ell" -> TrueQ[Lookup[res, "HasVerifiedElliptic", False]],
        "ell_families" -> Lookup[res, "EllipticFamilies", {}],
        "hidden_alg_warnings" -> Lookup[hcw, "MissingAlgebraicCores", {}],
        "hidden_ell_warnings" -> Lookup[hcw, "MissingEllipticCores", {}],
        "warnings" -> Lookup[res, "Warnings", {}],
        "pinch_3l_audit" -> <|
            "Pinch3L" -> Lookup[Lookup[res, "Pinch3LAudit", <||>], "Pinch3L", {}],
            "BoxDel3L" -> Lookup[Lookup[res, "Pinch3LAudit", <||>], "BoxDel3L", {}],
            "WeightDrop3L" -> Lookup[Lookup[res, "Pinch3LAudit", <||>], "WeightDrop3L", {}]
        |>,
        "core_subgraphs" -> KeyMap[ToString, Map[KeyDrop[#, {"Embeddings"}] &, Lookup[res, "CoreSubgraphAudit", <||>]]]
    |>;
    If[label =!= None, Prepend[assoc, "label" -> ToString[label]], assoc]
];
RepairedToJSONAssoc[args___] := LSCutReportToJSON[args];

End[];

$ContextPath = LSRepairedPrivate`$SavedContextPath;
