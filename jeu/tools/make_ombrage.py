"""Pénombre au pied des arbres et des gros rochers (qualité Ultra) : data/ombrage.png, 2 m par pixel, 0 plein ciel, 255 sous les branches basses. Lue par terrain.gdshader, comme part du ciel cachée.
Remplace l'occlusion d'écran du moteur (essayée dans la 0.5.1) : elle coûtait 10 % en forêt et peignait une bande sombre au bord de l'image dans les pentes raides.
Usage : make_ombrage.py data      (à refaire si forest.f32, bois.f32 ou rocks.f32 change ; puis import)"""
import sys,numpy as np
from PIL import Image
D=sys.argv[1]; N=8192; A=np.ones((N,N),'f4'); ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
f=np.concatenate([np.fromfile(D+'/'+n,'<f4').reshape(-1,3)[k:] for n,k in (('forest.f32',0),('bois.f32',1))]); h=np.minimum(f[:,2],30); h=h*(1+.38*ss(5,16,h)); T=np.stack([f[:,0],f[:,1],np.clip(.17*h,.7,4.2),.35+.45*ss(3,12,h)],1)
r=np.fromfile(D+'/rocks.f32','<f4').reshape(-1,6); r=r[r[:,2]>1.2]; T=np.concatenate([T,np.stack([r[:,0],r[:,1],r[:,2]*1.15,r[:,2]*0+.42],1)])
o=np.arange(-40,41)+0.; X,Y=np.meshgrid(o,o)
for x,z,R,k in T:
    m=int(R*1.35)+2; x+=2048; z+=2048; i,j=int(z),int(x)
    if min(i,j)<m or max(i,j)>=N-m: continue
    s=slice(40-m,41+m); d=np.hypot(X[s,s]+j+.5-x,Y[s,s]+i+.5-z)/R; A[i-m:i+m+1,j-m:j+m+1]*=1-k*(1-ss(.15,1.3,d))
B=1-A.reshape(N//2,2,N//2,2).mean((1,3)); Image.fromarray((B*255+.5).astype('u1'),'L').save(D+'/ombrage.png',optimize=True); print('à l’ombre : %.1f %% du domaine'%(100*(B>.2).mean()))
