from pathlib import Path
import sys,json,numpy as np,cv2
P=Path(__file__).resolve().parent
exec((P/'motion.py').read_text().split('def getdepth')[0]);tracks=[json.load(open(f'move{i}.json')) for i in range(3)]
# Manual marks in 800x450 frames. Keep base of flag, two front wing corners and roof corners out of the adjustment.
key={1069:[(400,313),(162,386),(628,371)],1164:[(394,312),(190,375),(599,364)],1250:[(389,287),(210,341),(566,333)],1385:[(386,241),(237,284),(534,278)],1510:[(384,211),(255,244),(511,240)],1640:[(382,187),(272,214),(494,211)],1770:[(380,169),(282,193),(478,191)],1906:[(377,151),(292,174),(466,173)]}
other={1069:dict(RL=(245,293),RR=(529,286),HL=(613,280),HR=(733,277)),1164:dict(RL=(256,304),RR=(518,300)),1250:dict(MLFG=(218,418),MRFG=(559,410)),1385:dict(MLFG=(245,350),MRFG=(530,346),flag=(392,405)),1510:dict(MLFG=(260,302),MRFG=(507,300),flag=(389,348)),1640:dict(MLFG=(275,266),MRFG=(489,264),flag=(385,295)),1770:dict(MLFG=(285,238),MRFG=(473,236),flag=(384,262)),1906:dict(MLFG=(294,217),MRFG=(462,214),flag=(380,236),orn=(389,363))}
for part in tracks:
 for s in part:
  k=s['shot'];a=s['start'];b=s['end'];qs=np.array(s['pose']);ts=np.arange(a,b);rot=Rotation.from_rotvec(qs[:,:3]);eye=-rot.inv().apply(qs[:,3:6]);
  if k==12:
   # Solve small, regularized camera corrections at photogrammetric anchors, interpolate SO(3) corrections.
   changes=[];test=[]
   for idx,target in key.items():
    obj=np.array([lm[x] for x in ['ball','MLFT','MRFT']]);q=qs[idx-a];X=eye[idx-a];R=rot[idx-a].as_matrix();Y=np.array(target)
    def corr(d):
     R1=cv2.Rodrigues(d[:3])[0]@R;return np.r_[cv2.Rodrigues(R1)[0].ravel(),-R1@(X+d[3:]),q[6]]
    def residual(d):return np.r_[(proj(corr(d),obj)-Y).flatten(),d*[70,70,110,.48,.48,.48]]
    d=least_squares(residual,np.zeros(6)).x;changes.append(d)
    for name,pt in other[idx].items():
     actual=proj(corr(d),np.array([lm[name]]))[0];test.append([idx,name,pt,actual.round(2).tolist(),round(np.linalg.norm(actual-pt)*1.6,2)])
   move=PchipInterpolator(list(key),changes)(ts);rot=Rotation.from_rotvec(move[:,:3])*rot;eye+=move[:,3:];print('held-out manual marks',len(test),'median/max',np.median([t[-1] for t in test]),max(t[-1] for t in test),test);(O/'拉远镜头检查点.json').write_text(json.dumps(test,ensure_ascii=False))
  if k==19:rot=Rotation.from_rotvec(np.tile([.047,0,0],(len(ts),1)))*rot
  if k==6:
   # size changes manually observed: front lettering wall width 605/468/315 px.
   target=PchipInterpolator([0,112,313],[226.7,231.4,241.4])(ts);eye[:,0]+=PchipInterpolator([0,112,313],np.array([226.7,231.4,241.4])-eye[[0,112,313],0])(ts)
  if k==14:
   eye[:,0]+=PchipInterpolator([252,382,594],[19,10,6])(ts);eye[:,1]-=1.35
  if k==18:
   eye[:,1]+=np.interp(ts,[1322,1410,1517],[-2,0,11]);rot=Rotation.from_rotvec(np.c_[np.interp(ts,[1322,1410,1517],[.004,.025,.065]),np.zeros((len(ts),2))])*rot
  if k==13:eye[:,1]+=np.interp(ts,[0,156,221],[-3.5,1.3,4.4]);
  if k in [16,17,20]:eye[:,2]+=3.5
  if k==3:rot=Rotation.from_rotvec(np.tile([.014,0,0],(len(ts),1)))*rot
  qs[:,:3]=rot.as_rotvec();qs[:,3:6]=-rot.apply(eye);s['pose']=np.round(qs,8).tolist()
Path('tracks.json').write_text(json.dumps(tracks,ensure_ascii=False,separators=(',',':')))
