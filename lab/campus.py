"""Languang campus R2. Python 3.10+, numpy, OpenCV and Pillow. Coordinates are on the 1610 x 1260 rectified image. +Y up +Z toward plaza. All heights are estimates."""
from pathlib import Path
import numpy as np, math, random, json, struct, collections, sys, cv2
from PIL import Image,ImageDraw,ImageFont
from math import pi, sin, cos
P=Path(__file__).resolve().parent; O=P/'R2';O.mkdir(exist_ok=True);rng=random.Random(124)
D=collections.defaultdict(lambda:collections.defaultdict(list));registry={};blocks={};trees=[];g='';scale=.30
C=dict(terrace='d1c8b8',brick='ba7258',warm='d48969',rust='be614b',peach='dfa786',wine='a8463b',pink='e48085',rose='bf5f67',glass='345375',blue='26517c',aqua='5298bc',dark='304250',slate='606c75',roof='a39d92',rim='e5d8bf',white='fbf6e8',cream='f0e9d5',gold='c79854',vermilion='b4332c',sun='ffe0a3',ash='878c88',green='799366',lawn='a4b784',shade='557550',pave='c3c0b7',road='888f8c',soil='b3b3a3',line='eee6cd',mark='d9b765',track='bf634d',court='dc9062',surf='629eaa',pitch='4c8965',stripe='538f6a',bark='735947',leaf1='497957',leaf2='63884f',leaf3='72945b',leaf4='416d54',leaf5='9ca95b',leaf6='755757',fern='567c4c',slab='819184',azure='7ab1d3',jade='237477',night='253942')
def group(key,name,msg):
 global g;g=key;registry[g]=dict(name=name,note=msg)
def p(x,h,z):return np.array([(x-781.5)*scale,h,(z-655)*scale])
def mesh(m,v,f):
 a=np.asarray(v);D[g][m].append(a[np.asarray(f)].reshape(-1,3,3))
def face(m,*v):mesh(m,v,[(0,i,i+1) for i in range(1,len(v)-1)])
F=[[0,2,1],[0,3,2],[4,5,6],[4,6,7],[0,1,5],[0,5,4],[3,7,6],[3,6,2],[0,4,7],[0,7,3],[1,2,6],[1,6,5]]
def B(m,l,r,b,f,y,h):
 assert r>l and f>b and h>y,(g,l,r,b,f,y,h)
 mesh(m,[p(x,q,z) for z in (b,f) for x,q in ((l,y),(r,y),(r,h),(l,h))],F)
def bar(m,a,b,r,n=6):
 a,b=np.array(a),np.array(b);u=b-a;u=u/np.linalg.norm(u);v=np.cross(u,[0,1,0] if abs(u[1])<.9 else [1,0,0]);v/=np.linalg.norm(v);w=np.cross(u,v);pts=[x+r*(v*cos(i*2*pi/n)+w*sin(i*2*pi/n)) for x in (a,b) for i in range(n)];tri=[]
 for i in range(n):
  j=(i+1)%n;tri.extend([(i,j,n+j),(i,n+j,n+i)])
 for i in range(1,n-1):tri.extend([(0,i+1,i),(n,n+i,n+i+1)])
 mesh(m,pts,tri)
def pole(m,x,z,y,h,r=.13,n=8):bar(m,p(x,y,z),p(x,h,z),r,n)
def ball(m,x,y,z,rx,ry,rz,n=10,k=6):
 center=p(x,y,z);v=[center+[0,ry,0]];f=[]
 for j in range(1,k):
  for i in range(n):
   a=2*pi*(i+j*.5)/n;t=pi*j/k;v.append(center+[rx*sin(t)*cos(a),ry*cos(t),rz*sin(t)*sin(a)])
 v.append(center-[0,ry,0]);last=len(v)-1
 for i in range(n):
  a=i+1;b=(i+1)%n+1;f.extend([(0,b,a),(last,a+n*(k-2),b+n*(k-2))]);
  for j in range(k-2):
   s=a+j*n;t=b+j*n;f.extend([(s,t,s+n),(t,t+n,s+n)])
 mesh(m,v,f)
def strip(m,x,z,X,Z,width,y):
 k=width/2/math.hypot(X-x,Z-z);dx=(Z-z)*k;dz=(x-X)*k;face(m,p(x-dx,y,z-dz),p(x+dx,y,z+dz),p(X+dx,y,Z+dz),p(X-dx,y,Z-dz))
def route(m,pts,w,h):
 for a,b in zip(pts,pts[1:]):strip(m,*a,*b,w,h)
def pad(m,l,r,b,f,h=.08):B(m,l,r,b,f,h-.055,h)
def outline(m,l,r,b,f,w,h):route(m,[(l,b),(r,b),(r,f),(l,f),(l,b)],w,h)
def ring(m,x,z,r,w,h,n=48,straight=0):
 pts=[]
 for s in (1,-1):
  for i in range(n//2+1):
   t=i*pi/(n//2)+(0 if s==1 else pi);pts.append((x+r*cos(t),z+s*straight+r*sin(t)))
 for a,b in zip(pts,pts[1:]+pts[:1]):
  if math.dist(a,b)>.01:strip(m,*a,*b,w,h)
def tag(key,l,r,b,f,h,desc):blocks[key]=dict(group=g,rect=[l,r,b,f],height=h,description=desc)
def cap(l,r,b,f,h,col='roof'):
 B(col,l-.45,r+.45,b-.45,f+.45,h,h+.18)
 for z in (b,f):B('rim',l,r,z-.35,z+.35,h+.16,h+.49)
 for x in (l,r):B('rim',x-.36,x+.36,b,f,h+.16,h+.49)
def bays(l,r,z,h,n,k,m='glass',side=1):
 pitch=(r-l)/n
 for i in range(k):
  y=(i+.54)*h/k;w=pitch*.36
  for j in range(n):
   x=l+pitch*(j+.5);q=z+side*.22
   B(m,x-w,x+w,q-.13,q+.13,y-.78,y+.78)
   B('rim',x-w-.3,x+w+.3,q-.22,q+.22,y-.84,y-.74)
def block(key,l,r,b,f,h,k,m='brick',n=10,sloped=False):
 tag(key,l,r,b,f,h,'坡顶' if sloped else '平顶');B(m,l,r,b,f,0,h);bays(l+3,r-3,f,h,n,k);bays(l+3,r-3,b,h,n,k,'dark',-1)
 for x in [l-.25,r+.25]:
  for i in range(k):B('dark',x-.21,x+.21,(b+f)/2-2.1,(b+f)/2+2.1,i*h/k+1.2,i*h/k+2.7)
 if not sloped:cap(l,r,b,f,h,'slate');return
 mid=(b+f)/2;a=p(l-1,h,b-1);c=p(r+1,h,b-1);d=p(r+1,h,f+1);e=p(l-1,h,f+1);u=p(l+16,h+2.9,mid);v=p(r-16,h+2.9,mid);face('pink',a,u,v,c);face('pink',e,d,v,u);face('rose',a,e,u);face('rose',c,v,d);bar('rose',u,v,.12)
def school(key,l,r,b,f,k=4,h=15.4,m='brick',n=7):
 tag(key,l,r,b,f,h,'开放外廊');w=(r-l)/n;fh=h/k;z=f-7.4
 B(m,l,r,b,z,0,h);bays(l+1,r-1,b,h,n*2,k,'dark',-1)
 for i in range(k):
  y=i*fh;B('dark',l+1,r-1,z,z+.25,y+.4,y+fh-.55);B(m,l,r,z,f,y,y+.22);B(m,l,r,f-1.2,f,y+fh-.32,y+fh)
  if i:B(m,l,r,f-.78,f,y+.18,y+1.06);B('cream',l,r,f-.6,f+.18,y+1.08,y+1.15)
 for x in np.linspace(l+1,r-1,n+1):B(m,x-.85,x+.85,z,f+.15,0,h)
 for x in [l+.55,r-.55]:B(m,x-.55,x+.55,b,f,0,h)
 for x in [l-.2,r+.2]:
  for i in range(k):B('glass',x-.18,x+.18,b+6,b+12,i*fh+1.35,i*fh+2.84)
 cap(l,r,b,f,h);B('aqua',l+1.5,r-1.5,f,f+2.3,3.02,3.22)
# Facade alignment and three sides of rear court
S=json.loads((O/'cameras.json').read_text());bounds=S['bars']
group('A','主楼与内院','六层窗带、突出玻璃门厅、顶部球体和露空框架来自正面航拍。后排连续屋顶及两端回折按俯视图重画，内院中部连接为估计。')
for key,l,r in [('A1',638,736),('A2',827,925)]:
 tag(key,l,r,609,655,22.2,'主楼两侧');B('peach',l,r,609,655,0,22.2);cap(l,r,609,655,22.2,'terrace');west=l==638
 bays(l+(10 if west else 2),r-(2 if west else 10),655,22.2,8,6);bays(l+3,r-3,609,22.2,8,6,'glass',-1)
 x=l+5 if west else r-5;B('blue',x-2.8,x+2.8,655,655.5,3.8,21.6)
 for x in np.linspace(l+2,r-2,5):
  for z in [611,653]: B('warm',x-.7,x+.7,z-.7,z+.7,22.2,25.25)
  B('warm',x-.8,x+.8,611,653,24.9,25.25)
 for z in [611,653]: B('brick',l,r,z-1,z+1,24.85,25.3)
 for i in range(1,6):B('warm',l,r,655,655.25,3.7*i-.08,3.7*i+.08)
tag('A3',736,827,606,663,25,'主楼中段');B('peach',736,827,606,660,0,25);cap(736,827,606,663,25,'terrace');B('blue',748,815,660,663,4.7,24.1)
for x in (742.2,820.8):B('glass',x-2.7,x+2.7,660,663.3,1,24)
for x in (746.5,816.5):B('warm',x-1.35,x+1.35,660,664,0,25)
B('dark',749,814,660,662,0,4.7);B('slate',747,816,661,667,4.4,4.66)
for j in range(6):B('ash',743-j,820+j,661,676+(5-j)*1.5,0,.18*(j+1))
pole('brick',781.5,632,25.15,27.35,3.75,24);ball('gold',781.5,30.1,632,3.35,3.35,3.35,22,12);pole('ash',781.5,632,33.4,37,.1)
block('A4',669,906,534,566,19.45,5,'brick',18)
for i,(l,r) in enumerate([(669,704),(778,791),(872,906)]):
 tag('A'+str(5+i),l,r,566,609,19.45,'回折');B('brick',l,r,566,609,0,19.45);cap(l,r,566,609,19.45,'slate')
for side,keys in [('W',['WN','WR','WM','WS']),('E',['EN','ER','EM','ES'])]:
 group(side,('西翼' if side=='W' else '东翼')+'教学区','按卫星屋面分成前后错开的四段，保留庭院开口。楼层、廊深和楼端边界仍有估算。')
 for key in keys:
  l,r,b,f,h=bounds[key];school(key,l,r,b,f,n=7 if r-l>120 else 5)
group('L','转角连廊','每侧一条横廊接一条纵廊。两道架空楼板之上加遮棚，地面留通道。精确廊高、内部楼梯和门洞待核实。')
links=[]
def link(key,l,r,b,f,along,opens):
 tag(key,l,r,b,f,12.5,'连廊');links.append([key,l,r,b,f]);
 for y in [3.85,7.70,11.55]:
  B('peach',l,r,b,f,y-.28,y)
  for s in [0,1]:
   if along:
    x=(l+.4,r-.4)[s];B('warm',x-.4,x+.4,b,f,y,y+.89)
   else:
    z=(b+.4,f-.4)[s];B('warm',l,r,z-.4,z+.4,y,y+.89)
 for t in np.linspace(.025,.975,1+math.ceil(max(r-l,f-b)/16)):
  for s in [0,1]:
   x,z=((l+1,r-1)[s],b+t*(f-b)) if along else (l+t*(r-l),(b+1,f-1)[s]);B('warm',x-.65,x+.65,z-.65,z+.65,0,12.5)
 B('white',l,r,b,f,12.45,12.64)
link('LW1',597,638,634,646,False,0);link('LW2',585,597,624,715,True,0);link('LE1',925,979,634,646,False,0);link('LE2',979,991,634,725,True,0)
# West perimeter and north ancillary buildings
for i,(l,r,b,f,h,k,hip) in enumerate([(121,318,61,117,6.8,2,0),(117,350,165,231,10.5,3,0),(111,345,244,297,20.1,6,0),(111,343,355,407,20.1,6,1),(110,341,466,517,20.1,6,1),(108,340,576,627,20.1,6,0),(105,339,683,736,20.1,6,1),(103,336,794,846,20.1,6,1)],1):
 key='B'+str(i); group(key,('西北浅顶辅楼' if i<3 else '西侧粉红坡顶楼' if hip else '西侧灰顶楼')+' '+str(i),'按旋正卫星图自北向南编号。'+('高度和用途待核。' if i<3 else '根据斜航拍估计为六层，未指认楼名或用途。'))
 block(key,l,r,b,f,h,k,'brick' if i>2 else 'terrace',19 if i>2 else 14,hip)
 if i==1:pad('azure',l,r,b,f,h+.28)
 if i>2:
  pole('ash',r-1,f-1,0,h+.2,.1);B('rim',r,r+.4,b+3,b+8,h-4,h-2.4)
# dining hall has asymmetric projecting west bay
group('F','食府','面向前场的三层开敞外廊分成四个大开间，西侧体块向前伸出。后侧屋面设备未核定。')
school('F',453,559,188,318,3,13.1,'warm',4);block('FW',403,453,210,346,13.1,3,'warm',4);block('FE',559,594,188,334,13.1,3,'warm',3);B('warm',428,453,188,210,0,13.1);B('roof',428,453,188,210,13.1,13.31)
for x in (454,505,558):B('brick',x-1,x+1,315,318,13.1,15.5)
B('brick',453,559,315,318,15.4,15.7)
for j in range(5):pad('ash',456-j*2,555+j*2,319,339-j*3,.22+j*.17)
group('R','红色长廊楼','三层长廊、两端红色墙体和屋顶独立标识带。未从屋顶图形推断楼栋用途。');school('S',379,595,452,493,3,12.2,'wine',12);B('slate',382,592,490,492,12.4,14.24)
for x in np.linspace(393,582,10):ball('rim',x,13.34,492.55,.56,.55,.15,6,4)
group('H','双跨弧顶建筑','航拍可见并排的两片浅蓝色屋顶。两跨宽度按卫星图分别估计，功能与内部层数待核。')
for i,(l,r) in enumerate([(1008,1077),(1082,1133)]):
 tag('H'+str(i+1),l,r,490,587,11.3,'弧顶');B('brick',l,r,490,587,0,8);bays(l+1,r-1,587,8,5,2)
 for j in range(16):
  def pt(j,z):return p(l+(r-l)*j/16,8.02+3.28*sin(pi*j/16),z)
  face('azure',pt(j,490),pt(j,587),pt(j+1,587),pt(j+1,490))
  for z in [490,587]:face('peach',pt(j,z),pt(j+1,z),p((l+r)/2,8,z))
  for z in (490,522,555,587):bar('cream',pt(j,z),pt(j+1,z),.085,5)
# calibrated ground and access
group('G','校园地面与道路','地块参照开放地图校界，内部路网依卫星图与航拍估计。南缘与路口受遮挡，局部走向仅作示意。')
reg=json.loads((O/'registration.json').read_text());corners=reg['map_to_image'][:12];center=p(820,-.14,500)
for i,(a,b) in enumerate(zip(corners,corners[1:]+corners[:1])):
 face('lawn',center,p(a[0],-.14,a[1]),p(b[0],-.14,b[1]))
 if i!=10:bar('slab',p(a[0],0,a[1]),p(b[0],0,b[1]),.38)
for l,r,b,f in [(73,362,55,884),(375,608,162,441),(365,599,449,614),(378,602,621,878),(978,1194,593,893),(631,934,522,687),(967,1160,464,595),(654,924,371,425),(1435,1547,1040,1172)]:pad('pave',l,r,b,f,.005)
for a,b in [(119,158),(303,352),(409,466),(523,576),(629,683),(741,794)]:pad('green',110,324,a+6,b-6,.026)
roads=[[(65,1106),(72,139),(356,140)],[(358,78),(358,1106)],[(95,878),(620,878),(620,1106)],[(617,87),(617,1106)],[(946,87),(946,1107)],[(357,443),(1171,443)],[(358,145),(619,145)],[(357,688),(619,688)],[(604,509),(947,509)],[(1175,441),(1175,707),(1210,746),(1210,1105)],[(947,703),(1175,703)],[(944,880),(1210,880)],[(1220,884),(1515,884)],[(1515,889),(1530,157)],[(1210,916),(1440,916),(1440,1107)],[(634,118),(940,118)],[(944,484),(1172,484)]]
for j,path in enumerate(roads):route('soil' if j<2 else 'pave',path,19 if j!=13 else 14,.059+j*.0008)
for z in [323,548,655,766]:route('terrace',[(80,z),(359,z)],13,.085)
for a,b in [(354,618),(948,1213)]:route('ash',[(a,895),(b,895)],4,.084)
route('road',[(60,1106),(1250,1106),(1476,1106),(1551,1106)],35,.12);route('mark',[(68,1106),(750,1106)],.92,.14);route('mark',[(833,1106),(1460,1106)],.92,.14)
for z in (1083,1129):strip('pave',72,z,1450,z,10,.093)
# plaza markers
group('P','主楼广场','广场长边与道路的交点、旗台和南端雕塑按影像定位。地砖仅用分格线提示。');pad('terrace',654,915,659,1053,.10);pad('terrace',752,830,1052,1095,.11)
for z in range(678,1052,24):strip('soil',654,z,915,z,.40,.115)
for x in range(665,912,24):strip('soil',x,658,x,1053,.40,.117)
B('dark',774,790,761,777,.1,.72);pole('rim',782,769,.7,15.2,.115);face('vermilion',p(782,15,769),p(795,14.6,768),p(795,12.15,768),p(782,12.55,769));pole('dark',790,1123,.1,.79,4.2,24);pole('ash',790,1123,.79,6.4,.62);ball('gold',790,7,1123,1.62,1.6,1.62,12,8)
# sports grounds
group('T','田径场与足球场','红色跑道和草地按卫星图定位，足球场用开放地图边长辅助估计。场线为示意，未核定跑道规格。')
pad('track',1194,1515,141,758,.06);pad('pitch',1240,1466,264,615,.083)
for z in range(265,600,44):pad('stripe',1241,1465,z,z+22,.092)
for j in range(9):ring('line',1353,440,118+j*4.3,.46,.126,80,139)
outline('white',1249,1457,294,586,.72,.117);ring('white',1353,440,29,.77,.121);strip('white',1249,440,1457,440,.72,.12)
for z,s in [(294,1),(586,-1)]:
 for w,d in [(61,49),(29,17)]:route('white',[(1353-w,z),(1353-w,z+s*d),(1353+w,z+s*d),(1353+w,z)],.74,.12)
 for x in [1341,1365]:pole('white',x,z,.1,2.6,.115)
 bar('white',p(1341,2.6,z),p(1365,2.6,z),.12)
for x in (1168,1528):
 for z in [214,446,716]:pole('rim',x,z,0,14,.16);B('white',x-5,x+5,z-.55,z+.55,13.1,14.2)
for key,l,r,b,f,xs,zs in [('C1',1007,1193,141,451,[1058,1109,1160],[193,291,388]),('C2',1239,1512,760,859,[1306,1361,1427,1480],[810])]:
 group(key,'北侧九块球场' if key=='C1' else '南侧四块球场','按影像可辨色块和场线布置。细部线型、篮架位置为示意。');pad('surf',l,r,b,f,.069)
 for x in xs:
  for z in zs:
   d=44 if key=='C1' else 40;pad('court',x-23,x+23,z-d,z+d,.088);outline('line',x-22,x+22,z-d+1,z+d-1,.6,.108);strip('line',x-22,z,x+22,z,.62,.11);ring('line',x,z,6,.62,.119,18)
   for s in [-1,1]:
    Z=z+d*s;pole('jade',x,Z,0,3.72,.11);B('white',x-3,x+3,Z-2*s-.2,Z-2*s+.2,3,4.14);outline('line',x-7,x+7,min(Z-s,Z-16*s),max(Z-s,Z-16*s),.6,.111)
 for x,z,X,Z in [(l,b,r,b),(r,b,r,f),(l,f,r,f),(l,b,l,f)]:
  for j in np.linspace(.01,.99,13):pole('jade',x+j*(X-x),z+j*(Z-z),.05,2.88,.065)
  bar('jade',p(x,2.88,z),p(X,2.88,Z),.06)
# Gate and exterior canopy shapes. Simplified stepped plinth, masonry, open drive.
group('K','东南校门','依据第二段视频的双侧门房、白色张拉篷和第三段视频的校名墙定位。入口净宽、校门外沿为估计。')
for j,z in enumerate((1050,1162)):
 tag('K'+str(j+1),1454,1482,z-14,z+14,4.2,'门房');B('brick',1454,1482,z-14,z+14,0,4.2);cap(1453,1483,z-15,z+15,4.2,'warm');B('glass',1482,1482.5,z-10,z+10,1.1,3.3)
 for x in [1446,1489]:
  for zz in [z-19,z+19]:pole('rim',x,zz,0,9.8,.21)
 for zz in [z-30,z,z+30]:bar('cream',p(1442,9.5,zz),p(1494,9.5,zz),.15)
 for zz in [z-15,z+15]:
  for a,b in zip([(1442,zz-15),(1494,zz-15),(1494,zz+15),(1442,zz+15)],[(1494,zz-15),(1494,zz+15),(1442,zz+15),(1442,zz-15)]):
   for i in range(8):
    def point(t):return p(a[0]+(b[0]-a[0])*t,9.5-.83*sin(t*pi),a[1]+(b[1]-a[1])*t)
    face('white',point(i/8),point((i+1)/8),p(1468,13.4,zz))
  pole('rim',1468,zz,12.7,14.3,.1)
 pole('cream',1454,z,0,17,.21);bar('rim',p(1454,17,z),p(1494,9.5,z+30),.09);bar('rim',p(1454,17,z),p(1494,9.5,z-30),.09)
B('night',1482,1487,1079,1133,0,2.75);ball('green',1499,.34,1106,3.3,.84,9.1,16,6)
# School title glyphs are planar outlines cut from a CJK font, no bitmap backgrounds.
fontpath='/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc'
def glyph(text,x,y,z,w,h,front=True,m='rust'):
 for j,ch in enumerate(text):
  im=Image.new('L',(52,56));draw=ImageDraw.Draw(im);font=ImageFont.truetype(fontpath,46,index=2);draw.text((26,27),ch,anchor='mm',font=font,fill=255);im=im.resize((30,32));A=(np.array(im)>112);a=(j-(len(text)-1)*.5)*w
  for i,line in enumerate(A):
   ends=np.where(np.diff(np.r_[0,line,0]))[0];yt=y+(16-i)*h/32;yb=yt-h/32
   for left,right in ends.reshape(-1,2):
    l=a+(left-15)*w/30;r=a+(right-15)*w/30
    if front:face(m,p(x+l,yb,z),p(x+r,yb,z),p(x+r,yt,z),p(x+l,yt,z))
    else:face(m,p(x,yb,z-l),p(x,yb,z-r),p(x,yt,z-r),p(x,yt,z-l))
glyph('蓝光中学',1487.1,1.48,1106,11,2.05,False,'gold');g='A'
for x in np.linspace(748,815,15):B('glass',x-.12,x+.12,663,663.16,4.7,24.1)
for y in np.linspace(5,24,15):B('glass',748,815,663.1,663.21,y,y+.046)
for x in np.linspace(750,813,12):B('rim',x-.16,x+.16,662,662.4,1,4.4)
for ch,x in zip('蓝光中学',[655,709,853,907]):glyph(ch,x,26.1,653.9,14,3.66,True,'wine')
g='F';glyph('师生食府',506,14.56,318.4,10,1.68,True,'wine')
group('J','后园与活动场','卫星图可见后园中轴、两侧绿篱及南侧铺地。运动区旁的乒乓球台与铺地参考实拍，数量和树位示意。')
for x in [657,917]:strip('terrace',x,150,x,369,9,.09)
for z in [151,366]:strip('terrace',653,z,923,z,9,.09)
for s in [-1,1]:
 for rad in [58,93]:
  path=[(789+s*(rad*(.7+.32*sin(2*pi*t))),152+210*t) for t in np.linspace(0,1,24)];route('green',path,15,.06);route('fern',path,6,.11)
 for z in [235,325]:ball('leaf5',789+s*67,.38,z,3.4,.59,1.5)
strip('pave',789,134,789,370,11,.115);pad('terrace',749,830,129,164,.14);B('ash',751,828,131,136,.15,3.72)
for x in list(range(407,575,27))+list(range(995,1180,25)):
 z=848 if x>900 else 843;B('slate',x-1.4,x+1.4,z-3,z+3,0,.78);B('aqua',x-2.7,x+2.7,z-4.5,z+4.5,.78,.9);B('white',x-2.7,x+2.7,z-.1,z+.1,.9,1.08)
for x in np.arange(1252,1489,34):pole('rim',x,925,.1,5,.43);pole('white',x,925,4.8,5.18,.84)
pad('pave',1250,1473,908,1026,.04)
for j,m in enumerate(['sun','vermilion','aqua','gold']):
 pts=[p(1381+32*cos(i*pi/2+.35),3.1+1.2*(i%2),985+32*sin(i*pi/2+.35)) for i in range(5)];face(m,pts[j],pts[j+1],p(1381,7.5,985));bar('white',p(1381,0,985),pts[j],.11)
for x in [598,636,927,964]:
 for z in range(714,1070,62):pole('ash',x,z,0,6.1);ball('cream',x,6.25,z,.33,.3,.33,7,4)
for x in range(105,1451,92):
 for z in (1085,1127):
  pole('jade',x,z,0,6.7,.12);bar('rim',p(x,6.65,z),p(x,7.38,z+(-6 if z>1106 else 6)),.084)
group('V','林荫道和绿地','树列、林带与南侧园地按影像范围布置。树冠采用简化几何，数量、树种与季节颜色均为示意。')
def tree(x,z,r=3.6):
 if (x>1410 and z>1005) or (1400<x<1560 and z>990):return
 if any((x-a)**2+(z-b)**2<10**2 for a,b in trees):return
 if any(l-6<x<R+6 and b-6<z<f+6 for l,R,b,f in [t['rect'] for t in blocks.values()]):return
 trees.append([x,z]);h=rng.uniform(2.6,4.5);r*=rng.uniform(.77,1.1);pole('bark',x,z,-.14,h+.6,.21,5);ball(rng.choices(['leaf1','leaf2','leaf3','leaf4','leaf5','leaf6'],weights=[3,4,3,2,1,.5])[0],x,h+r*.59,z,r,r*rng.uniform(.85,1.18),r,7,4)
for z in [1070,1142]:
 for x in range(78,1442,24):
  if not (746<x<835 or abs(x-620)<12 or abs(x-945)<14):tree(x,z,4.45)
for x in (640,930,598,964):
 for z in range(704,1060,26):tree(x,z,3.8)
for x in [82,376,612,964,1530]:
 for z in range(80,898,25):
  if not (x==612 and z>540):tree(x,z,3.05)
for z in [90,468,901,1052]:
 for x in range(392,1515,25):
  if z==1052 and 630<x<941 or z==468 and x>1160 or z==901 and 580<x<981:continue
  if not (z==90 and x<596):tree(x,z,3.43)
for l,r,b,f,count in [(85,345,903,1055,78),(382,586,912,1052,72),(975,1193,921,1050,66),(652,920,162,355,49),(396,593,84,157,24),(1244,1341,963,1048,18),(1010,1418,1146,1175,17),(646,926,463,492,20),(1407,1494,938,1034,7),(103,329,309,340,9),(101,330,425,452,10)]:
 for i in range(count):tree(rng.uniform(l,r),rng.uniform(b,f),rng.uniform(3.25,5.7))
# Model the foreground beyond the school separately, rough surroundings are switchable.
group('X','校外参照','校外道路、远景和门前铺地按画面关系示意。楼数、立面与地块为虚拟背景，不计入校园建筑。')
pad('green',-4200,5200,-4200,5000,-.30);pad('pave',1478,1634,982,1236,.051);pad('pave',1490,1634,982,1236,.155)
for j in range(12):
 x=1496+j*11
 for z in [997,1140]:
  strip('mark',x,z,x+46,z+72,.8,.17);strip('mark',x,z+72,x+46,z,.8,.17)
for l,r in [(1635,1718),(-18,40)]:pad('road',l,r,-680,2000,-.02);strip('cream',(l+r)/2,-650,(l+r)/2,1800,1.2,.02)
pad('road',-20,1718,-30,37,-.02);pad('pave',1720,2130,970,1248,-.04)
for i in range(3):
 for j0 in range(10):
  l=-310+239*j0+i*32;r=l+205;z=-84-i*252;h=rng.uniform(17,23) if i==0 else rng.uniform(39,81);B('soil' if i==0 else 'ash',l,r,z-51,z,-.1,h)
  for y in range(3,int(h),4):B('slate',l+4,r-4,z,z+.3,y-1,y+.45)
for b in range(-600,1540,195):
 if 840<b<1180:continue
 B('soil',1820,1880,b,b+118,-.2,rng.uniform(19,36))
for x,z,h in [(1895,975,53),(1907,1108,18),(1860,1264,21),(1807,891,12)]:B('ash',x,x+53,z-61,z+61,-.22,h);B('slate',x-.2,x+1,z-44,z+44,.1,h-2)
for z in [972,1237]:
 for x in range(1460,1820,22):tree(x,z,4.25) if z<1005 else ball('leaf1',x,6,z,4,5,4,7,4)
# Garden continuation to the south of the tree-lined avenue
for z in [1162,1205]:
 for x in range(720,1380,28):
  if x<1230 and z>1170:continue
  ball('leaf3',x,1.5,z,4,2.2,3.5,7,4)
# GLB: metres from OSM/satellite scale fitted uniformly, centre at facade. Per-zone and per-colour meshes.
fac=reg['metres_per_rectified_pixel']/scale
j={'asset':{'version':'2.0','generator':'Languang R2','copyright':'Map references © OpenStreetMap contributors (ODbL), www.openstreetmap.org/copyright'},'scenes':[{'nodes':[]}],'scene':0,'nodes':[],'meshes':[],'materials':[],'bufferViews':[],'buffers':[],'accessors':[]};binary=bytearray()
for m,col in C.items():
 rgb=[(int(col[i:i+2],16)/255)**2.2 for i in (0,2,4)];j['materials'].append(dict(name=m,doubleSided=True,pbrMetallicRoughness=dict(baseColorFactor=rgb+[1.],roughnessFactor=.84,metallicFactor=0)))
def acc(arr):
 arr=np.asarray(arr,dtype='<f4');a=len(j['accessors']);j['accessors'].append(dict(bufferView=a,componentType=5126,count=len(arr),type='VEC3',min=arr.min(0).tolist(),max=arr.max(0).tolist()));j['bufferViews'].append(dict(buffer=0,byteOffset=len(binary),byteLength=arr.nbytes,target=34962));binary.extend(arr.tobytes());return a
for code,mats in D.items():
 prims=[];allv=[]
 for m,arrs in mats.items():
  t=np.concatenate(arrs)*fac;norm=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);mag=np.linalg.norm(norm,axis=1);valid=mag>1e-6;norm=norm[valid]/mag[valid,None];v=t[valid].reshape(-1,3);allv.append(v)
  prims.append(dict(attributes=dict(POSITION=acc(v),NORMAL=acc(np.repeat(norm,3,axis=0))),material=list(C).index(m)))
 info=registry[code];v=np.concatenate(allv);info['bounds']=[v.min(0).round(3).tolist(),v.max(0).round(3).tolist()];info['triangles']=len(v)//3
 i=len(j['nodes']);j['nodes'].append(dict(mesh=i,name=code,extras={'label':info['name'],'note':info['note']}));j['meshes'].append(dict(name=code,primitives=prims));j['scenes'][0]['nodes'].append(i)
j['buffers']=[{'byteLength':len(binary)}];s=json.dumps(j,ensure_ascii=False,separators=(',',':')).encode();s+=b' '*(-len(s)%4);(O/'蓝光中学_全校R2.glb').write_bytes(struct.pack('<4s4I',b'glTF',2,len(binary)+len(s)+28,len(s),0x4E4F534A)+s+struct.pack('<II',len(binary),0x004E4942)+binary)
(O/'layout.json').write_text(json.dumps(dict(groups=registry,blocks=blocks,links=links,trees=len(trees),uniformScale=fac,notes='rect 为旋正图左、右、上、下像素。高度按 uniformScale 换算。米制尺寸均为估计。'),indent=1,ensure_ascii=False));print(len(blocks),len(trees),len(binary),sum(i['triangles'] for i in registry.values()))
