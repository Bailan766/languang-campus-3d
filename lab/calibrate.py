import sys,json,math
from pathlib import Path
import numpy as np,cv2
from scipy.optimize import least_squares
# x east / y up / z toward plaza, station at main entrance. Coordinates on 1610x1260 rectification.
P=Path(__file__).resolve().parent
px=.30
bounds={'M':[638,925,609,655,22.2],'WN':[384,532,624,658,15.4],'WS':[382,532,754,789,15.4],'EN':[980,1107,596,634,15.4],'ES':[1037,1187,764,800,15.4],'WM':[500,597,715,754,15.4],'EM':[977,1075,725,764,15.4],'WR':[503,597,586,624,15.4],'ER':[1071,1140,634,665,15.4],'F':[403,594,188,334,13.1],'S':[379,595,452,493,12.2]}
def xyz(u,h,v):return [(u-781.5)*px,h,(v-655)*px]
land={}
for k,(l,r,b,f,h) in bounds.items():
 for i,u in enumerate([l,r]):
  for j,z in enumerate([f,b]):
   for t,y in enumerate([h,0]):land[k+'LR'[i]+'FB'[j]+'TG'[t]]=xyz(u,y,z)
land.update(ball=xyz(781.5,30.1,632),flag=xyz(782,.6,769),orn=xyz(790,.4,1123),field=xyz(1352,0,440),garden=xyz(825,0,141),west=xyz(590,12.5,640),east=xyz(990,12.5,640),pl=xyz(654,0,1053),pr=xyz(915,0,1053))
# image picks M=front parapet base; each test set excluded from fitting
views=[('1_7.5',dict(MLFT=[232,289],MRFT=[1048,296],MLFG=[263,467],MRFG=[1018,474],flag=[640,630],ball=[641,188],WRRBT=[161,254],ENLBT=[1117,263]),dict(west=[122,317],east=[1155,327])),('2_33.1',dict(MLFT=[572,330],MRFT=[839,242],MLFG=[578,413],MRFG=[830,320],flag=[794,414],ball=[702,239],SLFT=[90,387],SRFT=[392,306],FLBT=[35,249],WNLBT=[145,480],WSLBT=[217,610],WSRBT=[493,491],ESLBT=[1009,268],ESRFT=[1127,245]),dict(WNLFT=[152,502],WNRFT=[414,420],WSLFT=[239,647],WSRFT=[527,518],WMLFT=[433,502],EMLFT=[948,285],ESLFT=[1048,281])),('3_31.5',dict(MLFT=[468,279],MRFT=[745,279],MLFG=[471,349],MRFG=[743,346],flag=[611,380],ball=[606,246],pl=[390,557],pr=[854,548],orn=[624,598],SLFT=[253,270],SRFT=[439,267],FLFT=[303,229],WSRBT=[326,336],ESRBT=[1039,326],WNLBT=[205,295]),dict(WNLFT=[202,307],WNRFT=[357,309],WSLFT=[144,347],WSRFT=[327,347],WMRFT=[403,335],EMLFT=[811,330],ESLFT=[890,340],ESRFT=[1054,338],ENLFT=[794,294]))]
def proj(q,world):
 R=cv2.Rodrigues(q[:3])[0];cam=np.array(world)@R.T+q[3:6];return cam[:,:2]/cam[:,2:3]*q[6]+[640,360]
results=[]
for name,train,hold in views:
 X=np.array([land[k] for k in train]);Y=np.array(list(train.values()),float)
 def loss(q):return np.r_[(proj(q,X)-Y).ravel(),(q[6]-950)/130]
 best=None
 for focal in (795.,1050.,1350.):
  K=np.array([[focal,0,640],[0,focal,360],[0,0,1.]])
  ok,rv,t=cv2.solvePnP(X,Y,K,None,flags=cv2.SOLVEPNP_SQPNP);r=least_squares(loss,np.r_[rv.ravel(),t.ravel(),focal],loss='soft_l1',f_scale=7,bounds=([-np.inf]*6+[650],[np.inf]*6+[1900]))
  if best is None or r.cost<best.cost:best=r
 q=best.x;rot=cv2.Rodrigues(q[:3])[0];print(name,'eye',(-rot.T@q[3:6]).round(1),'focal',q[-1]);check=[]
 for cat,pts in [('fit',train),('check',hold)]:
  uv=proj(q,[land[k] for k in pts]);e=uv-list(pts.values());print(cat,'median',np.median(np.linalg.norm(e,axis=1)),{k:v for k,v in zip(pts,e.round().astype(int).tolist())});check.extend([dict(id=k,role=cat,measured=pts[k],projected=list(np.round(j,2)),error=round(float(np.linalg.norm(j-pts[k])),2)) for k,j in zip(pts,uv)])
 results.append(dict(name=name,rot=rot.tolist(),t=q[3:6].tolist(),f=q[6],points=check))
(P/'R2/cameras.json').write_text(json.dumps(dict(bars=bounds,landmarks=land,views=results),indent=1))
