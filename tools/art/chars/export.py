"""Cached bakes + clips -> assets/models/characters/*.glb and data/clips.json"""
import sys,os,json; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from glb import GLB; from anim import Rig; from moves import build
ROOT=os.path.abspath(os.path.dirname(os.path.abspath(__file__))+'/../../..'); CACHE=os.environ.get('WC_CACHE','/home/claude/cache')
SCALE=dict(pawn=.62,knight=.545,bishop=.70,rook=.72,queen=.70,king=.735)
def go(n):
    z=np.load(f'{CACHE}/{n}.npz'); army,cls=n.split('_'); k=SCALE[cls]; names=[str(q) for q in z['names']]; par=[str(q) for q in z['par']]; J=z['joints']; g=GLB(); m=g.material('statue'); inner=g.material('inner')
    P=z['P']; import bake; S_,_=bake.get(n); JJ,WW=bake.skin(S_,P); pr=g.prim(P,z['N'],z['F'],z['U'],z['U2'],z['T'],None,JJ,WW,m); mesh=g.mesh(n,[pr]); base=len(g.j['nodes'])
    for i,b in enumerate(names):
        p=J[i]-(J[names.index(par[i])] if par[i]!='None' else 0); g.node(name=b.replace('.','_'),translation=[float(q) for q in p])
    kids={}
    for i,b in enumerate(names):
        if par[i]!='None': kids.setdefault(names.index(par[i]),[]).append(base+i)
    for i,c in kids.items(): g.j['nodes'][base+i]['children']=c
    ib=np.tile(np.eye(4,dtype=np.float32),(len(names),1,1)); ib[:,3,:3]=-J  # column major
    g.j['skins']=[{'joints':[base+i for i in range(len(names))],'inverseBindMatrices':g.acc(ib.astype('<f4').reshape(-1,16),'MAT4',5126),'skeleton':base}]
    body=g.node(name='Body',mesh=mesh,skin=0); top=g.node(name='Statue',children=[base,body],scale=[k]*3); g.j['scenes'][0]['nodes'].append(top)
    from horse import OFF
    rig=Rig(names,J,par,OFF if cls=='knight' else (0,0,0)); clips,meta=build(cls,army,rig)
    for c,(t,R,T) in clips.items(): g.anim(c,t,{base+names.index(b):q for b,q in R.items()},{base+names.index(b):q for b,q in T.items()})
    g.save(f'{ROOT}/assets/models/characters/{n}.glb')
    h=GLB(); m=h.material('statue'); 
    for q in range(int(z['chunks'])):
        p,nn,c,u=[z[f'c{q}_{a}'] for a in 'pncu']; cen=(p.min(0)+p.max(0))/2; key=np.c_[np.round(p*4096),np.round(nn*64),np.round(c*32)].astype(np.int64); _,f,inv=np.unique(key,axis=0,return_index=True,return_inverse=True)
        nd=h.node(name=f'chunk{q}',mesh=h.mesh(f'chunk{q}',[h.prim((p[f]-cen)*k,nn[f],inv.ravel(),None,u[f],None,c[f],None,None,m)]),translation=[float(a) for a in cen*k]); h.j['scenes'][0]['nodes'].append(nd)
    h.save(f'{ROOT}/assets/models/characters/{n}_broken.glb')
    for v in meta.values():
        if 'speed' in v: v['speed']=round(v['speed']*k,3)
    hg=J[names.index('hand.L')]-J[names.index('forearm.L')]; hg=hg/np.linalg.norm(hg)*.078; meta['_rig']={'scale':k,'grip_R':[round(float(-hg[0]),4),round(float(hg[1]),4),round(float(hg[2]),4)],'grip_L':[round(float(q),4) for q in hg],'height':round(float(P[:,1].max()*k),3),'radius':round(float(np.abs(P[:,0]).max()*k),3)}
    if cls=='pawn':
        W=np.eye(3); from scipy.spatial.transform import Rotation as Rn
        for b in('hips','spine','chest','upper_arm.L','forearm.L','hand.L'): W=W@Rn.from_quat(clips['idle'][1][b][0]).as_matrix()
        u=W.T@np.array([0,1.,0]); meta['_rig']['shield_roll']=round(float(np.degrees(np.arctan2(-u[0],u[1]))),1)
    return meta
if __name__=='__main__':
    import glob
    ns=sys.argv[1:] or sorted(os.path.basename(p)[:-4] for p in glob.glob(CACHE+'/[lu]*_*.npz')); pj=ROOT+'/data/clips.json'; D=json.load(open(pj)) if os.path.exists(pj) else {}
    for n in ns: D[n]=go(n); print(n,os.path.getsize(f'{ROOT}/assets/models/characters/{n}.glb')//1024,'KB')
    json.dump(D,open(pj,'w'),indent=1,sort_keys=True)
