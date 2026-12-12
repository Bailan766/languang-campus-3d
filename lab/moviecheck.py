from pathlib import Path
import cv2,json,numpy as np,subprocess,hashlib
P=Path(__file__).resolve().parent;O=P/'R2';ts=json.load(open(P/'pts.json'));tracks=json.load(open(P/'tracks.json'));cv2.setNumThreads(1);info=[]
for k,file in enumerate(sorted(O.glob('V*.mp4'))):
 st=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_entries','frame=best_effort_timestamp_time','-select_streams','v:0','-of','json',str(file)]));times=np.array([float(r['best_effort_timestamp_time']) for r in st['frames']]);orig=np.array(ts[k][:tracks[k][-1]['end']]);assert np.all(np.diff(times)>0);diff=np.abs(orig-times[np.round(orig*[30,60,60][k]).astype(int)]);print(k,len(times),times[-1],diff.max());cap=cv2.VideoCapture(str(file));marks=[[225,480,632],[382,1740,1983,2470],[1069,1385,1640,1885]][k];snap=[]
 for t in marks:
  cap.set(1,t);ok,b=cap.read();assert ok;snap.append(cv2.resize(b,(864,268),interpolation=3))
 cv2.imwrite('film%d.jpg'%k,np.vstack(snap));cap.release();info.append(dict(file=file.name,frames=len(times),sourceFrames=len(orig),lastPTS=times[-1],maximum_time_difference_sec=diff.max(),tracked=sum(len(s['pose']) for s in tracks[k]),gaps=len(orig)-sum(len(s['pose']) for s in tracks[k])))
(O/'timecheck.json').write_text(json.dumps(info,ensure_ascii=False,indent=2))
