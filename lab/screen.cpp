#include <cmath>
#include <algorithm>
#include <cstdint>
using namespace std;
namespace {
struct Vertex {double x,y,z;};
constexpr double nearD=.25;
// Clip in camera coordinates. A road often has a corner behind the camera.
inline int clipNear(const Vertex *in,Vertex *out){
 int n=0;Vertex a=in[2];
 for(int i=0;i<3;i++){
  Vertex b=in[i];
  if((a.z>=nearD)!=(b.z>=nearD)){
   double t=(nearD-a.z)/(b.z-a.z);
   out[n++]={a.x+t*(b.x-a.x),a.y+t*(b.y-a.y),nearD};
  }
  if(b.z>=nearD)out[n++]=b;
  a=b;
 }
 return n;
}
// Scan along triangle spans instead of iterating over the whole bounding box.
inline void triangle(Vertex p,Vertex q,Vertex r,float *depth,int W,int H,unsigned char*rgb,int col){
 if(p.y>q.y)swap(p,q);if(q.y>r.y)swap(q,r);if(p.y>q.y)swap(p,q);
 int y0=max(0,int(ceil(p.y-.5))),y1=min(H-1,int(floor(r.y-.5)));
 if(y0>y1||max({p.x,q.x,r.x})<.5||min({p.x,q.x,r.x})>W-.5)return;
 const double area=(q.x-p.x)*(r.y-p.y)-(q.y-p.y)*(r.x-p.x);
 if(abs(area)<1e-10||r.y<=p.y)return;
 const double dzdx=((q.z-p.z)*(r.y-p.y)-(q.y-p.y)*(r.z-p.z))/area;
 const double dzdy=((q.x-p.x)*(r.z-p.z)-(q.z-p.z)*(r.x-p.x))/area;
 const double dx=(r.x-p.x)/(r.y-p.y),du=q.y>p.y?(q.x-p.x)/(q.y-p.y):0,dv=r.y>q.y?(r.x-q.x)/(r.y-q.y):0;
 for(int j=y0;j<=y1;++j){
  const double yy=j+.5;
  double x0=p.x+(yy-p.y)*dx,x1=yy<q.y?p.x+(yy-p.y)*du:q.x+(yy-q.y)*dv;
  if(x1<x0)swap(x0,x1);
  int left=max(0,int(ceil(x0-.5000001))),right=min(W-1,int(floor(x1-.4999999)));
  double iz=p.z+(left+.5-p.x)*dzdx+(yy-p.y)*dzdy;
  int k=j*W+left;
  for(int i=left;i<=right;++i,++k,iz+=dzdx){
   if(iz<=depth[k])continue;depth[k]=float(iz);
   if(rgb){rgb[3*k]=col&255;rgb[3*k+1]=(col>>8)&255;rgb[3*k+2]=(col>>16)&255;}
  }
 }
}
}
extern "C" void raster(const float*geo,int n,const float*R,float*depth,int W,int H,unsigned char*rgb,const float*){
 const double F=R[12]*W/800.,fw=W*.5/F,fh=H*.5/F;
 for(int t=0;t<n;t++){
  const float*tri=geo+t*10;Vertex cam[3],trim[4];int nFront=0;
  for(int i=0;i<3;i++){
   const float*v=tri+3*i;
   cam[i]={v[0]*R[0]+v[1]*R[1]+v[2]*R[2]+R[9],v[0]*R[3]+v[1]*R[4]+v[2]*R[5]+R[10],v[0]*R[6]+v[1]*R[7]+v[2]*R[8]+R[11]};
   nFront+=cam[i].z>=nearD;
  }
  if(!nFront)continue;
  if((cam[0].x>fw*cam[0].z&&cam[1].x>fw*cam[1].z&&cam[2].x>fw*cam[2].z)||
     (cam[0].x< -fw*cam[0].z&&cam[1].x< -fw*cam[1].z&&cam[2].x< -fw*cam[2].z)||
     (cam[0].y>fh*cam[0].z&&cam[1].y>fh*cam[1].z&&cam[2].y>fh*cam[2].z)||
     (cam[0].y< -fh*cam[0].z&&cam[1].y< -fh*cam[1].z&&cam[2].y< -fh*cam[2].z))continue;
  int count=nFront==3?3:clipNear(cam,trim);Vertex*poly=nFront==3?cam:trim;
  for(int i=0;i<count;i++){Vertex &v=poly[i];v.z=1./v.z;v.x=v.x*F*v.z+W*.5;v.y=v.y*F*v.z+H*.5;}
  for(int j=1;j+1<count;j++)triangle(poly[0],poly[j],poly[j+1],depth,W,H,rgb,int(tri[9]));
 }
}
