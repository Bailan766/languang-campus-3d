import numpy as np,json,struct
from pathlib import Path
P=Path(__file__).resolve().parent;g=(P/'R2/蓝光中学_全校R2.glb').read_bytes();n=struct.unpack_from('<I',g,12)[0];j=json.loads(g[20:20+n]);f=json.loads((P/'R2/layout.json').read_text())['uniformScale'];a=[]
for m in j['meshes']:
 for prim in m['primitives']:
  off=j['bufferViews'][prim['attributes']['POSITION']];v=np.frombuffer(g,np.float32,count=off['byteLength']//4,offset=28+n+off['byteOffset']).reshape(-1,3,3)/f
  mat=j['materials'][prim['material']];rgb=np.array(mat['pbrMetallicRoughness']['baseColorFactor'][:3])**(1/2.2);N=np.cross(v[:,1]-v[:,0],v[:,2]-v[:,0]);N/=np.linalg.norm(N,axis=1)[:,None];s=np.abs(N@[-.428,.757,.493]);col=np.clip((.69+.39*s[:,None])*rgb[None,:]*255,0,255).astype('int32')@[65536,256,1];a.append(np.c_[v.reshape(-1,9),col])
np.concatenate(a).astype('f4').tofile('scene.bin')
