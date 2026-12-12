import cv2,subprocess,numpy as np,json
from pathlib import Path
F=sorted(Path('input').glob('*.mp4'));T=[];cv2.setNumThreads(2)
for k,f in enumerate(F):
 ts=np.array([float(v['best_effort_timestamp_time']) for v in json.loads(subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_entries','frame=best_effort_timestamp_time','-of','json',str(f)]))['frames']]);T.append(ts.tolist());print(k+1,ts[-1],[(i,ts[i]) for i in [[0,209,370,556,715],[1089,1520,1922,2345,2368,2919],[314,467,611,767,915,1069,1907]][k]],len(ts),np.percentile(np.diff(ts),[0,50,95,100]));
 cap=cv2.VideoCapture(str(f));
 for i in [[127,228,480,581,680],[1690,1986,2460],[112,393,533,694,838,977,1120,1390,1810]][k]:
  cap.set(1,i);ok,frame=cap.read();cv2.imwrite('f%d.jpg'%(i+10000*k),cv2.resize(frame,(800,450),interpolation=3));
 cap.release()
Path('pts.json').write_text(json.dumps(T))
