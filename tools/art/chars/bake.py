"""Statue -> game mesh + baked maps + skin weights + fracture pieces, cached as .npz. python3 bake.py legion_king [...]"""
import sys,os,time; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
import bpy, bmesh, legion, undead, horse
from PIL import Image
from scipy import ndimage
ROOT=os.path.abspath(HERE+'/../../..'); CACHE=os.environ.get('WC_CACHE','/home/claude/cache'); os.makedirs(CACHE,exist_ok=True)
TRIS=dict(pawn=5200,rook=7600,bishop=7000,queen=8000,king=8600,knight=11500)
def get(n):
    a,c=n.split('_'); 
    if c=='knight': s,J=getattr(horse,n)()
    else: s,J=getattr({'legion':legion,'undead':undead}[a],c)()
    s.compile(); return s,J
def parent(n):
    base=n[:-2] if n.endswith(('.L','.R')) else n; side=n[len(base):]; p=(horse.HP if n.startswith('h_') else PARENT).get(base)
    if p is None: return None
    return p+side if p in('upper_arm','forearm','thigh','shin','h_fu','h_fl','h_bu','h_bm','h_bl') else p
def par(names,n):
    if n=='hips' and 'h_body' in names: return 'h_body'
    return parent(n)
def to_bpy(v,f,name):
    m=bpy.data.meshes.new(name); m.from_pydata(v.tolist() if len(v)<50000 else v,[],f.tolist() if len(f)<100000 else f) if len(v)<50000 else fast(m,v,f)
    o=bpy.data.objects.new(name,m); bpy.context.scene.collection.objects.link(o); return o
def fast(m,v,f):
    m.vertices.add(len(v)); m.vertices.foreach_set('co',v.astype(np.float32).ravel()); m.loops.add(len(f)*3); m.loops.foreach_set('vertex_index',f.astype(np.int32).ravel()); m.polygons.add(len(f)); m.polygons.foreach_set('loop_start',np.arange(0,len(f)*3,3,dtype=np.int32)); m.update(calc_edges=True); m.validate()
def decimate(v,f,n):
    o=to_bpy(v,f,'d'); md=o.modifiers.new('d','DECIMATE'); md.ratio=min(1,n/len(f)); md.use_collapse_triangulate=True
    e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); e.calc_loop_triangles()
    V_=np.empty(len(e.vertices)*3,np.float32); e.vertices.foreach_get('co',V_); T=np.empty(len(e.loop_triangles)*3,np.int32); e.loop_triangles.foreach_get('vertices',T); bpy.data.objects.remove(o); return V_.reshape(-1,3),T.reshape(-1,3)
def clean(v,f):
    a=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1); f=f[a>1e-9]; u,i=np.unique(f,return_inverse=True); return v[u],i.reshape(-1,3).astype(np.int32)
def snap(s,v,lim=.012):
    d=s.eval(v); return (v-s.normal(v)*np.clip(d,-lim,lim)[:,None]).astype(np.float32)
def boxuv(p,n,sc=1.6):
    a=np.abs(n); k=a.argmax(1); return np.where((k==0)[:,None],np.stack([p[:,2]*np.sign(n[:,0]),-p[:,1]],1),np.where((k==1)[:,None],p[:,[0,2]],np.stack([p[:,0]*-np.sign(n[:,2]),-p[:,1]],1)))*sc
def ao(s,p,n,scale=1.0):
    r=np.zeros(len(p),np.float32); t=np.cross(n,np.where(np.abs(n[:,1:2])<.9,[[0,1,0]],[[1,0,0]])); t/=np.linalg.norm(t,axis=1,keepdims=True)+1e-9; b=np.cross(n,t); dirs=[(0,0,1)]+[(math.cos(a)*.82,math.sin(a)*.82,.57) for a in np.arange(6)*math.pi/3]
    for x,y,z in dirs:
        d=t*x+b*y+n*z; m=np.ones(len(p),np.float32)
        for q in(.018,.045,.1,.2): m=np.minimum(m,np.clip(s.eval(p+n*.003+d*q*scale)/(q*scale*.55),0,1)*.75+.25*(q>.1)+0*m) if q<.2 else np.minimum(m,np.clip(s.eval(p+n*.003+d*q*scale)/(q*scale*.4),0,1)*.6+.4)
        r+=m*(1.4 if z==1 else 1)
    return r/(len(dirs)+.4)
def cull(s,v,f):
    """drop faces nobody can ever see: every sample direction is blocked"""
    n=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-12; c=v[f].mean(1).astype(np.float32); rng=np.random.default_rng(1); D=rng.normal(size=(48,3)); D/=np.linalg.norm(D,axis=1,keepdims=True); vis=np.zeros(len(f),bool)
    for d in D:
        i=np.where(((n@d)>.05)&~vis)[0]; p=c[i]+n[i]*.004; t=np.full(len(i),.004); alive=np.ones(len(i),bool)
        for _ in range(60):
            q=np.where(alive&(t<1.2))[0]
            if not len(q): break
            e=s.eval(p[q]+d*t[q,None]); alive[q[e<.0008]]=False; t[q]+=np.maximum(e,.003)
        vis[i[alive]]=True
    return clean(v,f[vis])
def smooth(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def skin(s,v):
    N=s.names; d=s.bone_dist(v); _,part=s.eval(v,True); b0=np.array([N.index(p[0]) for p in s.parts])[part]
    P=[N.index(par(N,n)) if par(N,n) in N else -1 for n in N]
    ok=np.zeros((len(N),len(N)),bool)
    for a in range(len(N)):
        ok[a,a]=True
        if P[a]>=0: ok[a,P[a]]=ok[P[a],a]=True
        for b in range(len(N)):
            if P[b]==P[a]>=0: ok[a,b]=True
    dm=d[np.arange(len(v)),b0][:,None]; w=np.exp(-np.maximum(d-dm,0)/.011)*ok[b0]*((d-dm)<.06)
    tags=[p[7] for p in s.parts]; offs=np.array([o[1] for o in s.offs])
    def put(m,rows): 
        w[m]=0
        for bn,val in rows: w[m,N.index(bn)]=val[m]
    x=v[:,0]; y=v[:,1]-offs[part]
    tg=np.array([{'cape':1,'skirt':2,'robe':3,'paul':4,'tower':5}.get(t,0) for t in tags])[part]
    m=tg==1
    if m.any():
        a=smooth(1.46,1.2,y);b=smooth(1.15,.8,y);c=smooth(.75,.3,y); put(m,[('chest',1-a),('cape1',a*(1-b)),('cape2',a*b*(1-c)),('cape3',a*b*c)])
    for t in(2,3):
        m=tg==t
        if m.any():
            dn=smooth(1.0,.55,y)*.8; sh=smooth(.55,.1,y)*.45; l=smooth(-.13,.13,x); up=smooth(1.05,1.16,y) if t==3 else 0*y; ch=smooth(1.14,1.3,y) if t==3 else 0*y; k=(1-up)
            put(m,[('hips',k*(1-dn)),('spine',up*(1-ch)),('chest',up*ch),('thigh.L',k*dn*l*(1-sh)),('thigh.R',k*dn*(1-l)*(1-sh)),('shin.L',k*dn*l*sh),('shin.R',k*dn*(1-l)*sh)])
    for t,q in((4,.4),(5,.72)):
        for sd in 'LR':
            m=(tg==t)&((x>0) if sd=='L' else (x<=0)); 
            if m.any(): put(m,[('chest',np.full(len(v),q)),('upper_arm.'+sd,np.full(len(v),1-q))])
    J4=np.argsort(-w,1)[:,:4]; W=np.take_along_axis(w,J4,1); W/=W.sum(1,keepdims=True); return J4,W
def unwrap(v,f,nv):
    """xatlas charts (MIT), then mikktspace tangents from Blender"""
    import xatlas
    at=xatlas.Atlas(); at.add_mesh(v,f.astype(np.uint32),nv.astype(np.float32)); co=xatlas.ChartOptions(); co.max_cost=9; co.normal_deviation_weight=1.0; co.roundness_weight=.02; co.straightness_weight=2; co.normal_seam_weight=1; co.max_iterations=2
    po=xatlas.PackOptions(); po.resolution=1024; po.padding=3; po.bilinear=True; po.create_image=False; at.generate(co,po); vm,ix,uv=at[0]
    if at.atlas_count>1: raise SystemExit('atlas overflow')
    uv=np.asarray(uv,np.float32)[ix.ravel()]; vi=vm[ix.ravel()].astype(np.int32); f2=vi.reshape(-1,3)
    m=bpy.data.meshes.new('u'); m.from_pydata(v.tolist(),[],f2.tolist()); m.uv_layers.new(name='UVMap'); m.uv_layers[0].data.foreach_set('uv',uv.ravel()); m.normals_split_custom_set_from_vertices(nv.tolist()); m.calc_tangents(uvmap='UVMap')
    L=len(m.loops); tn=np.empty(L*3,np.float32); m.loops.foreach_get('tangent',tn); sg=np.empty(L,np.float32); m.loops.foreach_get('bitangent_sign',sg); v2=np.empty(L,np.int32); m.loops.foreach_get('vertex_index',v2); assert (v2==vi).all()
    return vi,uv,np.c_[tn.reshape(-1,3),sg]
def raster(uv,tri,S):
    """per texel: triangle id and barycentrics"""
    T=np.full((S,S),-1,np.int32);B=np.zeros((S,S,3),np.float32); P=uv*S-.5
    for q,t in enumerate(tri):
        a,b,c=P[t]; x0,y0=np.floor(np.minimum(np.minimum(a,b),c)).astype(int)-1; x1,y1=np.ceil(np.maximum(np.maximum(a,b),c)).astype(int)+1; x0,y0=max(x0,0),max(y0,0);x1,y1=min(x1,S-1),min(y1,S-1)
        if x1<x0 or y1<y0: continue
        X,Y=np.meshgrid(np.arange(x0,x1+1),np.arange(y0,y1+1)); D=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(D)<1e-12: continue
        u=((b[0]-X)*(c[1]-Y)-(b[1]-Y)*(c[0]-X))/D; w=((c[0]-X)*(a[1]-Y)-(c[1]-Y)*(a[0]-X))/D; z=1-u-w; e=-.6/max(1,math.sqrt(abs(D))); m=(u>=e)&(w>=e)&(z>=e); inside=(u>=0)&(w>=0)&(z>=0)
        sub=T[y0:y1+1,x0:x1+1]; m&=(sub<0)|inside; sub[m]=q; B[y0:y1+1,x0:x1+1][m]=np.stack([u,w,z],-1)[m]
    return T,B
def outer(s,p,n,up=.016,down=.034):
    """first surface met coming from outside along the mesh normal, so thin plates never sample their inner side"""
    t=np.full(len(p),up,np.float32); d=s.eval(p+n*up); st=np.where(d<0)[0]
    for _ in range(4): # started inside something bulging out: back off
        if not len(st): break
        t[st]+=.008; d[st]=s.eval(p[st]+n[st]*t[st,None]); st=st[d[st]<0]
    run=np.ones(len(p),bool)
    for _ in range(26):
        i=np.where(run)[0]
        if not len(i): break
        d=s.eval(p[i]+n[i]*t[i,None]); t[i]-=np.maximum(d*.9,.0002); run[i]=(d>.0004)&(t[i]>-down)
    q=p+n*t[:,None]; bad=(s.eval(q)>.002)|(t<=-down); q[bad]=snap(s,snap(s,p[bad],.014),.006); return snap(s,q,.003)
def fill(img,mask):
    i=ndimage.distance_transform_edt(~mask,return_distances=False,return_indices=True); return img[tuple(i)]
def fracture(s,v,f,n,seed):
    lo,hi=v.min(0),v.max(0); rng=np.random.default_rng(seed); a=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1); c=v[f].mean(1)
    pts=[c[rng.choice(len(c),p=a/a.sum())]]; 
    cand=c[rng.choice(len(c),600,p=a/a.sum())]
    while len(pts)<n: d=np.min([np.linalg.norm(cand-p,axis=1) for p in pts],0); pts.append(cand[(d*rng.uniform(.7,1,len(cand))).argmax()])
    pts=np.array(pts)*[.8,1,.8]; out=[]
    for i in range(n):
        bm=bmesh.new(); vs=[bm.verts.new(q) for q in v]
        for t in f:
            try: bm.faces.new([vs[k] for k in t])
            except ValueError: pass
        for j in np.argsort(np.linalg.norm(pts-pts[i],axis=1))[1:]:
            mid=(pts[i]+pts[j])/2; no=pts[j]-pts[i]; g=bm.verts[:]+bm.edges[:]+bm.faces[:]
            if not bm.verts: break
            r=bmesh.ops.bisect_plane(bm,geom=g,dist=1e-5,plane_co=mid,plane_no=no,clear_outer=True)
            e=[q for q in r['geom_cut'] if isinstance(q,bmesh.types.BMEdge)]
            if e:
                try:
                    r=bmesh.ops.triangle_fill(bm,use_beauty=True,use_dissolve=False,edges=e)
                    for q in r['geom']:
                        if isinstance(q,bmesh.types.BMFace): q.material_index=1
                except Exception: pass
        if len(bm.faces)<8: bm.free(); continue
        bmesh.ops.triangulate(bm,faces=bm.faces[:]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bm.verts.index_update()
        V_=np.array([q.co[:] for q in bm.verts],np.float32); F_=np.array([[q.index for q in t.verts] for t in bm.faces]); M=np.array([t.material_index for t in bm.faces]); bm.free(); out.append((V_,F_,M))
    return out
def run(n):
    t0=time.time(); bpy.ops.wm.read_factory_settings(use_empty=True); s,J=get(n); cls=n.split('_')[1]
    hv,hf=s.mesh(.0062 if cls!='knight' else .0078); v,f=clean(*decimate(hv,hf,int(TRIS[cls]*1.3))); v=snap(s,v); v,f=clean(v,f); v,f=cull(s,v,f); nv=s.normal(v,.006)
    vi,uv,tan=unwrap(v,f,nv); nt=len(f); assert len(vi)==nt*3
    # split vertices on uv/tangent seams
    key=np.c_[vi,np.round(uv*8192),np.sign(tan[:,3])].astype(np.int64); _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel()
    P=v[vi[first]];N=nv[vi[first]];U=uv[first]
    T=np.zeros((len(first),3)); np.add.at(T,inv,tan[:,:3]); T-=N*(T*N).sum(1,keepdims=True); T/=np.linalg.norm(T,axis=1,keepdims=True)+1e-9; TT=np.c_[T,tan[first,3]]; tri=inv.reshape(-1,3)
    S=1024; tid,B=raster(U,tri,S); m=tid>=0; t=tri[tid[m]]; b=B[m][:,:,None]; p=(P[t]*b).sum(1);nn=(N[t]*b).sum(1);tt=(TT[t]*b).sum(1)
    nn/=np.linalg.norm(nn,axis=1,keepdims=True); p=outer(s,p.astype(np.float32),nn.astype(np.float32)); w=s.normal(p,.0022); bt=np.cross(nn,tt[:,:3])*tt[:,3:4]
    ts=np.stack([(w*tt[:,:3]).sum(1),(w*bt).sum(1),(w*nn).sum(1)],1); ts[:,2]=np.maximum(ts[:,2],.15); ts/=np.linalg.norm(ts,axis=1,keepdims=True)
    e=.007; curv=np.clip((s.eval(p+w*e*0)-s.eval(p-w*e)-e)/e*0,0,1)
    edge=np.clip(np.linalg.norm(s.normal(p,.009)-w,axis=1)*1.6,0,1)*np.clip((s.eval(p-w*.009)+.009)/.009*2.2,0,1)
    _,part=s.eval(p,True); mat=s.mats[part]; A=ao(s,p,w,1.25 if cls=='knight' else 1)
    nm=np.zeros((S,S,3),np.float32);nm[m]=np.c_[ts[:,0]*.5+.5,ts[:,1]*.5+.5,edge]; mk=np.zeros((S,S,4),np.float32); mk[m]=np.c_[A,(mat==TRIM)|(mat==GLOW),(mat==CLOTH)|(mat==GLOW),mat==DARK]
    nm=fill(nm,m);mk=fill(mk,m); os.makedirs(ROOT+'/assets/models/characters',exist_ok=True)
    # rows are v=0 at top in glTF, uv from Blender is bottom-up
    Image.fromarray((nm[::1]*255).round().astype(np.uint8)).save(f'{ROOT}/assets/models/characters/{n}_nrm.png',optimize=True); Image.fromarray((mk*255).round().astype(np.uint8)).save(f'{ROOT}/assets/models/characters/{n}_mask.png',optimize=True)
    J4,W=skin(s,P); fv,ff=clean(*decimate(hv,hf,2600)); ch=fracture(s,fv,ff,15 if cls!='knight' else 20,7)
    cd={}
    for q,(a,b_,c) in enumerate(ch):
        cn=np.zeros_like(a); fn=np.cross(a[b_[:,1]]-a[b_[:,0]],a[b_[:,2]]-a[b_[:,0]]); 
        # flat-split pieces: outside takes the sculpt normal, inside takes the face normal
        X=a[b_].reshape(-1,3); FN=np.repeat(fn/(np.linalg.norm(fn,axis=1,keepdims=True)+1e-12),3,0); M=np.repeat(c,3); sn=s.normal(X,.006); good=(sn*FN).sum(1)>.2; XN=np.where(((M==0)&good)[:,None],sn,FN); _,pt=s.eval(X,True); mt=s.mats[pt]; oa=np.where(M==0,ao(s,X,XN),.8); col=np.c_[oa,(M==0)&((mt==TRIM)|(mt==GLOW)),(M==0)&((mt==CLOTH)|(mt==GLOW)),(M==0)&(mt==DARK)]
        cd[f'c{q}_p']=X;cd[f'c{q}_n']=XN;cd[f'c{q}_c']=col.astype(np.float32);cd[f'c{q}_u']=boxuv(X,FN)
    np.savez_compressed(f'{CACHE}/{n}.npz',P=P,N=N,U=U,T=TT,F=tri,J=J4,W=W,U2=boxuv(P,N),names=np.array(s.names),joints=np.array([J[k] for k in s.names]),par=np.array([str(par(s.names,k)) for k in s.names]),chunks=len(ch),**cd)
    print(n,'charts-ok tris',len(tri),'verts',len(P),'cover',round(m.mean(),2),'chunks',len(ch),'chunk tris',sum(len(c[1]) for c in ch),round(time.time()-t0,1),'s',flush=True)
if __name__=='__main__':
    for n in(sys.argv[1:] or [a+'_'+c for a in('legion','undead') for c in TRIS]): run(n)
