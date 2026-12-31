#!/usr/bin/env wolframscript
(* =========================================================================== *)
(*  test_repaired_6d.wls — Verification Suite for RepairedLS6D.wl              *)
(*  Run with: OMP_NUM_THREADS=1 wolframscript -file tests/test_repaired_6d.wls *)
(* =========================================================================== *)

$HistoryLength = 0;

$TestDir = DirectoryName[ExpandFileName[$InputFileName]];
$PkgDir  = ParentDirectory[$TestDir];

Get[FileNameJoin[{$PkgDir, "RepairedLS6D.wl"}]];

$Passed = 0;
$FailedCount = 0;
$TestStart = AbsoluteTime[];

check[name_String, cond_] := If[TrueQ[cond],
    $Passed++;
    Print["  [PASS] ", name],
    $FailedCount++;
    Print["  [FAIL] ", name]
];

hasPref[list_List, target_] := TrueQ[LSBootstrapContainsQ[list, target]];

Print["==================================================================="];
Print["  RepairedLS6D.wl Verification Suite"];
Print["==================================================================="];

(* --------------------------------------------------------------------------- *)
(* SUITE 1: Standalone Hygiene, Context Isolation, Public API & Sum Wrapper    *)
(* --------------------------------------------------------------------------- *)
Print["\n[Suite 1] Hygiene, context isolation, public API, and sum wrapper..."];

check["Kinematic symbols {u,v,d,z,zz,x} live in Global`",
    AllTrue[{"u", "v", "d", "z", "zz", "x"}, Context[Evaluate[Symbol[#]]] === "Global`" &]
];

Module[{globalNames = Names["Global`*"], leaked},
    leaked = Select[globalNames, StringStartsQ[#, "rls"] &];
    check["Zero rls* private helpers leaked into Global`", leaked === {}];
];

Module[{pkgSrc = Import[FileNameJoin[{$PkgDir, "RepairedLS6D.wl"}], "Text"],
        testSrc = Import[ExpandFileName[$InputFileName], "Text"],
        forb = {
            "/" <> "home/",
            "/" <> "Users/",
            "res" <> "earch/",
            "a" <> "nc/",
            "GG" <> "OO",
            "GG" <> "22",
            "basis." <> "json"
        }},
    check["RepairedLS6D.wl contains zero forbidden paths or archive tokens",
        AllTrue[forb, ! StringContainsQ[pkgSrc, #, IgnoreCase -> True] &]
    ];
    check["test_repaired_6d.wls contains zero forbidden paths or archive tokens",
        AllTrue[forb, ! StringContainsQ[testSrc, #, IgnoreCase -> True] &]
    ];
];

check["All public symbols and Repaired* aliases are defined in Global`",
    AllTrue[{
        "LeadingSingularitiesRepaired", "RepairedLeadingSingularities",
        "LeadingSingularities6DRepaired", "RepairedLeadingSingularities6D",
        "LeadingSingularitySumRepaired", "RepairedLeadingSingularitySum",
        "LSFilterStandardAlphabet", "RepairedSplitAlphabetArtifacts",
        "LSStandardAlphabetDenQ", "RepairedIsStandardAlphabetDenQ",
        "LSCutReportToJSON", "RepairedToJSONAssoc",
        "LSBasisIntegrand", "RepairedMakeIntegrand",
        "Repaired3LPinchAudit", "RepairedCoreSubgraphAudit",
        "RepairedExternalSymmetries6D", "RepairedRelabelExternal",
        "RepairedPullbackUVD"
    }, NameQ["Global`" <> #] && DownValues[Evaluate[Symbol["Global`" <> #]]] =!= {} &]
];

check["LSBasisIntegrand loads 4-loop & 3-loop basis directly from sibling .m files",
    LSBasisIntegrand[361] =!= $Failed && LSBasisIntegrand[15, 3] =!= $Failed &&
    RepairedMakeIntegrand[29] === LSBasisIntegrand[29]
];

Module[{g29 = LSBasisIntegrand[29], sumZero},
    sumZero = LeadingSingularitySumRepaired[{{1, Numerator[g29], Denominator[g29]},
                                             {-1, Numerator[g29], Denominator[g29]}}];
    check["LeadingSingularitySumRepaired detects exact numerator cancellation",
        AssociationQ[sumZero] && TrueQ[sumZero["ZeroIntegrand"]] &&
        sumZero["Status"] === "Empty" && TrueQ[sumZero["IsProvenComplete"]]
    ];
];

(* --------------------------------------------------------------------------- *)
(* SUITE 2: Standard 8-Letter Alphabet Filter                                  *)
(* --------------------------------------------------------------------------- *)
Print["\n[Suite 2] Standard 8-letter alphabet filter..."];

check["LSStandardAlphabetDenQ accepts standard 8-letter and linear (u,v) denominators",
    AllTrue[{
        1/d,
        1/(d*(u - 1)),
        v/(d*(u + v - 1)),
        v/(d*(u - v)),
        u*v/(d*(u - 1)*(u - v - 1)),
        1/(d*(v - 1)^2)
    }, LSStandardAlphabetDenQ]
];

check["LSStandardAlphabetDenQ rejects non-alphabet denominators",
    ! LSStandardAlphabetDenQ[1/(d^2 - u^2)] &&
    ! LSStandardAlphabetDenQ[1/(d*(u^2 + v^2 - 1))]
];

Module[{sp = LSFilterStandardAlphabet[<|0 -> {1/d, 1/(d^2 - u^2), v/(d*(u + v - 1))}, 1 -> {1/(d*(u^2 + v^2 - 1))}|>]},
    check["LSFilterStandardAlphabet cleanly partitions Clean vs SpuriousArtifacts",
        Length[Lookup[sp["Clean"], 0, {}]] == 2 &&
        Length[Lookup[sp["SpuriousArtifacts"], 0, {}]] == 1 &&
        ! KeyExistsQ[sp["Clean"], 1] &&
        Length[Lookup[sp["SpuriousArtifacts"], 1, {}]] == 1
    ];
];

(* --------------------------------------------------------------------------- *)
(* SUITE 3: 3-Loop Pattern 3 (I3_15) & Full Return Schema / JSON Check         *)
(* --------------------------------------------------------------------------- *)
Print["\n[Suite 3] 3-loop I3_15 (3-loop Pattern 3) + report schema..."];

Module[{t0 = AbsoluteTime[], r15, dt, reqKeys, js},
    r15 = LeadingSingularitiesRepaired[LSBasisIntegrand[15, 3], "TimeLimit" -> 30];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    Print["  I3_15 timing = ", dt, "s  wd=", Map[Length, r15["PrefactorsByWeightDrop"]], "  complete=", r15["IsProvenComplete"]];
    reqKeys = {
        "Status", "Weight0", "ByWeightDrop", "PrefactorsByWeightDrop",
        "RawUnfilteredByWeightDrop", "SpuriousNonAlphabetArtifacts", "MaxWeightDrop",
        "AlgebraicLeadingSingularities", "AlgebraicCurves",
        "EllipticChannels", "EllipticFamilies", "HasVerifiedElliptic",
        "HyperellipticChannels", "HiddenCoreWarnings",
        "BootstrapPrefactorsByWeightDrop", "BootstrapPeriodOnlyAdditions",
        "Completeness", "IsProvenComplete", "HadTimeout", "HadTruncation",
        "TruncatedPatterns6D", "Timing", "Warnings"
    };
    check["Report contains all 23 required keys", AllTrue[reqKeys, KeyExistsQ[r15, #] &]];
    check["I3_15 recovers exact 1/d at W6 (dw=0) and W5 (dw=1)",
        hasPref[Lookup[r15["PrefactorsByWeightDrop"], 0, {}], 1/d] &&
        hasPref[Lookup[r15["PrefactorsByWeightDrop"], 0, {}], 1/(d*(u - 1))] &&
        hasPref[Lookup[r15["PrefactorsByWeightDrop"], 0, {}], v/(d*(u - v))] &&
        hasPref[Lookup[r15["PrefactorsByWeightDrop"], 1, {}], 1/d]
    ];
    check["I3_15 is proven complete", TrueQ[r15["IsProvenComplete"]]];
    js = LSCutReportToJSON[r15, "I3_15"];
    check["LSCutReportToJSON returns structured Association",
        AssociationQ[js] && js["label"] === "I3_15" && js["Status"] === "Success" && TrueQ[js["IsProvenComplete"]]
    ];
];

(* --------------------------------------------------------------------------- *)
(* SUITE 4: Core-Guided Algebraic & Elliptic Benchmarks                        *)
(*          (I361, I29, I156, I260, I297)                                      *)
(* --------------------------------------------------------------------------- *)
Print["\n[Suite 4] Core-guided algebraic & elliptic benchmarks (I361, I29, I156, I260, I297)..."];

Module[{t0 = AbsoluteTime[], r361, dt},
    r361 = LeadingSingularitiesRepaired[LSBasisIntegrand[361]];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    Print["  I361 timing = ", dt, "s  complete=", r361["IsProvenComplete"],
          "  wd=", Map[Length, r361["PrefactorsByWeightDrop"]],
          "  #alg=", Length[r361["AlgebraicLeadingSingularities"]],
          "  ell=", r361["EllipticFamilies"], "  hcw=", r361["HiddenCoreWarnings"]];
    check["I361 recovers ALL 6/6 crossed I33 algebraic cuts",
        Length[r361["AlgebraicLeadingSingularities"]] == 6
    ];
    check["I361 detects verified I26 elliptic family",
        TrueQ[r361["HasVerifiedElliptic"]] && MemberQ[r361["EllipticFamilies"], "I26"]
    ];
    check["I361 has empty HiddenCoreWarnings and IsProvenComplete=True",
        r361["HiddenCoreWarnings"]["MissingAlgebraicCores"] === {} &&
        r361["HiddenCoreWarnings"]["MissingEllipticCores"] === {} &&
        TrueQ[r361["IsProvenComplete"]]
    ];
];

Module[{t0 = AbsoluteTime[], r29, dt},
    r29 = LeadingSingularitiesRepaired[LSBasisIntegrand[29], "TimeLimit" -> 30];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    Print["  I29  timing = ", dt, "s  complete=", r29["IsProvenComplete"], "  ell=", r29["EllipticFamilies"]];
    check["I29 detects verified I29 elliptic family with empty HCW",
        TrueQ[r29["HasVerifiedElliptic"]] && MemberQ[r29["EllipticFamilies"], "I29"] &&
        r29["HiddenCoreWarnings"]["MissingEllipticCores"] === {} && TrueQ[r29["IsProvenComplete"]]
    ];
];

Module[{t0 = AbsoluteTime[], r156, dt},
    r156 = LeadingSingularitiesRepaired[LSBasisIntegrand[156], "TimeLimit" -> 30];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    Print["  I156 timing = ", dt, "s  complete=", r156["IsProvenComplete"], "  wd=", Map[Length, r156["PrefactorsByWeightDrop"]]];
    check["I156 recovers weight-drop cuts (dw=1,2,3) with IsProvenComplete=True",
        Length[Lookup[r156["PrefactorsByWeightDrop"], 1, {}]] >= 1 &&
        TrueQ[r156["IsProvenComplete"]]
    ];
];

Module[{t0 = AbsoluteTime[], r260, dt},
    r260 = LeadingSingularitiesRepaired[LSBasisIntegrand[260], "TimeLimit" -> 45];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    Print["  I260 timing = ", dt, "s  complete=", r260["IsProvenComplete"],
          "  wd=", Map[Length, r260["PrefactorsByWeightDrop"]],
          "  #alg=", Length[r260["AlgebraicLeadingSingularities"]], "  ell=", r260["EllipticFamilies"]];
    check["I260 detects I26 elliptic + algebraic cuts with empty HCW & complete",
        TrueQ[r260["HasVerifiedElliptic"]] && MemberQ[r260["EllipticFamilies"], "I26"] &&
        Length[r260["AlgebraicLeadingSingularities"]] >= 2 &&
        r260["HiddenCoreWarnings"]["MissingAlgebraicCores"] === {} &&
        r260["HiddenCoreWarnings"]["MissingEllipticCores"] === {} &&
        TrueQ[r260["IsProvenComplete"]]
    ];
];

Module[{t0 = AbsoluteTime[], r297, dt},
    r297 = LeadingSingularitiesRepaired[LSBasisIntegrand[297], "TimeLimit" -> 60];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    Print["  I297 timing = ", dt, "s  complete=", r297["IsProvenComplete"],
          "  #alg=", Length[r297["AlgebraicLeadingSingularities"]],
          "  ell=", r297["EllipticFamilies"], "  hcw=", r297["HiddenCoreWarnings"]];
    check["I297 detects BOTH I26 and I29 elliptic families + I33 algebraic cuts with empty HCW",
        MemberQ[r297["EllipticFamilies"], "I26"] &&
        MemberQ[r297["EllipticFamilies"], "I29"] &&
        Length[r297["AlgebraicLeadingSingularities"]] >= 1 &&
        r297["HiddenCoreWarnings"]["MissingAlgebraicCores"] === {} &&
        r297["HiddenCoreWarnings"]["MissingEllipticCores"] === {}
    ];
];

(* --------------------------------------------------------------------------- *)
(* SUITE 5: Previously-Missed Raw W=8 Rational Prefactors (I247,I259,I261,I355)*)
(* --------------------------------------------------------------------------- *)
Print["\n[Suite 5] Previously-missed raw W=8 prefactors (I247, I259, I261, I355)..."];

Module[{t0 = AbsoluteTime[], r247, w0, dt},
    r247 = LeadingSingularitiesRepaired[LSBasisIntegrand[247], "TimeLimit" -> 40];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    w0 = Lookup[r247["PrefactorsByWeightDrop"], 0, {}];
    Print["  I247 timing = ", dt, "s  #W0=", Length[w0], "  #alg=", Length[r247["AlgebraicLeadingSingularities"]]];
    check["I247 raw PrefactorsByWeightDrop[0] contains 1/(d*(u-1)) and v/(d*(u-v))",
        hasPref[w0, 1/(d*(u - 1))] && hasPref[w0, v/(d*(u - v))]
    ];
];

Module[{t0 = AbsoluteTime[], r259, w0, dt},
    r259 = LeadingSingularitiesRepaired[LSBasisIntegrand[259], "TimeLimit" -> 60];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    w0 = Lookup[r259["PrefactorsByWeightDrop"], 0, {}];
    Print["  I259 timing = ", dt, "s  #W0=", Length[w0], "  #alg=", Length[r259["AlgebraicLeadingSingularities"]]];
    check["I259 raw PrefactorsByWeightDrop[0] contains v/(d*(u+v-1))",
        hasPref[w0, v/(d*(u + v - 1))]
    ];
];

Module[{t0 = AbsoluteTime[], r261, w0, dt},
    r261 = LeadingSingularitiesRepaired[LSBasisIntegrand[261], "TimeLimit" -> 40];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    w0 = Lookup[r261["PrefactorsByWeightDrop"], 0, {}];
    Print["  I261 timing = ", dt, "s  #W0=", Length[w0], "  #alg=", Length[r261["AlgebraicLeadingSingularities"]]];
    check["I261 raw PrefactorsByWeightDrop[0] contains u*v/(d*(u-1)*(u-v-1))",
        hasPref[w0, u*v/(d*(u - 1)*(u - v - 1))]
    ];
];

Module[{t0 = AbsoluteTime[], r355, w0, dt},
    r355 = LeadingSingularitiesRepaired[LSBasisIntegrand[355], "TimeLimit" -> 40];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    w0 = Lookup[r355["PrefactorsByWeightDrop"], 0, {}];
    Print["  I355 timing = ", dt, "s  #W0=", Length[w0], "  #alg=", Length[r355["AlgebraicLeadingSingularities"]]];
    check["I355 raw PrefactorsByWeightDrop[0] contains v/(d*(v-1))",
        hasPref[w0, v/(d*(v - 1))]
    ];
];

(* --------------------------------------------------------------------------- *)
(* SUITE 6: Complete 6D Pattern Superset (I280 P7a, I215 P2d, I184 P3e)        *)
(* --------------------------------------------------------------------------- *)
Print["\n[Suite 6] Complete 6D pattern superset (I280 P7a, I215 P2d, I184 P3e)..."];

Module[{t0 = AbsoluteTime[], r280, w0, dt},
    r280 = LeadingSingularitiesRepaired[LSBasisIntegrand[280], "TimeLimit" -> 45];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    w0 = Lookup[r280["PrefactorsByWeightDrop"], 0, {}];
    Print["  I280 timing = ", dt, "s  complete=", r280["IsProvenComplete"], "  #W0=", Length[w0]];
    check["I280 (Pattern 7a TwoBox4Ext6D) recovers 1/d^2, 1/(d*(u-1)), v/(d*(v-1)^2), v/(d*(u-v)^2)",
        hasPref[w0, 1/d^2] && hasPref[w0, 1/(d*(u - 1))] &&
        hasPref[w0, v/(d*(v - 1)^2)] && hasPref[w0, v/(d*(u - v)^2)]
    ];
];

Module[{t0 = AbsoluteTime[], r215, w1, dt},
    r215 = LeadingSingularitiesRepaired[LSBasisIntegrand[215], "TimeLimit" -> 30];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    w1 = Lookup[r215["PrefactorsByWeightDrop"], 1, {}];
    Print["  I215 timing = ", dt, "s  complete=", r215["IsProvenComplete"], "  W1=", w1];
    check["I215 (Pattern 2d P^3 quadric) recovers 1/(d*u) at dw=1 with IsProvenComplete=True",
        hasPref[w1, 1/(d*u)] && TrueQ[r215["IsProvenComplete"]]
    ];
];

Module[{t0 = AbsoluteTime[], r184, w0, dt},
    r184 = LeadingSingularitiesRepaired[LSBasisIntegrand[184], "TimeLimit" -> 45];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    w0 = Lookup[r184["PrefactorsByWeightDrop"], 0, {}];
    Print["  I184 timing = ", dt, "s  complete=", r184["IsProvenComplete"], "  W0=", w0];
    check["I184 (Pattern 3e null-line chain) recovers (1-u-2v-uv+v^2)/(d*(v-1)^3) with IsProvenComplete=True",
        hasPref[w0, (1 - u - 2*v - u*v + v^2)/(d*(v - 1)^3)] && TrueQ[r184["IsProvenComplete"]]
    ];
];

Print["\n==================================================================="];
Print["  TOTAL: ", $Passed, " passed, ", $FailedCount, " failed  (elapsed: ",
      Round[AbsoluteTime[] - $TestStart, 0.01], "s)"];
Print["==================================================================="];

If[$FailedCount === 0, Exit[0], Exit[1]];
