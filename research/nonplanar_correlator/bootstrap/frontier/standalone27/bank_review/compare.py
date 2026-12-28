"""Compare every projected coefficient and prefactor in the archived Maple numerators."""

import gzip
import json
import re
import sys
from collections import defaultdict
from pathlib import Path

from maple import assignments
from native import BANK, LETTERS, PER, Q, index


def render(terms):
    return "+".join(
        f"({c})" if w == "" else f"({c})*I[z," + ",".join(LETTERS[a] for a in w) + ",0]"
        for w, c in sorted(terms.items())
        if c
    )


def strip(text):
    return re.sub(r"\s", "", text)


def check(p):
    i = index(p)
    a = json.load(gzip.open(p))
    prefix, rows = assignments(i)
    sectors = a.get("sectors", [[8, f] for f in a["prefactors"]])
    dst = a.get("svmpl_words", a.get("projected_fibre"))
    groups = defaultdict(list)
    for j, (w, pf) in enumerate(sectors):
        groups[pf].append(j)
    seen = {}
    for line in rows[:-1]:
        t = re.fullmatch(prefix + r"Numerator\[(\d+)\]:=(.+):", strip(line))
        if t:
            k = int(t[1])
            assert k not in seen
            seen[k] = t[2]
    parts = (
        list(groups.items())
        if len(seen) == len(groups)
        else [(pf, [j]) for j, (_, pf) in enumerate(sectors)]
    )
    assert len(seen) == len(parts), (i, len(seen), len(parts))
    final = []
    errors = []
    for k, (pf, ids) in enumerate(parts, 1):
        terms = []
        for grade in dst:
            if grade == "zeta3_w4":
                continue
            total = defaultdict(Q)
            for j in ids:
                for w, c in dst[grade][j].items():
                    total[w] += Q(c)
            v = render(total)
            if v:
                terms.append("(" + PER[grade] + ")*(" + v + ")")
        expect = "+".join(terms) or "0"

        def summands(v):
            return sorted(re.split(r"\+(?=\((?:1|f\[[357]\](?:\^2)?)\)\*\()", v))

        if summands(expect) != summands(seen[k]):
            pos = next(
                (j for j, (x, y) in enumerate(zip(expect, seen[k])) if x != y),
                min(len(expect), len(seen[k])),
            )
            errors.append((k, pos, expect[pos : pos + 44], seen[k][pos : pos + 44]))
        final.append(f"({pf.replace('**', '^')})*{prefix}Numerator[{k}]")
    end = prefix + ":=subs([u=z*zz,v=(1-z)*(1-zz),d=z-zz]," + strip("+".join(final)) + ")"
    w7 = next((strip(x) for x in rows if "SVWeight7 :=" in x), None)
    if w7:
        end += "+" + prefix + "Weight7"
    if strip(rows[-1]) != end + ":":
        errors.append(("assembly", strip(rows[-1])[:94], end[:94]))
    if "zeta3_w4" in dst:
        tail = []
        for j, entries in enumerate(dst["zeta3_w4"]):
            if entries:
                tail.append(
                    "("
                    + sectors[j][1].replace("**", "^")
                    + ")*(f[3])*("
                    + render({w: Q(c) for w, c in entries.items()})
                    + ")"
                )
        extra = (
            prefix + "Weight7:=subs([u=z*zz,v=(1-z)*(1-zz),d=z-zz]," + strip("+".join(tail)) + "):"
        )
        if w7 != extra:
            errors.append(("weight7", extra[:95], w7[:95]))
    elif w7 and w7 != prefix + "Weight7:=0:":
        labels = {
            "phi1": "f[5]*(-I[z,0,1,0]+I[z,1,0,0])/(z-zz)",
            "phi2_12": "f[3]*(I[z,0,0,1,0,0]-I[z,0,1,0,0,0])/(z-zz)",
            "phi2_13": "f[3]*(I[z,0,0,1,0,0]-I[z,0,0,1,1,0]-I[z,1,0,1,0,0]+I[z,1,0,1,1,0]-I[z,0,1,0,0,0]+I[z,0,1,0,1,0]+I[z,1,1,0,0,0]-I[z,1,1,0,1,0])/(z-zz)",
            "vu_phi2_23": "((1-z)*(1-zz)/(z*zz))*f[3]*(-6*I[z,1,0]*f[3]+I[z,1,0,1,1,0]-I[z,1,1,0,1,0])/(z-zz)",
        }
        extra = (
            prefix
            + "Weight7:="
            + "+".join("(" + c + ")*(" + labels[k] + ")" for k, c in a["weight7"].items())
            + ":"
        )
        if w7 != extra:
            errors.append(("weight7", extra[:95], w7[:95]))
    elif a.get("weight7"):
        errors.append(("missing weight7", a["weight7"]))
    if errors:
        print("mismatch", i, len(errors), errors[:1])
    return dict(prefix=prefix, groups=len(parts), errors=errors, weight7=a.get("weight7") or {})


def run():
    results = {index(p): check(p) for p in sorted(BANK.glob("*_grades.json.gz"), key=index)}
    Path(sys.argv[1]).write_text(json.dumps(results, indent=1) + "\n")
    print(len(results), "Maple comparisons", sum(not q["errors"] for q in results.values()), "pass")


if __name__ == "__main__":
    run()
