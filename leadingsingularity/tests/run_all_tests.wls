(* Master test runner & standalone hygiene gate for the leadingsingularity package.
   Runs each test script sequentially in a fresh OMP_NUM_THREADS=1 kernel. *)
$HistoryLength = 0;

testDir = DirectoryName[ExpandFileName[$InputFileName]];
pkgDir = DirectoryName[testDir];

suites = {
  "test_backwards_compat.wls",
  "test_inner_structure.wls",
  "test_numerator_splits.wls",
  "test_repaired_6d.wls",
  "test_integrated_principles.wls"
};

Print["================================================================="];
Print[" LeadingSingularity Standalone Test Suite Runner"];
Print[" Package Dir: ", pkgDir];
Print["================================================================="];

(* Step 1: Standalone hygiene gate *)
Print["\n--- Hygiene Gate: scanning *.wl and tests/*.wls ---"];
forbidden = {
  {"hardcoded Linux home path", "/" <> "home" <> "/" <> "ana", False},
  {"hardcoded macOS home path", "/" <> "Users" <> "/", False},
  {"external research tree path", "res" <> "earch/", False},
  {"forbidden archive token (1)", "GG" <> "OO", True},
  {"forbidden archive token (2)", "GG" <> "22", True}
};

scanFiles = Sort@Join[
  FileNames["*.wl", pkgDir],
  FileNames["*.wls", testDir]
];

hygieneViolations = {};
Do[
  Module[{txt = Import[f, "Text"], base = FileNameDrop[f, FileNameDepth[pkgDir] - 1]},
    Do[
      Module[{desc = pat[[1]], tok = pat[[2]], ic = pat[[3]]},
        If[StringContainsQ[txt, tok, IgnoreCase -> ic],
          AppendTo[hygieneViolations, {base, desc}];
          Print["  [FAIL] Hygiene violation in ", base, ": ", desc];
        ];
      ],
      {pat, forbidden}
    ];
  ],
  {f, scanFiles}
];

If[hygieneViolations === {},
  Print["  [PASS] Hygiene gate clean across ", Length[scanFiles], " files."],
  Print["  [FAIL] Hygiene gate found ", Length[hygieneViolations], " violation(s)!"]
];

(* Step 2: Run each test suite sequentially in an isolated child kernel *)
env = Join[Association[GetEnvironment[]], <|"OMP_NUM_THREADS" -> "1"|>];
results = {};

Do[
  Module[{path = FileNameJoin[{testDir, name}], t0, proc, dt, code, outStr, errStr},
    Print["\n--- Running ", name, " ---"];
    If[!FileExistsQ[path],
      Print["  [FAIL] Missing test file: ", path];
      AppendTo[results, <|
        "Suite" -> name, "Passed" -> False, "ExitCode" -> -1, "Time" -> 0.
      |>];
      Continue[];
    ];
    t0 = AbsoluteTime[];
    proc = RunProcess[{"wolframscript", "-file", path}, ProcessEnvironment -> env];
    dt = Round[AbsoluteTime[] - t0, 0.01];
    code = Lookup[proc, "ExitCode", -1];
    outStr = Lookup[proc, "StandardOutput", ""];
    errStr = Lookup[proc, "StandardError", ""];
    If[StringQ[outStr] && StringTrim[outStr] =!= "",
      Print[StringTrim[outStr]]
    ];
    If[code =!= 0 && StringQ[errStr] && StringTrim[errStr] =!= "",
      Print["  [STDERR]\n", StringTrim[errStr]]
    ];
    Print["  Result: ", If[code === 0, "PASS", "FAIL (exit=" <> ToString[code] <> ")"],
      " [", dt, "s]"];
    AppendTo[results, <|
      "Suite" -> name, "Passed" -> (code === 0), "ExitCode" -> code, "Time" -> dt
    |>];
  ],
  {name, suites}
];

(* Summary *)
Print["\n================================================================="];
Print[" Final Test Summary"];
Print["================================================================="];
Print["  Hygiene Gate: ", If[hygieneViolations === {}, "PASS", "FAIL"]];
Do[
  Print["  ", r["Suite"], ": ", If[r["Passed"], "PASS", "FAIL"], " (", r["Time"], "s)"],
  {r, results}
];

nPassed = Count[results, _?(#["Passed"] &)];
nTotal = Length[results];
allOK = (hygieneViolations === {}) && (nPassed === nTotal);
Print["Total: ", nPassed, "/", nTotal, " suites passed; hygiene=",
  If[hygieneViolations === {}, "CLEAN", "FAILED"]];
Exit[If[allOK, 0, 1]];
