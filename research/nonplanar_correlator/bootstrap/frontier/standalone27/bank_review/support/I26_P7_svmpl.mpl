# HyperlogProcedures 0.8. Load with z and zz unassigned and as a conjugate pair.
# Weight-seven coefficient of the onefold for I26, with u=z*zz and v=(1-z)*(1-zz).
# The entries after z are outermost first. The final zero is the base point.
# In the paper's L notation reverse the intervening integration indices.
# Convert the analytic expression while the letters are symbolic before numerical evaluation.
I26P7SV :=
I[z,0,0,0,0,1,0,0,0]
+2*I[z,0,0,0,0,1,0,1,0]
-2*I[z,0,0,0,0,1,1,0,0]
-2*I[z,0,0,0,1,0,0,0,0]
+2*I[z,0,0,0,1,0,1,0,0]
+I[z,0,0,1,0,0,0,0,0]
+6*I[z,0,0,1,0,0,1,0,0]
-8*I[z,0,0,1,0,0,1,1,0]
-8*I[z,0,0,1,0,1,0,0,0]
+4*I[z,0,0,1,0,1,0,1,0]
+4*I[z,0,0,1,0,1,1,0,0]
+4*I[z,0,0,1,1,0,0,1,0]
-4*I[z,0,0,1,1,0,1,0,0]
-2*I[z,0,1,0,0,0,0,1,0]
+4*I[z,0,1,0,0,0,1,0,0]
-2*I[z,0,1,0,0,1,0,0,0]
+4*I[z,0,1,0,0,1,0,1,0]
-4*I[z,0,1,0,0,1,1,0,0]
+2*I[z,0,1,0,1,0,0,0,0]
-4*I[z,0,1,0,1,0,0,1,0]
+4*I[z,0,1,0,1,1,0,0,0]
-2*I[z,0,1,1,0,0,0,0,0]
-4*I[z,0,1,1,0,0,1,0,0]
+8*I[z,0,1,1,0,0,1,1,0]
+4*I[z,0,1,1,0,1,0,0,0]
-8*I[z,0,1,1,0,1,0,1,0]
-2*I[z,1,0,0,0,0,1,0,0]
-4*I[z,1,0,0,1,0,1,0,0]
+4*I[z,1,0,0,1,1,0,0,0]
+2*I[z,1,0,1,0,0,0,0,0]
-4*I[z,1,0,1,0,0,1,0,0]
+8*I[z,1,0,1,0,0,1,1,0]
+4*I[z,1,0,1,0,1,0,0,0]
-8*I[z,1,0,1,0,1,1,0,0]
-8*I[z,1,0,1,1,0,0,1,0]
+8*I[z,1,0,1,1,0,1,0,0]
+8*I[z,0,0,zz,0,0,1,1,0]
-8*I[z,0,0,zz,0,1,1,0,0]
-8*I[z,0,0,zz,1,0,0,1,0]
+8*I[z,0,0,zz,1,1,0,0,0]
-8*I[z,0,1,zz,0,0,1,1,0]
+8*I[z,0,1,zz,0,1,1,0,0]
+8*I[z,0,1,zz,1,0,0,1,0]
-8*I[z,0,1,zz,1,1,0,0,0]
-8*I[z,1,0,zz,0,0,1,1,0]
+8*I[z,1,0,zz,0,1,1,0,0]
+8*I[z,1,0,zz,1,0,0,1,0]
-8*I[z,1,0,zz,1,1,0,0,0]
+12*f[3]*I[z,0,0,1,0,0]
+24*f[3]*I[z,0,0,1,1,0]
-24*f[3]*I[z,0,1,1,0,0]
+24*f[3]*I[z,1,0,0,1,0]
+24*f[3]*I[z,1,0,1,0,0]
-48*f[3]*I[z,1,0,1,1,0]:

I26P7Ordinary := proc()
  option remember;
  Convert(I26P7SV,i,[z,zz])
end proc:

I26P7Value := proc(q,b,prec::posint:=20)
  Evaluate(subs([z=q,zz=b],I26P7Ordinary()),prec)
end proc:
