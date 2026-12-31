(* Backwards-compatibility & zero-regression test suite for LeadingSingularity.wl
   and LeadingSingularityIntegrated.wl. Standalone: uses $InputFileName only. *)
$HistoryLength = 0;

testDir = DirectoryName[ExpandFileName[$InputFileName]];
pkgDir = DirectoryName[testDir];

passCount = 0;
failCount = 0;
assert[cond_, label_String] := If[TrueQ[cond],
  passCount++; Print["  [PASS] ", label],
  failCount++; Print["  [FAIL] ", label]
];

Print["=== Phase 1: Classic LeadingSingularity.wl standalone checks ==="];
Get[FileNameJoin[{pkgDir, "LeadingSingularity.wl"}]];

ints3 = Get[FileNameJoin[{pkgDir, "threeloopint.m"}]];
ints4 = Get[FileNameJoin[{pkgDir, "fourloopint.m"}]];
assert[Length[ints3] === 15, "threeloopint.m has 15 integrands"];
assert[Length[ints4] === 412, "fourloopint.m has 412 integrands"];

(* Exact summary_3L.wl normalization contract *)
norm3L[res_] := Sort@DeleteDuplicates@Table[
  Module[{norm = Factor[val * V2[x[1, 3]] * V2[x[2, 4]]]},
    If[MatchQ[norm, Times[-1, ___]], norm = -norm];
    If[Head[norm] === Times && Head[norm[[1]]] === Integer && norm[[1]] < 0, norm = -norm];
    norm
  ], {val, res}
];

dExpr = Sqrt[1 - 2*u + u^2 - 2*v - 2*u*v + v^2];
d2Expr = 1 - 2*u + u^2 - 2*v - 2*u*v + v^2;

raw3L = Table[LeadingSingularities[ints3[[j]], "Quiet" -> True], {j, 1, 15}];
norm3LAll = norm3L /@ raw3L;

assert[AllTrue[raw3L, ListQ[#] && FreeQ[#, $Failed | "Failed" | TimeConstraint | MemoryLimit] &],
  "All 15 3L LeadingSingularities return clean Lists"];
assert[AllTrue[norm3LAll, FreeQ[#, V2] &],
  "All 15 3L results normalize cleanly under V2[x[1,3]]*V2[x[2,4]] (summary_3L.wl contract)"];
assert[AllTrue[{1, 4, 7}, norm3LAll[[#]] === {} &],
  "3L #1, #4, #7 have Weight0 == {} (weight drop)"];
assert[AllTrue[{2, 3, 9, 11, 14}, norm3LAll[[#]] === {1/dExpr} &],
  "3L #2, #3, #9, #11, #14 match {1/d}"];
assert[norm3LAll[[5]] === {u/((-1 + v)*dExpr)}, "3L #5 matches u/((v-1) d)"];
assert[norm3LAll[[6]] === {v/d2Expr}, "3L #6 matches v/d^2"];
assert[norm3LAll[[8]] === {v/d2Expr^(3/2)}, "3L #8 matches v/d^3"];
assert[Length[norm3LAll[[10]]] === 3, "3L #10 has 3 distinct LS"];
assert[Length[norm3LAll[[12]]] === 2, "3L #12 has 2 distinct LS"];
assert[norm3LAll[[13]] === Sort[{1/dExpr, u/((-1 + v)*dExpr)}],
  "3L #13 matches {1/d, u/((v-1) d)}"];
assert[Length[norm3LAll[[15]]] === 7, "3L #15 all-degree-5 solved with 7 distinct LS"];

(* LeadingSingularitiesExtended checks *)
ext13 = LeadingSingularitiesExtended[ints3[[13]], "Quiet" -> True];
assert[AssociationQ[ext13] && ListQ[ext13["Weight0"]] && Length[ext13["Weight0"]] === 2,
  "LeadingSingularitiesExtended[3L#13] returns classic Weight0 V2 list"];
assert[AssociationQ[ext13["PrefactorsByWeightDrop"]] &&
  LSBootstrapContainsQ[Lookup[ext13["PrefactorsByWeightDrop"], 0, {}], 1/d] &&
  LSBootstrapContainsQ[Lookup[ext13["PrefactorsByWeightDrop"], 0, {}], u/(d*(v - 1))],
  "LeadingSingularitiesExtended[3L#13] PrefactorsByWeightDrop[0] spans {1/d, u/(d(v-1))}"];

ext1 = LeadingSingularitiesExtended[ints3[[1]], "Quiet" -> True];
assert[AssociationQ[ext1] && ext1["Weight0"] === {} &&
  LSBootstrapContainsQ[Lookup[ext1["PrefactorsByWeightDrop"], 1, {}], 1/d],
  "LeadingSingularitiesExtended[3L#1] extracts DeltaW=1 derivative residue 1/d"];

(* All 15 original LeadingSingularityAssist keys + extended keys *)
orig15Keys = {
  "Status", "NumLeadingSingularities", "LeadingSingularities", "Summary",
  "LoopVariables", "SolvingOrder", "Milestones", "HasHigherPole",
  "HigherPoleUncancelled", "HigherPoleRecords", "HasPossibleElliptic",
  "EllipticCutInfo", "Warnings", "Info", "FullLog"
};
extAssistKeys = {
  "LeadingSingularitiesByWeightDrop", "PrefactorsByWeightDrop",
  "BootstrapPrefactorsByWeightDrop", "BootstrapPeriodOnlyAdditions",
  "WeightDropPrefactors", "MaxWeightDrop", "HasWeightDrop",
  "Degree5CutUsed", "Degree5Method", "HigherPoleMotifs",
  "AlgebraicLeadingSingularities", "EllipticChannels", "Timing"
};

assist13 = LeadingSingularityAssist[ints3[[13]]];
assist15 = LeadingSingularityAssist[ints3[[15]]];
assert[AllTrue[orig15Keys, KeyExistsQ[assist13, #] &],
  "LeadingSingularityAssist[3L#13] preserves all 15 original keys"];
assert[AllTrue[extAssistKeys, KeyExistsQ[assist13, #] &],
  "LeadingSingularityAssist[3L#13] exposes all extended keys"];
assert[assist13["Status"] === "Success" && assist13["NumLeadingSingularities"] === 2,
  "LeadingSingularityAssist[3L#13] reports Success with 2 LS"];
assert[assist15["Status"] === "Success" && assist15["NumLeadingSingularities"] === 7 &&
  TrueQ[assist15["Degree5CutUsed"]],
  "LeadingSingularityAssist[3L#15] reports Success with 7 LS and Degree5CutUsed=True"];

(* LSBootstrapContainsQ & 4-loop regression checks on I283 and I353 *)
r283 = LeadingSingularityAssist[ints4[[283]], "Complete" -> True, "MaxWeightDrop" -> 3];
assert[AssociationQ[r283] && r283["Status"] === "Success" &&
  LSBootstrapContainsQ[Lookup[r283["PrefactorsByWeightDrop"], 0, {}], v/d^2] &&
  LSBootstrapContainsQ[Lookup[r283["BootstrapPrefactorsByWeightDrop"], 1, {}], 1/d],
  "I283 classic Assist & LSBootstrapContainsQ checks pass"];

r353 = LeadingSingularityAssist[ints4[[353]], "Complete" -> True, "MaxWeightDrop" -> 3];
assert[AssociationQ[r353] && r353["Status"] === "Success" &&
  LSBootstrapContainsQ[Lookup[r353["BootstrapPrefactorsByWeightDrop"], 0, {}], -u/(d*(u - v))] &&
  LSBootstrapContainsQ[Lookup[r353["BootstrapPrefactorsByWeightDrop"], 1, {}], 1/(u - 1)^2] &&
  !LSBootstrapContainsQ[{1/d}, 1/u],
  "I353 classic Assist & LSBootstrapContainsQ checks pass"];

Print["=== Phase 2: Load LeadingSingularityIntegrated.wl & verify zero clobbering / pollution ==="];
globalBeforeIntegrated = Names["Global`*"];
Get[FileNameJoin[{pkgDir, "LeadingSingularityIntegrated.wl"}]];

(* Verify kinematic & graph symbols remain in Global` *)
assert[AllTrue[{"u", "v", "d", "z", "zz", "x"}, Context[#] === "Global`" &],
  "Kinematic & graph symbols {u,v,d,z,zz,x} remain in Global`"];

(* Verify zero leakage of private helpers into Global` and zero clobbering of Global`poly *)
privateNames = {
  "lsPoly", "ratQ", "reduceQ", "contained", "compact", "orderAt",
  "twinsQ", "sharedPairs", "augment", "mergeLists", "chartMap",
  "normReport", "i33CollapseWall", "applySym", "closeSpanUnderSyms", "root"
};
newGlobals = Complement[Names["Global`*"], globalBeforeIntegrated];
leaked = Intersection[newGlobals, privateNames];
assert[leaked === {} && DownValues[Global`poly] === {},
  "Zero LSIntegratedPrivate` helper leakage into Global` and Global`poly untouched (leaked=" <> ToString[leaked] <> ")"];

(* Verify classic functions give identical results after loading LeadingSingularityIntegrated.wl *)
assert[norm3L[LeadingSingularities[ints3[[13]], "Quiet" -> True]] === norm3LAll[[13]],
  "LeadingSingularities[3L#13] unchanged after loading LeadingSingularityIntegrated.wl"];
assert[norm3L[LeadingSingularities[ints3[[15]], "Quiet" -> True]] === norm3LAll[[15]],
  "LeadingSingularities[3L#15] unchanged after loading LeadingSingularityIntegrated.wl"];
assist13After = LeadingSingularityAssist[ints3[[13]]];
assert[AllTrue[orig15Keys, KeyExistsQ[assist13After, #] &] &&
  norm3L[assist13After["LeadingSingularities"]] === norm3L[assist13["LeadingSingularities"]],
  "LeadingSingularityAssist[3L#13] unchanged after loading LeadingSingularityIntegrated.wl"];
assert[LSBootstrapContainsQ[{1/d, 1/v}, (v + d)/(d*v)] && !LSBootstrapContainsQ[{1/d}, 1/u],
  "LSBootstrapContainsQ unchanged after loading LeadingSingularityIntegrated.wl"];

(* Verify 3-loop control gets ZERO added rank under LSIntegratedPrediction *)
pred3L13 = LSIntegratedPrediction[ints3[[13]], assist13];
assert[AssociationQ[pred3L13] && pred3L13["IntegratedAdditionsByWeightDrop"] === <||> &&
  pred3L13["IntegratedEvidence"]["Triggered"] === False,
  "3L control #13 gets zero added rank under LSIntegratedPrediction"];

Print["=== Backwards-Compatibility Summary: ", passCount, " passed, ", failCount, " failed ==="];
If[failCount > 0, Exit[1]];
Exit[0];
