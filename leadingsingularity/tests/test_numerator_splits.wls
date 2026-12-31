(* Standalone test suite for NumeratorSplits.wl *)
$HistoryLength = 0;

testDir = DirectoryName[ExpandFileName[$InputFileName]];
pkgDir = ParentDirectory[testDir];

Get[FileNameJoin[{pkgDir, "LeadingSingularityIntegrated.wl"}]];
Get[FileNameJoin[{pkgDir, "NumeratorSplits.wl"}]];

basis = Get[FileNameJoin[{pkgDir, "fourloopint.m"}]];

nPass = 0;
nFail = 0;
require[q_, tag_String] := If[TrueQ[q],
  nPass++,
  nFail++;
  Print["  [FAIL] ", tag];
];

Print["=== Testing NumeratorSplits.wl ==="];

(* ------------------------------------------------------------------------- *)
(* 1. Core numerator-splitting checks (single, multiplicity, invalid,        *)
(*    additive, repeated factors, products, LSIntegratedSplit)               *)
(* ------------------------------------------------------------------------- *)
sample = LSNumeratorSplit[basis[[324]], {{16, 25}}];
require[AssociationQ[sample] && TrueQ[sample["IdentityVerified"]] &&
        Sort[sample["Terms"]] === Sort[{{253, "id", 1}, {63, "id", 1}}],
  "I324 single split {{16,25}} -> I253(id) + I63(id)"];

require[LSNumeratorSplit[basis[[284]], {{58, 67}}]["Terms"] === {{158, "id", 2}},
  "I284 multiplicity split {{58,67}} -> 2 I158(id)"];

require[LSNumeratorSplit[basis[[355]], {{18, 57}, {57, 34}}] === $Failed,
  "reject used numerator twice in Product"];
require[LSNumeratorSplit[basis[[355]], {{18, 17}}] === $Failed,
  "reject pair with shared endpoint"];
require[LSNumeratorSplit[basis[[355]], {{18, 67}}] === $Failed,
  "reject denominator edge used as numerator"];
require[LSNumeratorSplits[basis[[1]]] === {},
  "scalar integral I1 has zero splits"];
require[LSNumeratorSplits[2 * basis[[1]]] === $Failed,
  "reject non-unit normalized graph 2*I1"];

crossed = LSNumeratorSplit[basis[[355]], {{18, 57}, {57, 34}}, "Operation" -> "Additive"];
require[Sort[crossed["Terms"]] === Sort[{{231, "SC", 1/v}, {90, "SC", 1}, {349, "C", 1/u}, {228, "S", 1/u}}],
  "I355 additive split {{18,57},{57,34}}"];
require[MemberQ[Lookup[LSNumeratorSplits[basis[[355]], "Operation" -> "Additive", "MaxPairs" -> 2], "Recipe"], crossed["Recipe"]],
  "I355 additive split discovered automatically with MaxPairs->2"];

rep = LSNumeratorSplit[basis[[288]], {{17, 56}, {17, 56}}];
require[Length[rep["Children"]] === 8 && Sort[rep["Terms"]] === Sort[{{191, "id", 2}, {14, "W", -2}}],
  "I288 repeated factor split {{17,56},{17,56}} -> 2 I191(id) - 2 I14(W)"];
require[MemberQ[Lookup[LSNumeratorSplits[basis[[288]], "MaxPairs" -> 2], "Recipe"], rep["Recipe"]],
  "I288 repeated split discovered automatically with MaxPairs->2"];

two = LSNumeratorSplit[basis[[359]], {{58, 12}, {67, 12}}];
require[Length[two["Children"]] === 8 && Sort[Lookup[two["Children"], "Sign"]] === {-1, -1, -1, -1, 1, 1, 1, 1},
  "I359 2-pair product split {{58,12},{67,12}}"];
require[MemberQ[Lookup[LSNumeratorSplits[basis[[359]], "MaxPairs" -> 2], "Recipe"], two["Recipe"]],
  "I359 2-pair product discovered automatically with MaxPairs->2"];

(* LSIntegratedSplit stub & CloseUnderParentSymmetry option test *)
emptyRep = <|"IntegratedBarePrefactorsByWeightDrop" -> <||>, "IntegratedPrefactorsByWeightDrop" -> <||>|>;
stubRep = <|"IntegratedBarePrefactorsByWeightDrop" -> <|0 -> {1/d}|>, "IntegratedPrefactorsByWeightDrop" -> <|0 -> {1/d}|>|>;
separate = LSIntegratedSplit[basis[[324]], {{16, 25}}, "RemainderReport" -> emptyRep, "Reports" -> <|253 -> stubRep, 63 -> stubRep|>];
require[AssociationQ[separate] && Keys[separate["Reports"]] === {253, 63} &&
        Length[separate["ComposedBarePrefactorsByWeightDrop"][0]] === 1,
  "LSIntegratedSplit with supplied remainder and child stubs"];

(* CloseUnderParentSymmetry on I284 (ExtSymOrder > 1): asymmetric stub 1/(d*u) closes under parent symmetry *)
stubAsym = <|"IntegratedBarePrefactorsByWeightDrop" -> <|0 -> {1/(d*u)}|>, "IntegratedPrefactorsByWeightDrop" -> <|0 -> {1/(d*u)}|>|>;
sepNoSym = LSIntegratedSplit[basis[[284]], {{58, 67}}, "RemainderReport" -> emptyRep,
  "Reports" -> <|158 -> stubAsym|>, "CloseUnderParentSymmetry" -> False];
sepSym = LSIntegratedSplit[basis[[284]], {{58, 67}}, "RemainderReport" -> emptyRep,
  "Reports" -> <|158 -> stubAsym|>, "CloseUnderParentSymmetry" -> True];
require[AssociationQ[sepNoSym] && AssociationQ[sepSym] &&
        sepNoSym["ParentSymmetryClosed"] === False &&
        sepSym["ParentSymmetryClosed"] === True &&
        Length[sepSym["ComposedBarePrefactorsByWeightDrop"][0]] >= Length[sepNoSym["ComposedBarePrefactorsByWeightDrop"][0]],
  "LSIntegratedSplit forwards CloseUnderParentSymmetry to LSIntegratedCompose"];

Print["  [1/4] Core split & LSIntegratedSplit checks done."];

(* ------------------------------------------------------------------------- *)
(* 2. Full 412-basis single-pair statistics (330 finite, 258 splittable,     *)
(*    1,303 total single-pair splits)                                        *)
(* ------------------------------------------------------------------------- *)
nEligible = 0;
nSplittable = 0;
nSinglePairs = 0;
Do[
  Module[{sp = LSNumeratorSplits[basis[[i]]]},
    If[sp =!= $Failed,
      nEligible++;
      If[Length[sp] > 0, nSplittable++];
      nSinglePairs += Length[sp];
    ];
  ];
, {i, Length[basis]}];

require[nEligible === 330, "412-basis scan: 330 finite eligible parents (got " <> ToString[nEligible] <> ")"];
require[nSplittable === 258, "412-basis scan: 258 splittable parents (got " <> ToString[nSplittable] <> ")"];
require[nSinglePairs === 1303, "412-basis scan: 1,303 verified single-pair splits (got " <> ToString[nSinglePairs] <> ")"];

Print["  [2/4] 412-basis single-pair statistics verified: ",
      nEligible, " finite / ", nSplittable, " splittable / ", nSinglePairs, " single pairs."];

(* ------------------------------------------------------------------------- *)
(* 3. LSRankNumeratorSplits on 8 benchmark integrals                         *)
(* ------------------------------------------------------------------------- *)
benchIDs = {213, 324, 302, 286, 258, 259, 247, 274};
reqKeys = {"Score", "CoreFreeChildren", "CoreIsolating", "HasMinimalCoreChild", "IsTwoNumerator", "MaxChildNumDeg"};

Do[
  Module[{rk = LSRankNumeratorSplits[basis[[idx]]], scores},
    require[ListQ[rk] && Length[rk] >= 1, "LSRankNumeratorSplits[I" <> ToString[idx] <> "] non-empty"];
    require[AllTrue[rk, Function[s, AllTrue[reqKeys, KeyExistsQ[s, #] &]]],
      "LSRankNumeratorSplits[I" <> ToString[idx] <> "] has all required scoring keys"];
    scores = #["Score"] & /@ rk;
    require[OrderedQ[Reverse[scores]],
      "LSRankNumeratorSplits[I" <> ToString[idx] <> "] sorted descending by Score"];
    require[First[rk]["IsTwoNumerator"] === True,
      "LSRankNumeratorSplits[I" <> ToString[idx] <> "] top split is 2-numerator non-catalytic"];
  ];
, {idx, benchIDs}];

(* Detailed top-3 structural assertions on the 8 benchmarks *)
rk213 = LSRankNumeratorSplits[basis[[213]]];
require[First[rk213]["Recipe"] === {{16, 25}} && First[rk213]["Score"] === 10 &&
        First[rk213]["HasMinimalCoreChild"] === True && First[rk213]["CoreIsolating"] === True,
  "I213 #1 split {{16,25}} isolates minimal elliptic core I29 (Score=10)"];

(* Also verify list-argument overload of LSRankNumeratorSplits *)
require[LSRankNumeratorSplits[LSNumeratorSplits[basis[[213]]]] === rk213,
  "LSRankNumeratorSplits[splitsList] matches LSRankNumeratorSplits[graph]"];

rk324 = LSRankNumeratorSplits[basis[[324]]];
require[SubsetQ[Take[#["Recipe"] & /@ rk324, 3], {{{16, 37}}, {{25, 37}}, {{16, 25}}}],
  "I324 top-3 ranked splits are {{16,37}}, {{25,37}}, {{16,25}}"];

rk302 = LSRankNumeratorSplits[basis[[302]]];
require[First[rk302]["CoreFreeChildren"] === True && First[rk302]["Score"] === 9 &&
        SubsetQ[Take[#["Recipe"] & /@ rk302, 2], {{{16, 37}}, {{25, 37}}}],
  "I302 top-2 ranked splits are core-free 2-numerator drops (Score=9)"];

rk286 = LSRankNumeratorSplits[basis[[286]]];
require[First[rk286]["Recipe"] === {{16, 25}} && First[rk286]["Score"] === 7 &&
        Sort[First /@ First[rk286]["Terms"]] === {170, 213},
  "I286 #1 split {{16,25}} -> I213 + I170 (Score=7)"];

rk258 = LSRankNumeratorSplits[basis[[258]]];
require[First[rk258]["Recipe"] === {{15, 67}} && First[rk258]["CoreFreeChildren"] === True &&
        First[rk258]["Terms"] === {{46, "W", 2}},
  "I258 #1 split {{15,67}} -> 2 I46(W) (core-free)"];

rk259 = LSRankNumeratorSplits[basis[[259]]];
require[First[rk259]["Recipe"] === {{17, 56}} && First[rk259]["CoreFreeChildren"] === True &&
        Sort[First /@ First[rk259]["Terms"]] === {46, 51},
  "I259 #1 split {{17,56}} -> I46(W) + I51(W) (core-free)"];

rk247 = LSRankNumeratorSplits[basis[[247]]];
require[First[rk247]["Recipe"] === {{16, 57}} && First[rk247]["CoreFreeChildren"] === True,
  "I247 #1 split {{16,57}} is core-free 2-numerator split"];

rk274 = LSRankNumeratorSplits[basis[[274]]];
require[First[rk274]["Recipe"] === {{16, 25}} && First[rk274]["CoreIsolating"] === True &&
        First[rk274]["Score"] === 8,
  "I274 #1 split {{16,25}} is core-isolating (Score=8)"];

Print["  [3/4] LSRankNumeratorSplits benchmark checks done."];

(* ------------------------------------------------------------------------- *)
(* 4. LSParentSplits reverse lookup                                          *)
(* ------------------------------------------------------------------------- *)
ps254 = LSParentSplits[basis[[254]]];
require[ListQ[ps254] && Length[ps254] === 4,
  "LSParentSplits[I254] finds 4 parent single-pair splits"];
require[AnyTrue[ps254, #["ParentID"] === 285 && #["Recipe"] === {{56, 12}} && #["Terms"] === {{254, "id", 2}} &],
  "LSParentSplits[I254] finds I285 recipe {{56,12}} -> 2 I254(id)"];
require[LSParentSplits[254] === ps254,
  "LSParentSplits[254] integer overload matches graph lookup"];
require[LSParentSplits[LSRelabelExternal[basis[[254]], {1, 4, 3, 2}]["Expr"]] === ps254,
  "LSParentSplits matches relabeled chart of I254 canonically"];

Print["  [4/4] LSParentSplits checks done."];

Print["\nNumeratorSplits test summary: ", nPass, " passed, ", nFail, " failed."];
If[nFail > 0, Exit[1], Exit[0]];
