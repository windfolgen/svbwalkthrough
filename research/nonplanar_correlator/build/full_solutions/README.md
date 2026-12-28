# Nonplanar four-loop integral bank

Every index in the [122-integral survey](../../bootstrap/all_122_ls_v3_complete.json) has a formula package here. Three additional integrals support the decompositions. The survey supplies the list of indices. Its progress counts are historical.

Use the **integral number** to open the graph summary and the **expression name** to open the Maple source. The [machine-readable catalogue](catalogue.json) includes both graph and kernel coordinates, numerical replays, per-archive checks and SHA-256 hashes. The [verification guide](../../bootstrap/frontier/standalone27/bank_review/README.md) explains the checks and how to export Maple files with local import paths.

## Reading a package

| Role | How to get the graph |
|---|---|
| Direct or factorized | Evaluate the expression at the indicated ratios. I269 uses a two-loop tensor factorization. |
| Remainder | Apply the subtraction or recombination in the summary, including the prescribed changes of variables. |
| Onefold | Integrate along the Euclidean ray in the I33 or I34 formula. |
| Kernel | Use the I58 or I145 quadrature with its boundary term. |
| Coupled | I302 uses A302. I337 uses A302 and R302. |
| Bridge | I355 combines the direct bridge with the algebraic term and crossed I231 and I90 contributions. |

I234 exchanges the two graph ratios. I297, I302 and I337 use the graph point `(u/v,1/v)` for a formula evaluated at `(u,v)`. I231 has a separate [evaluation helper](I231_eval_helpers.mpl). A dash in the archive column marks the three special representations without a graded file.

## Checks and limits

The review covered 125 summaries, 126 Maple sources and 122 compressed grade archives. The exact checks cover 7,301,066 native word coefficients in 121 archives and all 840 graded Maple numerator groups. I146 has only the projected data. I257 has native words without the generating differential systems.

All 251 stored benchmark rows were checked. The largest scaled formula difference was 2.11 × 10⁻⁷ for I34, an absolute quadrature difference of 0.00000660. Every other case was below 2.1 × 10⁻¹⁰ on that scale. Assembly checks reuse recorded subintegral values. I58 and I145 also have fresh quadratures with the I145 finite-endpoint data retained. These checks support the formulas within their stated bootstrap assumptions. Completeness of each ansatz and an integral-level derivation remain separate questions.

The original files are preserved, including seven summaries without an explicit status field (I171, I177, I239, I270, I272, I295 and I336).

### Direct graph repeats

Deviations are the assembled value minus the Trillo mean, divided by its quoted error. Six stored benchmark rows had absolute deviations of at least three. Two further checks cover prior discrepancies for [I346](I346_summary.json) and [I361](I361_summary.json) in separate runs. Each fresh estimate uses 400,000 samples with a new seed. The catalogue keeps each result separately. The quoted errors describe statistical estimates.

| Integral | Graph point | Stored deviation | Fresh estimate | Fresh deviation |
|---|---|---:|---:|---:|
| I137 | (0.3, 0.4) | +4.75 | 105.83189 ± 0.16557 | -0.84 |
| I146 | (0.3, 0.4) | +3.52 | 162.95979 ± 0.31499 | +2.08 |
| I269 | (0.3, 0.4) | +3.26 | 143.19967 ± 1.01777 | +0.56 |
| I269 | (0.6, 0.3) | +3.04 | 127.77621 ± 2.03769 | -0.16 |
| I285 | (0.3, 0.4) | +3.02 | 157.69906 ± 0.82901 | +1.52 |
| I285 | (0.6, 0.3) | +3.49 | 172.01281 ± 3.86465 | -1.10 |
| I346 | (0.6, 0.3) | +1.17 | 114.23609 ± 0.13943 | -0.68 |
| I361 | (0.3, 0.4) | +2.51 | 268.07050 ± 4.87292 | +0.29 |

## Survey in numerical order

The last column gives the largest absolute deviation in the stored benchmark rows. Bold values identify the original outliers.

| Integral | Maple expression | Role | Archive | Largest stored deviation |
|---|---|---|---|---:|
| [I33](I33_summary.json) | [`I33Euclidean`](I33_onefold.mpl) | onefold | — | 0.23 |
| [I34](I34_summary.json) | [`I34Euclidean`](I34_onefold.mpl) | onefold | — | 1.32 |
| [I57](I57_summary.json) | [`R57SV`](R57_svmpl.mpl) | remainder | [grades](R57_grades.json.gz) | 2.52 |
| [I58](I58_summary.json) | [`N58SV`](N58_svmpl.mpl) | kernel | [grades](I58_grades.json.gz) | 1.33 |
| [I59](I59_summary.json) | [`I59SV`](I59_svmpl.mpl) | direct | [grades](I59_grades.json.gz) | 1.68 |
| [I63](I63_summary.json) | [`F63SV`](F63_svmpl.mpl) | remainder | [grades](I63_grades.json.gz) | 1.61 |
| [I66](I66_summary.json) | [`I66SV`](I66_svmpl.mpl) | direct | [grades](I66_grades.json.gz) | 1.85 |
| [I67](I67_summary.json) | [`I67SV`](I67_svmpl.mpl) | direct | [grades](I67_grades.json.gz) | 0.50 |
| [I90](I90_summary.json) | [`R90SV`](R90_svmpl.mpl) | remainder | [grades](I90_grades.json.gz) | 1.83 |
| [I98](I98_summary.json) | [`I98SV`](I98_svmpl.mpl) | direct | [grades](I98_grades.json.gz) | 1.30 |
| [I105](I105_summary.json) | [`I105SV`](I105_svmpl.mpl) | direct | [grades](I105_grades.json.gz) | 0.61 |
| [I108](I108_summary.json) | [`R108SV`](R108_svmpl.mpl) | remainder | [grades](R108_grades.json.gz) | 1.35 |
| [I111](I111_summary.json) | [`R111SV`](I111_svmpl.mpl) | remainder | [grades](R111_grades.json.gz) | 1.40 |
| [I116](I116_summary.json) | [`I116SV`](I116_svmpl.mpl) | direct | [grades](I116_grades.json.gz) | 1.71 |
| [I118](I118_summary.json) | [`I118SV`](I118_svmpl.mpl) | direct | [grades](I118_grades.json.gz) | 0.12 |
| [I123](I123_summary.json) | [`I123SV`](I123_svmpl.mpl) | direct | [grades](I123_grades.json.gz) | 0.63 |
| [I129](I129_summary.json) | [`I129SV`](I129_svmpl.mpl) | direct | [grades](I129_grades.json.gz) | 0.51 |
| [I130](I130_summary.json) | [`I130SV`](I130_svmpl.mpl) | direct | [grades](I130_grades.json.gz) | 0.43 |
| [I131](I131_summary.json) | [`I131SV`](I131_svmpl.mpl) | direct | [grades](I131_grades.json.gz) | 1.91 |
| [I132](I132_summary.json) | [`R132SV`](I132_svmpl.mpl) | remainder | [grades](R132_grades.json.gz) | 1.17 |
| [I134](I134_summary.json) | [`I134SV`](I134_svmpl.mpl) | direct | [grades](I134_grades.json.gz) | 0.97 |
| [I135](I135_summary.json) | [`I135SV`](I135_svmpl.mpl) | direct | [grades](I135_grades.json.gz) | 1.09 |
| [I145](I145_summary.json) | [`K145SV`](K145_svmpl.mpl) | kernel | [grades](I145_grades.json.gz) | 1.86 |
| [I146](I146_summary.json) | [`R146SV`](I146_svmpl.mpl) | remainder | [grades](R146_grades.json.gz) | **3.52** |
| [I147](I147_summary.json) | [`I147SV`](I147_svmpl.mpl) | direct | [grades](I147_grades.json.gz) | 0.82 |
| [I148](I148_summary.json) | [`F148SV`](F148_svmpl.mpl) | remainder | [grades](I148_grades.json.gz) | 1.47 |
| [I154](I154_summary.json) | [`I154SV`](I154_svmpl.mpl) | direct | [grades](I154_grades.json.gz) | 1.06 |
| [I155](I155_summary.json) | [`I155SV`](I155_svmpl.mpl) | direct | [grades](I155_grades.json.gz) | 1.71 |
| [I156](I156_summary.json) | [`I156SV`](I156_svmpl.mpl) | direct | [grades](I156_grades.json.gz) | 0.27 |
| [I170](I170_summary.json) | [`R170SV`](R170_svmpl.mpl) | remainder | [grades](I170_grades.json.gz) | 0.28 |
| [I171](I171_summary.json) | [`I171SV`](I171_svmpl.mpl) | direct | [grades](I171_grades.json.gz) | 0.62 |
| [I177](I177_summary.json) | [`I177SV`](I177_svmpl.mpl) | direct | [grades](I177_grades.json.gz) | 0.83 |
| [I178](I178_summary.json) | [`I178SV`](I178_svmpl.mpl) | direct | [grades](I178_grades.json.gz) | 1.39 |
| [I182](I182_summary.json) | [`R182SV`](R182_svmpl.mpl) | remainder | [grades](R182_grades.json.gz) | 0.49 |
| [I183](I183_summary.json) | [`I183SV`](I183_svmpl.mpl) | direct | [grades](I183_grades.json.gz) | 0.28 |
| [I184](I184_summary.json) | [`I184SV`](I184_svmpl.mpl) | direct | [grades](I184_grades.json.gz) | 0.51 |
| [I190](I190_summary.json) | [`I190SV`](I190_svmpl.mpl) | direct | [grades](I190_grades.json.gz) | 1.41 |
| [I191](I191_summary.json) | [`F191SV`](F191_svmpl.mpl) | remainder | [grades](I191_grades.json.gz) | 2.86 |
| [I213](I213_summary.json) | [`R213SV`](R213_svmpl.mpl) | remainder | [grades](I213_grades.json.gz) | 2.16 |
| [I217](I217_summary.json) | [`I217SV`](I217_svmpl.mpl) | direct | [grades](I217_grades.json.gz) | 1.35 |
| [I218](I218_summary.json) | [`I218SV`](I218_svmpl.mpl) | direct | [grades](I218_grades.json.gz) | 1.74 |
| [I219](I219_summary.json) | [`R219SV`](R219_svmpl.mpl) | remainder | [grades](R219_grades.json.gz) | 1.37 |
| [I221](I221_summary.json) | [`F221SV`](R221_split_svmpl.mpl) | remainder | [grades](I221_grades.json.gz) | 2.11 |
| [I222](I222_summary.json) | [`R222SV`](R222_svmpl.mpl) | remainder | [grades](I222_grades.json.gz) | 1.61 |
| [I223](I223_summary.json) | [`I223SV`](I223_svmpl.mpl) | direct | [grades](I223_grades.json.gz) | 1.03 |
| [I226](I226_summary.json) | [`I226SV`](I226_svmpl.mpl) | direct | [grades](I226_grades.json.gz) | 0.88 |
| [I227](I227_summary.json) | [`I227SV`](I227_svmpl.mpl) | direct | [grades](I227_grades.json.gz) | 1.22 |
| [I228](I228_summary.json) | [`I228SV`](I228_svmpl.mpl) | direct | [grades](I228_grades.json.gz) | 1.22 |
| [I229](I229_summary.json) | [`J229SV`](J229_svmpl.mpl) | remainder | [grades](I229_grades.json.gz) | 1.44 |
| [I230](I230_summary.json) | [`R230SV`](R230_svmpl.mpl) | remainder | [grades](I230_grades.json.gz) | 0.07 |
| [I231](I231_summary.json) | [`I231SV`](I231_svmpl.mpl) | direct | [grades](I231_grades.json.gz) | 2.22 |
| [I232](I232_summary.json) | [`R232SV`](R232_svmpl.mpl) | remainder | [grades](R232_grades.json.gz) | 1.06 |
| [I234](I234_summary.json) | [`B234SV`](B234_svmpl.mpl) | remainder | [grades](I234_grades.json.gz) | 1.53 |
| [I237](I237_summary.json) | [`I237SV`](I237_svmpl.mpl) | direct | [grades](I237_grades.json.gz) | 1.13 |
| [I238](I238_summary.json) | [`R238SV`](R238_svmpl.mpl) | remainder | [grades](I238_grades.json.gz) | 1.40 |
| [I239](I239_summary.json) | [`I239SV`](I239_svmpl.mpl) | direct | [grades](I239_grades.json.gz) | 0.88 |
| [I240](I240_summary.json) | [`R240SV`](I240_svmpl.mpl) | remainder | [grades](R240_grades.json.gz) | 0.79 |
| [I241](I241_summary.json) | [`I241SV`](I241_svmpl.mpl) | direct | [grades](I241_grades.json.gz) | 0.71 |
| [I243](I243_summary.json) | [`I243SV`](I243_svmpl.mpl) | direct | [grades](I243_grades.json.gz) | 0.73 |
| [I244](I244_summary.json) | [`I244SV`](I244_svmpl.mpl) | direct | [grades](I244_grades.json.gz) | 1.40 |
| [I245](I245_summary.json) | [`I245SV`](I245_svmpl.mpl) | direct | [grades](I245_grades.json.gz) | 2.98 |
| [I247](I247_summary.json) | [`R247CleanSV`](R247_clean_svmpl.mpl) | remainder | [grades](I247_grades.json.gz) | 1.25 |
| [I248](I248_summary.json) | [`I248SV`](I248_svmpl.mpl) | direct | [grades](I248_grades.json.gz) | 2.04 |
| [I249](I249_summary.json) | [`F249SV`](R249_split_svmpl.mpl) | remainder | [grades](I249_grades.json.gz) | 0.80 |
| [I250](I250_summary.json) | [`R250SV`](R250_svmpl.mpl) | remainder | [grades](R250_grades.json.gz) | 2.22 |
| [I252](I252_summary.json) | [`I252SV`](I252_svmpl.mpl) | direct | [grades](I252_grades.json.gz) | 1.07 |
| [I253](I253_summary.json) | [`B253SV`](B253_svmpl.mpl) | remainder | [grades](I253_grades.json.gz) | 0.28 |
| [I254](I254_summary.json) | [`F254SV`](F254_svmpl.mpl) | remainder | [grades](I254_grades.json.gz) | 1.29 |
| [I257](I257_summary.json) | [`R257SV`](R257_svmpl.mpl) | remainder | [grades](R257_grades.json.gz) | 0.52 |
| [I258](I258_summary.json) | [`F258SV`](F258_svmpl.mpl) | remainder | [grades](I258_grades.json.gz) | 0.28 |
| [I259](I259_summary.json) | [`R259PureSV`](R259_svmpl.mpl) | remainder | [grades](I259_grades.json.gz) | 2.02 |
| [I261](I261_summary.json) | [`F261SV`](F261_svmpl.mpl) | remainder | [grades](I261_grades.json.gz) | 1.49 |
| [I262](I262_summary.json) | [`I262SV`](I262_svmpl.mpl) | direct | [grades](I262_grades.json.gz) | 0.35 |
| [I263](I263_summary.json) | [`I263SV`](I263_svmpl.mpl) | direct | [grades](I263_grades.json.gz) | 1.19 |
| [I264](I264_summary.json) | [`I264SV`](I264_svmpl.mpl) | direct | [grades](I264_grades.json.gz) | 0.89 |
| [I265](I265_summary.json) | [`I265SV`](I265_svmpl.mpl) | direct | [grades](I265_grades.json.gz) | 2.35 |
| [I266](I266_summary.json) | [`I266SV`](I266_svmpl.mpl) | direct | [grades](I266_grades.json.gz) | 1.23 |
| [I267](I267_summary.json) | [`F267SV`](F267_svmpl.mpl) | remainder | [grades](I267_grades.json.gz) | 1.87 |
| [I269](I269_summary.json) | [`I269SV`](I269_svmpl.mpl) | factorized | — | **3.26** |
| [I270](I270_summary.json) | [`I270SV`](I270_svmpl.mpl) | direct | [grades](I270_grades.json.gz) | 2.38 |
| [I272](I272_summary.json) | [`I272SV`](I272_svmpl.mpl) | direct | [grades](I272_grades.json.gz) | 1.83 |
| [I273](I273_summary.json) | [`R273SV`](R273_svmpl.mpl) | remainder | [grades](I273_grades.json.gz) | 1.27 |
| [I274](I274_summary.json) | [`F274SV`](R274_split_svmpl.mpl) | remainder | [grades](I274_grades.json.gz) | 0.23 |
| [I275](I275_summary.json) | [`R275CleanSV`](R275_svmpl.mpl) | remainder | [grades](I275_grades.json.gz) | 1.21 |
| [I279](I279_summary.json) | [`I279SV`](I279_svmpl.mpl) | direct | [grades](I279_grades.json.gz) | 2.57 |
| [I280](I280_summary.json) | [`I280SV`](I280_svmpl.mpl) | direct | [grades](I280_grades.json.gz) | 2.70 |
| [I282](I282_summary.json) | [`I282SV`](I282_svmpl.mpl) | direct | [grades](I282_grades.json.gz) | 0.69 |
| [I283](I283_summary.json) | [`I283SV`](I283_svmpl.mpl) | direct | [grades](I283_grades.json.gz) | 2.47 |
| [I284](I284_summary.json) | [`R284DblSV`](I284_svmpl.mpl) | remainder | [grades](I284_grades.json.gz) | 1.74 |
| [I285](I285_summary.json) | [`D285SV`](R285_svmpl.mpl) | remainder | [grades](I285_grades.json.gz) | **3.49** |
| [I286](I286_summary.json) | [`F286SV`](F286_svmpl.mpl) | remainder | [grades](I286_grades.json.gz) | 1.03 |
| [I288](I288_summary.json) | [`G288SV`](G288_svmpl.mpl) | remainder | [grades](I288_grades.json.gz) | 2.44 |
| [I292](I292_summary.json) | [`J292SV`](J292_svmpl.mpl) | remainder | [grades](I292_grades.json.gz) | 0.69 |
| [I294](I294_summary.json) | [`R294SV`](R294_svmpl.mpl) | remainder | [grades](I294_grades.json.gz) | 1.27 |
| [I295](I295_summary.json) | [`I295SV`](I295_svmpl.mpl) | direct | [grades](I295_grades.json.gz) | 0.24 |
| [I297](I297_summary.json) | [`R297SV`](R297_svmpl.mpl) | remainder | [grades](I297_grades.json.gz) | 1.65 |
| [I300](I300_summary.json) | [`I300SV`](I300_svmpl.mpl) | direct | [grades](I300_grades.json.gz) | 0.37 |
| [I301](I301_summary.json) | [`R301SV`](R301_svmpl.mpl) | remainder | [grades](I301_grades.json.gz) | 0.93 |
| [I302](I302_summary.json) | [`A302SV`](A302_svmpl.mpl) | coupled | [grades](I302_grades.json.gz) | 1.02 |
| [I306](I306_summary.json) | [`F306SV`](F306_svmpl.mpl) | remainder | [grades](I306_grades.json.gz) | 1.07 |
| [I308](I308_summary.json) | [`B308SV`](B308_svmpl.mpl) | remainder | [grades](I308_grades.json.gz) | 0.73 |
| [I311](I311_summary.json) | [`I311SV`](I311_svmpl.mpl) | direct | [grades](I311_grades.json.gz) | 1.21 |
| [I312](I312_summary.json) | [`F312SV`](F312_svmpl.mpl) | remainder | [grades](I312_grades.json.gz) | 0.47 |
| [I318](I318_summary.json) | [`I318SV`](I318_svmpl.mpl) | direct | [grades](I318_grades.json.gz) | 0.12 |
| [I324](I324_summary.json) | [`R324SV`](R324_svmpl.mpl) | remainder | [grades](I324_grades.json.gz) | 1.05 |
| [I326](I326_summary.json) | [`R326SV`](R326_svmpl.mpl) | remainder | [grades](I326_grades.json.gz) | 2.85 |
| [I331](I331_summary.json) | [`R331SV`](R331_svmpl.mpl) | remainder | [grades](I331_grades.json.gz) | 1.47 |
| [I332](I332_summary.json) | [`I332SV`](I332_svmpl.mpl) | direct | [grades](I332_grades.json.gz) | 0.85 |
| [I336](I336_summary.json) | [`I336SV`](I336_svmpl.mpl) | direct | [grades](I336_grades.json.gz) | 0.30 |
| [I337](I337_summary.json) | [`R302SV`](R302_svmpl.mpl) | coupled | [grades](I337_grades.json.gz) | 0.67 |
| [I343](I343_summary.json) | [`B343SV`](B343_svmpl.mpl) | remainder | [grades](I343_grades.json.gz) | 0.45 |
| [I344](I344_summary.json) | [`B344SV`](B344_svmpl.mpl) | remainder | [grades](I344_grades.json.gz) | 2.56 |
| [I346](I346_summary.json) | [`R346SV`](R346_svmpl.mpl) | remainder | [grades](I346_grades.json.gz) | 1.17 |
| [I349](I349_summary.json) | [`I349SV`](I349_svmpl.mpl) | direct | [grades](I349_grades.json.gz) | 0.46 |
| [I350](I350_summary.json) | [`I350SV`](I350_svmpl.mpl) | direct | [grades](I350_grades.json.gz) | 1.31 |
| [I352](I352_summary.json) | [`I352SV`](I352_svmpl.mpl) | direct | [grades](I352_grades.json.gz) | 0.61 |
| [I353](I353_summary.json) | [`I353CleanSV`](I353_svmpl.mpl) | remainder | [grades](I353_grades.json.gz) | 0.27 |
| [I354](I354_summary.json) | [`I354SV`](I354_svmpl.mpl) | direct | [grades](I354_grades.json.gz) | 1.46 |
| [I355](I355_summary.json) | [`BDirect3457SV`](I355_svmpl.mpl) | bridge | [grades](I355_grades.json.gz) | 1.10 |
| [I359](I359_summary.json) | [`A359SV`](A359_svmpl.mpl) | remainder | [grades](I359_grades.json.gz) | 1.00 |
| [I360](I360_summary.json) | [`I360SV`](I360_svmpl.mpl) | direct | [grades](I360_grades.json.gz) | 1.11 |
| [I361](I361_summary.json) | [`F361SV`](F361_svmpl.mpl) | remainder | [grades](I361_grades.json.gz) | 2.51 |

## Additional integrals

| Integral | Maple expression | Role | Archive | Largest stored deviation |
|---|---|---|---|---:|
| [I137](I137_summary.json) | [`I137SV`](I137_svmpl.mpl) | direct | [grades](I137_grades.json.gz) | **4.75** |
| [I143](I143_summary.json) | [`A143SV`](I143_svmpl.mpl) | remainder | [grades](I143_grades.json.gz) | 0.87 |
| [I158](I158_summary.json) | [`I158SV`](I158_svmpl.mpl) | direct | [grades](I158_grades.json.gz) | 2.63 |
