// Signed-distance sculpting kernel. gcc -O3 -march=native -ffast-math -shared -fPIC -o sdf.so sdf.c -lm
#include <math.h>
#include <stdlib.h>
#include <string.h>
typedef struct { int type, op, mirror, nd; float k, R[9], T[3], p[12], clip[2][4]; int nclip, off; } Prim;
typedef struct { int start, count, mat, bone; float k, rough, freq, bc[3], br; } Part;
static inline float cl(float x,float a,float b){return x<a?a:x>b?b:x;}
static inline float smin(float a,float b,float k){ if(k<=1e-6f) return a<b?a:b; float h=fmaxf(k-fabsf(a-b),0)/k; return fminf(a,b)-h*h*k*0.25f; }
static float hash(int x,int y,int z){ unsigned n=x*374761393u+y*668265263u+z*2147483647u; n=(n^(n>>13))*1274126177u; n^=n>>16; return (n&0xffffff)/(float)0xffffff; }
static float vnoise(float x,float y,float z){ int i=floorf(x),j=floorf(y),k=floorf(z); float u=x-i,v=y-j,w=z-k; u=u*u*(3-2*u);v=v*v*(3-2*v);w=w*w*(3-2*w);
 float r=0; for(int a=0;a<2;a++)for(int b=0;b<2;b++)for(int c=0;c<2;c++) r+=hash(i+a,j+b,k+c)*(a?u:1-u)*(b?v:1-v)*(c?w:1-w); return r; }
static float fbm(float x,float y,float z){ return vnoise(x,y,z)*0.55f+vnoise(x*2.1f+7,y*2.1f,z*2.1f)*0.3f+vnoise(x*4.3f,y*4.3f+3,z*4.3f)*0.15f-0.5f; }
static float polysd(const float*v,int n,float x,float y){
 float d=1e9f,s=1; for(int i=0,j=n-1;i<n;j=i,i++){ float ex=v[2*j]-v[2*i],ey=v[2*j+1]-v[2*i+1],wx=x-v[2*i],wy=y-v[2*i+1];
  float t=cl((wx*ex+wy*ey)/(ex*ex+ey*ey+1e-12f),0,1); float bx=wx-ex*t,by=wy-ey*t; d=fminf(d,bx*bx+by*by);
  int c1=y>=v[2*i+1],c2=y<v[2*j+1],c3=ex*wy>ey*wx; if((c1&&c2&&c3)||(!c1&&!c2&&!c3)) s=-s; } return s*sqrtf(d); }
static float prim(const Prim*P,const float*D,float x,float y,float z){
 if(P->mirror) x=-x;
 x-=P->T[0];y-=P->T[1];z-=P->T[2]; const float*R=P->R,*p=P->p;
 float X=R[0]*x+R[3]*y+R[6]*z,Y=R[1]*x+R[4]*y+R[7]*z,Z=R[2]*x+R[5]*y+R[8]*z, d=1e9f;
 switch(P->type){
 case 0:{ // tapered capsule along +Y: r1 r2 h, flatten z
  float zz=Z/p[3]; float q=sqrtf(X*X+zz*zz),b=(p[0]-p[1])/p[2]; b=cl(b,-.99f,.99f); float a=sqrtf(1-b*b),k=-b*q+a*Y;
  d = k<0? sqrtf(q*q+Y*Y)-p[0] : k>a*p[2]? sqrtf(q*q+(Y-p[2])*(Y-p[2]))-p[1] : q*a+Y*b-p[0]; d*=fminf(1,p[3]); break; }
 case 1:{ float a=X/p[0],b=Y/p[1],c=Z/p[2]; float k0=sqrtf(a*a+b*b+c*c); a/=p[0];b/=p[1];c/=p[2]; float k1=sqrtf(a*a+b*b+c*c)+1e-9f; d= k0<1e-4f? -fminf(p[0],fminf(p[1],p[2])) : k0*(k0-1)/k1;
  if(p[3]>0) d=fabsf(d)-p[3]; break; }
 case 2:{ float a=fabsf(X)-p[0]+p[3],b=fabsf(Y)-p[1]+p[3],c=fabsf(Z)-p[2]+p[3]; float A=fmaxf(a,0),B=fmaxf(b,0),C=fmaxf(c,0); d=sqrtf(A*A+B*B+C*C)+fminf(fmaxf(a,fmaxf(b,c)),0)-p[3]; break; }
 case 3:{ // elliptical torus around Y: rx rz tube tubeY
  float a=X/p[0],c=Z/p[1]; float k0=sqrtf(a*a+c*c)+1e-6f; float k1=sqrtf(a*a/(p[0]*p[0])+c*c/(p[1]*p[1]))+1e-6f; float q=k0*(k0-1)/k1; float yy=Y*p[2]/p[3]; d=(sqrtf(q*q+yy*yy)-p[2])*fminf(1,p[3]/p[2]); break; }
 case 4:{ // loft along Y. stations: y rx rz ox oz fold ; p: folds, phase, shell, power, twist
  const float*s=D+P->off; int n=P->nd; float y0=s[0],y1=s[6*(n-1)]; float yc=cl(Y,y0,y1); int i=0; while(i<n-2&&yc>s[6*(i+1)]) i++;
  const float*a=s+6*i,*b=a+6; float t=(yc-a[0])/(b[0]-a[0]+1e-9f);
  float v[5]; for(int q=0;q<5;q++){ float m0=i>0?(b[q+1]-a[q+1-6])/(b[0]-a[-6]+1e-9f)*(b[0]-a[0]):(b[q+1]-a[q+1]); float m1=i<n-2?(b[q+1+6]-a[q+1])/(b[6]-a[0]+1e-9f)*(b[0]-a[0]):(b[q+1]-a[q+1]);
   float t2=t*t,t3=t2*t; v[q]=(2*t3-3*t2+1)*a[q+1]+(t3-2*t2+t)*m0+(-2*t3+3*t2)*b[q+1]+(t3-t2)*m1; }
  float rx=fmaxf(v[0],1e-3f),rz=fmaxf(v[1],1e-3f); float xx=X-v[2],zz=Z-v[3];
  if(p[0]>0&&v[4]>1e-5f){ float th=atan2f(xx/rx,zz/rz)+p[4]*yc; float w=sinf(p[0]*th+p[1]); float w2=sinf(p[0]*0.37f*th+p[1]*2.3f+yc*3); w=1-2*fabsf(w*0.5f+0.0f); float f=v[4]*(w*0.75f+w2*0.35f); float m=fminf(rx,rz); rx*=1+f/m; rz*=1+f/m; }
  float e=p[3]>0?p[3]:2; float ax=fabsf(xx)/rx,az=fabsf(zz)/rz; float k0,k1;
  if(e==2){ k0=sqrtf(ax*ax+az*az); k1=sqrtf(ax*ax/(rx*rx)+az*az/(rz*rz))+1e-9f; d=k0<1e-4f?-fminf(rx,rz):k0*(k0-1)/k1; }
  else { k0=powf(powf(ax,e)+powf(az,e),1/e); d=(k0-1)*fminf(rx,rz); }
  if(p[2]>0) d=fabsf(d+p[2])-p[2];
  float dy=fabsf(Y-(y0+y1)*0.5f)-(y1-y0)*0.5f; float q0=fmaxf(d,0),q1=fmaxf(dy,0); d= dy>0||d>0? sqrtf(q0*q0+q1*q1) : fmaxf(d,dy); d*=0.8f; break; }
 case 6:{ // sampled volume: nx ny nz h, scale; data = origin3 then samples
  const float*o=D+P->off; int nx=p[0],ny=p[1],nz=p[2]; float h=p[3],sc=p[4]; const float*g=o+3;
  float u=(X/sc-o[0])/h,v=(Y/sc-o[1])/h,w=(Z/sc-o[2])/h; float cu=cl(u,0,nx-1.001f),cv=cl(v,0,ny-1.001f),cw=cl(w,0,nz-1.001f);
  int a=cu,b=cv,c=cw; float fu=cu-a,fv=cv-b,fw=cw-c,r=0; for(int q=0;q<8;q++) r+=g[((a+(q&1))*ny+b+((q>>1)&1))*nz+c+(q>>2)]*((q&1)?fu:1-fu)*(((q>>1)&1)?fv:1-fv)*((q>>2)?fw:1-fw);
  float e=sqrtf((u-cu)*(u-cu)+(v-cv)*(v-cv)+(w-cw)*(w-cw))*h; if(e>0) r=fmaxf(r,0)+e; d=r*sc; break; }
 case 5:{ // extruded polygon in XY, half thickness p0, round p1, blade edge width p2, dome p3
  float q=polysd(D+P->off,P->nd,X,Y); float t=p[0]; if(p[2]>0) t*=cl(-q/p[2],0.06f,1); if(p[3]!=0) Z-=p[3]*(X*X+Y*Y*p[4]);
  float a=q+p[1],b=fabsf(Z)-t+p[1]; float A=fmaxf(a,0),B=fmaxf(b,0); d=sqrtf(A*A+B*B)+fminf(fmaxf(a,b),0)-p[1]; if(p[2]>0||p[3]!=0) d*=0.8f; break; }
 }
 for(int i=0;i<P->nclip;i++){ const float*c=P->clip[i]; float e=c[0]*X+c[1]*Y+c[2]*Z-c[3]; d=fmaxf(d,e); }
 return d; }
static float partd(const Part*A,const Prim*P,const float*D,float x,float y,float z){
 float d=1e9f; for(int i=A->start;i<A->start+A->count;i++){ float e=prim(P+i,D,x,y,z); if(P[i].op==0) d=smin(d,e,P[i].k); else if(P[i].op==1) d=-smin(-d,e,P[i].k); else d=-smin(-d,-e,P[i].k); }
 if(A->rough>0&&d<A->rough*2) d+=A->rough*fbm(x*A->freq,y*A->freq,z*A->freq)*2; return d; }
static inline float bound(const Part*A,float x,float y,float z){ x-=A->bc[0];y-=A->bc[1];z-=A->bc[2]; return sqrtf(x*x+y*y+z*z)-A->br; }
void eval(const Part*A,int na,const Prim*P,const float*D,const float*pts,int n,float*out,int*idx){
 for(int i=0;i<n;i++){ float x=pts[3*i],y=pts[3*i+1],z=pts[3*i+2],d=1e9f,best=1e9f; int b=0;
  for(int a=0;a<na;a++){ if(bound(A+a,x,y,z)>d+0.05f) continue; float e=partd(A+a,P,D,x,y,z); if(e<best){best=e;b=a;} d=smin(d,e,A[a].k);} out[i]=d; if(idx) idx[i]=b; } }
void bones(const Part*A,int na,const Prim*P,const float*D,const float*pts,int n,int nb,float*out){
 for(int i=0;i<n;i++){ float*o=out+i*nb; for(int b=0;b<nb;b++)o[b]=1e3f; for(int a=0;a<na;a++){ if(bound(A+a,pts[3*i],pts[3*i+1],pts[3*i+2])>0.15f) continue; float e=partd(A+a,P,D,pts[3*i],pts[3*i+1],pts[3*i+2]); if(e<o[A[a].bone])o[A[a].bone]=e; } } }
void grid(const Part*A,int na,const Prim*P,const float*D,const float*org,float h,int nx,int ny,int nz,float*out){
 const int B=8; int*act=malloc(na*sizeof(int)); float half=h*B*0.5f,diag=half*1.7321f;
 for(int bx=0;bx<nx;bx+=B)for(int by=0;by<ny;by+=B)for(int bz=0;bz<nz;bz+=B){
  float cx=org[0]+bx*h+half,cy=org[1]+by*h+half,cz=org[2]+bz*h+half; int m=0; float mn=1e9f; 
  for(int a=0;a<na;a++){ if(bound(A+a,cx,cy,cz)>diag*1.5f+0.03f) continue; float e=partd(A+a,P,D,cx,cy,cz); if(e<diag*1.6f+0.03f) act[m++]=a; mn=fminf(mn,e);} 
  for(int i=bx;i<bx+B&&i<nx;i++)for(int j=by;j<by+B&&j<ny;j++)for(int k=bz;k<bz+B&&k<nz;k++){ float d=diag; if(m){ d=1e9f; float x=org[0]+i*h,y=org[1]+j*h,z=org[2]+k*h; for(int a=0;a<m;a++) d=smin(d,partd(A+act[a],P,D,x,y,z),A[act[a]].k);} out[((size_t)i*ny+j)*nz+k]=d; } }
 free(act); }
