(* Standalone test suite for InnerStructure.wl *)
$HistoryLength = 0;

testDir = DirectoryName[ExpandFileName[$InputFileName]];
pkgDir = ParentDirectory[testDir];

Get[FileNameJoin[{pkgDir, "InnerStructure.wl"}]];

ints3 = Get[FileNameJoin[{pkgDir, "threeloopint.m"}]];
basis4 = Get[FileNameJoin[{pkgDir, "fourloopint.m"}]];

nPass = 0;
nFail = 0;
assert[cond_, label_String] := If[TrueQ[cond],
  nPass++,
  nFail++;
  Print["  [FAIL] ", label];
];

Print["=== Testing InnerStructure.wl ==="];

(* ------------------------------------------------------------------------- *)
(* 1. LSPowerCounting (3L, 4L, divergent, bad weight, PolyNum)               *)
(* ------------------------------------------------------------------------- *)
pc3 = LSPowerCounting /@ ints3;
assert[AllTrue[pc3, TrueQ[#["ConformalWeightOK"]] && TrueQ[#["IsFinite4D"]] && #["LoopOrder"] === 3 &],
  "3L power counting: all 15/15 finite & conformal"];

pc4 = LSPowerCounting /@ basis4;
assert[Count[pc4, _?(TrueQ[#["ConformalWeightOK"]] &)] === 412,
  "4L power counting: all 412/412 conformal weights OK"];
assert[Count[pc4, _?(TrueQ[#["IsFinite4D"]] &)] === 330,
  "4L power counting: exactly 330/412 finite in 4D"];
assert[Count[pc4, _?(!TrueQ[#["IsFinite4D"]] && Length[#["ViolatingSubsets"]] >= 1 &)] === 82,
  "4L power counting: exactly 82/412 divergent with violating subsets"];

(* Bad conformal weight *)
assert[!TrueQ[LSPowerCounting[x[1, 2] * basis4[[1]]]["ConformalWeightOK"]],
  "LSPowerCounting rejects wrong conformal weight"];

(* PolyNum power counting: finite difference numerator *)
polyRem324 = basis4[[324]] * (1 - x[1, 2]*x[5, 6]/(x[1, 6]*x[2, 5]) - x[1, 5]*x[2, 6]/(x[1, 6]*x[2, 5]));
pcPoly = LSPowerCounting[Cancel[polyRem324]];
assert[TrueQ[pcPoly["ConformalWeightOK"]] && TrueQ[pcPoly["IsFinite4D"]] && TrueQ[pcPoly["IsPolyNum"]],
  "LSPowerCounting handles finite PolyNum split remainder"];

Print["  [1/8] LSPowerCounting checks done."];

(* ------------------------------------------------------------------------- *)
(* 2. LSBasisMatch (3L & 4L canonical matching, permutations, PolyNum)       *)
(* ------------------------------------------------------------------------- *)
bm3All = LSBasisMatch /@ ints3;
assert[AllTrue[Range[15],
  bm3All[[#]]["Matched"] === True && bm3All[[#]]["LoopOrder"] === 3 &&
  bm3All[[#]]["BasisID"] === # && bm3All[[#]]["Chart"] === "id" && bm3All[[#]]["Factor"] === 1 &],
  "LSBasisMatch matches all 15 3-loop basis graphs"];

(* 3-cycle permutation on 3L#5 *)
g3Perm = LSRelabelExternal[ints3[[5]], {2, 3, 1, 4}]["Expr"];
bm3Perm = LSBasisMatch[g3Perm];
assert[bm3Perm["Matched"] === True && bm3Perm["LoopOrder"] === 3 &&
       bm3Perm["BasisID"] === 5 && bm3Perm["Chart"] === "WC" && bm3Perm["Factor"] === 1/u,
  "LSBasisMatch 3-cycle on 3L#5 gives BasisID=5, Chart=WC, Factor=1/u"];

(* Spot-check + full 412 4L basis matching *)
bm4All = LSBasisMatch /@ basis4;
assert[AllTrue[Range[412],
  bm4All[[#]]["Matched"] === True && bm4All[[#]]["LoopOrder"] === 4 &&
  bm4All[[#]]["BasisID"] === # && bm4All[[#]]["Chart"] === "id" && bm4All[[#]]["Factor"] === 1 &],
  "LSBasisMatch matches all 412 4-loop basis graphs"];

g4Perm = LSRelabelExternal[basis4[[324]], {1, 4, 3, 2}]["Expr"];
bm4Perm = LSBasisMatch[g4Perm];
assert[bm4Perm["Matched"] === True && bm4Perm["BasisID"] === 324 && bm4Perm["Chart"] === "W",
  "LSBasisMatch relabeled I324 gives BasisID=324, Chart=W"];

assert[LSBasisMatch[Cancel[polyRem324]]["Matched"] === False,
  "LSBasisMatch returns Matched->False for PolyNum"];
assert[LSBasisMatch[1/(x[1, 5]*x[2, 5]*x[3, 5]*x[4, 5])]["Matched"] === False,
  "LSBasisMatch returns Matched->False for 1-loop box"];

Print["  [2/8] LSBasisMatch checks done."];

(* ------------------------------------------------------------------------- *)
(* 3. LSFactorizedComponents (33/412)                                        *)
(* ------------------------------------------------------------------------- *)
fac4 = LSFactorizedComponents /@ basis4;
assert[Count[fac4, _?(TrueQ[#["IsFactorized"]] &)] === 33,
  "LSFactorizedComponents finds exactly 33/412 factorized graphs"];
assert[fac4[[2]]["IsFactorized"] === False && fac4[[2]]["NumComponents"] === 1,
  "I2 is connected (not factorized)"];
assert[AllTrue[Select[fac4, TrueQ[#["IsFactorized"]] &], #["NumComponents"] >= 2 && Total[Length /@ #["Components"]] === 4 &],
  "All 33 factorized graphs partition the 4 loop vertices into >=2 components"];

Print["  [3/8] LSFactorizedComponents checks done."];

(* ------------------------------------------------------------------------- *)
(* 4. LSExternalSymmetries, LSRelabelExternal, LSPullbackUVD, LSPullbackChart*)
(* ------------------------------------------------------------------------- *)
sym2 = LSExternalSymmetries[basis4[[2]]];
assert[sym2["ExtSymOrder"] === 6 && Length[sym2["MinimalS3FrameCosets"]] === 1 &&
       AllTrue[sym2["ExtSymmetries"], KeyExistsQ[#, "Chart"] && KeyExistsQ[#, "Mobius"] && KeyExistsQ[#, "Ratio"] &],
  "I2 has full S3 external symmetry (ExtSymOrder=6, 1 coset)"];

sym33 = LSExternalSymmetries[basis4[[33]]];
assert[sym33["ExtSymOrder"] === 1 && Length[sym33["MinimalS3FrameCosets"]] === 6,
  "I33 has trivial external symmetry (ExtSymOrder=1, 6 cosets)"];

sym26 = LSExternalSymmetries[basis4[[26]]];
assert[sym26["ExtSymOrder"] === 2 && Length[sym26["MinimalS3FrameCosets"]] === 3 &&
       Sort[#["Chart"] & /@ sym26["ExtSymmetries"]] === Sort[{"C", "id"}],
  "I26 has ExtSymOrder=2 with charts {C, id} and 3 cosets"];

sym29 = LSExternalSymmetries[basis4[[29]]];
assert[sym29["ExtSymOrder"] === 2 && Length[sym29["MinimalS3FrameCosets"]] === 3 &&
       Sort[#["Chart"] & /@ sym29["ExtSymmetries"]] === Sort[{"S", "id"}],
  "I29 has ExtSymOrder=2 with charts {S, id} and 3 cosets"];

sym361 = LSExternalSymmetries[basis4[[361]]];
assert[sym361["ExtSymOrder"] === 6 && Length[sym361["MinimalS3FrameCosets"]] === 1 && sym361["LoopAutomorphismOrder"] >= 1,
  "I361 has ExtSymOrder=6, 1 coset, positive LoopAutomorphismOrder"];

(* PolyNum external symmetries *)
symPolyBase = LSExternalSymmetries[basis4[[2]]];
(* Symmetric PolyNum on I2 denominator *)
gPolySym = (x[1, 5]*x[2, 6]*x[3, 7]*x[4, 8] + x[1, 8]*x[2, 7]*x[3, 6]*x[4, 5]) * basis4[[2]];
symPolySym = LSExternalSymmetries[gPolySym];
assert[symPolySym["ExtSymOrder"] >= 2 && AllTrue[symPolySym["ExtSymmetries"], KeyExistsQ[#, "Chart"] &],
  "LSExternalSymmetries handles symmetric PolyNum"];

(* Symmetry-breaking PolyNum on I2 denominator: only fixes 1,2 vs 3,4? Use fully asymmetric sum *)
gPolyAsym = (x[1, 5] + 2*x[2, 6] + 3*x[3, 7]) * basis4[[2]];
symPolyAsym = LSExternalSymmetries[gPolyAsym];
assert[symPolyAsym["ExtSymOrder"] === 1 && Length[symPolyAsym["MinimalS3FrameCosets"]] === 6,
  "LSExternalSymmetries breaks symmetry cleanly on asymmetric PolyNum"];

(* Exact pullback checks on 3-cycle *)
riWC = LSRelabelExternal[1, {3, 1, 2, 4}];
assert[riWC["Chart"] === "WC" && riWC["Ratio"] === 1/u,
  "LSRelabelExternal 3-cycle {3,1,2,4} has Chart=WC, Ratio=1/u"];
pb1 = LSPullbackUVD[u/(d*(v - 1)), riWC];
pb2 = LSPullbackChart[u/(d*(v - 1)), "WC", 1/u];
assert[Factor[pb1 - v/(d*(u - 1))] === 0 || Factor[pb1 + v/(d*(u - 1))] === 0,
  "LSPullbackUVD pulls u/(d*(v-1)) under WC to v/(d*(u-1))"];
assert[pb1 === pb2,
  "LSPullbackChart agrees identically with LSPullbackUVD"];

Print["  [4/8] LSExternalSymmetries & pullback checks done."];

(* ------------------------------------------------------------------------- *)
(* 5. LS3LPinchAudit (I63, I249, I274, I286, I329, I248 + sharedPairs 412)   *)
(* ------------------------------------------------------------------------- *)
pa63 = LS3LPinchAudit[basis4[[63]]];
assert[pa63["Pinch3L"] === {4, 5, 14} && pa63["BoxDel3L"] === {4, 10} &&
       pa63["All3LParents"] === {4, 5, 10, 14} && pa63["WeightDrop3L"] === {4, 14},
  "LS3LPinchAudit[I63] exact parent IDs and weight drops"];
assert[AnyTrue[pa63["ParentsWithCharts"], #["Basis3LID"] === 10 && #["Source"] === "BoxDel" && MemberQ[#["W6Prefactors"], 1/(d*(-1 + v))] &],
  "LS3LPinchAudit[I63] pulls back 3L#10 W6 1/(d*(v-1))"];

pa249 = LS3LPinchAudit[basis4[[249]]];
assert[pa249["Pinch3L"] === {10, 13} && pa249["BoxDel3L"] === {3, 13} &&
       pa249["All3LParents"] === {3, 10, 13} && pa249["WeightDrop3L"] === {13},
  "LS3LPinchAudit[I249] exact parent IDs and weight drops"];
assert[AnyTrue[pa249["ParentsWithCharts"], #["Basis3LID"] === 10 && #["Chart"] === "WC" && MemberQ[#["W6Prefactors"], u/(d*(-1 + u))] &],
  "LS3LPinchAudit[I249] pulls back 3L#10 in WC to u/(d*(u-1))"];
assert[AnyTrue[pa249["ParentsWithCharts"], #["Basis3LID"] === 13 && #["Chart"] === "id" && MemberQ[#["W6Prefactors"], u/(d*(-1 + v))] &],
  "LS3LPinchAudit[I249] pulls back 3L#13 in id to u/(d*(v-1))"];

pa274 = LS3LPinchAudit[basis4[[274]]];
assert[pa274["Pinch3L"] === {13} && pa274["BoxDel3L"] === {10, 13} &&
       pa274["All3LParents"] === {10, 13} && pa274["WeightDrop3L"] === {13},
  "LS3LPinchAudit[I274] exact parent IDs and weight drops"];

pa286 = LS3LPinchAudit[basis4[[286]]];
assert[pa286["Pinch3L"] === {} && pa286["BoxDel3L"] === {13} &&
       pa286["All3LParents"] === {13} && pa286["WeightDrop3L"] === {13},
  "LS3LPinchAudit[I286] exact BoxDel 3L#13 parent"];

pa329 = LS3LPinchAudit[basis4[[329]]];
assert[pa329["Pinch3L"] === {15} && pa329["WeightDrop3L"] === {15} &&
       pa329["SharedPinNumerators"] === {{5, 6}},
  "LS3LPinchAudit[I329] finds 3L#15 pinch and SharedPinNumerators={{5,6}}"];
assert[Length[First[pa329["ParentsWithCharts"]]["W6Prefactors"]] === 7 &&
       First[pa329["ParentsWithCharts"]]["W5Prefactors"] === {1/d},
  "LS3LPinchAudit[I329] pulls back full 7-dim 3L#15 W6 and W5={1/d}"];

(* 2-loop shared-3-pin ladder contraction check *)
assert[LS3LPinchAudit[basis4[[248]]]["Has2LoopLadderContraction"] === True,
  "LS3LPinchAudit[I248] detects 2-loop shared-3-pin ladder contraction"];
assert[LS3LPinchAudit[basis4[[2]]]["Has2LoopLadderContraction"] === False,
  "LS3LPinchAudit[I2] has no 2-loop ladder contraction"];

Print["  [5/8] LS3LPinchAudit checks done."];

(* ------------------------------------------------------------------------- *)
(* 6. LS3PtSubgraphs                                                         *)
(* ------------------------------------------------------------------------- *)
s3p43 = LS3PtSubgraphs[basis4[[43]]];
assert[Length[s3p43["Conformal3Pt"]] >= 1 && Length[s3p43["HigherPoleMotifs"]] >= 1,
  "LS3PtSubgraphs[I43] finds conformal 3-point subgraph and higher-pole motif"];
s3p250 = LS3PtSubgraphs[basis4[[250]]];
assert[AnyTrue[s3p250["HigherPoleMotifs"], StringStartsQ[#, "MotifB"] &],
  "LS3PtSubgraphs[I250] detects MotifB"];

Print["  [6/8] LS3PtSubgraphs checks done."];

(* ------------------------------------------------------------------------- *)
(* 7. LSCoreSubgraphAudit (412-basis Twin-Pair Theorem verification!)         *)
(* ------------------------------------------------------------------------- *)
c26Self = LSCoreSubgraphAudit[basis4[[26]]][26];
c29Self = LSCoreSubgraphAudit[basis4[[29]]][29];
c33Self = LSCoreSubgraphAudit[basis4[[33]]][33];
c34Self = LSCoreSubgraphAudit[basis4[[34]]][34];

assert[c26Self["Kind"] === "Elliptic" && c26Self["TwinPairs"] === {} &&
       Keys[c26Self["Orbits"]] === {"C/id"} && c26Self["SurvivingCharts"] === {"id", "C"},
  "Core I26 self-audit: Elliptic, TwinPairs={}, Orbit=C/id, SurvivingCharts={id,C}"];
assert[c29Self["Kind"] === "Elliptic" && c29Self["TwinPairs"] === {{5, 6}, {7, 8}} &&
       Keys[c29Self["Orbits"]] === {"S/id"} && c29Self["SurvivingCharts"] === {"id", "S"},
  "Core I29 self-audit: Elliptic, TwinPairs={{5,6},{7,8}}, Orbit=S/id"];
assert[c33Self["Kind"] === "AlgebraicOneFold" && c33Self["TwinPairs"] === {} &&
       Keys[c33Self["Orbits"]] === {"id"} && c33Self["SurvivingCharts"] === {"id"},
  "Core I33 self-audit: AlgebraicOneFold, TwinPairs={}, Orbit=id"];
assert[c34Self["Kind"] === "AlgebraicOneFold" && c34Self["TwinPairs"] === {{7, 8}} &&
       Keys[c34Self["Orbits"]] === {"S/id"} && c34Self["SurvivingCharts"] === {"id", "S"},
  "Core I34 self-audit: AlgebraicOneFold, TwinPairs={{7,8}}, Orbit=S/id"];

(* Full 412-basis core audit *)
survByCore = <|26 -> {}, 29 -> {}, 33 -> {}, 34 -> {}|>;
killedAllByCore = <|26 -> {}, 29 -> {}, 33 -> {}, 34 -> {}|>;
allCoreAudits = Table[LSCoreSubgraphAudit[basis4[[i]]], {i, Length[basis4]}];

Do[
  Module[{aud = allCoreAudits[[i]]},
    Do[
      If[KeyExistsQ[aud, cid],
        If[aud[cid]["TotalSurviving"] > 0, AppendTo[survByCore[cid], i]];
        If[TrueQ[aud[cid]["AllEmbeddingsKilledByNumerator"]], AppendTo[killedAllByCore[cid], i]];
      ];
    , {cid, {26, 29, 33, 34}}];
  ];
, {i, Length[basis4]}];

assert[Length[survByCore[26]] === 60 && Length[killedAllByCore[26]] === 0,
  "412-basis Twin-Pair theorem: I26 surviving = 60, killed = 0"];
assert[Length[survByCore[29]] === 13 && Length[killedAllByCore[29]] === 19,
  "412-basis Twin-Pair theorem: I29 surviving = 13, all-killed = 19"];
assert[Length[survByCore[33]] === 52 && Length[killedAllByCore[33]] === 0,
  "412-basis Twin-Pair theorem: I33 surviving = 52, killed = 0"];
assert[Length[survByCore[34]] === 21 && Length[killedAllByCore[34]] === 6,
  "412-basis Twin-Pair theorem: I34 surviving = 21, all-killed = 6"];

(* Specific audited kills & special surviving cases *)
i29NamedKilled = {154, 156, 234, 253, 260, 284, 308, 343, 359, 361};
assert[SubsetQ[killedAllByCore[29], i29NamedKilled],
  "I29 Twin-Pair kill catches all 10 named killed integrals {154,156,234,253,260,284,308,343,359,361}"];
assert[AllTrue[i29NamedKilled,
  allCoreAudits[[#]][29]["TotalSurviving"] === 0 &&
  allCoreAudits[[#]][29]["KilledByTwinNum"] === allCoreAudits[[#]][29]["TotalEmbeddings"] &&
  AllTrue[allCoreAudits[[#]][29]["Embeddings"], #["KillReason"] === "TwinPairNumerator" &] &],
  "All 10 named I29-killed integrals have KillReason=TwinPairNumerator on every embedding"];

i34NamedKilled = {129, 252, 311, 350};
assert[SubsetQ[killedAllByCore[34], i34NamedKilled],
  "I34 Twin-Pair kill catches all 4 named killed integrals {129,252,311,350}"];

(* I297 & I361 specific checks *)
aud297 = allCoreAudits[[297]];
assert[KeyExistsQ[aud297, 33] && aud297[33]["SurvivingCharts"] === {"C"} &&
       KeyExistsQ[aud297, 26] && Keys[aud297[26]["Orbits"]] === {"S/WC"} &&
       KeyExistsQ[aud297, 29] && Keys[aud297[29]["Orbits"]] === {"S/id"},
  "I297 has surviving I33(C), I26(S/WC), I29(S/id)"];

aud361 = allCoreAudits[[361]];
assert[KeyExistsQ[aud361, 33] && aud361[33]["SurvivingCharts"] === {"id", "W", "C", "S", "WC", "SC"} &&
       KeyExistsQ[aud361, 29] && aud361[29]["AllEmbeddingsKilledByNumerator"] === True &&
       KeyExistsQ[aud361, 26] && aud361[26]["SurvivingCharts"] === {"id", "W", "C", "S", "WC", "SC"},
  "I361 has surviving I33 on all 6 charts, surviving I26 on all 6 charts, and I29 100% killed"];

(* PolyNum Twin-Pair coincidence kill vs non-kill *)
g29PolyKill = (x[1, 5] - x[1, 6]) * basis4[[29]];
aud29Kill = LSCoreSubgraphAudit[g29PolyKill];
assert[KeyExistsQ[aud29Kill, 29] && aud29Kill[29]["AllEmbeddingsKilledByNumerator"] === True,
  "PolyNum vanishing on twin coincidence (y5=y6) kills I29 cut"];

g29PolyLive = (x[1, 5] + x[1, 6]) * basis4[[29]];
aud29Live = LSCoreSubgraphAudit[g29PolyLive];
assert[KeyExistsQ[aud29Live, 29] && aud29Live[29]["AllEmbeddingsKilledByNumerator"] === False &&
       aud29Live[29]["TotalSurviving"] > 0,
  "PolyNum non-vanishing on twin coincidence preserves I29 cut"];

Print["  [7/8] LSCoreSubgraphAudit (412-basis Twin-Pair theorem) checks done."];

(* ------------------------------------------------------------------------- *)
(* 8. LSInnerStructure unified summary                                       *)
(* ------------------------------------------------------------------------- *)
in297 = LSInnerStructure[basis4[[297]]];
assert[in297["BasisMatch"]["BasisID"] === 297 &&
       in297["HasSurvivingEllipticCore"] === True &&
       in297["HasSurvivingAlgebraicCore"] === True &&
       in297["SurvivingCoreIDs"] === {26, 29, 33} &&
       in297["KilledCoreIDs"] === {},
  "LSInnerStructure[I297] unified summary consistent"];

in361 = LSInnerStructure[basis4[[361]]];
assert[in361["SurvivingCoreIDs"] === {26, 33} && in361["KilledCoreIDs"] === {29} &&
       in361["ExternalSymmetries"]["ExtSymOrder"] === 6,
  "LSInnerStructure[I361] distinguishes surviving {26,33} from killed {29}"];

(* Optional IncludeSplits after loading NumeratorSplits.wl *)
Get[FileNameJoin[{pkgDir, "NumeratorSplits.wl"}]];
in324WithSplits = LSInnerStructure[basis4[[324]], "IncludeSplits" -> True];
assert[ListQ[in324WithSplits["Splits"]] && Length[in324WithSplits["Splits"]] === 8,
  "LSInnerStructure[I324, IncludeSplits->True] attaches all 8 single-pair splits"];

Print["  [8/8] LSInnerStructure unified summary checks done."];

Print["\nInnerStructure test summary: ", nPass, " passed, ", nFail, " failed."];
Print["  412-basis surviving core counts: I26=", Length[survByCore[26]],
      ", I29=", Length[survByCore[29]], ", I33=", Length[survByCore[33]], ", I34=", Length[survByCore[34]]];
Print["  412-basis all-killed core counts: I26=", Length[killedAllByCore[26]],
      ", I29=", Length[killedAllByCore[29]], ", I33=", Length[killedAllByCore[33]], ", I34=", Length[killedAllByCore[34]]];

If[nFail > 0, Exit[1], Exit[0]];
