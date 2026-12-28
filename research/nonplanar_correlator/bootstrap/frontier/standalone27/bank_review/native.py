"""Exact archive checks without loading any pickle or external graph tables.
Requires python-flint and sympy. Parallelism is restricted to two workers.
"""

import gc
import gzip
import hashlib
import json
import re
import sys
import time
import traceback
from collections import defaultdict
from concurrent.futures import ProcessPoolExecutor
from functools import lru_cache
from math import lcm
from pathlib import Path

from flint import fmpq as Q

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from tensor272 import integrable, wedges

PROJECT = HERE.parents[3]
BANK = PROJECT / "build/full_solutions"
PER = {
    "bare": "1",
    "zeta3": "f[3]",
    "zeta5": "f[5]",
    "zeta3_squared": "f[3]^2",
    "zeta7": "f[7]",
    "zeta3_w4": "f[3]",
}
DEG = dict(zip(PER, [0, 3, 5, 6, 7, 3]))
# Residues at fixed zz in the eight native dlogs.
RES = [
    {"0": 1},
    {"0": -1, "1": 2},
    {"0": 1},
    {"0": -1, "1": 2},
    {"0": -1, "B": 2},
    {"0": -1, "R": 2},
    {"0": -1, "C": 1, "D": 1},
    {"C": -1, "D": 1},
]
LETTERS = {"0": "0", "1": "1", "B": "zz", "R": "1/zz", "C": "1-zz", "D": "zz/(zz-1)"}


def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()


def index(p):
    return int(re.search(r"\d+", p.name)[0])


def only(paths):
    values = list(paths)
    if len(values) != 1:
        raise ValueError(values)
    return values[0]


def summary(i):
    return BANK / f"I{i}_summary.json"


def program(i):
    if i == 337:
        return BANK / "R302_svmpl.mpl"
    if i == 302:
        return BANK / "A302_svmpl.mpl"
    return only(p for p in BANK.glob("*.mpl") if index(p) == i and "helpers" not in p.name)


def clear(q):
    return {w: t for w, t in q.items() if t}


@lru_cache(None)
def wedge_basis():
    return wedges()


def native(system):
    """Propagate the last output back to the one-dimensional unit, clearing each layer over Z."""
    v = {(0, ()): 1}
    assert len(system[-1]) == 1
    total = 1
    for s, layer in enumerate(reversed(system)):
        mat = [[(j, a, Q(t)) for j, a, t in row] for row in layer]
        den = lcm(*(int(c.q) for row in mat for j, a, c in row))
        total *= den
        dim = len(system[-s - 2]) if s + 1 < len(system) else 1
        assert all(0 <= j < dim and 0 <= a < 8 for row in mat for j, a, c in row)
        mat = [[(j, a, int(c.p) * (den // int(c.q))) for j, a, c in row] for row in mat]
        tmp = defaultdict(int)
        for (k, w), t in v.items():
            for j, a, c in mat[k]:
                tmp[j, (a,) + w] += t * c
        v = clear(tmp)
    assert all(j == 0 for j, w in v)
    return {w: Q(t, total) for (j, w), t in v.items()}


def project(q, n):
    """Apply each residue map to the actual native word table with exact integer arithmetic."""
    r = q
    for i in range(n):
        tmp = defaultdict(int)
        for w, t in r.items():
            for b, c in RES[w[i]].items():
                tmp[w[:i] + (b,) + w[i + 1 :]] += c * t
        r = clear(tmp)
    return {"".join(reversed(w)): t for w, t in r.items()}


def check(p):
    i = index(p)
    raw = json.load(gzip.open(p))
    s = json.loads(summary(i).read_text())
    assert s["index"] == i and raw["index"] == {111: 9111, 132: 9132}.get(i, i)
    info = dict(
        archive=p.name,
        identifier=raw["index"],
        sha256=sha(p),
        native_terms=0,
        projected_terms=0,
        systems=0,
        groups=0,
        grades={},
        missing_system=[],
    )
    sv = raw.get("svmpl_words", raw.get("projected_fibre"))
    assert set(sv) == (set(PER) if i == 240 else set(PER) - {"zeta3_w4"}), (i, list(sv))
    assert i == 146 or set(raw["grades"]) == set(sv)
    sectors = raw.get("sectors", [[8, f] for f in raw["prefactors"]])
    for g, rows in sv.items():
        assert len(rows) == len(sectors), (i, g, len(rows), len(sectors))
        if i != 146:
            assert len(raw["grades"][g]) == len(rows)
        count = 0
        for j, (words, (w, pf)) in enumerate(zip(rows, sectors)):
            n = 4 if g == "zeta3_w4" else w - DEG[g]
            dst = {v: Q(c) for v, c in words.items()}
            assert all(len(v) == n and set(v) <= set(LETTERS) and c for v, c in dst.items()), (
                i,
                g,
                j,
                n,
            )
            info["projected_terms"] += len(dst)
            if i == 146:
                continue
            b = raw["grades"][g][j]
            vals = {tuple(key): Q(t) for key, t in b["words"]}
            assert len(vals) == len(b["words"])
            assert all(
                len(key) == n and all(isinstance(m, int) and 0 <= m <= 7 for m in key)
                for key in vals
            ), (i, g, j, n)
            vals = clear(vals)
            if b.get("system"):
                assert len(b["system"]) == n and native(b["system"]) == vals, ("system", i, g, j)
                info["systems"] += 1
            elif vals and n > 0:
                info["missing_system"].append([g, j])
            if not vals:
                assert not dst, (i, g, j, "empty")
                continue
            den = lcm(*(int(v.q) for v in vals.values()))
            q = {k: int(v.p) * (den // int(v.q)) for k, v in vals.items()}
            info["groups"] += integrable(q, n, wedge_basis())
            proj = {k: Q(t, den) for k, t in project(q, n).items()}
            assert proj == dst, (i, g, j, "projection", len(proj), len(dst))
            count += len(q)
        info["native_terms"] += count
        info["grades"][g] = count
    return info


def one(p):
    i = index(p)
    t = time.monotonic()
    try:
        r = check(p)
        print(
            "PASS",
            i,
            r["native_terms"],
            r["systems"],
            len(r["missing_system"]),
            round(time.monotonic() - t, 2),
            flush=True,
        )
    except Exception:
        r = {"error": traceback.format_exc()}
        print("FAIL", i, r["error"][-210:], flush=True)
    gc.collect()
    return i, r


def run(dest, ids=None):
    assert __debug__
    files = sorted(BANK.glob("*_grades.json.gz"), key=index)
    assert len(files) == len(set(map(index, files))) == 122
    dest.mkdir(exist_ok=True, parents=True)
    tasks = [p for p in files if not ids or index(p) in ids]
    bad = []
    with ProcessPoolExecutor(max_workers=2) as ex:
        for i, r in ex.map(one, tasks):
            (dest / f"{i}.json").write_text(json.dumps(r, indent=1) + "\n")
            if "error" in r:
                bad.append(i)
    if bad:
        raise RuntimeError(bad)


if __name__ == "__main__":
    run(Path(sys.argv[1]), list(map(int, sys.argv[2:])))
