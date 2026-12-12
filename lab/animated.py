import sys, bpy, mathutils,json,math
from pathlib import Path
P=Path(sys.argv[-1]);G=json.loads((P/'layout.json').read_text())['groups'];bpy.ops.wm.read_factory_settings(use_empty=True);s=bpy.context.scene
bpy.ops.import_scene.gltf(filepath=str(P/'蓝光中学_全校R2.glb'))
for ob in list(s.objects):
 if ob.type!='MESH':continue
 key=ob.name.split('.')[0];assert key in G,key
 c=bpy.data.collections.new(key+'  '+G[key]['name']);s.collection.children.link(c)
 for orig in list(ob.users_collection):orig.objects.unlink(ob)
 c.objects.link(ob);ob.name=c.name;ob['依据']=G[key]['note'];ob.select_set(True)
for m in bpy.data.materials:
 if m.use_nodes:
  bs=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None)
  if bs:m.diffuse_color=bs.inputs['Base Color'].default_value
bpy.ops.object.select_all(action='DESELECT');s.unit_settings.system='METRIC';s.world=bpy.data.worlds.new('天空');s.world.color=(.7,.79,.85)
bpy.ops.object.light_add(type='SUN',location=(100,-100,250));sun=bpy.context.object;sun.data.energy=2.65;sun.rotation_euler=(math.radians(35),math.radians(-24),math.radians(18));sun.data.angle=.15
bpy.ops.object.camera_add(location=(-200,-620,588));cam=bpy.context.object;s.camera=cam;cam.rotation_euler=(mathutils.Vector((0,8,0))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=715;cam.data.clip_end=2500;s.render.resolution_x=1800;s.render.resolution_y=1300;s.render.resolution_percentage=100
for screen in bpy.data.screens:
 for a in screen.areas:
  if a.type=='VIEW_3D':
   space=a.spaces.active;space.shading.color_type='MATERIAL';space.clip_end=5000;space.region_3d.view_distance=605;space.region_3d.view_rotation=cam.rotation_euler.to_quaternion();space.overlay.show_overlays=False
bpy.ops.object.select_all(action='DESELECT');bpy.context.preferences.filepaths.save_version=0
from mathutils import Matrix,Vector
seq=json.loads((P/'航拍相机.json').read_text());factor=json.loads((P/'layout.json').read_text())['uniformScale'];C=Matrix(((1,0,0),(0,0,-1),(0,1,0)));D=Matrix(((1,0,0),(0,-1,0),(0,0,-1)));s.render.fps=60;s.render.resolution_x=1280;s.render.resolution_y=720;s.render.resolution_percentage=100;cam.data.ortho_scale=940
s.frame_start=1;cams=bpy.data.collections.new('航拍相机 · 21 个镜头');s.collection.children.link(cams);timing=[];base=1
for k,part in enumerate(seq):
 last=base-1
 for sh in part:
  name='V%d  %05.2f  %s'%(k+1,sh['pts'][0],sh['label']);data=bpy.data.cameras.new(name);obj=bpy.data.objects.new(name,data);cams.objects.link(obj);obj.rotation_mode='QUATERNION';data.sensor_width=36;data.sensor_fit='HORIZONTAL';data.lens=sh['pose'][0][6]*36/800;data.clip_start=.15;data.clip_end=4500;prev=None;frames=[];xy=[];start=base+round(sh['pts'][0]*60)
  if start>last+1:s.timeline_markers.new('转场停留',frame=last+1)
  s.timeline_markers.new(name,frame=start).camera=obj
  for t,q in zip(sh['pts'],sh['pose']):
   w=Vector(q[:3]);R=Matrix.Rotation(w.length,3,w.normalized());X=C@(-factor*(R.transposed()@Vector(q[3:6])));rot=(C@R.transposed()@D).to_quaternion()
   if prev and prev.dot(rot)<0:rot.negate()
   prev=rot.copy();frames.append(base+round(t*60));xy.append([*X,*rot])
  assert len(set(frames))==len(frames);obj.animation_data_create();obj.animation_data.action=bpy.data.actions.new(name);obj['来源']=sh['label'];obj['校门估计机位']=sh['gateEstimate'];obj['原始首帧']=sh['start']
  for channel in range(7):
   curve=obj.animation_data.action.fcurves.new(data_path=('location' if channel<3 else 'rotation_quaternion'),index=channel if channel<3 else channel-3);curve.keyframe_points.add(len(frames));curve.keyframe_points.foreach_set('co',[v for frame,row in zip(frames,xy) for v in (frame,row[channel])]);
   for key in curve.keyframe_points:key.interpolation='LINEAR'
   curve.update()
  last=frames[-1];timing.append([name,start,last,len(frames)])
 base=last+1+(1 if k==0 else 0)
s.frame_end=last;s.frame_start=timing[0][1];s.frame_set(timing[-1][1]);s.camera=cams.objects[-1];s['镜头说明']='三条原片依次排列，60 fps。转场间隙停留前一个机位，未复制分屏或叠化。相机按手标与光流估计。';s.render.engine='BLENDER_EEVEE'
for screen in bpy.data.screens:
 for a in screen.areas:
  if a.type=='VIEW_3D':a.spaces.active.overlay.show_overlays=False;a.spaces.active.region_3d.view_perspective='CAMERA'
(P/'镜头时间线.json').write_text(json.dumps(timing,ensure_ascii=False,indent=1))

path=str(P/'蓝光中学_全校R2.blend');bpy.ops.wm.save_as_mainfile(filepath=path,compress=True);bpy.ops.wm.open_mainfile(filepath=path);meshes=[o for o in bpy.context.scene.objects if o.type=='MESH'];assert len(meshes)==len(G);print('BLEND REOPENED',len(meshes),sum(len(o.data.polygons) for o in meshes))

assert len([o for o in bpy.context.scene.objects if o.type=='CAMERA'])==22
for name,a,b,num in timing:
 obj=bpy.data.objects[name];assert len(obj.animation_data.action.fcurves[0].keyframe_points)==num
 bpy.context.scene.frame_set(a);assert bpy.context.scene.camera==obj,(name,bpy.context.scene.camera)
print('ANIM VERIFIED',len(timing),sum(t[-1] for t in timing),timing[-1])
