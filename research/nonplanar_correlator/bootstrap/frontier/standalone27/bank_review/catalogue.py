"""Publish the sorted catalogue from replay data. Existing formula files are never edited."""

import json
import math
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

from assembly import aux_data, benchmark
from check_bank import INVENTORY, graph_numbers, inputs, references
from native import BANK, HERE, index, only, program, sha


def read_ray(logs, k, mode):
    txt = (logs / f"ray33_{k}_{mode}.log").read_text()
    assert not re.search("Error,|syntax error", txt)
    assert txt.count("NODE ") == int(mode.split("_")[0])
    return complex(*map(float, only(re.findall(r"^VALUE (\S+) (\S+)", txt, re.M))))


def replays(work):
    ans, opposite, controls = {}, {}, {}
    for p in (work / "radial").glob("*.json"):
        i = int(p.stem)
        a, b = json.loads(p.read_text())
        assert len(a) == len(b) == 2
        for k, (x, y) in enumerate(zip(a, b)):
            ans[i, k], opposite[i, k] = complex(*x), complex(*y)
    assert len(ans) == 240
    for i in (57, 146, 182, 217, 257, 269):
        txt = (work / "batch" / f"I{i}.log").read_text()
        assert not re.search("Error,|syntax error", txt)
        matches = re.findall(r"^RESULT (\d+) (\d+) (\S+) (\S+)", txt, re.M)
        assert len(matches) == (3 if i == 146 else 2)
        for j, (m, k, x, y) in enumerate(matches):
            assert (int(m), int(k)) == (i, j)
            value = complex(float(x), float(y))
            if (i, j) in ans:
                controls[i, j] = value
            else:
                ans[i, j] = value
    assert len(controls) == 6
    logs = work / "maple"
    for k, a in enumerate(json.loads((logs / "ray34.json").read_text())):
        ans[34, k] = complex(a)
    for k in (0, 1):
        ans[33, k] = read_ray(logs, k, "32_2")
    return ans, opposite, controls


def audit_series(s):
    checks = []
    for key in (
        "maple_3frame_exact",
        "maple_3frame_n2_exact",
        "exact_q",
        "p2_5grade_verify",
        "third_prime_5grade_verify",
        "crt_verification",
        "holdout",
        "maple_verify",
        "verified_4way",
    ):
        if key in s:
            a = s[key]
            assert a is not False and a is not None
            if isinstance(a, dict):
                assert a.get("passed", True) and a.get("mism", 0) == 0, (s["index"], key)
                for b in a.get("grades", {}).values():
                    if isinstance(b, dict):
                        assert b.get("passed", True)
            checks.append(key)
    return checks


def role(i, s):
    if i in (33, 34):
        return "onefold"
    if i in (58, 145):
        return "kernel"
    if i in (302, 337):
        return "coupled"
    if i == 355:
        return "bridge"
    if i == 269:
        return "factorized"
    if s.get("decomposition") or s.get("exact_decomposition"):
        return "remainder"
    return "direct"


def collect(work):
    ids = graph_numbers()
    aux = aux_data()
    raw, supp = inputs()
    allfiles = {**raw, **supp}
    sv = json.loads((work / "compare.json").read_text())
    fresh, opposite, controls = replays(work)
    assert len(fresh) == 251, len(fresh)
    mc = defaultdict(list)
    for p in sorted((work / "mc").glob("*.json")):
        r = json.load(p.open())
        mc[r["index"]].append(r)
    entries = []
    for p in sorted(BANK.glob("I*_summary.json"), key=index):
        i = index(p)
        s = json.loads(p.read_text())
        series = audit_series(s)
        points = [benchmark(i, s, k, aux, fresh[i, k]) for k in range(len(s["evals"]))]
        entry = dict(
            index=i,
            scope="inventory" if i in ids else "auxiliary",
            summary=p.name,
            program=program(i).name,
            archive=None,
            formula_role=role(i, s),
            status_as_stored=s.get("status"),
            recorded_checks=series,
            points=points,
        )
        if i == 231:
            entry["helpers"] = ["I231_eval_helpers.mpl"]
        if i == 33:
            entry["expression"] = "I33Euclidean"
            entry["order_22"] = [read_ray(work / "maple", k, "22_1").real for k in [0, 1]]
        elif i == 34:
            entry["expression"] = "I34Euclidean"
        elif i == 269:
            entry["expression"] = "I269SV"
        else:
            m = sv[str(i)]
            n = json.load(open(work / "native" / f"{i}.json"))
            assert not m["errors"] and n["sha256"] == sha(BANK / n["archive"])
            entry.update(
                archive=n.pop("archive"), expression=m["prefix"], maple_numerators=m["groups"]
            )
            del n["sha256"]
            entry["archive_checks"] = n
        if mc[i]:
            entry["new_integrations"] = mc[i]
        entry["evaluation_method"] = (
            "ray" if i in (33, 34) else "radial" if (i, 0) in opposite else "Maple"
        )
        for k, result in enumerate(points):
            for label, values in [("opposite_contour", opposite), ("Maple_control", controls)]:
                if (i, k) not in values:
                    continue
                z = values[i, k]
                expected = result["formula_value"]
                scale = max(1, abs(expected))
                assert abs(z - expected) / scale < 1e-8 and abs(z - fresh[i, k]) / scale < 1e-8
                result[label] = [z.real, z.imag]
            if i in (58, 145):
                trials = [
                    json.loads((work / "kernels" / f"{k}-{j}.json").read_text()) for j in (0, 1)
                ]
                result["kernel_integrations"] = [t[f"I{i}"] for t in trials]
                result["reassembled"] = result["kernel_integrations"][-1][0]
                if i == 58:
                    result["bracket_58"] = [t["H58"] for t in trials]
                for z in result["kernel_integrations"]:
                    assert abs(complex(*z) - result["graph_value"]) < 5e-6
            assert abs(result["reassembled"] - result["graph_value"]) < (1e-5 if i == 34 else 1e-6)
            assert abs(result["assembly_difference"]) < 1e-6, (i, result)
            assert result["scaled_difference"] < (1e-5 if i in (33, 34) else 1e-8), (i, result)
            assert math.isfinite(result["imaginary"])
        entries.append(entry)
    assert len(entries) == 125 and sum(map(len, mc.values())) == 8
    assert {(r["index"], r["point"]) for e in entries for r in e.get("new_integrations", [])} == {
        (137, 0),
        (146, 0),
        (269, 0),
        (269, 1),
        (285, 0),
        (285, 1),
        (346, 1),
        (361, 0),
    }
    report = dict(
        inventory_sha256=sha(INVENTORY),
        sha256={k: sha(p) for k, p in sorted(allfiles.items())},
        maple_imports=references(allfiles),
        entries=entries,
    )
    return report


def summary_rows(report):
    rows = report["entries"]
    points = [(p["scaled_difference"], r["index"]) for r in rows for p in r["points"]]
    print("coefficients", sum(r.get("archive_checks", {}).get("native_terms", 0) for r in rows))
    print("numerator groups", sum(r.get("maple_numerators", 0) for r in rows))
    print("roles", Counter(r["formula_role"] for r in rows))
    print("largest differences", sorted(points, reverse=True)[:7])
    print(
        "max assembly",
        max((abs(p["assembly_difference"]), r["index"]) for r in rows for p in r["points"]),
    )
    print(
        "max reassembled",
        max(
            (abs(p["reassembled"] - p["graph_value"]), r["index"])
            for r in rows
            for p in r["points"]
        ),
    )
    print(
        "fresh repeats",
        [
            (r["index"], t["point"], round(t["signed_errors"], 3))
            for r in rows
            for t in r.get("new_integrations", [])
        ],
    )


def table(report, scope):
    lines = [
        "| Integral | Maple expression | Role | Archive | Largest stored deviation |",
        "|---|---|---|---|---:|",
    ]
    for r in report["entries"]:
        if r["scope"] != scope:
            continue
        i = r["index"]
        archive = "[grades](" + r["archive"] + ")" if r["archive"] else "—"
        level = max(abs(p["signed_errors"]) for p in r["points"])
        tag = f"{level:.2f}"
        if level >= 3:
            tag = f"**{tag}**"
        lines.append(
            f"| [I{i}]({r['summary']}) | [\u0060{r['expression']}\u0060]({r['program']}) | {r['formula_role']} | {archive} | {tag} |"
        )
    return "\n".join(lines)


def repeats(report):
    lines = [
        "| Integral | Graph point | Stored deviation | Fresh estimate | Fresh deviation |",
        "|---|---|---:|---:|---:|",
    ]
    for r in report["entries"]:
        for test in r.get("new_integrations", []):
            p = r["points"][test["point"]]
            lines.append(
                f"| I{r['index']} | ({test['u']}, {test['v']}) | {p['signed_errors']:+.2f} | {test['mean']:.5f} ± {test['error']:.5f} | {test['signed_errors']:+.2f} |"
            )
    return "\n".join(lines)


def write(report, dest):
    dest.mkdir(exist_ok=True, parents=True)
    md = (HERE / "overview.md.in").read_text()
    for tag, body in [
        ("INVENTORY", table(report, "inventory")),
        ("AUXILIARY", table(report, "auxiliary")),
        ("REPEATS", repeats(report)),
    ]:
        assert md.count("{{" + tag + "}}") == 1
        md = md.replace("{{" + tag + "}}", body)
    (dest / "README.md").write_text(md)
    (dest / "catalogue.json").write_text(json.dumps(report, indent=2, allow_nan=False) + "\n")


if __name__ == "__main__":
    data = collect(Path(sys.argv[1]))
    summary_rows(data)
    if len(sys.argv) > 2:
        write(data, Path(sys.argv[2]))
