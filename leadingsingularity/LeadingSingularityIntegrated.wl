(* Standalone upgraded integrated rational-prefactor & unified analysis layer.
   Preserves 100% backwards compatibility with LeadingSingularity.wl and
   the LSIntegratedPrediction / LSIntegratedCompose / LeadingSingularityIntegrated
   API while adding principled general completion rules and LeadingSingularityAnalyze. *)

LSIntegratedPrivate`$root = DirectoryName[ExpandFileName[$InputFileName]];
If[DownValues[Global`LeadingSingularityAssist] === {},
  Get[FileNameJoin[{LSIntegratedPrivate`$root, "LeadingSingularity.wl"}]]
];
If[DownValues[Global`LSPowerCounting] === {} &&
   FileExistsQ[FileNameJoin[{LSIntegratedPrivate`$root, "InnerStructure.wl"}]],
  Get[FileNameJoin[{LSIntegratedPrivate`$root, "InnerStructure.wl"}]]
];
If[DownValues[Global`LeadingSingularitiesRepaired] === {} &&
   FileExistsQ[FileNameJoin[{LSIntegratedPrivate`$root, "RepairedLS6D.wl"}]],
  Get[FileNameJoin[{LSIntegratedPrivate`$root, "RepairedLS6D.wl"}]]
];

(* Keep public kinematic and graph symbols in Global`. *)
Scan[Symbol["Global`" <> #] &, {"u", "v", "d", "z", "zz", "x"}];

Global`LeadingSingularityIntegrated::usage =
  "LeadingSingularityIntegrated[graph, opts] runs ordinary and exhaustive leading-singularity passes, retains both cut reports, and constructs the graded rational trial space.";
Global`LSIntegratedPrediction::usage =
  "LSIntegratedPrediction[graph, reports, opts] accepts one unmodified cut report (from LeadingSingularityAssist, LeadingSingularitiesExtended, or LeadingSingularitiesRepaired) or a list of them, and constructs graded rational trial spaces using only the graph and its cuts.";
Global`LSIntegratedCompose::usage =
  "LSIntegratedCompose[parent, {{child, chart, multiplier}, ...}, opts] combines integrated candidate spaces for a supplied linear decomposition. Set \"CloseUnderParentSymmetry\" -> True with \"ParentGraph\" -> g to close composed spans under parent external symmetries.";
Global`LeadingSingularityAnalyze::usage =
  "LeadingSingularityAnalyze[integrand, opts] is the unified one-call entry point combining graph inner-structure analysis, cut evaluation (Classic or Repaired), numerator-split auditing, and graded integrated prefactor completion.";

Begin["LSIntegratedPrivate`"];

ClearAll[
  lsPoly, ratQ, reduceQ, contained, compact, orderAt, twinsQ, sharedPairs,
  mergeLists, chartMap, chartUV, normReport, i33CollapseWall, extractSurvivingI33Charts,
  localFinite4DQ, isFinite4D, getPinchAudit, getCoreAudit, getExtSyms,
  applySym, closeSpanUnderSyms, extNeighborSets, augment,
  buildInnerStructure, callRepaired, summarizeRawCuts
];

lsPoly[f_] := Cancel[f /. {u -> z zz, v -> (1 - z) (1 - zz), d -> z - zz}];

ratQ[f_] :=
  FreeQ[f, Power[_, _Rational] | _Real | _Complex | Indeterminate | _DirectedInfinity] &&
  Complement[Variables[{Numerator[f], Denominator[f]}], {z, zz, u, v, d}] === {};

(* Exact Q[z, zz] elimination, pivoting pre-existing columns before candidate probes. *)
reduceQ[old_List, probes_List] := Module[
  {n = Length[old], forms, common, rows, keys, mat, rr, piv, below, indep, inSpan},
  If[probes === {}, Return[{{}, {}}]];
  forms = lsPoly /@ Join[old, probes];
  common = Fold[PolynomialLCM, 1, DeleteDuplicates[Denominator /@ forms]];
  rows = Association[CoefficientRules[Cancel[common #], {z, zz}]] & /@ forms;
  keys = Union @@ (Keys /@ rows);
  If[keys === {}, Return[{{}, probes}]];
  mat = Table[Lookup[row, Key[key], 0], {key, keys}, {row, rows}];
  rr = Select[RowReduce[mat], !AllTrue[#, (# === 0 &)] &];
  piv = (First@FirstPosition[#, _?(# =!= 0 &), {0}, {1}, Heads -> False]) & /@ rr;
  below = Drop[rr, Count[piv, _?(# <= n &)]];
  indep = Select[piv, # > n &] - n;
  inSpan = If[below === {}, probes,
    Pick[probes, AllTrue[#, (# === 0 &)] & /@ Drop[Transpose[below], n], True]];
  {indep, inSpan}
];

contained[old_, probes_] := Last@reduceQ[old, probes];

compact[list_] := Module[{items = DeleteDuplicates[list]},
  If[items === {}, {}, items[[First@reduceQ[{}, items]]]]
];

orderAt[forms_, wall_] := Module[{q = Numerator[lsPoly[wall]], dens, n = 0},
  If[forms === {}, Return[0]];
  dens = DeleteDuplicates[Denominator[lsPoly[#]] & /@ forms];
  While[dens =!= {} && n < 6,
    dens = Select[Cancel[#/q] & /@ dens, PolynomialQ[#, {z, zz}] &];
    If[dens =!= {}, n++]
  ];
  n
];

(* A swap of two external pins with identical loop incidences fixes a crossing wall. *)
twinsQ[graph_, pair_, loops_] := Module[{power},
  power[a_, j_] := Exponent[Numerator[graph], x[a, j]] - Exponent[Denominator[graph], x[a, j]];
  AllTrue[loops, Function[j, power[First[pair], j] === power[Last[pair], j]]]
];

(* Shared loop-pair numerator edges with >= 4 common denominator neighbors. *)
sharedPairs[g_, loops_] := Module[{edges, common},
  edges = Cases[Denominator[g], x[i_, j_] :> {i, j}, {0, Infinity}];
  common[a_, b_] := Count[Complement[Union @@ edges, {a, b}],
    n_ /; MemberQ[edges, Sort[{a, n}]] && MemberQ[edges, Sort[{b, n}]]];
  Select[Subsets[loops, {2}], Function[p, !FreeQ[Numerator[g], x @@ p] && (common @@ p) >= 4]]
];

mergeLists[rs_, key_] := KeySort@Merge[Lookup[rs, key], DeleteDuplicates[Flatten[#]] &];

chartMap[q_] := <|
  "id" -> q, "W" -> 1 - q, "C" -> 1/q,
  "S" -> q/(q - 1), "WC" -> (q - 1)/q, "SC" -> 1/(1 - q)
|>;

chartUV = <|
  "id" -> {u, v}, "W" -> {v, u}, "C" -> {1/u, v/u},
  "S" -> {u/v, 1/v}, "WC" -> {v/u, 1/u}, "SC" -> {1/v, u/v}
|>;

(* Compute the exact crossing wall h = a - b onto which the canonical I33 radicand
   ((u - v)^2 - 4 v) collapses as (a - b)^2 at c -> 0 in the given chart. *)
i33CollapseWall[chart_String] := Module[{sub, rNum, rules, deg, ww, hom},
  If[!KeyExistsQ[chartUV, chart], Return[None]];
  sub = Thread[{u, v} -> chartUV[chart]];
  rNum = Numerator[Together[((u - v)^2 - 4 v) /. sub]];
  rules = CoefficientRules[rNum, {u, v}];
  If[rules === {}, Return[None]];
  deg = Max[Total /@ First /@ rules];
  hom = Expand[ww^deg (rNum /. {u -> u/ww, v -> v/ww})];
  Which[
    Expand[(hom /. v -> 0) - (u - ww)^2] === 0 || Expand[(hom /. v -> 0) + (u - ww)^2] === 0, u - 1,
    Expand[(hom /. u -> 0) - (v - ww)^2] === 0 || Expand[(hom /. u -> 0) + (v - ww)^2] === 0, v - 1,
    Expand[(hom /. ww -> 0) - (u - v)^2] === 0 || Expand[(hom /. ww -> 0) + (u - v)^2] === 0, u - v,
    True, None
  ]
];

extractSurvivingI33Charts[c33_Association] := Module[{list, charts},
  If[ListQ[Lookup[c33, "SurvivingCharts", None]],
    Return[DeleteDuplicates[Select[c33["SurvivingCharts"], StringQ]]]
  ];
  list = Which[
    ListQ[Lookup[c33, "Surviving", None]], c33["Surviving"],
    ListQ[Lookup[c33, "SurvivingEmbeddings", None]], c33["SurvivingEmbeddings"],
    ListQ[Lookup[c33, "Embeddings", None]],
      Select[c33["Embeddings"],
        !TrueQ[Lookup[#, "NumeratorKillsCut", False]] &&
        !TrueQ[Lookup[#, "Killed", False]] &&
        TrueQ[Lookup[#, "Surviving", True]] &],
    ListQ[Lookup[c33, "Charts", None]], c33["Charts"],
    AssociationQ[Lookup[c33, "ByChart", None]], Keys[Select[c33["ByChart"], Positive]],
    True, {}
  ];
  charts = DeleteCases[
    Map[
      Which[
        StringQ[#], #,
        AssociationQ[#] && StringQ[Lookup[#, "Chart", None]], #["Chart"],
        True, None
      ] &,
      list
    ],
    None
  ];
  DeleteDuplicates[charts]
];

(* Exact fallback 4D conformal power counting when InnerStructure.wl is absent. *)
localFinite4DQ[graph_] := Module[
  {ext = Range[4], ints = Range[5, 8], edges, vars, vv, inc, sel, chk},
  edges = Subsets[Range[8], {2}];
  vars = x @@@ edges;
  vv = Exponent[Numerator[graph], vars] - Exponent[Denominator[graph], vars];
  If[!VectorQ[vv, IntegerQ] || Times @@ (vars^vv) =!= graph, Return[False]];
  inc = Table[Boole[MemberQ[e, i]], {i, 8}, {e, edges}];
  If[inc.vv =!= {-1, -1, -1, -1, -4, -4, -4, -4}, Return[False]];
  sel[grp_] := Boole[SubsetQ[grp, #]] & /@ edges;
  chk = Join[
    Table[{sel[s], 2 Length[s] - 3}, {s, Subsets[ints, {2, 4}]}],
    Flatten[Table[{sel[Append[s, a]], 2 Length[s] - 1}, {s, Subsets[ints, {1, 4}]}, {a, ext}], 1]
  ];
  Max[-chk[[All, 1]].vv - chk[[All, 2]]] <= 0
];

isFinite4D[graph_, innerOpt_] := Module[{pc},
  If[AssociationQ[innerOpt],
    pc = Lookup[innerOpt, "PowerCounting", Missing[]];
    If[AssociationQ[pc] && BooleanQ[Lookup[pc, "IsFinite4D", Missing[]]],
      Return[pc["IsFinite4D"]]
    ];
    If[BooleanQ[Lookup[innerOpt, "IsFinite4D", Missing[]]],
      Return[innerOpt["IsFinite4D"]]
    ];
  ];
  If[DownValues[Global`LSPowerCounting] =!= {},
    pc = Quiet@Global`LSPowerCounting[graph];
    If[AssociationQ[pc] && BooleanQ[Lookup[pc, "IsFinite4D", Missing[]]],
      Return[pc["IsFinite4D"]]
    ];
  ];
  localFinite4DQ[graph]
];

getPinchAudit[graph_, innerOpt_] := Module[{p},
  If[AssociationQ[innerOpt],
    p = Lookup[innerOpt, "Pinch3LAudit",
      Lookup[innerOpt, "Pinch3L",
        Lookup[innerOpt, "PinchAudit",
          Lookup[innerOpt, "ThreeLoopPinches",
            Lookup[innerOpt, "LS3LPinchAudit", Missing[]]]]]];
    If[AssociationQ[p] && KeyExistsQ[p, "ParentsWithCharts"], Return[p]];
  ];
  If[DownValues[Global`LS3LPinchAudit] =!= {},
    p = Quiet@Global`LS3LPinchAudit[graph];
    If[AssociationQ[p], Return[p]];
  ];
  Missing["Unavailable"]
];

getCoreAudit[graph_, innerOpt_] := Module[{c},
  If[AssociationQ[innerOpt],
    c = Lookup[innerOpt, "CoreSubgraphAudit",
      Lookup[innerOpt, "CoreSubgraphs",
        Lookup[innerOpt, "CoreAudit",
          Lookup[innerOpt, "LSCoreSubgraphAudit", Missing[]]]]];
    If[AssociationQ[c], Return[c]];
  ];
  If[DownValues[Global`LSCoreSubgraphAudit] =!= {},
    c = Quiet@Global`LSCoreSubgraphAudit[graph];
    If[AssociationQ[c], Return[c]];
  ];
  Missing["Unavailable"]
];

getExtSyms[graph_, innerOpt_, ext_List : {1, 2, 3, 4}] := Module[{s},
  If[AssociationQ[innerOpt],
    s = Lookup[innerOpt, "ExternalSymmetries", Missing[]];
    If[ListQ[s] && s =!= {}, Return[s]];
    If[AssociationQ[s],
      If[ListQ[Lookup[s, "ExtSymmetries", None]], Return[s["ExtSymmetries"]]];
      If[ListQ[Lookup[s, "Symmetries", None]], Return[s["Symmetries"]]];
    ];
  ];
  If[DownValues[Global`LSExternalSymmetries] =!= {},
    s = Quiet@Global`LSExternalSymmetries[graph, "ExternalVertices" -> ext];
    If[ListQ[s], Return[s]];
    If[AssociationQ[s],
      If[ListQ[Lookup[s, "ExtSymmetries", None]], Return[s["ExtSymmetries"]]];
      If[ListQ[Lookup[s, "Symmetries", None]], Return[s["Symmetries"]]];
    ];
  ];
  If[DownValues[Global`ExternalSymmetries6D] =!= {},
    s = Quiet@Global`ExternalSymmetries6D[graph, ext];
    If[ListQ[s], Return[s]];
  ];
  {}
];

applySym[f_, tr_] := Module[{ratio, img},
  If[!AssociationQ[tr], Return[$Failed]];
  ratio = lsPoly[Lookup[tr, "Ratio", Lookup[tr, "Factor", 1]]];
  img = Which[
    ListQ[Lookup[tr, "Mobius", None]],
      Factor[ratio (lsPoly[f] /. tr["Mobius"])],
    StringQ[Lookup[tr, "Chart", None]] && KeyExistsQ[chartMap[z], tr["Chart"]],
      If[DownValues[Global`LSPullbackChart] =!= {},
        Quiet@Global`LSPullbackChart[f, tr["Chart"], Lookup[tr, "Ratio", Lookup[tr, "Factor", 1]], "NormalizeSign" -> False],
        Factor[ratio (lsPoly[f] /. {z -> chartMap[z][tr["Chart"]], zz -> chartMap[zz][tr["Chart"]]})]
      ],
    True, $Failed
  ];
  If[img === 0 || !FreeQ[img, Indeterminate | ComplexInfinity | DirectedInfinity | $Failed | $Aborted],
    $Failed,
    img
  ]
];

closeSpanUnderSyms[list_List, syms_List] := Module[{imgs},
  If[list === {} || Length[syms] <= 1, Return[compact[list]]];
  imgs = Select[
    Flatten@Table[applySym[f, tr], {tr, syms}, {f, list}],
    # =!= $Failed && ratQ[#] &
  ];
  compact[Join[list, imgs]]
];

extNeighborSets[graph_, loops_List] := Module[{dens},
  dens = Cases[Denominator[graph], x[a_, b_] :> Sort[{a, b}], {0, Infinity}];
  Association@Table[
    l -> Sort@Select[Flatten[Select[dens, MemberQ[#, l] &]], # <= 4 &],
    {l, loops}
  ]
];

(* Normalize an unmodified report from LeadingSingularityAssist,
   LeadingSingularitiesExtended, or LeadingSingularitiesRepaired. *)
normReport[r_, graph_] := Module[{raw, boot, trial, per},
  If[!AssociationQ[r] || Lookup[r, "Status", ""] === "Failed" || TrueQ[Lookup[r, "Failed", False]],
    Return[$Failed]
  ];
  raw = Lookup[r, "PrefactorsByWeightDrop", Missing[]];
  If[!AssociationQ[raw], Return[$Failed]];
  If[KeyExistsQ[r, "BootstrapPrefactorsByWeightDrop"] && !AssociationQ[r["BootstrapPrefactorsByWeightDrop"]],
    Return[$Failed]
  ];
  If[KeyExistsQ[r, "BootstrapPeriodOnlyAdditions"] && !AssociationQ[r["BootstrapPeriodOnlyAdditions"]],
    Return[$Failed]
  ];
  If[KeyExistsQ[r, "BootstrapPrefactorsByWeightDrop"],
    trial = r["BootstrapPrefactorsByWeightDrop"];
    per = Lookup[r, "BootstrapPeriodOnlyAdditions", <||>],
    If[DownValues[Global`LSBootstrapPrediction] =!= {},
      boot = Quiet@Global`LSBootstrapPrediction[graph, raw];
      trial = If[AssociationQ[boot], Lookup[boot, "BootstrapPrefactorsByWeightDrop", raw], raw];
      per = If[AssociationQ[boot], Lookup[boot, "BootstrapPeriodOnlyAdditions", <||>], <||>],
      trial = raw;
      per = <||>
    ]
  ];
  <|
    "PrefactorsByWeightDrop" -> raw,
    "BootstrapPrefactorsByWeightDrop" -> trial,
    "BootstrapPeriodOnlyAdditions" -> per
  |>
];

augment[graph_, raw_, trial_, period_, loops_, mode_, innerOpt_, incDiv_] := Module[
  {base, seed, early, top, first, axes, gram, probes, pool, high, has, shared, active,
   proposals = <||>, offer, wallRows, a, b, c, h, sw, peak, contact, chart,
   k, j, ax, pin, old, oldBare, cand, selected, bare = <||>, full = <||>, rules = <||>,
   add = <||>, intPeriodOnly = <||>, grades, wallOrder, lead,
   pinch = Missing["Unavailable"], coreAudit = Missing["Unavailable"],
   cubicWarnings = {}, extNbrs, syms, curBare, symImgs, finiteQ},
  base = Map[Select[#, ratQ] &, raw];
  seed = DeleteDuplicates@Flatten[Values[base]];
  top = Lookup[base, 0, {}];
  first = Lookup[base, 1, {}];
  early = Union[top, first];
  active = Length[loops] === 4 && AnyTrue[Keys[base], # > 0 && base[#] =!= {} &];
  shared = If[active, sharedPairs[graph, loops], {}];
  offer[rule_, drops_, fs_] := Do[
    AssociateTo[proposals, t -> Join[Lookup[proposals, t, {}], ({#, rule} & /@ fs)]],
    {t, drops}
  ];
  axes = {{1, z/d, zz/d}, {1/u, 1/(z d), 1/(zz d)}, {1/v, 1/((1 - z) d), 1/((1 - zz) d)}};
  gram = {1/d^2, u/d^2, v/d^2};
  wallRows = {
    {u, 1, v, {{1, 4}, {2, 3}}},
    {v, 1, u, {{1, 2}, {3, 4}}},
    {u, v, 1, {{1, 3}, {2, 4}}}
  };
  If[active,
    (* Endpoint stage: DividedDifference, Bilinear, Polynomial, and Rule 1 Gram trigger fix *)
    probes = Join[axes[[All, 1]], {u/d, v/d, z, zz, 1/(u d), 1/(v d)}, gram];
    pool = contained[seed, probes];
    high = contained[early, Join[axes[[All, 1]], gram]];
    has[p_] := MemberQ[pool, p];
    Do[
      If[has[ax[[1]]],
        offer["DividedDifference", If[MemberQ[high, ax[[1]]], {1, 2, 3}, {2, 3}],
          Prepend[ax, 1/d]]],
      {ax, axes}
    ];
    If[has[u/d] || has[v/d], offer["Bilinear", {1, 2, 3}, {1, 1/d, u/d, v/d}]];
    If[has[z] || has[zz], offer["Polynomial", {1, 2}, {1, 1/d, u/d, v/d, z^2/d, zz^2/d}]];
    (* Rule 1: trigger Gram whenever high intersects gram OR orderAt[early, d] >= 2 *)
    If[Intersection[high, gram] =!= {} || orderAt[early, d] >= 2,
      offer["Gram", {1, 2}, Append[gram, 1/d]];
      offer["Gram", {3}, {1/d}];
      Do[
        If[has[1/(ax d)],
          offer["GramWithPin", {2}, Append[gram, 1/d]/ax];
          pin = If[ax === u, 1 + u - v, 1 + v - u]/(ax d^2);
          If[contained[first, {1/(ax d)}] =!= {} && contained[Lookup[base, 2, {}], {pin}] =!= {},
            offer["GramWithPin", {1}, {pin}]]],
        {ax, {u, v}}
      ]
    ];

    If[mode === "Full" || mode === "Complete",
      (* Crossing-wall rules + Rule 2 (WallTransverse) *)
      Do[
        {a, b, c, sw} = chart; h = a - b;
        If[shared =!= {} && top === {} && AnyTrue[sw, twinsQ[graph, #, loops] &],
          offer["ReflectedPins", {1}, {1/(d h)}]
        ];
        peak = orderAt[top, h];
        If[peak >= 3,
          AppendTo[cubicWarnings, <|
            "Wall" -> h, "Order" -> peak, "Source" -> "DirectCubicWall",
            "Message" -> "Cubic (or higher) crossing-wall pole on h = " <> ToString[h, InputForm] <>
              "; isolated remainder integrals may carry transverse/mixed wall terms."
          |>]
        ];
        If[peak < 2 && !(shared =!= {} && top === {} && orderAt[seed, h] > 0), Continue[]];
        If[peak >= 3,
          offer["RegularPart", {0}, {1/d}];
          offer["RetainedPole", {1}, top];
          (* Rule 2: transverse quadratic-wall numerators *)
          offer["WallTransverse", {1}, {a/h^2, c/h^2}]
        ];
        If[top === {},
          Do[
            If[contained[first, {lead/(d h)}] =!= {},
              offer["EulerJet", {0}, {1/d, lead (a + b)/(d h^3)}]],
            {lead, {a, b}}
          ]
        ];
        contact = shared =!= {} && peak >= 3;
        Do[
          If[k === 3 && !contact, Continue[]];
          offer["WallRegular", {k}, If[contact, {1/d, 1, u/d, v/d}, {1/d}]];
          wallOrder = If[k === 1 || (k === 2 && contact), 2, 1];
          Do[offer["WallPrincipalPart", {k}, {1, 1/d, u/d, v/d}/h^j], {j, wallOrder}];
          If[k === 1 && top === {}, offer["WallDerivative", {k}, {a/h^2}]],
          {k, 1, 3}
        ];
        If[c =!= 1 && contained[seed, {1/(c h)}] =!= {},
          offer["MixedPole", {2}, {1/(c h), 1/(d c h)}]
        ],
        {chart, wallRows}
      ];

      (* Rule 3: /d^4 Gram-power descent *)
      If[orderAt[top, d] >= 4,
        offer["GramPowerDescent", {1}, {1, u, v, u^2, u v, v^2}/d^3]
      ];

      (* Partial-fraction separation of mixed {0, 1} endpoint poles in drop-1 cuts *)
      If[AnyTrue[first, Function[f,
           (orderAt[{f}, z] >= 1 || orderAt[{f}, zz] >= 1) &&
           (orderAt[{f}, 1 - z] >= 1 || orderAt[{f}, 1 - zz] >= 1)]],
        offer["MixedEndpointPole", {1, 2, 3}, {1/d, 1/u, 1/(z d), 1/(zz d)}];
        offer["MixedEndpointPole", {1, 2, 3}, {1/d, 1/v, 1/((1 - z) d), 1/((1 - zz) d)}]
      ];

      (* Rule 4: 3-loop pinch & box-contraction W=6 inheritance *)
      pinch = getPinchAudit[graph, innerOpt];
      If[AssociationQ[pinch],
        Module[{parents = Lookup[pinch, "ParentsWithCharts", {}], newPinchSeeds = {}},
          Do[
            Module[{src = Lookup[p, "Source", "Pinch"],
                    bid = Lookup[p, "Basis3LID", None],
                    w6 = Select[Lookup[p, "W6Prefactors", {}], ratQ],
                    ruleName, pinSeeds},
              If[w6 === {}, Continue[]];
              ruleName = If[src === "BoxDel", "BoxDel3LInheritance", "Pinch3LInheritance"];
              pinSeeds = If[src === "Pinch", contained[w6, {1/u, 1/v}], {}];
              If[top === {} || pinSeeds =!= {},
                offer[ruleName, {1}, w6];
                If[pinSeeds =!= {}, newPinchSeeds = Union[newPinchSeeds, pinSeeds]]
              ];
              If[src === "BoxDel" && bid === 13,
                offer["BoxDel3LInheritance", {0}, w6]
              ];
            ],
            {p, parents}
          ];
          Do[
            If[MemberQ[newPinchSeeds, ax[[1]]],
              offer["DividedDifference", {1, 2, 3}, Prepend[ax, 1/d]]
            ],
            {ax, Rest[axes]}
          ];
        ]
      ];

      (* Rule 5: I33 surviving core + 3L#13 parent apparent cubic-wall pole *)
      coreAudit = getCoreAudit[graph, innerOpt];
      If[AssociationQ[pinch] && AssociationQ[coreAudit] &&
         MemberQ[Lookup[pinch, "All3LParents", {}], 13],
        Module[{c33 = Lookup[coreAudit, 33, Lookup[coreAudit, "I33", <||>]],
                i33Charts, i33Walls, w6P13},
          If[AssociationQ[c33] && Lookup[c33, "TotalSurviving", 0] > 0,
            i33Charts = extractSurvivingI33Charts[c33];
            i33Walls = DeleteDuplicates@DeleteCases[i33CollapseWall /@ i33Charts, None];
            w6P13 = Select[
              Flatten[Lookup[#, "W6Prefactors", {}] & /@
                Select[Lookup[pinch, "ParentsWithCharts", {}], Lookup[#, "Basis3LID", None] === 13 &]],
              ratQ
            ];
            If[i33Walls =!= {} && w6P13 =!= {},
              Do[
                {a, b, c, sw} = chart; h = a - b;
                If[MemberQ[i33Walls, h] && orderAt[w6P13, h] >= 1,
                  offer["AlgebraicWallEulerJet", {0},
                    {c a (a + b)/(d h^3), c b (a + b)/(d h^3), 1/(d h)}];
                  Do[
                    offer["AlgebraicWallEulerJet", {k},
                      Flatten@Table[DeleteDuplicates[{1, 1/d, u/d, v/d, c/d, a, b}]/h^j, {j, 1, 2}]],
                    {k, 1, 2}
                  ];
                  AppendTo[cubicWarnings, <|
                    "Wall" -> h, "Order" -> 3, "Source" -> "AlgebraicWallEulerJet",
                    "Message" -> "Apparent cubic-wall pole from surviving I33 core + 3L#13 parent on h = " <>
                      ToString[h, InputForm] <> "; isolated remainders may require numerator splitting."
                  |>];
                ],
                {chart, wallRows}
              ];
            ];
          ];
        ]
      ];
    ];

    (* Complete stage: structural closure rules (TwoLoopLadder, TwoBox4ExtGram, ExtSymClosure) *)
    If[mode === "Complete",
      extNbrs = Values@extNeighborSets[graph, loops];
      (* TwoLoopLadder: opposite 2-external rung pairs *)
      If[Count[extNbrs, {1, 2}] >= 2 && Count[extNbrs, {3, 4}] >= 2,
        offer["TwoLoopLadder", {1, 2, 3}, {1/d, 1/u, 1/(z d), 1/(zz d)}]
      ];
      If[Count[extNbrs, {1, 4}] >= 2 && Count[extNbrs, {2, 3}] >= 2,
        offer["TwoLoopLadder", {1, 2, 3}, {1/d, 1/v, 1/((1 - z) d), 1/((1 - zz) d)}]
      ];
      If[Count[extNbrs, {1, 3}] >= 2 && Count[extNbrs, {2, 4}] >= 2,
        offer["TwoLoopLadder", {1, 2, 3}, {1/d, 1, z/d, zz/d}]
      ];
      (* TwoBox4ExtGram: >= 2 loop vertices adjacent to all 4 externals with Gram pole *)
      If[Count[extNbrs, {1, 2, 3, 4}] >= 2 && (orderAt[top, d] >= 4 || orderAt[early, d] >= 2),
        offer["TwoBox4ExtGram", {1, 2}, {1, u, v, u^2, u v, v^2}/d^2]
      ];
    ];
  ];

  (* Optional divergent diagnostic rule: NEVER touches finite 4D graphs or 3-loop controls *)
  finiteQ = If[Length[loops] === 4 && TrueQ[incDiv], isFinite4D[graph, innerOpt], True];
  If[Length[loops] === 4 && TrueQ[incDiv] && !finiteQ && orderAt[seed, d] >= 1,
    offer["DivergentDiagnostic", {0, 1, 2, 3}, {1/d}]
  ];

  grades = Union[Keys[trial], Keys[base], Keys[proposals]];

  (* Complete stage: exact external-symmetry closure of bare spans *)
  If[active && mode === "Complete",
    syms = getExtSyms[graph, innerOpt, {1, 2, 3, 4}];
    If[Length[syms] > 1,
      Do[
        old = Select[Lookup[trial, k, {}], ratQ];
        oldBare = If[KeyExistsQ[period, k], Lookup[base, k, {}], old];
        curBare = DeleteDuplicates@Join[oldBare, First /@ Lookup[proposals, k, {}]];
        If[curBare =!= {},
          symImgs = Select[
            Flatten@Table[applySym[f, tr], {tr, syms}, {f, curBare}],
            # =!= $Failed && ratQ[#] &
          ];
          If[symImgs =!= {}, offer["ExtSymClosure", {k}, symImgs]];
        ],
        {k, grades}
      ];
    ];
  ];

  Do[
    old = Select[Lookup[trial, k, {}], ratQ];
    oldBare = If[KeyExistsQ[period, k], Lookup[base, k, {}], old];
    cand = DeleteDuplicatesBy[Lookup[proposals, k, {}], First];
    selected = cand[[First@reduceQ[oldBare, First /@ cand]]];
    If[selected =!= {},
      AssociateTo[rules, k -> selected];
      AssociateTo[add, k -> selected[[All, 1]]]
    ];
    AssociateTo[bare, k -> compact[Join[oldBare, First /@ selected]]];
    AssociateTo[full, k -> If[old === oldBare, bare[k], compact[Join[old, First /@ selected]]]];
    If[old =!= oldBare,
      Module[{pInd = First@reduceQ[bare[k], old]},
        If[pInd =!= {}, AssociateTo[intPeriodOnly, k -> old[[pInd]]]]
      ]
    ],
    {k, grades}
  ];

  <|
    "PrefactorsByWeightDrop" -> raw,
    "BootstrapPrefactorsByWeightDrop" -> trial,
    "BootstrapPeriodOnlyAdditions" -> period,
    "IntegratedBarePrefactorsByWeightDrop" -> bare,
    "IntegratedPrefactorsByWeightDrop" -> full,
    "IntegratedAdditionsByWeightDrop" -> add,
    "IntegratedPeriodOnlyAdditions" -> intPeriodOnly,
    "IntegratedProvenance" -> rules,
    "CubicPoleRemainderWarnings" -> DeleteDuplicates[cubicWarnings],
    "IntegratedEvidence" -> <|
      "Status" -> "CandidateOnly",
      "Mode" -> mode,
      "Triggered" -> active,
      "SharedPinNumerators" -> shared,
      "ScalarAndGramSeeds" -> If[active, pool, {}],
      "IncludeDivergentDiagnostic" -> TrueQ[incDiv]
    |>
  |>
];

Options[Global`LSIntegratedPrediction] = {
  "Completion" -> "Full",
  "InnerStructure" -> Automatic,
  "IncludeDivergentDiagnostic" -> False
};

Global`LSIntegratedPrediction[g_, result_, OptionsPattern[]] := Module[
  {rs = If[AssociationQ[result], {result}, result],
   mode = OptionValue["Completion"],
   innerOpt = OptionValue["InnerStructure"],
   incDiv = OptionValue["IncludeDivergentDiagnostic"],
   loops, graph, normRs},
  If[!MemberQ[{"Endpoint", "Full", "Complete"}, mode] || !BooleanQ[incDiv] ||
     !ListQ[rs] || rs === {},
    Return[$Failed]
  ];
  graph = g /. (x[i_Integer, j_Integer] /; i > j) :> x[j, i];
  normRs = normReport[#, graph] & /@ rs;
  If[MemberQ[normRs, $Failed], Return[$Failed]];
  loops = Complement[Flatten[Cases[graph, x[i_, j_] :> {i, j}, {0, Infinity}]], Range[4]];
  augment[
    graph,
    mergeLists[normRs, "PrefactorsByWeightDrop"],
    mergeLists[normRs, "BootstrapPrefactorsByWeightDrop"],
    mergeLists[normRs, "BootstrapPeriodOnlyAdditions"],
    loops, mode, innerOpt, incDiv
  ]
];

Global`LeadingSingularityIntegrated::old =
  "The loaded engine lacks graded descent. Use the extended LeadingSingularity.wl or replay saved reports with LSIntegratedPrediction.";

Options[Global`LeadingSingularityIntegrated] = {
  "Completion" -> "Full",
  "Passes" -> {False, True},
  "TimeBudget6D" -> 26,
  "Case1TimeLimit" -> 18,
  "MaxWeightDrop" -> 3,
  "InnerStructure" -> Automatic,
  "IncludeDivergentDiagnostic" -> False
};

Global`LeadingSingularityIntegrated[g_, OptionsPattern[]] := Module[
  {rs, pred, passes = OptionValue["Passes"], mode = OptionValue["Completion"]},
  If[FreeQ[Options[Global`LeadingSingularityAssist], "ExhaustiveDescent"],
    Message[Global`LeadingSingularityIntegrated::old]; Return[$Failed]
  ];
  If[!MemberQ[{"Endpoint", "Full", "Complete"}, mode], Return[$Failed]];
  If[!ListQ[passes] || passes === {} || !AllTrue[passes, BooleanQ], Return[$Failed]];
  rs = Table[
    Global`LeadingSingularityAssist[g,
      "Complete" -> True,
      "ExhaustiveDescent" -> deep,
      "MaxWeightDrop" -> OptionValue["MaxWeightDrop"],
      "TimeBudget6D" -> OptionValue["TimeBudget6D"],
      "Case1TimeLimit" -> OptionValue["Case1TimeLimit"]
    ],
    {deep, DeleteDuplicates[passes]}
  ];
  pred = Global`LSIntegratedPrediction[g, rs,
    "Completion" -> mode,
    "InnerStructure" -> OptionValue["InnerStructure"],
    "IncludeDivergentDiagnostic" -> OptionValue["IncludeDivergentDiagnostic"]
  ];
  If[pred === $Failed, Return[$Failed]];
  Join[pred, <|"CutReports" -> rs|>]
];

Options[Global`LSIntegratedCompose] = {
  "CloseUnderParentSymmetry" -> False,
  "ParentGraph" -> None,
  "External" -> {1, 2, 3, 4}
};

Global`LSIntegratedCompose[parent_Association, terms_List, OptionsPattern[]] := Module[
  {names = {"IntegratedBarePrefactorsByWeightDrop", "IntegratedPrefactorsByWeightDrop"},
   closeSym = OptionValue["CloseUnderParentSymmetry"],
   parentGraph = OptionValue["ParentGraph"],
   ext = OptionValue["External"],
   valid, combine, compBare, compFull, syms = {}, symClosed = False},
  If[!BooleanQ[closeSym], Return[$Failed]];
  valid[r_] := AssociationQ[r] && AllTrue[names, AssociationQ[Lookup[r, #]] &];
  If[!valid[parent] || !AllTrue[terms, Function[t,
       MatchQ[t, {_Association, _String, _}] &&
       valid[t[[1]]] && KeyExistsQ[chartMap[z], t[[2]]] && ratQ[t[[3]]]]],
    Return[$Failed]
  ];
  combine[name_] := Module[{shifted},
    shifted = Map[
      Function[t, With[{r = t[[1]], c = t[[2]], m = lsPoly[t[[3]]]},
        Map[Function[f, Factor[m (lsPoly[f] /. {z -> chartMap[z][c], zz -> chartMap[zz][c]})]],
          r[name], {2}]
      ]],
      terms
    ];
    KeySort@Merge[Prepend[shifted, parent[name]], compact[Join @@ #] &]
  ];
  compBare = combine[First[names]];
  compFull = combine[Last[names]];
  If[closeSym && parentGraph =!= None,
    syms = getExtSyms[parentGraph, Automatic, ext];
    If[Length[syms] > 1,
      compBare = Map[closeSpanUnderSyms[#, syms] &, compBare];
      compFull = Map[closeSpanUnderSyms[#, syms] &, compFull];
      symClosed = True;
    ];
  ];
  <|
    "ComposedBarePrefactorsByWeightDrop" -> compBare,
    "ComposedPrefactorsByWeightDrop" -> compFull,
    "CompositionStatus" -> "ConditionalOnSuppliedDecomposition",
    "ChartMultipliers" -> (Rest /@ terms),
    "ParentSymmetryClosed" -> symClosed
  |>
];

(* Helper: build structured InnerStructure report using InnerStructure.wl & NumeratorSplits.wl *)
buildInnerStructure[graph_, opts_Association] := Module[
  {ext = opts["External"], out = <||>, splits = {}, ranked = {}, parents = {}, baseStruct},
  If[DownValues[Global`LSInnerStructure] =!= {},
    baseStruct = Quiet@Global`LSInnerStructure[graph,
      "ExternalVertices" -> ext,
      "IncludeSplits" -> False
    ];
    If[AssociationQ[baseStruct], out = baseStruct];
  ];
  If[!KeyExistsQ[out, "PowerCounting"],
    AssociateTo[out, "PowerCounting" -> If[DownValues[Global`LSPowerCounting] =!= {},
      Quiet@Global`LSPowerCounting[graph, "ExternalVertices" -> ext],
      <|"IsFinite4D" -> localFinite4DQ[graph]|>
    ]]
  ];
  If[!KeyExistsQ[out, "ExternalSymmetries"],
    AssociateTo[out, "ExternalSymmetries" -> If[DownValues[Global`LSExternalSymmetries] =!= {},
      Quiet@Global`LSExternalSymmetries[graph, "ExternalVertices" -> ext],
      getExtSyms[graph, out, ext]
    ]]
  ];
  If[!KeyExistsQ[out, "CoreSubgraphAudit"] && DownValues[Global`LSCoreSubgraphAudit] =!= {},
    AssociateTo[out, "CoreSubgraphAudit" -> Quiet@Global`LSCoreSubgraphAudit[graph, "ExternalVertices" -> ext]]
  ];
  If[!KeyExistsQ[out, "Pinch3LAudit"] && DownValues[Global`LS3LPinchAudit] =!= {},
    AssociateTo[out, "Pinch3LAudit" -> Quiet@Global`LS3LPinchAudit[graph, "ExternalVertices" -> ext]]
  ];
  If[TrueQ[opts["IncludeSplits"]],
    If[TrueQ[opts["RankSplits"]] && DownValues[Global`LSRankNumeratorSplits] =!= {},
      ranked = Quiet@Global`LSRankNumeratorSplits[graph,
        "MaxPairs" -> opts["MaxSplitPairs"],
        "Operation" -> opts["SplitOperation"]
      ];
      If[!ListQ[ranked], ranked = {}];
      AssociateTo[out, "RankedSplits" -> ranked];
      AssociateTo[out, "Splits" -> ranked];
      AssociateTo[out, "NumeratorSplits" -> ranked],
      If[DownValues[Global`LSNumeratorSplits] =!= {},
        splits = Quiet@Global`LSNumeratorSplits[graph,
          "MaxPairs" -> opts["MaxSplitPairs"],
          "Operation" -> opts["SplitOperation"]
        ];
        If[!ListQ[splits], splits = {}];
        AssociateTo[out, "Splits" -> splits];
        AssociateTo[out, "NumeratorSplits" -> splits];
      ]
    ]
  ];
  If[TrueQ[opts["IncludeParentSplits"]] && DownValues[Global`LSParentSplits] =!= {},
    parents = Quiet@Global`LSParentSplits[graph];
    If[ListQ[parents], AssociateTo[out, "ParentSplits" -> parents]];
  ];
  out
];

callRepaired[integrand_, maxDW_, timeLimit_, multiFrame_, all6Frames_, ext_, quiet_] := Module[
  {allowed = Options[Global`LeadingSingularitiesRepaired], rawOpts, filtered},
  rawOpts = {
    "MaxWeightDrop" -> maxDW,
    "TimeLimit" -> timeLimit,
    "MultiFrame" -> multiFrame,
    "All6Frames" -> all6Frames,
    "External" -> ext,
    "Quiet" -> quiet
  };
  filtered = FilterRules[rawOpts, allowed];
  Global`LeadingSingularitiesRepaired[integrand, Sequence @@ filtered]
];

summarizeRawCuts[rs_List] := Module[
  {pref, alg, ellCh, ellFam, hyperCh, warns, comp, hidden, spur,
   hasRepFlags, provenComp, hadTO, hadTrunc, truncPats, timedOutSubs},
  pref = KeySort@Merge[Lookup[#, "PrefactorsByWeightDrop", <||>] & /@ rs, DeleteDuplicates[Flatten[#]] &];
  alg = DeleteDuplicates@Flatten[Lookup[#, "AlgebraicLeadingSingularities",
    Lookup[#, "AlgebraicLS", {}]] & /@ rs];
  ellCh = DeleteDuplicates@Flatten[Lookup[#, "EllipticChannels",
    Lookup[#, "EllipticCurves", {}]] & /@ rs];
  ellFam = DeleteDuplicates@Flatten[Lookup[#, "EllipticFamilies", {}] & /@ rs];
  hyperCh = DeleteDuplicates@Flatten[Lookup[#, "HyperellipticChannels", {}] & /@ rs];
  warns = Flatten[Lookup[#, "Warnings", {}] & /@ rs];
  hasRepFlags = AnyTrue[rs, KeyExistsQ[#, "IsProvenComplete"] &];
  provenComp = If[hasRepFlags,
    AllTrue[Select[rs, KeyExistsQ[#, "IsProvenComplete"] &], TrueQ[#["IsProvenComplete"]] &],
    Missing["NotAvailable"]
  ];
  hadTO = AnyTrue[rs, TrueQ[Lookup[#, "HadTimeout", False]] &];
  hadTrunc = AnyTrue[rs, TrueQ[Lookup[#, "HadTruncation", False]] &];
  truncPats = DeleteDuplicates@Flatten[Lookup[#, "TruncatedPatterns6D", {}] & /@ rs];
  timedOutSubs = DeleteDuplicates@Flatten[Lookup[#, "TimedOutSubsteps6D", {}] & /@ rs];
  comp = Select[Lookup[#, "Completeness", Missing[]] & /@ rs, AssociationQ];
  If[comp === {} && hasRepFlags,
    comp = {<|
      "IsProvenComplete" -> provenComp,
      "HadTimeout" -> hadTO,
      "HadTruncation" -> hadTrunc,
      "TruncatedPatterns6D" -> truncPats,
      "TimedOutSubsteps6D" -> timedOutSubs
    |>}
  ];
  hidden = Select[Lookup[#, "HiddenCoreWarnings", Missing[]] & /@ rs, AssociationQ];
  spur = KeySort@Merge[Select[Lookup[#, "SpuriousNonAlphabetArtifacts", <||>] & /@ rs, AssociationQ],
    DeleteDuplicates[Flatten[#]] &];
  <|
    "PrefactorsByWeightDrop" -> pref,
    "AlgebraicLeadingSingularities" -> alg,
    "EllipticChannels" -> ellCh,
    "EllipticFamilies" -> ellFam,
    "HasVerifiedElliptic" -> (ellCh =!= {} || AnyTrue[rs, TrueQ[Lookup[#, "HasVerifiedElliptic", False]] &]),
    "HyperellipticChannels" -> hyperCh,
    "IsProvenComplete" -> provenComp,
    "HadTimeout" -> hadTO,
    "HadTruncation" -> hadTrunc,
    "TruncatedPatterns6D" -> truncPats,
    "TimedOutSubsteps6D" -> timedOutSubs,
    "Completeness" -> If[Length[comp] === 1, First[comp], comp],
    "HiddenCoreWarnings" -> If[Length[hidden] === 1, First[hidden], hidden],
    "SpuriousNonAlphabetArtifacts" -> spur,
    "Warnings" -> warns
  |>
];

Options[Global`LeadingSingularityAnalyze] = {
  "Profile" -> "Standard",
  "Engine" -> Automatic,
  "Completion" -> Automatic,
  "MaxWeightDrop" -> Automatic,
  "TimeLimit" -> Automatic,
  "MultiFrame" -> Automatic,
  "All6Frames" -> Automatic,
  "IncludeSplits" -> True,
  "MaxSplitPairs" -> Automatic,
  "SplitOperation" -> "Product",
  "RankSplits" -> True,
  "IncludeParentSplits" -> False,
  "ComposeTopSplit" -> False,
  "CloseUnderParentSymmetry" -> True,
  "IncludeDivergentDiagnostic" -> False,
  "External" -> {1, 2, 3, 4},
  "Quiet" -> True
};

Global`LeadingSingularityAnalyze[integrand_, OptionsPattern[]] := Module[
  {t0 = AbsoluteTime[], t1, t2, t3,
   profile = OptionValue["Profile"],
   engineOpt = OptionValue["Engine"],
   compOpt = OptionValue["Completion"],
   maxDWOpt = OptionValue["MaxWeightDrop"],
   timeLimOpt = OptionValue["TimeLimit"],
   mfOpt = OptionValue["MultiFrame"],
   a6Opt = OptionValue["All6Frames"],
   incSplits = TrueQ[OptionValue["IncludeSplits"]],
   maxPairsOpt = OptionValue["MaxSplitPairs"],
   splitOp = OptionValue["SplitOperation"],
   rankSplits = TrueQ[OptionValue["RankSplits"]],
   incParentSplits = TrueQ[OptionValue["IncludeParentSplits"]],
   composeTop = TrueQ[OptionValue["ComposeTopSplit"]],
   closeParentSym = TrueQ[OptionValue["CloseUnderParentSymmetry"]],
   incDiv = TrueQ[OptionValue["IncludeDivergentDiagnostic"]],
   ext = OptionValue["External"],
   quiet = TrueQ[OptionValue["Quiet"]],
   engine, completion, maxDW, timeLimit, multiFrame, all6Frames, maxSplitPairs,
   graph, innerStruct, cutReports, rawSummary, pred, topSplit, compSplit,
   status, summaryStr, timing, bareCounts},

  If[!MemberQ[{"Fast", "Standard", "Deep", "Complete"}, profile], Return[$Failed]];
  If[!MemberQ[{"Product", "Additive"}, splitOp], Return[$Failed]];

  engine = If[engineOpt === Automatic,
    If[profile === "Fast", "Classic", "Repaired"],
    engineOpt
  ];
  If[!MemberQ[{"Classic", "Repaired"}, engine], Return[$Failed]];
  If[engine === "Repaired" && DownValues[Global`LeadingSingularitiesRepaired] === {},
    engine = "Classic"
  ];

  completion = If[compOpt === Automatic,
    If[MemberQ[{"Fast", "Standard"}, profile], "Full", "Complete"],
    compOpt
  ];
  If[!MemberQ[{"Endpoint", "Full", "Complete"}, completion], Return[$Failed]];

  maxDW = If[maxDWOpt === Automatic,
    If[MemberQ[{"Fast", "Standard"}, profile], 3, 4],
    maxDWOpt
  ];
  If[!IntegerQ[maxDW] || maxDW < 0, Return[$Failed]];

  timeLimit = If[timeLimOpt === Automatic,
    Switch[profile, "Fast", 26, "Standard", 60, "Deep", 150, "Complete", 240],
    timeLimOpt
  ];
  If[!NumericQ[timeLimit] || timeLimit <= 0, Return[$Failed]];

  multiFrame = If[mfOpt === Automatic, MemberQ[{"Deep", "Complete"}, profile], mfOpt];
  all6Frames = If[a6Opt === Automatic, profile === "Complete", a6Opt];
  If[!BooleanQ[multiFrame] || !BooleanQ[all6Frames], Return[$Failed]];

  maxSplitPairs = If[maxPairsOpt === Automatic, If[profile === "Complete", 2, 1], maxPairsOpt];
  If[!IntegerQ[maxSplitPairs] || maxSplitPairs < 1, Return[$Failed]];

  graph = integrand /. (x[i_Integer, j_Integer] /; i > j) :> x[j, i];

  (* Stage 1: Inner structure & optional numerator-split audit *)
  innerStruct = buildInnerStructure[graph, <|
    "External" -> ext,
    "IncludeSplits" -> incSplits,
    "MaxSplitPairs" -> maxSplitPairs,
    "SplitOperation" -> splitOp,
    "RankSplits" -> rankSplits,
    "IncludeParentSplits" -> incParentSplits
  |>];
  t1 = AbsoluteTime[];

  (* Stage 2: Cut engine *)
  cutReports = If[engine === "Repaired",
    Module[{rep = callRepaired[graph, maxDW, timeLimit, multiFrame, all6Frames, ext, quiet]},
      If[ListQ[rep], rep, {rep}]
    ],
    Table[
      Global`LeadingSingularityAssist[graph,
        "Complete" -> True,
        "ExhaustiveDescent" -> deep,
        "MaxWeightDrop" -> maxDW,
        "TimeBudget6D" -> timeLimit,
        "Case1TimeLimit" -> Min[18, Max[6, Floor[timeLimit/2]]],
        "external" -> ext
      ],
      {deep, {False, True}}
    ]
  ];
  t2 = AbsoluteTime[];

  rawSummary = If[ListQ[cutReports] && AllTrue[cutReports, AssociationQ],
    summarizeRawCuts[cutReports],
    <|"PrefactorsByWeightDrop" -> <||>, "AlgebraicLeadingSingularities" -> {},
      "EllipticChannels" -> {}, "EllipticFamilies" -> {}, "HasVerifiedElliptic" -> False,
      "HyperellipticChannels" -> {}, "Warnings" -> {}|>
  ];

  (* Stage 3: Integrated prefactor completion *)
  pred = Global`LSIntegratedPrediction[graph, cutReports,
    "Completion" -> completion,
    "InnerStructure" -> innerStruct,
    "IncludeDivergentDiagnostic" -> incDiv
  ];

  (* Optional top-split composition *)
  If[composeTop && AssociationQ[pred] && DownValues[Global`LSIntegratedSplit] =!= {},
    topSplit = Which[
      ListQ[Lookup[innerStruct, "RankedSplits", None]] && innerStruct["RankedSplits"] =!= {},
        First[innerStruct["RankedSplits"]],
      ListQ[Lookup[innerStruct, "NumeratorSplits", None]] && innerStruct["NumeratorSplits"] =!= {},
        First[innerStruct["NumeratorSplits"]],
      True, None
    ];
    If[AssociationQ[topSplit] && KeyExistsQ[topSplit, "Recipe"],
      Module[{pid = Lookup[topSplit, "ParentID", None],
              splitOpts, splitPass},
        splitOpts = Join[
          {"Operation" -> Lookup[topSplit, "Operation", splitOp],
           "Completion" -> completion,
           "CloseUnderParentSymmetry" -> closeParentSym},
          If[IntegerQ[pid], {"Reports" -> <|pid -> pred|>}, {}]
        ];
        splitPass = FilterRules[splitOpts, Options[Global`LSIntegratedSplit]];
        compSplit = Quiet@Global`LSIntegratedSplit[graph, topSplit["Recipe"], Sequence @@ splitPass];
        If[AssociationQ[compSplit],
          pred = Append[pred, "TopSplitComposition" -> compSplit]
        ];
      ];
    ];
  ];
  t3 = AbsoluteTime[];

  status = Which[
    pred === $Failed || !AssociationQ[pred], "Failed",
    AnyTrue[Values[pred["IntegratedBarePrefactorsByWeightDrop"]], # =!= {} &] ||
      rawSummary["AlgebraicLeadingSingularities"] =!= {} ||
      TrueQ[rawSummary["HasVerifiedElliptic"]], "Success",
    True, "Empty"
  ];

  timing = <|
    "Total" -> Round[t3 - t0, 0.01],
    "InnerStructure" -> Round[t1 - t0, 0.01],
    "Cuts" -> Round[t2 - t1, 0.01],
    "Integrated" -> Round[t3 - t2, 0.01]
  |>;

  bareCounts = If[AssociationQ[pred],
    StringRiffle[
      KeyValueMap["DW" <> ToString[#1] <> ":" <> ToString[Length[#2]] &,
        pred["IntegratedBarePrefactorsByWeightDrop"]],
      ","
    ],
    "none"
  ];

  summaryStr = "Status: " <> status <>
    " [Profile=" <> profile <> ", Engine=" <> engine <> ", Completion=" <> completion <> "]" <>
    " [Finite4D=" <> ToString[isFinite4D[graph, innerStruct]] <> "]" <>
    " [IntegratedBare={" <> bareCounts <> "}]" <>
    If[rawSummary["AlgebraicLeadingSingularities"] =!= {},
      " [Algebraic:" <> ToString[Length[rawSummary["AlgebraicLeadingSingularities"]]] <> "]", ""] <>
    If[TrueQ[rawSummary["HasVerifiedElliptic"]],
      " [Elliptic:" <> StringRiffle[rawSummary["EllipticFamilies"], "+"] <> "]", ""] <>
    " [" <> ToString[timing["Total"]] <> "s]";

  <|
    "Status" -> status,
    "Summary" -> summaryStr,
    "Profile" -> profile,
    "Engine" -> engine,
    "Timing" -> timing,
    "InnerStructure" -> innerStruct,
    "RawCuts" -> rawSummary,
    "IntegratedPrefactors" -> pred,
    "CutReports" -> cutReports
  |>
];

End[];

(* Load NumeratorSplits.wl after LeadingSingularityIntegrated Options are registered. *)
If[DownValues[Global`LSNumeratorSplit] === {} &&
   FileExistsQ[FileNameJoin[{LSIntegratedPrivate`$root, "NumeratorSplits.wl"}]],
  Get[FileNameJoin[{LSIntegratedPrivate`$root, "NumeratorSplits.wl"}]]
];
