"""Sapins réalistes légers : tronc + branches entières posées sur des cartes pliées (branche.py). Sortie : arbres.bin lu par maquette.gd (positions, normales, uv, couleurs, matière)."""
import numpy as np, math, random, sys, json
H=14.0
def arbre(seed,large,par,etages,bas,tombe,neige):
    r=random.Random(seed); P=[];N=[];U=[];C=[];M=[]
    def tri(a,b,c,ua,ub,uc,na,nb,nc,ca,cb,cc,m):
        P.extend((a,b,c));N.extend((na,nb,nc));U.extend((ua,ub,uc));C.extend((ca,cb,cc));M.append(m)
    pli=[r.uniform(-.10,.10),r.uniform(-.10,.10)]
    axe=lambda z:np.array([pli[0]*math.sin(z*.35),pli[1]*math.sin(z*.3+1),z])
    # tronc
    zs=[-.3,.25,1,3,6,9,12,H*.985]; k=8
    for i in range(len(zs)-1):
        for j in range(k):
            q=[]
            for zz,jj in ((zs[i],j),(zs[i],j+1),(zs[i+1],j+1),(zs[i+1],j)):
                a=jj/k*2*math.pi; ra=.27*(1-zz/H)**.8*(1.35 if zz<.3 else 1)+.012; n=np.array([math.cos(a),math.sin(a),0]); q.append((axe(zz)+n*ra,(jj/k*1.0,-zz/2.2),n,(.22+.55*max(0,1-zz/1.6),0,.5)))
            for t in ((0,1,2),(0,2,3)): tri(*[q[x][0] for x in t],*[q[x][1] for x in t],*[q[x][2] for x in t],*[q[x][3] for x in t],1)
    def carte(o,a,L,w,e0,d,plie,cel,ao0,sn,vert=False,roll=0.,pas=4):
        """une branche : 4 pas en long, pli en toit ; vert : rideau qui pend sous la branche"""
        dh=np.array([math.cos(a),math.sin(a),0]); sd=np.array([-math.sin(a),math.cos(a),0]); up=np.array([0,0,1.]); n=pas if not MOYEN else 2; G=[]; teinte=r.random(); cx,cy=(cel%2)*.5,(cel//2)*.5
        for i in range(n+1):
            s=i/n; c=o+dh*L*s*math.cos(e0)*(1-.12*s*d)+up*L*(math.sin(e0)*s-d*s*s+.42*d*s**3.4); row=[]
            for v in ((-1,0,1) if not vert else (0,1)):
                if vert: p=c-up*w*v*(1-.35*s)+sd*roll*v*w; uv=(cx+.25+.235*v,cy+.495-.485*s); nn=sd*(.25 if roll>=0 else -.25)+dh*.8+up*.1
                else: p=c+sd*w*v*(math.cos(plie)) - up*w*abs(v)*math.sin(plie)*(.55+.45*s) ; uv=(cx+.25+.245*v,cy+.495-.485*s); nn=up*.85+dh*.55+sd*v*.45
                rad=np.array([p[0],p[1],0]); rr=np.linalg.norm(rad); nn=nn/np.linalg.norm(nn)*.7+rad/max(rr,.01)*.45*min(1,rr); nn/=np.linalg.norm(nn)
                ao=min(1,ao0+(1-ao0)*(s**.8))*(1 if not vert else .62-.22*v); row.append((p,uv,nn,(ao,0 if vert else sn,teinte)))
            G.append(row)
        for i in range(n):
            for j in range(len(G[0])-1):
                q=(G[i][j],G[i][j+1],G[i+1][j+1],G[i+1][j])
                for t in ((0,1,2),(0,2,3)): tri(*[q[x][0] for x in t],*[q[x][1] for x in t],*[q[x][2] for x in t],*[q[x][3] for x in t],0)
    for w in range(etages):
        f=w/(etages-1); z=H*(bas+(.955-bas)*f**.92); R=large*(1-f)**.80*(1-.18*max(0,1-f/.10))+.30; k=max(5,round(par*(1-f*.20))); rot=w*2.4+r.uniform(0,1)
        for i in range(k):
            a=rot+2*math.pi*(i+r.uniform(-.22,.22))/k; L=R*r.uniform(.74,1.16); e=-.10+.75*f**1.3+r.uniform(-.09,.09); d=tombe*(1-f*.55)*r.uniform(.75,1.3); o=axe(z+r.uniform(-.24,.24)); la=L*(.56+.12*f)*r.uniform(.9,1.15); cel=r.choice((0,1,2,2))
            sn=max(0,min(1,neige+r.uniform(-.30,.30))); carte(o,a,L,la,e,d,.80+r.uniform(-.15,.20),cel,.20,sn)
            if f<.95:
                carte(o-np.array([0,0,.05]),a+r.uniform(-.05,.05),L*.92,min(1.1,.12+L*.42)*r.uniform(.8,1.1),e,d,0,3,.14,0,True,r.uniform(-.35,.35))
                for q in (() if MOYEN else (-1,1)):      # deux branches filles : le volume, vu de côté
                    s=r.uniform(.22,.46); oo=o+np.array([math.cos(a),math.sin(a),0])*L*s*math.cos(e)*(1-.12*s*d)+np.array([0,0,1.])*L*(math.sin(e)*s-d*s*s-.015); l2=L*(1-s)*r.uniform(.72,.98); carte(oo,a+q*r.uniform(.42,.75),l2,l2*.62,e-.55*d*s-r.uniform(.0,.18),d*.8,.75,r.choice((0,1)),.40,max(0,sn+r.uniform(-.25,.15)),pas=2)
    t=axe(H*.93)
    for i in range(4): carte(t,i*1.57+.4,.60,.26,.85,.10,.5,1,.7,neige*.8)
    carte(axe(H*.945),.3,.75,.17,1.50,0,.2,3,.8,0); carte(axe(H*.945),1.9,.75,.17,1.50,0,.2,3,.8,0)
    P=np.array(P,np.float32); N=np.array(N,np.float32); U=np.array(U,np.float32); C=np.array(C,np.float32); M=np.array(M)
    s=1/(H*.58); P=np.stack([P[:,0]*s,P[:,2]/H,-P[:,1]*s],1); N=np.stack([N[:,0],N[:,2],-N[:,1]],1); m=np.repeat(M,3); return [(P[m==q],N[m==q],U[m==q],C[m==q]) for q in (0,1)]
import os
MOYEN='moyen' in sys.argv
T=[arbre(3,2.75,6,27,.045,.50,.42),arbre(11,2.35,6,29,.03,.62,.62),arbre(17,3.15,7,25,.06,.42,.34),arbre(29,2.05,6,28,.04,.58,.50)]
with open('arbres_moyens.bin' if MOYEN else 'arbres.bin','wb') as f:
    f.write(np.array([len(T)],np.int32).tobytes())
    for t in T:
        print('triangles',len(t[0][0])//3,len(t[1][0])//3)
        for q in t:
            f.write(np.array([len(q[0])],np.int32).tobytes())
            for a in q: f.write(a.astype(np.float32).tobytes())
