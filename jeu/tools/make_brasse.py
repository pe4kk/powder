"""Où la poudreuse est-elle brassée ? data/brasse.png (qualité Ultra) : 0 personne n'est passé, 255 tout est labouré. 4 m par pixel.
Règle de l'utilisateur (2026-12-28) : « brassée si des gens sont passés, lisse si personne n'est passé ».
On passe : au bord des pistes (de moins en moins loin d'elles, par langues), entre deux pistes proches, le long des itinéraires et des couloirs, au départ et à l'arrivée des remontées. Les traces des joueurs, elles, sont creusées par memoire_neige.gd.
Usage : make_brasse.py data      (à refaire si pistes, itinéraires ou remontées changent ; environ 15 s ; puis import)"""
import sys,json,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import gaussian_filter,distance_transform_edt,label
D=sys.argv[1]; N=2048; ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); r=np.random.default_rng(5); J=lambda n:json.load(open(D+"/"+n))
def bruit(m):      # taches de m mètres, réparties de 0 à 1
    a=gaussian_filter(r.standard_normal((N,N)),m/4); return np.argsort(np.argsort(a[::8,::8].ravel())).reshape(N//8,N//8).repeat(8,0).repeat(8,1).astype("f4")/(N//8)**2 if m>60 else np.clip(.5+a/a.std()*.28,0,1)
R=np.asarray(Image.open(D+"/core_mask_low.png").convert("RGBA"))[...,0].astype("f4")/255; p=R.reshape(N,2,N,2).mean((1,3))>.5
d=distance_transform_edt(~p)*4; g=gaussian_filter(bruit(90),3); f=bruit(22)
b=1-ss(4,14+34*g,d+(f-.5)*16)      # langues : 14 m du bord ici, 48 m là
lab,_=label(p); proche=gaussian_filter(p*1.,14)      # entre deux pistes proches, tout le monde coupe
b=np.maximum(b,ss(.30,.48,proche+(f-.5)*.12)*(d<60))
im=Image.new("L",(N,N)); dr=ImageDraw.Draw(im); q=lambda P:[((a[0]+2048)/4,(a[1]+2048)/4) for a in P]
for c in J("itineraires.json")+J("couloirs.json"): dr.line(q(c["pts"]),fill=255)
e=distance_transform_edt(np.asarray(im)==0)*4; b=np.maximum(b,.85*(1-ss(4,16,e+(f-.5)*12)))
im=Image.new("L",(N,N)); dr=ImageDraw.Draw(im)
for l in J("features.json")["lifts"]:
    if len(l["pts"])>1: dr.point([q([l["pts"][0]])[0],q([l["pts"][-1]])[0]],fill=255)
e=distance_transform_edt(np.asarray(im)==0)*4; b=np.maximum(b,1-ss(24,60,e+(f-.5)*30)); b=gaussian_filter(b,.8)*(1-gaussian_filter(p*1.,.5)*0)
Image.fromarray((b.clip(0,1)*255+.5).astype("u1"),"L").save(D+"/brasse.png",optimize=True)
h=~p; print("poudreuse brassée : %.1f %% du domaine, vierge : %.1f %%"%(100*(b[h]>.5).mean(),100*(b[h]<.05).mean()))
