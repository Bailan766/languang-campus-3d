from PIL import Image, ImageDraw,ImageFont
from pathlib import Path
import json,numpy as np
P=Path(__file__).resolve().parent;O=P/'R2';im=Image.open(P/'rect.jpg').convert('RGB');d=ImageDraw.Draw(im,'RGBA');G=json.loads((O/'layout.json').read_text());reg=json.loads((O/'registration.json').read_text());pts=reg['map_to_image'];c=[tuple(a) for a in pts];d.line(c[:12]+[c[0]],(252,192,64),4);d.line(c[12:]+[c[12]],(252,192,64),4)
for pt in [[(1249,294),(1457,294),(1457,586),(1249,586)],[(654,659),(915,659),(915,1053),(654,1053)],[(1007,141),(1193,141),(1193,451),(1007,451)],[(1239,760),(1512,760),(1512,859),(1239,859)]]:d.line(pt+[pt[0]],'#65f2df',3)
for key,x in G['blocks'].items():
 l,r,b,f=x['rect'];col='#65f2df' if x['group']!='L' else '#ff77c3';d.rectangle([l,b,r,f],outline=col,width=3,fill=(52,211,200,35));
 if r-l>=33 and f-b>=25:
  d.text(((l+r)/2,(b+f)/2),key,anchor='mm',font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',16),fill='white',stroke_width=3,stroke_fill='#0c3535')
im=im.crop((0,0,1610,1260));out=Image.new('RGB',(1610,1392),'#142e34');out.paste(im,(0,70));dr=ImageDraw.Draw(out);font=lambda n:ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',n,index=2)
dr.text((35,12),'富平县蓝光中学    /    全校位置核对',font=font(31),fill='white');dr.text((712,19),'青线   模型投影',font=font(22),fill='#65f2df');dr.text((948,19),'粉线   连廊',font=font(22),fill='#ff93cd');dr.text((1140,19),'黄线   OSM 校界与足球场',font=font(22),fill='#fac03e');dr.text((30,1343),'卫星截图已旋正并裁切，南缘部分校界在图外。参考数据 © OpenStreetMap contributors · ODbL 1.0     |     www.openstreetmap.org/copyright',font=font(20),fill='white');out.save(O/'卫星图与全校轮廓.jpg',quality=94)
