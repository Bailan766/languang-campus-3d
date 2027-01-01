"""Original static tailoring study. Pattern dimensions in mm; mesh data in metres.
The clothed silhouette is the target: limbs terminate inside opaque garments.
No external assets, operators, global scene settings or file I/O are needed.
"""
from math import pi, sin, cos, sqrt, exp, copysign
import bpy
from mathutils import Vector

TAU = 2*pi


def mix(a,b,t):
    return a+(b-a)*t


def smooth(t):
    t=max(0.,min(1.,t))
    return t*t*(3-2*t)


def curve(keys,steps=3):
    """Local Hermite interpolation, limiting tangent at each extremum."""
    def slope(a,b):
        return 2*a*b/(a+b) if a*b>0 else 0.
    rows=[]
    for i in range(len(keys)-1):
        a,b=keys[i:i+2]
        p=keys[max(0,i-1)]
        q=keys[min(i+2,len(keys)-1)]
        for j in range(steps):
            t=j/steps
            rows.append(tuple(mix(x,y,smooth(t))+t*(1-t)*((1-t)*slope(x-w,y-x)-t*slope(y-x,z-y))
                              for w,x,y,z in zip(p,a,b,q)))
    return rows+[keys[-1]]


def lerp_row(rows,t):
    k=max(0,min(len(rows)-1,t*(len(rows)-1)))
    j=min(len(rows)-2,int(k))
    return tuple(mix(x,y,k-j) for x,y in zip(rows[j],rows[j+1]))


def spow(x,p):
    return copysign(abs(x)**p,x)


def linear(c):
    return c/12.92 if c<.04045 else ((c+.055)/1.055)**2.4


def weave_image():
    # Periodic warp and weft, alternating the lifted threads on each crossing.
    n=128
    img=bpy.data.images.new('Loom | plain weave 16x16',width=n,height=n,alpha=False)
    img.colorspace_settings.name='Non-Color'
    def relief(x,y):
        u,v=x*pi/8,y*pi/8
        w=.5+.5*cos(u)*cos(v)
        return w*cos(2*u)+(1-w)*cos(2*v)
    pixels=[]
    for y in range(n):
        for x in range(n):
            dx=.048*(relief(x-1,y)-relief(x+1,y))
            dy=.048*(relief(x,y-1)-relief(x,y+1))
            pixels.extend((.5+dx,.5+dy,.5+sqrt(1-4*(dx*dx+dy*dy))/2,1.))
    img.pixels.foreach_set(pixels)
    img.update()
    img.pack()
    return img


def material(label,colour,rough,cloth=None,metal=0.):
    m=bpy.data.materials.new('Tailor | '+label)
    rgba=tuple(linear(int(colour[j:j+2],16)/255.) for j in (0,2,4))+(1.,)
    m.diffuse_color=rgba
    m.use_nodes=True
    nodes=m.node_tree.nodes
    links=m.node_tree.links
    bs=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
    bs.inputs['Base Color'].default_value=rgba
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Metallic'].default_value=metal
    if cloth:
        img,sx,sy=cloth
        uv=nodes.new('ShaderNodeTexCoord'); uv.location=(-1070,-250)
        tr=nodes.new('ShaderNodeMapping'); tr.location=(-850,-250)
        tr.inputs['Scale'].default_value=(sx,sy,1.)
        tx=nodes.new('ShaderNodeTexImage'); tx.location=(-630,-250); tx.image=img
        nm=nodes.new('ShaderNodeNormalMap'); nm.location=(-330,-250)
        links.new(uv.outputs['UV'],tr.inputs['Vector'])
        links.new(tr.outputs['Vector'],tx.inputs['Vector'])
        links.new(tx.outputs['Color'],nm.inputs['Color'])
        links.new(nm.outputs['Normal'],bs.inputs['Normal'])
        if 'Specular IOR Level' in bs.inputs:
            bs.inputs['Specular IOR Level'].default_value=.27
    return m


class Pattern:
    def __init__(self,collection):
        self.collection=collection
        self.verts=[]; self.faces=[]; self.uv=[]

    def point(self,xyz):
        self.verts.append(tuple(x*.001 for x in xyz))
        return len(self.verts)-1

    def face(self,ids,uv,flip=False):
        self.faces.append(tuple(reversed(ids)) if flip else tuple(ids))
        self.uv.extend(reversed(uv) if flip else uv)

    def strip(self,rings,flip=False,loop=True,box=(0,0,1,1)):
        x,y,w,h=box
        n=len(rings[0])-(not loop)
        for j,(a,b) in enumerate(zip(rings,rings[1:])):
            v0=y+h*j/(len(rings)-1); v1=y+h*(j+1)/(len(rings)-1)
            for i in range(n):
                k=(i+1)%len(a)
                u0=x+w*i/n; u1=x+w*(i+1)/n
                self.face((a[i],a[k],b[k],b[i]),((u0,v0),(u1,v0),(u1,v1),(u0,v1)),flip)

    def cap(self,ring,reverse=False):
        n=len(ring)
        self.face(ring,[(.5+.43*sin(TAU*i/n),.5-.43*cos(TAU*i/n)) for i in range(n)],reverse)

    def mesh(self,name,mat,sub=0,shell=0.):
        me=bpy.data.meshes.new(name+' | pattern')
        me.from_pydata(self.verts,[],self.faces)
        me.update()
        layer=me.uv_layers.new(name='Cut')
        layer.data.foreach_set('uv',[v for uv in self.uv for v in uv])
        me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
        ob=bpy.data.objects.new(name,me)
        self.collection.objects.link(ob)
        me.materials.append(mat)
        if sub:
            mod=ob.modifiers.new('Ease control loops','SUBSURF')
            mod.levels=mod.render_levels=sub
        if shell:
            mod=ob.modifiers.new('Turned edge','SOLIDIFY')
            mod.thickness=.001*shell; mod.offset=-1
        return ob


def surface(c,name,m,rows,flip=False,loop=True,caps=False,sub=0,shell=0.):
    g=Pattern(c)
    rings=[[g.point(pt) for pt in row] for row in rows]
    g.strip(rings,flip,loop)
    if caps:
        g.cap(rings[0],not flip); g.cap(rings[-1],flip)
    return g.mesh(name,m,sub,shell)


def loft(c,name,m,keys,n=36,steps=3,side=1,warp=None,**kwargs):
    rows=[]
    for params in curve(keys,steps):
        z,x,y,w,d=params[:5]
        row=[]
        for i in range(n):
            a=i*TAU/n
            p=(x+w*sin(a),y-d*cos(a),z)
            X,Y,Z=warp(p,a,params) if warp else p
            row.append((X*side,Y,Z))
        rows.append(row)
    return surface(c,name,m,rows,flip=side<0,**kwargs)


def cord(c,name,m,paths,radius):
    g=Pattern(c)
    for j,path in enumerate(paths):
        pts=[Vector(p) for p in curve(path,3)]
        axis=Vector((0,0,1)); rings=[]
        for i,q in enumerate(pts):
            d=(pts[min(len(pts)-1,i+1)]-pts[max(i-1,0)]).normalized()
            if abs(d.dot(axis))>.99: axis=Vector((1,0,0))
            perp=d.cross(axis).normalized(); axis=perp.cross(d).normalized()
            rings.append([g.point(q+radius*(cos(k*pi/4)*axis+sin(k*pi/4)*perp)) for k in range(8)])
        g.strip(rings,box=(0,j/len(paths),1,1/len(paths)))
        g.cap(rings[0],True); g.cap(rings[-1])
    return g.mesh(name,m)


# z, breadth, front, back. Upper sections describe the cut before rolling the collar.
SHIRT=[(953,132,92,96),(959,134,93,96),(977,137,94,98),(995,133,91,96),
       (1020,130,89,94),(1060,136,94,96),(1100,144,103,99),(1145,151,109,99),
       (1170,155,105,98),(1200,158,95,94),(1230,164,84,90),(1250,168,79,85),
       (1274,171,70,74),(1289,169,58,62),(1298,162,42,49),(1303,153,24,27),
       (1305,148,9,10),(1305.5,147,1.5,1.6)]


def bodice(c,m):
    def fold(a,z):
        tension=smooth((1215-z)/130)
        ripple=(1.8*sin(11*a+.013*z)+1.25*sin(19*a-.002*z)+.65*sin(31*a+.032*z))
        t=(z-1000+16*sin(3*a)+8*sin(7*a))
        hem=3.6*exp(-(t/13)**2)-2.4*exp(-((t-16)/9)**2)
        bias=2.3*cos((z-1000)/7+10*sin(2*a))*exp(-((z-1054)/66)**2)*sin(a)**2
        return tension*(ripple+hem+bias)
    def blouse(p,a,q):
        z,w,df,db=q
        r=fold(a,z)
        return ((w+r)*sin(a),-((df if cos(a)>0 else db)+r)*spow(cos(a),.83),
                z+smooth((1040-z)/62)*(3*sin(5*a)+1.4*cos(9*a)))
    rings=[]
    for q in curve(SHIRT,4):
        rings.append([blouse(None,TAU*i/112,q) for i in range(112)])
    surface(c,'Blouse | cotton poplin',m['cotton'],rings,shell=1.1)
    # Skin inset under the turned lapels; the V meets the neck base.
    neck=curve([(1192,14,-100,0),(1200,25,-96,1),(1230,45,-85,2),
                (1250,55,-80,3),(1274,61,-71,4),(1289,61,-59,4),
                (1297,59,-50,5),(1304,55,-45,9),(1310,42,-41,21)],4)
    skin=[]
    for z,w,y,r in neck:
        line=[]
        for j in range(-24,25):
            f=j/24; x=w*f
            clavicle=1.75*exp(-((z-1274-abs(x)*.24)/4.3)**2)*sin(abs(f)*2.4)
            line.append((x,y+r*f*f-clavicle,z))
        skin.append(line)
    surface(c,'Clavicle | neckline inset',m['skin'],skin,loop=False)
    # Two tailored halves, over the shoulder and down the full back in one piece.
    # z, breadth, signed depth, inside and outside cut lines.
    cuts=[(1161,154,107,0,12),(1180,156,102,0,55),(1200,158,95,13,77),
          (1230,164,84,29,109),(1250,168,79,38,128),(1274,171,70,45,141),
          (1289,169,58,48,145),(1298,162,42,50,145),(1303,153,24,51,143),
          (1305,148,9,51,141),(1305.5,147,0,51,140),(1305,148,-10,51,140),
          (1303,153,-27,49,140),(1298,162,-49,41,139),(1293,166,-57,25,138),
          (1289,169,-62,0,137),(1274,171,-74,0,136),(1250,168,-85,0,134),
          (1210,160,-93,0,130),(1164,154,-98,0,127),(1148,152,-99,0,126)]
    rows=curve(cuts,4)
    for s,tag in ((1,'.L'),(-1,'.R')):
        def lapel(q,u,lift=0):
            z,w,d,xi,xo=q
            x=mix(xi,xo,u)
            phi=max(0,1-(x/w)**2)**.415
            tilt=smooth((55-abs(d))/49)
            rise=3.7+lift+1.1*sin(pi*u)+1.7*exp(-((u-.07)/.06)**2)
            y=-d*phi-rise*max(-1.,min(1.,d/32))
            return (x*s,y,z+rise*tilt)
        surface(c,'Middy | folded collar'+tag,m['navy'],
                [[lapel(q,j/32) for j in range(33)] for q in rows],s<0,False,shell=1.65)
        for k,offset in enumerate((8.,16.)):
            def tape(q,t):
                u=1-(offset+3.8*(1-t))/max(25.,q[4]-q[3])
                return lapel(q,u,.85)
            surface(c,'Braid | %d'%(k+1)+tag,m['trim'],
                    [[tape(q,j/3) for j in range(4)] for q in rows[3:-2-2*k]],s<0,False,shell=.42)
            # Mitred lower return across back.
            end=len(rows)-3-2*k
            grid=[]
            for l in range(4):
                q=lerp_row(rows,(end-l*.28)/(len(rows)-1))
                grid.append([lapel(q,(1-offset/(q[4]-q[3]))*j/28,1.) for j in range(29)])
            surface(c,'Braid | return %d'%(k+1)+tag,m['trim'],grid,s>0,False,shell=.42)
    # Facing behind the knot closes the bottom of the V.
    inset=[]
    for z,w,y in curve([(1177,11,-105),(1200,20,-98),(1222,35,-91)],4):
        inset.append([(w*f/10,y+f*f*.02,z) for f in range(-10,11)])
    surface(c,'Middy | modesty panel',m['navy'],inset,loop=False,shell=1.)


def scarf(c,m):
    loft(c,'Cravat | folded anchor',m['wine'],[(1168,0,-111,10,8),(1172,0,-108,15,12),
        (1190,0,-105,16,14),(1200,0,-101,10,10)],32,3,caps=True)
    for side,tag in ((1,'.L'),(-1,'.R')):
        # Ribbon doubles back on itself at the rolled selvage.
        bows=[]
        for x,y,h,z,r in curve([(6,-116,11,1181,3),(23,-121,19,1183,8),
                                 (48,-116,27,1188,11),(67,-110,30,1192,9),
                                 (72,-108,29,1192,5),(74,-107,27,1192,1)],4):
            ring=[]
            for j in range(48):
                a=TAU*j/48
                f=sin(a)
                val=y-r*cos(a)-3.2*sin(6*f+x/22)-2.1*f
                ring.append((side*(x+f*4),val,z+h*f-1.6*side))
            bows.append(ring)
        surface(c,'Cravat | loop'+tag,m['wine'],bows,side>0,caps=True)
        tails=[]
        for x,y,z,w in curve([(8,-115,1182,10),(18,-118,1158,15),(27,-117,1123,18),
                              (30+side*4,-112,1090,21),(39+side*3,-106,1055+side*11,23)],6):
            row=[]
            for j in range(-12,13):
                f=j/12
                row.append((side*(x+f*w),y+3.3*sin(4*f+z*.015)+f*2,z+(10*f+5*(1-abs(f)))*smooth((1100-z)/37)))
            tails.append(row)
        surface(c,'Cravat | cut end'+tag,m['wine'],tails,side>0,False,shell=1.4)
    def pleat(p,a,q):
        x,y,z=p
        return (x,y+.9*cos(x*.61+z*.09),z+x*.07)
    loft(c,'Cravat | gathered knot',m['knot'],[(1162,0,-122,11,9),(1166,0,-123,15,14),
         (1184,0,-124,16,15),(1197,0,-122,16,13),(1200,0,-121,12,9)],48,4,warp=pleat,caps=True)


def skirt(c,m):
    # Broad knife pleats with a short under-turn before each next pressed edge.
    pleats=24
    fold=[(0,-.48),(.075,-.23),(.39,.23),(.75,.45),(.94,.50),(1.,.44),
          (1.015,.20),(.92,-.22),(.895,-.43),(.91,-.53),(.95,-.55)]
    panels=[]
    for z,w,d,r in curve([(477,227,158,17),(480,227.5,158.5,17),(493,225,157,17),
                          (577,211,151,17),(705,192,138,16),(827,173,119,13),
                          (858,164,114,10),(905,142,103,4.5),(937,126,91,2),(949,122,87,1)],3):
        row=[]
        for i in range(pleats):
            for f,h in fold:
                a=TAU*(i+f-.42)/pleats+.018*sin((z-600)/108+(i+f)*TAU/pleats)
                free=smooth((921-z)/380)
                b=h*r+free*(3.5*sin(5*a+z*.004)+1.5*sin(8*a-z*.006))
                row.append(((w+b)*sin(a),5-(d+b)*cos(a),z+free*(3.4*sin(3*a)+2.1*sin(9*a+.3))))
        panels.append(row)
    surface(c,'Skirt | pressed knife pleats',m['serge'],panels,shell=.85)
    loft(c,'Skirt | waistband',m['navy'],[(924,0,5,136,100),(927,0,5,136,100),
         (953,0,4,129,95),(964,0,3,128,94)],80,2,shell=1.8)


def sleeve(c,m,s,tag):
    def gather(p,a,row):
        x,y,z=p
        r=(sin(9*a+z*.034)*1.6+sin(15*a-z*.018)*.95)*smooth((1295-z)/42)
        return (x+r*sin(a),y-r*cos(a),z+sin(a)*7*smooth((1230-z)/65))
    loft(c,'Sleeve | eased cap'+tag,m['sleeve'],[(1137,186,8,54,60),(1142,186,8,55,61),
        (1158,185,9,56,62),(1195,179,9,57,65),(1232,175,7,55,64),(1260,172,6,50,58),
        (1281,167,5,42,49),(1296,159,4,27,32),(1301,151,3,15,17),(1302,146,3,6,8)],
        64,3,s,gather,shell=1.25)
    def cuff(p,a,r):
        x,y,z=p
        return (x,y,z+sin(a)*7)
    loft(c,'Sleeve | faced cuff'+tag,m['navy'],[(1117,189,8,53,58),(1119,189,8,54,59),
         (1143,186,8,57,63),(1146,186,8,57,63),(1147,186,8,55,61)],64,2,s,cuff,shell=1.8)
    for i,z in enumerate((1123,1133)):
        d=(z-1119)/24
        loft(c,'Cuff | braid %d'%(i+1)+tag,m['trim'],[(z,189-3*d,8,55+3*d,60+4*d),
             (z+3.7,188.5-3*d,8,55.5+3*d,60.6+4*d)],64,1,s,cuff,shell=.55)


def hand_arm(c,m,s,tag):
    # A single cage from upper arm through wrist, thumb web and four finger roots.
    # Arm rings descend. The palm's open distal edge is partitioned into four
    # closed loops sharing transverse edges. Thumb branches through the radial wall.
    g=Pattern(c)
    yaw=.42+.045*s
    co,si=cos(yaw),sin(yaw)
    def local(x,y,u,v,z):
        return (s*(x+co*u+si*v),y-si*u+co*v,z)
    sections=[(1200,174,7,42,49),(1158,181,9,43,48),(1109,189,11,41,46),
        (1065,196,15,36,40),(1024,200,20,32,36),(1006,202,21,33,35),
        (991,204,18,32,34),(964,209,11,34,39),(936,213,2,34,39),
        (897,220,-9,30,35),(858,227,-23,25,31),(818,232,-36,20,27),
        (794,234,-44,18,25),(785,235,-47,18.5,26.8),(778,235,-49,17,26),
        (768,236,-52,17,29),(753,237,-55,19,34),(739,237,-57,19,37),
        (726,237,-59,18,38),(716,237,-61,17,38),(705,236,-62,15,37),
        (700,235,-63,14,36.5)]
    loops=[]
    for j,(z,x,y,w,d) in enumerate(sections):
        ring=[]
        for i in range(24):
            a=TAU*i/24
            fac=smooth((803-z)/83)
            u=mix(sin(a),spow(sin(a),.50),fac)*w
            v=mix(-cos(a),1-abs(i-12)/6,fac)*d
            u+=fac*(1.4*cos(v*.15)-.0018*v*v)
            level=z+.5*s*fac+smooth((726-z)/24)*(1.5+8*(v/d)**2+3*v/d)
            ring.append(g.point(local(x,y,u,v,level)))
        loops.append(ring)
    flip=s>0
    for j,(r,q) in enumerate(zip(loops,loops[1:])):
        for i in range(24):
            if 15<=j<18 and i in (22,23,0,1): continue
            k=(i+1)%24
            g.face((r[i],r[k],q[k],q[i]),((i/24,j/34),((i+1)/24,j/34),
                    ((i+1)/24,(j+1)/34),(i/24,(j+1)/34)),flip)
    g.cap(loops[0],not flip)
    last=loops[-1]
    for digit,(v0,length,width,curl) in enumerate(((-27,68,8.65,15),(-9,78,8.9,19),
                                                    (9,73,8.45,23),(27,59,7.35,25))):
        first=3*digit
        rim=[last[j] for j in range(first,first+4)]
        rim.extend(last[-j] for j in range(first+3,first-1,-1) if j not in (0,12))
        rings=[rim]
        for t,sc in ((.065,1.05),(.15,1.),(.32,.94),(.43,.98),(.49,.96),(.56,.87),
                     (.69,.83),(.74,.87),(.81,.82),(.91,.77),(.965,.64),(.998,.30)):
            line=[]
            for k in range(len(rim)):
                a=TAU*(k+(.5 if digit>0 else 0))/len(rim)
                u=-1.2-curl*t**1.73+width*sc*sin(a)
                v=v0+v0*.097*t-width*sc*cos(a)
                z=701.5+8*(v0/37)**2+3*v0/37-length*t-4.7*t*sin(a)
                line.append(g.point(local(235,-63-4*t,u,v,z)))
            rings.append(line)
        g.strip(rings,flip,box=(digit*.19,.65,.18,.34))
        g.cap(rings[-1],flip)
    rim=[loops[15][i] for i in (22,23,0,1,2)]
    rim.extend(loops[j][2] for j in (16,17,18))
    rim.extend(loops[18][i] for i in (1,0,23,22))
    rim.extend(loops[j][22] for j in (17,16))
    rings=[rim]
    for u,v,z,w,d in [(-4,-38,742,12,19),(-7,-43,736,11,16),(-11,-47,728,10,12),
                        (-15,-50,718,9,10),(-18,-51,710,9.5,10),(-21,-51,701,8.5,9),
                        (-24,-50,693,8,8),(-26,-49,687,6,6),(-27,-49,685,3,3)]:
        line=[]
        for j in range(14):
            a=TAU*(j-2)/14
            bend=smooth((744-z)/17)
            line.append(g.point(local(237,-58,u+w*sin(a),v-d*cos(a)*bend,
                                      z+d*cos(a)*(1-bend)-3.3*sin(a)*bend)))
        rings.append(line)
    g.strip(rings,flip,box=(.78,.65,.2,.34)); g.cap(rings[-1],flip)
    # Omit the six unused points inside the opened radial window.
    used=sorted({i for face in g.faces for i in face})
    mapping={i:k for k,i in enumerate(used)}
    g.verts=[g.verts[i] for i in used]
    g.faces=[tuple(mapping[i] for i in face) for face in g.faces]
    g.mesh('Arm | palm and five digits'+tag,m['skin'],sub=2)


def leg(c,m,s,tag):
    def calf(p,a,row):
        x,y,z=p
        knee=exp(-((z-458)/27)**2)
        head=exp(-((z-344-14*sin(a))/58)**2)
        shin=exp(-((z-305)/96)**2)
        y-=4*knee*max(0,cos(a))**7+2*shin*max(0,cos(a+.21))**14
        y+=3*head*max(0,-cos(a))**2
        return (x,y,z)
    loft(c,'Leg | shin and knee'+tag,m['skin'],[(99,88,6,22,30),(128,87,8,23,29),
        (158,86,9,23,29),(210,84,10,27,32),(267,80,11,35,40),(320,77,12,44,47),
        (351,75,11,47,49),(384,74,7,45,47),(419,74,0,41,43),(441,74,-3,42,46),
        (460,74,-4,44,47),(477,75,-2,45,49),(495,76,1,47,50),(541,78,4,52,55),
        (623,80,5,61,64),(717,80,4,68,75),(804,78,3,73,82)],48,4,s,calf,caps=True)
    def rib(p,a,q):
        x,y,z=p
        r=.53*cos(a*32)*smooth((z-95)/31)+1.1*sin(a*3+z*.33)*exp(-((z-121)/14)**2)
        return (x+r*sin(a),y-r*cos(a),z+1.2*cos(a+.5))
    loft(c,'Sock | ribbed ankle'+tag,m['sock'],[(54,88,0,29,39),(76,88,3,29,37),
        (101,88,6,28,34),(119,88,7,27,32),(137,87,8,26,32),(149,86,8,26,32),
        (151,86,8,27,33),(160,86,8,27,33),(162,86,8,26,32)],128,3,s,rib,shell=2.2)


def shoe(c,m,s,tag):
    # Outsole, piping, vamp and tongue share a shoe last. Toe turns slightly out.
    def frame(x,y,z):
        return (s*(88+.995*x-.10*(y-6)),6+.10*x+.995*(y-6),z)
    def last(a,z,pad):
        f=spow(cos(a),.79)
        x=spow(sin(a),.78)*(44+6*f+pad)+2.7*f
        y=-60-(123+pad)*f
        return (x,y,z+6*max(f,0)**6)
    def sole(label,mat,sections,close):
        rows=[[frame(*last(TAU*i/80,z,pad)) for i in range(80)] for z,pad in sections]
        surface(c,label+tag,mat,rows,s<0,caps=close)
    sole('Trainer | gum tread',m['gum'],[(0,-1),(1,1),(4,2),(7,2)],True)
    sole('Trainer | foxing',m['rubber'],[(5,1),(6,2.6),(9,3),(20,3),(24,2),(26,0),(26.5,-2)],True)
    sole('Trainer | piping',m['navy'],[(15,3.2),(15.5,3.45),(17.3,3.45),(17.8,3.2)],False)
    rows=[]
    for k in range(17):
        t=k/16
        row=[]
        for i in range(80):
            a=TAU*i/80
            x,y,z=last(a,24,-1)
            front=max(0,cos(a))
            u=t**(1.6+.35*front)
            X=mix(x,30*sin(a),u)+3*sin(a)*sin(pi*t)
            Y=mix(y,5-39*cos(a),u)
            Z=mix(z,83+11*front**4+5*max(-cos(a),0),t)+sin(pi*t)*(12-24*front**2)
            row.append(frame(X,Y,Z))
        rows.append(row)
    surface(c,'Trainer | canvas quarter'+tag,m['canvas'],rows,s<0,shell=2.4)
    collar=[]
    for z,w,d in [(80,31,40),(84,32,41),(86,30,39),(84,28,36),(78,27,35)]:
        collar.append([frame(w*sin(a),5-d*cos(a),z+11*max(cos(a),0)**4+5*max(-cos(a),0))
                       for a in (TAU*i/64 for i in range(64))])
    surface(c,'Trainer | bound topline'+tag,m['trim'],collar,s<0)
    # Sample along actual front upper, rather than a horizontal row of laces.
    tongue=[]; laces=[]; piping=[[],[]]
    for i,row in enumerate(rows[7:]):
        line=[]
        for j in range(-5,6):
            x,y,z=row[j]
            line.append((x,y-1.1,z+1.5))
        tongue.append(line)
        for k in range(2): piping[k].append(line[k*10])
    surface(c,'Trainer | tongue'+tag,m['trim'],tongue,s<0,False,shell=1.2)
    for i in (0,2,4,6):
        for direction in (-1,1):
            path=[]
            for j in range(-4,5):
                t=.5+j*direction/8
                x,y,z=[mix(a,b,t) for a,b in zip(tongue[i][j+5],tongue[i+2][j+5])]
                path.append((x,y-1.7,z+3.2+1.6*direction))
            laces.append(path)
    cord(c,'Trainer | eyelet seam'+tag,m['seam'],piping,.68)
    cord(c,'Trainer | cross lacing'+tag,m['trim'],laces,1.56)


def build():
    group=bpy.data.collections.new('Atelier | uniform and figure')
    bpy.context.scene.collection.children.link(group)
    weave=weave_image()
    m={
        'skin':material('Skin | peach','EDBFB3',.52),
        'cotton':material('Ivory poplin','F6F4EF',.76,(weave,84,45)),
        'sleeve':material('Sleeve poplin','F6F4EF',.76,(weave,42,23)),
        'navy':material('Navy cotton','222C47',.73,(weave,12,46)),
        'serge':material('Midnight serge','202941',.81,(weave,112,49)),
        'wine':material('Wine grosgrain','791932',.62,(weave,12,16)),
        'knot':material('Folded wine silk','861D37',.57,(weave,11,6)),
        'trim':material('Chalk tape','FCFBF6',.71),
        'sock':material('Knitted ivory','F5F3ED',.85,(weave,19,10)),
        'canvas':material('Natural canvas','EAE7DE',.78,(weave,43,16)),
        'rubber':material('Bone rubber','EEEDE7',.54),
        'gum':material('Smoked gum','56504C',.78),
        'seam':material('Pearl stitching','BEB9AF',.65),
    }
    bodice(group,m)
    scarf(group,m)
    skirt(group,m)
    for s,tag in ((1,'.L'),(-1,'.R')):
        sleeve(group,m,s,tag)
        hand_arm(group,m,s,tag)
        leg(group,m,s,tag)
        shoe(group,m,s,tag)
    return group
