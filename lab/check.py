import numpy as np,cv2,ctypes,json,sys,os,time
from pathlib import Path
P=Path(__file__).resolve().parent
exec((P/'motion.py').read_text().split('def getdepth')[0]);cv2.setNumThreads(1)
allshots=[json.load(open(f'move{i}.json')) for i in range(3)]
if Path('tracks.json').exists():allshots=json.load(open('tracks.json'))
_skies={}
def draw(q,W=800,H=450):
 q=np.asarray(q);d=np.zeros((H,W),np.float32);
 if (H,W) not in _skies:
  sky=np.empty((H,W,3),np.uint8);sky[:]=np.linspace([236,219,198],[222,232,222],H,dtype=np.uint8)[:,None,:];_skies[(H,W)]=sky
 img=_skies[(H,W)].copy();R=cv2.Rodrigues(q[:3])[0];params=np.ascontiguousarray(np.r_[R.ravel(),q[3:6],q[6]],dtype='f');lib.raster(geo.ctypes.data,len(geo),params.ctypes.data,d.ctypes.data,W,H,img.ctypes.data,None);return img
if __name__=='__main__':
 for k,arr in enumerate(allshots):
  cap=cv2.VideoCapture(str(files[k]));i=0;sheet=np.zeros((len(arr)*288,3*256,3),np.uint8)
  for j,s in enumerate(arr):
   for t,m in enumerate([s['start'],s['ref'],s['end']-1]):
    while i<=m:_,im=cap.read();i+=1
    ref=cv2.resize(im,(256,144));cv2.putText(ref,str(s['shot']),(2,17),0,.55,(0,255,255),2);sheet[j*288:j*288+144,t*256:t*256+256]=ref;sheet[j*288+144:(j+1)*288,t*256:t*256+256]=cv2.resize(draw(s['pose'][m-s['start']]),(256,144),interpolation=cv2.INTER_AREA)
  cap.release();cv2.imwrite('r%d.jpg'%k,sheet)
