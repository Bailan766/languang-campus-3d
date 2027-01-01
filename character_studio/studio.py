"""Original, editable campus character study. No input image, base body or downloaded model."""
import bmesh, bpy, sys, os, json, hashlib, math, random
from pathlib import Path
from math import sin,cos,sqrt,exp,pi,atan2,asin,tau
from mathutils import Vector, Matrix
import numpy as np
ROOT=Path(__file__).resolve().parent; sys.path.insert(0,str(ROOT))
OUT=ROOT/'dist';OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene;sc.unit_settings.system='METRIC'
random.seed(289)
def lin(n):
 v=n/255;return v/12.92 if v<.04045 else ((v+.055)/1.055)**2.4
def color(hexcode):return tuple(lin(int(hexcode[i:i+2],16)) for i in (0,2,4))+(1,)
def mat(name,c,rough=.6,tex=None,alpha=False):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=color(c);m.use_backface_culling=False
 t=m.node_tree;sh=t.nodes.get('Principled BSDF');sh.inputs['Base Color'].default_value=color(c);sh.inputs['Roughness'].default_value=rough;sh.inputs['Specular IOR Level'].default_value=.28
 if tex:
  n=t.nodes.new('ShaderNodeTexImage');n.image=bpy.data.images.load(str(ROOT/'maps'/tex),check_existing=True);n.location=(-450,180);t.links.new(n.outputs[0],sh.inputs['Base Color'])
  if alpha:
   cut=t.nodes.new('ShaderNodeMath');cut.operation='GREATER_THAN';cut.inputs[1].default_value=.41;t.links.new(n.outputs['Alpha'],cut.inputs[0]);t.links.new(cut.outputs[0],sh.inputs['Alpha'])
 return m
skin=mat('Skin warm','EDBFB3',.68);face=mat('Complexion','EDBFB3',.64,'face.png');iris=mat('Walnut iris','472C26',.31,'eye.png');lash=mat('Lash umber','35242A',.83);brow=mat('Brow','5C4140',.86);crease=mat('Lid fold','BE8078',.86);nostril=mat('Nasal recess','935B55',.9);mouth=mat('Lip seal','863F47',.8)
CHIN=1.376
# Millimetres relative to the chin, forward depth toward viewer.
def pt(x,d,z):return (x*.001,-d*.001,CHIN+z*.001)
def obj(name,v,f,m,uv=None):
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update();mesh.materials.append(m)
 if uv:
  layer=mesh.uv_layers.new(name='Surface')
  for l in mesh.loops:layer.data[l.index].uv=uv[l.vertex_index]
 mesh.polygons.foreach_set('use_smooth',[True]*len(mesh.polygons));o=bpy.data.objects.new(name,mesh);sc.collection.objects.link(o);return o
def grid(name,rows,m,uv=None,flip=False,wrap=False,skip=None):
 n=len(rows[0]);faces=[]
 for j in range(len(rows)-1):
  for i in range(n if wrap else n-1):
   if skip and skip(i,j):continue
   k=j*n+i;l=j*n+(i+1)%n;q=(k,l,l+n,k+n);faces.append(q[::-1] if flip else q)
 return obj(name,[p for row in rows for p in row],faces,m,uv)
def tube(name,coords,radii,m,sides=7):
 points=[Vector(p) for p in coords];rows=[];u=Vector((0,1,0))
 for i,p in enumerate(points):
  t=(points[min(i+1,len(points)-1)]-points[max(0,i-1)]).normalized()
  if abs(t.dot(u))>.985:u=Vector((1,0,0))
  u=(u-t*u.dot(t)).normalized();v=t.cross(u);r=radii[i]*.001
  rows.append([p+r*(cos(a*tau/sides)*u+sin(a*tau/sides)*v) for a in range(sides)])
 return grid(name,rows,m,wrap=True)
def mix(a,b,t):return a+(b-a)*t
def clamp(x):return min(1.,max(0.,x))
def smooth(t):t=clamp(t);return t*t*(3-2*t)
def gauss(x,z,c,h,a,b):return exp(-((x-c)/a)**2-((z-h)/b)**2)
def interp(table,z):
 i=0
 while i+2<len(table) and z>table[i+1][0]:i+=1
 a,b,c,d=table[max(0,i-1)],table[i],table[i+1],table[min(i+2,len(table)-1)];h=c[0]-b[0];t=clamp((z-b[0])/h)
 return [mix(b[k],c[k],smooth(t))+h*t*(1-t)*((1-t)*(c[k]-a[k])/(c[0]-a[0])-t*(d[k]-b[k])/(d[0]-b[0])) for k in range(1,len(b))]
# Cross sections: height, half breadth, facial plane, occipital plane.
cranium=[(-1,1,64,62),(1,10,75,47),(5,20,80,28),(13,33,82,1),(23,45,83,-21),(37,56,84,-41),(55,65,83,-62),(73,70,82,-78),(94,71.5,80,-85),(114,71,82,-88),(138,72,83,-87),(161,71,78,-82),(180,66,68,-76),(196,57,55,-66),(208,40,37,-48),(215,23,21,-29),(218,1,0,-2)]
def lips(x):return 33.7+2.85*(abs(x)/24)**2+.33*sin(x*.14)
def aperture(x):
 u=(abs(x)-30.5)/15.8; f=max(0,1-u*u)**.75
 y=95.8+2.15*u+.28*sin(x*.065)
 return y-4.55*f,y+7.15*f
# Unified orbital rim, zygoma, bridge, alae, philtrum and vermilion sculpt.
def depth(x,z,profile=None):
 w,front,back=profile or interp(cranium,z);u=min(.999999,abs(x)/w);v=abs(x)
 d=back+(front-back)*.5*(1+sqrt(1-u*u))
 d+= (1-u*u)**.55*(7.9*u*u)
 d+=gauss(v,z,36,71,23,18)*4.4-gauss(v,z,31,96,20,11)*4.7+gauss(v,z,29,110,20,8)*2.9
 d+=gauss(v,z,0,83,9,27)*9+gauss(v,z,0,66,9.6,10.8)*10.2+gauss(v,z,0,60.2,8.1,5.8)*7.3
 d+=gauss(v,z,10.3,56.5,5.6,4.1)*5.95+gauss(v,z,0,54.5,3,4.3)*4.2-gauss(v,z,7.75,54,2.9,1.6)*2.3
 d+=gauss(v,z,3,47,1.9,5.1)*.86+gauss(v,z,0,38,21,16)*3.5+gauss(v,z,0,12,15,8)*2.15
 dz=z-lips(x);wing=clamp(1-(v/24)**2)
 d+=wing*(2.65*exp(-((dz-2.3)/2.6)**2)+3.15*exp(-((dz+2.75)/3.5)**2)-1.10*exp(-(dz/.68)**2))
 d-=gauss(v,z,23,36,4,3)*1.1
 return d
def cornea(x,z):
 # Ellipsoidal globe, hidden behind the actual open lid margins.
 q=(abs(x)-30.5)**2+((z-96.65)*1.08)**2
 return 52.8+sqrt(max(1,23.0**2-q)) - (abs(x)-30.5)*.50

def surface(x,z):
 d=depth(x,z);lo,hi=aperture(x);edge=min(abs(z-lo),abs(z-hi));fade=smooth((21-abs(abs(x)-30.5))/5)
 if fade>0 and edge<10:
  curl=.83*exp(-((edge-1.05)/1.3)**2);d=mix(d,cornea(x,z)+curl+.2,fade*(1-smooth(edge/9.4)))
 return d
# Explicit rings bend around the eye holes. Seams meet at the canthi.
N=208
angles=sorted(set([a*pi/(N/2) for a in range(-N//2,N//2)]+[sg*asin(abs(x)/71.5) for sg in (-1,1) for x in [14.7,46.3]]))
rows=[];uv=[];zs=list(np.arange(-1,22,1.3))+list(np.arange(22,47,.58))+list(np.arange(47,77,1.1))+list(np.linspace(77,96,17))+list(np.linspace(97,122,22))+list(np.arange(124,210,2.4))+[211,213,215,216.5,217.6,218]
for zz in zs:
 row=[]
 for a in angles:
  refx=71.5*sin(a);lo,hi=aperture(refx);z=zz
  if cos(a)>0 and 77<=zz<=122:
   follow=smooth((23-abs(abs(refx)-30.5))/7.2)
   z=mix(zz,mix(77,lo,(zz-77)/19) if zz<=96 else mix(hi,122,(zz-97)/25),follow)
  w,f,b=interp(cranium,z);x=w*sin(a);d=surface(x,z) if cos(a)>0 else .5*(f+b+(f-b)*cos(a))
  row.append(pt(x,d,z));uv.append((clamp(.5+x/164),clamp((z+2)/224)) if cos(a)>0 else (.01,.99))
 rows.append(row)
def opening(i,j):
 a=(angles[i]+angles[(i+1)%len(angles)])/2
 return zs[j]==96 and cos(a)>0 and 14.7<abs(71.5*sin(a))<46.3
head=grid('Face_continuous',rows,face,uv,wrap=True,skip=opening)
# Close skull poles and join only coincident canthus pairs.
bm=bmesh.new();bm.from_mesh(head.data);bm.verts.ensure_lookup_table()
for start,reverse in [(0,True),((len(rows)-1)*len(angles),False)]:
 ring=[bm.verts[start+i] for i in range(len(angles))];bm.faces.new(ring[::-1] if reverse else ring)
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=0.0000005)
bm.to_mesh(head.data);bm.free();head.data.update()
# Small inward-facing lip at each eyelid, rather than a paper edge.
edge=head.modifiers.new('Socket return','SOLIDIFY');edge.thickness=.00135;edge.offset=-1;edge.use_rim_only=True
# Eyelid rim thickness, lashes, inner fold; iris is on a second, curved surface.
for sg,side in [(-1,'R'),(1,'L')]:
 rows=[];uv=[]
 for j in range(29):
  r=[];z=85.2+j*22.8/28
  for i in range(49):
   x=sg*(12+i*37/48);q=cornea(x,z);lo,hi=aperture(x);outside=max(0,z-hi,lo-z,abs(abs(x)-30.5)-15.7)
   r.append(pt(x,q-.40*outside**1.8,z));uv.append((.5+(x-sg*30.35)/37,.5+(z-96.15)/37))
  rows.append(r)
 eye=grid('Eye_'+side,rows,iris,uv,flip=sg<0)
 # Close the orbital volume with a curved posterior shell below the socket.
 bm=bmesh.new();bm.from_mesh(eye.data);bm.verts.ensure_lookup_table();old=list(bm.verts)
 rear=[]
 for j in range(29):
  strip=[]
  for i in range(49):
   a=old[j*49+i];v=a.co.copy();u=i/24-1;t=j/14-1
   v.y=max(v.y+.002,-.024+.013*(1-u*u)*(1-t*t));strip.append(bm.verts.new(v))
  rear.append(strip)
 for j in range(28):
  for i in range(48):
   f=[rear[j][i],rear[j+1][i],rear[j+1][i+1],rear[j][i+1]];bm.faces.new(f if sg>0 else f[::-1])
 perimeter=[(0,i) for i in range(48)]+[(j,48) for j in range(28)]+[(28,i) for i in range(48,0,-1)]+[(j,0) for j in range(28,0,-1)]
 for (j,i),(l,k) in zip(perimeter,perimeter[1:]+perimeter[:1]):
  f=[old[l*49+k],old[j*49+i],rear[j][i],rear[l][k]];bm.faces.new(f if sg>0 else f[::-1])
 bm.to_mesh(eye.data);bm.free();eye.data.update()
 for k in (0,1,2):
  line=[];radii=[]
  for i in range(49):
   t=i/48;x=sg*(14.7+31.6*t);lo,hi=aperture(x);z=lo if not k else hi+(3.5*sin(pi*t)**.7 if k==2 else 0)
   line.append(pt(x,surface(x,z)+.12,z));radii.append(.035+sin(t*pi)**.6*[.30,.57,.135][k])
  tube(['Lower_rim','Upper_lash','Upper_fold'][k]+side,line,radii,[skin,lash,crease][k])
 for k in range(14):
  x=sg*(22+k*1.78);z=aperture(x)[1];d=surface(x,z);t=k/14
  tube('Lash_wisp_'+side,[pt(x,d,z),pt(x+sg*.5,d+1,z+.2),pt(x+sg*(.8+t*1.1),d+1.5,z+1.4+t)],[.14,.10,.012],lash,4)
 line=[];radii=[]
 for i in range(19):
  t=i/18;x=sg*(5+6*t);z=53.8+1.2*t+.65*sin(pi*t);line.append(pt(x,surface(x,z)+.1,z));radii.append(.06+.50*sin(pi*t))
 tube('Ala_'+side,line,radii,nostril)
 # Tragus and helix along the lateral silhouette, not spheres.
 r=[]
 for j in range(18):
  t=j/17;z=56+47*t;w=.25+sin(pi*t)**.65
  r.append([pt(sg*(68+6*t+7*w*sin(a)),7+10*w*cos(a)-t*12,z) for a in np.arange(24)*tau/24])
 grid('Auricle_'+side,r,skin,flip=sg<0,wrap=True)
 line=[pt(sg*(71+6*t+6*sin(pi*t)),6-10*t,58+44*t) for t in np.linspace(0,1,30)]
 tube('Helix_'+side,line,[1.45]*30,skin)
line=[];rr=[]
for i in range(81):
 x=(i/80-.5)*48;z=lips(x);line.append(pt(x,surface(x,z)+.12,z));rr.append(.04+.24*sin(i*pi/80)**.6)
tube('Relaxed_lip_line',line,rr,mouth)
neck=[]
for z,w,d,c in [(-91,51,50,0),(-80,46,48,0),(-65,42,43,-1),(-45,39,41,-2),(-19,38,41,-4),(2,39,43,-6),(25,42,45,-6),(48,45,43,-8)]:
 neck.append([pt(w*sin(a),c+d*cos(a),z) for a in np.arange(56)*tau/56])
grid('Neck',neck,skin,wrap=True)
import groom
groom.build(globals())
import wardrobe
wardrobe.build()

# The disk master keeps its pattern modifiers. The export is evaluated from a
# reopened, unsaved working session, not by overwriting the editable master.
import struct
sc.render.engine='CYCLES';sc.cycles.device='CPU';sc.cycles.samples=12
sc.cycles.use_denoising=True;sc.cycles.max_bounces=5;sc.cycles.transparent_max_bounces=16
sc.render.resolution_x=sc.render.resolution_y=800;sc.render.resolution_percentage=100
sc.render.use_persistent_data=False;sc.render.image_settings.file_format='PNG'
sc.view_settings.view_transform='Standard';sc.render.film_transparent=False
world=bpy.data.worlds.new('Pearl');sc.world=world;world.use_nodes=True
bg=world.node_tree.nodes['Background'];bg.inputs[0].default_value=(.76,.8,.87,1);bg.inputs[1].default_value=.51

def aim(o,where,target):
 o.location=Vector(where);o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()

def camera_pose(cam,angle,center=1.487,height=.304):
 a=math.radians(angle);cam.data.ortho_scale=height
 aim(cam,(3*sin(a),-3*cos(a),center),(0,0,center))

cam=bpy.data.objects.new('Portrait',bpy.data.cameras.new('Ortho'));sc.collection.objects.link(cam);cam.data.type='ORTHO';sc.camera=cam;camera_pose(cam,0)
for name,pos,power,size,tint in [('Window',(-1.05,-1.56,2.69),67,1.5,(1,.943,.87)),('Bounce',(1.35,-1.11,1.89),24,1.6,(.84,.91,1)),('Edge',(.96,1.41,2.69),58,1.1,(1,.95,.87))]:
 light=bpy.data.lights.new(name,'AREA');light.energy=power;light.shape='DISK';light.size=size;light.color=tint
 source=bpy.data.objects.new(name,light);sc.collection.objects.link(source);aim(source,pos,(0,0,1.49))
for screen in bpy.data.screens:
 for area in screen.areas:
  if area.type=='VIEW_3D':
   space=area.spaces.active;space.overlay.show_overlays=False;space.shading.color_type='MATERIAL'
   space.region_3d.view_location=(0,0,1.33);space.region_3d.view_distance=.69;space.region_3d.view_rotation=cam.rotation_euler.to_quaternion();space.region_3d.view_perspective='ORTHO'
master=OUT/'Schooldays.blend';runtime=OUT/'Schooldays.glb'
bpy.context.view_layer.update();bpy.ops.file.pack_all();bpy.ops.wm.save_as_mainfile(filepath=str(master),compress=True)
bpy.ops.wm.open_mainfile(filepath=str(master),load_ui=False,use_scripts=False)
sc=bpy.context.scene;cam=sc.camera
bpy.ops.object.select_all(action='DESELECT');meshes=[o for o in sc.objects if o.type=='MESH']
packed=[im.name for im in bpy.data.images if im.packed_file]
assert len(packed)>=5,packed
for o in meshes:
 o.select_set(True)
 coords=np.empty(len(o.data.vertices)*3,dtype=np.float32);o.data.vertices.foreach_get('co',coords)
 assert len(coords)>0 and np.isfinite(coords).all(),o.name
bpy.context.view_layer.objects.active=meshes[0]
# Triangulate n-gons on the export side only, for MikkTSpace generation.
for o in meshes:
 tri=o.modifiers.new('Runtime triangles','TRIANGULATE');tri.min_vertices=5
result=bpy.ops.export_scene.gltf(filepath=str(runtime),export_format='GLB',use_selection=True,export_texcoords=True,export_normals=True,export_tangents=True,export_materials='EXPORT',export_animations=False,export_apply=True,export_yup=True)
assert 'FINISHED' in result
with runtime.open('rb') as stream:
 magic,version,total,length,kind=struct.unpack('<4sIII4s',stream.read(20));assert magic==b'glTF' and version==2 and total==runtime.stat().st_size and kind==b'JSON'
 gl=json.loads(stream.read(length))
prims=[p for m in gl['meshes'] for p in m['primitives']];materials=gl['materials']
assert all('bufferView' in im for im in gl['images']) and len(gl['images'])>=5
assert all('NORMAL' in p['attributes'] for p in prims)
assert any('normalTexture' in m for m in materials)
assert all('TANGENT' in p['attributes'] for p in prims if 'normalTexture' in materials[p['material']])
report={'stage':'static appearance, no skeleton','version':bpy.app.version_string,'packed':packed,'objects':len(meshes),'triangles':sum(gl['accessors'][p['indices']]['count']//3 for p in prims),'images':len(gl['images']),'materials':[{k:m.get(k) for k in ('name','alphaMode','alphaCutoff','normalTexture','doubleSided')} for m in materials], 'extensions':gl.get('extensionsUsed',[]),'sha256':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in (master,runtime)}}
(OUT/'native.json').write_text(json.dumps(report,indent=2))
for o in meshes:o.modifiers.remove(o.modifiers[-1])
for name,angle in [('Front',0),('Quarter',35),('Profile',90)]:
 camera_pose(cam,angle);sc.render.filepath=str(OUT/('Blender-'+name+'.png'));bpy.ops.render.render(write_still=True)
