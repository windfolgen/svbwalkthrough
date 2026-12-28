"""Recover the two integral values from their differential kernels at the bank points."""

import gzip
import json
import sys
from functools import lru_cache
from math import log, sqrt
from pathlib import Path

import numpy as np
from scipy.special import zeta

from native import BANK, summary
from radial import along, matrices


@lru_cache(None)
def inputs_for(i):
    return json.load(gzip.open(BANK / f"I{i}_grades.json.gz"))


@lru_cache(None)
def ops(i):
    obj = inputs_for(i)
    M, W = matrices(obj)
    b = np.zeros((4, M[0].shape[0]))
    for j, weights in W.items():
        row = ["1", "1/d", "u/d", "v/d"].index(obj["sectors"][j][1])
        for col, w in weights.items():
            b[row, col] += w
    return M, b


def kernel_at(i, r, angle, side):
    M, b = ops(i)
    if r < 0.1:
        # Keep the conjugate pair symmetric near the origin where 1/d is large.
        angle = np.clongdouble(angle)
        angle /= abs(angle)
        states, d = along(M, r, angle, 32, side, np.clongdouble)
    else:
        states, d = along(M, r, angle, 32, side)
    P, Q, S, T = b @ states
    return complex(P + (Q + r * r * S + abs(1 - r * angle) ** 2 * T) / d)


@lru_cache(None)
def gl(n):
    x, w = np.polynomial.legendre.leggauss(n)
    return (1 + x) / 2, w / 2


def bracket(u, v, n, side):
    R = sqrt(v)
    c = (1 + v - u) / (2 * R)
    a = complex(c, sqrt(1 - c * c))
    nodes, weights = gl(n)
    return 161 * zeta(7, 1) / 4 + sum(
        4 * w * kernel_at(58, R * t**4, a, side) / t for t, w in zip(nodes, weights)
    )


@lru_cache(None)
def scalar_series(top):
    # P26 equals -1/2 of the scalar sector of K145. Accumulate the powers
    # z^j zz^(n-j) log(|z|)^h using only this sector of the banked system.
    obj = inputs_for(145)
    assert obj["sectors"][0] == [7, "1"]
    M, W = matrices({"grades": {g: row[:1] for g, row in obj["grades"].items()}})
    m0, m1, m2, m3, m4, m5, m6 = M
    assert not (m3 - m4).nnz and not (m5.nnz or m6.nnz)
    size = m0.shape[0]
    f = np.zeros((size, 8, 1))
    f[0, 0, 0] = 1
    for k in range(1, 8):
        f[:, k] = m0 @ f[:, k - 1] / k
    ends = np.zeros(size)
    for j, w in W[0].items():
        ends[j] = -0.5 * w
    E = np.zeros((top + 1, 8, top + 1))
    left = right = last = prev = np.zeros_like(f)
    for n in range(1, top + 1):
        left = np.pad(left + f, ((0, 0), (0, 0), (1, 0)))
        right = np.pad(right + f, ((0, 0), (0, 0), (0, 1)))
        mixed = np.zeros_like(left) if n == 1 else np.pad(prev, ((0, 0), (0, 0), (1, 1)))
        prev, last = last + f, mixed
        rhs = -(
            m1 @ left.reshape(size, -1)
            + m2 @ right.reshape(size, -1)
            + 2 * (m3 @ mixed.reshape(size, -1))
        ).reshape(left.shape)
        f = np.zeros_like(rhs)
        for k in range(7, -1, -1):
            v = rhs[:, k]
            if k < 7:
                v -= (k + 1) * f[:, k + 1]
            t = v / n
            f[:, k] = t
            for j in range(7):
                t = (m0 @ t) / n
                f[:, k] += t
        E[n, :, : n + 1] = (ends @ f.reshape(size, -1)).reshape(8, n + 1)
    assert abs(E[:, 5:]).max() < 2e-12
    return E[:, :5]


def p26(x, top):
    E = scalar_series(top)
    dim = min(top, int(42 / (-log(max(abs(x))))) + 3)
    n = np.arange(dim + 1)[:, None]
    u = (x / x.conjugate()) ** n
    v = x.conjugate() ** n
    y = sum(
        np.log(abs(x)) ** k * np.sum(v * (E[: dim + 1, k, : dim + 1] @ u), axis=0) for k in range(5)
    )
    assert max(abs(y.imag)) < 2e-9
    return y.real


def i26(a, b, n, top):
    # Characteristic parameterization from standalone27/integrate145.py.
    t, w = gl(n)
    rho = ((a - 1) ** 2 + b * b) * (a * a + b * b)
    km = sqrt(sqrt(rho) + 0.25)
    delta = b * b / (1 - 1 / (km * km + a * a - a + b * b + 0.75)) / (km + a - 0.5)
    assert abs(delta - (km - (a - 0.5))) < 1e-10 * km
    h = km - delta * t * t
    F = np.sqrt(rho + h * h)
    g = t * np.sqrt(delta * (km + h) * (1 - 1 / (F + km**2 + 0.25)))
    x = 1 / (h + 0.5 - 1j * g)
    return -((a * a + b * b) ** 2) / (2 * b) * sum(w * p26(x, top) * delta * t / (g * F))


def integrate145(q, side):
    # Begin at the recorded finite endpoint. Integrate back to a with fixed b.
    a, b, limit = q["a"], q["b"], q["Lambda"]
    n, top = q["inner"], q["degree"]
    nodes, weights = gl(q["outer"])
    grid = np.linspace(log(a), log(limit), q["panels"] + 1)
    change = 0
    for l, r in zip(grid, grid[1:]):
        for x, w in zip(nodes, weights):
            A = np.exp(l + x * (r - l))
            U = 1 / (A * A + b * b)
            y = (2 * A - 1) * U
            k = kernel_at(145, sqrt(U), (A + 1j * b) * sqrt(U), side)
            change += w * (r - l) * A * (k / 2 - 2 * y * (2 - y - U) * i26(A, b, n, top))
    tin = i26(a, b, n, top)
    val = (q["F_start"] - change + 4 * q["v"] * tin) / q["v"]
    print(
        "145",
        q["v"],
        q["u"],
        change - q["integral"],
        tin - q["I26_vu"],
        val - q["I145_vu"],
        flush=True,
    )
    return val


if __name__ == "__main__":
    dest = Path(sys.argv[1])
    dest.mkdir(exist_ok=True, parents=True)
    s = json.loads(summary(145).read_text())
    for k, t in enumerate(json.loads(summary(58).read_text())["evals"]):
        u, v = t["u"], t["v"]
        for j in (0, 1):
            side = 1 - 2 * j
            H = bracket(u, v, [32, 44][j], side)
            print("58", u, v, H, H - t["trials"][-1]["H"], flush=True)
            q = s["quadrature_checks"][[1, -1][j]][k]
            assert (q["u"], q["v"]) == (v, u)
            I = integrate145(q, side)
            T = I / 2 + H / (2 * u)
            assert abs(I - q["I145_vu"]) < 1e-5 and abs(H - t["trials"][-1]["H"]) < 1e-6
            (dest / f"{k}-{j}.json").write_text(
                json.dumps({m: [z.real, z.imag] for m, z in [("I145", I), ("H58", H), ("I58", T)]})
                + "\n"
            )
