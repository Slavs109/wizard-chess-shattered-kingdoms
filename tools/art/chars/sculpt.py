"""Sculpting toolkit: describe a statue as parts made of distance-field primitives."""
import ctypes, os, subprocess, numpy as np
HERE=os.path.dirname(os.path.abspath(__file__))
SO='/tmp/wc_sdf.so'
for _n in ('eval','bones','grid'): pass
if not os.path.exists(SO) or os.path.getmtime(SO)<os.path.getmtime(HERE+'/sdf.c'):
    subprocess.check_call(['gcc','-O3','-march=native','-ffast-math','-shared','-fPIC','-o',SO,HERE+'/sdf.c','-lm'])
lib=ctypes.CDLL(SO)
f,i=ctypes.c_float,ctypes.c_int
class CPrim(ctypes.Structure): _fields_=[('type',i),('op',i),('mirror',i),('nd',i),('k',f),('R',f*9),('T',f*3),('p',f*12),('clip',(f*4)*2),('nclip',i),('off',i)]
class CPart(ctypes.Structure): _fields_=[('start',i),('count',i),('mat',i),('bone',i),('k',f),('rough',f),('freq',f),('bc',f*3),('br',f)]
STONE,TRIM,CLOTH,GLOW,DARK=range(5)

def rot(x=0,y=0,z=0):
    x,y,z=np.radians([x,y,z]); c,s=np.cos,np.sin
    X=np.array([[1,0,0],[0,c(x),-s(x)],[0,s(x),c(x)]]);Y=np.array([[c(y),0,s(y)],[0,1,0],[-s(y),0,c(y)]]);Z=np.array([[c(z),-s(z),0],[s(z),c(z),0],[0,0,1]])
    return Y@X@Z
def align(a,b,fwd=(0,0,1)):
    """Rotation taking +Y to a->b, keeping +Z near fwd."""
    a,b=np.array(a,float),np.array(b,float); y=(b-a)/np.linalg.norm(b-a); z=np.array(fwd,float); z-=y*z.dot(y)
    if np.linalg.norm(z)<1e-3: z=np.array([1.,0,0]); z-=y*z.dot(y)
    z/=np.linalg.norm(z); return np.stack([np.cross(y,z),y,z],1)

class Prim:
    def __init__(s,type,p,at=(0,0,0),R=None,k=0.0,op=0,data=None,nd=0,clip=(),r=1.0):
        s.type,s.p,s.at,s.R,s.k,s.op,s.data,s.nd,s.clip,s.r=type,list(p),np.array(at,float),np.eye(3) if R is None else R,k,op,data,nd,list(clip),r
def cap(a,b,r1,r2,k=0.02,flat=1.0,fwd=(0,0,1),**w):
    h=np.linalg.norm(np.subtract(b,a)); return Prim(0,[r1,r2,h,flat],a,align(a,b,fwd),k,r=h+max(r1,r2),**w)
def ell(c,r,R=None,k=0.02,shell=0,**w): return Prim(1,[*r,shell],c,R,k,r=max(r)+shell,**w)
def box(c,h,R=None,round=0.01,k=0.005,**w): return Prim(2,[*h,round],c,R,k,r=np.linalg.norm(h),**w)
def ring(c,rx,rz,t,ty=None,R=None,k=0.004,**w): return Prim(3,[rx,rz,t,ty or t],c,R,k,r=max(rx,rz)+max(t,ty or t),**w)
def loft(st,at=(0,0,0),R=None,k=0.01,folds=0,phase=0,shell=0,power=2,twist=0,**w):
    d=[]
    for q in st: q=list(q)+[0]*(6-len(q)); d+=q
    st=np.array(d).reshape(-1,6); r=np.max(np.sqrt(st[:,0]**2+(np.maximum(st[:,1],st[:,2])+np.abs(st[:,3])+np.abs(st[:,4])+st[:,5]*1.5)**2))
    return Prim(4,[folds,phase,shell,power,twist],at,R,k,data=st.ravel(),nd=len(st),r=r,**w)
def poly(pts,t,at=(0,0,0),R=None,round=0.004,edge=0,dome=0,domey=1,k=0.004,**w):
    p=np.array(pts,float); return Prim(5,[t,round,edge,dome,domey],at,R,k,data=p.ravel(),nd=len(p),r=np.max(np.linalg.norm(p,axis=1))+t+abs(dome)*np.max((p**2).sum(1)),**w)

_H=None
def head(name,at,scale=1.0,R=None,k=0.01,**w):
    global _H
    if _H is None: _H=np.load(HERE+'/heads.npz')
    v=_H[name];o=_H[name+'_o']; return Prim(6,[*v.shape,o[3],scale],at,R,k,data=np.concatenate([o[:3],v.ravel()]),nd=0,r=0.34*scale,**w)

class Statue:
    def __init__(s,bones): s.bones=bones; s.names=list(bones); s.parts=[]; s.off=np.zeros(3); s.offs=[]
    def add(s,bone,mat,prims,k=0.006,rough=0,freq=22,both=False,tag=None):
        prims=prims if isinstance(prims,list) else [prims]; s.offs+=[s.off.copy()]*(2 if both else 1)
        s.parts.append((bone,mat,prims,k,rough,freq,False,tag))
        if both: s.parts.append((bone.replace('.L','.R'),mat,prims,k,rough,freq,True,tag))
    def compile(s):
        P,A,D=[],[],[]; n_d=0
        for (bone,mat,prims,k,rough,freq,mir,tag),off in zip(s.parts,s.offs):
            c=CPart(len(P),len(prims),mat,s.names.index(bone),k,rough,freq)
            pos=[q for q in prims if q.op==0]
            if pos:
                lo=np.min([q.at-q.r for q in pos],0);hi=np.max([q.at+q.r for q in pos],0)
                cen=(lo+hi)/2; br=max(np.linalg.norm(q.at-cen)+q.r for q in pos)+rough
            cen=cen*np.array([-1 if mir else 1,1,1])+off; c.bc=(f*3)(*cen); c.br=br
            for q in prims:
                x=CPrim(q.type,q.op,int(mir),q.nd,q.k); x.R=(f*9)(*q.R.ravel()); x.T=(f*3)(*(q.at+off)); x.p=(f*12)(*(list(q.p)+[0]*(12-len(q.p))))
                x.nclip=len(q.clip); 
                for n,cc in enumerate(q.clip): x.clip[n]=(f*4)(*cc)
                x.off=n_d; 
                if q.data is not None: D.append(np.asarray(q.data,np.float32)); n_d+=len(q.data)
                P.append(x)
            A.append(c)
        s.P=(CPrim*len(P))(*P); s.A=(CPart*len(A))(*A); s._d=np.concatenate(D+[np.zeros(1,np.float32)]); s.D=s._d.ctypes.data_as(ctypes.c_void_p); s.mats=np.array([p[1] for p in s.parts]); return s
    def bounds(s):
        lo=np.min([np.array(a.bc)-a.br for a in s.A],0);hi=np.max([np.array(a.bc)+a.br for a in s.A],0); return lo,hi
    def eval(s,pts,parts=False):
        pts=np.ascontiguousarray(pts,np.float32); n=len(pts); d=np.empty(n,np.float32); ix=np.empty(n,np.int32)
        lib.eval(s.A,len(s.A),s.P,s.D,pts.ctypes.data_as(ctypes.c_void_p),n,d.ctypes.data_as(ctypes.c_void_p),ix.ctypes.data_as(ctypes.c_void_p)); return (d,ix) if parts else d
    def normal(s,pts,e=0.0025):
        g=np.zeros((len(pts),3),np.float32)
        for a in range(3):
            o=np.zeros(3,np.float32);o[a]=e; g[:,a]=s.eval(pts+o)-s.eval(pts-o)
        return g/(np.linalg.norm(g,axis=1,keepdims=True)+1e-9)
    def bone_dist(s,pts):
        pts=np.ascontiguousarray(pts,np.float32); o=np.empty((len(pts),len(s.names)),np.float32)
        lib.bones(s.A,len(s.A),s.P,s.D,pts.ctypes.data_as(ctypes.c_void_p),len(pts),len(s.names),o.ctypes.data_as(ctypes.c_void_p)); return o
    def mesh(s,h):
        from skimage.measure import marching_cubes
        from scipy import ndimage
        lo,hi=s.bounds(); lo=lo-0.02;hi=hi+0.02
        # coarse pass to tighten bounds
        def run(lo,hi,h):
            n=np.maximum(np.ceil((hi-lo)/h).astype(int)+1,4); g=np.empty(tuple(n),np.float32)
            lib.grid(s.A,len(s.A),s.P,s.D,(f*3)(*lo),f(h),int(n[0]),int(n[1]),int(n[2]),g.ctypes.data_as(ctypes.c_void_p)); return g
        c=0.03; g=run(lo,hi,c); w=np.argwhere(g<c*1.2); hi=lo+(w.max(0)+1)*c; lo=lo+(w.min(0)-1)*c
        g=run(lo,hi,h)
        # keep connected pieces that matter: drop specks
        lab,n=ndimage.label(g<0); 
        if n>1:
            sz=ndimage.sum_labels(np.ones_like(g),lab,range(1,n+1)); 
            for q in range(1,n+1):
                if sz[q-1]<400: g[lab==q]=h
        v,t,_,_=marching_cubes(g,0.0,spacing=(h,h,h)); return (v+lo).astype(np.float32),t.astype(np.int32)
