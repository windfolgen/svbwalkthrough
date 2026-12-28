"""Banked I33 and I34 kernels on the Euclidean rays. Write only to a separate comparison directory."""

import json
import os
import re
import subprocess
import sys
from fractions import Fraction
from pathlib import Path

import numpy as np

from maple import LIB, MAPLE
from native import only, program


def maple(src):
    p = subprocess.run(
        ["timeout", "-k", "8", "1150", str(MAPLE), "-q"], input=src, text=True, capture_output=True
    )
    assert not p.returncode and not re.search("Error,|syntax error", p.stdout + p.stderr), (
        p.stdout[-510:],
        p.stderr[-480:],
    )
    return p.stdout


def gl33(k, n, exp, dest):
    x, w = np.polynomial.legendre.leggauss(n)
    x = (x + 1) / 2
    w = exp * w * 0.5 * x ** (exp - 1)
    x = x**exp
    pts = ",".join(str(Fraction(float(t)).limit_denominator(10**13)) for t in x)
    wg = ",".join(str(Fraction(float(t)).limit_denominator(10**13)) for t in w)
    uv = ["3/10,2/5", "3/5,3/10"][k]
    # Insert symbols for the two kernels only after converting them to evaluable hyperlogs.
    code = f'''Digits:=30: kernelopts(numcpus=1): currentdir("{LIB}"):
read "HyperlogProcedures":
read "{program(33)}":
hA:=Convert(I33CA,i,[z,zz]): hM:=Convert(I33CM,i,[z,zz]):
I33CA:=va: I33CM:=vm:
u0,v0:={uv}: al:=(1+u0-v0)/2: q:=al+I*sqrt(u0-al^2): qb:=conjugate(q):
qp:=rationalize(qb/(qb-1)): qbp:=rationalize(q/(q-1)):
yy:=I*sqrt(4*v0-(u0-v0)^2):
expr:=I33Euclidean(q,qb):
ints:=indets(expr,specfunc(anything,Int)):
if nops(ints)<>1 then error "expected a single integral" end if:
body:=op(1,ints[1]): var:=lhs(op(2,ints[1])):
scale:=subs(ints[1]=1,expr):
if simplify(scale-1/((q-qb)*yy))<>0 then error "ray scale" end if:
xxs:=[{pts}]: wts:=[{wg}]: res:=0:
for j from 1 to nops(xxs) do
 x1:=xxs[j]: z1:=x1*qp: zb1:=x1*qbp:
 Av:=Evaluate(subs([z=z1,zz=zb1],hA),19):
 Mv:=Evaluate(subs([z=z1,zz=zb1],hM),19):
 term:=evalf(subs([var=x1,va=Av,vm=Mv],body)*wts[j]*scale,20):
 res:=res+term:
 printf("NODE %d %.17e %.17e\\n",j,Re(term),Im(term)):
end do:
printf("VALUE %.17e %.17e\\n",Re(res),Im(res)):
quit:
'''
    name = f"ray33_{k}_{n}_{exp}"
    (dest / (name + ".mpl")).write_text(code)
    with (dest / (name + ".log")).open("w") as f:
        pr = subprocess.run(
            ["timeout", "-k", "8", "1400", str(MAPLE), "-q"],
            input=code,
            text=True,
            stdout=f,
            stderr=subprocess.STDOUT,
        )
    text = (dest / (name + ".log")).read_text()
    assert not pr.returncode and not re.search("Error,|syntax error", text), (
        pr.returncode,
        text[-350:],
    )
    values = only(re.findall(r"VALUE (\S+) (\S+)", text))
    return complex(*map(float, values))


def gl34(dest):
    # Recreate the transformed HPLs from the bank at each invocation.
    code = f'''interface(screenwidth=infinity):
Digits:=34: kernelopts(numcpus=1):
currentdir("{LIB}"): read "HyperlogProcedures":
read "{program(34)}":
g:=Transform(I34C1,z=1-z,zz): h:=expand(Convert(g,i,[z,zz])):
printf("HPL %a\\n",h): quit:
'''
    result = maple(code)
    d = dest / "logs"
    d.mkdir(exist_ok=True)
    (d / "hpl").write_text(result)
    os.chdir(dest)
    from onefold import integral

    out = []
    for x, y in ((0.3, 0.4), (0.6, 0.3)):
        a, b = integral(x, y, 80, 240), integral(x, y, 120, 360)
        assert abs(a - b) < 1e-10 and abs(b.imag) < 1e-10
        out.append(float(b.real))
    return out


if __name__ == "__main__":
    dest = Path(sys.argv[1]).resolve()
    dest.mkdir(exist_ok=True, parents=True)
    if sys.argv[2] == "34":
        v = gl34(dest)
        print("34", v)
        (dest / "ray34.json").write_text(json.dumps(v) + "\n")
    else:
        k, n, power = map(int, sys.argv[2:])
        print("33", k, n, power, gl33(k, n, power, dest))
