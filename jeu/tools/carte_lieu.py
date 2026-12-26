import json,sys,math,numpy as np
from PIL import Image,ImageDraw
D='data/'; f=json.load(open(D+'features.json')); v=json.load(open(D+'village.json')); g=json.load(open(D+'gens.json'))
cx,cz,R,out=float(sys.argv[1]),float(sys.argv[2]),float(sys.argv[3]),sys.argv[4]; P=1100; s=P/(2*R)
def T(x,z): return ((x-cx+R)*s,(z-cz+R)*s)
Q=[np.fromfile(D+'core_low_%d.f32'%i,'<f4') for i in range(4)]; n=int(round(len(Q[0])**.5))
def H(x,z):
    q=(0 if x<2048 else 1)+(0 if z<2048 else 2); ox=-2048 if x<2048 else 2048; oz=-2048 if z<2048 else 2048
    i=min(max(int((x-ox)/4096*(n-1)),0),n-1); j=min(max(int((z-oz)/4096*(n-1)),0),n-1); return Q[q][j*n+i]
hh=np.array([[H(cx-R+(i+.5)*2*R/220,cz-R+(j+.5)*2*R/220) for i in range(220)] for j in range(220)])
gz,gx=np.gradient(hh,2*R/220); sh=np.clip(200+90*(gx*.7+gz*.7),60,255); im=Image.fromarray(sh.astype('uint8')).resize((P,P),Image.BILINEAR).convert('RGB'); d=ImageDraw.Draw(im)
for p in f['pistes']:
    q=[T(*a[:2]) for a in p['pts']]; d.line(q,fill=(90,140,255),width=3)
for p in f['roads']:
    q=[T(*a[:2]) for a in (p['pts'] if isinstance(p,dict) else p)]; d.line(q,fill=(120,120,120),width=2)
for l in f['lifts']: d.line([T(*a[:2]) for a in l['pts']],fill=(255,0,255),width=2)
for i,b in enumerate(f['buildings']):
    q=[T(*a) for a in b['pts']]; d.polygon(q,fill=(150,90,50),outline=(0,0,0))
for k,c in (('lampes',(255,200,0)),('rateliers',(0,160,0)),('tables',(255,60,0))):
    for a in v[k]: x,y=T(*a[:2]); d.ellipse([x-3,y-3,x+3,y+3],fill=c)
for b in g['boucles']: q=[T(b['pts'][i],b['pts'][i+1]) for i in range(0,len(b['pts']),2)]; d.line(q,fill=(0,200,200),width=2)
for k in range(0,int(2*R),50):
    for kk in range(0,int(2*R),50):
        X=math.ceil((cx-R)/50)*50+k; Z=math.ceil((cz-R)/50)*50+kk; x,y=T(X,Z); d.point((x,y),fill=(255,0,0))
        if k%100==0 and kk%100==0: d.text((x,y),'%d,%d\n%d'%(X,Z,H(X,Z)),fill=(200,0,0))
for a in sys.argv[5:]:
    x,z,c=map(float,a.split(',')); X,Y=T(x,z); d.line([(X,Y),T(x+R*.2*math.sin(c),z+R*.2*math.cos(c))],fill=(255,0,0),width=4); d.ellipse([X-6,Y-6,X+6,Y+6],fill=(255,0,0))
for fn,k in (('forest.f32',3),('groves.f32',3)):
    t=np.fromfile(D+fn,'<f4').reshape(-1,k); t=t[(abs(t[:,0]-cx)<R)&(abs(t[:,1]-cz)<R)]
    for q in t: x,y=T(q[0],q[1]); d.ellipse([x-2,y-2,x+2,y+2],fill=(0,90,0))
im.save(out)
