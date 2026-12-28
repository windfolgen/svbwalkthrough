"""Evaluate the native system by a Frobenius expansion followed by ordinary Taylor discs."""

import gzip
import json
import re
import subprocess
import sys
import time
from collections import defaultdict
from math import sqrt
from pathlib import Path

import numpy as np
import sympy as sy
from scipy.sparse import csr_matrix
from scipy.special import zeta

from maple import LIB, MAPLE, assignments
from native import BANK, Q, index, only, summary

COST = {
    "bare": 1.0,
    "zeta3": zeta(3, 1),
    "zeta3_w4": zeta(3, 1),
    "zeta5": zeta(5, 1),
    "zeta3_squared": zeta(3, 1) ** 2,
    "zeta7": zeta(7, 1),
}


def matrices(raw):
    # A separate triangular block for each sector and period. All share the unit.
    edges = [[] for i in range(8)]
    dim = 1
    weights = defaultdict(lambda: defaultdict(float))
    for grade, rows in raw["grades"].items():
        for j, row in enumerate(rows):
            system = row.get("system")
            if not system:
                if row["words"]:
                    [[word, value]] = row["words"]
                    assert not word
                    weights[j][0] += COST[grade] * float(Q(value))
                continue
            last = [0]
            for layer in system:
                current = list(range(dim, dim + len(layer)))
                dim += len(layer)
                for nxt, seq in zip(current, layer, strict=True):
                    for prev, a, q in seq:
                        edges[a].append((nxt, last[prev], float(Q(q))))
                last = current
            weights[j][only(last)] += COST[grade]

    def mat(e):
        if not e:
            return csr_matrix((dim, dim), dtype=float)
        ii, jj, tt = zip(*e)
        return csr_matrix((tt, (ii, jj)), shape=(dim, dim))

    A, B, C, D, E, F, G, H = map(mat, edges)
    # z=r a, zz=r/a. Residues of the eight one-forms on this line.
    M = [2 * A - 2 * B - 2 * F - G + H, 2 * (B + D), 2 * (B - D), 2 * F, 2 * F, G + H, G - H]
    return M, weights


def origin(M, poles, start, order, dtype=complex):
    # Coefficients of (r/start)^n log(r)^k near the tangential basepoint.
    z = M[0]
    q = np.zeros((z.shape[0], 9), dtype)
    q[0, 0] = 1
    for k in range(1, 9):
        q[:, k] = (z @ q[:, k - 1]) / k
    L = np.log(start) ** np.arange(9)
    value = q @ L
    state = [np.zeros_like(q) for a in poles]
    for n in range(1, order + 1):
        b = np.zeros_like(q)
        for j, a in enumerate(poles):
            state[j] = start / a * (state[j] + q)
            b -= M[j + 1] @ state[j]
        # Invert n + d/dL - M0. The block and the L derivative are nilpotent.
        q = b / n
        inc = q
        for j in range(1, 17):
            term = z @ inc
            term[:, :8] -= inc[:, 1:] * np.arange(1, 9)
            inc = term / n
            q = q + inc
            if not inc.any():
                break
        value += q @ L
    return value


def transport(M, u, v, order, side):
    R = sqrt(u)
    c = (1 + u - v) / (2 * R)
    a = complex(c, sqrt(1 - c * c))
    return along(M, R, a, order, side)


def along(M, R, a, order, side, dtype=complex):
    c = a.real
    poles = np.array([0, 1 / a, a, 1, -1, 2 * c, 1 / (2 * c)], dtype)
    if R <= 0.2 * min(abs(poles[1:])):
        return origin(M, poles[1:], R, order, dtype), R * (a - 1 / a)
    start = min(R, min(abs(poles[1:]))) * 0.095
    Y = origin(M, poles[1:], start, order)

    def advance(x, h, Y):
        coeff = h / (x - poles)
        carry = [np.zeros_like(Y) for p in poles]
        q = Y
        for n in range(1, order + 1):
            nxt = np.zeros_like(q)
            for j, op in enumerate(M):
                carry[j] = coeff[j] * (q - carry[j])
                nxt += op @ carry[j]
            q = nxt / n
            Y = Y + q
        return Y

    x = start
    for end in [R / 2 + side * 0.12j, R]:
        while x != end:
            h = end - x
            maxlen = 0.28 * min(abs(x - poles))
            if abs(h) > maxlen:
                h *= maxlen / abs(h)
            Y = advance(x, h, Y)
            x = end if h == end - x else x + h
    return Y, R * (a - 1 / a)


def weight7(work):
    # The older layout stores some weight-seven terms outside the native archive.
    lines = [
        "interface(screenwidth=1000): kernelopts(numcpus=1): Digits:=30:",
        f'currentdir("{LIB}"): read "HyperlogProcedures":',
    ]
    for i in (182, 183, 217, 218, 237, 257, 263, 300, 332, 349):
        prefix, rows = assignments(i)
        w = only(x for x in rows if x.startswith(prefix + "Weight7 "))
        lines.extend([w, f"h:=Convert({prefix}Weight7,i,[z,zz]):"])
        for k, uv in enumerate(("3/10,2/5", "3/5,3/10")):
            lines.extend(
                [
                    f"u0,v0:={uv}: al:=(1+u0-v0)/2: z0:=al+I*sqrt(u0-al^2): zz0:=conjugate(z0):",
                    "val:=Evaluate(subs([z=z0,zz=zz0],h),22):",
                    f'printf("W7 {i} {k} %.16e %.16e\\n",Re(val),Im(val)):',
                ]
            )
    out = subprocess.run(
        ["timeout", "120", str(MAPLE), "-q"],
        input="\n".join(lines) + "\nquit:\n",
        text=True,
        capture_output=True,
        check=True,
    )
    (work / "weight7.log").write_text(out.stdout + out.stderr)
    assert "Error," not in out.stdout + out.stderr
    data = {
        (int(i), int(k)): complex(float(x), float(y))
        for i, k, x, y in re.findall(r"W7 (\d+) (\d+) (\S+) (\S+)", out.stdout)
    }
    assert len(data) == 20
    return data


def evaluate(p, extras, side, order):
    obj = json.load(gzip.open(p))
    sec = obj.get("sectors", [[8, f] for f in obj["prefactors"]])
    M, W = matrices(obj)
    u, v, d = sy.symbols("u v d")
    out = []
    for k, (X, Y) in enumerate([(0.3, 0.4), (0.6, 0.3)]):
        vals, disc = transport(M, X, Y, order, side)
        acc = extras.get((index(p), k), 0)
        for j, row in W.items():
            f = sy.sympify(sec[j][1], locals=dict(u=u, v=v, d=d))
            acc += complex(f.subs({u: X, v: Y, d: disc})) * sum(a * vals[b] for b, a in row.items())
        out.append(acc)
    return out


if __name__ == "__main__":
    from assembly import kernel

    work = Path(sys.argv[1])
    work.mkdir(exist_ok=True, parents=True)
    extras = weight7(work)
    ids = set(map(int, sys.argv[2:]))
    for p in sorted(BANK.glob("*_grades.json.gz"), key=index):
        i = index(p)
        if i in (146, 257) or (ids and i not in ids):
            continue
        t = time.time()
        s = json.loads(summary(i).read_text())
        a = evaluate(p, extras, 1, 37)
        b = evaluate(p, extras, -1, 42)
        for j, (x, y) in enumerate(zip(a, b, strict=True)):
            v = kernel(i, s["evals"][j])
            print(
                i,
                j,
                x.real,
                x.imag,
                abs(x - y),
                abs(x - v) / max(1, abs(v)),
                round(time.time() - t, 2),
                flush=True,
            )
        (work / f"{i}.json").write_text(
            json.dumps([[[z.real, z.imag] for z in r] for r in (a, b)]) + "\n"
        )
