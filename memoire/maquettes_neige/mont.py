from PIL import Image, ImageDraw, ImageFont
import glob,sys,os
S='/tmp/claude-0/s/465823952906/scratchpad/neige/'
F=glob.glob('/home/user/powder/jeu/**/*verpass*.ttf',recursive=True)+glob.glob('/usr/share/fonts/**/*Bold.ttf',recursive=True)
N=["Aujourd'hui","1  Cristal","2  Velours","3  Diamant"]
def lab(im,t,h):
    d=ImageDraw.Draw(im,'RGBA'); f=ImageFont.truetype(F[0],h)
    try: f.set_variation_by_axes([800])
    except Exception: pass
    b=d.textbbox((0,0),t,font=f); p=h//2; d.rectangle((0,0,b[2]+2*p,b[3]+p*1.4),fill=(12,22,40,215)); d.text((p,p*.7),t,font=f,fill=(255,255,255,255)); return im
def planche(nom,pre,sc):
    L=[lab(Image.open(f'{S}o/{pre}_{sc}_{k}.png').convert('RGB'),N[k],52) for k in range(4)]; w,h=L[0].size
    o=Image.new('RGB',(w,4*h+36),(12,22,40))
    for i,a in enumerate(L): o.paste(a,(0,i*(h+12)))
    o.save(S+nom,quality=90); print(nom,o.size)
if __name__=='__main__':
    print(F[:2])
    for a in sys.argv[1:]: planche(*a.split(':'))
