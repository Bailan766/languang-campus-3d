import sys,os,math,json,cv2,numpy as np
from pathlib import Path
P=Path(__file__).resolve().parent;exec(compile((P/'shots.py').read_text().split("if __name__=='__main__':")[0],str(P/'shots.py'),'exec'))
from scipy.ndimage import gaussian_filter1d
from scipy.interpolate import PchipInterpolator
files=sorted((P/'input').glob('*.mp4'));cv2.setNumThreads(2)
shots[4]=(1,1572,*shots[4][2:]);shots[5]=(1,1922,2258,*shots[5][3:]);shots[0]=(0,11,*shots[0][2:]);
# Camera estimates for front gate segments. Camera is +X looking westward.
def look(eye,target,f):
 eye=np.array(eye,float);z=np.array(target)-eye;z=z/np.linalg.norm(z);x=np.cross(z,[0,1,0]);x=x/np.linalg.norm(x);y=np.cross(z,x);R=np.array([x,y,z]);return np.r_[cv2.Rodrigues(R)[0].ravel(),-R@eye,f]
def gate(x,h,z,pan,vertical,focus=612):return look([x,h,z],[x-100,h+vertical,z+pan],focus)
custom={6:gate(232,4.6,135,2,-3.7,570),7:gate(184,23,134,0,-18,560)}
# only distinct, single-camera intervals. Omitted cross-fades retain no fabricated camera.
for start,end,ref,name,q in [(0,222,156,'校门外升起',gate(279,11,135,0,-7,575)),(252,595,382,'校门上方前推',gate(206,6.7,135,0,-12.5)),(641,797,729,'校名墙退后',gate(243,4.4,135,-.8,-1,605)),(850,1089,966,'门房侧移',gate(238,3.8,128,-26,1,535)),(1089,1280,1200,'门外回望',gate(233,4,130,-113,-7,530)),(1322,1518,1410,'沿主路上升',gate(205,12,135,-.5,-15)),(2372,2672,2460,'校门向外俯瞰',look([155,52,136],[255,13,133],530)),(2720,2919,2860,'门前广场',gate(244,5.1,129,-79,-8,560))]:
 custom[len(shots)]=q;shots.append((1,start,end,ref,name,None))
# Incremental sparse optical flow. Lift tracked corners to planes near the model.
import ctypes,subprocess
lib=ctypes.CDLL(str(P/'screen.so'));ptr=ctypes.c_void_p;lib.raster.argtypes=[ptr,ctypes.c_int,ptr,ptr,ctypes.c_int,ctypes.c_int,ptr,ptr];lib.raster.restype=None
geo=np.fromfile('scene.bin',np.float32).reshape(-1,10);geo=np.ascontiguousarray(geo)
def getdepth(q):
 dep=np.zeros((450,800),np.float32);R=cv2.Rodrigues(q[:3])[0];par=np.ascontiguousarray(np.r_[R.ravel(),q[3:6],q[6]],dtype=np.float32);lib.raster(geo.ctypes.data,len(geo),par.ctypes.data,dep.ctypes.data,800,450,None,None);return dep

def stepwise(frames,q0,gateMode=False):
 prior=q0.copy();track=[prior.copy()];errors=[];dep=None;mask=np.full((450,800),255,np.uint8);mask[:70,:245]=0;mask[348:,545:]=0;mask[:31,:]=0;mask[-15:]=0
 for i in range(1,len(frames)):
  if i%10==1 or dep is None:
   dep=getdepth(prior);region=mask.copy();region[dep<.002]=0;region[:85]=0
   if gateMode or np.count_nonzero(region)<4500:region=mask.copy()
   pts=cv2.goodFeaturesToTrack(frames[i-1],310,.008,12,mask=region,blockSize=5)
   if pts is None or len(pts)<10:dep=None;track.append(prior.copy());continue
   pts=pts[:,0,:];iv=dep[pts[:,1].astype(int),pts[:,0].astype(int)];iv[iv<.002]=np.median(iv[iv>.002]) if np.any(iv>.002) else .009;R=cv2.Rodrigues(prior[:3])[0];xyz=(np.c_[(pts-[400,225])/prior[6],np.ones(len(pts))]/iv[:,None]-prior[3:6])@R
  new,s,err=cv2.calcOpticalFlowPyrLK(frames[i-1],frames[i],pts,None,winSize=(21,21),maxLevel=3);valid=(s.ravel()!=0)&(err.ravel()<30)&(new[:,0]>5)&(new[:,0]<795)&(new[:,1]>5)&(new[:,1]<445)
  pts0=pts[valid];pts=new[valid];xyz=xyz[valid];f=prior[6];K=np.array([[f,0,400],[0,f,225],[0,0,1.]])
  if len(pts)<9:dep=None;track.append(prior.copy());continue
  # Robust differential solve of a 6-DoF rigid camera update in camera space
  q=prior.copy();R=cv2.Rodrigues(q[:3])[0];cam=xyz@R.T+q[3:6];XX=cam[:,0]/cam[:,2];YY=cam[:,1]/cam[:,2];z=1/cam[:,2];one=np.ones(len(XX));zero=0*one
  jac=f*np.stack([np.c_[-XX*YY,one+XX*XX,-YY,z,zero,-XX*z],np.c_[-one-YY*YY,XX*YY,XX,zero,z,-YY*z]],axis=1);delta=pts-pts0;J=jac.reshape(-1,6);d=delta.ravel();weights=np.ones(len(pts));prior_scale=np.diag([50,50,70,1.,1.,.48]);
  if gateMode:prior_scale=np.diag([280,280,550,8,8,2.5])
  for _ in range(4):
   A=J.T*np.repeat(weights,2);u=np.linalg.solve(A@J+prior_scale@prior_scale,A@d);resid=np.linalg.norm((J@u-d).reshape(-1,2),axis=1);weights=1/(1+(resid/.8)**2)
  A=cv2.Rodrigues(u[:3])[0];q[:3]=cv2.Rodrigues(A@R)[0].ravel();q[3:6]=A@prior[3:6]+u[3:6];errors.append(float(np.median(resid)));prior=q;track.append(prior.copy())
  if len(pts)<55:dep=None
 return np.array(track),errors

def make(v):
 cap=cv2.VideoCapture(str(files[v]));series=[];idx=0
 for k,(vid,a,b,ref,label,ps) in sorted(enumerate(shots),key=lambda kv:kv[1][1]):
  if v!=vid:continue
  frames=[]
  while idx<b:
   ok,im=cap.read();assert ok
   if idx>=a:frames.append(cv2.cvtColor(cv2.resize(im,(800,450),interpolation=cv2.INTER_LINEAR),cv2.COLOR_BGR2GRAY))
   idx+=1
  q=custom[k] if k in custom else pose(ref,ps);idx0=ref-a;left,e1=stepwise(frames[:idx0+1][::-1],q,k in custom);right,e2=stepwise(frames[idx0:],q,k in custom);track=np.vstack((left[::-1],right[1:]));
  # Smooth positions and small rotations in a consistent coordinate frame
  R0=cv2.Rodrigues(q[:3])[0];R=Rotation.from_rotvec(track[:,:3]).as_matrix();eye=-np.einsum('nji,nj->ni',R,track[:,3:6]);rel=Rotation.from_matrix(R@R0.T).as_rotvec();sigma=1.2 if v==0 else 2.3
  eye=gaussian_filter1d(eye,sigma,axis=0,mode='nearest');rel=gaussian_filter1d(rel,sigma,axis=0,mode='nearest');R=Rotation.from_rotvec(rel).as_matrix()@R0;T=-np.einsum('nij,nj->ni',R,eye);track=np.c_[Rotation.from_matrix(R).as_rotvec(),T,track[:,6]]
  print(v,k,a,b,label,'err',round(np.median(e1+e2),3),'eye',eye[[0,idx0,-1]].round(1).tolist(),flush=True)
  series.append(dict(shot=k,label=label,source=v+1,start=a,end=b,ref=ref,gateEstimate=k in custom,flowMedian800=float(np.median(e1+e2)),pts=tms[v][a:b],pose=np.round(track,8).tolist()));del frames
 cap.release();(P/f'move{v}.json').write_text(json.dumps(series,ensure_ascii=False))
for v in map(int,sys.argv[1:]):make(v)
