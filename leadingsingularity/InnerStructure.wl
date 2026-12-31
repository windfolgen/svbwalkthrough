(* =========================================================================== *)
(*  InnerStructure.wl — Standalone Graph Inner-Structure & Core Auditor        *)
(*                                                                             *)
(*  Provides purely graph-level & algebraic conformal analysis for 3-loop and  *)
(*  4-loop four-point conformal Feynman integrals:                             *)
(*    - LSPowerCounting         : exact 4D conformal-weight & finiteness check *)
(*    - LSBasisMatch            : canonical S_4 x S_L basis matching (3L & 4L) *)
(*    - LSFactorizedComponents  : loop connected components (factorization)    *)
(*    - LSExternalSymmetries    : PolyNum-safe exact external symmetry group   *)
(*    - LSRelabelExternal       : exact S_4 relabeling & cross-ratio chart     *)
(*    - LSPullbackUVD           : exact conformal pullback via relabel info    *)
(*    - LSPullbackChart         : exact conformal pullback via chart & factor  *)
(*    - LS3LPinchAudit          : 3L pinches, 1L box contractions & pullbacks  *)
(*    - LS3PtSubgraphs          : conformal 3-pt subgraphs & higher-pole motifs*)
(*    - LSCoreSubgraphAudit     : {I26,I29,I33,I34} embeddings + Twin-Pair kill*)
(*    - LSInnerStructure        : unified graph-only inner-structure summary   *)
(* =========================================================================== *)

If[DownValues[Global`ParseConformalIntegrand] === {},
  Get[FileNameJoin[{DirectoryName[ExpandFileName[$InputFileName]], "LeadingSingularity.wl"}]]
];

(* Keep public kinematic and graph symbols in Global` *)
Scan[Symbol["Global`" <> #] &, {"u", "v", "d", "z", "zz", "x"}];

Global`LSPowerCounting::usage =
  "LSPowerCounting[g, opts] checks conformal weights and exact 4D UV/IR finiteness (2r-3 internal cluster and 2r-1 external-pin bounds) for 3-loop, 4-loop, or general L-loop conformal graphs (including polynomial numerators).";
Global`LSBasisMatch::usage =
  "LSBasisMatch[g, opts] canonically matches a 3-loop or 4-loop monomial conformal graph against threeloopint.m (S4 x S3) or fourloopint.m (S4 x S4), returning BasisID, Chart, Factor, and Permutation.";
Global`LSFactorizedComponents::usage =
  "LSFactorizedComponents[g, opts] computes connected components of loop vertices induced by all internal loop-loop edges (both denominator and numerator).";
Global`LSExternalSymmetries::usage =
  "LSExternalSymmetries[g, opts] computes the exact PolyNum-safe external symmetry group G_ext <= S_4, loop automorphism order, Mobius/chart actions, ratios, and minimal S_3 frame cosets.";
Global`LSRelabelExternal::usage =
  "LSRelabelExternal[expr, perm] relabels external vertices {1,2,3,4} -> perm and returns the exact cross-ratio pullback data (Chart, uP, vP, dScale, Ratio, Mobius).";
Global`LSPullbackUVD::usage =
  "LSPullbackUVD[pref, rInfo, opts] pulls back a (u,v,d) prefactor from the relabeled frame rInfo (from LSRelabelExternal) into parent coordinates.";
Global`LSPullbackChart::usage =
  "LSPullbackChart[pref, chart, factor, opts] pulls back a (u,v,d) prefactor through one of the six crossing charts (id, W, C, S, WC, SC) multiplied by factor.";
Global`LS3LPinchAudit::usage =
  "LS3LPinchAudit[g, opts] audits all 1-propagator external pinches (v -> e), double-propagator pinches, 4-valent pure box contractions, 2-loop shared-3-pin ladders, shared-pin numerators, and pulled-back 3-loop W=6/W=5 prefactors.";
Global`LS3PtSubgraphs::usage =
  "LS3PtSubgraphs[g, opts] identifies conformal 3-point subgraphs and higher-pole double-pole motifs (Motif A, Motif B, Conf3Pt).";
Global`LSCoreSubgraphAudit::usage =
  "LSCoreSubgraphAudit[g, opts] enumerates all denominator-subgraph embeddings of the four minimal non-polylogarithmic cores {I26, I29, I33, I34}, computes their crossing-chart orbits, and applies the Universal Twin-Pair Numerator-Kill Theorem.";
Global`LSInnerStructure::usage =
  "LSInnerStructure[g, opts] returns a unified graph-only inner-structure summary combining power counting, basis matching, factorization, external symmetries, 3-loop pinches, 3-point subgraphs, and core subgraph embeddings. Set \"IncludeSplits\" -> True to include LSNumeratorSplits if loaded.";

Begin["LSInnerPrivate`"];

ClearAll[
  rootDir, xsSafe, normExpr, chartOrder, chartUV, chartDScale, chartMobius,
  denomExt, crossRules, s3FrameCands, permCompose, chartOfPerm,
  extSet, edges3, vars3, inc3, loopEdgeIdx3, edges4, vars4, inc4, loopEdgeIdx4,
  chk3, chk4, graphs3, graphs4, perm3, perm4, img3, img4, db3, db4,
  raw3KeyToId, coreTable, coreKind, coreOrbitOfChart, table3L,
  init3L, init4L, initCores, canonical3, canonical4,
  extractEdgeMap, vectorForEdges, moveExt, moveAll,
  checkMonomialPC, match3LFirst, sharedPinPairs, has2LoopLadder,
  polyVanishesOnTwin, relabelExtImpl, pullbackImpl
];

rootDir = DirectoryName[ExpandFileName[$InputFileName]];

(* Antisymmetry-safe squared distance x[a,b] (x[a,a] = 0, always ordered a < b) *)
xsSafe[a_Integer, b_Integer] := If[a === b, 0, Global`x[Min[a, b], Max[a, b]]];
xsSafe[a_, b_] := If[a === b, 0, Global`x[Sequence @@ Sort[{a, b}]]];

normExpr[g_] := Cancel[g /. HoldPattern[Global`x[a_Integer, b_Integer]] :> xsSafe[a, b]];

chartOrder = {"id", "W", "C", "S", "WC", "SC"};
chartUV = <|
  "id" -> {Global`u, Global`v},
  "W"  -> {Global`v, Global`u},
  "C"  -> {1/Global`u, Global`v/Global`u},
  "S"  -> {Global`u/Global`v, 1/Global`v},
  "WC" -> {Global`v/Global`u, 1/Global`u},
  "SC" -> {1/Global`v, Global`u/Global`v}
|>;
chartDScale = <|
  "id" -> 1,
  "W"  -> -1,
  "C"  -> -1/Global`u,
  "S"  -> -1/Global`v,
  "WC" -> 1/Global`u,
  "SC" -> 1/Global`v
|>;
chartMobius = <|
  "id" -> {Global`z -> Global`z, Global`zz -> Global`zz},
  "W"  -> {Global`z -> 1 - Global`z, Global`zz -> 1 - Global`zz},
  "C"  -> {Global`z -> 1/Global`z, Global`zz -> 1/Global`zz},
  "S"  -> {Global`z -> Global`z/(Global`z - 1), Global`zz -> Global`zz/(Global`zz - 1)},
  "WC" -> {Global`z -> (Global`z - 1)/Global`z, Global`zz -> (Global`zz - 1)/Global`zz},
  "SC" -> {Global`z -> 1/(1 - Global`z), Global`zz -> 1/(1 - Global`zz)}
|>;

denomExt = Global`x[1, 3]*Global`x[2, 4];
crossRules = {
  Global`u -> Global`x[1, 2]*Global`x[3, 4]/denomExt,
  Global`v -> Global`x[1, 4]*Global`x[2, 3]/denomExt
};

s3FrameCands = {
  {1, 2, 3, 4},
  {1, 4, 3, 2},
  {1, 3, 2, 4},
  {2, 1, 3, 4},
  {4, 1, 3, 2},
  {2, 4, 3, 1}
};

permCompose[p_List, q_List] := p[[q]];

moveExt[expr_, p_List] := expr /. HoldPattern[Global`x[a_Integer, b_Integer]] :>
  xsSafe[If[a <= 4, p[[a]], a], If[b <= 4, p[[b]], b]];

moveAll[expr_, p_List] := expr /. HoldPattern[Global`x[a_Integer, b_Integer]] :>
  xsSafe[p[[a]], p[[b]]];

chartOfPerm[pe_List] := Module[{uv},
  uv = Cancel[moveExt[{Global`u, Global`v} /. crossRules, pe]];
  SelectFirst[chartOrder, Cancel[uv - (chartUV[#] /. crossRules)] === {0, 0} &, None]
];

extSet = Range[4];

edges3 = Subsets[Range[7], {2}];
vars3 = Global`x @@@ edges3;
inc3 = Table[Boole[MemberQ[e, i]], {i, 7}, {e, edges3}];
loopEdgeIdx3 = Select[Range[Length[edges3]], Last[edges3[[#]]] > 4 &];

edges4 = Subsets[Range[8], {2}];
vars4 = Global`x @@@ edges4;
inc4 = Table[Boole[MemberQ[e, i]], {i, 8}, {e, edges4}];
loopEdgeIdx4 = Select[Range[Length[edges4]], Last[edges4[[#]]] > 4 &];

(* Exact 4D power-counting checklists for 3L and 4L *)
chk3 = Module[{sel, ints3 = Range[5, 7]},
  sel[grp_] := Boole[SubsetQ[grp, #]] & /@ edges3;
  Join[
    Table[{s, "InternalCluster", sel[s], 2*Length[s] - 3}, {s, Subsets[ints3, {2, 3}]}],
    Flatten[Table[{Sort[Append[s, a]], "ExternalPin", sel[Append[s, a]], 2*Length[s] - 1},
      {s, Subsets[ints3, {1, 3}]}, {a, extSet}], 1]
  ]
];

chk4 = Module[{sel, ints4 = Range[5, 8]},
  sel[grp_] := Boole[SubsetQ[grp, #]] & /@ edges4;
  Join[
    Table[{s, "InternalCluster", sel[s], 2*Length[s] - 3}, {s, Subsets[ints4, {2, 4}]}],
    Flatten[Table[{Sort[Append[s, a]], "ExternalPin", sel[Append[s, a]], 2*Length[s] - 1},
      {s, Subsets[ints4, {1, 4}]}, {a, extSet}], 1]
  ]
];

(* Exact self-contained 3-loop W=6 and W=5 prefactor basis table for threeloopint.m
   (verified 15/15 against LeadingSingularities[ints3[[k]]] + ToUVD). *)
table3L = <|
  1  -> <|"MaxW" -> 5, "HasW5" -> True,  "W6" -> {}, "W5" -> {1/Global`d}|>,
  2  -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {1/Global`d}, "W5" -> {}|>,
  3  -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {1/Global`d}, "W5" -> {}|>,
  4  -> <|"MaxW" -> 5, "HasW5" -> True,  "W6" -> {}, "W5" -> {1/Global`v, 1/Global`d, (1 - Global`u)/(Global`d*Global`v)}|>,
  5  -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {Global`u/(Global`d*(Global`v - 1))}, "W5" -> {}|>,
  6  -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {Global`v/Global`d^2}, "W5" -> {}|>,
  7  -> <|"MaxW" -> 5, "HasW5" -> True,  "W6" -> {}, "W5" -> {1/Global`d}|>,
  8  -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {Global`v/Global`d^3}, "W5" -> {}|>,
  9  -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {1/Global`d}, "W5" -> {}|>,
  10 -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {1/Global`d, 1/(Global`d*(Global`v - 1))}, "W5" -> {}|>,
  11 -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {1/Global`d}, "W5" -> {}|>,
  12 -> <|"MaxW" -> 6, "HasW5" -> False, "W6" -> {Global`v/Global`d^2, Global`v/(Global`d*(Global`v - 1))}, "W5" -> {}|>,
  13 -> <|"MaxW" -> 6, "HasW5" -> True,  "W6" -> {1/Global`d, Global`u/(Global`d*(Global`v - 1))}, "W5" -> {1/Global`d}|>,
  14 -> <|"MaxW" -> 6, "HasW5" -> True,  "W6" -> {1/Global`d}, "W5" -> {1, 1/Global`u, 1/Global`d, (Global`u - Global`v)/Global`d, (1 - Global`v)/(Global`d*Global`u)}|>,
  15 -> <|"MaxW" -> 6, "HasW5" -> True,  "W6" -> {1/Global`d, 1/Global`d^2, Global`u/Global`d^2, Global`v/Global`d^2, 1/(Global`d*(Global`u - 1)), 1/(Global`d*(Global`v - 1)), Global`v/(Global`d*(Global`u - Global`v))}, "W5" -> {1/Global`d}|>
|>;

coreKind = <|
  26 -> "Elliptic",
  29 -> "Elliptic",
  33 -> "AlgebraicOneFold",
  34 -> "AlgebraicOneFold"
|>;

coreOrbitOfChart = <|
  26 -> <|"id" -> "C/id", "C" -> "C/id", "S" -> "S/WC", "WC" -> "S/WC", "W" -> "SC/W", "SC" -> "SC/W"|>,
  29 -> <|"id" -> "S/id", "S" -> "S/id", "W" -> "W/WC", "WC" -> "W/WC", "C" -> "C/SC", "SC" -> "C/SC"|>,
  33 -> <|"id" -> "id", "W" -> "W", "C" -> "C", "S" -> "S", "WC" -> "WC", "SC" -> "SC"|>,
  34 -> <|"id" -> "S/id", "S" -> "S/id", "W" -> "W/WC", "WC" -> "W/WC", "C" -> "C/SC", "SC" -> "C/SC"|>
|>;

extractEdgeMap[expr_] := Module[{num, den, toList, counts = <||>, addE},
  num = Numerator[expr]; den = Denominator[expr];
  toList[e_] := Flatten[(If[Head[e] === Times, List @@ e, {e}]) /. Power[b_, k_Integer?Positive] :> ConstantArray[b, k]];
  addE[list_, sgn_] := Do[
    If[MatchQ[item, HoldPattern[Global`x[_Integer, _Integer]]],
      With[{ed = Sort[{item[[1]], item[[2]]}]},
        counts[ed] = Lookup[counts, Key[ed], 0] + sgn;
      ]
    ], {item, toList[list]}];
  addE[num, +1]; addE[den, -1];
  Select[counts, # =!= 0 &]
];

vectorForEdges[expr_, vars_List] :=
  Exponent[Numerator[expr], vars] - Exponent[Denominator[expr], vars];

canonical3[vv_List] := Module[{rows = Partition[vv[[img3]], Length[loopEdgeIdx3]], j},
  j = First[Ordering[rows, 1]];
  {rows[[j]], perm3[[j]]}
];

canonical4[vv_List] := Module[{rows = Partition[vv[[img4]], Length[loopEdgeIdx4]], j},
  j = First[Ordering[rows, 1]];
  {rows[[j]], perm4[[j]]}
];

init3L[] := Module[{matrix, loopEdges, keys, em, intM, rawK},
  If[AssociationQ[db3], Return[]];
  graphs3 = normExpr /@ Get[FileNameJoin[{rootDir, "threeloopint.m"}]];
  perm3 = Join @@@ Tuples[{Permutations[extSet], Permutations[Range[5, 7]]}];
  matrix = Table[If[a === b, 0, First@FirstPosition[edges3, Sort[{a, b}]]], {a, 7}, {b, 7}];
  loopEdges = Select[edges3, Last[#] > 4 &];
  img3 = Flatten[Table[Extract[matrix[[p, p]], loopEdges], {p, perm3}]];
  keys = canonical3[vectorForEdges[#, vars3]] & /@ graphs3;
  db3 = AssociationThread[keys[[All, 1]] -> MapIndexed[{First[#2], Last[#1]} &, keys]];
  raw3KeyToId = <||>;
  Do[
    em = extractEdgeMap[graphs3[[k]]];
    intM = KeySelect[em, Max[#] > 4 &];
    rawK = Sort@KeyValueMap[{#1, #2} &, intM];
    raw3KeyToId[rawK] = k;
  , {k, Length[graphs3]}];
];

init4L[] := Module[{matrix, loopEdges, keys},
  If[AssociationQ[db4], Return[]];
  graphs4 = normExpr /@ Get[FileNameJoin[{rootDir, "fourloopint.m"}]];
  perm4 = Join @@@ Tuples[{Permutations[extSet], Permutations[Range[5, 8]]}];
  matrix = Table[If[a === b, 0, First@FirstPosition[edges4, Sort[{a, b}]]], {a, 8}, {b, 8}];
  loopEdges = Select[edges4, Last[#] > 4 &];
  img4 = Flatten[Table[Extract[matrix[[p, p]], loopEdges], {p, perm4}]];
  keys = canonical4[vectorForEdges[#, vars4]] & /@ graphs4;
  db4 = AssociationThread[keys[[All, 1]] -> MapIndexed[{First[#2], Last[#1]} &, keys]];
];

initCores[] := Module[{info, cDen, cInt, cExt, nbrs, twins},
  If[AssociationQ[coreTable], Return[]];
  init4L[];
  coreTable = <||>;
  Do[
    info = Global`ParseConformalIntegrand[graphs4[[cid]], {1, 2, 3, 4}];
    cDen = Sort@DeleteDuplicates@Join[
      Sort /@ info["IntDenEdges"],
      Flatten[KeyValueMap[Function[{lv, es}, Sort[{#, lv}] & /@ es], info["ExtDenMap"]], 1]
    ];
    cInt = Select[cDen, Min[#] > 4 &];
    cExt = Select[cDen, Min[#] <= 4 &];
    nbrs[lv_] := Sort[Cases[cDen, {lv, a_} | {a_, lv} :> a]];
    twins = Select[Subsets[{5, 6, 7, 8}, {2}], ! MemberQ[cInt, #] && nbrs[#[[1]]] === nbrs[#[[2]]] &];
    coreTable[cid] = <|
      "CoreID" -> cid,
      "Kind" -> coreKind[cid],
      "DenEdges" -> cDen,
      "IntEdges" -> cInt,
      "ExtEdges" -> cExt,
      "IntDegs" -> Sort[Table[Count[cDen, e_ /; MemberQ[e, lv]], {lv, 5, 8}]],
      "ExtDegs" -> Sort[Table[Count[cDen, e_ /; MemberQ[e, ev]], {ev, 1, 4}]],
      "TwinPairs" -> twins
    |>;
  , {cid, {26, 29, 33, 34}}];
];

(* ========================================================================= *)
(* 1. LSPowerCounting                                                        *)
(* ========================================================================= *)

checkMonomialPC[expr_, ext_List, loops_List] := Module[
  {allV, eList, vList, vv, c0, inc, degs, targetDegs, confOK, chkList, viols = {},
   nL = Length[loops], sel, val, lim},
  allV = Join[ext, loops];
  Which[
    ext === {1, 2, 3, 4} && loops === {5, 6, 7, 8},
      eList = edges4; vList = vars4; inc = inc4; chkList = chk4,
    ext === {1, 2, 3, 4} && loops === {5, 6, 7},
      eList = edges3; vList = vars3; inc = inc3; chkList = chk3,
    True,
      eList = Subsets[allV, {2}];
      vList = (xsSafe @@ #) & /@ eList;
      inc = Table[Boole[MemberQ[e, i]], {i, allV}, {e, eList}];
      sel[grp_] := Boole[SubsetQ[grp, #]] & /@ eList;
      chkList = Join[
        Table[{s, "InternalCluster", sel[s], 2*Length[s] - 3}, {s, Subsets[loops, {2, nL}]}],
        Flatten[Table[{Sort[Append[s, a]], "ExternalPin", sel[Append[s, a]], 2*Length[s] - 1},
          {s, Subsets[loops, {1, nL}]}, {a, ext}], 1]
      ]
  ];
  vv = vectorForEdges[expr, vList];
  If[! VectorQ[vv, IntegerQ], Return[$Failed]];
  c0 = Cancel[expr / (Times @@ (vList^vv))];
  If[! NumericQ[c0] || c0 === 0, Return[$Failed]];
  degs = inc . vv;
  targetDegs = Join[ConstantArray[-1, Length[ext]], ConstantArray[-4, nL]];
  confOK = (degs === targetDegs);
  Do[
    val = -chk[[3]] . vv;
    lim = chk[[4]];
    If[val > lim,
      AppendTo[viols, <|
        "Subset" -> chk[[1]],
        "Type" -> chk[[2]],
        "NetDenPower" -> val,
        "Limit" -> lim,
        "Excess" -> val - lim
      |>]
    ];
  , {chk, chkList}];
  <|
    "ConformalWeightOK" -> confOK,
    "IsFinite4D" -> (confOK && viols === {}),
    "ViolatingSubsets" -> viols,
    "Powers" -> vv
  |>
];

Options[Global`LSPowerCounting] = {"ExternalVertices" -> {1, 2, 3, 4}};
Global`LSPowerCounting[g_, OptionsPattern[]] := Module[
  {ext = OptionValue["ExternalVertices"], q = normExpr[g], num, den, numExp,
   isPoly, terms, allVerts, loops, resList, confOK, viols, isFin},
  If[q === 0 || ! FreeQ[q, ComplexInfinity | Indeterminate | DirectedInfinity],
    Return[<|"ConformalWeightOK" -> False, "IsFinite4D" -> False, "ViolatingSubsets" -> {}, "Powers" -> {}, "LoopOrder" -> 0, "IsPolyNum" -> False|>]
  ];
  num = Numerator[q]; den = Denominator[q];
  numExp = Expand[num];
  isPoly = (Head[numExp] === Plus);
  allVerts = Sort@DeleteDuplicates@Flatten@Cases[q, HoldPattern[Global`x[a_Integer, b_Integer]] :> {a, b}, {0, Infinity}];
  loops = Sort@Complement[allVerts, ext];
  If[loops === {},
    Return[<|"ConformalWeightOK" -> False, "IsFinite4D" -> False, "ViolatingSubsets" -> {}, "Powers" -> {}, "LoopOrder" -> 0, "IsPolyNum" -> isPoly|>]
  ];
  If[! isPoly,
    resList = checkMonomialPC[q, ext, loops];
    If[resList === $Failed,
      Return[<|"ConformalWeightOK" -> False, "IsFinite4D" -> False, "ViolatingSubsets" -> {}, "Powers" -> {}, "LoopOrder" -> Length[loops], "IsPolyNum" -> False|>]
    ];
    Return[Join[resList, <|"LoopOrder" -> Length[loops], "IsPolyNum" -> False|>]]
  ];
  terms = List @@ numExp;
  resList = checkMonomialPC[#/den, ext, loops] & /@ terms;
  If[MemberQ[resList, $Failed],
    Return[<|"ConformalWeightOK" -> False, "IsFinite4D" -> False, "ViolatingSubsets" -> {}, "Powers" -> {}, "LoopOrder" -> Length[loops], "IsPolyNum" -> True|>]
  ];
  confOK = AllTrue[resList, TrueQ[#["ConformalWeightOK"]] &];
  viols = DeleteDuplicates[Flatten[Lookup[#, "ViolatingSubsets", {}] & /@ resList, 1]];
  isFin = confOK && (viols === {});
  <|
    "ConformalWeightOK" -> confOK,
    "IsFinite4D" -> isFin,
    "ViolatingSubsets" -> viols,
    "Powers" -> {},
    "LoopOrder" -> Length[loops],
    "IsPolyNum" -> True
  |>
];

(* ========================================================================= *)
(* 2. LSBasisMatch                                                           *)
(* ========================================================================= *)

Options[Global`LSBasisMatch] = {"CheckFinite" -> False};
Global`LSBasisMatch[g_, OptionsPattern[]] := Module[
  {q = normExpr[g], numExp, allVerts, loops, nL, fail, stdLoops, loopRule,
   qStd, varsL, vv, c0, qUnit, key, order, dbL, graphsL, hit, j, ref, p,
   mapped, ratio, rvv, coeff, uv, ch, invLoopMap, pOrig},
  numExp = Expand[Numerator[q]];
  allVerts = Sort@DeleteDuplicates@Flatten@Cases[q, HoldPattern[Global`x[a_Integer, b_Integer]] :> {a, b}, {0, Infinity}];
  loops = Sort@Complement[allVerts, extSet];
  nL = Length[loops];
  fail = <|
    "Matched" -> False,
    "LoopOrder" -> If[MemberQ[{3, 4}, nL], nL, 0],
    "BasisID" -> None,
    "Chart" -> None,
    "Factor" -> None,
    "Permutation" -> {}
  |>;
  If[q === 0 || Head[numExp] === Plus || ! MemberQ[{3, 4}, nL], Return[fail]];
  If[TrueQ[OptionValue["CheckFinite"]] && ! TrueQ[Global`LSPowerCounting[q]["IsFinite4D"]],
    Return[fail]
  ];
  stdLoops = Range[5, 4 + nL];
  If[loops =!= stdLoops,
    loopRule = AssociationThread[loops, stdLoops];
    qStd = q /. HoldPattern[Global`x[a_Integer, b_Integer]] :>
      xsSafe[Lookup[loopRule, a, a], Lookup[loopRule, b, b]];
    invLoopMap = AssociationThread[stdLoops, loops],
    qStd = q;
    invLoopMap = AssociationThread[stdLoops, stdLoops]
  ];
  If[nL === 3,
    init3L[]; varsL = vars3; dbL = db3; graphsL = graphs3,
    init4L[]; varsL = vars4; dbL = db4; graphsL = graphs4
  ];
  vv = vectorForEdges[qStd, varsL];
  If[! VectorQ[vv, IntegerQ], Return[fail]];
  c0 = Cancel[qStd / (Times @@ (varsL^vv))];
  If[! NumericQ[c0] || c0 === 0, Return[fail]];
  qUnit = Cancel[qStd / c0];
  {key, order} = If[nL === 3, canonical3[vv], canonical4[vv]];
  If[! KeyExistsQ[dbL, key], Return[fail]];
  {j, ref} = dbL[key];
  p = order[[Ordering[ref]]];
  mapped = moveAll[denomExt * graphsL[[j]], p];
  ratio = Cancel[denomExt * qUnit / mapped];
  rvv = vectorForEdges[ratio, varsL];
  If[! VectorQ[rvv, IntegerQ], Return[fail]];
  coeff = Global`u^rvv[[1]] * Global`v^rvv[[3]];
  If[Cancel[ratio / (coeff /. crossRules)] =!= 1, Return[fail]];
  uv = Cancel[moveExt[{Global`u, Global`v} /. crossRules, p[[1 ;; 4]]]];
  ch = SelectFirst[chartOrder, Cancel[uv - (chartUV[#] /. crossRules)] === {0, 0} &, None];
  If[! StringQ[ch], Return[fail]];
  pOrig = Join[p[[1 ;; 4]], Lookup[invLoopMap, p[[5 ;; 4 + nL]]]];
  <|
    "Matched" -> True,
    "LoopOrder" -> nL,
    "BasisID" -> j,
    "Chart" -> ch,
    "Factor" -> Factor[c0 * coeff],
    "Permutation" -> pOrig
  |>
];

(* ========================================================================= *)
(* 3. LSFactorizedComponents                                                 *)
(* ========================================================================= *)

Options[Global`LSFactorizedComponents] = {"ExternalVertices" -> {1, 2, 3, 4}};
Global`LSFactorizedComponents[g_, OptionsPattern[]] := Module[
  {ext = OptionValue["ExternalVertices"], q = normExpr[g], allEdges, allVerts,
   loops, intEdges, gr, comps},
  allEdges = DeleteDuplicates@Cases[q, HoldPattern[Global`x[a_Integer, b_Integer]] :> Sort[{a, b}], {0, Infinity}];
  allVerts = Sort@DeleteDuplicates@Flatten[allEdges];
  loops = Sort@Complement[allVerts, ext];
  intEdges = Select[allEdges, ! MemberQ[ext, #[[1]]] && ! MemberQ[ext, #[[2]]] &];
  gr = Graph[loops, UndirectedEdge @@@ intEdges];
  comps = Sort[Sort /@ ConnectedComponents[gr]];
  <|
    "IsFactorized" -> (Length[comps] > 1),
    "Components" -> comps,
    "NumComponents" -> Length[comps]
  |>
];

(* ========================================================================= *)
(* 4. LSRelabelExternal, LSPullbackUVD, LSPullbackChart, LSExternalSymmetries*)
(* ========================================================================= *)

relabelExtImpl[expr_, perm_List] := Module[
  {exprP, invp = Ordering[perm], xval, yx, uPuv, vPuv, ch, ratio, dScale, mob},
  exprP = moveExt[expr, perm];
  xval[a_, b_] := Switch[Sort[{a, b}], {1, 2}, Global`u, {1, 4}, Global`v, _, 1];
  yx[a_, b_] := xval[invp[[a]], invp[[b]]];
  uPuv = Factor[(yx[1, 2] * yx[3, 4]) / (yx[1, 3] * yx[2, 4])];
  vPuv = Factor[(yx[1, 4] * yx[2, 3]) / (yx[1, 3] * yx[2, 4])];
  ch = SelectFirst[chartOrder, Factor[chartUV[#] - {uPuv, vPuv}] === {0, 0} &, None];
  ratio = Factor[1 / (yx[1, 3] * yx[2, 4])];
  dScale = If[StringQ[ch], chartDScale[ch],
    PowerExpand[Factor[Sqrt[Factor[(1 - uPuv - vPuv)^2 - 4*uPuv*vPuv] /
      (1 - 2*Global`u + Global`u^2 - 2*Global`v - 2*Global`u*Global`v + Global`v^2)]]]
  ];
  mob = If[StringQ[ch], chartMobius[ch], None];
  <|
    "Expr" -> exprP,
    "Perm" -> perm,
    "Chart" -> ch,
    "uP" -> uPuv,
    "vP" -> vPuv,
    "dScale" -> dScale,
    "Ratio" -> ratio,
    "Mobius" -> mob
  |>
];

Global`LSRelabelExternal[expr_, perm_List] := relabelExtImpl[normExpr[expr], perm];

pullbackImpl[pref_, uP_, vP_, dScale_, ratio_, normSign_] := Module[{e, res},
  If[pref === 0, Return[0]];
  e = ratio * (pref /. {Global`u -> uP, Global`v -> vP, Global`d -> Global`d * dScale});
  res = If[FreeQ[e, Power[_, Rational[_, 2]]],
    Global`ReduceModD2[Factor[e]],
    TimeConstrained[Factor[e], 1.5, e]
  ];
  If[TrueQ[normSign], Global`NormalizePrefactorSign[res], Factor[res]]
];

Options[Global`LSPullbackUVD] = {"NormalizeSign" -> True};
Global`LSPullbackUVD[pref_, rInfo_Association, OptionsPattern[]] :=
  pullbackImpl[pref, rInfo["uP"], rInfo["vP"], rInfo["dScale"], rInfo["Ratio"], OptionValue["NormalizeSign"]];
Global`LSPullbackUVD[pref_, chart_String, opts : OptionsPattern[]] :=
  Global`LSPullbackChart[pref, chart, 1, opts];

Options[Global`LSPullbackChart] = {"NormalizeSign" -> True};
Global`LSPullbackChart[pref_, chart_String, factor_ : 1, OptionsPattern[]] := Module[{uv},
  If[! KeyExistsQ[chartUV, chart], Return[$Failed]];
  uv = chartUV[chart];
  pullbackImpl[pref, uv[[1]], uv[[2]], chartDScale[chart], factor, OptionValue["NormalizeSign"]]
];

Options[Global`LSExternalSymmetries] = {"ExternalVertices" -> {1, 2, 3, 4}};
Global`LSExternalSymmetries[g_, OptionsPattern[]] := Module[
  {ext = OptionValue["ExternalVertices"], q = normExpr[g], relabel, exprRel,
   info, hasPoly, loops, extD, extN, intD, intN, polyN, sExt,
   num, den, numL, denL, eNum, eDen, evalE, evalED, ePrefOrig, eDenOrig,
   loopAutOrder = 0, s4Syms = {}, out = {}, seen = <||>,
   chosenCosets = {}, seenCoset = <||>, sPerms},
  If[Length[ext] =!= 4,
    Return[<|"LoopAutomorphismOrder" -> 1, "ExtSymOrder" -> 1, "S4SymOrder" -> 1,
             "ExtSymmetries" -> {}, "MinimalS3FrameCosets" -> {{1, 2, 3, 4}}|>]
  ];
  relabel = If[ext === {1, 2, 3, 4}, {}, Thread[ext -> {1, 2, 3, 4}]];
  exprRel = If[relabel === {}, q,
    q /. HoldPattern[Global`x[a_, b_]] :> xsSafe[a /. relabel, b /. relabel]
  ];
  info = Global`ParseConformalIntegrand[exprRel, {1, 2, 3, 4}];
  hasPoly = KeyExistsQ[info, "PolyNum"];
  loops = info["Loops"];
  If[Length[loops] > 4,
    Return[<|"LoopAutomorphismOrder" -> 1, "ExtSymOrder" -> 1, "S4SymOrder" -> 1,
             "ExtSymmetries" -> {<|"Perm" -> {1, 2, 3, 4}, "Chart" -> "id",
               "Mobius" -> chartMobius["id"], "Ratio" -> 1|>},
             "MinimalS3FrameCosets" -> s3FrameCands|>]
  ];
  extD = info["ExtDenMap"];
  extN = info["ExtNumMap"];
  intD = Sort[Sort /@ info["IntDenEdges"]];
  intN = Sort[Sort /@ info["IntNumEdges"]];
  polyN = If[hasPoly, Expand[info["PolyNum"] /. HoldPattern[Global`x[a_, b_]] :> xsSafe[a, b]], 1];
  sExt[a_, b_] := Global`Dot6[Global`ExtX6D[[a]], Global`ExtX6D[[b]]];
  num = Numerator[exprRel]; den = Denominator[exprRel];
  denL = Cases[Flatten[(If[Head[den] === Times, List @@ den, {den}]) /. Power[e_, k_] :> ConstantArray[e, k]],
    HoldPattern[Global`x[a_, b_]] :> Sort[{a, b}]];
  eDen = Select[denL, Max[#] <= 4 &];
  If[! hasPoly,
    numL = Cases[Flatten[(If[Head[num] === Times, List @@ num, {num}]) /. Power[e_, k_] :> ConstantArray[e, k]],
      HoldPattern[Global`x[a_, b_]] :> Sort[{a, b}]];
    eNum = Select[numL, Max[#] <= 4 &];
    evalE[p_] := Factor[(Times @@ (sExt[p[[#[[1]]]], p[[#[[2]]]]] & /@ eNum)) /
                        (Times @@ (sExt[p[[#[[1]]]], p[[#[[2]]]]] & /@ eDen))];
    ePrefOrig = evalE[{1, 2, 3, 4}],
    evalED[p_] := Factor[1 / (Times @@ (sExt[p[[#[[1]]]], p[[#[[2]]]]] & /@ eDen))];
    eDenOrig = evalED[{1, 2, 3, 4}]
  ];

  (* Exact loop automorphism order (fixing {1,2,3,4}) *)
  Do[
    With[{lmp = Join[AssociationThread[{1, 2, 3, 4}, {1, 2, 3, 4}], AssociationThread[loops, lp]]},
      If[Sort[Sort /@ (intD /. lmp)] === intD &&
         AllTrue[loops, extD[#] === extD[lmp[#]] &],
        If[! hasPoly,
          If[Sort[Sort /@ (intN /. lmp)] === intN &&
             AllTrue[loops, extN[#] === extN[lmp[#]] &],
            loopAutOrder++;
          ],
          With[{pImg = Expand[polyN /. HoldPattern[Global`x[a_, b_]] :> xsSafe[lmp[a], lmp[b]]]},
            If[pImg === polyN, loopAutOrder++]
          ]
        ]
      ]
    ],
  {lp, Permutations[loops]}];
  If[loopAutOrder === 0, loopAutOrder = 1];

  (* Full S_4 external symmetry scan *)
  Do[
    Module[{mp = AssociationThread[{1, 2, 3, 4}, perm], ok = False, qExtVal = 1,
            ch, mob, rat, key, lmp, pImg, qRat},
      Do[
        lmp = Join[mp, AssociationThread[loops, lp]];
        If[Sort[Sort /@ (intD /. lmp)] === intD &&
           AllTrue[loops, Sort[extD[#] /. mp] === extD[lmp[#]] &],
          If[! hasPoly,
            If[Sort[Sort /@ (intN /. lmp)] === intN &&
               AllTrue[loops, Sort[extN[#] /. mp] === extN[lmp[#]] &],
              ok = True; Break[];
            ],
            pImg = Expand[polyN /. HoldPattern[Global`x[a_, b_]] :> xsSafe[lmp[a], lmp[b]]];
            Which[
              pImg === polyN,
                ok = True; qExtVal = 1; Break[],
              Expand[pImg + polyN] === 0,
                ok = True; qExtVal = -1; Break[],
              polyN =!= 0,
                qRat = Cancel[pImg / polyN];
                If[qRat =!= 0 && FreeQ[qRat, HoldPattern[Global`x[a_Integer, b_Integer]] /; (a > 4 || b > 4)],
                  ok = True;
                  qExtVal = Factor[qRat /. HoldPattern[Global`x[a_Integer, b_Integer]] :> sExt[a, b]];
                  Break[];
                ]
            ]
          ]
        ];
      , {lp, Permutations[loops]}];
      If[ok,
        AppendTo[s4Syms, perm];
        ch = chartOfPerm[perm];
        If[StringQ[ch],
          mob = chartMobius[ch];
          rat = If[! hasPoly,
            Factor[(ePrefOrig * sExt[1, 3] * sExt[2, 4]) /
                   (evalE[perm] * sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])],
            Factor[(eDenOrig * sExt[1, 3] * sExt[2, 4]) /
                   (qExtVal * evalED[perm] * sExt[perm[[1]], perm[[3]]] * sExt[perm[[2]], perm[[4]]])]
          ];
          key = {ch, rat};
          If[! KeyExistsQ[seen, key],
            seen[key] = True;
            AppendTo[out, <|"Perm" -> perm, "Chart" -> ch, "Mobius" -> mob, "Ratio" -> rat|>];
          ];
        ];
      ];
    ];
  , {perm, Permutations[{1, 2, 3, 4}]}];

  (* Minimal S_3 right-coset cover of the 6 crossing frames *)
  sPerms = If[out === {}, {{1, 2, 3, 4}}, #["Perm"] & /@ out];
  Do[
    With[{chP = chartOfPerm[p]},
      If[! KeyExistsQ[seenCoset, chP],
        AppendTo[chosenCosets, p];
        Do[seenCoset[chartOfPerm[permCompose[p, sp]]] = True, {sp, sPerms}];
      ]
    ],
  {p, s3FrameCands}];

  <|
    "LoopAutomorphismOrder" -> loopAutOrder,
    "ExtSymOrder" -> Length[out],
    "S4SymOrder" -> Length[s4Syms],
    "ExtSymmetries" -> out,
    "Symmetries" -> out,
    "MinimalS3FrameCosets" -> chosenCosets
  |>
];

(* ========================================================================= *)
(* 5. LS3LPinchAudit                                                         *)
(* ========================================================================= *)

match3LFirst[intM_Association, remL_List] := Module[{keys = Keys[intM], vals = Values[intM], hit = None},
  init3L[];
  Catch[
    Do[
      Do[
        Module[{mp = Join[AssociationThread[{1, 2, 3, 4}, pe], AssociationThread[pi, {5, 6, 7}]], mapped, id},
          mapped = Sort@Table[{Sort[{mp[keys[[k, 1]]], mp[keys[[k, 2]]]}], vals[[k]]}, {k, Length[keys]}];
          id = Lookup[raw3KeyToId, Key[mapped], None];
          If[id =!= None,
            hit = {id, pe};
            Throw[Null];
          ];
        ];
      , {pi, Permutations[remL]}];
    , {pe, Permutations[{1, 2, 3, 4}]}];
  ];
  hit
];

sharedPinPairs[expr_, loops_List] := Module[{denEdges, common},
  denEdges = DeleteDuplicates[Sort /@ Cases[Denominator[expr], HoldPattern[Global`x[a_Integer, b_Integer]] :> {a, b}, {0, Infinity}]];
  common[a_, b_] := Count[Complement[Union @@ denEdges, {a, b}],
    n_ /; MemberQ[denEdges, Sort[{a, n}]] && MemberQ[denEdges, Sort[{b, n}]]];
  Select[Subsets[loops, {2}], Function[pr, ! FreeQ[Numerator[expr], xsSafe @@ pr] && (common @@ pr) >= 4]]
];

has2LoopLadder[info_Association] := Module[{adj = info["IntDenAdj"], extM = info["ExtDenMap"], neigh, hit = False},
  neigh[lv_] := Sort[Join[extM[lv], adj[lv]]];
  Do[
    Module[{v1 = ed[[1]], v2 = ed[[2]], n1, n2, comm},
      n1 = neigh[v1]; n2 = neigh[v2];
      comm = Intersection[n1, n2];
      If[Length[comm] >= 3 && (Length[n1] == 4 || Length[n2] == 4),
        hit = True; Break[];
      ];
    ];
  , {ed, info["IntDenEdges"]}];
  hit
];

Options[Global`LS3LPinchAudit] = {"ExternalVertices" -> {1, 2, 3, 4}};
Global`LS3LPinchAudit[g_, OptionsPattern[]] := Module[
  {ext = OptionValue["ExternalVertices"], q = normExpr[g], numExp, hasPoly,
   info, loops, shared, ladder = False, em, intM,
   pinchClean = {}, pinchDProp = {}, del3L = {}, parentsRaw = {},
   parentsWithCharts = {}, seenPWC = <||>, all3L, wd3L},
  init3L[];
  numExp = Expand[Numerator[q]];
  hasPoly = (Head[numExp] === Plus);
  info = Global`ParseConformalIntegrand[q, ext];
  loops = info["Loops"];
  shared = sharedPinPairs[q, loops];
  If[hasPoly || ext =!= {1, 2, 3, 4} || loops =!= {5, 6, 7, 8},
    Return[<|
      "PolyNum" -> hasPoly,
      "Pinch3L" -> {},
      "PinchDoubleProp" -> {},
      "BoxDel3L" -> {},
      "Has2LoopLadderContraction" -> False,
      "SharedPinNumerators" -> shared,
      "All3LParents" -> {},
      "WeightDrop3L" -> {},
      "ParentsWithCharts" -> {}
    |>]
  ];
  ladder = has2LoopLadder[info];
  em = extractEdgeMap[q];
  intM = KeySelect[em, Max[#] > 4 &];

  Do[
    Module[{remL = DeleteCases[{5, 6, 7, 8}, lv]},
      (* (a) Clean & double-propagator external pinches lv -> ev *)
      Do[
        If[Lookup[intM, Key[{ev, lv}], 0] < 0,
          Module[{newM = <||>, okW4, hasDP, m3},
            KeyValueMap[Function[{ed, c},
              If[ed =!= {ev, lv},
                With[{na = If[ed[[1]] == lv, ev, ed[[1]]], nb = If[ed[[2]] == lv, ev, ed[[2]]]},
                  If[na =!= nb,
                    With[{ned = Sort[{na, nb}]},
                      If[ned[[2]] > 4, newM[ned] = Lookup[newM, Key[ned], 0] + c];
                    ]
                  ]
                ]
              ]
            ], intM];
            newM = Select[newM, # =!= 0 &];
            okW4 = AllTrue[remL, Function[vv,
              Total[KeyValueMap[If[MemberQ[#1, vv], -#2, 0] &, newM]] == 4
            ]];
            If[okW4,
              hasDP = AnyTrue[Values[newM], # <= -2 &];
              If[! hasDP,
                m3 = match3LFirst[newM, remL];
                If[ListQ[m3],
                  AppendTo[pinchClean, m3[[1]]];
                  AppendTo[parentsRaw, {m3[[1]], m3[[2]], "Pinch", None}];
                ],
                AppendTo[pinchDProp, {lv, ev}];
              ];
            ];
          ];
        ];
      , {ev, 1, 4}];

      (* (b) 4-valent pure 1-loop box contractions *)
      Module[{incDen, incNum, pts, pairings},
        incDen = Flatten@KeyValueMap[If[#2 < 0 && MemberQ[#1, lv], ConstantArray[First@DeleteCases[#1, lv], -#2], {}] &, intM];
        incNum = Flatten@KeyValueMap[If[#2 > 0 && MemberQ[#1, lv], ConstantArray[First@DeleteCases[#1, lv], #2], {}] &, intM];
        If[Length[incDen] == 4 && incNum === {} && Length[DeleteDuplicates[incDen]] == 4,
          pts = Sort[incDen];
          pairings = {
            {{pts[[1]], pts[[2]]}, {pts[[3]], pts[[4]]}},
            {{pts[[1]], pts[[3]]}, {pts[[2]], pts[[4]]}},
            {{pts[[1]], pts[[4]]}, {pts[[2]], pts[[3]]}}
          };
          Do[
            Module[{newM = KeySelect[intM, ! MemberQ[#, lv] &], fullM = KeySelect[em, ! MemberQ[#, lv] &], m3, g3Expr, bm3},
              Do[
                With[{ned = Sort[pr]},
                  fullM[ned] = Lookup[fullM, Key[ned], 0] - 1;
                  If[ned[[2]] > 4, newM[ned] = Lookup[newM, Key[ned], 0] - 1];
                ];
              , {pr, prs}];
              newM = Select[newM, # =!= 0 &];
              fullM = Select[fullM, # =!= 0 &];
              If[AllTrue[Values[newM], # >= -1 &],
                g3Expr = Times @@ KeyValueMap[(xsSafe @@ #1)^#2 &, fullM];
                bm3 = Global`LSBasisMatch[g3Expr];
                If[TrueQ[bm3["Matched"]] && bm3["LoopOrder"] === 3,
                  AppendTo[del3L, bm3["BasisID"]];
                  AppendTo[parentsRaw, {bm3["BasisID"], Ordering[bm3["Permutation"][[1 ;; 4]]], "BoxDel", {bm3["Chart"], bm3["Factor"]}}],
                  m3 = match3LFirst[newM, remL];
                  If[ListQ[m3],
                    AppendTo[del3L, m3[[1]]];
                    AppendTo[parentsRaw, {m3[[1]], m3[[2]], "BoxDel", None}];
                  ];
                ];
              ];
            ];
          , {prs, pairings}];
        ];
      ];
    ];
  , {lv, {5, 6, 7, 8}}];

  (* Pull back W6 and W5 prefactors into parent coordinates *)
  Do[
    Module[{id3 = rec[[1]], pe = rec[[2]], src = rec[[3]], exactBox = rec[[4]],
            ri, ch, fac, w6pb, w5pb, key},
      If[ListQ[exactBox],
        {ch, fac} = exactBox;
        w6pb = DeleteDuplicates[Global`LSPullbackChart[#, ch, fac] & /@ table3L[id3]["W6"]];
        w5pb = DeleteDuplicates[Global`LSPullbackChart[#, ch, fac] & /@ table3L[id3]["W5"]],
        ri = relabelExtImpl[1, pe];
        ch = ri["Chart"];
        w6pb = DeleteDuplicates[Global`LSPullbackUVD[#, ri] & /@ table3L[id3]["W6"]];
        w5pb = DeleteDuplicates[Global`LSPullbackUVD[#, ri] & /@ table3L[id3]["W5"]]
      ];
      key = {id3, ch, src};
      If[! KeyExistsQ[seenPWC, key],
        seenPWC[key] = True;
        AppendTo[parentsWithCharts, <|
          "Basis3LID" -> id3,
          "ExtPerm" -> pe,
          "Chart" -> ch,
          "Source" -> src,
          "W6Prefactors" -> w6pb,
          "W5Prefactors" -> w5pb
        |>];
      ];
    ];
  , {rec, parentsRaw}];

  pinchClean = Sort[DeleteDuplicates[pinchClean]];
  del3L = Sort[DeleteDuplicates[del3L]];
  all3L = Sort[DeleteDuplicates[Join[pinchClean, del3L]]];
  wd3L = Select[all3L, TrueQ[table3L[#]["HasW5"]] &];

  <|
    "PolyNum" -> False,
    "Pinch3L" -> pinchClean,
    "PinchDoubleProp" -> pinchDProp,
    "BoxDel3L" -> del3L,
    "Has2LoopLadderContraction" -> ladder,
    "SharedPinNumerators" -> shared,
    "All3LParents" -> all3L,
    "WeightDrop3L" -> wd3L,
    "ParentsWithCharts" -> parentsWithCharts
  |>
];

(* ========================================================================= *)
(* 6. LS3PtSubgraphs                                                         *)
(* ========================================================================= *)

Options[Global`LS3PtSubgraphs] = {"ExternalVertices" -> {1, 2, 3, 4}, "MaxWeightDrop" -> 4};
Global`LS3PtSubgraphs[g_, OptionsPattern[]] := Module[
  {ext = OptionValue["ExternalVertices"], maxDW = OptionValue["MaxWeightDrop"],
   q = normExpr[g], hasPoly, em, intM, loops, sub3pt = {}, motifs = {}},
  hasPoly = (Head[Expand[Numerator[q]]] === Plus);
  If[hasPoly,
    Return[<|"Conformal3Pt" -> {}, "HigherPoleMotifs" -> {}|>]
  ];
  em = extractEdgeMap[q];
  loops = Sort@Complement[DeleteDuplicates[Flatten[Keys[em]]], ext];
  intM = KeySelect[em, ! SubsetQ[ext, #] &];
  If[Length[loops] >= 2,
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
      , {sub, Subsets[loops, {sz}]}];
    , {sz, 2, Max[2, Length[loops] - 1]}];
    Module[{mA, mB, m3},
      mA = If[DownValues[Global`DetectMotifA] =!= {}, Global`DetectMotifA[q, ext]["Motifs"], {}];
      mB = If[DownValues[Global`DetectMotifB] =!= {}, Global`DetectMotifB[q, ext]["Motifs"], {}];
      m3 = If[DownValues[Global`Detect3PtConformalSubgraphs] =!= {}, Global`Detect3PtConformalSubgraphs[q, ext, maxDW]["Motifs"], {}];
      motifs = DeleteDuplicates[Join[mA, mB, m3]];
    ];
  ];
  <|
    "Conformal3Pt" -> sub3pt,
    "HigherPoleMotifs" -> motifs
  |>
];

(* ========================================================================= *)
(* 7. LSCoreSubgraphAudit (Universal Twin-Pair Numerator-Kill Theorem)       *)
(* ========================================================================= *)

(* Check whether a polynomial numerator vanishes identically when twin loop vertices a == b *)
polyVanishesOnTwin[polyN_, {a_Integer, b_Integer}] := Module[{sub},
  sub = Expand[polyN /. HoldPattern[Global`x[i_Integer, j_Integer]] :>
    xsSafe[If[i === b, a, i], If[j === b, a, j]]];
  sub === 0
];

Options[Global`LSCoreSubgraphAudit] = {"ExternalVertices" -> {1, 2, 3, 4}};
Global`LSCoreSubgraphAudit[g_, OptionsPattern[]] := Module[
  {ext = OptionValue["ExternalVertices"], q = normExpr[g], relabel, exprRel,
   info, hasPoly, loops, denSet, numSet, polyN, intDegsG, extDegsG, hits = <||>},
  initCores[];
  If[Length[ext] =!= 4, Return[<||>]];
  relabel = If[ext === {1, 2, 3, 4}, {}, Thread[ext -> {1, 2, 3, 4}]];
  exprRel = If[relabel === {}, q,
    q /. HoldPattern[Global`x[a_, b_]] :> xsSafe[a /. relabel, b /. relabel]
  ];
  info = Global`ParseConformalIntegrand[exprRel, {1, 2, 3, 4}];
  loops = info["Loops"];
  If[Length[loops] =!= 4, Return[<||>]];
  If[loops =!= {5, 6, 7, 8},
    With[{lRule = AssociationThread[loops, {5, 6, 7, 8}]},
      exprRel = exprRel /. HoldPattern[Global`x[a_Integer, b_Integer]] :>
        xsSafe[Lookup[lRule, a, a], Lookup[lRule, b, b]];
      info = Global`ParseConformalIntegrand[exprRel, {1, 2, 3, 4}];
    ]
  ];
  hasPoly = KeyExistsQ[info, "PolyNum"];
  (* Fixed Flatten[..., 1] so external-loop edges remain {e, v} pairs! *)
  denSet = Sort@DeleteDuplicates@Join[
    Sort /@ info["IntDenEdges"],
    Flatten[KeyValueMap[Function[{lv, es}, Sort[{#, lv}] & /@ es], info["ExtDenMap"]], 1]
  ];
  numSet = If[hasPoly, {},
    Sort@DeleteDuplicates@Join[
      Sort /@ info["IntNumEdges"],
      Flatten[KeyValueMap[Function[{lv, es}, Sort[{#, lv}] & /@ es], info["ExtNumMap"]], 1]
    ]
  ];
  polyN = If[hasPoly, Expand[info["PolyNum"] /. HoldPattern[Global`x[a_, b_]] :> xsSafe[a, b]], 1];
  intDegsG = Sort[Table[Count[denSet, e_ /; MemberQ[e, lv]], {lv, 5, 8}]];
  extDegsG = Sort[Table[Count[denSet, e_ /; MemberQ[e, ev]], {ev, 1, 4}]];

  Do[
    Module[{cRec = coreTable[cid], cDen, cInt, cExt, twins, orbMap,
            seenEmb = <||>, embList = {},
            distinctCharts, survivingCharts, totalEmb, totalSurv, killedCnt, orbitsAssoc},
      cDen = cRec["DenEdges"];
      cInt = cRec["IntEdges"];
      cExt = cRec["ExtEdges"];
      twins = cRec["TwinPairs"];
      orbMap = coreOrbitOfChart[cid];
      If[Length[denSet] >= Length[cDen] &&
         AllTrue[Thread[intDegsG >= cRec["IntDegs"]], TrueQ] &&
         AllTrue[Thread[extDegsG >= cRec["ExtDegs"]], TrueQ],
        Do[
          Module[{mpI = AssociationThread[{5, 6, 7, 8}, pi]},
            If[AllTrue[cInt, MemberQ[denSet, Sort[{mpI[#[[1]]], mpI[#[[2]]]}]] &],
              Do[
                Module[{mpE = AssociationThread[{1, 2, 3, 4}, pe], mp, imgEdges, ch, key, killed, orb},
                  mp = Join[mpE, mpI];
                  If[AllTrue[cExt, MemberQ[denSet, Sort[{mp[#[[1]]], mp[#[[2]]]}]] &],
                    imgEdges = Sort[Sort[{mp[#[[1]]], mp[#[[2]]]}] & /@ cDen];
                    ch = chartOfPerm[pe];
                    key = {imgEdges, ch};
                    If[! KeyExistsQ[seenEmb, key],
                      seenEmb[key] = True;
                      orb = orbMap[ch];
                      killed = If[! hasPoly,
                        AnyTrue[twins, MemberQ[numSet, Sort[{mp[#[[1]]], mp[#[[2]]]}]] &],
                        AnyTrue[twins, polyVanishesOnTwin[polyN, Sort[{mp[#[[1]]], mp[#[[2]]]}]] &]
                      ];
                      AppendTo[embList, <|
                        "Chart" -> ch,
                        "Orbit" -> orb,
                        "ExtPerm" -> pe,
                        "LoopMap" -> mpI,
                        "ExtMap" -> mpE,
                        "NumeratorKillsCut" -> killed,
                        "KillReason" -> If[killed, "TwinPairNumerator", None]
                      |>];
                    ];
                  ];
                ];
              , {pe, Permutations[{1, 2, 3, 4}]}];
            ];
          ];
        , {pi, Permutations[{5, 6, 7, 8}]}];
      ];
      If[embList =!= {},
        distinctCharts = Select[chartOrder, MemberQ[#["Chart"] & /@ embList, #] &];
        With[{survEmbs = Select[embList, ! TrueQ[#["NumeratorKillsCut"]] &]},
          survivingCharts = Select[chartOrder, MemberQ[#["Chart"] & /@ survEmbs, #] &];
          totalEmb = Length[embList];
          totalSurv = Length[survEmbs];
          killedCnt = totalEmb - totalSurv;
        ];
        orbitsAssoc = Association @@ Map[
          Function[oName,
            Module[{inOrb = Select[embList, #["Orbit"] === oName &], oSurv, oCh},
              oSurv = Count[inOrb, e_ /; ! TrueQ[e["NumeratorKillsCut"]]];
              oCh = Select[chartOrder, MemberQ[#["Chart"] & /@ inOrb, #] &];
              oName -> <|
                "Charts" -> oCh,
                "TotalEmbeddings" -> Length[inOrb],
                "SurvivingEmbeddings" -> oSurv,
                "KilledEmbeddings" -> Length[inOrb] - oSurv,
                "Survives" -> (oSurv > 0)
              |>
            ]
          ],
          DeleteDuplicates[#["Orbit"] & /@ embList]
        ];
        hits[cid] = <|
          "CoreID" -> cid,
          "Kind" -> cRec["Kind"],
          "Embedded" -> True,
          "TwinPairs" -> twins,
          "Orbits" -> orbitsAssoc,
          "DistinctCharts" -> distinctCharts,
          "SurvivingCharts" -> survivingCharts,
          "TotalEmbeddings" -> totalEmb,
          "TotalSurviving" -> totalSurv,
          "KilledByTwinNum" -> killedCnt,
          "AllEmbeddingsKilledByNumerator" -> (totalSurv === 0),
          "Embeddings" -> embList
        |>;
      ];
    ];
  , {cid, {26, 29, 33, 34}}];
  hits
];

(* ========================================================================= *)
(* 8. LSInnerStructure                                                       *)
(* ========================================================================= *)

Options[Global`LSInnerStructure] = {
  "ExternalVertices" -> {1, 2, 3, 4},
  "IncludeSplits" -> False,
  "MaxPairs" -> 1,
  "Operation" -> "Product"
};
Global`LSInnerStructure[g_, OptionsPattern[]] := Module[
  {ext = OptionValue["ExternalVertices"], pc, bm, fac, syms, pinch, sub3, cores,
   survCores, killedCores, hasSurvEll, hasSurvAlg, splits},
  pc = Global`LSPowerCounting[g, "ExternalVertices" -> ext];
  bm = If[ext === {1, 2, 3, 4}, Global`LSBasisMatch[g],
    <|"Matched" -> False, "LoopOrder" -> pc["LoopOrder"], "BasisID" -> None, "Chart" -> None, "Factor" -> None, "Permutation" -> {}|>];
  fac = Global`LSFactorizedComponents[g, "ExternalVertices" -> ext];
  syms = Global`LSExternalSymmetries[g, "ExternalVertices" -> ext];
  pinch = Global`LS3LPinchAudit[g, "ExternalVertices" -> ext];
  sub3 = Global`LS3PtSubgraphs[g, "ExternalVertices" -> ext];
  cores = Global`LSCoreSubgraphAudit[g, "ExternalVertices" -> ext];
  survCores = Sort[Keys[Select[cores, #["TotalSurviving"] > 0 &]]];
  killedCores = Sort[Keys[Select[cores, TrueQ[#["AllEmbeddingsKilledByNumerator"]] &]]];
  hasSurvEll = AnyTrue[Values[cores], #["Kind"] === "Elliptic" && #["TotalSurviving"] > 0 &];
  hasSurvAlg = AnyTrue[Values[cores], #["Kind"] === "AlgebraicOneFold" && #["TotalSurviving"] > 0 &];
  splits = If[TrueQ[OptionValue["IncludeSplits"]],
    If[DownValues[Global`LSNumeratorSplits] =!= {},
      Global`LSNumeratorSplits[g, "MaxPairs" -> OptionValue["MaxPairs"], "Operation" -> OptionValue["Operation"]],
      Missing["NumeratorSplitsNotLoaded"]
    ],
    None
  ];
  <|
    "PowerCounting" -> pc,
    "BasisMatch" -> bm,
    "Factorized" -> fac,
    "ExternalSymmetries" -> syms,
    "Pinch3LAudit" -> pinch,
    "Pinch3L" -> pinch,
    "Subgraphs3Pt" -> sub3,
    "CoreSubgraphAudit" -> cores,
    "CoreSubgraphs" -> cores,
    "HasSurvivingEllipticCore" -> hasSurvEll,
    "HasSurvivingAlgebraicCore" -> hasSurvAlg,
    "SurvivingCoreIDs" -> survCores,
    "KilledCoreIDs" -> killedCores,
    "Splits" -> splits
  |>
];

End[];
