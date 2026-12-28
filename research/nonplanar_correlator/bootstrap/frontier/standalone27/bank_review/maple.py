"""Recompute the Maple expressions on complete numerators before point substitution."""

import os
import re
import subprocess
import sys
from pathlib import Path

from native import only, program

MAPLE = Path(os.environ.get("MAPLE", "/home/ana/maple2023/bin/maple"))
LIB = Path(os.environ.get("HYPERLOG_DIR", "/home/ana/maple/HyperlogProcedures08"))


def assignments(i):
    text = program(i).read_text()
    prefix = only(set(re.findall(r"^(\w+SV)Numerator\[", text, re.M))) if i != 269 else "I269SV"
    pattern = r"^" + prefix + r"(?:Numerator\[\d+\]|Weight7)?\s*:=\s*[^:]+:"
    rows = re.findall(pattern, text, re.M)
    assert rows and rows[-1].startswith(prefix + " "), (i, rows[-1][:100])
    return prefix, rows


def script(i):
    prefix, rows = assignments(i)
    lines = [
        "interface(screenwidth=1000): kernelopts(numcpus=1): Digits:=30:",
        f'currentdir("{LIB}"): read "HyperlogProcedures":',
        *rows,
    ]
    # Keep f symbolic and convert each complete numerator. The moving letters
    # must cancel in the integrable linear combination before evaluation.
    numbered = [
        t.split(" :=")[0]
        for t in rows
        if "Numerator[" in t.split(":=")[0] or "Weight7" in t.split(":=")[0]
    ]
    if i == 269:
        numbered = [prefix]
    for j, name in enumerate(numbered):
        lines.append(f"h{j}:=Convert({name},i,[z,zz]):")
    for k, uv in enumerate(["3/10,2/5", "3/5,3/10"] + (["7/10,4/5"] if i == 146 else [])):
        lines.extend(
            [f"u0,v0 := {uv}:", "al:=(1+u0-v0)/2: z0:=al+I*sqrt(u0-al^2): zz0:=al-I*sqrt(u0-al^2):"]
        )
        for j, name in enumerate(numbered):
            lines.append(f"val{j}:=Evaluate(subs([z=z0,zz=zz0],h{j}),22):")
        instr = rows[-1].split(":=")[1][:-1] if i != 269 else prefix
        for j, name in enumerate(numbered):
            instr = instr.replace(name, "val" + str(j))
        lines.extend(
            [
                f"vv:=evalf(subs([z=z0,zz=zz0],{instr}),22):",
                f'printf("RESULT {i} {k} %.16e %.16e\\n", Re(vv), Im(vv)):',
            ]
        )
    lines.append("quit:")
    return "\n".join(lines) + "\n"


def run(i, work):
    path = work / f"I{i}.mpl"
    path.write_text(script(i))
    out = work / f"I{i}.log"
    with path.open() as inp, out.open("w") as f:
        sp = subprocess.run(
            ["timeout", "-k", "12", "900", str(MAPLE), "-q"],
            stdin=inp,
            stdout=f,
            stderr=subprocess.STDOUT,
        )
    text = out.read_text()
    assert (
        sp.returncode == 0
        and not re.search("Error,|syntax error", text)
        and text.count("RESULT ") == (3 if i == 146 else 2)
    ), (sp.returncode, text[-350:])
    print(i, text[text.index("RESULT ") :].strip(), flush=True)


if __name__ == "__main__":
    dest = Path(sys.argv[1])
    dest.mkdir(exist_ok=True, parents=True)
    for i in sys.argv[2:]:
        run(int(i), dest)
