"""Compose des branches entières (3 variantes + un rideau) à partir des rameaux scannés de Poly Haven (CC0). Sortie : couleur+alpha, normales+neige."""
import numpy as np, math, random
from PIL import Image
from scipy.ndimage import gaussian_filter as gf, label
B='src/fir/fir_tree_01_twig_'
col=np.array(Image.open(B+'diff_2k.png').convert('RGB')).astype(np.float32)/255; al=np.array(Image.open(B+'alpha_2k.png').convert('L')).astype(np.float32)/255; nor=np.array(Image.open(B+'nor_gl_2k.png').convert('RGB')).astype(np.float32)/255*2-1
zone=al.copy(); zone[:,:300]=0; zone[1700:]=0; lab,n=label(gf(zone,2)>.15); T=[]
for k in range(1,n+1):
    ys,xs=np.where(lab==k)
    if len(ys)<4000 or np.ptp(xs)<90: continue
    y0,y1,x0,x1=ys.min()-3,ys.max()+3,xs.min()-3,xs.max()+3; a=al[y0:y1,x0:x1]*(lab[y0:y1,x0:x1]==k); low=np.where(a[-14:-3].max(0)>.4)[0]; T.append((np.dstack([col[y0:y1,x0:x1],a]),nor[y0:y1,x0:x1],(low.mean() if len(low) else (x1-x0)/2))); pass
T.sort(key=lambda t:-t[0].shape[0]*t[0].shape[1]); BIG=T[:4]; SMALL=T[4:]
def demi(t):
    im,no,fx=t; h,w=im.shape[0]//2*2,im.shape[1]//2*2; r=lambda q:(q[0:h:2,0:w:2]+q[1:h:2,0:w:2]+q[0:h:2,1:w:2]+q[1:h:2,1:w:2])/4
    a=im[...,3:]; p=r(np.dstack([im[...,:3]*a,a])); p[...,:3]/=np.maximum(p[...,3:],1e-3); return (p,r(no),fx/2)
BIG=[demi(t) for t in BIG]; SMALL=[demi(t) for t in SMALL]
W,HH=1024,1024
def paste(C,N,Z,t,px,py,ang,L,z,dark):
    """pose un rameau : pied en (px,py), pointe vers l'angle ang (0 = haut), longueur L pixels"""
    im,no,fx=t; h,w=im.shape[:2]; s=L/h; ca,sa=math.cos(ang),math.sin(ang); R=int(math.hypot(h,w)*s)+3
    ys,xs=np.mgrid[max(0,int(py-R)):min(HH,int(py+R)),max(0,int(px-R)):min(W,int(px+R))]
    if ys.size==0: return
    dx,dy=xs-px,ys-py; u=(dx*ca+dy*sa)/s+fx; v=(-dx*sa+dy*ca)/s+h-3; ok=(u>=0)&(u<w-1)&(v>=0)&(v<h-1)
    # reduction propre : moyenne sur l'empreinte
    k=1 if s>.8 else 2; acc=np.zeros(ys.shape+(4,),np.float32); an=np.zeros(ys.shape+(3,),np.float32)
    for oy in range(k):
        for ox in range(k):
            uu=np.clip(u+(ox+.5-k/2)/k/s,0,w-1).astype(int); vv=np.clip(v+(oy+.5-k/2)/k/s,0,h-1).astype(int); c=im[vv,uu]; a=c[...,3:]*ok[...,None]; acc[...,:3]+=c[...,:3]*a; acc[...,3:]+=a; an+=no[vv,uu]*a
    a=acc[...,3:]/k/k; c=acc[...,:3]/np.maximum(acc[...,3:],1e-4); q=an/np.maximum(acc[...,3:],1e-4); q=np.dstack([q[...,0]*ca+q[...,1]*sa,-q[...,0]*sa+q[...,1]*ca,q[...,2]])
    a=np.clip((a-.12)*1.6,0,1); sl=(slice(ys[0,0],ys[-1,0]+1),slice(xs[0,0],xs[0,-1]+1))
    C[sl][...,:3]=C[sl][...,:3]*(1-a)+c*dark*a; C[sl][...,3:]=np.maximum(C[sl][...,3:],a); N[sl][...]=N[sl]*(1-a)+q*a; Z[sl][...]=Z[sl]*(1-a[...,0])+z*a[...,0]
def boule(S,x,y,ra,h):
    R=int(ra*2.2)+1; y0,y1,x0,x1=max(0,int(y-R)),min(HH,int(y+R)),max(0,int(x-R)),min(W,int(x+R))
    if y1<=y0 or x1<=x0: return
    ys,xs=np.mgrid[y0:y1,x0:x1]; S[y0:y1,x0:x1]=np.maximum(S[y0:y1,x0:x1],h*np.exp(-((xs-x)**2+(ys-y)**2)/(ra*ra)*.9))
def branche(seed,larg,rideau=False):
    r=random.Random(seed); C=np.zeros((HH,W,4),np.float32); N=np.zeros((HH,W,3),np.float32); N[...,2]=1; Z=np.zeros((HH,W),np.float32); S=np.zeros((HH,W),np.float32)
    X=W/2; bot=HH-8; top=34; n=9 if not rideau else 12
    for couche in range(2):
        for i in range(n):
            for sd in (-1,1):
                f=(i+.5*(sd>0)+r.uniform(-.22,.22)+.5*(1-couche))/n; f=min(max(f,.02),.95); y=bot+(top+70-bot)*f; pro=(1-f)**.8*min(1,.62+f*1.7)
                L=larg*W*.5*(pro*.95+.09)*r.uniform(.78,1.14)*(.86 if couche==0 else 1); a=sd*math.radians((58 if not rideau else 84)-22*f+r.uniform(-8,8)); courbe=-sd*r.uniform(.05,.30); m=max(2,int(L/46)); bx,by=X,y; am=r.uniform(.60,1.05)
                for j in range(m):
                    g=j/m; an=a+courbe*g; tl=max(62,min(150,L*.42))*(1-.30*g)
                    for q in ((-1,1) if j else (0,)): paste(C,N,Z,r.choice(SMALL+BIG[1:2]),bx,by,an+q*r.uniform(.35,.70),tl*r.uniform(.62,.85),0,(.42+.40*couche)*(.80+.3*g))
                    paste(C,N,Z,r.choice(SMALL),bx,by,an+r.uniform(-.15,.15),tl,0,(.50+.45*couche)*(.80+.3*g))
                    if couche:
                        for e in (0,.5): boule(S,bx+math.sin(an)*e*L/m*.86+r.uniform(-6,6),by-math.cos(an)*e*L/m*.86+r.uniform(-6,6),r.uniform(30,46)*(1-.45*g),am*r.uniform(.88,1.06))
                    st=L/m*.86; bx+=math.sin(an)*st; by-=math.cos(an)*st
        for i in range(8): y=bot+(top+130-bot)*(i/7); paste(C,N,Z,r.choice(SMALL+BIG[:1]),X+r.uniform(-5,5),y,r.uniform(-.2,.2),150,0,.5+.35*couche)
    for i in range(16): boule(S,X+r.uniform(-9,9),bot+(top+60-bot)*(i/15),r.uniform(22,42)*(1-i/30),r.uniform(.6,1.05))
    dens=gf(C[...,3],5); rng=np.random.default_rng(seed); fin=gf(rng.normal(size=(HH,W)),4); fin/=fin.std(); neige=np.clip(gf(S,2)+.08*fin*(S>.1),0,1)*np.clip(dens*3-.3,0,1)
    A=C[...,3]>.02; rgb=C[...,:3].copy()
    for sg in (2,6,20,60):      # bords remplis, pour les mipmaps
        w=gf(C[...,3],sg)[...,None]; b=np.dstack([gf(C[...,k]*C[...,3],sg) for k in range(3)])/np.maximum(w,1e-4); A2=(w[...,0]>.01)&~A; rgb[A2]=b[A2]; A|=A2
    rgb[~A]=rgb[A].mean(0); return rgb,C[...,3],N/np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-3),neige
import sys
import time; from multiprocessing import Pool
def f(a): return branche(*a)
with Pool(3) as p: R=p.map(f,[(3,.84),(8,.72),(21,.94),(5,.66,True)])
Q=lambda k:np.vstack([np.hstack([R[0][k],R[1][k]]),np.hstack([R[2][k],R[3][k]])])
rgb,a,n,s=(Q(k) for k in range(4))
Image.fromarray((np.dstack([rgb,a]).clip(0,1)*255).astype(np.uint8)).save('branche_col.png'); Image.fromarray((np.dstack([n[...,0]*.5+.5,n[...,1]*.5+.5,s]).clip(0,1)*255).astype(np.uint8)).save('branche_nor.png')
o=np.where(a[...,None]>.4,rgb,np.array([.75,.3,.75])); o2=np.where((np.maximum(a,(s>.5)*1.0)[...,None]>.4),np.where(s[...,None]>.5,.95,rgb),np.array([.3,.5,.85]))
Image.fromarray((np.hstack([o,o2]).clip(0,1)*255).astype(np.uint8)).resize((2000,1000)).save('img/branche.jpg')
