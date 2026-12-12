from pathlib import Path
from math import *
import numpy as np, cv2,json,sys
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation
P=Path(__file__).resolve().parent;O=P/'R2';data=json.loads((O/'cameras.json').read_text());lm=data['landmarks'];tms=json.loads((P/'pts.json').read_text());cv2.setNumThreads(2)
for k,o in json.loads((O/'layout.json').read_text())['blocks'].items():
 if k not in ['B8','B7','B6','B5','B4','B3','B2','B1']:continue
 l,r,b,f=o['rect'];h=o['height'];
 for a,x in zip('LR',[l,r]):
  for c,z in zip('FB',[f,b]):
   for u,y in zip('TG',[h,0]):lm[k+a+c+u]=[(x-781.5)*.3,y,(z-655)*.3]
for k,(u,h,v) in dict(PNW=(1240,0,264),PNE=(1466,0,264),PSW=(1240,0,615),PSE=(1466,0,615),RNW=(1194,0,141),RNE=(1515,0,141),RSW=(1194,0,758),RSE=(1515,0,758),SE=(1381,7.5,985),CNW=(1007,0,141),CSW=(1007,0,451),CSE=(1193,0,451),CR=(1512,0,859),CL=(1239,0,859),BL=(654,0,686),BR=(915,0,686),G1=(1487,2.75,1133),G2=(1487,2.75,1079),G3=(1487,0,1133),G4=(1487,0,1079),RL=(669,19.45,534),RR=(906,19.45,534),HL=(1008,8,490),HR=(1133,8,490),CP=(1446,9,1050),AP=(1468,13.4,1162),FL=(752,0,1060),FR=(830,0,1060),OT=(790,7,1123)).items():lm[k]=[(u-781.5)*.3,h,(v-655)*.3]
def proj(q,w):
 R=cv2.Rodrigues(q[:3])[0];x=w@R.T+q[3:6];return x[:,:2]/x[:,2:3]*q[6]+[400,225]
def pose(ref,pts):
 if isinstance(pts,int):
  v=data['views'][pts];return np.r_[cv2.Rodrigues(np.array(v['rot']))[0].ravel(),v['t'],v['f']*.625]
 X=np.array([lm[k] for k in pts]);Y=np.array(list(pts.values()),float);best=None
 def loss(q):return np.r_[(proj(q,X)-Y).ravel(),(q[6]-585)/12]
 for f in [485.,630.,800.]:
  ok,r,t=cv2.solvePnP(X,Y,np.array([[f,0,400],[0,f,225],[0,0,1]]),None,flags=cv2.SOLVEPNP_SQPNP)
  if not ok: continue
  res=least_squares(loss,np.r_[r.ravel(),t.ravel(),f],loss='soft_l1',f_scale=7,bounds=([-np.inf]*6+[390],[np.inf]*6+[1100]))
  if best is None or res.cost<best.cost:best=res
 q=best.x;return q
# Inclusive start, exclusive end, exact reference frame. Coordinates on the original 800x450 resampling.
shots=[(0,0,209,127,'西侧楼群横移',dict(B8LFT=[65,249],B8RFT=[324,248],B7LFT=[99,216],B7RFT=[327,216],B6RFT=[331,193],B5RFT=[333,170],WSLFT=[376,229],WSRFT=[518,229],WSRFG=[518,272],SLFT=[374,166],MLFT=[591,172],MLFG=[610,236],ball=[711,146],flag=[742,260])),
(0,209,370,225,'主楼拉远',0),
(0,370,556,480,'运动区横移',dict(ESLFT=[127,216],ESRFT=[267,215],ESLFG=[126,261],ESRFG=[266,260],EMLFT=[79,208],PNW=[331,157],PNE=[453,157],PSW=[315,206],PSE=[480,206],RNW=[303,143],RNE=[474,143],RSE=[539,239],CL=[316,254],CR=[551,253],SE=[461,287],CNW=[225,144],CSW=[189,183],ENLFT=[116,181])),
(0,556,715,581,'广场与南园',dict(MLFG=[287,34],MRFG=[535,32],flag=[412,57],orn=[417,248],OT=[416,217],WSRFG=[156,66],ESLFG=[668,70],pl=[218,184],pr=[594,184],FL=[366,219],FR=[470,219])),
(1,1524,1922,1735,'西侧楼群斜飞',dict(B8LFT=[173,184],B8RFT=[258,235],B8RBT=[336,225],B7RFT=[408,217],B7RBT=[458,208],B6RFT=[516,204],B6RBT=[560,196],B5RFT=[600,191],B4RFT=[666,183],WSLFT=[396,256],WSRFT=[594,340],WSRBT=[643,322],WNLFT=[539,223],WNRFT=[754,282],WNRBT=[784,269],SLFT=[662,214],WSLFG=[397,327])),
(1,1922,2256,1983,'主楼斜向拉远',1),
(2,0,314,112,'校名墙拉远',dict(G1=[139,274],G2=[617,276],G3=[140,351],G4=[615,349],ball=[777,160])),
(2,314,467,406,'林荫道',dict(ball=[759,103],MRFG=[770,191],ESRFT=[795,160],orn=[407,283])),
(2,467,611,552,'东侧外廊',dict(MRFT=[185,154],MRFG=[184,224],ESLFT=[289,198],ESRFT=[469,199],ESLFG=[290,257],ESRFG=[468,254],EMLFT=[222,194],ENLFT=[248,175],RNW=[434,171],RNE=[565,171],PSE=[653,213],PNW=[445,181],PNE=[551,179],RSE=[715,238],CL=[504,245])),
(2,611,767,719,'西楼与主楼',dict(B8LFT=[122,375],B8RFT=[408,304],B8RBT=[364,282],B7LFT=[86,323],B7RFT=[316,263],B5RFT=[230,239],WSLFT=[379,271],WSRFT=[484,252],WSRFG=[486,282],ball=[516,174],MLFT=[460,203],MRFT=[569,188],flag=[572,245],SLFT=[268,225],SRFT=[373,209])),
(2,767,915,870,'庭院与西翼',dict(WSLFT=[112,232],WSRFT=[284,342],WSRBT=[357,310],WSLBT=[168,214],WSLFG=[118,309],WNLFT=[324,185],WNRFT=[513,239],WNRBT=[549,223],WMLFT=[324,271],WMRFT=[528,369],WMRBT=[566,328],B7RFT=[151,176],B7RBT=[225,165],B6RFT=[298,155],SLFT=[466,153],SRFT=[758,195])),
(2,915,1069,1015,'西侧屋面俯视',dict(B4LFT=[81,44],B4RFT=[397,45],B5LFT=[14,150],B5RFT=[403,150],B5LBT=[46,95],B5RBT=[401,95],B6RFT=[400,301],B6RBT=[400,216],B7RBT=[408,423],SLFT=[469,138],SRFT=[791,138],SLBT=[470,99],WNLFT=[499,352],WNLBT=[491,300],WRLBT=[694,234],SLFG=[467,186])),
(2,1069,1907,1885,'主楼至全校长拉远',2)]
if __name__=='__main__':
 for i,(v,a,b,ref,label,pts) in enumerate(shots):
  if i in [6,7]:continue
  q=pose(ref,pts);R=cv2.Rodrigues(q[:3])[0];print(i,ref,label,(-R.T@q[3:6]).round(1),round(q[-1]));
  if type(pts)==dict:
   err=proj(q,np.array([lm[k] for k in pts]))-list(pts.values());print('err',np.round(np.median(np.linalg.norm(err,axis=1)),1),{k:v for k,v in zip(pts,err.round().astype(int).tolist()) if np.linalg.norm(v)>17})
