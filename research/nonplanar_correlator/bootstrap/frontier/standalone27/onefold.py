"""Evaluate the banked I34 after w=1-z by convergent HPL series, integrating s=t^4."""
from pathlib import Path
import numpy as np
from scipy.special import zeta
from functools import lru_cache
import re, json, math
R=Path('results')
def parse():
    h=Path('logs/hpl').read_text().split('HPL ')[1].strip()
    for term in re.findall(r'[+-]?[^+-]+',h):
        c=1;w={'z':(),'zz':()}
        if term.startswith('-'):c=-1
        for tok in term.lstrip('+-').split('*'):
            if tok.isdigit():c*=int(tok)
            elif tok=='f[3]':c*=zeta(3,1)
            else:
                m=re.fullmatch(r'i\[(zz?),([01,]+),0\]',tok)
                assert m and not w[m[1]],term
                w[m[1]]=tuple(map(int,m[2].split(',')))
        yield c,w['z'],w['zz']
terms=list(parse())
def integral(u,v,n=64,cut=192,rev=False):
    if v>1:return integral(u/v,1/v,n,cut,rev)
    x=(1+u-v)/2
    z=x+1j*math.sqrt(u-x*x)
    t,w=np.polynomial.legendre.leggauss(n);t=(t+1)*.5
    s=t**4
    a=(1-z)*s
    T=a[None,:]**np.arange(cut)[:,None]
    L=np.log(a)[None,:]**np.arange(8)[:,None]
    @lru_cache(None)
    def series(key):
        # coefficient of a^m log^h(a); derivative 1/a or -1/(1-a).
        val=np.zeros((cut,8))
        if not key:val[0,0]=1;return val
        f=series(key[1:])
        if key[0]:
            val[1:]=-np.cumsum(f[:-1],axis=0)
        else:
            val[1:]=f[1:]
            val[0,1:]=f[0,:7]/np.arange(1,8)
        for h in reversed(range(8)):
            if h<7:val[1:,h]-=(h+1)*val[1:,h+1]
            val[1:,h]/=np.arange(1,cut)
        return val
    @lru_cache(None)
    def get(k):return np.sum((series(k[::-1] if rev else k).T@T)*L,axis=0)
    kern=sum(c*get(i)*get(j).conjugate() for c,i,j in terms)
    ans=-2*v/(z-z.conjugate())*sum(w*2*t**3*kern/(1-v*s**2))
    series.cache_clear();get.cache_clear()
    return ans
if __name__=='__main__':
    pts=[(.3,.4),(.6,.3)]
    result=[]
    for u,v in pts:
        row=[]
        for a,b in [(u,v),(v,u),(1/u,v/u)]:
            x=integral(a,b);y=integral(a,b,96,300)
            print(a,b,x,y,abs(x-y))
            assert abs(x-y)<1e-10 and abs(y.imag)<1e-10
            row.append(y.real)
        result.append(row)
    assert abs(result[0][0]-32.3943868011182)<1e-4 and abs(result[1][0]-25.282902322465)<1e-4
    (R/'onefold.json').write_text(json.dumps(result))
