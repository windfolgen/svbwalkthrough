"""Fast inventory verification using the Python standard library. Optional path-local Maple export."""

import argparse
import gzip
import hashlib
import json
import math
import re
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
BANK = ROOT / "build/full_solutions"
SUPPORT = HERE / "support"
INVENTORY = ROOT / "bootstrap/all_122_ls_v3_complete.json"
IMPORT = re.compile(r'(^\s*read\s+")([^"]+)(")', re.M)


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def graph_numbers():
    ids = [row["index"] for row in json.loads(INVENTORY.read_text())["integrals"]]
    assert len(ids) == len(set(ids)) == 122
    return sorted(ids)


def inputs():
    original = {
        p.name: p
        for p in BANK.iterdir()
        if p.is_file() and p.name.endswith((".mpl", "_summary.json", "_grades.json.gz"))
    }
    helpers = {p.name: p for p in SUPPORT.glob("*.mpl")}
    assert not original.keys() & helpers.keys()
    return original, helpers


def references(files):
    tree = {}
    for key, p in files.items():
        if key.endswith(".mpl"):
            r = [Path(m[2]).name for m in IMPORT.finditer(p.read_text())]
            assert all(v in files for v in r), (key, r)
            tree[key] = r

    def visit(k, parents):
        assert k not in parents, k
        for x in tree[k]:
            visit(x, parents | {k})

    for k in tree:
        visit(k, set())
    return {k: v for k, v in sorted(tree.items()) if v}


def export(directory, files):
    dest = directory.resolve()
    assert '"' not in str(dest) and "\n" not in str(dest)
    dest.mkdir(parents=True, exist_ok=False)
    for name, p in files.items():
        if p.suffix != ".mpl":
            continue
        source = p.read_text()
        text = IMPORT.sub(lambda m: m[1] + str(dest / Path(m[2]).name) + m[3], source)
        with (dest / name).open("x") as f:
            f.write(text)
    for p in dest.glob("*.mpl"):
        for m in IMPORT.finditer(p.read_text()):
            assert Path(m[2]).parent == dest and Path(m[2]).is_file()
    print("Maple programs with local paths", dest)


def verify():
    assert __debug__
    catalog = json.loads((BANK / "catalogue.json").read_text())
    raw, supp = inputs()
    assert len(raw) == 373 and len(supp) == 8
    files = {**raw, **supp}
    assert catalog["sha256"] == {k: sha(p) for k, p in files.items()}
    assert catalog["maple_imports"] == references(files)
    assert catalog["inventory_sha256"] == sha(INVENTORY)
    ids = graph_numbers()
    entries = catalog["entries"]
    assert [r["index"] for r in entries] == sorted(ids + [137, 143, 158])
    seen = set()
    nchecks = 0
    repeats = set()
    native = 0
    radial = 0
    for item in entries:
        i = item["index"]
        assert (i in ids) == (item["scope"] == "inventory")
        s = json.loads((BANK / item["summary"]).read_text())
        assert i == s["index"] and s.get("status") in (None, "SOLVED")
        assert item["program"] in raw and item["status_as_stored"] == s.get("status")
        assert item["summary"] == f"I{i}_summary.json"
        assert item["expression"] in raw[item["program"]].read_text()
        assert item["evaluation_method"] == (
            "ray" if i in (33, 34) else "Maple" if i in (146, 257, 269) else "radial"
        )
        seen.update([item["summary"], item["program"], *item.get("helpers", [])])
        if item["archive"]:
            seen.add(item["archive"])
            native += item["archive_checks"]["native_terms"]
            with gzip.open(BANK / item["archive"]) as f:
                while f.read(2**20):
                    pass
        else:
            assert i in (33, 34, 269)
        for t, res in zip(s["evals"], item["points"], strict=True):
            value = t.get(f"I{i}_total", t.get("I_total", t.get("real")))
            assert value == res["graph_value"] and t["trillo"] == res["stored_integration"]
            assert t["trillo_err"] == res["stored_error"] > 0
            z = (value - t["trillo"]) / t["trillo_err"]
            assert abs(z - t["z_score"]) <= 0.000051 and abs(z - res["signed_errors"]) < 1e-10
            assert math.isfinite(res["scaled_difference"]) and res["scaled_difference"] < (
                1e-5 if i in [33, 34] else 1e-8
            )
            assert abs(res["assembly_difference"]) < 1e-6
            f = res["formula_value"]
            reval = complex(res["replayed"], res["imaginary"])
            assert math.isclose(
                abs(reval - f) / max(1, abs(f)),
                res["scaled_difference"],
                rel_tol=1e-10,
                abs_tol=1e-16,
            )
            if item["evaluation_method"] == "radial":
                assert abs(complex(*res["opposite_contour"]) - f) / max(1, abs(f)) < 1e-8
                radial += 1
            if i in (57, 182, 217):
                assert abs(complex(*res["Maple_control"]) - f) / max(1, abs(f)) < 1e-8
            if i in (58, 145):
                assert len(res["kernel_integrations"]) == 2
                for q in res["kernel_integrations"]:
                    assert abs(complex(*q) - value) < 5e-6
            assert abs(res["reassembled"] - value) < (1e-5 if i == 34 else 1e-6)
            assert (res["u"], res["v"]) == (t.get("graph_u", t["u"]), t.get("graph_v", t["v"]))
            assert (res["kernel_u"], res["kernel_v"]) == (
                t.get("kernel_u", t["u"]),
                t.get("kernel_v", t["v"]),
            )
            nchecks += 1
        for r in item.get("new_integrations", []):
            b = item["points"][r["point"]]
            assert (i, r["point"]) not in repeats and r["samples"] == 400000 and r["error"] > 0
            repeats.add((i, r["point"]))
            assert (
                r["index"] == i
                and r["target"] == b["graph_value"]
                and (r["u"], r["v"]) == (b["u"], b["v"])
            )
            assert abs((r["target"] - r["mean"]) / r["error"] - r["signed_errors"]) < 1e-10
    assert seen == set(raw), seen ^ set(raw)
    assert nchecks == 251 and native == 7301066 and radial == 240
    assert repeats == {
        (137, 0),
        (146, 0),
        (269, 0),
        (269, 1),
        (285, 0),
        (285, 1),
        (346, 1),
        (361, 0),
    }
    print(
        "Verified",
        len(ids),
        "inventory entries,",
        len(entries) - len(ids),
        "auxiliary entries,",
        nchecks,
        "benchmark rows and",
        len(files),
        "file hashes",
    )
    return files


if __name__ == "__main__":
    if not __debug__:
        raise SystemExit("Run without -O to keep all the verification checks enabled.")
    parser = argparse.ArgumentParser()
    parser.add_argument("--export", type=Path, help="new directory for Maple programs and helpers")
    args = parser.parse_args()
    files = verify()
    if args.export:
        export(args.export, files)
