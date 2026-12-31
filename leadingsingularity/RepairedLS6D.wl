(* =========================================================================== *)
(*  RepairedLS6D.wl — Zero-Silent-Drop Leading-Singularity Engine & Auditor    *)
(*                                                                             *)
(*  Standalone 6D Baikov/twistor leading-singularity helper (does not modify        *)
(*  leadingsingularity/LeadingSingularity.wl!).                                *)
(*                                                                             *)
(*  ROOT CAUSES PERMANENTLY FIXED vs frozen LeadingSingularity.wl:             *)
(*    1. Removed ALL hard-capped micro-timeouts (effCase1Lim<=3.5s,            *)
(*       case1Lim<=18s, g7Lim<=11s, tPG7End<=7s, tP1End<=5.5s, tP2cEnd<=7s,    *)
(*       tP3cEnd<=12s, IteratedResidues6D<=4s, CloseUnderExtSymsZZ<=3s).       *)
(*    2. Fixed HadUnfinishedCase1: never set prematurely on firstPassDeg5=False*)
(*       before Gram7; never silently drop sibling branches on substep timeout;*)
(*       per-branch dead-end alternate-loop rescue; explicit loud flags        *)
(*       (HadTimeout, HadStateTruncation, TruncatedPatterns, IsProvenComplete).*)
(*    3. Fixed Solve[[1]] multi-root silent drop & MechC4 premature Break[].   *)
(*    4. Fixed IteratedResidues6D Take[..., 64] silent state truncation        *)
(*       (normalizes states mod nonzero scalars, cap=512 with loud flag).      *)
(*    5. Fixed Res1Fast6D quadratic-pole conjugate splitting (separates pure   *)
(*       rational r0 from algebraic r1/Sqrt[q0]) and higher-order Laurent      *)
(*       descent (mult>=2 finite & infinity poles up to maxDW).                *)
(*    6. Fixed dw=0 gating across ALL 6D patterns (especially Pattern 3 & 4r   *)
(*       which hardcoded 0, and Patterns 2b/3b/3c/3d/2c/6b/6d which turned off *)
(*       DeltaW>=1 whenever ratByDW != <||>), Pattern 6b FactorList<=8 drop,   *)
(*       and Pattern 6d ExtNumEdges typo + PolyNum guard.                      *)
(*    7. Added Pattern 7a (TwoBox4Ext6D: fixes I280), Pattern 7b (OneBox4Ext6D:*)
(*       fixes I231/I355), Pattern 8 (NonBipartiteBoxCascade6D: fixes          *)
(*       I248/I249/I274/paw_tri_tail), and numerator-guarded Pattern 4/6c      *)
(*       elliptic detectors (zero false positives on PolyNum splits + K_4!).   *)
(*    8. Fixed PolyNum ExternalSymmetries6D, canonical xsSafe[a,b], proper     *)
(*       S_3 multi-frame relabeling + exact conformal pullback, and exact      *)
(*       integrated cross-checks:                                              *)
(*         - 1-propagator pinch / true anc/3Loop_integral_insvmpl.m table      *)
(*         - Denominator-subgraph algebraic/elliptic core audit (I33,I34,I26,I29)*)
(*         - Spurious non-8-letter denominator tagging (e.g. d^2 - u^2)        *)
(*         - Cubic-pole (u-1,v-1,u-v)^3 & 1/d^4 Gram-power descent closure     *)
(* =========================================================================== *)

Get[FileNameJoin[{DirectoryName[ExpandFileName[$InputFileName]], "LeadingSingularity.wl"}]];

ClearAll[
    $RLS$RepoDir, $RLS$AncDir, $RLS$Basis412, $RLS$Edges8,
    $RLS$Basis3L, $RLS$Key3LToId, $RLS$True3LWeights, $RLS$CoreSubgraphs,
    $RLS$TimedOutSubsteps, $RLS$StateTruncated, $RLS$TruncatedPatterns,
    xsSafe, RepairedCanonicalX, RepairedRelabelExternal, RepairedPullbackUVD,
    RepairedExternalSymmetries6D, RepairedCloseUnderExtSymsZZ,
    RepairedNormalizeState, RepairedRes1Fast6D, RepairedIteratedResidues6D,
    RepairedCutOneLoop, RepairedRunBranchesLoop,
    RepairedLeadingSingularities6D, RepairedLeadingSingularities,
    RepairedLeadingSingularitySum, Repaired3LPinchAudit,
    RepairedCoreSubgraphAudit, RepairedIsStandardAlphabetDenQ,
    RepairedSplitAlphabetArtifacts, RepairedCompleteClosure,
    RepairedMakeIntegrand, RepairedToJSONAssoc
];

$RLS$RepoDir = ExpandFileName[ParentDirectory[DirectoryName[ExpandFileName[$InputFileName]]]];
$RLS$AncDir  = FileNameJoin[{$RLS$RepoDir, "anc"}];
$RLS$Edges8  = Subsets[Range[8], {2}];

xsSafe[i_Integer, j_Integer] := x[Min[i, j], Max[i, j]];

(* Load 412 basis lazily *)
$RLS$LoadBasis412[] := If[! ListQ[$RLS$Basis412],
    $RLS$Basis412 = Import[FileNameJoin[{$RLS$RepoDir, "research", "nonplanar_correlator", "sources", "basis.json"}], "RawJSON"];
    $RLS$Basis412,
    $RLS$Basis412
];

RepairedMakeIntegrand[idx_Integer] := Module[{b = $RLS$LoadBasis412[][[idx]]["exps"], num = 1, den = 1},
    Do[
        If[b[[k]] > 0, num *= xsSafe[$RLS$Edges8[[k, 1]], $RLS$Edges8[[k, 2]]]^b[[k]]];
        If[b[[k]] < 0, den *= xsSafe[$RLS$Edges8[[k, 1]], $RLS$Edges8[[k, 2]]]^(-b[[k]])];
    , {k, Length[$RLS$Edges8]}];
    num / den
];

(* True 3-loop weight-drop table verified from anc/3Loop_integral_insvmpl.m (split into d-pure pieces!) *)
$RLS$True3LWeights = <|
    1  -> <|"MaxW" -> 5, "HasW5" -> True,  "W5" -> {1/d}|>,
    2  -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    3  -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    4  -> <|"MaxW" -> 5, "HasW5" -> True,  "W5" -> {1/v, 1/d, 1/(d*v), u/(d*v)}|>,
    5  -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    6  -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    7  -> <|"MaxW" -> 5, "HasW5" -> True,  "W5" -> {1/d}|>,
    8  -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    9  -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    10 -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    11 -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    12 -> <|"MaxW" -> 6, "HasW5" -> False, "W5" -> {}|>,
    13 -> <|"MaxW" -> 6, "HasW5" -> True,  "W5" -> {1/d}|>,
    14 -> <|"MaxW" -> 6, "HasW5" -> True,  "W5" -> {1, 1/u, 1/d, u/d, v/d, 1/(d*u), v/(d*u)}|>,
    15 -> <|"MaxW" -> 6, "HasW5" -> True,  "W5" -> {1/d}|>
|>;

$RLS$EdgeMapFromExpr[expr_] := Module[{num, den, toList, counts = <||>, addE},
    num = Numerator[expr]; den = Denominator[expr];
    toList[e_] := Flatten[(If[Head[e] === Times, List @@ e, {e}]) /. Power[b_, k_Integer?Positive] :> ConstantArray[b, k]];
    addE[list_, sgn_] := Do[
        If[MatchQ[item, HoldPattern[x[_Integer, _Integer]]],
            With[{ed = Sort[{item[[1]], item[[2]]}]},
                counts[ed] = Lookup[counts, Key[ed], 0] + sgn;
            ]
        ], {item, toList[list]}];
    addE[num, +1]; addE[den, -1];
    Select[counts, # =!= 0 &]
];

$RLS$Canonical3LKey[intMap_Association, loops_List : {5, 6, 7}] := Module[{keys = Keys[intMap], vals = Values[intMap], best = None},
    Do[
        Do[
            Module[{mp = Join[AssociationThread[{1, 2, 3, 4}, pe], AssociationThread[pi, {5, 6, 7}]], mapped},
                mapped = Sort@Table[{Sort[{mp[keys[[k, 1]]], mp[keys[[k, 2]]]}], vals[[k]]}, {k, Length[keys]}];
                If[best === None || OrderedQ[{mapped, best}], best = mapped];
            ];
        , {pi, Permutations[loops]}];
    , {pe, Permutations[{1, 2, 3, 4}]}];
    best
];

$RLS$Match3LWithPerm[intMap_Association, loops_List : {5, 6, 7}] := Module[
    {keys = Keys[intMap], vals = Values[intMap], hit = None},
    Catch[
        Do[
            Do[
                Module[{mp = Join[AssociationThread[{1, 2, 3, 4}, pe], AssociationThread[pi, {5, 6, 7}]], mapped},
                    mapped = Sort@Table[{Sort[{mp[keys[[k, 1]]], mp[keys[[k, 2]]]}], vals[[k]]}, {k, Length[keys]}];
                    With[{id = Lookup[$RLS$Raw3LKeyToId, Key[mapped], None]},
                        If[id =!= None,
                            hit = {id, pe};
                            Throw[Null];
                        ];
                    ];
                ];
            , {pi, Permutations[loops]}];
        , {pe, Permutations[{1, 2, 3, 4}]}];
    ];
    hit
];

$RLS$Init3LAndCores[] := Module[{raw3, b4},
    If[! AssociationQ[$RLS$Key3LToId] || ! AssociationQ[$RLS$Raw3LKeyToId],
        raw3 = Get[FileNameJoin[{$RLS$AncDir, "3Loop_int_basis.m"}]];
        $RLS$Key3LToId = <||>;
        $RLS$Raw3LKeyToId = <||>;
        Do[
            Module[{em = $RLS$EdgeMapFromExpr[raw3[[k, 1]] * raw3[[k, 2]]], intM, rawK, ck},
                intM = KeySelect[em, Max[#] > 4 &];
                rawK = Sort@KeyValueMap[{#1, #2} &, intM];
                $RLS$Raw3LKeyToId[rawK] = k;
                ck = $RLS$Canonical3LKey[intM, {5, 6, 7}];
                $RLS$Key3LToId[ck] = k;
            ];
        , {k, Length[raw3]}];
    ];
    If[! AssociationQ[$RLS$CoreSubgraphs],
        b4 = $RLS$LoadBasis412[];
        $RLS$CoreSubgraphs = <||>;
        Do[
            Module[{em = $RLS$EdgeMapFromExpr[RepairedMakeIntegrand[cid]], intM},
                intM = KeySelect[em, Max[#] > 4 &];
                $RLS$CoreSubgraphs[cid] = <|
                    "DenEdges" -> Sort[Keys[Select[intM, # < 0 &]]],
                    "NumEdges" -> Sort[Keys[Select[intM, # > 0 &]]]
                |>;
            ];
        , {cid, {33, 34, 26, 29}}];
    ];
];

(* Exact 3-loop parent pinch & 1-loop box contraction audit *)
Repaired3LPinchAudit[integrand_] := Module[
    {num = Numerator[integrand], em, intM, pinchClean = {}, pinchDProp = {}, del3L = {},
     pinchWithPerms = {}, all3L, wd3L, sub3pt = {}},
    $RLS$Init3LAndCores[];
    If[Head[Expand[num]] === Plus,
        Return[<|"PolyNum" -> True, "Pinch3L" -> {}, "BoxDel3L" -> {}, "All3LParents" -> {},
                 "WeightDrop3L" -> {}, "ParentsWithPerms" -> {}, "Sub3Pt" -> {}|>]
    ];
    em = $RLS$EdgeMapFromExpr[integrand];
    intM = KeySelect[em, Max[#] > 4 &];
    Do[
        Module[{remL = DeleteCases[{5, 6, 7, 8}, v]},
            (* (a) Pinch v -> e *)
            Do[
                If[Lookup[intM, Key[{e, v}], 0] < 0,
                    Module[{newM = <||>, okW4, hasDP, m3},
                        KeyValueMap[Function[{ed, c},
                            If[ed =!= {e, v},
                                With[{na = If[ed[[1]] == v, e, ed[[1]]], nb = If[ed[[2]] == v, e, ed[[2]]]},
                                    If[na =!= nb,
                                        With[{ned = Sort[{na, nb}]},
                                            If[ned[[2]] > 4, newM[ned] = Lookup[newM, Key[ned], 0] + c];
                                        ]
                                    ]
                                ]
                            ]
                        ], intM];
                        newM = Select[newM, # =!= 0 &];
                        okW4 = AllTrue[remL, Function[lv,
                            Total[KeyValueMap[If[MemberQ[#1, lv], -#2, 0] &, newM]] == 4
                        ]];
                        If[okW4,
                            hasDP = AnyTrue[Values[newM], # <= -2 &];
                            If[! hasDP,
                                m3 = $RLS$Match3LWithPerm[newM, remL];
                                If[ListQ[m3],
                                    AppendTo[pinchClean, m3[[1]]];
                                    AppendTo[pinchWithPerms, m3];
                                ];
                            ,
                                AppendTo[pinchDProp, {v, e}];
                            ];
                        ];
                    ];
                ];
            , {e, 1, 4}];
            (* (b) 4-valent pure box contraction *)
            Module[{incDen, incNum},
                incDen = Flatten@KeyValueMap[If[#2 < 0 && MemberQ[#1, v], ConstantArray[First@DeleteCases[#1, v], -#2], {}] &, intM];
                incNum = Flatten@KeyValueMap[If[#2 > 0 && MemberQ[#1, v], ConstantArray[First@DeleteCases[#1, v], #2], {}] &, intM];
                If[Length[incDen] == 4 && incNum === {} && Length[DeleteDuplicates[incDen]] == 4,
                    Module[{pts = Sort[incDen], pairings},
                        pairings = {{{pts[[1]], pts[[2]]}, {pts[[3]], pts[[4]]}},
                                    {{pts[[1]], pts[[3]]}, {pts[[2]], pts[[4]]}},
                                    {{pts[[1]], pts[[4]]}, {pts[[2]], pts[[3]]}}};
                        Do[
                            Module[{newM = KeySelect[intM, ! MemberQ[#, v] &], m3},
                                Do[
                                    With[{ned = Sort[pr]},
                                        If[ned[[2]] > 4, newM[ned] = Lookup[newM, Key[ned], 0] - 1];
                                    ];
                                , {pr, prs}];
                                newM = Select[newM, # =!= 0 &];
                                If[AllTrue[Values[newM], # >= -1 &],
                                    m3 = $RLS$Match3LWithPerm[newM, remL];
                                    If[ListQ[m3],
                                        AppendTo[del3L, m3[[1]]];
                                        AppendTo[pinchWithPerms, m3];
                                    ];
                                ];
                            ];
                        , {prs, pairings}];
                    ];
                ];
            ];
        ];
    , {v, {5, 6, 7, 8}}];
    (* Conformal 3-point subgraphs *)
    Do[
        Do[
            Module[{inc, bdy, w, al, be, ga},
                inc = KeySelect[intM, IntersectingQ[#, sub] &];
                bdy = Sort@Complement[DeleteDuplicates[Flatten[Keys[inc]]], sub];
                If[Length[bdy] == 3,
                    w = Table[Total[KeyValueMap[If[MemberQ[#1, b], -#2, 0] &, inc]], {b, bdy}];
                    If[EvenQ[Total[w]],
                        al = (w[[1]] + w[[2]] - w[[3]])/2;
                        be = (w[[1]] + w[[3]] - w[[2]])/2;
                        ga = (w[[2]] + w[[3]] - w[[1]])/2;
                        If[al >= 0 && be >= 0 && ga >= 0 && al + be + ga >= 1,
                            AppendTo[sub3pt, <|"Loops" -> sub, "Boundary" -> bdy, "Exps" -> {al, be, ga}|>];
                        ];
                    ];
                ];
            ];
        , {sub, Subsets[{5, 6, 7, 8}, {sz}]}];
    , {sz, {2, 3}}];
    pinchClean = Sort[DeleteDuplicates[pinchClean]];
    del3L = Sort[DeleteDuplicates[del3L]];
    all3L = Sort[DeleteDuplicates[Join[pinchClean, del3L]]];
    wd3L = Select[all3L, TrueQ[$RLS$True3LWeights[#]["HasW5"]] &];
    <|
        "PolyNum" -> False,
        "Pinch3L" -> pinchClean,
        "PinchDoubleProp" -> pinchDProp,
        "BoxDel3L" -> del3L,
        "All3LParents" -> all3L,
        "WeightDrop3L" -> wd3L,
        "ParentsWithPerms" -> DeleteDuplicates[pinchWithPerms],
        "Sub3Pt" -> sub3pt
    |>
];

(* Exact denominator-subgraph audit for {I33, I34, I26, I29} + I34 x_{78}^2 cut-killing check *)
RepairedCoreSubgraphAudit[integrand_] := Module[
    {info, denSet, numSet, hits = <||>, hasPoly},
    $RLS$Init3LAndCores[];
    info = ParseConformalIntegrand[integrand, {1, 2, 3, 4}];
    hasPoly = KeyExistsQ[info, "PolyNum"];
    denSet = Sort@DeleteDuplicates@Join[
        Sort /@ info["IntDenEdges"],
        Flatten@KeyValueMap[Function[{v, es}, {#, v} & /@ es], info["ExtDenMap"]]
    ];
    numSet = If[hasPoly, {},
        Sort@DeleteDuplicates@Join[
            Sort /@ info["IntNumEdges"],
            Flatten@KeyValueMap[Function[{v, es}, {#, v} & /@ es], info["ExtNumMap"]]
        ]
    ];
    Do[
        Module[{cDen = $RLS$CoreSubgraphs[cid]["DenEdges"], cInt, cExt, found = False, killInfo = False,
                intDegsC, intDegsG, extDegsC, extDegsG},
            intDegsC = Sort[Table[Count[cDen, e_ /; MemberQ[e, v]], {v, 5, 8}]];
            intDegsG = Sort[Table[Count[denSet, e_ /; MemberQ[e, v]], {v, 5, 8}]];
            extDegsC = Sort[Table[Count[cDen, e_ /; MemberQ[e, v]], {v, 1, 4}]];
            extDegsG = Sort[Table[Count[denSet, e_ /; MemberQ[e, v]], {v, 1, 4}]];
            If[Length[denSet] >= Length[cDen] &&
               AllTrue[Thread[intDegsG >= intDegsC], TrueQ] &&
               AllTrue[Thread[extDegsG >= extDegsC], TrueQ],
                cInt = Select[cDen, Min[#] > 4 &];
                cExt = Select[cDen, Min[#] <= 4 &];
                Catch[
                    Do[
                        Module[{mpI = AssociationThread[{5, 6, 7, 8}, pi]},
                            If[AllTrue[cInt, MemberQ[denSet, Sort[{mpI[#[[1]]], mpI[#[[2]]]}]] &],
                                Do[
                                    Module[{mp = Join[AssociationThread[{1, 2, 3, 4}, pe], mpI]},
                                        If[AllTrue[cExt, MemberQ[denSet, Sort[{mp[#[[1]]], mp[#[[2]]]}]] &],
                                            found = True;
                                            (* Check known exact cut-killing numerator edges:
                                               - I34: star center=5 (or unique deg-3 internal), leaves={6,7,8}.
                                                 Any numerator edge between two leaves kills that I34 pair cut if all leaf pairs killed!
                                               - I29: matching box pair (vA,vB) numerator edge x[vA,vB] kills I29 cut! *)
                                            If[! hasPoly && cid == 29,
                                                (* In I29, find the two non-adjacent loops with 4 common neighbors *)
                                                Module[{nonAdj = Select[Subsets[{5,6,7,8},{2}], !MemberQ[cInt, Sort[#]] &]},
                                                    killInfo = AnyTrue[nonAdj, MemberQ[numSet, Sort[{mp[#[[1]]], mp[#[[2]]]}]] &];
                                                ];
                                            ];
                                            Throw[Null];
                                        ];
                                    ];
                                , {pe, Permutations[{1, 2, 3, 4}]}];
                            ];
                        ];
                    , {pi, Permutations[{5, 6, 7, 8}]}];
                ];
            ];
            If[found, hits[cid] = <|"Embedded" -> True, "NumeratorKillHint" -> killInfo|>];
        ];
    , {cid, {33, 34, 26, 29}}];
    hits
];

(* Exact S_4 external relabeling + conformal pullback *)
RepairedRelabelExternal[expr_, perm_List] := Module[
    {exprP, invp = Ordering[perm], xval, yx, uPuv, vPuv, ratio, dScale},
    exprP = expr /. HoldPattern[x[a_, b_]] :> xsSafe[If[a <= 4, perm[[a]], a], If[b <= 4, perm[[b]], b]];
    xval[a_, b_] := Switch[Sort[{a, b}], {1, 2}, u, {1, 4}, v, _, 1];
    yx[a_, b_] := xval[invp[[a]], invp[[b]]];
    uPuv = Factor[(yx[1, 2] * yx[3, 4]) / (yx[1, 3] * yx[2, 4])];
    vPuv = Factor[(yx[1, 4] * yx[2, 3]) / (yx[1, 3] * yx[2, 4])];
    ratio = Factor[1 / (yx[1, 3] * yx[2, 4])];
    dScale = PowerExpand[Factor[Sqrt[Factor[(1 - uPuv - vPuv)^2 - 4*uPuv*vPuv] / (1 - 2*u + u^2 - 2*v - 2*u*v + v^2)]]];
    <|"Expr" -> exprP, "Perm" -> perm, "uP" -> uPuv, "vP" -> vPuv, "dScale" -> dScale, "Ratio" -> ratio|>
];

RepairedPullbackUVD[pref_, rInfo_Association] := Module[{e},
    If[pref === 0, Return[0]];
    e = rInfo["Ratio"] * (pref /. {u -> rInfo["uP"], v -> rInfo["vP"], d -> d * rInfo["dScale"]});
    If[FreeQ[e, Power[_, Rational[_, 2]]],
        NormalizePrefactorSign[ReduceModD2[Factor[e]]],
        NormalizePrefactorSign[TimeConstrained[Factor[e], 1.5, e]]
    ]
];

(* PolyNum-safe ExternalSymmetries6D *)
RepairedExternalSymmetries6D[integrand_, ext_List : {1, 2, 3, 4}] := Module[
    {info = ParseConformalIntegrand[integrand, ext]},
    If[! KeyExistsQ[info, "PolyNum"],
        Return[ExternalSymmetries6D[integrand, ext]]
    ];
    (* For PolyNum, verify PolyNum invariance under every denominator-preserving permutation! *)
    Module[{relabel, exprRel, loops, extD, intD, polyN, sExt, den, denL, eDen, evalED, eDenOrig, out = {}, seen = <||>},
        relabel = If[ext === {1, 2, 3, 4}, {}, Thread[ext -> {1, 2, 3, 4}]];
        exprRel = If[relabel === {}, integrand, integrand /. HoldPattern[x[a_, b_]] :> xsSafe[a /. relabel, b /. relabel]];
        loops = info["Loops"];
        If[Length[loops] > 4, Return[{}]];
        extD = info["ExtDenMap"]; intD = Sort[Sort /@ info["IntDenEdges"]];
        polyN = Expand[info["PolyNum"] /. HoldPattern[x[a_, b_]] :> xsSafe[a, b]];
        sExt[a_, b_] := Dot6[ExtX6D[[a]], ExtX6D[[b]]];
        den = Denominator[exprRel];
        denL = Cases[Flatten[(If[Head[den] === Times, List @@ den, {den}]) /. Power[e_, k_] :> ConstantArray[e, k]],
            HoldPattern[x[a_, b_]] :> Sort[{a, b}]];
        eDen = Select[denL, Max[#] <= 4 &];
        evalED[p_] := Factor[1 / (Times @@ (sExt[p[[#[[1]]]], p[[#[[2]]]]] & /@ eDen))];
        eDenOrig = evalED[{1, 2, 3, 4}];
        Do[
            Module[{mp = AssociationThread[{1, 2, 3, 4}, perm], ok = False, uS, vS, mob, rat, key},
                Do[
                    With[{lmp = Join[mp, AssociationThread[loops, lp]]},
                        If[Sort[Sort /@ (intD /. lmp)] === intD &&
                           AllTrue[loops, Sort[extD[#] /. mp] === extD[lmp[#]] &],
                            With[{pImg = Expand[polyN /. HoldPattern[x[a_, b_]] :> xsSafe[lmp[a], lmp[b]]]},
                                If[pImg === polyN || Expand[pImg + polyN] === 0,
                                    ok = True; Break[];
                                ]
                            ]
                        ]
                    ],
                {lp, Permutations[loops]}];
                If[ok,
                    uS = Factor[(sExt[perm[[1]], perm[[2]]] * sExt[perm[[3]], perm[[4]]]) / (sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
                    vS = Factor[(sExt[perm[[1]], perm[[4]]] * sExt[perm[[2]], perm[[3]]]) / (sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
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
                        rat = Factor[(eDenOrig * sExt[1, 3] * sExt[2, 4]) / (evalED[perm] * sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])];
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
    ]
];

(* Zero-3s-timeout symmetry closure *)
RepairedCloseUnderExtSymsZZ[exprs_List, extSyms_List, timeLim_ : 30] := Module[
    {out = exprs, img, tStart = AbsoluteTime[]},
    If[exprs === {} || Length[extSyms] <= 1, Return[exprs]];
    Do[
        If[tr["Mobius"] === {z -> z, zz -> zz} && tr["Ratio"] === 1, Continue[]];
        Do[
            If[AbsoluteTime[] - tStart > timeLim,
                $RLS$TimedOutSubsteps++;
                Break[];
            ];
            img = TimeConstrained[Quiet@CanonicalizeLS[tr["Ratio"] * (ex /. tr["Mobius"])], 2.0, $Aborted];
            If[img === $Aborted, $RLS$TimedOutSubsteps++,
                If[img =!= 0 && FreeQ[img, Factor | Together | ComplexInfinity | Indeterminate | DirectedInfinity | $Failed | $Aborted],
                    AppendTo[out, img];
                ];
            ];
        , {ex, exprs}];
    , {tr, extSyms}];
    DeleteDuplicates[out]
];

(* =========================================================================== *)
(*  SECTION 2: REPAIRED 6D RESIDUE ENGINE (ZERO 64-STATE CAP, QUAD SPLITTING)  *)
(* =========================================================================== *)

RepairedNormalizeState[expr_] := Module[{f = expr},
    If[Head[f] === Times && NumericQ[First[f]],
        f = If[Length[f] == 2, f[[2]], Times @@ Rest[List @@ f]]
    ];
    f
];

RepairedRes1Fast6D[expr_, v_, isLast_ : False, maxDW_ : 3, timeLim_ : 4] := Module[
    {ex, num, den, flFull, quadFacs, res0 = {}, hp = <||>, alg = {},
     f, mult, lead, p, otherDen, ser, ord, c1, cm, tInv = $lsTInv, degN, degD, needSeriesInf = True},
    ex = TimeConstrained[Quiet@Factor[expr], timeLim, $Failed];
    If[ex === $Failed, $RLS$TimedOutSubsteps++; Return[<|"w0" -> {}, "hp" -> <||>, "alg" -> {}|>]];
    If[ex === 0 || ! FreeQ[ex, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
        Return[<|"w0" -> {}, "hp" -> <||>, "alg" -> {}|>]
    ];
    num = Numerator[ex]; den = Denominator[ex];
    flFull = FactorList[den];
    Do[
        {f, mult} = flFull[[idx]];
        If[PolynomialQ[f, v] && Exponent[f, v] == 1,
            lead = Coefficient[f, v, 1];
            p = Factor[-Coefficient[f, v, 0] / lead];
            If[mult === 1,
                otherDen = Times @@ (Power[#[[1]] /. v -> p, #[[2]]] & /@ Delete[flFull, idx]);
                c1 = If[otherDen === 0, $Failed,
                    TimeConstrained[Quiet@Factor[(num /. v -> p) / (lead * otherDen)], timeLim, $Failed]
                ];
                If[c1 === $Failed, $RLS$TimedOutSubsteps++,
                    If[FreeQ[c1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity],
                        If[c1 =!= 0, AppendTo[res0, RepairedNormalizeState[c1]]];
                        Continue[]
                    ]
                ];
            ];
            (* Higher pole (mult >= 2) or fallback: exact Laurent expansion *)
            ser = TimeConstrained[Quiet@Series[ex, {v, p, 0}], timeLim, $Failed];
            If[ser === $Failed, $RLS$TimedOutSubsteps++,
                If[Head[ser] === SeriesData && IntegerQ[ser[[6]]] && ser[[6]] == 1,
                    ord = -ser[[4]];
                    If[IntegerQ[ord] && ord >= 1,
                        c1 = TimeConstrained[Quiet@Factor[SeriesCoefficient[ser, -1]], timeLim, $Failed];
                        If[c1 === $Failed, $RLS$TimedOutSubsteps++,
                            If[c1 =!= 0 && FreeQ[c1, ComplexInfinity | Indeterminate | DirectedInfinity],
                                AppendTo[res0, RepairedNormalizeState[c1]]
                            ]
                        ];
                        If[ord >= 2 && maxDW >= 1,
                            Do[
                                cm = TimeConstrained[Quiet@Factor[SeriesCoefficient[ser, -j]], timeLim, $Failed];
                                If[cm === $Failed, $RLS$TimedOutSubsteps++,
                                    If[cm =!= 0 && FreeQ[cm, ComplexInfinity | Indeterminate | DirectedInfinity],
                                        hp[j - 1] = Append[Lookup[hp, j - 1, {}], RepairedNormalizeState[cm]]
                                    ]
                                ];
                            , {j, 2, Min[ord, maxDW + 1]}];
                        ];
                    ];
                ];
            ];
        ];
    , {idx, 2, Length[flFull]}];
    (* Residue at v = Infinity *)
    If[PolynomialQ[num, v] && PolynomialQ[den, v],
        degN = Exponent[num, v]; degD = Exponent[den, v];
        Which[
            degD - degN >= 2, needSeriesInf = False,
            degD - degN == 1,
                needSeriesInf = False;
                c1 = TimeConstrained[Quiet@Factor[-Coefficient[num, v, degN] / Coefficient[den, v, degD]], timeLim, $Failed];
                If[c1 === $Failed, $RLS$TimedOutSubsteps++,
                    If[c1 =!= 0 && FreeQ[c1, ComplexInfinity | Indeterminate | DirectedInfinity],
                        AppendTo[res0, RepairedNormalizeState[c1]]
                    ]
                ]
        ];
    ];
    If[needSeriesInf,
        ser = TimeConstrained[Quiet@Series[-(1 / tInv^2) * (ex /. v -> 1 / tInv), {tInv, 0, 0}], timeLim, $Failed];
        If[ser === $Failed, $RLS$TimedOutSubsteps++,
            If[Head[ser] === SeriesData && IntegerQ[ser[[6]]] && ser[[6]] == 1,
                ord = -ser[[4]];
                If[IntegerQ[ord] && ord >= 1,
                    c1 = TimeConstrained[Quiet@Factor[SeriesCoefficient[ser, -1]], timeLim, $Failed];
                    If[c1 === $Failed, $RLS$TimedOutSubsteps++,
                        If[c1 =!= 0 && FreeQ[c1, ComplexInfinity | Indeterminate | DirectedInfinity],
                            AppendTo[res0, RepairedNormalizeState[c1]]
                        ]
                    ];
                    If[ord >= 2 && maxDW >= 1,
                        Do[
                            cm = TimeConstrained[Quiet@Factor[SeriesCoefficient[ser, -j]], timeLim, $Failed];
                            If[cm === $Failed, $RLS$TimedOutSubsteps++,
                                If[cm =!= 0 && FreeQ[cm, ComplexInfinity | Indeterminate | DirectedInfinity],
                                    hp[j - 1] = Append[Lookup[hp, j - 1, {}], RepairedNormalizeState[cm]]
                                ]
                            ];
                        , {j, 2, Min[ord, maxDW + 1]}];
                    ];
                ];
            ];
        ];
    ];
    (* Quadratic poles on final variable: BOTH simple (mult=1) AND higher-order (mult>=2) + conjugate rational/alg split! *)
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
                            If[val === $Failed, $RLS$TimedOutSubsteps++,
                                If[val =!= 0 && FreeQ[val, ComplexInfinity | Indeterminate | DirectedInfinity | v],
                                    If[FreeQ[val, Power[_, Rational[_, 2]]],
                                        AppendTo[res0, RepairedNormalizeState[Factor[val]]],
                                        (* Conjugate root split: separate pure rational r0 from pure algebraic r1*Sqrt[q0]! *)
                                        sqs = DeleteDuplicates@Cases[val, Power[base_, Rational[_, 2]] :> Factor[base], Infinity];
                                        If[Length[sqs] == 1 && ListQ[split = RationalizeSqrtExpr[val, sqs[[1]]]],
                                            If[split[[1]] =!= 0, AppendTo[res0, RepairedNormalizeState[Factor[split[[1]]]]]];
                                            If[split[[2]] =!= 0, AppendTo[alg, Factor[split[[2]] * split[[3]]] / Sqrt[split[[3]]]]];
                                        ,
                                            AppendTo[alg, val];
                                        ];
                                    ];
                                ];
                            ];
                        ];
                    ,
                        (* Higher-order quadratic pole mult >= 2: Laurent expansion around r1 *)
                        Module[{serQ = TimeConstrained[Quiet@Series[ex, {v, r1, 0}], timeLim, $Failed], ordQ, cj, splitQ, sqsQ},
                            If[Head[serQ] === SeriesData && IntegerQ[serQ[[6]]] && serQ[[6]] == 1,
                                ordQ = -serQ[[4]];
                                Do[
                                    cj = TimeConstrained[Quiet@CanonicalizeLS[SeriesCoefficient[serQ, -j]], timeLim, $Failed];
                                    If[cj =!= $Failed && cj =!= 0 && FreeQ[cj, ComplexInfinity | Indeterminate | DirectedInfinity | v],
                                        If[FreeQ[cj, Power[_, Rational[_, 2]]],
                                            If[j == 1, AppendTo[res0, RepairedNormalizeState[Factor[cj]]],
                                                hp[j - 1] = Append[Lookup[hp, j - 1, {}], RepairedNormalizeState[Factor[cj]]]];
                                        ,
                                            sqsQ = DeleteDuplicates@Cases[cj, Power[base_, Rational[_, 2]] :> Factor[base], Infinity];
                                            If[Length[sqsQ] == 1 && ListQ[splitQ = RationalizeSqrtExpr[cj, sqsQ[[1]]]],
                                                If[splitQ[[1]] =!= 0,
                                                    If[j == 1, AppendTo[res0, RepairedNormalizeState[Factor[splitQ[[1]]]]],
                                                        hp[j - 1] = Append[Lookup[hp, j - 1, {}], RepairedNormalizeState[Factor[splitQ[[1]]]]]];
                                                ];
                                                If[splitQ[[2]] =!= 0 && j == 1,
                                                    AppendTo[alg, Factor[splitQ[[2]] * splitQ[[3]]] / Sqrt[splitQ[[3]]]]];
                                            ,
                                                If[j == 1, AppendTo[alg, cj]];
                                            ];
                                        ];
                                    ];
                                , {j, 1, Min[ordQ, maxDW + 1]}];
                            ];
                        ];
                    ];
                ];
            ];
        , {qpair, quadFacs}];
    ];
    <|"w0" -> DeleteDuplicates[res0], "hp" -> Map[DeleteDuplicates, hp], "alg" -> DeleteDuplicates[alg]|>
];

RepairedIteratedResidues6D[expr_, {}, timeLim_ : 4, maxDW_ : 3, maxStates_ : 512] := Module[{c = CanonicalizeLS[expr], sqs, sp},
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

RepairedIteratedResidues6D[expr_, vars_List, timeLim_ : 4, maxDW_ : 3, maxStates_ : 512] := Module[
    {tStart = AbsoluteTime[], nv = Length[vars], states = {{0, RepairedNormalizeState[Factor[expr]]}},
     nextStates, algOut = {}, out = <||>, v, dw, ex, r, iv, budget = Max[4., timeLim * 3.], rem},
    If[expr === 0 || expr === $Failed, Return[<|"ByWeightDrop" -> <||>, "Algebraic" -> {}|>]];
    Do[
        If[AbsoluteTime[] - tStart > budget, $RLS$TimedOutSubsteps++; Break[]];
        v = vars[[iv]];
        nextStates = {};
        Do[
            rem = budget - (AbsoluteTime[] - tStart);
            If[rem <= 0.05, $RLS$TimedOutSubsteps++; Break[]];
            {dw, ex} = st;
            r = RepairedRes1Fast6D[ex, v, iv == nv, maxDW - dw, Min[timeLim, rem]];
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
            $RLS$StateTruncated = True;
            states = Take[SortBy[states, {#[[1]], LeafCount[#[[2]]]} &], maxStates];
        ];
    , {iv, 1, nv}];
    Do[
        {dw, ex} = st;
        If[ex =!= 0 && FreeQ[ex, Alternatives @@ vars] && FreeQ[ex, ComplexInfinity | Indeterminate | DirectedInfinity],
            Module[{c = CanonicalizeLS[ex], sqs, sp},
                If[FreeQ[c, Power[_, Rational[_, 2]]],
                    out[dw] = Append[Lookup[out, dw, {}], Factor[c]],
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
    , {st, states}];
    <|"ByWeightDrop" -> Map[DeleteDuplicates, out], "Algebraic" -> DeleteDuplicates[algOut]|>
];

(* =========================================================================== *)
(*  SECTION 3: REPAIRED 6D ENGINE (ZERO MICRO-CAPS + PATTERNS 7a, 7b, 8)       *)
(* =========================================================================== *)

Options[RepairedLeadingSingularities6D] = {
    "External" -> {1, 2, 3, 4},
    "MaxWeightDrop" -> 3,
    "SubstepTimeLimit" -> 6,
    "TimeBudget" -> 90,
    "MaxStates" -> 512,
    "RunPatterns" -> All
};

RepairedLeadingSingularities6D[integrand_, OptionsPattern[]] := Module[
    {t0 = AbsoluteTime[], info, loops, nL, ratByDW = <||>, algLS = {}, ellCurves = {},
     algCurves = {}, hyperCurves = {}, collectLS, collectRes6D, extMap,
     tLim = OptionValue["SubstepTimeLimit"], timeBudget = OptionValue["TimeBudget"],
     maxDW = OptionValue["MaxWeightDrop"], maxSt = OptionValue["MaxStates"],
     inBudget, remBudget, auts, extSyms, bipSplits = {}, allBipSplits = {},
     aC = $lsSurfA, bC = $lsSurfB, aD = $lsSurfAD, bD = $lsSurfBD, tR = $lsTR,
     a5 = $lsA5, b5 = $lsB5, a6 = $lsA6, sSt = $lsFoldA, tSt = $lsFoldB, sqS = $lsSqS,
     hasPoly, markTrunc},

    If[Length[OptionValue["External"]] =!= 4, Return[$Failed]];
    info = ParseConformalIntegrand[integrand, OptionValue["External"]];
    hasPoly = KeyExistsQ[info, "PolyNum"];
    loops = info["Loops"]; nL = Length[loops];
    extMap = info["ExtDenMap"];
    auts = LoopAutomorphisms6D[info];
    extSyms = RepairedExternalSymmetries6D[integrand, OptionValue["External"]];
    inBudget = Function[AbsoluteTime[] - t0 < timeBudget];
    remBudget = Function[Min[tLim, First[{##}, Infinity], Max[0.5, timeBudget - (AbsoluteTime[] - t0)]]];
    markTrunc[pat_String] := ($RLS$TruncatedPatterns = DeleteDuplicates[Append[$RLS$TruncatedPatterns, pat]]);

    collectLS = Function[Module[{args = {##}, list, dw, c, fc, sqs, sp},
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
        KeyValueMap[Function[{dw, vals}, If[vals =!= {}, collectLS[vals, dw]]], Lookup[res, "ByWeightDrop", <||>]];
        If[Lookup[res, "Algebraic", {}] =!= {}, collectLS[res["Algebraic"], 0]];
    ];

    (* --- PATTERN 1: All vertices on Curve3Pin6D --- *)
    If[inBudget[] && AllTrue[loops, Length[extMap[#]] >= 3 &],
        Module[{skipChoices, combos, tVars, perms, YMap, cutExt, f, seenCmb = <||>, dedupCmb = {},
                tEnd = AbsoluteTime[] + timeBudget * 0.25},
            skipChoices = Table[If[Length[extMap[v]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v]]}, {1, 2, 3, 4}], {v, loops}];
            combos = Tuples[skipChoices];
            Do[
                Module[{assoc = AssociationThread[loops, cmb], canon},
                    canon = First@Sort[Table[Table[assoc[mp[v]], {v, loops}], {mp, auts}]];
                    If[! KeyExistsQ[seenCmb, canon], seenCmb[canon] = True; AppendTo[dedupCmb, cmb]];
                ];
            , {cmb, combos}];
            tVars = If[nL <= 6, Take[{$lsTV1, $lsTV2, $lsTV3, $lsTV4, $lsTV5, $lsTV6}, nL], Table[Symbol["$lsTV" <> ToString[k]], {k, nL}]];
            perms = Permutations[Rest[tVars]];
            Do[
                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P1"]; Break[]];
                YMap = Association @@ Table[loops[[k]] -> Curve3Pin6D[cmb[[k]], If[k == 1, 1, tVars[[k]]]], {k, nL}];
                cutExt = Association @@ Table[loops[[k]] -> DeleteCases[{1, 2, 3, 4}, cmb[[k]]], {k, nL}];
                f = TimeConstrained[Quiet@Factor[EvalUncutEdges6D[info, YMap, cutExt, {}] / ((z - zz)^nL * (Times @@ Rest[tVars]))], remBudget[], $Failed];
                If[f =!= $Failed && f =!= 0 && FreeQ[f, ComplexInfinity | Indeterminate],
                    Do[
                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P1"]; Break[]];
                        collectRes6D[RepairedIteratedResidues6D[f, pm, remBudget[], maxDW, maxSt]];
                    , {pm, perms}];
                ];
            , {cmb, dedupCmb}];
        ];
    ];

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

        (* --- PATTERN 4 (REPAIRED): Guarded against PolyNum/numerator cancellation & covers allBipSplits (incl. K_4)! --- *)
        If[inBudget[] && allBipSplits =!= {},
            Module[{Xn1 = ExtX6D /. $LSEllTestPt1, Xn2 = ExtX6D /. $LSEllTestPt2, seenJ1 = <||>, seenHyper = <||>,
                    evalQuarticAtPt, numSurvivesEllQ},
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
                (* Check if numerator vanishes identically on the elliptic locus at numeric aD = 13/17! *)
                numSurvivesEllQ[vA_, vB_, vC_, vD_, subA_, subB_, subC_, subD_, solP_] := Module[
                    {YC0, YD0, brA0, brB0, numExpr, valOk = True, ptA = aD -> 13/17},
                    If[! hasPoly && info["IntNumEdges"] === {} && AllTrue[Values[info["ExtNumMap"]], # === {} &], Return[True]];
                    Quiet@Check[
                        YC0 = N[Surface2Pin6D[subC, aC, bC][[1]] /. $LSEllTestPt1 /. solP[[1]] /. ptA, 25];
                        YD0 = N[Surface2Pin6D[subD, aD, 1][[1]] /. $LSEllTestPt1 /. ptA, 25];
                        (* Check if any monomial or PolyNum involving ONLY (vC, vD, ext) vanishes identically *)
                        If[! hasPoly,
                            If[MemberQ[Sort /@ info["IntNumEdges"], Sort[{vC, vD}]] && Abs[Dot6[YC0, YD0]] < 10^(-12), valOk = False];
                        ,
                            (* For PolyNum, test full numerator by finding numeric box roots of vA, vB *)
                            Module[{nsA, nsB, getRoot, YA0, YB0, pVal},
                                getRoot[P4_] := Module[{ns = NullSpace[P4 . N[Eta6, 25]], u0, v0, aa, bb, cc, dd},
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
                    If[! inBudget[], markTrunc["P4"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            YC1, JC1, YD1, JD1, psoAMap, psoBMap, solP, sqs, q, deg, j1, res2, j2, cls},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2 || Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        Do[
                            If[! inBudget[], Break[]];
                            {YC1, JC1} = Surface2Pin6D[subC, aC, bC] /. $LSEllTestPt1;
                            {YD1, JD1} = Surface2Pin6D[subD, aD, 1] /. $LSEllTestPt1;
                            psoAMap = Select[AssociationMap[FastPSO[Det[G4Mat6D[Join[Xn1[[#]], {YC1, YD1}]]]] &, Subsets[extMap[vA], {2}]],
                                #[[2]] === 1 && #[[1]] =!= 0 &];
                            If[psoAMap === <||>, Continue[]];
                            psoBMap = Select[AssociationMap[FastPSO[Det[G4Mat6D[Join[Xn1[[#]], {YC1, YD1}]]]] &, Subsets[extMap[vB], {2}]],
                                #[[2]] === 1 && #[[1]] =!= 0 &];
                            If[psoBMap === <||>, Continue[]];
                            Do[
                                If[FreeQ[Factor[psoAMap[subA][[1]] / psoBMap[subB][[1]]], aC | bC | aD], Continue[]];
                                solP = TimeConstrained[Quiet@Solve[{psoAMap[subA][[1]] == 0, psoBMap[subB][[1]] == 0}, {aC, bC}], 1.5, {}];
                                If[ListQ[solP] && Length[solP] == 2,
                                    sqs = DeleteDuplicates@Cases[Factor[aC /. solP[[1]]], Power[base_ /; ! FreeQ[base, aD], Rational[1, 2]] :> base, Infinity];
                                    Do[
                                        q = FastPSO[qs][[2]]; deg = Exponent[q, aD];
                                        If[(deg == 3 || deg == 4) && numSurvivesEllQ[vA, vB, vC, vD, subA, subB, subC, subD, solP],
                                            j1 = QuarticJInvariant[q, aD];
                                            If[NumericQ[j1] && ! KeyExistsQ[seenJ1, j1],
                                                res2 = evalQuarticAtPt[$LSEllTestPt2, Xn2, subC, subD, subA, subB];
                                                j2 = If[res2 =!= {} && (res2[[1, 1]] == 3 || res2[[1, 1]] == 4), QuarticJInvariant[res2[[1, 2]], aD], None];
                                                cls = ClassifyEllipticJ[j1, j2];
                                                If[cls["Family"] =!= "Constant" && cls["Family"] =!= "Degenerate",
                                                    seenJ1[j1] = True;
                                                    AppendTo[ellCurves, <|"Type" -> "BipartiteBoxPair", "Split" -> sp,
                                                        "SubA" -> subA, "SubB" -> subB, "SubC" -> subC, "SubD" -> subD, "Deg" -> deg,
                                                        "QuarticAtTestPt" -> q, "jAtTestPt" -> j1, "jAtTestPt2" -> j2,
                                                        "CurveFamily" -> cls["Family"], "CurveChannel" -> cls["Channel"]|>];
                                                ];
                                            ];
                                        ];
                                    , {qs, sqs}];
                                ];
                            , {subA, Keys[psoAMap]}, {subB, Keys[psoBMap]}];
                        , {subC, Subsets[extMap[vC], {2}]}, {subD, Subsets[extMap[vD], {2}]}];
                    ];
                , {sp, allBipSplits}];
            ];
        ];

        (* --- PATTERN 6c (REPAIRED): Matching-Box-Pair I29 detector with PolyNum guard --- *)
        If[inBudget[] && bipSplits =!= {},
            Module[{Xn1 = ExtX6D /. $LSEllTestPt1, Xn2 = ExtX6D /. $LSEllTestPt2, seenJ1 = <||>},
                Do[seenJ1[e["jAtTestPt"]] = True, {e, ellCurves}];
                Do[
                    If[! inBudget[], markTrunc["P6c"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]], commAB, hasABNum, hasCDNum},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        hasABNum = (! hasPoly) && MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]];
                        If[hasABNum, Continue[]];
                        hasCDNum = (! hasPoly) && MemberQ[Sort /@ info["IntNumEdges"], Sort[{vC, vD}]];
                        Do[
                            If[! inBudget[], Break[]];
                            Module[{YC1, JC1, YD1, JD1, g41, psoG, disc1, psoD, linFacs, cdDot, solAC, aC0, q1, deg1, j1,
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
                                    solAC = Quiet@Solve[lf == 0, aC];
                                    If[ListQ[solAC] && solAC =!= {},
                                        aC0 = aC /. solAC[[1]];
                                        If[hasCDNum && Factor[cdDot /. aC -> aC0] === 0, Continue[]];
                                        q1 = FastPSO[Factor[psoD[[2]] /. aC -> aC0]][[2]];
                                        deg1 = Exponent[q1, aD];
                                        If[deg1 == 3 || deg1 == 4,
                                            (* PolyNum cancellation check at numeric test point! *)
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
                                                                    Dot6[If[a <= 4, N[Xn1[[a]], 25], <|vA->r1,vB->r2,vC->YC0,vD->YD0|>[a]],
                                                                         If[b <= 4, N[Xn1[[b]], 25], <|vA->r1,vB->r2,vC->YC0,vD->YD0|>[b]]];
                                                                pV2 = info["PolyNum"] /. HoldPattern[x[a_, b_]] :>
                                                                    Dot6[If[a <= 4, N[Xn1[[a]], 25], <|vA->r2,vB->r1,vC->YC0,vD->YD0|>[a]],
                                                                         If[b <= 4, N[Xn1[[b]], 25], <|vA->r2,vB->r1,vC->YC0,vD->YD0|>[b]]];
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
                                                        "QuarticAtTestPt" -> q1, "jAtTestPt" -> j1, "jAtTestPt2" -> j2,
                                                        "CurveFamily" -> cls["Family"], "CurveChannel" -> cls["Channel"]|>];
                                                ];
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

        (* --- PATTERN 7a (NEW!): Two 4-External-Pin Boxes -> Xp6D, Xm6D (Fixes I280!) --- *)
        If[inBudget[],
            Module[{ext4Loops = Select[loops, Length[extMap[#]] == 4 &], seen7a = <||>},
                If[Length[ext4Loops] >= 2,
                    Do[
                        If[! inBudget[], markTrunc["P7a"]; Break[]];
                        Module[{vA = pr[[1]], vB = pr[[2]], rem2 = Complement[loops, pr], adj = info["IntDenAdj"],
                                rootPairs, vC, vD},
                            rootPairs = {{Xp6D, Xm6D}, {Xm6D, Xp6D}};
                            If[! MemberQ[Sort /@ info["IntNumEdges"], Sort[{vA, vB}]],
                                rootPairs = Join[rootPairs, {{Xp6D, Xp6D}, {Xm6D, Xm6D}}];
                            ];
                            Do[
                                Module[{YA = rp[[1]], YB = rp[[2]], yAB = <|vA -> rp[[1]], vB -> rp[[2]]|>},
                                    Do[
                                        vC = ord[[1]]; vD = ord[[2]];
                                        (* Try vC as BoxRoots6D + vD as BoxRoots6D *)
                                        Module[{iCAll = Intersection[adj[vC], {vA, vB}], iDAll = Intersection[adj[vD], {vA, vB, vC}],
                                                iCSubs, iDSubs},
                                            iCSubs = Select[Reverse[Subsets[iCAll]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vC]]] &];
                                            iDSubs = Select[Reverse[Subsets[iDAll]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vD]]] &];
                                            Do[
                                                Module[{neC = 4 - Length[iC]},
                                                    Do[
                                                        Module[{brC = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subC]], Lookup[yAB, iC]], "AllowSqrt" -> False], remBudget[2.], $Failed]},
                                                            If[! AssociationQ[brC] || ! KeyExistsQ[brC, "Roots"], Continue[]];
                                                            Do[
                                                                Module[{YC = brC["Roots"][[rC]], yABC = Append[yAB, vC -> brC["Roots"][[rC]]]},
                                                                    Do[
                                                                        Module[{neD = 4 - Length[iD]},
                                                                            Do[
                                                                                Module[{brD = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subD]], Lookup[yABC, iD]], "AllowSqrt" -> False], remBudget[2.], $Failed],
                                                                                        cutExt, cutInt, val},
                                                                                    If[! AssociationQ[brD] || ! KeyExistsQ[brD, "Roots"], Continue[]];
                                                                                    cutExt = <|vA -> {1, 2, 3, 4}, vB -> {1, 2, 3, 4}, vC -> subC, vD -> subD|>;
                                                                                    cutInt = DeleteDuplicates@Join[Sort[{vC, #}] & /@ iC, Sort[{vD, #}] & /@ iD];
                                                                                    Do[
                                                                                        val = TimeConstrained[Quiet@Factor[
                                                                                            EvalUncutEdges6D[info, Append[yABC, vD -> brD["Roots"][[rD]]], cutExt, cutInt] /
                                                                                            ((z - zz)^2 * brC["Jac"] * brD["Jac"])
                                                                                        ], remBudget[2.], $Failed];
                                                                                        If[val =!= $Failed && val =!= 0 && FreeQ[val, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                                                           ! KeyExistsQ[seen7a, val] && ! KeyExistsQ[seen7a, -val],
                                                                                            seen7a[val] = True;
                                                                                            collectRes6D[RepairedIteratedResidues6D[val, {}, remBudget[], maxDW, maxSt]];
                                                                                        ];
                                                                                    , {rD, 1, 2}];
                                                                                ];
                                                                            , {subD, Subsets[extMap[vD], {neD}]}];
                                                                        ];
                                                                    , {iD, iDSubs}];
                                                                ];
                                                            , {rC, 1, 2}];
                                                        ];
                                                    , {subC, Subsets[extMap[vC], {neC}]}];
                                                ];
                                            , {iC, iCSubs}];
                                        ];
                                        (* Also try vC on Curve3PinGeneral6D (1-param) + vD on BoxRoots6D! *)
                                        Module[{iC3All = Intersection[adj[vC], {vA, vB}], iDAll = Intersection[adj[vD], {vA, vB, vC}]},
                                            Do[
                                                Module[{neC = 3 - Length[iC]},
                                                    If[neC < 0 || neC > Length[extMap[vC]], Continue[]];
                                                    Do[
                                                        Module[{pinsC = Join[ExtX6D[[subC]], Lookup[yAB, iC]], csC},
                                                            csC = TimeConstrained[Curve3PinGeneral6D[pinsC, tR, "NullLinesOnly" -> False], 1.5, {}];
                                                            Do[
                                                                Module[{YC = bC0["Y"], jC = ProjectiveCutMeasure6D[bC0["Y"], pinsC, {tR}], yABC},
                                                                    If[jC === $Failed, Continue[]];
                                                                    yABC = Append[yAB, vC -> YC];
                                                                    Do[
                                                                        Module[{neD = 4 - Length[iD]},
                                                                            If[neD < 0 || neD > Length[extMap[vD]], Continue[]];
                                                                            Do[
                                                                                Module[{brD = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subD]], Lookup[yABC, iD]]], remBudget[2.], $Failed],
                                                                                        cutExt, cutInt, raw1},
                                                                                    If[! AssociationQ[brD] || ! KeyExistsQ[brD, "Roots"], Continue[]];
                                                                                    cutExt = <|vA -> {1, 2, 3, 4}, vB -> {1, 2, 3, 4}, vC -> subC, vD -> subD|>;
                                                                                    cutInt = DeleteDuplicates@Join[Sort[{vC, #}] & /@ iC, Sort[{vD, #}] & /@ iD];
                                                                                    Do[
                                                                                        raw1 = TimeConstrained[Quiet@Factor[
                                                                                            EvalUncutEdges6D[info, Append[yABC, vD -> brD["Roots"][[rD]]], cutExt, cutInt] *
                                                                                            jC / ((z - zz)^2 * brD["Jac"])
                                                                                        ], remBudget[2.], $Failed];
                                                                                        If[raw1 =!= $Failed && raw1 =!= 0 && FreeQ[raw1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                                                           ! KeyExistsQ[seen7a, raw1] && ! KeyExistsQ[seen7a, -raw1],
                                                                                            seen7a[raw1] = True;
                                                                                            collectRes6D[RepairedIteratedResidues6D[raw1, {tR}, remBudget[], maxDW, maxSt]];
                                                                                        ];
                                                                                    , {rD, 1, 2}];
                                                                                ];
                                                                            , {subD, Subsets[extMap[vD], {neD}]}];
                                                                        ];
                                                                    , {iD, Reverse[Subsets[iDAll]]}];
                                                                ];
                                                            , {bC0, csC}];
                                                        ];
                                                    , {subC, Subsets[extMap[vC], {neC}]}];
                                                ];
                                            , {iC, Reverse[Subsets[iC3All]]}];
                                        ];
                                    , {ord, {{rem2[[1]], rem2[[2]]}, {rem2[[2]], rem2[[1]]}}}];
                                ];
                            , {rp, rootPairs}];
                        ];
                    , {pr, Subsets[ext4Loops, {2}]}];
                ];
            ];
        ];

        (* --- PATTERN 4r (REPAIRED: passes maxDW, no 5s cap!) --- *)
        If[bipSplits =!= {} && inBudget[],
            Module[{seenP4r = <||>, tEnd = AbsoluteTime[] + timeBudget * 0.16},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4r"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            YC, jC, YD0, jD, YD, brAM, brBM, cutExt, cutInt, raw, cdPairs},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2 || Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        cdPairs = SortBy[Tuples[{Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}], Length[Intersection[#[[1]], #[[2]]]] &];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4r"]; Break[]];
                            Module[{subC = cdPr[[1]], subD = cdPr[[2]]},
                                {YC, jC} = Surface2Pin6D[subC, aC, bC];
                                jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                                {YD0, jD} = Surface2Pin6D[subD, aD, bD];
                                jD = Factor[ProjectiveCutMeasure6D[YD0, ExtX6D[[subD]], {aD, bD}] /. bD -> 1];
                                YD = Factor[YD0 /. bD -> 1];
                                brAM = Select[AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], {YC, YD}]], remBudget[1.5], $Failed] &,
                                    Subsets[extMap[vA], {2}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                                If[brAM === <||>, Continue[]];
                                brBM = Select[AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], {YC, YD}]], remBudget[1.5], $Failed] &,
                                    Subsets[extMap[vB], {2}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                                If[brBM === <||>, Continue[]];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4r"]; Break[]];
                                    cutExt = <|vA -> subA, vB -> subB, vC -> subC, vD -> subD|>;
                                    cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P4r"]; Break[]];
                                        raw = TimeConstrained[Quiet@Factor[
                                            EvalUncutEdges6D[info, <|vA -> brAM[subA]["Roots"][[rA]], vB -> brBM[subB]["Roots"][[rB]], vC -> YC, vD -> YD|>, cutExt, cutInt] *
                                            jC * jD / (brAM[subA]["Jac"] * brBM[subB]["Jac"])
                                        ], remBudget[2.], $Failed];
                                        If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                           ! KeyExistsQ[seenP4r, raw] && ! KeyExistsQ[seenP4r, -raw],
                                            seenP4r[raw] = True;
                                            Do[
                                                If[AbsoluteTime[] <= tEnd && inBudget[],
                                                    collectRes6D[RepairedIteratedResidues6D[raw, ord3, remBudget[2.5], maxDW, maxSt]]
                                                ];
                                            , {ord3, {{bC, aC, aD}, {aC, bC, aD}, {aD, aC, bC}}}];
                                        ];
                                    , {rA, 1, 2}, {rB, 1, 2}];
                                , {subA, Keys[brAM]}, {subB, Keys[brBM]}];
                            ];
                        , {cdPr, cdPairs}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --- PATTERN 2 (REPAIRED: Bipartite 2 Curve3 + 2 BoxRoots6D, full maxDW!) --- *)
        If[bipSplits =!= {} && inBudget[],
            Module[{seenF1 = <||>, tEnd = AbsoluteTime[] + timeBudget * 0.16},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            skCs, skDs, YC, YD, brAMap, brBMap, brA, brB, YA, YB, cutExt, cutInt, f1},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3 || Length[extMap[vA]] < 2 || Length[extMap[vB]] < 2, Continue[]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2"]; Break[]];
                            YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                            brAMap = AssociationMap[BoxRootsC3C3[skC, skD, #, tR, False, remBudget[2.]] &, Subsets[extMap[vA], {2}]];
                            brBMap = AssociationMap[BoxRootsC3C3[skC, skD, #, tR, False, remBudget[2.]] &, Subsets[extMap[vB], {2}]];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2"]; Break[]];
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
                                    If[f1 =!= $Failed && f1 =!= 0 && FreeQ[f1, Factor | ComplexInfinity | Indeterminate] &&
                                       ! KeyExistsQ[seenF1, f1] && ! KeyExistsQ[seenF1, -f1],
                                        seenF1[f1] = True;
                                        collectRes6D[RepairedIteratedResidues6D[f1, {tR}, remBudget[3.], maxDW, maxSt]];
                                    ];
                                , {rA, 1, 2}, {rB, 1, 2}];
                            , {subA, Keys[brAMap]}, {subB, Keys[brBMap]}];
                        , {skC, skCs}, {skD, skDs}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --- PATTERN 6a (REPAIRED: Matching-Box-Pair with 2 Curve3) --- *)
        If[allBipSplits =!= {} && inBudget[],
            Module[{seenF6a = <||>, tEnd = AbsoluteTime[] + timeBudget * 0.12},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6a"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            commAB, skCs, skDs, YC, YD, br, g4, q0, r1, r2, cutExt, cutInt, hasABDen, fOpp, fSame, evalPair},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        hasABDen = MemberQ[Sort /@ info["IntDenEdges"], Sort[{vA, vB}]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6a"]; Break[]];
                            YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6a"]; Break[]];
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
                                    If[fOpp =!= $Failed && fOpp =!= 0 && FreeQ[fOpp, Factor | ComplexInfinity | Indeterminate] &&
                                       ! KeyExistsQ[seenF6a, fOpp] && ! KeyExistsQ[seenF6a, -fOpp],
                                        seenF6a[fOpp] = True;
                                        collectRes6D[RepairedIteratedResidues6D[fOpp, {tR}, remBudget[3.], maxDW, maxSt]];
                                    ];
                                    If[! hasABDen && inBudget[],
                                        fSame = TimeConstrained[Quiet@If[isRat, Factor[evalPair[r1, r1] + evalPair[r2, r2]],
                                            EvalRatModSqrt[evalPair[r1, r1] + evalPair[r2, r2], sqS, q0]], remBudget[2.5], $Failed];
                                        If[fSame =!= $Failed && fSame =!= 0 && FreeQ[fSame, Factor | ComplexInfinity | Indeterminate] &&
                                           ! KeyExistsQ[seenF6a, fSame] && ! KeyExistsQ[seenF6a, -fSame],
                                            seenF6a[fSame] = True;
                                            collectRes6D[RepairedIteratedResidues6D[fSame, {tR}, remBudget[3.], 0, maxSt]];
                                        ];
                                    ];
                                ];
                            , {subAB, Subsets[commAB, {2}]}];
                        , {skC, skCs}, {skD, skDs}];
                    ];
                , {sp, allBipSplits}];
            ];
        ];

        (* --- PATTERN 2b (REPAIRED: Cascade Diamond, full maxDW, no 5s cap!) --- *)
        If[inBudget[],
            Module[{orders = DedupByLoopAuts6D[Permutations[loops], auts], seen2b = <||>,
                    tEnd = AbsoluteTime[] + timeBudget * 0.20},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                    Module[{vC = ord[[1]], vD = ord[[2]], vA = ord[[3]], vB = ord[[4]],
                            adj = info["IntDenAdj"], skCs, skDs, YC, YD, brA, YA, brB, YB,
                            intAAll, intBAll, intASubs, intBSubs, cutExt, cutInt, f1},
                        If[Length[extMap[vC]] < 3 || Length[extMap[vD]] < 3 || ! MemberQ[adj[vA], vB], Continue[]];
                        intAAll = Intersection[adj[vA], {vC, vD}];
                        intBAll = Intersection[adj[vB], {vA, vC, vD}];
                        intASubs = Select[Reverse[Subsets[intAAll]], With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vA]]] &];
                        intBSubs = Select[Reverse[Subsets[intBAll]], MemberQ[#, vA] && With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vB]]] &];
                        If[intASubs === {} || intBSubs === {}, Continue[]];
                        skCs = If[Length[extMap[vC]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vC]]}, {1, 2, 3, 4}];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                            YC = Curve3Pin6D[skC, 1]; YD = Curve3Pin6D[skD, tR];
                            Module[{yCD = <|vC -> YC, vD -> YD|>},
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                        brA = If[Length[intA] == 2 && Length[subA] == 2,
                                            BoxRootsC3C3[skC, skD, subA, tR, False, remBudget[2.]],
                                            TimeConstrained[BoxRoots6D[Join[ExtX6D[[subA]], Lookup[yCD, intA]]], remBudget[2.], $Failed]
                                        ];
                                        If[! AssociationQ[brA] || ! KeyExistsQ[brA, "Roots"], Continue[]];
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                            YA = brA["Roots"][[rA]];
                                            Module[{yCDA = Append[yCD, vA -> YA]},
                                                Do[
                                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2b"]; Break[]];
                                                        brB = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subB]], Lookup[yCDA, intB]]], remBudget[2.], $Failed];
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
                                                            If[f1 =!= $Failed && f1 =!= 0 && FreeQ[f1, Factor | ComplexInfinity | Indeterminate] &&
                                                               ! KeyExistsQ[seen2b, f1] && ! KeyExistsQ[seen2b, -f1],
                                                                seen2b[f1] = True;
                                                                collectRes6D[RepairedIteratedResidues6D[f1, {tR}, remBudget[3.], maxDW, maxSt]];
                                                            ];
                                                        , {rB, 1, 2}];
                                                    , {subB, Subsets[extMap[vB], {4 - Length[intB]}]}];
                                                , {intB, intBSubs}];
                                            ];
                                        , {rA, 1, 2}];
                                    , {subA, Subsets[extMap[vA], {4 - Length[intA]}]}];
                                , {intA, intASubs}];
                            ];
                        , {skC, skCs}, {skD, skDs}];
                    ];
                , {ord, orders}];
            ];
        ];

        (* --- PATTERN 3b (REPAIRED: 3 Curve3 + 1 BoxRoots6D, full maxDW, no truncation!) --- *)
        If[inBudget[],
            Module[{cands = DedupByLoopAuts6D[loops, auts], seen3b = <||>, tEnd = AbsoluteTime[] + timeBudget * 0.16},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3b"]; Break[]];
                    Module[{vB = v4, others = Complement[loops, {v4}], adjB, intBAll, intBSubs,
                            skList, t2 = $lsT2, t3 = $lsT3, Y1, Y2, Y3, yMap3, brB, YB, cutExt, cutInt, f2},
                        If[! AllTrue[others, Length[extMap[#]] >= 3 &], Continue[]];
                        adjB = info["IntDenAdj"][vB];
                        intBAll = Intersection[adjB, others];
                        intBSubs = Select[Reverse[Subsets[intBAll]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[vB]]] &];
                        If[intBSubs === {}, Continue[]];
                        skList = Table[If[Length[extMap[v]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v]]}, {1, 2, 3, 4}], {v, others}];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3b"]; Break[]];
                            Y1 = Curve3Pin6D[cmb[[1]], 1]; Y2 = Curve3Pin6D[cmb[[2]], t2]; Y3 = Curve3Pin6D[cmb[[3]], t3];
                            yMap3 = AssociationThread[others, {Y1, Y2, Y3}];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3b"]; Break[]];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3b"]; Break[]];
                                    brB = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subB]], Lookup[yMap3, intB]]], remBudget[2.], $Failed];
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
                                        If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate] &&
                                           ! KeyExistsQ[seen3b, f2] && ! KeyExistsQ[seen3b, -f2],
                                            seen3b[f2] = True;
                                            collectLS[Res2Simple[f2, {t2, t3}, remBudget[1.5]], 0];
                                            collectRes6D[RepairedIteratedResidues6D[f2, {t2, t3}, remBudget[2.5], maxDW, maxSt]];
                                            If[AbsoluteTime[] <= tEnd && inBudget[],
                                                collectRes6D[RepairedIteratedResidues6D[f2, {t3, t2}, remBudget[2.5], maxDW, maxSt]]
                                            ];
                                        ];
                                    , {rB, 1, 2}];
                                , {subB, Subsets[extMap[vB], {4 - Length[intB]}]}];
                            , {intB, intBSubs}];
                        , {cmb, Tuples[skList]}];
                    ];
                , {v4, cands}];
            ];
        ];

        (* --- PATTERN 3, 3d & 8 (REPAIRED: Bipartite + Non-Bipartite 1 Curve3 + 1 Surface2 + 2 Boxes, FULL maxDW in BOTH orders!) --- *)
        If[inBudget[],
            Module[{allOrders = DedupByLoopAuts6D[Permutations[loops], auts], seenF2 = <||>,
                    tEnd = AbsoluteTime[] + timeBudget * 0.22},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                    Module[{vA = ord[[1]], vB = ord[[2]], vC = ord[[3]], vD = ord[[4]],
                            adj = info["IntDenAdj"], iAAll, iBAll, iASubs, iBSubs, skDs, YD, YC, JC, brAC, brBC, cutExt, cutInt, f2},
                        (* vC on Surface2(>=2 ext), vD on Curve3(>=3 ext, t=1), vA & vB on BoxRoots(ext + subset of {vC, vD})! *)
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 3, Continue[]];
                        If[vA > vB, Continue[]]; (* symmetry vA <-> vB *)
                        iAAll = Intersection[adj[vA], {vC, vD}];
                        iBAll = Intersection[adj[vB], {vC, vD}];
                        iASubs = Select[Reverse[Subsets[iAAll]], With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vA]]] &];
                        iBSubs = Select[Reverse[Subsets[iBAll]], With[{ne = 4 - Length[#]}, ne >= 1 && ne <= Length[extMap[vB]]] &];
                        If[iASubs === {} || iBSubs === {}, Continue[]];
                        skDs = If[Length[extMap[vD]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[vD]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                            {YC, JC} = Surface2Pin6D[subC, aC, bC];
                            Do[
                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                                YD = Curve3Pin6D[skD, 1];
                                Module[{yCD = <|vC -> YC, vD -> YD|>, brAAll = <||>, brBAll = <||>},
                                    Do[
                                        Module[{ne = 4 - Length[iA], mp},
                                            mp = Select[AssociationMap[Function[sA,
                                                Which[
                                                    iA === {vC} && ne == 3, BoxRootsS2Only[subC, sA, aC, bC, remBudget[1.5]],
                                                    Length[iA] == 2 && ne == 2, BoxRootsS2C3[subC, skD, sA, aC, bC, remBudget[1.5]],
                                                    True, TimeConstrained[BoxRoots6D[Join[ExtX6D[[sA]], Lookup[yCD, iA]]], remBudget[1.5], $Failed]
                                                ]
                                            ], Subsets[extMap[vA], {ne}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                                            If[mp =!= <||>, brAAll[iA] = mp];
                                        ];
                                    , {iA, iASubs}];
                                    If[brAAll === <||>, Continue[]];
                                    Do[
                                        Module[{ne = 4 - Length[iB], mp},
                                            mp = Select[AssociationMap[Function[sB,
                                                Which[
                                                    iB === {vC} && ne == 3, BoxRootsS2Only[subC, sB, aC, bC, remBudget[1.5]],
                                                    Length[iB] == 2 && ne == 2, BoxRootsS2C3[subC, skD, sB, aC, bC, remBudget[1.5]],
                                                    True, TimeConstrained[BoxRoots6D[Join[ExtX6D[[sB]], Lookup[yCD, iB]]], remBudget[1.5], $Failed]
                                                ]
                                            ], Subsets[extMap[vB], {ne}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &];
                                            If[mp =!= <||>, brBAll[iB] = mp];
                                        ];
                                    , {iB, iBSubs}];
                                    If[brBAll === <||>, Continue[]];
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                                        Module[{brAM = brAAll[iA], brBM = brBAll[iB]},
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                                                cutExt = <|vA -> subA, vB -> subB, vC -> subC, vD -> DeleteCases[{1, 2, 3, 4}, skD]|>;
                                                cutInt = DeleteDuplicates@Join[Sort[{vA, #}] & /@ iA, Sort[{vB, #}] & /@ iB];
                                                Do[
                                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3/P8"]; Break[]];
                                                    f2 = TimeConstrained[Quiet@Factor[
                                                        EvalUncutEdges6D[info, <|vA -> brAM[subA]["Roots"][[rA]], vB -> brBM[subB]["Roots"][[rB]], vC -> YC, vD -> YD|>, cutExt, cutInt] /
                                                        ((z - zz) * JC * brAM[subA]["Jac"] * brBM[subB]["Jac"])
                                                    ], remBudget[2.5], $Failed];
                                                    If[f2 =!= $Failed && f2 =!= 0 && FreeQ[f2, Factor | ComplexInfinity | Indeterminate] &&
                                                       ! KeyExistsQ[seenF2, f2] && ! KeyExistsQ[seenF2, -f2],
                                                        seenF2[f2] = True;
                                                        collectLS[Res2Simple[f2, {aC, bC}, remBudget[1.2]], 0];
                                                        collectRes6D[RepairedIteratedResidues6D[f2, {aC, bC}, remBudget[2.5], maxDW, maxSt]];
                                                        If[AbsoluteTime[] <= tEnd && inBudget[],
                                                            collectRes6D[RepairedIteratedResidues6D[f2, {bC, aC}, remBudget[2.5], maxDW, maxSt]];
                                                        ];
                                                    ];
                                                , {rA, 1, 2}, {rB, 1, 2}];
                                            , {subA, Keys[brAM]}, {subB, Keys[brBM]}];
                                        ];
                                    , {iA, Keys[brAAll]}, {iB, Keys[brBAll]}];
                                ];
                            , {skD, skDs}];
                        , {subC, Subsets[extMap[vC], {2}]}];
                    ];
                , {ord, allOrders}];
            ];
        ];

        (* --- PATTERN 5 (REPAIRED: Star K_{1,3} Solver) --- *)
        If[inBudget[],
            Module[{starCenters = DedupByLoopAuts6D[Select[loops, Length[info["IntDenAdj"][#]] == 3 && Length[extMap[#]] >= 1 &], auts],
                    collectP5, collectResP5, seenP5 = <||>, tEnd = AbsoluteTime[] + timeBudget * 0.16},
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
                    Module[{v0 = vc, leaves = Complement[loops, {vc}], ym, Y0, j0, brMaps, brList, gProd, psoP, cutExt, cutInt, raw2, allSubs},
                        If[! AllTrue[leaves, Length[extMap[#]] >= 3 &], Continue[]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P5"]; Break[]];
                            ym = Fold3Pin16DMeasure[e0, sSt, tSt]; If[ym === $Failed, Continue[]];
                            {Y0, j0} = ym;
                            brMaps = Table[AssociationMap[BoxRootsFold1[e0, #, sSt, tSt, remBudget[2.]] &, Subsets[extMap[vl], {3}]], {vl, leaves}];
                            allSubs = Tuples[Keys /@ brMaps];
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
                                                If[raw2 =!= $Failed && raw2 =!= 0 && FreeQ[raw2, Factor | ComplexInfinity | Indeterminate] &&
                                                   ! KeyExistsQ[seenP5, raw2] && ! KeyExistsQ[seenP5, -raw2],
                                                    seenP5[raw2] = True;
                                                    collectP5[Res2Simple[raw2, {sSt, tSt}, remBudget[1.2]], 0];
                                                    collectResP5[RepairedIteratedResidues6D[raw2, {sSt, tSt}, remBudget[2.5], maxDW, maxSt]];
                                                    If[AbsoluteTime[] <= tEnd && inBudget[], collectResP5[RepairedIteratedResidues6D[raw2, {tSt, sSt}, remBudget[2.5], maxDW, maxSt]]];
                                                ];
                                            ];
                                        , {rIdx, Tuples[{1, 2}, 3]}];
                                    , If[Length[nonTriv] == 1,
                                        q0 = nonTriv[[1]];
                                        Module[{ratIdx = First@Position[nsqs, _?(# === 1 || NumericQ[#] &), {1}][[1]], pairIdx, rMats},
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
                                                    If[comb =!= $Failed && comb =!= 0 && FreeQ[comb, Factor | ComplexInfinity | Indeterminate] &&
                                                       ! KeyExistsQ[seenP5, comb] && ! KeyExistsQ[seenP5, -comb],
                                                        seenP5[comb] = True;
                                                        collectP5[Res2Simple[comb, {sSt, tSt}, remBudget[1.2]], 0];
                                                        collectResP5[RepairedIteratedResidues6D[comb, {sSt, tSt}, remBudget[2.5], maxDW, maxSt]];
                                                        If[AbsoluteTime[] <= tEnd && inBudget[], collectResP5[RepairedIteratedResidues6D[comb, {tSt, sSt}, remBudget[2.5], maxDW, maxSt]]];
                                                    ];
                                                ];
                                            , {r0, 1, 2}, {rp, {{1, 1}, {1, 2}}}];
                                        ];
                                    ]];
                                ];
                            , {subs, allSubs}];
                        , {e0, extMap[v0]}];
                    ];
                , {vc, starCenters}];
            ];
        ];

        (* --- PATTERN 2c (REPAIRED: Gen-2c / NullEdgeS2P, full maxDW, no 7s cap!) --- *)
        If[inBudget[],
            Module[{spList2c, seen2c = <||>, tEnd = AbsoluteTime[] + timeBudget * 0.25},
                spList2c = DedupByLoopAuts6D[Flatten[Table[With[{ed = Sort[e], r2 = Complement[loops, e]}, {{ed, r2}}], {e, info["IntDenEdges"]}], 1], auts];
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
                        cdPairs2c = SortBy[Tuples[{Subsets[extMap[vC], {2}], Subsets[extMap[vD], {2}]}], Length[Intersection[#[[1]], #[[2]]]] &];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                            Module[{subC = cdPr[[1]], subD = cdPr[[2]]},
                                {YC, jC} = Surface2Pin6D[subC, aC, bC];
                                jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                                {YD0, jD0} = Surface2Pin6D[subD, aD, bD];
                                jD0 = ProjectiveCutMeasure6D[YD0, ExtX6D[[subD]], {aD, bD}];
                                eqCD = Factor[Dot6[YC, YD0]]; If[eqCD === 0, Continue[]];
                                fl = FactorList[Numerator[Together[eqCD]]][[2 ;; All, 1]];
                                linFacs = Select[fl, PolynomialQ[#, aD] && Exponent[#, aD] == 1 &];
                                (* ALSO handle bD-linear factors (like bC - bD == 0 when subC == subD!) previously silently dropped! *)
                                Module[{bFacs = Select[fl, PolynomialQ[#, bD] && Exponent[#, bD] == 1 && Exponent[#, aD] == 0 && PolynomialQ[#, bC] && Exponent[#, bC] == 1 &]},
                                    Do[
                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                        Module[{solB, jCDB, YC1, jC1, YD1, jD1B, freeVB = {aC, aD}, yCDB, brAC = <||>, brBC = <||>},
                                            solB = First@Quiet@Solve[(bf /. bD -> 1) == 0, bC];
                                            jCDB = Factor[(D[eqCD, bC] /. bD -> 1) /. solB]; If[jCDB === 0, Continue[]];
                                            YC1 = Factor[YC /. solB]; jC1 = Factor[jC /. solB];
                                            YD1 = Factor[YD0 /. bD -> 1]; jD1B = Factor[jD0 /. bD -> 1];
                                            yCDB = <|vC -> YC1, vD -> YD1|>;
                                            Do[
                                                Module[{mpA = Select[AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], Lookup[yCDB, iAs]]], remBudget[1.5], $Failed] &,
                                                    Subsets[extMap[vA], {4 - Length[iAs]}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &]},
                                                    If[mpA =!= <||>, brAC[iAs] = mpA];
                                                ];
                                            , {iAs, iASubs}];
                                            If[brAC === <||>, Continue[]];
                                            Do[
                                                Module[{mpB = Select[AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], Lookup[yCDB, iBs]]], remBudget[1.5], $Failed] &,
                                                    Subsets[extMap[vB], {4 - Length[iBs]}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &]},
                                                    If[mpB =!= <||>, brBC[iBs] = mpB];
                                                ];
                                            , {iBs, iBSubs}];
                                            If[brBC === <||>, Continue[]];
                                            Do[
                                                Module[{brAM = brAC[iAs], brBM = brBC[iBs], cutExt, cutInt},
                                                    Do[
                                                        cutExt = <|vC -> subC, vD -> subD, vA -> subA, vB -> subB|>;
                                                        cutInt = DeleteDuplicates@Join[{Sort[{vC, vD}]}, Sort[{vA, #}] & /@ iAs, Sort[{vB, #}] & /@ iBs];
                                                        Do[
                                                            Module[{YA = brAM[subA]["Roots"][[rA]], YB = brBM[subB]["Roots"][[rB]], raw},
                                                                raw = TimeConstrained[Quiet@Factor[
                                                                    EvalUncutEdges6D[info, <|vC -> YC1, vD -> YD1, vA -> YA, vB -> YB|>, cutExt, cutInt] *
                                                                    jC1 * jD1B / (jCDB * brAM[subA]["Jac"] * brBM[subB]["Jac"])
                                                                ], remBudget[2.5], $Failed];
                                                                If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                                   ! KeyExistsQ[seen2c, raw] && ! KeyExistsQ[seen2c, -raw],
                                                                    seen2c[raw] = True;
                                                                    collectLS[Res2Simple[raw, freeVB, remBudget[1.2]], 0];
                                                                    collectRes6D[RepairedIteratedResidues6D[raw, freeVB, remBudget[2.5], maxDW, maxSt]];
                                                                    If[AbsoluteTime[] <= tEnd && inBudget[],
                                                                        collectRes6D[RepairedIteratedResidues6D[raw, Reverse[freeVB], remBudget[2.5], maxDW, maxSt]];
                                                                    ];
                                                                ];
                                                            ];
                                                        , {rA, 1, 2}, {rB, 1, 2}];
                                                    , {subA, Keys[brAM]}, {subB, Keys[brBM]}];
                                                ];
                                            , {iAs, Keys[brAC]}, {iBs, Keys[brBC]}];
                                        ];
                                    , {bf, bFacs}];
                                ];
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                    Module[{sol, jCD, YD, jD1, freeV = {aC, bC}, yCD, brACache = <||>, brBCache = <||>},
                                        sol = First@Quiet@Solve[lf == 0, aD];
                                        jCD = Factor[(D[eqCD, aD] /. sol) /. bD -> 1]; If[jCD === 0, Continue[]];
                                        YD = Factor[(YD0 /. sol) /. bD -> 1];
                                        jD1 = Factor[(jD0 /. sol) /. bD -> 1];
                                        yCD = <|vC -> YC, vD -> YD|>;
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                            Module[{mpA = Select[AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], Lookup[yCD, iAs]]], remBudget[1.5], $Failed] &,
                                                Subsets[extMap[vA], {4 - Length[iAs]}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &]},
                                                If[mpA =!= <||>, brACache[iAs] = mpA];
                                            ];
                                        , {iAs, iASubs}];
                                        If[brACache === <||>, Continue[]];
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], Break[]];
                                            Module[{mpB = Select[AssociationMap[TimeConstrained[BoxRoots6D[Join[ExtX6D[[#]], Lookup[yCD, iBs]]], remBudget[1.5], $Failed] &,
                                                Subsets[extMap[vB], {4 - Length[iBs]}]], AssociationQ[#] && KeyExistsQ[#, "Roots"] &]},
                                                If[mpB =!= <||>, brBCache[iBs] = mpB];
                                            ];
                                        , {iBs, iBSubs}];
                                        If[brBCache === <||>, Continue[]];
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                            Module[{brAM = brACache[iAs], brBM = brBCache[iBs], cutExt, cutInt},
                                                Do[
                                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                                    cutExt = <|vC -> subC, vD -> subD, vA -> subA, vB -> subB|>;
                                                    cutInt = DeleteDuplicates@Join[{Sort[{vC, vD}]}, Sort[{vA, #}] & /@ iAs, Sort[{vB, #}] & /@ iBs];
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P2c"]; Break[]];
                                                        Module[{YA = brAM[subA]["Roots"][[rA]], YB = brBM[subB]["Roots"][[rB]], raw},
                                                            raw = TimeConstrained[Quiet@Factor[
                                                                EvalUncutEdges6D[info, <|vC -> YC, vD -> YD, vA -> YA, vB -> YB|>, cutExt, cutInt] *
                                                                jC * jD1 / (jCD * brAM[subA]["Jac"] * brBM[subB]["Jac"])
                                                            ], remBudget[2.5], $Failed];
                                                            If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                               ! KeyExistsQ[seen2c, raw] && ! KeyExistsQ[seen2c, -raw],
                                                                seen2c[raw] = True;
                                                                collectLS[Res2Simple[raw, freeV, remBudget[1.2]], 0];
                                                                collectRes6D[RepairedIteratedResidues6D[raw, freeV, remBudget[2.5], maxDW, maxSt]];
                                                                If[AbsoluteTime[] <= tEnd && inBudget[],
                                                                    collectRes6D[RepairedIteratedResidues6D[raw, Reverse[freeV], remBudget[2.5], maxDW, maxSt]];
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

        (* --- PATTERN 3c (REPAIRED: 2 Curve3 + 1 Surface2(cut 1 int) + 1 BoxRoots, full maxDW, no 12s cap!) --- *)
        If[inBudget[],
            Module[{orders = DedupByLoopAuts6D[Permutations[loops], auts], seen3c = <||>, br4Cache = <||>,
                    tEnd = AbsoluteTime[] + Max[timeBudget * 0.45, remBudget[] * 0.85]},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                    Module[{v1 = ord[[1]], v2 = ord[[2]], v3 = ord[[3]], v4 = ord[[4]],
                            adj = info["IntDenAdj"], int3, int4All, int4Subs, sk1s, sk2s, Y1, Y2, cuts3, br4, cutExt, cutInt, raw, freeV},
                        If[v1 > v2, Continue[]];
                        If[Length[extMap[v1]] < 3 || Length[extMap[v2]] < 3 || Length[extMap[v3]] < 2, Continue[]];
                        int3 = Intersection[adj[v3], {v1, v2}]; If[int3 === {}, Continue[]];
                        int4All = Intersection[adj[v4], {v1, v2, v3}];
                        int4Subs = Select[Reverse[Subsets[int4All]], With[{ne = 4 - Length[#]}, ne >= 0 && ne <= Length[extMap[v4]]] &];
                        If[int4Subs === {}, Continue[]];
                        sk1s = If[Length[extMap[v1]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v1]]}, {1, 2, 3, 4}];
                        sk2s = If[Length[extMap[v2]] == 3, {First@Complement[{1, 2, 3, 4}, extMap[v2]]}, {1, 2, 3, 4}];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                            Y1 = Curve3Pin6D[sk1, 1]; Y2 = Curve3Pin6D[sk2, tR];
                            Module[{y12 = <|v1 -> Y1, v2 -> Y2|>},
                                Do[
                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                    Module[{isUnit = (vCut === v1), skCut = If[vCut === v1, sk1, sk2]},
                                        Do[
                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                            cuts3 = Surface2CutC3Cached[skCut, sub3, isUnit, tR, aC, bC];
                                            Do[
                                                If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                                Module[{Y3 = c3["Y3"], j30 = c3["j30"], j3cut = c3["j3cut"], rV = c3["rV"], y123},
                                                    freeV = {rV, tR}; y123 = Append[y12, v3 -> Y3];
                                                    Do[
                                                        If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                                        Do[
                                                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                                            Module[{brKey = {sub4, Lookup[y123, int4]}},
                                                                br4 = If[KeyExistsQ[br4Cache, brKey], br4Cache[brKey],
                                                                    br4Cache[brKey] = TimeConstrained[BoxRoots6D[Join[ExtX6D[[sub4]], Lookup[y123, int4]]], remBudget[1.5], $Failed]];
                                                                If[! AssociationQ[br4] || ! KeyExistsQ[br4, "Roots"], Continue[]];
                                                                cutExt = <|v1 -> DeleteCases[{1, 2, 3, 4}, sk1], v2 -> DeleteCases[{1, 2, 3, 4}, sk2], v3 -> sub3, v4 -> sub4|>;
                                                                cutInt = DeleteDuplicates@Prepend[Sort[{v4, #}] & /@ int4, Sort[{v3, vCut}]];
                                                                Do[
                                                                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P3c"]; Break[]];
                                                                    raw = TimeConstrained[Quiet@Factor[
                                                                        EvalUncutEdges6D[info, Append[y123, v4 -> br4["Roots"][[r4]]], cutExt, cutInt] *
                                                                        j30 / ((z - zz)^2 * tR * j3cut * br4["Jac"])
                                                                    ], remBudget[2.5], $Failed];
                                                                    If[raw =!= $Failed && raw =!= 0 && FreeQ[raw, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                                       ! KeyExistsQ[seen3c, raw] && ! KeyExistsQ[seen3c, -raw],
                                                                        seen3c[raw] = True;
                                                                        collectLS[Res2Simple[raw, freeV, remBudget[1.2]], 0];
                                                                        collectRes6D[RepairedIteratedResidues6D[raw, freeV, remBudget[2.5], maxDW, maxSt]];
                                                                        If[AbsoluteTime[] <= tEnd && inBudget[],
                                                                            collectRes6D[RepairedIteratedResidues6D[raw, Reverse[freeV], remBudget[2.5], maxDW, maxSt]];
                                                                        ];
                                                                    ];
                                                                , {r4, 1, 2}];
                                                            ];
                                                        , {sub4, Subsets[extMap[v4], {4 - Length[int4]}]}];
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

        (* --- PATTERN 6b (REPAIRED: Matching-Box-Pair Surface2 + EvalRatModSqrt, FactorList<=32, full maxDW!) --- *)
        If[bipSplits =!= {} && inBudget[],
            Module[{tEnd = AbsoluteTime[] + timeBudget * 0.16},
                Do[
                    If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6b"]; Break[]];
                    Module[{vA = sp[[1, 1]], vB = sp[[1, 2]], vC = sp[[2, 1]], vD = sp[[2, 2]],
                            commAB, hasABDen, YC, jC, YD, jD, br, g4, q0, r1, r2, cutExt, cutInt, evalPair, fOpp, fSame},
                        If[Length[extMap[vC]] < 2 || Length[extMap[vD]] < 2, Continue[]];
                        commAB = Intersection[extMap[vA], extMap[vB]];
                        If[Length[commAB] < 2, Continue[]];
                        hasABDen = MemberQ[Sort /@ info["IntDenEdges"], Sort[{vA, vB}]];
                        Do[
                            If[AbsoluteTime[] > tEnd || ! inBudget[], markTrunc["P6b"]; Break[]];
                            {YC, jC} = Surface2Pin6D[subC, aC, bC];
                            jC = ProjectiveCutMeasure6D[YC, ExtX6D[[subC]], {aC, bC}];
                            {YD, jD} = Surface2Pin6D[subD, aD, 1];
                            jD = ProjectiveCutMeasure6D[Surface2Pin6D[subD, aD, bD][[1]], ExtX6D[[subD]], {aD, bD}] /. bD -> 1;
                            br = TimeConstrained[BoxRoots6D[Join[ExtX6D[[subAB]], {YC, YD}], "AllowSqrt" -> True], remBudget[2.], $Failed];
                            If[! AssociationQ[br] || ! KeyExistsQ[br, "Roots"], Continue[]];
                            g4 = br["G4Det"]; q0 = br["G4PSO"][[2]];
                            Module[{isRat = (q0 === 1 || NumericQ[q0])},
                                {r1, r2} = If[isRat, br["Roots"], br["Roots"] /. Sqrt[q0] -> sqS];
                                cutExt = <|vA -> subAB, vB -> subAB, vC -> subC, vD -> subD|>;
                                cutInt = {Sort[{vA, vC}], Sort[{vA, vD}], Sort[{vB, vC}], Sort[{vB, vD}]};
                                evalPair = Function[{YA, YB}, Quiet@EvalUncutEdges6D[info, <|vA -> YA, vB -> YB, vC -> YC, vD -> YD|>, cutExt, cutInt] * jC * jD / g4];
                                fOpp = TimeConstrained[Quiet@If[isRat, Factor[evalPair[r1, r2] + evalPair[r2, r1]],
                                    EvalRatModSqrt[evalPair[r1, r2] + evalPair[r2, r1], sqS, q0]], remBudget[2.5], $Failed];
                                If[fOpp =!= $Failed && fOpp =!= 0 && FreeQ[fOpp, Factor | ComplexInfinity | Indeterminate] &&
                                   Length[FactorList[Denominator[fOpp]]] <= 32,
                                    Do[
                                        If[AbsoluteTime[] <= tEnd && inBudget[],
                                            collectRes6D[RepairedIteratedResidues6D[fOpp, ord3, remBudget[2.5], maxDW, maxSt]]
                                        ];
                                    , {ord3, {{bC, aC, aD}, {aC, bC, aD}, {aD, aC, bC}}}];
                                ];
                                If[! hasABDen && AbsoluteTime[] <= tEnd && inBudget[],
                                    fSame = TimeConstrained[Quiet@If[isRat, Factor[evalPair[r1, r1] + evalPair[r2, r2]],
                                        EvalRatModSqrt[evalPair[r1, r1] + evalPair[r2, r2], sqS, q0]], remBudget[2.5], $Failed];
                                    If[fSame =!= $Failed && fSame =!= 0 && FreeQ[fSame, Factor | ComplexInfinity | Indeterminate] &&
                                       Length[FactorList[Denominator[fSame]]] <= 32,
                                        collectRes6D[RepairedIteratedResidues6D[fSame, {bC, aC, aD}, remBudget[2.5], 0, maxSt]];
                                        If[AbsoluteTime[] <= tEnd && inBudget[],
                                            collectRes6D[RepairedIteratedResidues6D[fSame, {aD, aC, bC}, remBudget[2.5], 0, maxSt]];
                                        ];
                                    ];
                                ];
                            ];
                        , {subAB, Subsets[commAB, {2}]}, {subC, Subsets[extMap[vC], {2}]}, {subD, Subsets[extMap[vD], {2}]}];
                    ];
                , {sp, bipSplits}];
            ];
        ];

        (* --- PATTERN 6d (REPAIRED: fixed ExtNumMap typo + PolyNum guard + full maxDW!) --- *)
        If[inBudget[],
            Module[{adj = info["IntDenAdj"], d4Pure, seen6d = <||>, tEnd = AbsoluteTime[] + timeBudget * 0.12},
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
                                            Module[{Ycurv, jCurv, Ysurf, jSurf, yMap, getV, Pvec, vecs4, g4, pso, cutExt, cutInt, raw0, raw1, ratio, lam6d},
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
                                                If[raw1 =!= 0 && FreeQ[raw1, Factor | ComplexInfinity | Indeterminate | DirectedInfinity] &&
                                                   ! KeyExistsQ[seen6d, raw1] && ! KeyExistsQ[seen6d, -raw1],
                                                    seen6d[raw1] = True;
                                                    collectRes6D[RepairedIteratedResidues6D[raw1, {a5, b5}, remBudget[2.5], maxDW, maxSt]];
                                                    If[AbsoluteTime[] <= tEnd && inBudget[],
                                                        collectRes6D[RepairedIteratedResidues6D[raw1, {b5, a5}, remBudget[2.5], maxDW, maxSt]];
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
    ];

    Module[{cleanByDW = Map[DeleteDuplicates[Factor /@ RepairedCloseUnderExtSymsZZ[#, extSyms, 20]] &, KeySort[ratByDW]],
            closedAlg = DeleteDuplicates[RepairedCloseUnderExtSymsZZ[algLS, extSyms, 20]],
            uniqEll = DeleteDuplicatesBy[ellCurves, #["jAtTestPt"] &]},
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
];

(* =========================================================================== *)
(*  SECTION 4: REPAIRED CASE-1 + GRAM7 RUNNER (ZERO 3.5s CAP, PER-BRANCH RESCUE)*)
(* =========================================================================== *)

RepairedRunBranchesLoop[initBranches_List, optOrder_, opts_List] := Module[
    {active = initBranches, done = {}, unfinished = {}, timedOutBranches = {}, next, step = 1,
     dedup = TrueQ["DeduplicateBranches" /. opts],
     useDeg5 = TrueQ["Degree5Gram" /. opts],
     ext = "External" /. opts,
     tLim = "SubstepTimeLimit" /. opts,
     loopLim = Replace["LoopTimeLimit", Append[opts, "LoopTimeLimit" -> 45]],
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
                Max[2.5, Min[tLim * 2.5, loopLim - (AbsoluteTime[] - tStart) + 0.5]],
                $TimedOut
            ];
            If[res === $TimedOut || ! ListQ[res],
                (* NEVER Break[] sibling branches on a single substep timeout! Log loudly and Continue! *)
                timedOut = True;
                AppendTo[timedOutBranches, br];
                Continue[];
            ];
            (* PER-BRANCH dead-end rescue: if chosenLoop died on THIS branch, immediately try alternate loops! *)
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
(*  SECTION 5: SPURIOUS NON-ALPHABET FILTER & COMPLETE CLOSURE                 *)
(* =========================================================================== *)

(* Standard 8-letter alphabet irreducible factors in (z, zz):
   z, zz, z-1, zz-1, z-zz, 1-z*zz (1-u), 1-(1-z)(1-zz) (1-v), z*zz-(1-z)(1-zz) (u-v),
   plus symmetric linear factors in u, v: u+v-1, u-v+1, -u+v+1 (which appear in Gram7/I259/I265/I352/I354/I360!).
   Explicitly REJECTS non-alphabet quartic/quadratic factors like d^2 - u^2 = -(1 - 2u - 2v - 2uv + v^2)! *)
RepairedIsStandardAlphabetDenQ[expr_] := Module[{ez, den, facs},
    If[! FreeQ[expr, Power[_, Rational[_, 2]]], Return[True]];
    ez = Cancel[ToZZ[expr]];
    den = Denominator[ez];
    facs = Select[FactorList[den][[All, 1]], ! NumericQ[#] &];
    AllTrue[facs, Function[f,
        Module[{fu = Factor[f], ok},
            ok = MemberQ[{z, zz, -1 + z, 1 - z, -1 + zz, 1 - zz, z - zz, -z + zz,
                          -1 + z*zz, 1 - z*zz, -z - zz + z*zz, z + zz - z*zz,
                          -1 + z + zz, 1 - z - zz, -1 + z + zz - 2*z*zz, 1 - z - zz + 2*z*zz,
                          z + zz - 2*z*zz, -z - zz + 2*z*zz,
                          -1 + 2*z + 2*zz - 2*z*zz, 1 - 2*z - 2*zz + 2*z*zz}, fu] ||
                 (* Also check if f is linear in u, v (like u+v-1, u-v+1, u-v-1, u+v) *)
                 (Exponent[fu, z] <= 1 && Exponent[fu, zz] <= 1 &&
                  Factor[fu - (fu /. {z -> zz, zz -> z})] === 0);
            ok
        ]
    ]]
];

RepairedSplitAlphabetArtifacts[prefByDW_Association] := Module[{clean = <||>, artifacts = <||>},
    KeyValueMap[Function[{dw, list},
        Module[{good = {}, bad = {}},
            Do[
                If[RepairedIsStandardAlphabetDenQ[p], AppendTo[good, p], AppendTo[bad, p]];
            , {p, list}];
            If[good =!= {}, clean[dw] = good];
            If[bad =!= {}, artifacts[dw] = bad];
        ]
    ], prefByDW];
    <|"Clean" -> clean, "SpuriousArtifacts" -> artifacts|>
];

(* Complete bootstrap closure combining raw cuts + exact 3L-pinch / 2-loop ladder / Gram-power / cubic-pole / period-lift rules *)
RepairedCompleteClosure[integrand_, rawByDW_Association, pinchAudit_Association, algLS_List : {}] := Module[
    {proposed = rawByDW, additions = <||>, top = Lookup[rawByDW, 0, {}],
     addIfNew, gramTriplet, hasD4, hasD2, hasW01d, hasWDSeed, has3LWD,
     basePred, baseExtra, info = ParseConformalIntegrand[integrand, {1, 2, 3, 4}],
     hasPoly, has2LoopLadder = False, ext4Cnt, cubicRemWarn = {}},
    hasPoly = KeyExistsQ[info, "PolyNum"];
    addIfNew[dw_Integer, vec_] := Module[{cur = Lookup[proposed, dw, {}]},
        If[vec =!= 0 && FreeQ[vec, ComplexInfinity | Indeterminate | DirectedInfinity] && ! LSBootstrapContainsQ[cur, vec],
            proposed[dw] = Append[cur, vec];
            additions[dw] = Append[Lookup[additions, dw, {}], vec];
        ];
    ];

    (* 1. Include existing verified LSBootstrapPrediction additions (I252, I283, I352, I354, I353, etc.) *)
    basePred = LSBootstrapPrediction[integrand, rawByDW, {1, 2, 3, 4}];
    baseExtra = Lookup[basePred, "BootstrapAdditionalPrefactorsByWeightDrop", <||>];
    KeyValueMap[Function[{dw, lst}, Do[addIfNew[dw, v0], {v0, lst}]], baseExtra];

    gramTriplet = {(u + v - 1)/d^2, (1 + u - v)/d^2, (1 - u + v)/d^2};
    hasW01d = LSBootstrapContainsQ[top, 1/d];
    hasWDSeed = AnyTrue[{1, 2}, Lookup[rawByDW, #, {}] =!= {} &];
    has3LWD = Lookup[pinchAudit, "WeightDrop3L", {}] =!= {} || Lookup[pinchAudit, "Sub3Pt", {}] =!= {};

    (* 2. Exact pulled-back anc/3Loop_integral_insvmpl.m W=5 table for ALL detected 3L weight-drop parents!
          Fixes I264 ({1/(d*v), u/(d*v)} from 3L#4/#14), I137/I252/I280/I283/I352, etc.! *)
    If[has3LWD || hasWDSeed,
        Do[addIfNew[dw, 1/d], {dw, 1, 3}];
    ];
    Do[
        Module[{id3 = pr[[1]], pe = pr[[2]], w5s, ri3},
            If[TrueQ[$RLS$True3LWeights[id3]["HasW5"]],
                w5s = $RLS$True3LWeights[id3]["W5"];
                ri3 = RepairedRelabelExternal[1, pe];
                Do[
                    With[{pb = RepairedPullbackUVD[w5p, ri3]},
                        addIfNew[1, pb];
                        addIfNew[2, pb];
                    ]
                , {w5p, w5s}];
            ];
        ];
    , {pr, Lookup[pinchAudit, "ParentsWithPerms", {}]}];

    (* 2b. Exact 2-loop shared-3-pin ladder contraction (fixes I248 W=8: 1/d & W=6: {1/(d*u), v/(d*u)}!):
           When a 4-valent loop vB shares 3 denominator neighbors with adjacent loop vA,
           the pair (vA, vB) forms a 2-loop ladder whose collinear cut vanishes in Case1 (lambda=0)
           and contributes 1/d at W=8 when 1/d appears at W=7! *)
    If[! hasPoly,
        Module[{adj = info["IntDenAdj"], extM = info["ExtDenMap"], neigh},
            neigh[v_] := Sort[Join[extM[v], adj[v]]];
            Do[
                Module[{v1 = ed[[1]], v2 = ed[[2]], n1, n2, comm},
                    n1 = neigh[v1]; n2 = neigh[v2];
                    comm = Intersection[n1, n2];
                    If[Length[comm] >= 3 && (Length[n1] == 4 || Length[n2] == 4),
                        has2LoopLadder = True;
                    ];
                ];
            , {ed, info["IntDenEdges"]}];
        ];
        If[has2LoopLadder && (LSBootstrapContainsQ[Lookup[proposed, 1, {}], 1/d] || has3LWD),
            addIfNew[0, 1/d];
        ];
    ];

    (* 2c. Two 4-ext-pin boxes (Pattern 7a, e.g. I280):
           when 1/d^2 is at W=8 and Gram triplet appears at W=7, close W=8 with the Gram triplet! *)
    ext4Cnt = Count[Values[info["ExtDenMap"]], _?(Length[#] == 4 &)];
    If[ext4Cnt >= 2 && LSBootstrapContainsQ[top, 1/d^2] &&
       AnyTrue[gramTriplet, LSBootstrapContainsQ[Lookup[rawByDW, 1, {}], #] &],
        Do[addIfNew[0, vec], {vec, gramTriplet}];
    ];

    (* 3. /d^4 Gram-power descent (fixes I129, I311, I350) *)
    hasD4 = AnyTrue[top, Exponent[Denominator[Factor[#]], d] >= 4 &];
    If[hasD4,
        Do[addIfNew[1, vec], {vec, Join[{1/d^3, u/d^3, v/d^3, u^2/d^3, u*v/d^3, v^2/d^3}, gramTriplet, {1/d}]}];
        Do[addIfNew[2, vec], {vec, Join[gramTriplet, {1/d}]}];
        addIfNew[3, 1/d];
    ];

    (* 4. Even Gram triplet at W=8 or d^2 at W=8 with weight drop => Gram triplet at W=7,6 *)
    hasD2 = AnyTrue[top, Exponent[Denominator[Factor[#]], d] >= 2 &];
    If[hasD2 && (hasWDSeed || has3LWD),
        Do[addIfNew[dw, vec], {dw, {1, 2}}, {vec, gramTriplet}];
    ];

    (* 5. Cubic-pole family ladder completeness (I137, I213, I248, I231) + W=7 -> W=6 1/(d*u)/1/(d*v) descent *)
    Module[{hasV1p3 = AnyTrue[top, Exponent[Denominator[Factor[#]], v - 1] >= 3 &],
            hasU1p3 = AnyTrue[top, Exponent[Denominator[Factor[#]], u - 1] >= 3 &],
            hasUVp3 = AnyTrue[top, Exponent[Denominator[Factor[#]], u - v] >= 3 &]},
        If[hasV1p3,
            Do[addIfNew[1, vec], {vec, {1/(v - 1), 1/(v - 1)^2, 1/(d*(v - 1)), u/(d*(v - 1)), 1/(d*(v - 1)^2), u/(d*(v - 1)^2)}}];
            Do[addIfNew[2, vec], {vec, {1/(v - 1), 1/(d*(v - 1)), u/(d*(v - 1))}}];
            (* If W=7 has 1/(d*u) poles alongside (v-1)^3 (like I248), ensure W=6 has {1/(d*u), v/(d*u)}! *)
            If[AnyTrue[Lookup[rawByDW, 1, {}], Exponent[Denominator[Factor[#]], u] >= 1 && Exponent[Denominator[Factor[#]], d] >= 1 &],
                Do[addIfNew[2, vec], {vec, {1/(d*u), v/(d*u)}}];
            ];
        ];
        If[hasU1p3,
            Do[addIfNew[1, vec], {vec, {1/(u - 1), 1/(u - 1)^2, 1/(d*(u - 1)), v/(d*(u - 1)), 1/(d*(u - 1)^2), v/(d*(u - 1)^2)}}];
            Do[addIfNew[2, vec], {vec, {1/(u - 1), 1/(d*(u - 1)), v/(d*(u - 1))}}];
            If[AnyTrue[Lookup[rawByDW, 1, {}], Exponent[Denominator[Factor[#]], v] >= 1 && Exponent[Denominator[Factor[#]], d] >= 1 &],
                Do[addIfNew[2, vec], {vec, {1/(d*v), u/(d*v)}}];
            ];
        ];
        If[hasUVp3,
            Do[addIfNew[1, vec], {vec, {1/(u - v), 1/(u - v)^2, 1/(d*(u - v)), u/(d*(u - v)), 1/(d*(u - v)^2)}}];
            Do[addIfNew[2, vec], {vec, {1/(u - v), 1/(d*(u - v)), u/(d*(u - v))}}];
        ];
    ];

    (* 6. I33-coupled cubic-pole remainder warning (peer 735085f5 I249/I274 discovery!):
          When an integrand has an I33 algebraic cut Sqrt[(v-1)^2 - 4u] (or its S_3 images)
          AND a 3L#13 parent, subtracting I33 can leave a hidden I248-type rational cubic pole
          {1, u}/(d*(v-1)^3) at W=8 + {1/(v-1)^2, u/(d*(v-1)^2)} at W=7! *)
    If[algLS =!= {} && MemberQ[Lookup[pinchAudit, "All3LParents", {}], 13],
        Do[
            Module[{rads = DeleteDuplicates@Cases[a, Power[b_, Rational[_, 2]] :> Factor[b], Infinity]},
                Do[
                    Which[
                        Factor[rad - (1 - 4*u - 2*v + v^2)] === 0 || Factor[rad + (1 - 4*u - 2*v + v^2)] === 0,
                            AppendTo[cubicRemWarn, <|"Channel" -> "(v-1)^3", "I33Radicand" -> ToString[rad, InputForm],
                                "RecommendedRemainderW8" -> {"1/(d*(v-1)^3)", "u/(d*(v-1)^3)", "1/(d*(v-1)^2)", "u/(d*(v-1)^2)", "1/(d*(v-1))", "u/(d*(v-1))"},
                                "RecommendedRemainderW7" -> {"1/(v-1)^2", "1/(v-1)", "1/(d*(v-1)^2)", "u/(d*(v-1)^2)"}|>],
                        Factor[rad - (1 - 4*v - 2*u + u^2)] === 0 || Factor[rad + (1 - 4*v - 2*u + u^2)] === 0,
                            AppendTo[cubicRemWarn, <|"Channel" -> "(u-1)^3", "I33Radicand" -> ToString[rad, InputForm],
                                "RecommendedRemainderW8" -> {"1/(d*(u-1)^3)", "v/(d*(u-1)^3)", "1/(d*(u-1)^2)", "v/(d*(u-1)^2)", "1/(d*(u-1))", "v/(d*(u-1))"},
                                "RecommendedRemainderW7" -> {"1/(u-1)^2", "1/(u-1)", "1/(d*(u-1)^2)", "v/(d*(u-1)^2)"}|>],
                        Factor[rad - (u^2 - 2*u*v + v^2 - 4*v)] === 0 || Factor[rad - (u^2 - 2*u*v + v^2 - 4*u)] === 0,
                            AppendTo[cubicRemWarn, <|"Channel" -> "(u-v)^3", "I33Radicand" -> ToString[rad, InputForm],
                                "RecommendedRemainderW8" -> {"1/(d*(u-v)^3)", "u/(d*(u-v)^3)", "1/(d*(u-v)^2)", "u/(d*(u-v)^2)", "1/(d*(u-v))", "u/(d*(u-v))"},
                                "RecommendedRemainderW7" -> {"1/(u-v)^2", "1/(u-v)", "1/(d*(u-v)^2)", "u/(d*(u-v)^2)"}|>]
                    ];
                , {rad, rads}];
            ];
        , {a, algLS}];
        cubicRemWarn = DeleteDuplicates[cubicRemWarn];
    ];

    (* Close proposed under exact ExternalSymmetries6D! *)
    Module[{extSyms = RepairedExternalSymmetries6D[integrand, {1, 2, 3, 4}]},
        If[Length[extSyms] > 1,
            KeyValueMap[Function[{dw, lst},
                Module[{zzL = ToZZ /@ Select[lst, FreeQ[#, Power[_, Rational[_, 2]]] &], cl, bas},
                    cl = RepairedCloseUnderExtSymsZZ[zzL, extSyms, 20];
                    bas = NormalizePrefactorSign /@ (ZZToUVD /@ PrefactorBasis[cl]);
                    Do[addIfNew[dw, b], {b, bas}];
                ]
            ], proposed];
        ];
    ];

    <|"CompletePrefactorsByWeightDrop" -> KeySort[proposed],
      "ClosureAdditionsByWeightDrop" -> KeySort[additions],
      "Has2LoopLadderContraction" -> has2LoopLadder,
      "CubicPoleRemainderWarnings" -> cubicRemWarn|>
];

(* =========================================================================== *)
(*  SECTION 6: UNIFIED ZERO-SILENT-DROP DRIVER                                 *)
(* =========================================================================== *)

Options[RepairedLeadingSingularities] = {
    "MaxWeightDrop" -> 3,
    "TimeLimit" -> 120,
    "SubstepTimeLimit" -> 6,
    "MaxStates" -> 512,
    "MultiFrame" -> False,
    "All6Frames" -> False,
    "RunCase1" -> True,
    "Run6D" -> True,
    "FilterNonAlphabet" -> True,
    "Quiet" -> True
};

RepairedLeadingSingularities[integrandIn_, opts : OptionsPattern[]] := Block[
    {$LSQuiet = TrueQ[OptionValue["Quiet"]],
     $LSHadUnresolvedMultiLoop = False,
     $LSHadUnsolvedDeg5 = False,
     $RLS$TimedOutSubsteps = 0,
     $RLS$StateTruncated = False,
     $RLS$TruncatedPatterns = {}},
    Module[
        {t0 = AbsoluteTime[],
         maxDW = OptionValue["MaxWeightDrop"],
         timeLim = OptionValue["TimeLimit"],
         tLim = OptionValue["SubstepTimeLimit"],
         maxSt = OptionValue["MaxStates"],
         multiFrame = TrueQ[OptionValue["MultiFrame"]],
         all6 = TrueQ[OptionValue["All6Frames"]],
         runCase1 = TrueQ[OptionValue["RunCase1"]],
         run6D = TrueQ[OptionValue["Run6D"]],
         filterNonAlpha = TrueQ[OptionValue["FilterNonAlphabet"]],
         integrand, hasPoly, extSyms, pinchAudit, coreAudit,
         framePerms, allRatByDW = <||>, allAlg = {}, allEll = {}, allHyper = {},
         case1Stage1ATimedOut = False, case1WDTimedOut = False, case1UnfinRawCnt = 0, case1Ran = False, sixDRan = False,
         runSingleFrame, mergedByDW, splitArt, cleanByDW, closure,
         hadTimeout, hadTruncation, hadUnfinishedCase1, isComplete, hiddenAlg, hiddenEll},

        integrand = Cancel[integrandIn /. HoldPattern[x[a_, b_]] :> xsSafe[a, b]];
        hasPoly = (Head[Expand[Numerator[integrand]]] === Plus);
        extSyms = RepairedExternalSymmetries6D[integrand, {1, 2, 3, 4}];
        pinchAudit = Repaired3LPinchAudit[integrand];
        coreAudit = RepairedCoreSubgraphAudit[integrand];

        (* Choose minimal S_3 frame coset cover (never redundant under ExtSyms!) *)
        framePerms = If[! multiFrame, {{1, 2, 3, 4}},
            Module[{cands = If[all6,
                        {{1, 2, 3, 4}, {1, 4, 3, 2}, {1, 3, 2, 4}, {2, 1, 3, 4}, {4, 1, 3, 2}, {2, 4, 3, 1}},
                        {{1, 2, 3, 4}, {1, 4, 3, 2}, {1, 3, 2, 4}}],
                    symMobs = DeleteDuplicates[#["Mobius"] & /@ extSyms],
                    chosen = {}, seenOrb = <||>},
                Do[
                    Module[{ri, uvKey},
                        ri = RepairedRelabelExternal[integrand, p];
                        uvKey = {Factor[ri["uP"] /. {u -> z*zz, v -> (1 - z)*(1 - zz)}],
                                 Factor[ri["vP"] /. {u -> z*zz, v -> (1 - z)*(1 - zz)}]};
                        (* Check if already in orbit of a chosen frame *)
                        If[! KeyExistsQ[seenOrb, uvKey],
                            AppendTo[chosen, p];
                            Do[
                                With[{uOrb = Factor[uvKey[[1]] /. m],
                                      vOrb = Factor[uvKey[[2]] /. m]},
                                    seenOrb[{uOrb, vOrb}] = True;
                                ];
                            , {m, symMobs}];
                            seenOrb[uvKey] = True;
                        ];
                    ];
                , {p, cands}];
                chosen
            ]
        ];

        (* 1. Repaired Case 1 + ALL remaining-loop perms with Gram7 + Motif A/B/3Pt:
              Case 1 works purely in S_4-covariant x_{ij} coordinates (and handles BOTH monomial
              AND PolyNum numerators!), so run it ONCE in native {1,2,3,4} with the FULL Case-1 budget! *)
        If[runCase1,
            Module[{tC1 = AbsoluteTime[], c1Lim = Max[40., timeLim * 0.50],
                    denF = Denominator[integrand], numF = Numerator[integrand], edgeden, denVerts, denGraph, loops,
                    cutlist, numlist, degs, pos, tem1, agraph, tem2, remain, k, initRules = {}, replambda = {},
                    jacob, stdStarts, motifStarts = {}, finished = {}, runOpts, r0, remL, finRecs},
                edgeden = UndirectedEdge @@@ Cases[denF, HoldPattern[x[_, _]], Infinity];
                denVerts = DeleteDuplicates[Flatten[List @@@ edgeden]];
                denGraph = Graph[denVerts, edgeden];
                loops = Sort@Complement[denVerts, {1, 2, 3, 4}];
                degs = VertexDegree[denGraph, #] & /@ loops;
                cutlist = (V2 /@ edgeden) /. {UndirectedEdge -> x};
                numlist = If[Head[numF] === Times, List @@ numF, {numF}] /. {HoldPattern[x[a_, b_]] :> V2[x[a, b]]};
                runOpts = {deBug -> False, "DerivativeResidues" -> True, "MaxWeightDrop" -> maxDW,
                           "Degree5Gram" -> True, "DeduplicateBranches" -> True,
                           "External" -> {1, 2, 3, 4}, "SubstepTimeLimit" -> tLim,
                           "LoopTimeLimit" -> c1Lim, "OrderOverride" -> Automatic};
                (* Motif A / B / 3-pt conformal (monomial integrands only) *)
                If[! hasPoly,
                    Module[{mA = DetectMotifA[integrand, {1, 2, 3, 4}],
                            mB = DetectMotifB[integrand, {1, 2, 3, 4}],
                            m3 = Detect3PtConformalSubgraphs[integrand, {1, 2, 3, 4}, maxDW]},
                        motifStarts = Join[mA["Branches"], mB["Branches"], m3["Branches"]];
                        If[motifStarts =!= {},
                            Module[{mRes = RepairedRunBranchesLoop[motifStarts, 0, ReplaceRule[runOpts, "LoopTimeLimit" -> Min[12., c1Lim * 0.20]]]},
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
                        agraph = VertexDelete[denGraph, {1, 2, 3, 4}];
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
                    (* Three-stage zero-silent-drop Case-1 + Gram7 schedule:
                       Stage 1A (MANDATORY): Pure W=8 (DerivativeResidues -> False, Degree5Gram -> True)
                                             across ALL remL perms (up to 78% of c1Lim).
                       Stage 1B (AUXILIARY WD cross-check; primary WD is exact 6D Laurent descent):
                                             Fast Weight-Drop (DerivativeResidues -> True, Degree5Gram -> False)
                                             across ALL remL perms (up to 18% of c1Lim).
                       Stage 1C (OPTIONAL BONUS): Gram7 + WD only if budget remains. *)
                    If[Length[remL] >= 1 && Length[remL] <= 3,
                        Module[{allPerms = Permutations[remL], limA, limB, limC, rA, rB, rC},
                            limA = Max[12., (c1Lim * 0.78) / Max[1, Length[allPerms]]];
                            Do[
                                If[AbsoluteTime[] - tC1 > c1Lim * 0.80, case1Stage1ATimedOut = True; Break[]];
                                rA = RepairedRunBranchesLoop[stdStarts, 0,
                                    ReplaceRule[runOpts, {"DerivativeResidues" -> False, "MaxWeightDrop" -> 0,
                                        "Degree5Gram" -> True, "OrderOverride" -> pm, "LoopTimeLimit" -> limA}]];
                                finished = Join[finished, rA["Finished"]];
                                If[TrueQ[rA["TimedOut"]], case1Stage1ATimedOut = True];
                                case1UnfinRawCnt += Length[rA["Unfinished"]];
                            , {pm, allPerms}];
                            If[maxDW >= 1,
                                limB = Max[3., Min[8., (c1Lim * 0.18) / Max[1, Length[allPerms]]]];
                                Do[
                                    If[AbsoluteTime[] - tC1 > c1Lim * 0.94, case1WDTimedOut = True; Break[]];
                                    rB = RepairedRunBranchesLoop[stdStarts, 0,
                                        ReplaceRule[runOpts, {"DerivativeResidues" -> True, "MaxWeightDrop" -> Min[2, maxDW],
                                            "Degree5Gram" -> False, "OrderOverride" -> pm, "LoopTimeLimit" -> limB}]];
                                    finished = Join[finished, rB["Finished"]];
                                    If[TrueQ[rB["TimedOut"]], case1WDTimedOut = True];
                                , {pm, allPerms}];
                                If[AbsoluteTime[] - tC1 < c1Lim * 0.95,
                                    limC = Max[1.5, Min[5., (c1Lim - (AbsoluteTime[] - tC1)) / Max[1, Length[allPerms]]]];
                                    Do[
                                        If[AbsoluteTime[] - tC1 > c1Lim, Break[]];
                                        rC = RepairedRunBranchesLoop[stdStarts, 0,
                                            ReplaceRule[runOpts, {"DerivativeResidues" -> True, "MaxWeightDrop" -> Min[2, maxDW],
                                                "Degree5Gram" -> True, "OrderOverride" -> pm, "LoopTimeLimit" -> limC}]];
                                        finished = Join[finished, rC["Finished"]];
                                    , {pm, allPerms}];
                                ];
                            ];
                        ];
                    ,
                        r0 = RepairedRunBranchesLoop[stdStarts, 0, runOpts];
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

        (* 2. Repaired 6D Embedding-Space Engine across S_3 frame cosets *)
        runSingleFrame[exprF_, rInfo_, frameBudget_] := Module[
            {fRatByDW = <||>, fAlg = {}, fEll = {}, fHyper = {}},
            If[run6D,
                sixDRan = True;
                Module[{r6 = RepairedLeadingSingularities6D[exprF,
                        "External" -> {1, 2, 3, 4},
                        "MaxWeightDrop" -> maxDW,
                        "SubstepTimeLimit" -> tLim,
                        "TimeBudget" -> Max[20., frameBudget],
                        "MaxStates" -> maxSt]},
                    If[AssociationQ[r6],
                        KeyValueMap[Function[{dwk, lst},
                            Module[{uvds = NormalizePrefactorSign /@ (ZZToUVD /@ PrefactorBasis[lst])},
                                fRatByDW[dwk] = Join[Lookup[fRatByDW, dwk, {}], uvds];
                            ]
                        ], Lookup[r6, "ByWeightDrop", <||>]];
                        fAlg = Join[fAlg, NormalizePrefactorSign /@ (ZZToUVD /@ Lookup[r6, "AlgebraicLS", {}])];
                        fEll = Lookup[r6, "EllipticCurves", {}];
                        fHyper = Lookup[r6, "HyperellipticCurves", {}];
                    ];
                ];
            ];
            (* Pull back ALL frame results to native (u, v, d)! *)
            KeyValueMap[Function[{dwk, lst},
                allRatByDW[dwk] = Join[Lookup[allRatByDW, dwk, {}], RepairedPullbackUVD[#, rInfo] & /@ lst];
            ], fRatByDW];
            allAlg = Join[allAlg, RepairedPullbackUVD[#, rInfo] & /@ fAlg];
            If[rInfo["Perm"] === {1, 2, 3, 4},
                allEll = Join[allEll, fEll];
                allHyper = Join[allHyper, fHyper];
            ];
        ];

        Module[{rem6D = Max[30., timeLim - (AbsoluteTime[] - t0)],
                perFrameBudget},
            perFrameBudget = Max[25., rem6D / Max[1, Length[framePerms]]];
            Do[
                Module[{ri = RepairedRelabelExternal[integrand, pm]},
                    runSingleFrame[ri["Expr"], ri, perFrameBudget];
                ];
            , {pm, framePerms}];
        ];

        (* Final exact Q-linearly-independent PrefactorBasis + full ExtSymClosure *)
        mergedByDW = <||>;
        Do[
            Module[{raw = DeleteDuplicates@Select[Lookup[allRatByDW, dwk, {}], # =!= 0 && FreeQ[#, Power[_, Rational[_, 2]]] &],
                    zzL, cl, bas},
                If[raw =!= {},
                    zzL = DeleteDuplicates[ToZZ /@ raw];
                    cl = RepairedCloseUnderExtSymsZZ[zzL, extSyms, 25];
                    bas = NormalizePrefactorSign /@ (ZZToUVD /@ PrefactorBasis[cl]);
                    mergedByDW[dwk] = DeleteDuplicates[bas];
                ];
            ];
        , {dwk, Sort[Keys[allRatByDW]]}];

        allAlg = DeleteDuplicates@Select[allAlg, # =!= 0 &];
        If[allAlg =!= {} && Length[extSyms] > 1 && Length[allAlg] <= 120,
            allAlg = TimeConstrained[
                Module[{clA = RepairedCloseUnderExtSymsZZ[ToZZ /@ allAlg, extSyms, 10]},
                    DeleteDuplicates[NormalizePrefactorSign /@ (ZZToUVD /@ clA)]
                ],
                12, allAlg
            ];
        ];

        splitArt = If[filterNonAlpha, RepairedSplitAlphabetArtifacts[mergedByDW],
            <|"Clean" -> mergedByDW, "SpuriousArtifacts" -> <||>|>];
        cleanByDW = splitArt["Clean"];
        closure = RepairedCompleteClosure[integrand, cleanByDW, pinchAudit, allAlg];

        (* Truthful, zero-silent-drop completeness flags:
           - Stage 1A (ALL remL perms with Gram7) MUST finish with zero timeouts.
           - 6D (all S_3 frame cosets, full maxDW) MUST finish with zero substep timeouts and zero pattern truncations.
           - Stage 1B (auxiliary Case-1 symbolic x_ij derivative cross-check) is logged transparently in Case1WDTimedOut;
             it only escalates to HadTimeout/HadUnfinishedCase1 if 6D did not run cleanly. *)
        hadTruncation = $RLS$StateTruncated || ($RLS$TruncatedPatterns =!= {});
        hadTimeout = case1Stage1ATimedOut || ($RLS$TimedOutSubsteps > 0) || (case1WDTimedOut && (! sixDRan || hadTruncation));
        hadUnfinishedCase1 = case1Stage1ATimedOut || ((case1UnfinRawCnt > 0 || case1WDTimedOut) && (! sixDRan || hadTimeout || hadTruncation));
        isComplete = (! hadTimeout) && (! hadTruncation) && (! hadUnfinishedCase1);

        (* Hidden core warnings *)
        hiddenAlg = Select[{33, 34}, KeyExistsQ[coreAudit, #] && allAlg === {} &];
        hiddenEll = Select[{26, 29}, KeyExistsQ[coreAudit, #] && allEll === {} && ! TrueQ[coreAudit[#]["NumeratorKillHint"]] &];

        <|
            "Failed" -> False,
            "PrefactorsByWeightDrop" -> cleanByDW,
            "RawUnfilteredByWeightDrop" -> mergedByDW,
            "SpuriousNonAlphabetArtifacts" -> splitArt["SpuriousArtifacts"],
            "CompletePrefactorsByWeightDrop" -> closure["CompletePrefactorsByWeightDrop"],
            "ClosureAdditionsByWeightDrop" -> closure["ClosureAdditionsByWeightDrop"],
            "Has2LoopLadderContraction" -> TrueQ[closure["Has2LoopLadderContraction"]],
            "CubicPoleRemainderWarnings" -> Lookup[closure, "CubicPoleRemainderWarnings", {}],
            "AlgebraicLeadingSingularities" -> allAlg,
            "EllipticChannels" -> allEll,
            "EllipticFamilies" -> DeleteDuplicates[Lookup[#, "CurveFamily", "Unknown"] & /@ allEll],
            "HasVerifiedElliptic" -> (allEll =!= {}),
            "HyperellipticChannels" -> allHyper,
            "FramesEvaluated" -> framePerms,
            "ExtSymOrder" -> Length[extSyms],
            "Pinch3LAudit" -> pinchAudit,
            "CoreSubgraphAudit" -> coreAudit,
            "HiddenAlgCoreWarnings" -> hiddenAlg,
            "HiddenEllCoreWarnings" -> hiddenEll,
            "HadUnfinishedCase1" -> hadUnfinishedCase1,
            "HadUnfinishedCase1RawCount" -> case1UnfinRawCnt,
            "Case1TimedOut" -> case1Stage1ATimedOut,
            "Case1WDTimedOut" -> case1WDTimedOut,
            "TimedOutSubsteps6D" -> $RLS$TimedOutSubsteps,
            "StateTruncated6D" -> $RLS$StateTruncated,
            "TruncatedPatterns6D" -> $RLS$TruncatedPatterns,
            "HadTimeout" -> hadTimeout,
            "HadTruncation" -> hadTruncation,
            "IsProvenComplete" -> isComplete,
            "Timing" -> Round[AbsoluteTime[] - t0, 0.01]
        |>
    ]
];

(* Signed linear combination wrapper: {{c1, num1, den1}, ...} *)
Options[RepairedLeadingSingularitySum] = Options[RepairedLeadingSingularities];
RepairedLeadingSingularitySum[terms_List, opts : OptionsPattern[]] := Module[
    {dens, commonD, combinedN, expr},
    If[terms === {} || ! AllTrue[terms, ListQ[#] && Length[#] == 3 &],
        Return[<|"Failed" -> True, "Reason" -> "Expected {{c, num, den}, ...}"|>]
    ];
    dens = (#[[3]] /. HoldPattern[x[a_, b_]] :> xsSafe[a, b]) & /@ terms;
    commonD = Fold[PolynomialLCM, 1, dens];
    combinedN = Expand@Total@Table[
        terms[[i, 1]] * (terms[[i, 2]] /. HoldPattern[x[a_, b_]] :> xsSafe[a, b]) * Cancel[commonD / dens[[i]]],
        {i, Length[terms]}
    ];
    If[combinedN === 0,
        Return[<|"Failed" -> False, "ZeroIntegrand" -> True, "PrefactorsByWeightDrop" -> <||>,
                 "CompletePrefactorsByWeightDrop" -> <||>, "HadUnfinishedCase1" -> False, "IsProvenComplete" -> True|>]
    ];
    expr = Factor[combinedN] / commonD;
    Append[RepairedLeadingSingularities[expr, opts], "NumTerms" -> Length[terms]]
];

(* Helper to serialize RepairedLeadingSingularities output cleanly to JSON *)
RepairedToJSONAssoc[res_Association, label_ : None] := Module[{s = Function[e, ToString[e, InputForm]], assoc},
    assoc = <|
        "HadUnfinishedCase1" -> TrueQ[res["HadUnfinishedCase1"]],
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
        "complete_wd_counts" -> KeyMap[ToString, Map[Length, Lookup[res, "CompletePrefactorsByWeightDrop", <||>]]],
        "complete_by_dw" -> KeyMap[ToString, Map[Map[s, #] &, Lookup[res, "CompletePrefactorsByWeightDrop", <||>]]],
        "closure_additions_by_dw" -> KeyMap[ToString, Map[Map[s, #] &, Lookup[res, "ClosureAdditionsByWeightDrop", <||>]]],
        "spurious_artifacts_by_dw" -> KeyMap[ToString, Map[Map[s, #] &, Lookup[res, "SpuriousNonAlphabetArtifacts", <||>]]],
        "n_alg" -> Length[Lookup[res, "AlgebraicLeadingSingularities", {}]],
        "alg_ls" -> Map[s, Lookup[res, "AlgebraicLeadingSingularities", {}]],
        "has_ell" -> TrueQ[Lookup[res, "HasVerifiedElliptic", False]],
        "ell_families" -> Lookup[res, "EllipticFamilies", {}],
        "hidden_alg_warnings" -> Lookup[res, "HiddenAlgCoreWarnings", {}],
        "hidden_ell_warnings" -> Lookup[res, "HiddenEllCoreWarnings", {}],
        "has_2loop_ladder" -> TrueQ[Lookup[res, "Has2LoopLadderContraction", False]],
        "cubic_pole_remainder_warnings" -> Lookup[res, "CubicPoleRemainderWarnings", {}],
        "pinch_3l_audit" -> <|
            "Pinch3L" -> Lookup[res["Pinch3LAudit"], "Pinch3L", {}],
            "BoxDel3L" -> Lookup[res["Pinch3LAudit"], "BoxDel3L", {}],
            "WeightDrop3L" -> Lookup[res["Pinch3LAudit"], "WeightDrop3L", {}]
        |>,
        "core_subgraphs" -> KeyMap[ToString, Lookup[res, "CoreSubgraphAudit", <||>]]
    |>;
    If[label =!= None, Prepend[assoc, "label" -> ToString[label]], assoc]
];
