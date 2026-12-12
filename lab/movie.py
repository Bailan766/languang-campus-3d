from pathlib import Path
import subprocess, json,sys,cv2,numpy as np,os,ctypes
from PIL import Image,ImageDraw,ImageFont
P=Path(__file__).resolve().parent
exec((P/'check.py').read_text().split("if __name__=='__main__'")[0]);out=Path(os.getenv('RENDER_DIR',P/'R2'));out.mkdir(exist_ok=True,parents=True);font=lambda n:ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',n,index=2)
heads={}
def heading(k,s):
 name='转场或淡入 · 无单一机位' if not s else s['label']+('  /  估计机位' if s['gateEstimate'] else '')
 if name not in heads:
  im=Image.new('RGB',(1920,56),'#133446');d=ImageDraw.Draw(im);d.text((22,8),'原始航拍   V'+str(k+1),fill='white',font=font(24));d.text((985,8),'全校模型    '+name,fill='#dbf1eb',font=font(24));d.text((1888,14),'地图参考 © OpenStreetMap contributors',fill='#bdd9df',anchor='ra',font=font(16));heads[name]=cv2.cvtColor(np.array(im),cv2.COLOR_RGB2BGR)
 return heads[name]
def process(k):
 track=allshots[k];fps=[30,60,60][k];N=track[-1]['end'];cap=cv2.VideoCapture(str(files[k]));p=out/('V%d_原片与模型同步.mp4'%(k+1));cmd=['ffmpeg','-loglevel','error','-y','-f','rawvideo','-pix_fmt','bgr24','-s','1920x596','-r',str(fps),'-i','-','-an','-c:v','libx264','-threads','3','-preset','veryfast','-crf','18','-pix_fmt','yuv420p','-movflags','+faststart',str(p)];proc=subprocess.Popen(cmd,stdin=subprocess.PIPE);m={i:s for s in track for i in range(s['start'],s['end'])};buf=np.zeros((596,1920,3),np.uint8);buf[56:,960:]=[62,56,45];count=0;z=0
 for i in range(N):
  ok,im=cap.read();assert ok;ts=tms[k][i];s=m.get(i);buf[:56]=heading(k,s);cv2.putText(buf,'   %06.3f s    /    #%04d'%(ts,i),(595,37),cv2.FONT_HERSHEY_SIMPLEX,.77,(244,241,217),1,cv2.LINE_AA);buf[56:,:960]=cv2.resize(im,(960,540),interpolation=cv2.INTER_AREA)
  if s:
   fr=draw(s['pose'][i-s['start']],1280,720);buf[56:,960:]=cv2.resize(fr,(960,540),interpolation=cv2.INTER_AREA)
  else:
   buf[56:,960:]=[62,56,45];cv2.putText(buf,'-',(1430,325),0,1.7,(207,211,208),2)
  n=round(tms[k][i+1]*fps) if i+1<len(tms[k]) else round(ts*fps)+1
  while count<n:proc.stdin.write(memoryview(buf).cast('B'));count+=1
  if i%400==0:print(k,i,flush=True)
 proc.stdin.close();assert proc.wait()==0;cap.release();print(p.name,count,p.stat().st_size,flush=True)
for k in map(int,sys.argv[1:]):process(k)
