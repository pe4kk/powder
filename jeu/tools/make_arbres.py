"""Arbres réalistes de la qualité Haute : branches entières composées à partir de rameaux scannés (Poly Haven, CC0), posées sur des cartes pliées.
Usage : python make_arbres.py SRC [textures] [modeles]   (SRC : dossier avec fir_tree_01_* et pine_tree_01_*, twig_diff, twig_alpha, twig_nor_gl et bark_diff en 2k)
  textures -> models/arbres_col.webp (couleur, alpha), models/arbres_nor.webp (relief x, y), models/arbres_neige.webp (neige : pente x, y, et l'épaisseur dans la transparence), models/arbres_ecorce.webp ; environ 40 s ; « neige » ne refait que la neige
  modeles  -> data/arbres.bin : par essence (épicéa, épicéa chargé, pin cembro, mélèze), quatre finesses : près, moyen, tuile, ombre ; quelques secondes
Puis les images des arbres lointains : tools/bake_arbres_loin.gd (avec image) écrit SRC/loin/, et « loin » ici les assemble dans models/arbres_loin_*.webp.
Conventions de Forest : hauteur 1, largeur en unités de 0,58 h. Couleur de sommet : r creux du feuillage, g neige, b tirage de la branche, a matière (0 écorce, 0,5 mélèze, 0,8 coussin de neige, 1 aiguilles)."""
import numpy as np, math, random, sys, os
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as gf, label
from multiprocessing import Pool
SRC=sys.argv[1]; J=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..'); W=HH=1024
#            colonne, ligne de chaque branche dans la planche de 4 x 2
CEL={'s1':(0,0),'s2':(1,0),'s3':(2,0),'rid':(3,0),'c1':(0,1),'c2':(1,1),'m1':(2,1),'m2':(3,1)}
# ---------- rameaux ----------
def rameaux(b,mini,boites=None):
    lit=lambda n,m:np.array(Image.open(f'{SRC}/{b}_{n}_2k.png').convert(m)).astype(np.float32)/255
    col,al,nor=lit('twig_diff','RGB'),lit('twig_alpha','L'),lit('twig_nor_gl','RGB')*2-1; T=[]
    if boites is None:
        z=al.copy(); z[:,:300]=0; z[1700:]=0; lab,n=label(gf(z,2)>.15); boites=[]
        for k in range(1,n+1):
            ys,xs=np.where(lab==k)
            if len(ys)>=mini and np.ptp(xs)>=90: boites.append((xs.min()-3,ys.min()-3,xs.max()+3,ys.max()+3,lab==k,0))
    for x0,y0,x1,y1,m,tour in boites:
        a=al[y0:y1,x0:x1]*(m[y0:y1,x0:x1] if m is not None else 1); im=np.dstack([col[y0:y1,x0:x1],a]); no=nor[y0:y1,x0:x1]
        if tour: im=np.rot90(im,tour); no=np.rot90(no,tour); no=np.dstack([-no[...,1],no[...,0],no[...,2]]) if tour==1 else no
        la2,n2=label(gf(im[...,3],1.5)>.2); im=im.copy(); im[...,3]*=(la2==1+np.argmax([(la2==q).sum() for q in range(1,n2+1)])); v=(im[...,:3]*im[...,3:]).sum((0,1))
        if mini and v[1]<v[0]*1.12: continue      # brindille sèche
        low=np.where(im[-16:-3,:,3].max(0)>.4)[0]; T.append(demi((im,no,low.mean() if len(low) else im.shape[1]/2)))
    T.sort(key=lambda t:-t[0].shape[0]*t[0].shape[1]); return T
def demi(t):
    im,no,fx=t; h,w=im.shape[0]//2*2,im.shape[1]//2*2; r=lambda q:(q[0:h:2,0:w:2]+q[1:h:2,0:w:2]+q[0:h:2,1:w:2]+q[1:h:2,1:w:2])/4
    a=im[...,3:]; p=r(np.dstack([im[...,:3]*a,a])); p[...,:3]/=np.maximum(p[...,3:],1e-3); return (p,r(no),fx/2)
def paste(C,N,t,px,py,ang,L,dark):
    """pose un rameau : pied en (px, py), pointe vers ang (0 = haut), longueur L en pixels"""
    im,no,fx=t; h,w=im.shape[:2]; s=L/h; ca,sa=math.cos(ang),math.sin(ang); R=int(math.hypot(h,w)*s)+3
    ys,xs=np.mgrid[max(0,int(py-R)):max(0,min(HH,int(py+R))),max(0,int(px-R)):max(0,min(W,int(px+R)))]
    if ys.size==0: return
    dx,dy=xs-px,ys-py; u=(dx*ca+dy*sa)/s+fx; v=(-dx*sa+dy*ca)/s+h-3; ok=(u>=0)&(u<w-1)&(v>=0)&(v<h-1); k=1 if s>.8 else 2
    acc=np.zeros(ys.shape+(4,),np.float32); an=np.zeros(ys.shape+(3,),np.float32)
    for oy in range(k):
        for ox in range(k):
            uu=np.clip(u+(ox+.5-k/2)/k/s,0,w-1).astype(int); vv=np.clip(v+(oy+.5-k/2)/k/s,0,h-1).astype(int); c=im[vv,uu]; a=c[...,3:]*ok[...,None]; acc[...,:3]+=c[...,:3]*a; acc[...,3:]+=a; an+=no[vv,uu]*a
    a=acc[...,3:]/k/k; c=acc[...,:3]/np.maximum(acc[...,3:],1e-4); q=an/np.maximum(acc[...,3:],1e-4); q=np.dstack([q[...,0]*ca+q[...,1]*sa,-q[...,0]*sa+q[...,1]*ca,q[...,2]])
    a=np.clip((a-.12)*1.6,0,1); sl=(slice(ys[0,0],ys[-1,0]+1),slice(xs[0,0],xs[0,-1]+1))
    C[sl][...,:3]=C[sl][...,:3]*(1-a)+c*dark*a; C[sl][...,3:]=np.maximum(C[sl][...,3:],a); N[sl][...]=N[sl]*(1-a)+q*a
def boule(S,x,y,ra,h):
    R=int(ra*2.2)+1; y0,y1,x0,x1=max(0,int(y-R)),min(HH,int(y+R)),max(0,int(x-R)),min(W,int(x+R))
    if y1<=y0 or x1<=x0: return
    ys,xs=np.mgrid[y0:y1,x0:x1]; S[y0:y1,x0:x1]=np.maximum(S[y0:y1,x0:x1],h*np.exp(-((xs-x)**2+(ys-y)**2)/(ra*ra)*.9))
vide=lambda:(np.zeros((HH,W,4),np.float32),np.dstack([np.zeros((HH,W,2),np.float32),np.ones((HH,W),np.float32)]),np.zeros((HH,W),np.float32))
def epicea(seed,larg,rideau=False):
    r=random.Random(seed); T=rameaux('fir_tree_01',4000); BIG,SMALL=T[:4],T[4:]; C,N,S=vide(); X=W/2; bot=HH-8; top=34; n=9 if not rideau else 12
    for couche in range(2):
        for i in range(n):
            for sd in (-1,1):
                f=(i+.5*(sd>0)+r.uniform(-.22,.22)+.5*(1-couche))/n; f=min(max(f,.02),.95); y=bot+(top+70-bot)*f; pro=(1-f)**.8*min(1,.62+f*1.7)
                L=larg*W*.5*(pro*.95+.09)*r.uniform(.78,1.14)*(.86 if couche==0 else 1); a=sd*math.radians((58 if not rideau else 84)-22*f+r.uniform(-8,8)); courbe=-sd*r.uniform(.05,.30); m=max(2,int(L/46)); bx,by=X,y; am=r.uniform(.60,1.05)
                for j in range(m):
                    g=j/m; an=a+courbe*g; tl=max(62,min(150,L*.42))*(1-.30*g); st=L/m*.86
                    for q in ((-1,1) if j else (0,)): paste(C,N,r.choice(SMALL+BIG[1:2]),bx,by,an+q*r.uniform(.35,.70),tl*r.uniform(.62,.85),(.42+.40*couche)*(.80+.3*g))
                    paste(C,N,r.choice(SMALL),bx,by,an+r.uniform(-.15,.15),tl,(.50+.45*couche)*(.80+.3*g))
                    if couche:
                        for e in (0,.5): boule(S,bx+math.sin(an)*e*st+r.uniform(-6,6),by-math.cos(an)*e*st+r.uniform(-6,6),r.uniform(30,46)*(1-.45*g),am*r.uniform(.88,1.06))
                    bx+=math.sin(an)*st; by-=math.cos(an)*st
        for i in range(8): paste(C,N,r.choice(SMALL+BIG[:1]),X+r.uniform(-5,5),bot+(top+130-bot)*(i/7),r.uniform(-.2,.2),150,.5+.35*couche)
    for i in range(16): boule(S,X+r.uniform(-9,9),bot+(top+60-bot)*(i/15),r.uniform(22,42)*(1-i/30),r.uniform(.6,1.05))
    return C,N,S,seed
def cembro(seed,larg):
    """pin : longues aiguilles en touffes serrées, surtout au bout des rameaux"""
    r=random.Random(seed); T=rameaux('pine_tree_01',0,[(60,80,450,910,None,0),(1310,690,1910,1060,None,1)]); C,N,S=vide(); X=W/2; bot=HH-8; top=190; n=5
    def bois(x0,y0,x1,y1,l):
        im=Image.new('L',(W,HH)); ImageDraw.Draw(im).line((x0,y0,x1,y1),fill=255,width=l); a=np.array(im)[...,None]/255.; C[...,:3]=C[...,:3]*(1-a)+np.array([.10,.075,.055])*a; C[...,3:]=np.maximum(C[...,3:],a)
    bois(X,bot,X,top+140,13)
    for couche in range(2):
        for i in range(n):
            for sd in (-1,1):
                f=(i+.5*(sd>0)+r.uniform(-.25,.25)+.4*(1-couche))/n; f=min(max(f,.10),.93); y=bot+(top+110-bot)*f; L=larg*W*.5*(math.sin(math.pi*min(1,.30+f*.66))**.7)*r.uniform(.8,1.12); a=sd*math.radians(56-26*f+r.uniform(-9,9)); m=max(2,int(L/62)); bx,by=X,y; am=r.uniform(.62,1.05)
                if couche: bois(bx,by,bx+math.sin(a)*L*.8,by-math.cos(a)*L*.8,7)
                for j in range(m):
                    g=(j+1)/m; an=a-sd*.22*g; st=L/m*.84; bx+=math.sin(an)*st; by-=math.cos(an)*st
                    if j==0 and m>2: continue
                    for q in (-1,1,0): paste(C,N,r.choice(T),bx-math.sin(an)*30,by+math.cos(an)*30,an+q*r.uniform(.45,.85),r.uniform(125,175)*(.66+.34*g),(.55+.50*couche)*(.72+.38*g)*(1.1 if q==0 else 1))
                    if couche: boule(S,bx+math.sin(an)*20+r.uniform(-9,9),by-math.cos(an)*20+r.uniform(-9,9),r.uniform(38,58)*(.7+.4*g),am*r.uniform(.8,1.1))
        for i in range(3): paste(C,N,r.choice(T),X+r.uniform(-8,8),bot+(top+170-bot)*(.55+.45*i/2),r.uniform(-.3,.3),185,.6+.4*couche)
    pinvert(C)
    return C,N,S,seed
def meleze(seed,larg):
    """mélèze d'hiver : rameaux nus couverts de petits bourgeons ; traits francs et bien espacés, pour rester ajourés de loin"""
    r=random.Random(seed); k=2; im=Image.new('RGBA',(W*k,HH*k),(0,0,0,0)); d=ImageDraw.Draw(im); C,N,S=vide(); X=W/2; bot=HH-6; top=30
    def brin(x,y,a,L,l,niv):
        m=max(3,int(L/24)); c0=r.uniform(.8,1.25)
        for j in range(m):
            g=j/m; a=a*(.80 if niv==0 else 1)+r.uniform(-.10,.10); x1=x+math.sin(a)*L/m; y1=y-math.cos(a)*L/m; e=max(2.6,l*(1-.65*g)); c=[int(255*min(1,v*c0*r.uniform(.85,1.15))) for v in ((.36,.33,.31) if niv<2 else (.45,.40,.34))]; d.line((x*k,y*k,x1*k,y1*k),fill=(*c,255),width=max(2,int(e*k)))
            if niv:
                for q in range(1): t=r.random(); b=e*.45+r.uniform(.8,2.2); xb=x+(x1-x)*t+r.uniform(-4,4); yb=y+(y1-y)*t+r.uniform(-4,4); d.ellipse(((xb-b)*k,(yb-b)*k,(xb+b)*k,(yb+b)*k),fill=(*[int(v*r.uniform(.8,1.2)) for v in (118,103,84)],255))
            if niv<2 and r.random()<(.9 if niv==0 else .55): boule(S,x1,y1,r.uniform(10,17) if niv else r.uniform(18,28),r.uniform(.55,1.05))
            if niv==0 and j and j%2==0:
                for sd in (-1,1): brin(x1,y1+r.uniform(-14,14),a+sd*r.uniform(.75,1.1),larg*W*.5*(1-g)**.7*r.uniform(.6,1.1)+40,8*(1-.35*g),1)
            if niv==1 and j and j%2==0: brin(x1,y1,a+r.choice((-1,1))*r.uniform(.5,.95),85*r.uniform(.5,1.4),4.2,2)
            x,y=x1,y1
    brin(X,bot,0,bot-top-20,19,0); q=np.array(im.resize((W,HH),Image.BOX)).astype(np.float32)/255; C[...,:3]=q[...,:3]; C[...,3]=np.clip(q[...,3]*1.25,0,1); return C,N,S,seed
def touffe(seed):
    """touffe de pin vue du bout : rameaux en étoile autour du bourgeon, neige au milieu"""
    r=random.Random(seed); T=rameaux('pine_tree_01',0,[(60,80,450,910,None,0),(1310,690,1910,1060,None,1)]); C,N,S=vide(); X=W/2; Y=HH/2
    for couche,(n,l,c) in enumerate(((11,330,.34),(11,290,.55),(9,230,.80),(6,170,1.0))):
        o=r.uniform(0,6)
        for i in range(n): a=o+6.2832*(i+r.uniform(-.25,.25))/n; R=l*r.uniform(.8,1.25); paste(C,N,r.choice(T),X+math.sin(a)*(125,85,40,4)[couche],Y-math.cos(a)*(125,85,40,4)[couche],a,R,c*r.uniform(.85,1.15))
    for i in range(9): a=r.uniform(0,6.28); q=r.uniform(0,210); boule(S,X+math.sin(a)*q,Y-math.cos(a)*q,r.uniform(60,120)*(1-q/420),r.uniform(.75,1.1))
    for i in range(12): a=r.uniform(0,6.28); q=r.uniform(210,390); boule(S,X+math.sin(a)*q,Y-math.cos(a)*q,r.uniform(22,42),r.uniform(.5,.9))
    return pinvert(C),N,S,seed
def pinvert(C): l=(C[...,:3]*[.30,.59,.11]).sum(2,keepdims=True); C[...,:3]=C[...,:3]*.45+l*np.array([.78,1.10,.72])*.55; return C      # moins jaune : vert sombre un peu bleu du pin d'altitude
def neige_epaisse(C,S,seed,f):
    """épaisseur de la neige posée, sans trou ni dentelle, et sa pente : le shader en garde ce qui dépasse un seuil et l'arrondit en coussin. f : e épicéa, c cembro, t touffe, m mélèze"""
    rng=np.random.default_rng(seed+50); b=lambda k:(lambda q:q/q.std())(gf(rng.normal(size=(HH,W)),k)); sg=dict(e=7,c=7,t=9,m=5)[f]; F=gf(S,sg)
    if f!='m': F=.62*F+.62*gf(S,26)      # un coussin d'un seul tenant près de l'axe, des doigts vers le bord
    F+=(.05*b(5)+.07*b(16)+.05*b(40))*np.clip(S*3,0,1)*(.5 if f=='m' else 1); F*=np.clip(gf(C[...,3],dict(e=8,c=10,t=24,m=2.5)[f])*dict(e=3,c=3,t=5,m=3)[f]-dict(m=.5).get(f,.25),0,1); F=gf(F,1.5)
    ref=np.sort((np.clip(gf(S,2),0,1)*np.clip(gf(C[...,3],5)*3-.3,0,1)).ravel())[::64]; F=np.interp(F,np.sort(F.ravel())[::64]+np.arange(len(ref))*1e-9,ref)      # même surface blanche qu'avant à chaque seuil : seul le dessin change
    F=np.clip(gf(F,2 if f!='m' else 1),0,1); gy,gx=np.gradient(gf(F,3)); return np.dstack([F,np.clip(gx*14+.5,0,1),np.clip(gy*14+.5,0,1)])
def finir(a,f):
    C,N,S,seed=a; mou=neige_epaisse(C,S,seed,f); dens=gf(C[...,3],5); rng=np.random.default_rng(seed); fin=gf(rng.normal(size=(HH,W)),4); fin/=fin.std(); neige=np.clip(gf(S,2)+.08*fin*(S>.1),0,1)*np.clip(dens*3-.3,0,1)
    A=C[...,3]>.02; rgb=C[...,:3].copy()
    for sg in (2,6,20,60):      # couleur prolongée hors des bords, pour les réductions
        w=gf(C[...,3],sg)[...,None]; b=np.dstack([gf(C[...,k]*C[...,3],sg) for k in range(3)])/np.maximum(w,1e-4); A2=(w[...,0]>.01)&~A; rgb[A2]=b[A2]; A|=A2
    rgb[~A]=rgb[A].mean(0); return rgb,C[...,3],N/np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-3),neige,mou
def une(a): k,f,*p=a; return k,finir({'e':epicea,'c':cembro,'m':meleze,'t':touffe}[f](*p),f)
def textures():
    L=[('s1','e',3,.84),('s2','e',8,.72),('s3','e',21,.94),('rid','e',5,.66,True),('c1','c',4,.80),('c2','t',9),('m1','m',2,.80),('m2','m',7,.62)]
    col=np.zeros((HH*2,W*4,4),np.float32); nor=np.zeros((HH*2,W*4,3),np.float32); nei=nor.copy(); seul=[a[5:].split(',') for a in sys.argv if a.startswith('seul=')]      # seul=c1,c2 : ne refait que ces branches
    if seul: L=[l for l in L if l[0] in seul[0]]; col[:]=np.array(Image.open(J+'/models/arbres_col.webp'))/255.; nor[:]=np.array(Image.open(J+'/models/arbres_nor.webp').convert('RGB'))/255.; nei[:]=np.array(Image.open(J+'/models/arbres_neige.webp'))[...,[3,0,1]].repeat(2,0).repeat(2,1)/255.
    with Pool(2) as p:
        for k,(rgb,a,n,s,e) in p.imap_unordered(une,L): x,y=CEL[k]; z=(slice(y*HH,y*HH+HH),slice(x*W,x*W+W)); col[z]=np.dstack([rgb,a]); nor[z]=np.dstack([n[...,0]*.5+.5,n[...,1]*.5+.5,s]); nei[z]=e
    I=lambda a:Image.fromarray((a.clip(0,1)*255+.5).astype(np.uint8)); q=nei.reshape(HH,2,W*2,2,3).mean((1,3)); I(np.dstack((q[...,1],q[...,2],q[...,0]*0+.5,q[...,0]))).save(J+'/models/arbres_neige.webp',quality=95,method=4,exact=True)
    if 'neige' in sys.argv: return
    I(col).save(J+'/models/arbres_col.webp',quality=90,method=4,exact=True); I(nor).save(J+'/models/arbres_nor.webp',quality=90,method=4)
    Image.open(f'{SRC}/fir_tree_01_bark_diff_2k.png').convert('RGB').resize((512,512),Image.LANCZOS).save(J+'/models/arbres_ecorce.webp',quality=88)
# ---------- modèles ----------
H=14.0; PRES,MOYEN,TUILE,OMBRE=range(4); UP=np.array([0,0,1.]); NOMS=('pres','moyen','tuile','ombre')
def contours():
    """demi-largeur utile de chaque branche, du pied à la pointe : les cartes suivent le feuillage au lieu de dessiner du vide"""
    a=np.array(Image.open(J+'/models/arbres_col.webp').getchannel('A')).astype(np.float32)/255; o={}
    for k,(x,y) in CEL.items():
        c=a[y*HH:y*HH+HH,x*W:x*W+W][::-1]; e=[]
        for i in range(33):
            z=c[max(0,i*32-34):min(HH,i*32+34)].max(0); xs=np.where(z>.3)[0]; e.append((max(abs(xs.min()-W/2),abs(xs.max()-W/2))/(W/2)+.01) if len(xs) else .04)
        o[k]=np.array(e)
    return o
class Maille:
    def __init__(s): s.P=[];s.N=[];s.U=[];s.C=[];s.I=[]
    def grille(s,G,cel=None):
        """rangées de points (position, uv, normale, couleur), reliées en triangles ; cel : coussin, les carreaux où la neige ne peut pas paraître sont laissés de côté"""
        b=len(s.P); m=len(G[0])
        for row in G:
            for p,u,n,c in row: s.P.append(p);s.U.append(u);s.N.append(n);s.C.append(c)
        for i in range(len(G)-1):
            for j in range(m-1):
                if cel and not enneige(cel,[G[y][x] for y in (i,i+1) for x in (j,j+1)]): continue
                a=b+i*m+j; s.I+=[a,a+1,a+m+1,a,a+m+1,a+m]
def tronc(M,axe,ra,k,zs,oc=.22):
    G=[]
    for z in zs:
        row=[]
        for j in range(k+1): a=j/k*2*math.pi; n=np.array([math.cos(a),math.sin(a),0]); row.append((axe(z)+n*(ra*(1-z/H)**.8*(1+(.42+.14*math.cos(3*a+1))*math.exp(-max(z,0)/.4))+.012),(j/k,-z/2.2),n,(oc+(.77-oc)*max(0,1-z/1.6),1 if ULTRA else 0,.0,0)))
        G.append(row)
    M.grille(G)
    if ULTRA: pied(M,axe,ra,k)
def carte(M,E,niv,cel,o,a,L,w,e0,d,plie,ao0,sn,h,mat,n,vert=False,roll=0.):
    """une branche : n pas en long, pliée en toit ; vert : rideau qui pend dessous"""
    dh=np.array([math.cos(a),math.sin(a),0]); sd=np.array([-math.sin(a),math.cos(a),0]); G=[]; cx,cy=CEL[cel]; env=E[cel]; F=lambda s:o+dh*L*s*math.cos(e0)*(1-.12*s*d)+UP*L*(math.sin(e0)*s-d*s*s+.42*d*s**3.4)
    if niv==OMBRE:      # ombre : un losange plein, sans image à lire
        wl=w*env.max()*1.25; q=lambda s,v:F(s)+((sd*v-UP*abs(v)*.45)*wl if not vert else -UP*max(0,v)*w*1.15); T=[(q(0,0),q(.55,.42),q(1,0)),(q(0,0),q(1,0),q(.55,-.42)),(q(.18,0),q(.62,.95),q(.45,0)),(q(.18,0),q(.45,0),q(.60,-.95))] if not vert else [(q(.02,0),q(.30,1.05),q(.55,0)),(q(.35,0),q(.72,.9),q(1,0))]      # une flèche et deux ailes : l'ombre garde des bords de branches
        for t in T: b=len(M.P); M.P+=list(t); M.N+=[UP]*3; M.U+=[(0,0)]*3; M.C+=[(1,0,h,1)]*3; M.I+=[b,b+1,b+2]
        return
    ss=[0,.42,1] if n==2 else [i/n for i in range(n+1)]
    for i,s in enumerate(ss):
        c=F(s); row=[]; j0,j1=(ss[max(0,i-1)]+s)/2,(ss[min(n,i+1)]+s)/2; ev=max(env[int(j0*32):int(j1*32)+1]) if 0<i<n else env[0 if i==0 else 32]*1.0
        if i==0 and n>1: ev=max(ev,env[int(ss[1]*16)]*.75)
        if n==1: ev=[.72,.62][i]*env.max()
        for v in ((-1,0,1) if not vert else (0,1)):
            if vert: p=c-UP*w*v*ev/env.max()*(1-.25*s)+sd*roll*v*w; u=.5+.5*v*ev; nn=sd*(.25 if roll>=0 else -.25)+dh*.8+UP*.1
            else: p=c+sd*w*v*ev*math.cos(plie)-UP*w*ev*abs(v)*math.sin(plie)*(.55+.45*s); u=.5+.5*v*ev; nn=UP*.85+dh*.55+sd*v*.45
            rad=np.array([p[0],p[1],0]); rr=np.linalg.norm(rad); nn=nn/np.linalg.norm(nn)*.7+rad/max(rr,.01)*.45*min(1,rr); nn/=np.linalg.norm(nn)
            row.append((p,((cx+u)/4,(cy+.994-.985*s)/2),nn,(min(1,ao0+(1-ao0)*s**.8)*(1 if not vert else .62-.22*v),0 if vert else sn,h,mat)))
        G.append(row)
    M.grille(G)
TAS=.13; BORD=.72;      # BORD : matière d'un coussin au bord de sa maille ; le seuil y monte (arbre.gdshader), la neige finit donc selon l'image et jamais sur une arête droite
SEUIL=lambda sn:.78-.62*sn      # épaisseur d'un coussin (arbre de 14 m) ; en dessous de ce seuil, pas de neige (arbre.gdshader : même formule, plus le tirage de l'arbre et le vent)
def neiges():
    a=gf(np.array(Image.open(J+'/models/arbres_neige.webp'))[...,3].astype(np.float32)/255,(9,9)); return {k:a[y*512:y*512+512,x*512:x*512+512] for k,(x,y) in CEL.items()}
def enneige(cel,Q):
    """ce carreau de coussin peut-il montrer de la neige ? même seuil que arbre.gdshader, au plus favorable (tirage de l'arbre, vent, bosses : 0,40)"""
    cx,cy=CEL[cel]; X=np.array([[p[1][0]*4-cx,p[1][1]*2-cy,p[3][1],(.8-p[3][3])/(.8-BORD)] for p in Q])
    for k in range(49):
        x,y=k%7/6,k//7/6; u,v,sn,bd=np.array([(1-x)*(1-y),x*(1-y),(1-x)*y,x*y])@X
        if NEIGES[cel][min(511,max(0,int(v*512))),min(511,max(0,int(u*512)))]-SEUIL(sn)-.9*bd**3+.40>0 and NEIGES[cel][min(511,max(0,int(v*512))),min(511,max(0,int(u*512)))]>.04: return True
    return False
def bombe(cel,u,t,sn):
    """de combien la neige monte au-dessus des aiguilles, au point (u, t) de l'image, entre -0,1 (rien : le coussin plonge sous la branche) et 1"""
    q=NEIGES[cel]; e=(q[min(511,max(0,int(t*512))),min(511,max(0,int(u*512)))]-SEUIL(sn)+.06)/.30; return math.sqrt(max(0,min(1,e)*(2-min(1,e)))) if e>0 else max(-.10,e)
def coussin(M,E,cel,o,a,L,w,e0,d,plie,ao0,sn,h,ss,cols=(-1,-.5,0,.5,1),mini=.38):
    """neige épaisse posée sur une branche : une nappe bombée au-dessus des aiguilles, moins chargée vers ses bords et contre le tronc, pour finir avant le bord de la maille ; même image que la branche, donc mêmes doigts"""
    dh=np.array([math.cos(a),math.sin(a),0]); sd=np.array([-math.sin(a),math.cos(a),0]); G=[]; cx,cy=CEL[cel]; env=E[cel]; F=lambda s:o+dh*L*s*math.cos(e0)*(1-.12*s*d)+UP*L*(math.sin(e0)*s-d*s*s+.42*d*s**3.4); haut=0; T=TAS*min(1,.35+L*.35)
    for i,s in enumerate(ss):
        ev=max(env[int((ss[max(0,i-1)]+s)*16):int((ss[min(len(ss)-1,i+1)]+s)*16)+1]); row=[]
        for v in cols:
            u=.5+.5*v*ev; sm=max(.01,sn-.26*max(0,abs(v)-.5)*2-(.20 if i==0 else .12 if i==len(ss)-1 else 0)); b=bombe(cel,u,.994-.985*s,sm); haut=max(haut,b); p=F(s)+sd*w*v*ev*math.cos(plie)*.98-UP*w*ev*abs(v)**1.45*math.sin(plie)*(.55+.45*s)+UP*(T*max(b,0)+.028); nn=UP+dh*.22+sd*v*.40; row.append((p,((cx+u)/4,(cy+.994-.985*s)/2),nn/np.linalg.norm(nn),(min(1,ao0+(1-ao0)*s**.6),sm,h,.8 if 0<i<len(ss)-1 and abs(v)<1 else BORD)))
        G.append(row)
    if haut>mini: M.grille(G,cel)      # presque pas de neige : pas de nappe
def pied(M,axe,ra,k):
    """Ultra : la neige qui remonte au pied du tronc, plus haut du côté du vent"""
    n=16 if k>5 else 9; G=[]
    for i,(rr,z) in enumerate(((2.0,-.42),(1.65,-.04),(1.36,.14),(1.08,.30),(.82,.44))):
        row=[]
        for j in range(n+1): f=j/n*2*math.pi; q=np.array([math.cos(f),math.sin(f),0]); v=max(0,q@np.array([-.86,.50,0])); b=1+.10*math.sin(3*f+1)+.07*math.sin(5*f); R=(ra*1.45+.02)*rr*(1+.35*v*(i<3)); m=q*.75+UP*(.95 if i<3 else .5); row.append((axe(0)*0+axe(max(z,0))*np.array([1,1,0])+q*R*b+UP*(.22+(z-.22)*(.62+.75*v)*b if i>1 else z),((.5,.8,1,1,1)[i],0),m/np.linalg.norm(m),(1,1,0,PIED)))
        G.append(row)
    M.grille(G)
PAQUET,PIED=.30,.38      # matières d'Ultra (arbre.gdshader) : neige posée sur un rameau, neige au pied du tronc
ULTRA=False
def rameaux_u(M,E,niv,cel,o,a,L,w,e0,d,plie,ao0,sn,h,n):
    """Ultra : un rameau et sa neige. La neige est une nappe bombée qui lit la même image que les aiguilles : son bord suit leurs doigts (arbre.gdshader, matière PAQUET)"""
    carte(M,E,niv,cel,o,a,L,w,e0,d,plie,ao0,sn if niv!=PRES else sn*.55,h,1,n)
    if niv!=PRES or sn<.22: return
    dh=np.array([math.cos(a),math.sin(a),0]); sd=np.array([-math.sin(a),math.cos(a),0]); G=[]; cx,cy=CEL[cel]; env=E[cel]; F=lambda s:o+dh*L*s*math.cos(e0)*(1-.12*s*d)+UP*L*(math.sin(e0)*s-d*s*s+.42*d*s**3.4); T=(.07+.17*sn)*min(1,.4+L*.4); ss=(.06,.36,.68,1.) if L>1.1 else (.08,.52,1.)
    for i,s in enumerate(ss):
        ev=max(env[int((ss[max(0,i-1)]+s)*16):int((ss[min(len(ss)-1,i+1)]+s)*16)+1]); row=[]
        for v in (-1,-.45,.45,1):
            bom=(1-abs(v)**2.2)*(.55+.45*math.sin(math.pi*min(1,.25+s*.62))); p=F(s)+sd*w*v*ev*math.cos(plie)*1.02-UP*w*ev*abs(v)**1.3*math.sin(plie)*(.55+.45*s)+UP*(T*bom+.022); nn=UP+dh*(.55*s)+sd*v*.75; row.append((p,((cx+.5+.5*v*ev)/4,(cy+.994-.985*s)/2),nn/np.linalg.norm(nn),(min(1,ao0+(1-ao0)*s**.6),max(0,sn-(.30 if i==0 else 0)),h,PAQUET)))
        G.append(row)
    M.grille(G)
def sapin_u(E,niv,seed,large,par,etages,bas,tombe,neige):
    """Ultra : un grand arbre dessiné à sa taille (H = 22 m) : deux fois plus d'étages, branches qui plient sous la neige, paquets au bout, vert sombre entre eux"""
    R0=random.Random(seed); M=Maille(); pli=[R0.uniform(-.12,.12),R0.uniform(-.12,.12)]; axe=lambda z:np.array([pli[0]*math.sin(z*.22),pli[1]*math.sin(z*.19+1),z]); pr=niv==PRES
    tronc(M,axe,.33,10 if pr else 5,[-.3,.05,.35,.9,1.8,3.5,7,12,17,H*.985] if pr else [-.3,.25,4,H*.985])
    for w in range(etages):
        r1=random.Random(seed*1000+w); f=w/(etages-1); rot=w*2.4+r1.uniform(0,1); k=max(4,round(par*(1-f*.25))); gene=r1.uniform(.86,1.12)
        for i in range(k):
            r=random.Random(seed*100000+w*100+i); a=rot+2*math.pi*(i+r.uniform(-.25,.25))/k; z=H*(bas+(.965-bas)*f**.94)+r.uniform(-.42,.42); R=large*(1-f)**.82*(1-.22*max(0,1-f/.12))*gene+.26; L=R*r.uniform(.70,1.14); lourd=r.random()<.42+.4*neige; sn=max(0,min(1,(neige+r.uniform(.0,.35)) if lourd else neige*.45+r.uniform(-.2,.15))); e=.04+.72*f**1.4+r.uniform(-.17,.15); d=(tombe+(.14 if lourd else -.05))*(1-f*.6)*r.uniform(.8,1.25); plie=.85+r.uniform(-.15,.2); h=r.random(); o=axe(z); dh=np.array([math.cos(a),math.sin(a),0]); G=lambda s:o+dh*L*s*math.cos(e)*(1-.12*s*d)+UP*L*(math.sin(e)*s-d*s*s+.42*d*s**3.4)
            if niv==OMBRE:      # ombre : des triangles pleins et effilés, sans image à lire ; assez fins pour que le bord de l'ombre reste celui d'un sapin
                sd=np.array([-math.sin(a),math.cos(a),0]); b=len(M.P); la=min(.60,.12+.13*L); q=(-1)**(w+i); T=[(G(0),G(.55)+sd*la-UP*.15,G(1.)),(G(0),G(1.),G(.55)-sd*la-UP*.15),(G(.30),G(.62)+(sd*q*.42*L-UP*.12*L),G(.46))]
                for t in T: M.P+=list(t); M.N+=[UP]*3; M.U+=[(0,0)]*3; M.C+=[(1,0,h,1)]*3
                M.I+=list(range(b,b+9)); continue
            cel=r.choice(('s1','s2','s3')); la=(.42+.24*L)*r.uniform(.85,1.1) if L>1 else L*.55; rameaux_u(M,E,niv,cel,o,a,L,min(la,L*.6),e,d,plie,.16,sn,h,4 if pr else 1 if niv==TUILE else 2)
            if f<.96: carte(M,E,niv,'rid',o-UP*.04,a+.03,L*.95,min(1.05,.16+L*.31)*r.uniform(.75,1.2)*(1.25 if niv==TUILE else 1),e,d,0,.10,0,h,1,3 if pr else 1,True,r.uniform(-.3,.3))
            if L<.9 or niv==TUILE and (i+w)%2: continue
            nr=1.05 if pr else .22 if niv==TUILE else .42
            for q in range(max(1,round(L*nr))):      # rameaux de côté, de plus en plus courts vers la pointe ; ils pendent
                sd=(-1)**(q+i+w); s=min(.88,.20+.68*(q+r.uniform(.1,.9))/max(1,round(L*nr))); l2=(.55+.34*L*(1-s))*r.uniform(.8,1.2); a2=a+sd*r.uniform(.55,.95); n2=max(0,min(1,sn+r.uniform(-.22,.12))); rameaux_u(M,E,niv,r.choice(('s1','s2')),G(s)-UP*.02,a2,l2,l2*.50,e-1.0*d*s-r.uniform(.05,.28),d*1.0,.85,.16+.5*s,n2,(h+.37*q+.11)%1,2 if pr else 1)
    if niv==OMBRE: carte(M,E,niv,'s2',axe(H*.94),.4,.9,.2,1.45,0,.5,.7,0,.5,1,1); return M
    for i in range(4 if pr else 3): rameaux_u(M,E,niv,'s2',axe(H*.955),i*6.2832/4+.4,.62,.24,.85,.10,.5,.7,neige*.8,.5,1)
    for i in range(2): carte(M,E,niv,'rid',axe(H*.955),.3+1.6*i,.95,.17,1.50,0,.2,.8,0,.5,1,1)
    return M
def morts(M,E,axe,seed,niv,z0,z1,n,l):
    """branches mortes, nues, au bas des troncs"""
    r=random.Random(seed+77)
    for i in range(n if niv==PRES else n//2 if niv==MOYEN else 0): L=l*r.uniform(.5,1.2); carte(M,E,niv,r.choice(('m1','m2')),axe(r.uniform(z0,z1)),i*2.4+r.uniform(-.4,.4),L,L*.36,r.uniform(-.15,.20),r.uniform(.1,.3),r.uniform(.1,.6),.55,.35,r.random(),.5,2)
def sapin(E,niv,seed,large,par,etages,bas,tombe,neige):
    R0=random.Random(seed); M=Maille(); pli=[R0.uniform(-.10,.10),R0.uniform(-.10,.10)]; axe=lambda z:np.array([pli[0]*math.sin(z*.35),pli[1]*math.sin(z*.3+1),z])
    tronc(M,axe,.27,(10,5,3,3)[niv],([-.3,.05,.35,.9,1.8,3.5,6,9,12,H*.985],[-.3,.25,3,H*.985],[-.3,H*.97],[-.3,H*.97])[niv])
    for w in range(etages):
        r1=random.Random(seed*1000+w); f=w/(etages-1); rot=w*2.4+r1.uniform(0,1); k=max(5,round(par*(1-f*.20)))
        for i in range(k):
            r=random.Random(seed*100000+w*100+i); a=rot+2*math.pi*(i+r.uniform(-.22,.22))/k; z=H*(bas+(.955-bas)*f**.92); R=large*(1-f)**.80*(1-.18*max(0,1-f/.10))+.30; L=R*r.uniform(.74,1.16); e=-.10+.75*f**1.3+r.uniform(-.09,.09); d=tombe*(1-f*.55)*r.uniform(.75,1.3); o=axe(z+r.uniform(-.24,.24)); la=L*(.56+.12*f)*r.uniform(.9,1.15); cel=r.choice(('s1','s2','s3','s3')); sn=max(0,min(1,neige+r.uniform(-.30,.30))); plie=.80+r.uniform(-.15,.20); h=r.random(); ha=min(1.1,.12+L*.42)*r.uniform(.8,1.1); ro=r.uniform(-.35,.35); g=1.28 if niv==TUILE else 1
            if niv==OMBRE and w%2 or niv==TUILE and (i+w)%2: continue      # de loin, une branche sur deux, plus large, à tous les étages : sinon le tronc se voit entre deux plateaux
            if niv==PRES: coussin(M,E,cel,o,a,L,la,e,d,plie,.20,sn,h,(.03,.27,.52,.77,1) if f<.6 else (.03,.45,1))
            carte(M,E,niv,cel,o,a,L*(1.04 if niv==TUILE else 1),la*g,e,d,plie,.20,sn,h,1,(4,2,1,1)[niv])
            if f<.95 and (niv<TUILE or (i//2+w)%2==0): carte(M,E,niv,'rid',o-UP*.05,a+.03,L*.92,ha*g,e,d,0,.14,0,h,1,(3,1,1,1)[niv],True,ro)
            if niv==PRES and f<.95:
                for q in (-1,1) if sn<.62 else ((-1)**(w+i),):      # deux branches filles : le volume, vu de côté ; une seule sous une branche très chargée, qui les cache
                    s=r.uniform(.22,.46); oo=o+np.array([math.cos(a),math.sin(a),0])*L*s*math.cos(e)*(1-.12*s*d)+UP*L*(math.sin(e)*s-d*s*s-.015); l2=L*(1-s)*r.uniform(.72,.98); c2=r.choice(('s1','s2')); a2=a+q*r.uniform(.42,.75); e2=e-.55*d*s-r.uniform(.0,.18); n2=max(0,sn+r.uniform(-.25,.15)); coussin(M,E,c2,oo,a2,l2,l2*.62,e2,d*.8,.75,.40,n2,h,(.04,.5,1),(-1,0,1) if f>.45 else (-1,-.4,.4,1),.70); carte(M,E,niv,c2,oo,a2,l2,l2*.62,e2,d*.8,.75,.40,n2,h,1,2)
    for i in range((4,3,2,2)[niv]): carte(M,E,niv,'s2',axe(H*.93),i*6.2832/(4,3,2,2)[niv]+.4,.60,.26,.85,.10,.5,.7,neige*.8,.5,1,1)
    for i in range((2,2,1,1)[niv]): carte(M,E,niv,'rid',axe(H*.945),.3+1.6*i,.75,.17,1.50,0,.2,.8,0,.5,1,1)
    return M
def dome(M,c,n,R,sn,ao,h,niv):
    """touffe de pin : carré bombé tourné vers n"""
    n=n/np.linalg.norm(n); t=np.cross(n,[.3,.9,.1]); t/=np.linalg.norm(t); b=np.cross(n,t); cx,cy=CEL['c2']; k=2 if niv==PRES else 1; G=[]
    for i in range(k+1):
        row=[]
        for j in range(k+1):
            u,v=i/k*2-1,j/k*2-1; q=u*u+v*v; p=c+(t*u+b*v)*R+n*R*(.42-.42*q); nn=n*.7+(t*u+b*v)*.6; nn/=np.linalg.norm(nn); row.append((p,((cx+.5+.47*u)/4,(cy+.5+.47*v)/2),nn,(ao*(1-.12*q),sn,h,1)))
        G.append(row)
    M.grille(G)
def pin(E,niv,seed,large,neige):
    """pin cembro : fût, branches relevées, touffes serrées au bout ; silhouette ovale et trouée"""
    R0=random.Random(seed); M=Maille(); axe=lambda z:np.array([.25*math.sin(z*.45),.2*math.sin(z*.6+1)-.17,z]); tronc(M,axe,.30,(10,5,3,3)[niv],([-.3,.05,.35,.9,1.8,3,4.5,6,8,10,12,H*.97],[-.3,.25,3,6,9,H*.95],[-.3,6,H*.95],[-.3,H*.95])[niv],.5); N=15
    for w in range(N):
        r1=random.Random(seed*1000+w); f=w/(N-1); rot=w*2.1+r1.uniform(0,1); k=6 if f<.8 else 5
        for i in range(k):
            r=random.Random(seed*100000+w*100+i); a=rot+2*math.pi*(i+r.uniform(-.28,.28))/k; z=H*(.13+.80*f)+r.uniform(-.35,.35); R=large*(math.sin(math.pi*(.24+.70*f))**.8)*(1-.25*f)+.12; L=R*r.uniform(.66,1.18); e=.05+.60*f+r.uniform(-.14,.14); sn=max(0,min(1,neige+r.uniform(-.3,.3))); h=r.random(); o=axe(z); dh=np.array([math.cos(a),math.sin(a),0]); sd=np.array([-math.sin(a),math.cos(a),0]); F=lambda s:o+dh*L*s*math.cos(e)+UP*L*(math.sin(e)*s+.22*s*s)
            g=(1,1.05,1.45,1.35)[niv]
            if niv>=TUILE:
                if (w+i)%2 and f<.9: continue
                dome(M,F(.72),dh*.55+UP*.9,L*.34*g+.30,sn,.8,h,niv) if niv==TUILE else [losange(M,F(q)+sd*L*v*g,dh,sd,(L*.36*g+.34)*t) for q,v,t in (((.95,.05,.62),(.75,.30,.62),(.72,-.28,.62),(.45,.12,.70)) if ULTRA else ((.78,.18/g,1.22),(.48,-.18/g,1.22)))]
                if niv==TUILE: dome(M,F(.40)-UP*.1,dh+UP*.15,L*.26*g+.26,sn*.6,.45,h,niv)
                continue
            if niv==PRES: G=[[(F(s)+q*(.045*(1-.6*s)),(j,s*L/2),np.array([0,0,1.]),(.30+.3*s,0,0,0)) for j,q in enumerate((sd,UP,-sd))] for s in (0,.5,.92)]; M.grille(G)
            T=[(.98,0,.0,.27),(.80,.42,.25,.27),(.76,-.42,.25,.27),(.52,.20,.55,.25),(.46,-.35,-.1,.25)] if niv==PRES else [(.92,.12,.1,.31),(.68,-.30,.3,.31),(.45,.2,.2,.28)]
            for s,q,up,rr in T:
                s*=r.uniform(.92,1.06); c=F(s)+sd*q*L*.55*r.uniform(.7,1.3); R1=(rr*L*.62+.17)*r.uniform(.85,1.2)*g; aa=.42+.58*s*s; dome(M,c,dh*(.35+.5*s)+sd*q*.9+UP*(.75+up)+np.array([r.uniform(-.2,.2),r.uniform(-.2,.2),0]),R1,sn,aa,h,niv)
                if niv==PRES or s>.8: dome(M,c-UP*R1*.45,dh*(.9)+sd*q*1.1-UP*.05,R1*.85,sn*.35,aa*.62,h,MOYEN)
    for i in range((5,3,2,2)[niv]): a=i*2.1; c=axe(H*(.90+.022*i)); n=np.array([math.cos(a)*.7,math.sin(a)*.7,.8]); (dome(M,c+n*[.12,.12,.05],n,.42*(1,1,1.2,1)[niv],neige,.95,.5,niv) if niv<OMBRE else losange(M,c,n*[1,1,0],np.cross(n,UP),.40))
    return M
def losange(M,c,d,s,R):
    """ombre d'une touffe : trois aiguilles croisées"""
    d=d/np.linalg.norm(d); s=s/np.linalg.norm(s)
    for u,v,k in ((d,s,1),(d*.3+s*.95,d,.95),(d*.3-s*.95,UP,.9)): b=len(M.P); M.P+=[c-u*R*.45-v*R*.66*k,c+u*R*.95,c-u*R*.45+v*R*.66*k]; M.N+=[UP]*3; M.U+=[(0,0)]*3; M.C+=[(1,0,.5,1)]*3; M.I+=[b,b+1,b+2]
def nu(E,niv,seed,large,neige):
    M=Maille(); axe=lambda z:np.array([.12*math.sin(z*.5),.10*math.sin(z*.7),z]); tronc(M,axe,.24,(10,5,3,3)[niv],([-.3,.05,.35,.9,1.8,3.5,6,9,12,H*.99],[-.3,.25,5,H*.98],[-.3,H*.98],[-.3,H*.98])[niv],.95); N=25
    for w in range(N):
        r1=random.Random(seed*1000+w); f=w/(N-1)
        for i in range(4):
            if niv==TUILE and (i+w)%2: continue
            r=random.Random(seed*100000+w*100+i); a=w*2.4+r1.uniform(0,1)+6.2832*(i+r.uniform(-.3,.3))/4; z=H*(.12+.85*f); R=large*(1-f)**.8+.28; L=R*r.uniform(.65,1.15); e=.02+.55*f+r.uniform(-.16,.16); d=.24*r.uniform(.5,1.5); sn=max(0,min(1,neige+r.uniform(-.3,.3))); h=r.random(); o=axe(z+r.uniform(-.2,.2)); cel=r.choice(('m1','m2')); g=1.15 if niv==TUILE else 1
            if niv==OMBRE:
                if i%4==3: continue
                s=np.array([-math.sin(a),math.cos(a),0])*(.05+.09*L); dd=np.array([math.cos(a),math.sin(a),0]); b=len(M.P); M.P+=[o+s,o-s,o+dd*L+UP*L*(math.sin(e)-d*.6)]; M.N+=[UP]*3; M.U+=[(0,0)]*3; M.C+=[(1,0,h,1)]*3; M.I+=[b,b+1,b+2]; continue
            carte(M,E,niv,cel,o,a,L,L*.44*g,e,d,.85+r.uniform(-.2,.2),.62,sn,h,.5,(3,2,1,1)[niv])
            if niv<TUILE or (i//2+w)%2==0: carte(M,E,niv,'m2',o,a+.04,L*.96,L*.34*g,e,d,0,.6,0,h,.5,(3,1,1,1)[niv],True,r.uniform(-.4,.4))
    morts(M,E,axe,seed,niv,.8,1.9,4,1.0); return M
def modeles():
    global NEIGES,H; NEIGES=neiges(); E=contours(); out=open(J+('/data/arbres_ultra.bin' if ULTRA else '/data/arbres.bin'),'wb')
    for nom,f in (('épicéa',lambda n:sapin_u(E,n,3,4.2,6,44,.075,.42,.66) if ULTRA else sapin(E,n,3,2.75,6,27,.045,.50,.60)),('épicéa chargé',lambda n:sapin_u(E,n,11,3.75,6,46,.055,.52,.82) if ULTRA else sapin(E,n,11,2.45,6,28,.03,.62,.86)),('pin cembro',lambda n:pin(E,n,7,2.75,.55)),('mélèze',lambda n:nu(E,n,9,2.9,.42))):
        t=[]; H=22. if ULTRA and nom[0]=='é' else 14.
        for n in ((PRES,MOYEN,OMBRE,TUILE) if ULTRA else range(4)):
            M=f(n); P,N,U,C=(np.array(q,np.float32) for q in (M.P,M.N,M.U,M.C)); s=1/(H*.58); P=np.stack([P[:,0]*s,P[:,2]/H,-P[:,1]*s],1); N=np.stack([N[:,0],N[:,2],-N[:,1]],1); I=np.array(M.I,np.int32); t.append(f'{NOMS[n]} {len(I)//3}'); assert P[:,1].max()<1.08 and np.abs(P[:,[0,2]]).max()<.56,(nom,n,P.max(0),np.abs(P).max(0))
            out.write(np.array([len(P),len(I)],np.int32).tobytes()); [out.write(np.ascontiguousarray(q).tobytes()) for q in (P,N,U,C,I)]
        print(nom,': triangles',', '.join(t))
def loin():
    """assemble les vues de tools/bake_arbres_loin.gd (dossier SRC/loin) : 4 essences x 4 côtés, cases de 256 x 512"""
    col=np.zeros((1024,2048,4),np.float32); nor=np.zeros((1024,2048,4),np.float32); L=lambda n,k:np.array(Image.open(f'{SRC}/loin/{n}_{k}.png').convert('RGBA')).astype(np.float32)/255
    for sp in range(4):
        for v in range(4):
            c,n,q=(L(f'{sp}{v}',k) for k in range(3)); a=c[...,3:]; h,w=a.shape[0]//4*4,a.shape[1]//4*4; lit=c[...,:3]**2.2; P=np.dstack([lit*a,n[...,:2]*a,q[...,:2]*a,a])[:h,:w].reshape(h//4,4,w//4,4,8).mean((1,3))
            P=np.dstack([np.array(Image.fromarray(P[...,k]).resize((256,512),Image.BOX)) for k in range(8)]); a=P[...,7]; A=a>.03; V=P[...,:7]/np.maximum(a[...,None],1e-3)
            for sg in (1.5,5,16,50):
                w8=gf(a,sg)[...,None]; b=np.dstack([gf(P[...,k],sg) for k in range(7)])/np.maximum(w8,1e-5); m=(w8[...,0]>.004)&~A; V[m]=b[m]; A|=m
            V[~A]=V[A].mean(0); z=(slice(v%2*512,v%2*512+512),slice((sp+4*(v//2))*256,(sp+4*(v//2))*256+256)); V=V.clip(0,1); a[:3]=0; a[:,:3]=0; a[:,-3:]=0; col[z]=np.dstack([V[...,:3]**(1/2.2),a]); nor[z]=V[...,3:]
    I=lambda a:Image.fromarray((a.clip(0,1)*255+.5).astype(np.uint8)); I(col).save(J+'/models/arbres_loin_col.webp',quality=92,method=4,exact=True); I(nor).save(J+'/models/arbres_loin_nor.webp',quality=92,method=4,exact=True)
if __name__=='__main__':
    if 'loin' in sys.argv: loin()
    if 'textures' in sys.argv or 'neige' in sys.argv: textures()
    if 'modeles' in sys.argv: modeles()
    if 'ultra' in sys.argv: ULTRA=True; modeles()      # data/arbres_ultra.bin : arbres vus de près et à mi-distance, neige en paquets, sur les troncs et à leur pied (qualité Ultra)
