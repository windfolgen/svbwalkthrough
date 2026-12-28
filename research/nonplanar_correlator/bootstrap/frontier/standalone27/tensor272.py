"""Direct exact integrability and S reflection of all native words, without using the bootstrap matrices."""
from collections import defaultdict
from math import prod,lcm
from pathlib import Path
import sympy as s
import sys,json,gzip
from flint import fmpq

x,y,u,v,d=s.symbols('x y u v d')
a=[x,y,1-x,1-y,x-y,1-x*y,x+y-x*y,x+y-1]
e0,e1,e2,e3,e4,e5,e6,e7=[s.Matrix([r]) for r in s.eye(8).tolist()]
p=e0+e1
H=s.Matrix.vstack(p,2*(e2+e3)-p,e0-e1,2*(e2-e3)-e0+e1,2*e4-p,2*e5-p,e6+e7-p,e6-e7)
def reflection():
    S=s.Matrix.vstack(e0-e2,e1-e3,-e2,-e3,e4-e2-e3,e7-e2-e3,e6-e2-e3,e5-e2-e3)
    for j,t in enumerate(a):
        f=t.subs({x:x/(x-1),y:y/(y-1)},simultaneous=True)
        assert s.cancel(f/prod(q**k for q,k in zip(a,S.row(j)))) in (1,-1)
    T=H*S*H.inv()
    assert T*T==s.eye(8) and all(z.is_Integer for z in 2*T)
    return [[(k,int(2*r)) for k,r in enumerate(row) if r] for row in T.tolist()]
def wedges():
    # Clear the product of the eight letters just once, including for the diagonal entries.
    W=s.zeros(8)
    for i,f in enumerate(a):
        for j,g in enumerate(a):
            if i<j:
                W[i,j]=(f.diff(x)*g.diff(y)-g.diff(x)*f.diff(y))*prod(t for k,t in enumerate(a) if k not in (i,j))
    P=H*(W-W.T)*H.T
    coeffs=[s.Poly(q,x,y).as_dict() for q in P]
    keys=sorted(set().union(*coeffs))
    R=s.Matrix([[int(q.get(k,0)) for q in coeffs] for k in keys])
    basis=R[list(R.T.rref()[1]),:]
    return [[int(r) for r in q] for q in basis.tolist()]
def coefficients(F):
    G=[s.cancel(f.subs({u:u/v,v:1/v,d:-d/v},simultaneous=True)/v) for f in F]
    Q=[s.fraction(s.cancel(f)) for f in F+G]
    L=s.lcm([t for _,t in Q])
    gram=d**2-(1-u-v)**2+4*u*v
    Z=[s.Poly(s.rem(s.cancel(L*f/t),gram,d),u,v,d).as_dict() for f,t in Q]
    keys=sorted(set().union(*Z))
    R=s.Matrix([[q.get(k,0) for q in Z] for k in keys])
    # Each coefficient now has degree at most one in d.
    n=len(F)
    C=R[:,:n]
    rows=list(C.T.rref()[1])
    assert len(rows)==n,(n,len(rows))
    T=C[rows,:].inv()*R[rows,n:]
    assert C*T==R[:,n:] and T*T==s.eye(n)
    h=lcm(*(int(c.q) for c in T))
    return h,[[(j,int(h*r)) for j,r in enumerate(row) if r] for row in T.T.tolist()]
def transform(q,k,T):
    for j in range(k):
        m=defaultdict(int)
        for w,c in q.items():
            l,r=w[:j],w[j+1:]
            for b,t in T[w[j]]:
                m[l+(b,)+r]+=t*c
        q={w:c for w,c in m.items() if c}
    return q
def integrable(q,k,W):
    if not q or k<2:return 0
    # Pack the independent wedge coefficients into Python integers. A fixed
    # suffix/prefix pair has at most 64 terms, so zero digits cannot carry.
    B=1+64*max(map(abs,q.values()))*max(abs(t) for row in W for t in row)
    G=[sum(t*B**j for j,t in enumerate(col)) for col in zip(*W)]
    tested=0
    for r in range(k-1):
        out=defaultdict(int)
        for w,t in q.items():
            g=G[8*w[r]+w[r+1]]
            if g:out[w[:r]+w[r+2:]]+=g*t
        assert not any(out.values()),(r,next((w for w,t in out.items() if t),None))
        tested+=len(out)
    return tested
def check(name,sec,data,T,W):
    deg={'bare':0,'zeta3':3,'zeta5':5,'zeta3_squared':6,'zeta7':7}
    assert set(data)==set(deg)
    report=[]
    for w in sorted({n for n,f in sec}):
        ids=[j for j,(n,f) in enumerate(sec) if n==w]
        h,C=coefficients([sec[j][1] for j in ids])
        for grade in deg:
            k=w-deg[grade]
            raw=[data[grade][j] for j in ids]
            if not any(raw):continue
            den=lcm(*(int(r.q) for q in raw for r in q.values()))
            out=[defaultdict(int) for j in ids]
            tests=count=0
            for i,ws in enumerate(raw):
                q={tuple(map(int,key)):int(t.p)*(den//int(t.q)) for key,t in ws.items() if t}
                assert all(len(key)==k for key in q)
                count+=len(q)
                tests+=integrable(q,k,W)
                for key,val in q.items():out[i][key]-=h*2**k*val
                m=transform(q,k,T)
                for j,b in C[i]:
                    for key,val in m.items():out[j][key]+=b*val
            bad=[sum(bool(t) for t in a0.values()) for a0 in out]
            assert not any(bad),(name,w,grade,bad)
            print(name,w,grade,count,'words',tests,'wedge groups, S exact',flush=True)
            report.append(dict(weight=w,grade=grade,words=count,nontrivial_wedge_groups=tests))
    return dict(passed=True,weight_grades=report,words=sum(r['words'] for r in report),wedge_rank=len(W))
def run():
    assert __debug__
    T,W=reflection(),wedges()
    print('wedge rank',len(W))
    for name in ('B253','R324'):
        if len(sys.argv)>1:
            blob=json.load(gzip.open(Path(sys.argv[1])/('I'+name[1:]+'_grades.json.gz')))
            sec=[(n,s.sympify(f,locals={'u':u,'v':v,'d':d})) for n,f in blob['sectors']]
            data={g:[{tuple(key):fmpq(t) for key,t in a0['words']} for a0 in A] for g,A in blob['grades'].items()}
        else:
            import core
            sectors,vals,sol,rep=core.read(name+'_final.pkl')
            sec=[(n,s.sympify(str(f),locals={'u':u,'v':v,'d':d})) for n,f,*_ in sectors]
            data={g:[q for q,sys0 in A] for g,A in sol.items()}
        result=check(name,sec,data,T,W)
        print(name,result['words'],'words passed')
        path=Path('results')/('tensor272_'+name+'.json')
        if path.exists():assert json.loads(path.read_text())==result
        else:
            with path.open('x') as file:file.write(json.dumps(result,indent=2)+'\n')
if __name__=='__main__':run()
