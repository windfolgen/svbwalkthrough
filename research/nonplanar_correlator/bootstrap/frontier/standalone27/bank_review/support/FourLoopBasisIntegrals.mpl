# Read I26_P7_svmpl.mpl, FourLoopFiniteSV.mpl, fourloopI214.mpl and R260HighLogs.mpl first.
# Characteristic rho=u/v^2. On 0<u<=1, y(x) has positive imaginary part
# between the regular real-diagonal endpoint and the physical upper root.
I26Native := proc(u,v)
 local rho,x0,x,y,qp,qm,d;
 rho:=u/v^2:
 x0:=4/(1+sqrt(1+4*sqrt(rho)))^2:
 y:=sqrt((1+x-rho*x^2)^2-4*x):
 qp:=(1-x+rho*x^2+y)/2: qm:=(1-x+rho*x^2-y)/2:
 d:=sqrt((1+v-u)^2-4*v):
 Int(subs({z=qp,zz=qm},I26P7SV)/y, x=x0..v)/(v*d)
end proc:

# Euclidean conjugate endpoints, including the inverse chart u>1.
I26Euclidean := proc(q,qb)
 local u,v,c,ell;
 u:=q*qb: v:=(1-q)*(1-qb):
 if evalb(q=qb) then
   if evalb(q=0) or evalb(q=1) then error "coincident external points" end if:
   if evalb(is(u>1)=true) then return I26Euclidean(1/qb,1/q)/u^2 end if:
   if evalb(q=-1) then
     ell:=ln(2):
     return 48*ell*polylog(5,1/2)+48*ell^2*polylog(4,1/2)
            -8*Zeta(2)*ell^4-27*Zeta(3)^2/16-57*Zeta(5)*ell/4+8*ell^6/5
   end if:
   return -subs({z=q,zz=qb},I26P7SV)/(2*q*(1-u))
 end if:
 c:=is(u<=1):
 if evalb(c=true) then return I26Native(u,v) end if:
 if evalb(c=false) then return I26Native(1/u,v/u)/u^2 end if:
 piecewise(u<=1,I26Native(u,v),I26Native(1/u,v/u)/u^2)
end proc:

J112SV := I112m26SV:

# J112 = I112-I26 in the original basis.
I112Euclidean := proc(q,qb)
 I26Euclidean(q,qb)+subs({z=q,zz=qb},J112SV)
end proc:

# Original four-loop basis normalization. The common elliptic part is v*I26.
I168Euclidean := proc(q,qb)
 2*(1-q)*(1-qb)*I26Euclidean(q,qb)+subs({z=q,zz=qb},R168SV)
end proc:

# Original basis I260. Its four-cut candidate inherits the assumptions of R260.
I260Euclidean := proc(q,qb)
 local u,v,s,sb;
 u:=q*qb: v:=(1-q)*(1-qb): s:=q/(q-1): sb:=qb/(qb-1):
 (R260SVEuclidean(q,qb)+I168Euclidean(s,sb)+v*I168Euclidean(1-q,1-qb))/u
end proc:

# Auxiliary integrals in the Gram decomposition. Both endpoints transform together.
I38Euclidean := proc(q,qb)
 R260Ladder(q,qb,1)*R260Ladder(q,qb,3)-R260Ladder(q,qb,2)^2/3
end proc:

R260Lb := proc(q,qb)
 q*qb/((1-q)*(1-qb))*R260Ladder(q/(q-1),qb/(qb-1),2)^2
end proc:

R260Lc := proc(q,qb)
 (1-q)*(1-qb)*R260Ladder(1-q,1-qb,2)^2
end proc:

R260GramG := proc(q,qb)
 2*subs({z=q,zz=qb},I214Pv)
end proc:

R260GramH := proc(q,qb)
 local u,v;
 u:=q*qb: v:=(1-q)*(1-qb):
 R260GramM(q,qb)-subs({z=q/(q-1),zz=qb/(qb-1)},R168SV)
 -v*subs({z=1-q,zz=1-qb},R168SV)+R260Lb(q,qb)+R260Lc(q,qb)-v*(1+u-v)*I38Euclidean(q,qb)
end proc:

R260GramK := proc(q,qb)
 R260GramH(q,qb)-((1-q)*(1-qb))^2*I38Euclidean(q,qb)
end proc:

R260GramY0 := proc(q,qb)
 R260GramM(q,qb)-2*(I214Euclidean(q,qb)+I214Euclidean(1/qb,1/q))
end proc:

R260GramT0 := proc(q,qb)
 local u,v;
 u:=q*qb: v:=(1-q)*(1-qb):
 R260GramY0(q,qb)+R260Lb(q,qb)+R260Lc(q,qb)-v*(1+u-v)*I38Euclidean(q,qb)
end proc:

R260GramCa := proc(q,qb)
 q*qb*I260Euclidean(q,qb)-R260Lb(q,qb)-R260Lc(q,qb)
end proc:
