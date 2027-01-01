from pathlib import Path
from PIL import Image, ImageFont, ImageDraw, ImageStat, ImageChops, ImageOps
out=Path('dist');w=456;h=458
board=Image.new('RGB',(3*w+48,4*h+96),'#f9f8f5');draw=ImageDraw.Draw(board)
font=ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',18,index=2)
title=ImageFont.truetype('/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',29,index=2)
draw.text((20,15),'课间    /    角色造型检查',font=title,fill='#242e41');draw.text((980,26),'BLENDER    ×    THREE.JS     /     01',font=font,fill='#7e3748')
shots=['Left','Front','Right','Profile','Far','Back','Blender-Front','Blender-Quarter','Clay','Uniform','Full','FullBack']
labels=['左侧 35°','正面','右侧 35°','正侧 90°','后侧 135°','背面','Blender · 正面','Blender · 右侧','素模 · 右侧','领口与发尾','全身 · 正面','全身 · 背面']
def load(name):
 img=Image.open(out/(name+'.png')).convert('RGB');assert min(img.size)>=600,name
 return ImageOps.fit(img,(444,412),method=Image.Resampling.LANCZOS)
for i,(name,label) in enumerate(zip(shots,labels)):
 img=load(name);x=18+w*(i%3);y=75+h*(i//3)
 assert max(ImageStat.Stat(img).stddev)>12,name
 board.paste(img,(x,y));draw.text((x+4,y+418),label,font=font,fill='#303a4d')
for a,b in [('Left','Right'),('Front','Back'),('Clay','Right'),('Full','FullBack')]:
 assert sum(ImageStat.Stat(ImageChops.difference(load(a),load(b))).mean)>6,(a,b)
board.save(out/'Review.jpg',quality=95,subsampling=0)
