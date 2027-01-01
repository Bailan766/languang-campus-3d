"""Original, not surveyed: public ground-floor spaces. Dimensions in commons.json
are [block, door px, door pz, rotation, half width px, depth px, floor m,
clear height m, use, through?]. +local Y is into the room. Keep the central
8-pixel walking strip and both garden exits clear. See campus_commons.gd.
"""
from pathlib import Path
import json
import math
from campus_street_details import _Batch

PLAN = json.loads((Path(__file__).resolve().parents[1]/'godot-campus/data/commons.json').read_text())
ROOMS = PLAN['rooms']


def _books(b,wood,trim,spines,x,y,n):
    b.box(wood,x,y,1.03,2.35,.38,2.06,.025)
    for j in range(5):
        z = .18+j*.358
        b.box(trim,x,y-.196,z,2.31,.08,.046)
        for i in range(12):
            if (i+j+n)%9 == 0:
                continue
            h = .188+.028*((i*3+j+n)%5)
            b.box(spines[(i+j*2+n)%3],x-1+i*.18,y-.21,z+h/2+.026,.156,.045,h)


def _desk(b,wood,steel,x,y,wide):
    b.box(wood,x,y,.75,wide,.8,.084,.038)
    for dx in (-wide*.39,wide*.39):
        b.box(steel,x+dx,y,.355,.09,.61,.71)
    for sign in (-1,1):
        b.box(wood,x,y+sign*.74,.433,wide-.16,.375,.084,.036)
        for dx in (-wide*.34,wide*.34):
            b.box(steel,x+dx,y+sign*.74,.199,.1,.30,.398)


def _art(b,wood,spines,x,y,n):
    b.box(wood,x,y,1.62,1.93,.112,1.37,.02)
    b.box(spines[2],x,y-.061,1.62,1.81,.026,1.24)
    for j in range(7):
        h = .19+.68*abs(math.cos(j*.58+n))
        b.box(spines[j%2],x-.71+j*.235,y-.084,1.12+h/2,.218,.027,h)


def populate(collection,convert,make_mat):
    import bpy
    step = math.dist(convert(100,0,0),convert(0,0,0))/100
    chalk = make_mat('Mat_CommonsIvory',(.76,.72,.61),.85,double_sided=True)
    oak = make_mat('Mat_CommonsOak',(.44,.225,.097),.58,double_sided=True)
    ink = bpy.data.materials['Mat_Anodised']
    floor = bpy.data.materials['terrace']
    spines = (make_mat('Mat_CommonsTeal',(.058,.234,.225)),
              make_mat('Mat_CommonsClay',(.63,.204,.095)),
              make_mat('Mat_CommonsSand',(.88,.69,.36)))
    lamp = make_mat('Mat_CommonsLight',(.85,.80,.68),emissive=(1,.87,.63),em_str=1.7)
    for i,row in enumerate(ROOMS):
        key,x,z,angle,w,d,y,h,kind = row[:9]
        through = len(row)>9 and row[9]
        a,depth,door = w*step,d*step,4*step
        b = _Batch(convert)
        b.at(x,z,y,angle)
        # Inner lining between the window reveals and the room; jambs are
        # intentionally split into two pieces. No invisible plane across doors.
        for sign in (-1,1):
            b.box(chalk,sign*a,depth/2,h/2,.10,depth,h)
            b.box(oak,sign*(a-.057),depth/2,.41,.038,depth,.81)
        for v,sg in ((0,1),(depth,-1)) if through else ((0,1),):
            for side in (-1,1):
                b.box(chalk,side*(a+door)/2,v+sg*.33,h/2,a-door,.09,h)
                b.box(ink,side*(door+.038),v+sg*.192,1.24,.076,.425,2.48)
            b.box(chalk,0,v+sg*.33,(h+2.44)/2,door*2,.09,h-2.44)
            b.box(ink,0,v+sg*.19,2.47,door*2+.154,.425,.075)
        if not through:
            b.box(chalk,0,depth,h/2,2*a,.12,h)
        b.box(oak if kind in ('sport','studio') else floor,0,depth/2,-.048,a*2,depth,.096)
        b.box(chalk,0,depth/2,h+.045,2*a,depth,.09)
        accent = spines[i%2]
        for j in range(max(1,int(depth/3))):
            v = (j+.5)*depth/max(1,int(depth/3))
            b.box(ink,0,v,h-.054,a*2,.141,.10)
            for side in (-1,1):
                b.box(lamp,side*a*.50,v,h-.124,min(2.35,a*.65),.22,.058)
        if kind in ('sport','studio'):
            # Contrasting training courts, unobstructed play surface and low bleachers.
            for side in (-1,1):
                b.box(chalk,side*(a-2.42),depth/2,.006,.078,depth-5,.01)
                b.box(chalk,0,depth/2+side*(depth/2-2.5),.006,2*a-4.8,.078,.01)
                for j in range(3):
                    b.box(accent,side*(a-1.68+.57*j),depth/2,.16*(j+1),.56,depth*.62,.32*(j+1))
            b.box(chalk,0,depth/2,.008,2*a-4.8,.075,.012)
            b.tube(chalk,[(1.8*math.cos(t*math.pi/16),depth/2+1.8*math.sin(t*math.pi/16),.019) for t in range(32)],.031,5,True)
            b.box(ink,0,depth-.15,4.48,3,.18,1.28)
            for x0 in (-.62,.62):
                b.box(accent,x0,depth-.26,4.48,.63,.05,.70)
        else:
            # Leave a two-way aisle. Furniture footprints also drive navigation.
            for side in (-1,1):
                u = side*a*.59
                if kind in ('library','archive'):
                    _books(b,oak,ink,spines,u,depth-.36,i)
                elif not through:
                    _art(b,oak,spines,u,depth-.2,i+side)
                if kind in ('gallery','lounge','art','welcome','archive'):
                    b.box(accent,u,depth*.50,.235,1.14,1.78,.47,.07)
                    b.box(oak,u+side*.49,depth*.50,.64,.145,1.76,.58,.04)
                    for j in range(3):
                        b.box(spines[(i+j)%3],side*(a-.11),depth*(.25+.25*j),1.76,.08,depth*.14,1.27)
                else:
                    for f in ([.28,.5,.72] if kind=='canteen' else [.50]):
                        _desk(b,oak,ink,u,depth*f,1.74)
            if kind in ('canteen','cafe'):
                b.box(accent,0,depth-1,.55,a*1.2,.83,1.10,.04)
                b.box(oak,0,depth-1,1.13,a*1.22,.89,.078)
                for j in range(-2,3):
                    b.box(ink,j*a*.25,depth-.12,2.19,a*.23,.075,.65)
        b.link(f'ArchRoom_{key}_{i}',collection)

    # Paired reading gardens: benches flank, rather than cut, the through path.
    for i,(x,z) in enumerate(PLAN['courts']):
        b = _Batch(convert)
        b.at(x,z,.02)
        for side in (-1,1):
            for v in (-2.3,2.3):
                b.box(ink,side*2.65,v,1.56,.16,.16,3.12,.025)
            b.box(ink,side*2.65,0,3.11,.19,5.45,.22)
            b.box(oak,side*2.42,0,.40,.60,3.5,.13,.04)
            for v in (-1.34,1.34):
                b.box(ink,side*2.42,v,.17,.43,.16,.34)
        for j in range(-8,9):
            b.box(oak,0,j*.32,3.28+.10*math.cos(j*.38),5.94,.123,.255,.03)
        b.link(f'Arch_Court_{i}',collection)
