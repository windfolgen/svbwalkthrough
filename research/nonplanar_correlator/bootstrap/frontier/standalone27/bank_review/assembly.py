"""Audit the graph recombinations using the supplied child values. Numerical quadratures
for the two differential kernels enter through their recorded endpoint data.
"""

import json
from math import isfinite

from native import BANK, index, summary


def kernel(i, t):
    if i == 355:
        return t["B_direct_3457_maple"]
    if i in (111, 132, 146, 240, 257):
        return t[f"maple_r{i}_real"]
    if "maple_real" in t:
        return t["maple_real"]
    if "real" in t:
        return t["real"]
    return next(v for k, v in t.items() if k.endswith("_maple_real"))


def total(i, t):
    return t.get(f"I{i}_total", t.get("I_total", t.get("real")))


def decomposition(i, s, k, F, aux):
    t = s["evals"][k]
    u, v = t["u"], t["v"]
    D = (1 - u - v) ** 2 - 4 * u * v
    alg = t.get("alg_part_GL22", t.get("alg_part_hi"))
    if i in [57, 108, 182, 219, 232, 250]:
        return F + t["elliptic_part"]
    if i == 58:
        return t["I145"] / 2 + t["trials"][-1]["H"] / (2 * u)
    if i == 63:
        return (
            F
            - (
                (1 + u - 3 * v) * t["I29"] / 2
                + (u - 1 - 3 * v) * u * t["I29_u"]
                + 2 * (1 - v) * v * t["I29_v"]
            )
            / u
        )
    if i in [90, 222, 230, 273, 301, 326, 331]:
        return F + alg
    if i == 111:
        return F + t["i33_real"]
    if i == 132:
        return F + t["ab_real"]
    if i == 143:
        return F + t["I137_vu_maple_real"]
    if i == 145:
        return s["quadrature_checks"][-1][k]["T145"] / u
    if i == 146:
        return F / u - t["ab_146_real"]
    if i in [148, 258]:
        A, B, C = t.get("I34_values", aux["I34_values"][k])
        if i == 148:
            return (
                v * F - 2 * ((1 - u + v) * A + v * (1 + u - v) * B / u + (u + v - 1) * C / u)
            ) / D
        return (
            F
            - 2
            * (
                u * (1 - u + v) * (u - v) ** 2 * A
                + ((1 - u) ** 2 - v * (1 + u)) * (u - v) ** 2 * B
                + (u**2 + 6 * u * v + v**2 - u - v) * C
            )
        ) / (D * (u - v) ** 2)
    if i == 170:
        return F - (
            (1 - u - v) * t["I29"] + (u - 1 - 3 * v) * u * t["I29_u"] + 2 * (1 - v) * v * t["I29_v"]
        ) / (4 * u)
    if i == 191:
        return F - t["H34"] / 8
    if i == 213:
        return F + t["I29_GL20"]
    if i == 221:
        return F + t["I22_maple_real"] + alg
    if i == 229:
        return v / u * F + v * (t["I145_uv"] - 2 * t["I26_uv"]) + (t["I145_S"] - 2 * t["I26_S"]) / v
    if i in [234, 343]:
        return (
            F
            + t.get("I156_uv", 0)
            - 2 * (t["I33_vu_1u_over_u"] + t["I33_1u_vu_over_u"])
            + u
            * (
                t["I145_uv"]
                + t["I145_S"] / v**2
                + t["I145_vu"]
                - (2 if i == 234 else 3) * t["I26_vu"]
            )
        )
    if i == 238:
        return F + 3 * t["I58_uv"] - t["I145_uv"] - t["I26_uv"]
    if i == 240:
        return F - t["ab_real"]
    if i == 247:
        return F + t["I136_maple_real"] + t["I13_maple_real"] + alg
    if i == 249:
        return F + t["I235_maple_real"] + t["I105_maple_real"] + alg
    if i == 253:
        return (
            F
            + t["I58_C_over_u"]
            + t["I58_v_over_u_inv_u_over_u"]
            - t["I33_vu_1u_over_u"]
            - t["I33_1u_vu_over_u"]
        )
    if i == 254:
        return (t["I285_total"] - F) / 2
    if i == 257:
        return F + t["elliptic_i26_combo_real"]
    if i == 259:
        return F + t["uI118_maple_real"] + t["I91_inv_maple_real"] + alg
    if i == 261:
        return F + t["I158_maple_real"] + t["I50_maple_real"] + alg
    if i == 267:
        return F + t["I45_vu_maple_real"] + t["I143_vu_maple_real"] + alg
    if i == 274:
        return F + t["I206_maple_real"] + t["I228_maple_real"] / u + alg
    if i == 275:
        return F + t["I137_maple_real"] + t["I136_maple_real"] + alg
    if i == 284:
        return (
            F
            + 2 * t["I158_maple_real"]
            + 2 * v / u * (t["I260_vu_real"] - t["I49_uv_maple_real"])
            - 2 * t["I49_s_maple_real"] / (u * v)
            + 2 * u * t["I26_vu_deg24"]
        )
    if i == 285:
        return F + 2 * t["I143_vu_maple_real"] + t["elliptic_i26_deg24"]
    if i == 286:
        return F + t["I170"] + t["I213"] + 3 * t["I29"]
    if i == 288:
        return F + 2 * t["I191_total"]
    if i == 292:
        return (
            F
            + t["I58_C_over_u"]
            + t["I58_v_over_u_inv_u_over_u"]
            - u * (t["I26_uv"] + t["I26_S"] / v**2)
        )
    if i == 294:
        return F + t["I58_C_over_u"] - u * t["I26_uv"]
    if i == 297:
        return (
            v
            / 2
            * (
                F
                + t["I308_uv"]
                + 2 * t["I58_C_over_u"]
                - 32 * t["I58_uv"]
                + (16 - u) * t["I145_uv"]
                + 2 * t["I63_uv"]
                - ((v - 1) / u + 3) * t["I29"]
                + 8 * t["I170_uv"]
            )
        )
    if i == 302:
        return (F + t["I58_C_over_u"]) / v
    if i == 306:
        return F + t["R90_crossed_over_u"] + t["I87_crossed_over_u"] + alg
    if i == 308:
        return F + t["I156_uv"] + u * t["I145_uv"] + 2 * (t["I58_C_over_u"] - t["I33_vu_1u_over_u"])
    if i == 312:
        return F + t["R132_crossed_sum_over_u"] + alg
    if i == 324:
        return F + t["I253_total"] + t["I63_total"]
    if i == 337:
        return (2 * t["A302"] - F + 4 * t["I58"] + (u / v - 2) * t["I145"]) / v
    if i == 344:
        return u / v * F + u * (t["I145_vu"] - 2 * t["I26_vu"])
    if i == 346:
        return (
            F
            + t["I58_C_over_u"]
            + 3 * t["I58_v_over_u_inv_u_over_u"]
            - u / v**2 * (t["I145_S"] + t["I26_S"])
        )
    if i == 353:
        return F + t["P248_maple_real"] + t["P87_maple_real"]
    if i == 355:
        return F - t["E_3457_real"] + t["I231_1vuv_maple"] / v + t["I90_1vuv_total"]
    if i == 359:
        return F - 4 * (v * t["I33_uv"] + t["I33_u_over_v_inv_v"] / v) + 4 * v * t["I145_vu"]
    if i == 361:
        return F + 2 * t["I269"] - 2 * t["I53"] - 16 * t["T33"] + 16 * t["T26"]
    assert not s.get("decomposition") and not s.get("exact_decomposition"), i
    return F


def aux_data():
    return {"I34_values": [e["I34_values"] for e in json.loads(summary(148).read_text())["evals"]]}


def benchmark(i, s, k, aux, replay=None):
    e = s["evals"][k]
    f = kernel(i, e)
    a = total(i, e)
    assert (
        all(isfinite(q) for q in (a, f, e["trillo"], e["trillo_err"], e["z_score"]))
        and e["trillo_err"] > 0
    )
    z = (a - e["trillo"]) / e["trillo_err"]
    assert abs(z - e["z_score"]) <= 0.000051 if i == 184 else abs(z - e["z_score"]) < 0.000001
    g = decomposition(i, s, k, f, aux)
    r = dict(
        u=e.get("graph_u", e["u"]),
        v=e.get("graph_v", e["v"]),
        kernel_u=e.get("kernel_u", e["u"]),
        kernel_v=e.get("kernel_v", e["v"]),
        formula_value=f,
        graph_value=a,
        stored_integration=e["trillo"],
        stored_error=e["trillo_err"],
        signed_errors=z,
        assembly_difference=g - a,
    )
    if replay is not None:
        r.update(
            replayed=float(replay.real),
            imaginary=float(replay.imag),
            scaled_difference=abs(replay - f) / max(1, abs(f)),
            reassembled=decomposition(i, s, k, replay.real, aux),
        )
    return r


if __name__ == "__main__":
    aux = aux_data()
    for p in sorted(BANK.glob("*_summary.json"), key=index):
        i = index(p)
        s = json.loads(p.read_text())
        for k in range(len(s["evals"])):
            try:
                r = benchmark(i, s, k, aux)
                if abs(r["assembly_difference"]) > 1e-8:
                    print(i, k, r["assembly_difference"])
            except Exception as e:
                print(i, k, repr(e))
