"""Crown growth paths, layered fringe, bent sections, tapered strand silhouettes."""
import math, random
from math import sin, cos, pi, tau, sqrt, exp
from mathutils import Vector
import numpy as np

def build(api):
 mat,pt,grid,interp,smooth=[api[k] for k in ['mat','pt','grid','interp','smooth']]
 black=mat('Ink underlayer','241D24',.64);silk=mat('Brushed dark hair','30242A',.51,'silk.png');fine=mat('Separated edge fibers','33292C',.68,'wisps.png',True);tie=mat('Linen ties','DED1AA',.87)
 rnd=random.Random(286)
 # Crown and nape. Hairline extends lower behind the ears. A shallow sagittal part is formed by two banks.
 def scalp(a,t,offset=0):
  angle=abs(a)*180/pi
  edge=interp([(0,174),(12,167),(29,146),(45,124),(62,104),(75,80),(98,57),(126,34),(154,27),(180,30)],angle)[0]
  end=math.acos((edge-115)/126);theta=.0001+(end-.0001)*t
  x=99*sin(theta)*sin(a);d0=100*sin(theta)*cos(a);z=115+126*cos(theta)
  part=x+5+4*sin(d0*.025)
  ridge=2.7*sin(10*a+1.4*t)*sin(theta)**2+1.2*cos(21*a-3*t)*sin(theta)
  roll=4.7*exp(-((abs(part)-16)/15)**2)-2.2*exp(-(part/4)**2)
  width=1-(.14*smooth((86-z)/57))
  tuck=smooth((t-.89)/.11);width-=.1*tuck;d0*=1-.18*tuck
  return pt(x*width+(ridge+offset)*sin(theta)*sin(a),-6+d0+(ridge+offset)*sin(theta)*cos(a)+2*max(0,cos(a)),z+(roll+offset)*cos(theta))
 rows=[];uv=[]
 for j in range(53):
  t=j/52;row=[]
  for i in range(145):
   a=-pi+tau*i/144;row.append(scalp(a,t));uv.append((i/12+.045*sin(t*4+2*a),1-t))
  rows.append(row)
 cap=grid('Crown_and_nape',rows,silk,uv,flip=True)
 lining=cap.modifiers.new('Soft hairline return','SOLIDIFY');lining.thickness=.003;lining.offset=-1;cap.data.materials.append(black);lining.material_offset=1
 # Close the small whorl; front-back bent hair surfaces emerge from the part, not radial pipes.
 def ribbon(name,path,material,phase,back=False,n=24,steps=34):
  # x, depth, height, section half width, sagittal radius, roll (degrees)
  table=[(i,*r) for i,r in enumerate(path)];rows=[];uv=[];card=material==fine
  for j in range(steps+1):
   t=j/steps;u=t*(len(path)-1);x,d,z,w,r,roll=interp(table,u)
   prev=interp(table,max(0,u-.02));nxt=interp(table,min(len(path)-1,u+.02))
   tangent=Vector((nxt[0]-prev[0],nxt[1]-prev[1],nxt[2]-prev[2])).normalized()
   angle=math.radians(roll);axis=Vector((cos(angle),sin(angle),0));axis=(axis-tangent*axis.dot(tangent)).normalized();out=axis.cross(tangent).normalized()
   if back:axis.negate();out.negate()
   row=[]
   for i in range(n+1):
    a=(i/n-.5)*(pi*.87 if card else tau);wave=.049*sin(6*a+t*3+phase)+.027*sin(11*a-4*t+phase)
    p=Vector((x,d,z))+axis*(max(.055,w)*sin(a))+out*(max(.075,r)*cos(a)*(1+wave))
    row.append(pt(*p));uv.append((i/n+(0 if card else .027*sin(t*pi+phase)),1-t))
   rows.append(row)
  grid(name,rows,material,uv,flip=True)
 # Wide root meeting under the whorl. Arc follows actual skull, converging low below each ear.
 for sign in (-1,1):
  label='R' if sign<0 else 'L'
  def path(data):return [(sign*x,d,z,w,r,sign*a) for x,d,z,w,r,a in data]
  # Rounded main volumes curve over the shoulder. Narrow skirts feather the edges, not six tube bundles.
  main=[(57,-39,79,10,7,32),(67,-30,57,17,12,30),(72,-13,39,15,11,21),(77,16,22,21,14,11),(82,47,-13,26,15,12),(91,74,-55,30,16,10),(99,91,-97,31,17,6),(104,109,-152,33,16,5),(101,122,-215,31,15,5),(94,122,-279,27,11,1),(88,116,-331,18,7,-9),(84,110,-360,7,3,-20),(78,103,-375,1,.5,-25)]
  ribbon('Shoulder_fall_'+label,path(main),silk,sign,steps=60,n=40)
  for k,u in enumerate([-.76,-.34,.16,.67]):
   lock=[];finish=[11,12,12,11][k];offset=rnd.uniform(-19,20)
   for j,(x,d,z,w,r,a) in enumerate(main[:finish+1]):
    f=j/finish;v=u+.11*sin(f*7+k+sign);wt=smooth(f*6)*(1-smooth((f-.69)/.31));dx=v*w+sin(f*9+3*k)*2.1
    lock.append((x+dx,d+r*sqrt(max(.02,1-v*v))-.85+2.4*f,z+offset*f*f,max(.4,w*(.21+rnd.uniform(-.03,.02))*wt),max(.2,3.3*wt),a-9*v))
   ribbon('Satin_layer_'+label+str(k),path(lock),silk,3*k+sign,steps=40,n=12)
  for k in range(6):
   u=[-.95,.95,-.55,.24,.61,-.15][k];ph=rnd.random()*tau;dz=rnd.uniform(-16,22)
   edge=[(x+u*w+sin(j*.7+ph)*3,d+sqrt(1-u*u)*r+2+sin(j*.45)*2,z+j/12*dz,max(1,w*.19),1,a) for j,(x,d,z,w,r,a) in enumerate(main)]
   ribbon('Loose_ends_'+label+str(k),path(edge),fine,ph,n=8,steps=32)
  # Cloth gather, wrinkled at the elastic.
  band=[]
  for j in range(11):
   row=[];q=j/10
   for a in np.arange(64)*tau/64:
    fl=1+(.13*sin(8*a+.6)+.046*cos(15*a))*(.3+abs(q-.5)*1.4)
    row.append(pt(sign*(71+fl*19*sin(a)), -15+fl*17*cos(a)-q*6,32+q*14+1.4*sin(a*5)))
   band.append(row)
  grid('Oat_gather_'+label,band,tie,wrap=True,flip=sign<0)
  # Curtain. Banks border a translucent split, leaving the full inner eyelid clear.
  curtain=[(3,34,225,5,2,10),(14,62,212,16,4,-4),(27,81,188,24,6,-15),(43,86,157,24,7,-23),(58,78,127,18,8,-30),(69,64,100,13,6,-34),(73,52,73,6,3,-44),(69,44,52,1,.3,-47)]
  ribbon('Curtain_'+label,path(curtain),silk,sign*2,steps=48,n=28)
  ribbon('Temple_'+label,path([(44,29,208,11,5,0),(68,54,179,18,10,-30),(79,51,145,17,10,-43),(84,42,113,15,11,-54),(81,33,83,9,6,-65),(74,30,54,4,1,-60),(68,34,35,.25,.12,-40)]),silk,sign)
  for k in range(8):
   q=k/7;dz=rnd.uniform(-8,8);shift=sign*1.8
   seq=[(2+9*q,52,218,5,1,0),(6+20*q,80,190,9,1,-1),(10+32*q,94-3*q,163,10,2,-10),(19+34*q+shift,96-9*q,138-10*q,9,2,-22),(31+33*q,90-13*q,119-17*q,6,1,-23),(45+26*q,82-16*q,101-31*q+dz,3,.6,-39),(52+20*q,74-23*q,90-34*q+dz,.4,.1,-42)]
   ribbon('Brow_fan_'+label+str(k),path(seq),fine,sign+k,steps=32,n=9)
  for k in range(4):
   q=rnd.random();ribbon('Temple_wisp_'+label+str(k),path([(63,54,157,5,2,-25),(80,52,121,6,2,-54),(82+q*7,47,86,5,2,-31),(80+q*8,36,51,4,1,-14),(67+q*17,42,19+18*q,1,.4,2)]),fine,k,n=9)
  # Distinct growth direction in the rear, swept from occiput to each tie.
  for k in range(5):
   q=k/4
   seq=[(6+22*q,-45,213,4,1,0),(15+37*q,-81+19*q,182,14,3,12),(18+51*q,-103+33*q,135,16,4,28),(24+55*q,-102+39*q,96,16,4,28),(36+37*q,-90+48*q,65,14,5,22),(53+18*q,-62+29*q,49,12,5,24),(70,-20,38,7,2,8)]
   ribbon('Nape_flow_'+label+str(k),path(seq),silk,3*q,back=True,n=16)
 for k in range(4):
  x=-5+k*2;end=[112,95,87,104][k]
  ribbon('Part_wisp'+str(k),[(x,67,203,2,.5,0),(x-3,87,177,4,.8,0),(x-1,94,143,3,.8,0),(x+4,93,116,2,.6,0),(x+7,89,end,.6,.3,0)],fine,k,n=9)
