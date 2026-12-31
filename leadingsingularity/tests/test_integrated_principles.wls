(* Standalone verification suite for LeadingSingularityIntegrated.wl:
   1. Exact algebraic identities, rational rank, period isolation, API guards, 412 shared-pin checks.
   2. Live witness checks (Codex witnesses + Rules 1-5 + DivergentDiagnostic + Complete mode).
   3. LSIntegratedSplit with CloseUnderParentSymmetry on I361 {{58, 12}}.
   4. LeadingSingularityAnalyze end-to-end schema check on I355. *)
$HistoryLength = 0;

testDir = DirectoryName[ExpandFileName[$InputFileName]];
pkgDir = DirectoryName[testDir];
Get[FileNameJoin[{pkgDir, "LeadingSingularityIntegrated.wl"}]];

passCount = 0;
failCount = 0;
assert[cond_, label_String] := If[TrueQ[cond],
  passCount++; Print["  [PASS] ", label],
  failCount++; Print["  [FAIL] ", label]
];

toZ[f_] := Together[f /. {u -> z zz, v -> (1 - z) (1 - zz), d -> z - zz}];
dd[f_] := (f[z] - f[zz])/d;
contains[fs_List, f_] := LSIntegratedPrivate`contained[fs, {f}] =!= {};

Print["=== Section 1: Exact Algebraic Identities & API Guards ==="];

assert[toZ[dd[Function[q, 1/(1 - q)]] - 1/v] === 0, "Divided difference: v endpoint"];
assert[toZ[dd[Function[q, -1/q]] - 1/u] === 0, "Divided difference: u endpoint"];
assert[toZ[dd[Identity] - 1] === 0, "Divided difference: constant"];
assert[Expand[dd[Function[q, A[q] B[q]]] - dd[A] B[z] - A[zz] dd[B]] === 0,
  "Divided difference: product identity"];
assert[toZ[d^2 - (1 + u - v)^2 + 4 u] === 0, "Gram determinant identity"];
assert[toZ[z/d^2 - (1 + u - v)/(2 d^2) - 1/(2 d)] === 0, "Bilinear reduction identity"];
assert[Together[D[b D[a/(a - b), b], b] - a (a + b)/(a - b)^3] === 0, "Euler derivative identity"];
assert[Together[1/(z (1 - z)) - 1/z - 1/(1 - z)] === 0, "Mixed-endpoint partial-fraction identity"];

(* Algebraic I33 radicand collapse-wall verification across all 6 crossing charts *)
assert[LSIntegratedPrivate`i33CollapseWall["id"] === u - v &&
  LSIntegratedPrivate`i33CollapseWall["W"] === u - v &&
  LSIntegratedPrivate`i33CollapseWall["C"] === v - 1 &&
  LSIntegratedPrivate`i33CollapseWall["WC"] === v - 1 &&
  LSIntegratedPrivate`i33CollapseWall["S"] === u - 1 &&
  LSIntegratedPrivate`i33CollapseWall["SC"] === u - 1,
  "Algebraic I33 radicand collapse-wall derivation across all 6 charts"];

(* Period isolation, rational projection, endpoint split, API guards *)
dummy = 1/(x[1, 5] x[2, 6] x[3, 7] x[4, 8]);
raw = <|0 -> {1/d}, 2 -> {1/v}, 3 -> {Sqrt[u]}|>;
rep = <|
  "PrefactorsByWeightDrop" -> raw,
  "BootstrapPrefactorsByWeightDrop" -> Append[raw, 3 -> {Sqrt[u], u^3}],
  "BootstrapPeriodOnlyAdditions" -> <|3 -> {u^3}|>
|>;
p = LSIntegratedPrediction[dummy, rep];
assert[AssociationQ[p] && p["PrefactorsByWeightDrop"] === raw, "Untouched raw cuts"];
assert[!contains[Flatten[Values[KeyDrop[raw, 3]]], 1/((1 - z) d)], "Unsplit scalar before prediction"];
bare = p["IntegratedBarePrefactorsByWeightDrop"];
assert[contains[bare[2], 1/((1 - z) d)] && contains[bare[2], 1/((1 - zz) d)],
  "Endpoint split at drop 2"];
assert[!contains[bare[3], u^3] && contains[p["IntegratedPrefactorsByWeightDrop"][3], u^3],
  "Strict period isolation between bare and full"];
assert[contains[Lookup[p["IntegratedPeriodOnlyAdditions"], 3, {}], u^3],
  "IntegratedPeriodOnlyAdditions tracks strictly period-only directions"];
assert[FreeQ[bare, Sqrt[u]], "Rational projection strips algebraic square roots"];

(* Accepts LeadingSingularitiesExtended / minimal Repaired-style reports without Bootstrap keys *)
repMinimal = <|"Status" -> "Success", "PrefactorsByWeightDrop" -> raw|>;
pMin = LSIntegratedPrediction[dummy, repMinimal];
assert[AssociationQ[pMin] && contains[pMin["IntegratedBarePrefactorsByWeightDrop"][2], 1/((1 - z) d)],
  "Accepts minimal cut report without explicit Bootstrap keys"];

(* Completion -> Complete accepted on dummy *)
pComp = LSIntegratedPrediction[dummy, rep, "Completion" -> "Complete"];
assert[AssociationQ[pComp] && pComp["IntegratedEvidence"]["Mode"] === "Complete",
  "Completion -> Complete mode accepted cleanly"];

(* API error guards *)
assert[LSIntegratedPrediction[dummy, <||>] === $Failed, "Malformed empty report -> $Failed"];
assert[LSIntegratedPrediction[dummy, <|"Status" -> "Failed", "PrefactorsByWeightDrop" -> raw|>] === $Failed,
  "Failed report -> $Failed"];
assert[LSIntegratedCompose[p, {{p, "bad", 1}}] === $Failed, "Bad chart -> $Failed"];
assert[LSIntegratedCompose[p, {{p, "C", Sqrt[u]}}] === $Failed, "Nonrational multiplier -> $Failed"];
assert[LSIntegratedPrediction[dummy, rep, "Completion" -> "bad"] === $Failed, "Unknown Completion mode -> $Failed"];
assert[LSIntegratedPrediction[dummy, rep, "IncludeDivergentDiagnostic" -> "yes"] === $Failed,
  "Invalid IncludeDivergentDiagnostic -> $Failed"];

(* 412 shared-pin consistency against LSBootstrapPrediction *)
basis4 = Get[FileNameJoin[{pkgDir, "fourloopint.m"}]];
If[DownValues[Global`LSBootstrapPrediction] =!= {},
  sharedMatch = AllTrue[basis4, Function[g,
    Sort[LSBootstrapPrediction[g, <||>]["BootstrapEvidence"]["SharedPinNumerators"]] ===
    Sort[LSIntegratedPrivate`sharedPairs[g, Range[5, 8]]]
  ]];
  assert[sharedMatch, "All 412 four-loop graphs agree on SharedPinNumerators"];
];

Print["=== Section 2: Live Witness Checks (Codex Witnesses + Rules 1-5) ==="];

(* Codex's 4 live witnesses: I196, I251, I227, I156 *)
codexWitnesses = {
  {196, 2, -4 z/((z - 1) (z - zz)), "DividedDifference"},
  {251, 2, 6 u/d^2, "Gram"},
  {227, 0, u (u + v)/(d (u - v)^3), "EulerJet"},
  {156, 1, 1/(d (v - 1)), "ReflectedPins"}
};
Do[
  Module[{id = w[[1]], k = w[[2]], target = w[[3]], label = w[[4]], pred, vals},
    pred = LeadingSingularityIntegrated[basis4[[id]]];
    vals = Lookup[pred["IntegratedBarePrefactorsByWeightDrop"], k, {}];
    assert[AssociationQ[pred] && Length[pred["CutReports"]] === 2 && contains[vals, target],
      "Codex witness I" <> ToString[id] <> " (drop " <> ToString[k] <> ", " <> label <> ")"];
    If[id === 196,
      Module[{predDiv = LSIntegratedPrediction[basis4[[196]], pred["CutReports"], "IncludeDivergentDiagnostic" -> True]},
        assert[predDiv["IntegratedBarePrefactorsByWeightDrop"] === pred["IntegratedBarePrefactorsByWeightDrop"],
          "IncludeDivergentDiagnostic -> True does not touch finite graph I196"];
      ];
    ];
    ClearSystemCache[];
  ],
  {w, codexWitnesses}
];

(* Rule 1: Gram trigger fix on I20 (with IncludeDivergentDiagnostic -> False) *)
p20 = LeadingSingularityIntegrated[basis4[[20]], "IncludeDivergentDiagnostic" -> False];
assert[AssociationQ[p20] &&
  contains[Lookup[p20["IntegratedBarePrefactorsByWeightDrop"], 2, {}], 3 u/d^2] &&
  contains[Lookup[p20["IntegratedBarePrefactorsByWeightDrop"], 2, {}], 3 v/d^2] &&
  contains[Lookup[p20["IntegratedBarePrefactorsByWeightDrop"], 2, {}], (1 + d - u - v)/d^2] &&
  contains[Lookup[p20["IntegratedBarePrefactorsByWeightDrop"], 3, {}], -6/d],
  "Rule 1 (Gram trigger fix): I20 closes W5 and W6 with IncludeDivergentDiagnostic -> False"];

(* DivergentDiagnostic on I4 (only when IncludeDivergentDiagnostic -> True) *)
p4Off = LeadingSingularityIntegrated[basis4[[4]], "IncludeDivergentDiagnostic" -> False];
p4On = LSIntegratedPrediction[basis4[[4]], p4Off["CutReports"], "IncludeDivergentDiagnostic" -> True];
assert[contains[Lookup[p4On["IntegratedBarePrefactorsByWeightDrop"], 2, {}], 1/d] &&
  contains[Lookup[p4On["IntegratedBarePrefactorsByWeightDrop"], 3, {}], 1/d],
  "IncludeDivergentDiagnostic -> True closes regulated I4 (1/d across drops 0..3)"];
ClearSystemCache[];

(* Rule 2: WallTransverse on I191 *)
p191 = LeadingSingularityIntegrated[basis4[[191]]];
assert[AssociationQ[p191] &&
  contains[Lookup[p191["IntegratedBarePrefactorsByWeightDrop"], 1, {}], (u + u^2 + v - 2 u v + v^2)/(u - v)^2],
  "Rule 2 (WallTransverse): I191 closes W7 transverse quadratic-wall numerator"];
ClearSystemCache[];

(* Rule 3: GramPowerDescent on I258 (Full) + TwoBox4ExtGram (Complete) *)
p258 = LeadingSingularityIntegrated[basis4[[258]]];
p258Comp = LSIntegratedPrediction[basis4[[258]], p258["CutReports"], "Completion" -> "Complete"];
assert[AssociationQ[p258] &&
  contains[Lookup[p258["IntegratedBarePrefactorsByWeightDrop"], 1, {}], u v/d^3] &&
  contains[Lookup[p258["IntegratedBarePrefactorsByWeightDrop"], 1, {}],
    u (2 - 3 u + u^2 - 3 v - 2 u v + v^2)/d^3],
  "Rule 3 (GramPowerDescent): I258 closes W7 /d^3 span"];
assert[contains[Lookup[p258Comp["IntegratedBarePrefactorsByWeightDrop"], 2, {}], u (-1 + u - v)/d^2],
  "Complete mode (TwoBox4ExtGram): I258 closes W6 u(-1+u-v)/d^2"];
ClearSystemCache[];

(* Rule 4: Pinch3LInheritance / BoxDel3LInheritance on I63, I286 + MixedEndpointPole on I329 *)
p63 = LeadingSingularityIntegrated[basis4[[63]]];
assert[AssociationQ[p63] &&
  contains[Lookup[p63["IntegratedBarePrefactorsByWeightDrop"], 1, {}], 1/(d (v - 1))],
  "Rule 4 (3L inheritance): I63 closes W7 1/(d(v-1))"];
ClearSystemCache[];

p286 = LeadingSingularityIntegrated[basis4[[286]]];
assert[AssociationQ[p286] &&
  contains[Lookup[p286["IntegratedBarePrefactorsByWeightDrop"], 0, {}], u/(d (v - 1))],
  "Rule 4 (BoxDel3LInheritance 3L#13): I286 closes W8 u/(d(v-1))"];
ClearSystemCache[];

p329 = LeadingSingularityIntegrated[basis4[[329]]];
assert[AssociationQ[p329] &&
  AllTrue[{1, 2, 3}, Function[k,
    contains[Lookup[p329["IntegratedBarePrefactorsByWeightDrop"], k, {}], 1/u] &&
    contains[Lookup[p329["IntegratedBarePrefactorsByWeightDrop"], k, {}], (-1 + d - u + v)/(d u)] &&
    contains[Lookup[p329["IntegratedBarePrefactorsByWeightDrop"], k, {}], (1 + d - u - v)/(d u)]
  ]],
  "Rule 4 / MixedEndpointPole: I329 closes all 6 grades across drops 1, 2, 3"];
ClearSystemCache[];

(* Rule 5: AlgebraicWallEulerJet on I249 *)
p249 = LeadingSingularityIntegrated[basis4[[249]]];
assert[AssociationQ[p249] &&
  contains[Lookup[p249["IntegratedBarePrefactorsByWeightDrop"], 0, {}],
    -((-1 + 2 v + u v - v^2 + u v^2)/(d (-1 + v)^3))] &&
  contains[Lookup[p249["IntegratedBarePrefactorsByWeightDrop"], 1, {}], v/(-1 + v)^2] &&
  contains[Lookup[p249["IntegratedBarePrefactorsByWeightDrop"], 1, {}], (u v)/(d (-1 + v)^2)] &&
  contains[Lookup[p249["IntegratedBarePrefactorsByWeightDrop"], 2, {}], (-1 + v)^(-1)] &&
  contains[Lookup[p249["IntegratedBarePrefactorsByWeightDrop"], 2, {}], u/(d (-1 + v))],
  "Rule 5 (AlgebraicWallEulerJet): I249 closes W8, W7, W6 cubic-wall pole tower"];
ClearSystemCache[];

Print["=== Section 3: LSIntegratedSplit + CloseUnderParentSymmetry on I361 ==="];
If[DownValues[Global`LSIntegratedSplit] =!= {},
  split361 = LSIntegratedSplit[basis4[[361]], {{58, 12}},
    "CloseUnderParentSymmetry" -> True, "TimeBudget6D" -> 26, "Case1TimeLimit" -> 18];
  w8Targets361 = {
    (u (1 + v))/(d^2 (-1 + v)),
    ((1 + u) v)/(d^2 (-1 + u)),
    (u + v)/(d^2 (u - v))
  };
  assert[AssociationQ[split361] && TrueQ[split361["ParentSymmetryClosed"]] &&
    AllTrue[w8Targets361, contains[Lookup[split361["ComposedBarePrefactorsByWeightDrop"], 0, {}], #] &],
    "I361 {{58, 12}} -> 2 I284 with CloseUnderParentSymmetry closes all 3/3 missing W=8 sectors"];
  ClearSystemCache[],
  Print["  [SKIP] NumeratorSplits.wl not loaded; skipping LSIntegratedSplit check."]
];

Print["=== Section 4: LeadingSingularityAnalyze End-to-End Schema Check on I355 ==="];
an355 = LeadingSingularityAnalyze[basis4[[355]], "Profile" -> "Fast", "TimeLimit" -> 20];
reqAnalyzeKeys = {
  "Status", "Summary", "Profile", "Engine", "Timing",
  "InnerStructure", "RawCuts", "IntegratedPrefactors", "CutReports"
};
assert[AssociationQ[an355] && AllTrue[reqAnalyzeKeys, KeyExistsQ[an355, #] &],
  "LeadingSingularityAnalyze[I355] returns all 9 required top-level schema keys"];
assert[an355["Status"] === "Success" && StringQ[an355["Summary"]] &&
  an355["Profile"] === "Fast" && AssociationQ[an355["Timing"]] &&
  AssociationQ[an355["InnerStructure"]] && AssociationQ[an355["RawCuts"]] &&
  AssociationQ[an355["IntegratedPrefactors"]] && ListQ[an355["CutReports"]],
  "LeadingSingularityAnalyze[I355] fields have valid types and Status == Success"];
assert[TrueQ[an355["InnerStructure"]["PowerCounting"]["IsFinite4D"]] &&
  Length[Lookup[an355["InnerStructure"], "Splits", {}]] > 0,
  "LeadingSingularityAnalyze[I355] InnerStructure reports Finite4D=True and non-empty Splits"];

Print["=== Integrated Principles Summary: ", passCount, " passed, ", failCount, " failed ==="];
If[failCount > 0, Exit[1]];
Exit[0];
