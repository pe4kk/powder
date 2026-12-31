"""Neige brassée de la qualité Ultra : une image qui se répète sans couture, data/paquets.png (12 m de côté, 1536 points), d'après des photos prises aux Arcs.
Vieilles traces à demi effacées, talus de miettes à leurs bords, mottes de 2 à 25 cm, neige lisse entre les deux. rouge, vert : pente x, z ; bleu : hauteur ; transparence : creux (0) ou dos (1).
Usage : make_paquets.py data      (30 s ; puis import, sans correction des bords transparents). Les constantes PQ_ de shaders/cristal.gdshaderinc doivent suivre TAILLE, HAUT et PENTE."""
import sys,numpy as np
from PIL import Image
from numpy.fft import fft2,ifft2,fftfreq
N=1536; TAILLE=12.; P=TAILLE/N; HAUT=.36; PENTE=1.6; r=np.random.default_rng(31)
fx=fftfreq(N)[:,None]; fy=fftfreq(N)[None]; flou=lambda a,m:np.real(ifft2(fft2(a)*np.exp(-2*(np.pi*m/P)**2*(fx*fx+fy*fy))))
def bruit(m): a=flou(r.standard_normal((N,N)),m); return a/a.std()
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def tampon(H,x,y,rx,ry,an,h,q):
    """une motte : bombée, à pans irréguliers, posée sur la neige (elle n'écrase pas ce qui dépasse déjà)"""
    R=int(max(rx,ry)*1.35/P)+2; i,j=int(x/P),int(y/P); a=np.arange(-R,R+1); u,v=np.meshgrid((a+i-x/P)*P,(a+j-y/P)*P,indexing="ij"); c,s=np.cos(an),np.sin(an); U,V=(u*c+v*s)/rx,(v*c-u*s)/ry; f=np.arctan2(V,U)
    d=np.hypot(U,V)*(1+.13*np.sin(3*f+q[0])+.10*np.sin(5*f+q[1])); k=np.clip(1-d**3,0,1)**.6; ii,jj=(a+i)%N,(a+j)%N; z=H[np.ix_(ii,jj)]; H[np.ix_(ii,jj)]=np.maximum(z,z*(1-.75*k)+z[R,R]*.75*k+h*k)
H=.030*bruit(.50)+.016*bruit(.19)+.007*bruit(.08); miettes=ss(-.9,1.1,bruit(.42))*.9      # où la neige est émiettée
X,Y=np.meshgrid(np.arange(N)*P,np.arange(N)*P,indexing="ij")
for t in range(15):      # passages : courbes interrompues, deux skis serrés ou un grand virage dérapé
    L=r.uniform(3.5,8.5); n=int(L/.05); x,y=r.uniform(0,TAILLE,2); a=r.uniform(0,2*np.pi); k=r.uniform(-.28,.28); large=r.choice([.13,.20,.32,.50],p=[.15,.25,.3,.3]); prof=r.uniform(.022,.050); pts=[]
    for i in range(n): a+=(k+.10*np.sin(i*.05+t))*.05; x+=np.cos(a)*.05; y+=np.sin(a)*.05; pts.append((x,y,a,np.sin(np.pi*min(1,(i+1)/n))**.4))
    D=np.full((N,N),9.); C=np.zeros((N,N)); S=np.zeros((N,N)); R=int(1.9/P); g=np.arange(-R,R+1)
    for x0,y0,a0,f0 in pts[::2]:
        i,j=int(x0/P),int(y0/P); u,v=np.meshgrid((g+i)*P-x0,(g+j)*P-y0,indexing="ij"); d=np.hypot(u,v); ix=np.ix_((g+i)%N,(g+j)%N); m=d<D[ix]; D[ix]=np.where(m,d,D[ix]); C[ix]=np.where(m,f0,C[ix]); S[ix]=np.where(m,np.sign(-u*np.sin(a0)+v*np.cos(a0)),S[ix])
    b=1+.26*np.clip(bruit(.13),-2,2); e=D*b; fond=1-ss(large*.45,large*1.15,e); H=H*(1-.55*fond*C)-prof*C*fond; bord=np.exp(-((e-large*1.45)/(large*.45+.05))**2)*C*np.where(S*np.sign(k)<0,1.,.35); H+=bord*prof*.9; miettes=np.maximum(miettes*(1-.45*fond*C),bord*1.5)
prob=(np.clip(miettes,.015,1.6)**1.6).ravel(); cum=np.cumsum(prob); cum/=cum[-1]
H=flou(H,.007)
for lo,hi,nb in ((.09,.17,60),(.045,.09,800),(.022,.045,9000),(.011,.022,42000)):      # des mottes aux miettes
    ou=np.searchsorted(cum,r.random(nb)); ra=lo*(hi/lo)**(r.random(nb)**1.5); i=0
    for o,q in zip(ou,ra): x,y=(o//N+r.random())*P,(o%N+r.random())*P; tampon(H,x,y,q*r.uniform(.8,1.45),q*r.uniform(.7,1.0),r.uniform(0,6.28),q*r.uniform(.35,.75),r.uniform(0,6.28,2))
H+=.0035*bruit(.022)*np.clip(miettes+.35,0,1)+.0012*bruit(.010); H=flou(H,.0065); H-=H.mean()
gx,gy=[(np.roll(H,-1,k)-np.roll(H,1,k))/(2*P) for k in (0,1)]; creux=flou(H,.05)-H; creux2=flou(H,.22)-H; A=np.clip(.62-creux*11-creux2*3.2,0,1)
print("hauteur %.3f à %.3f, pente 99 %% %.2f"%(H.min(),H.max(),np.percentile(abs(gx),99)))
c=lambda a:(np.clip(a,0,1)*255+.5).astype("u1").T; im=np.dstack([c(gx/PENTE*.5+.5),c(gy/PENTE*.5+.5),c(H/HAUT+.5),c(A)]); Image.fromarray(im,"RGBA").save(sys.argv[1]+"/paquets.png",optimize=True)
if len(sys.argv)>2:      # aperçu éclairé
    l=np.array([.66,.50,.56]); nl=(-gx*l[0]-gy*l[1]+l[2])/np.sqrt(1+gx**2+gy**2); Image.fromarray((np.clip(.25+.75*nl,0,1)*A**.4*235).astype("u1").T).save(sys.argv[2])
