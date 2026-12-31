(* =========================================================================== *)
(*  NumeratorSplits.wl — Graph-Level Numerator Splitting, Structural Ranking,  *)
(*  and Reverse Parent-Split Lookup                                            *)
(*                                                                             *)
(*  Edges are squared distances. A recipe is a list of pairs of 2-digit edges. *)
(*  Returned coefficients are on the RHS of parent = remainder + children.     *)
(* =========================================================================== *)

If[DownValues[Global`ParseConformalIntegrand] === {},
  Get[FileNameJoin[{DirectoryName[ExpandFileName[$InputFileName]], "LeadingSingularity.wl"}]]
];
If[DownValues[Global`LSCoreSubgraphAudit] === {},
  Get[FileNameJoin[{DirectoryName[ExpandFileName[$InputFileName]], "InnerStructure.wl"}]]
];

(* Keep public kinematic and graph symbols in Global` *)
Scan[Symbol["Global`" <> #] &, {"u", "v", "d", "z", "zz", "x"}];

Global`LSNumeratorSplit::usage =
  "LSNumeratorSplit[g,{{16,25},...}] constructs a product of two-edge differences and returns every signed, normalized child. Use \"Operation\" -> \"Additive\" for a sum of subtractions.";
Global`LSNumeratorSplits::usage =
  "LSNumeratorSplits[g] finds finite single-pair splits into four-loop basis graphs. Set \"MaxPairs\" to include products. Only verified decompositions are returned.";
Global`LSIntegratedSplit::usage =
  "LSIntegratedSplit[g,recipe] runs parent and child cuts and transports their candidate spaces. Optional reports can be supplied by basis index. The residual integral remains unevaluated.";
Global`LSRankNumeratorSplits::usage =
  "LSRankNumeratorSplits[g, opts] runs LSNumeratorSplits[g, opts] and ranks all verified splits purely structurally using LSCoreSubgraphAudit and numerator-degree reduction.";
Global`LSParentSplits::usage =
  "LSParentSplits[g, opts] lazily caches all single-pair finite splits across fourloopint.m and returns all parent splits in which g's canonical BasisID appears in Terms.";

Begin["LSNumeratorPrivate`"];

ClearAll[
  root, ext, ints, edges, vars, loopEdgeIdx, denom, cross, charts,
  ed, edge, normal, move, vector, loopNumDeg,
  perm, images, graphs, db, checklist, degree,
  canonical, init, finite, prepare, child, choices, recipeQ, make,
  coreSurvCache, hasSurvivingCore, isMinimalCore, rankSplitList,
  parentSplitCache, initParentSplits
];

root = DirectoryName[ExpandFileName[$InputFileName]];
ext = Range[4];
ints = Range[5, 8];
edges = Subsets[Range[8], {2}];
vars = Global`x @@@ edges;
loopEdgeIdx = Select[Range[Length[edges]], Last[edges[[#]]] > 4 &];

ed[n_] := IntegerDigits[n];
edge[n_] := Apply[Global`x, Sort[ed[n]]];
denom = Global`x[1, 3]*Global`x[2, 4];
cross = {
  Global`u -> Global`x[1, 2]*Global`x[3, 4]/denom,
  Global`v -> Global`x[1, 4]*Global`x[2, 3]/denom
};
charts = <|
  "id" -> {Global`u, Global`v},
  "W"  -> {Global`v, Global`u},
  "C"  -> {1/Global`u, Global`v/Global`u},
  "S"  -> {Global`u/Global`v, 1/Global`v},
  "WC" -> {Global`v/Global`u, 1/Global`u},
  "SC" -> {1/Global`v, Global`u/Global`v}
|>;

normal[g_] := g /. (Global`x[a_Integer, b_Integer] /; a > b) :> Global`x[b, a];
move[g_, p_] := g /. Global`x[a_, b_] :> Apply[Global`x, Sort[p[[{a, b}]]]];
vector[g_] := Exponent[Numerator[g], vars] - Exponent[Denominator[g], vars];
loopNumDeg[vv_List] := Total[Max[0, #] & /@ vv[[loopEdgeIdx]]];

(* Canonical form of only the loop-dependent exponents, under S4 x S4.
   The inverse of the minimizing order transports the basis to the child. *)
canonical[vv_] := Module[{rows = Partition[vv[[images]], 22], j},
  j = First[Ordering[rows, 1]];
  {rows[[j]], perm[[j]]}
];

init[] := Module[{matrix, loopEdges, keys, incidence, select, s},
  If[AssociationQ[db], Return[]];
  graphs = Get[FileNameJoin[{root, "fourloopint.m"}]];
  perm = Join @@@ Tuples[{Permutations[ext], Permutations[ints]}];
  matrix = Table[If[a === b, 0, First@FirstPosition[edges, Sort[{a, b}]]], {a, 8}, {b, 8}];
  loopEdges = Select[edges, Last[#] > 4 &];
  images = Flatten[Table[Extract[matrix[[p, p]], loopEdges], {p, perm}]];
  keys = canonical[vector[#]] & /@ graphs;
  If[Length[graphs] =!= 412 || ! DuplicateFreeQ[keys[[All, 1]]], Throw[$Failed, "badBasis"]];
  db = AssociationThread[keys[[All, 1]] -> MapIndexed[{First[#2], Last[#1]} &, keys]];
  (* Internal collapses and collapses onto one fixed external point. At
     conformal weight four these bounds imply both infinity tests. *)
  select[group_] := Boole[SubsetQ[group, #]] & /@ edges;
  checklist = Join[
    Table[{select[s], 2*Length[s] - 3}, {s, Subsets[ints, {2, 4}]}],
    Flatten[Table[{select[Append[s, a]], 2*Length[s] - 1}, {s, Subsets[ints, {1, 4}]}, {a, ext}], 1]
  ];
  incidence = Table[Boole[MemberQ[e, i]], {i, 8}, {e, edges}];
  degree = incidence
];

finite[vv_] := degree . vv === {-1, -1, -1, -1, -4, -4, -4, -4} &&
  Max[-checklist[[All, 1]] . vv - checklist[[All, 2]]] <= 0;

prepare[g_] := Module[{q = normal[g], vv, key},
  init[];
  vv = vector[q];
  If[! VectorQ[vv, IntegerQ] || Times @@ (vars^vv) =!= q || ! finite[vv], Return[$Failed]];
  key = canonical[vv][[1]];
  If[! KeyExistsQ[db, key], Return[$Failed]];
  <|"Graph" -> q, "Powers" -> vv, "ParentID" -> First[db[key]]|>
];

child[q_, parent_] := Module[{vv = vector[q], key, order, j, ref, p, mapped, ratio, coeff, uv, c},
  If[! finite[vv], Return[$Failed]];
  {key, order} = canonical[vv];
  If[! KeyExistsQ[db, key], Return[$Failed]];
  {j, ref} = db[key];
  If[j === parent, Return[$Failed]];
  p = order[[Ordering[ref]]];
  mapped = move[denom * graphs[[j]], p];
  ratio = denom * q / mapped;
  coeff = Global`u^vector[ratio][[1]] * Global`v^vector[ratio][[3]];
  If[Cancel[ratio / (coeff /. cross)] =!= 1, Return[$Failed]];
  uv = move[{Global`u, Global`v} /. cross, p];
  c = SelectFirst[Keys[charts], Function[tag, uv === (charts[tag] /. cross)]];
  If[! StringQ[c], Return[$Failed]];
  <|"BasisID" -> j, "Chart" -> c, "Factor" -> coeff, "Permutation" -> p, "Graph" -> q|>
];

choices[{m_, n_}] := Module[{a, b, c, e},
  {a, b, c, e} = Join[ed[m], ed[n]];
  With[{dist = Function[{i, j}, Apply[Global`x, Sort[{i, j}]]]},
    {1, dist[a, c]*dist[b, e]/(edge[m]*edge[n]), dist[a, e]*dist[b, c]/(edge[m]*edge[n])}]
];

(* Catalysts with both ends external may be inserted and cancelled freely.
   For products, every occurrence of a loop edge consumes a numerator copy. *)
recipeQ[r_, powers_, op_] := Module[{avail, ok, valid},
  avail = AssociationThread[(FromDigits /@ edges) -> powers];
  valid[p_] := MatchQ[p, {_Integer, _Integer}] && AllTrue[p, KeyExistsQ[avail, #] &] &&
    DuplicateFreeQ[Flatten[ed /@ p]] && AnyTrue[p, Last[ed[#]] > 4 &];
  ok[seq_] := AllTrue[Normal[Counts[Flatten[seq]]],
    Function[rule, Last[ed[First[rule]]] <= 4 || avail[First[rule]] >= Last[rule]]];
  ListQ[r] && r =!= {} && AllTrue[r, valid] &&
    Switch[op, "Product", ok[r], "Additive", AllTrue[r, ok[{#}] &], _, False]
];

make[src_, r_, op_, lookup_] := Module[
  {g = src["Graph"], scales, n, local, res, words, rows, terms, rebuild, j, distance},
  If[! recipeQ[r, src["Powers"], op], Return[$Failed]];
  scales = choices /@ r;
  n = Length[r];
  local = 1 - #[[2]] - #[[3]] & /@ scales;
  res = g * If[op === "Product", Times @@ local, 1 + Total[local - 1]];
  words = If[op === "Product", Rest[Tuples[Range[0, 2], n]],
    Flatten[Table[b * UnitVector[n, j], {j, n}, {b, 2}], 1]];
  rows = Table[
    Module[{q = g * Times @@ MapThread[Part[#1, 1 + #2] &, {scales, w}], hit, sgn},
      hit = lookup[q];
      sgn = (-1)^(1 + Count[w, 1 | 2]);
      If[hit === $Failed, Nothing, Join[hit, <|"Branch" -> w, "Sign" -> sgn, "Multiplier" -> sgn * hit["Factor"]|>]]
    ],
    {w, words}];
  If[Length[rows] =!= Length[words], Return[$Failed]];
  rebuild = res + Total[(#["Sign"] * #["Graph"] &) /@ rows];
  If[Together[(g - rebuild) /. Global`x -> distance] =!= 0, Return[$Failed]];
  terms = Map[
    Function[group, {First[group]["BasisID"], First[group]["Chart"], Together[Total[Lookup[group, "Multiplier"]]]}],
    GatherBy[rows, {#["BasisID"], #["Chart"]} &]
  ];
  <|
    "ParentID" -> src["ParentID"],
    "Recipe" -> r,
    "Operation" -> op,
    "Remainder" -> res,
    "Children" -> rows,
    "Terms" -> Select[terms, Last[#] =!= 0 &],
    "IdentityVerified" -> True
  |>
];

Options[Global`LSNumeratorSplit] = {"Operation" -> "Product"};
Global`LSNumeratorSplit[g_, r_, OptionsPattern[]] := Catch[
  Module[{src = prepare[g]},
    If[src === $Failed, Return[$Failed]];
    make[src, r, OptionValue["Operation"], Function[q, child[q, src["ParentID"]]]]
  ],
  "badBasis"
];

Options[Global`LSNumeratorSplits] = {"MaxPairs" -> 1, "Operation" -> "Product"};
Global`LSNumeratorSplits[g_, OptionsPattern[]] := Catch[
  Module[{src = prepare[g], lim = OptionValue["MaxPairs"], op = OptionValue["Operation"],
          nums, partners, pairs, lookup, groups, level, max, adjoin},
    If[src === $Failed || ! IntegerQ[lim] || lim < 1 || ! MemberQ[{"Product", "Additive"}, op],
      Return[$Failed]
    ];
    nums = FromDigits /@ Select[Pick[edges, Positive /@ src["Powers"]], Last[#] > 4 &];
    partners = FromDigits /@ Subsets[ext, {2}];
    pairs = Select[Join[Subsets[nums, {2}], Tuples[{nums, partners}]], DuplicateFreeQ[Flatten[ed /@ #]] &];
    lookup[q_] := lookup[q] = child[q, src["ParentID"]];
    If[pairs === {}, Return[{}]];
    If[op === "Product",
      (* Build multisets incrementally. Prune exhausted factors before expanding
         any product into its 3^n branches. *)
      max = Min[lim, Total[Max[0, #] & /@ src["Powers"]]];
      level = {{}};
      groups = {};
      adjoin[w_] := Select[Table[Append[w, i], {i, If[w === {}, 1, Last[w]], Length[pairs]}],
        recipeQ[pairs[[#]], src["Powers"], op] &];
      Do[
        level = Join @@ (adjoin /@ level);
        If[level === {}, Break[]];
        groups = Join[groups, (pairs[[#]] & /@ level)];
      , {max}],
      groups = Subsets[pairs, {1, Min[lim, Length[pairs]]}]
    ];
    DeleteCases[make[src, #, op, lookup] & /@ groups, $Failed]
  ],
  "badBasis"
];

Options[Global`LSIntegratedSplit] = Normal@Association@Join[
  {
    "Completion" -> "Full",
    "Passes" -> {False, True},
    "TimeBudget6D" -> 26,
    "Case1TimeLimit" -> 18,
    "MaxWeightDrop" -> 3
  },
  Options[Global`LeadingSingularityIntegrated],
  {
    "Operation" -> "Product",
    "Reports" -> <||>,
    "RemainderReport" -> Automatic,
    "CloseUnderParentSymmetry" -> False
  }
];

Global`LSIntegratedSplit[g_, r_, opts : OptionsPattern[]] := Module[
  {s, input = OptionValue["Reports"], pass, fetch, reports, terms, joined,
   parent, ids, base = OptionValue["RemainderReport"], useParent,
   closeSym = TrueQ[OptionValue["CloseUnderParentSymmetry"]], composeOpts},
  If[DownValues[Global`LSIntegratedCompose] === {} &&
     FileExistsQ[FileNameJoin[{root, "LeadingSingularityIntegrated.wl"}]],
    Get[FileNameJoin[{root, "LeadingSingularityIntegrated.wl"}]]
  ];
  If[DownValues[Global`LSIntegratedCompose] === {}, Return[$Failed]];
  s = Global`LSNumeratorSplit[g, r, "Operation" -> OptionValue["Operation"]];
  If[s === $Failed || ! AssociationQ[input], Return[$Failed]];
  parent = s["ParentID"];
  If[normal[g] =!= graphs[[parent]], Return[$Failed]];
  pass = FilterRules[{opts}, Options[Global`LeadingSingularityIntegrated]];
  fetch[j_] := If[KeyExistsQ[input, j], input[j],
    Global`LeadingSingularityIntegrated[graphs[[j]], Sequence @@ pass]];
  useParent = (base === Automatic);
  ids = DeleteDuplicates[First /@ s["Terms"]];
  If[useParent, PrependTo[ids, parent], If[! AssociationQ[base], Return[$Failed]]];
  reports = AssociationMap[fetch, ids];
  If[! AllTrue[Values[reports], AssociationQ], Return[$Failed]];
  terms = MapAt[reports[#] &, #, 1] & /@ s["Terms"];
  If[useParent, base = reports[parent]];
  composeOpts = FilterRules[
    Join[{"CloseUnderParentSymmetry" -> closeSym, "ParentGraph" -> graphs[[parent]]}, {opts}],
    Options[Global`LSIntegratedCompose]
  ];
  joined = If[composeOpts === {},
    Global`LSIntegratedCompose[base, terms],
    Global`LSIntegratedCompose[base, terms, Sequence @@ composeOpts]
  ];
  If[joined === $Failed, Return[$Failed]];
  Join[joined, <|
    "Split" -> s,
    "Reports" -> reports,
    "RemainderReport" -> base,
    "CompositionStatus" -> If[useParent,
      "VerifiedGraphIdentityWithParentTrialForRemainder",
      "VerifiedGraphIdentityWithSuppliedRemainderTrial"]
  |>]
];

(* ========================================================================= *)
(*  Structural Split Ranking (LSRankNumeratorSplits)                         *)
(* ========================================================================= *)

coreSurvCache = <||>;

hasSurvivingCore[cid_Integer] := Module[{audit},
  init[];
  If[KeyExistsQ[coreSurvCache, cid], Return[coreSurvCache[cid]]];
  audit = Global`LSCoreSubgraphAudit[graphs[[cid]]];
  coreSurvCache[cid] = AnyTrue[Values[audit], #["TotalSurviving"] > 0 &]
];

isMinimalCore[cid_Integer] := Module[{vv},
  init[];
  vv = vector[graphs[[cid]]];
  loopNumDeg[vv] === 0 && hasSurvivingCore[cid]
];

rankSplitList[splits_List, parentID_Integer] := Module[
  {parentHasCore, parentNumDeg, scored},
  init[];
  If[splits === {}, Return[{}]];
  parentHasCore = hasSurvivingCore[parentID];
  parentNumDeg = loopNumDeg[vector[graphs[[parentID]]]];
  scored = Map[
    Function[s,
      Module[{childIDs, cCores, coreFree, coreIso, hasMinCore, isTwoNum, maxChildDeg, score},
        childIDs = DeleteDuplicates[First /@ s["Terms"]];
        If[childIDs === {}, childIDs = DeleteDuplicates[#["BasisID"] & /@ s["Children"]]];
        cCores = hasSurvivingCore /@ childIDs;
        coreFree = AllTrue[cCores, ! # &];
        coreIso = AnyTrue[cCores, # &] && AnyTrue[cCores, ! # &];
        hasMinCore = AnyTrue[childIDs, isMinimalCore];
        isTwoNum = AllTrue[s["Recipe"], AllTrue[#, Last[ed[#]] > 4 &] &];
        maxChildDeg = Max[loopNumDeg[vector[graphs[[#]]]] & /@ childIDs];
        score =
          If[hasMinCore, 4, 0] +
          If[isTwoNum, 3, 0] +
          Which[
            parentHasCore && coreFree, 2,
            coreIso, 1,
            True, 0
          ] +
          2 * (parentNumDeg - maxChildDeg);
        Join[s, <|
          "Score" -> score,
          "CoreFreeChildren" -> coreFree,
          "CoreIsolating" -> coreIso,
          "HasMinimalCoreChild" -> hasMinCore,
          "IsTwoNumerator" -> isTwoNum,
          "MaxChildNumDeg" -> maxChildDeg
        |>]
      ]
    ],
    splits
  ];
  SortBy[scored, {- #["Score"], #["MaxChildNumDeg"], Length[#["Terms"]]} &]
];

Options[Global`LSRankNumeratorSplits] = Options[Global`LSNumeratorSplits];
Global`LSRankNumeratorSplits[splits_List, OptionsPattern[]] := Catch[
  If[splits === {}, Return[{}]];
  If[! AllTrue[splits, AssociationQ] || ! KeyExistsQ[First[splits], "ParentID"], Return[$Failed]];
  rankSplitList[splits, First[splits]["ParentID"]],
  "badBasis"
];
Global`LSRankNumeratorSplits[g_, opts : OptionsPattern[]] := Catch[
  Module[{src = prepare[g], splits},
    If[src === $Failed, Return[$Failed]];
    splits = Global`LSNumeratorSplits[g, opts];
    If[splits === $Failed, Return[$Failed]];
    rankSplitList[splits, src["ParentID"]]
  ],
  "badBasis"
];

(* ========================================================================= *)
(*  Reverse Parent-Split Lookup (LSParentSplits)                             *)
(* ========================================================================= *)

initParentSplits[] := Module[{byChild = <||>, sp, cids},
  If[AssociationQ[parentSplitCache], Return[]];
  init[];
  Do[
    sp = Global`LSNumeratorSplits[graphs[[i]], "MaxPairs" -> 1, "Operation" -> "Product"];
    If[ListQ[sp],
      Do[
        cids = DeleteDuplicates[First /@ s["Terms"]];
        Do[
          byChild[cid] = Append[Lookup[byChild, cid, {}], s];
        , {cid, cids}];
      , {s, sp}];
    ];
  , {i, Length[graphs]}];
  parentSplitCache = byChild;
];

Options[Global`LSParentSplits] = {};
Global`LSParentSplits[id_Integer, OptionsPattern[]] := Module[{},
  init[];
  If[id < 1 || id > Length[graphs], Return[$Failed]];
  initParentSplits[];
  Lookup[parentSplitCache, id, {}]
];
Global`LSParentSplits[g_, OptionsPattern[]] := Module[{bm},
  init[];
  bm = Global`LSBasisMatch[g];
  If[! TrueQ[bm["Matched"]] || bm["LoopOrder"] =!= 4, Return[$Failed]];
  initParentSplits[];
  Lookup[parentSplitCache, bm["BasisID"], {}]
];

End[];
