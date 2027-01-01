"""Paint studio maps from analytic gradients. Does not read photographs."""
import numpy as np
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import random,math
out=Path(__file__).resolve().parent/'maps';out.mkdir(exist_ok=True)
def save(v,name):Image.fromarray(np.uint8(np.clip(v,0,255))).save(out/name)
rng=np.random.default_rng(47);random.seed(47)
z,x=np.mgrid[222:-2:1024j,-82:82:1024j];a=abs(x)
def patch(cx,cz,w,h):return np.exp(-((a-cx)/w)**2-((z-cz)/h)**2)
base=np.full((*x.shape,3),[237.,191.,179.]);
def blend(c,w):
 global base
 u=np.clip(w,0,1)[...,None];base=base*(1-u)+np.array(c)*u
blend([251,218,207],patch(0,82,65,85)*.82);blend([246,147,145],.42*patch(44,71,19,11)+.19*patch(3,59,14,7));blend([162,99,94],.38*patch(33,99,18,7.5)+.10*patch(33,90,17,3));blend([179,100,90],.55*patch(8,54,4,1.6));blend([249,211,196],.38*patch(0,15,20,6));
dz=z-(33.7+2.85*(a/24)**2+.33*np.sin(x*.14));w=np.clip(1-(x/24)**2,0,1)**.76;h=np.where(dz>0,(4.4+1.5*np.exp(-((a-5)/3)**2))*w,6.3*w);blend([219,120,130],np.clip((h-abs(dz)+1.5)/2.8,0,1)*.94*np.clip((24-a)/2,0,1));blend([239,161,162],patch(0,31,12,2)*.48);blend([125,58,68],np.exp(-(dz/.49)**2)*w*.77)
# Broken brow feathering follows each brow, outside the eye opening.
bz=115.8+4*np.exp(-((a-37)/13)**2)-.012*(a-34)**2+.35*np.sin(x*.17);fade=np.clip((a-13)/6,0,1)*np.clip((54-a)/10,0,1);blend([64,44,43],np.exp(-((z-bz)/(1.1+1.4*fade))**2)*fade*(.64+.09*np.sin(4*x+1.4*z)))
base+=rng.normal(0,.64,x.shape)[...,None];save(base,'face.png')
y,x=np.mgrid[18.5:-18.5:512j,-18.5:18.5:512j];r=np.hypot(x,y);theta=np.arctan2(y,x);base=np.full((*x.shape,3),[233.,215.,209.]);blend([186,135,137],np.clip((abs(x)-8)/9,0,1)*.68);blend([45,31,32],np.clip((7.22-r)*3.2,0,1));q=(.5+.5*np.cos(theta*68+np.sin(theta*19)*2+np.sin(theta*183)))**.5;blend([117,76,56],np.exp(-((r-4.8)/1.6)**2)*(.36+.25*q)*np.clip(.7-y/12,0,1));blend([23,18,23],np.clip((3.45-r)*3.8,0,1));blend([253,241,230],np.exp(-(((x+2.2)/.78)**2+((y-2.6)/.57)**2)*1.8)*.96);blend([220,186,171],np.exp(-(((x-2.7)/.27)**2+((y+3)/.25)**2))*.7);save(base,'eye.png')
for wispy in [False,True]:
 im=Image.new('RGBA',(512,1024),(38,30,35,0));draw=ImageDraw.Draw(im)
 for j in range(130 if wispy else 1560):
  u= random.gauss(.5,.20) if wispy else random.uniform(-.05,1.05);bend=random.gauss(0,6);f=random.uniform(-6,12);phase=random.random()*6;end=random.uniform(.49,1.04) if wispy else 1.05
  col=tuple(int(x+f) for x in (38,31,36))+(255,);path=[]
  for k in range(51):
   t=k*.02*end;path.append((int(512*u+math.sin(t*4+phase)*5+bend*t),int(t*1024)))
  draw.line(path,fill=col,width=random.choice([1,2,3]) if wispy else random.choice([2,3,4,5]))
 data=np.array(im,dtype=float);data[:,:,:3]*=np.linspace(.85,1.13,1024)[:,None,None];save(data,'wisps.png' if wispy else 'silk.png')
