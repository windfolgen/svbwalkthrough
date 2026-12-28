# Exact elliptic-subtracted decomposition for nonplanar four-loop basis integral I182:
#   I182(u, v) = (v / 2) * I26(u, v) + R182(u, v)
# where I26(u, v) is the planar four-loop elliptic scalar double-box primitive.
# Below is the exact 1-LS (1/d, C=u) weight-8 svMPL remainder R182(u, v) in space 0.
# Exact svMPL formula for four-loop basis integral R182 (minimal symbol space: 0).

R182SVNumerator[1] := (1)*((1/2)*I[z,0,0,0,0,1,0,0,0,0]+
(-1/2)*I[z,0,0,0,1,0,0,0,0,0]+
(2)*I[z,0,0,0,1,0,0,1,0,0]+
(-2)*I[z,0,0,0,1,0,0,1,1,0]+
(-1)*I[z,0,0,0,1,0,1,0,0,0]+
(-1)*I[z,0,0,0,1,1,0,0,0,0]+
(2)*I[z,0,0,0,1,1,0,0,1,0]+
(2)*I[z,0,0,0,zz,0,0,1,1,0]+
(-2)*I[z,0,0,0,zz,0,1,1,0,0]+
(-2)*I[z,0,0,0,zz,1,0,0,1,0]+
(2)*I[z,0,0,0,zz,1,1,0,0,0]+
(-1)*I[z,0,0,1,0,0,1,0,0,0]+
(2)*I[z,0,0,1,0,0,1,1,0,0]+
(1)*I[z,0,0,1,0,1,0,0,0,0]+
(-2)*I[z,0,0,1,0,1,1,0,0,0]+
(-2)*I[z,0,0,1,1,0,0,1,0,0]+
(2)*I[z,0,0,1,1,0,1,0,0,0])+
(f[3])*((6)*I[z,0,0,0,1,0,0]+
(4)*I[z,0,0,0,1,1,0]+
(6)*I[z,0,0,1,0,0,0]+
(-4)*I[z,0,0,1,0,1,0]+
(-12)*I[z,0,0,1,1,0,0])+
(f[5])*((20)*I[z,0,0,1,0]):

R182SVWeight7 := (6)*(f[3]*(I[z,0,0,1,0,0]-I[z,0,1,0,0,0])/(z-zz)):

R182SV := subs([u=z*zz, v=(1-z)*(1-zz), d=z-zz], (1/d)*R182SVNumerator[1]) + R182SVWeight7:
