"""Bakes MakeHuman CC0 base mesh heads into small distance volumes the sculptor can use.
Source: github.com/makehumancommunity/makehuman a8bc2d54, makehuman/data (CC0-1.0, LICENSE.md section C)."""
import subprocess, numpy as np, os
from scipy.spatial import cKDTree
HERE=os.path.dirname(os.path.abspath(__file__)); MH=os.environ.get('MH','/home/claude/dl/mh')
def show(p): return subprocess.check_output(['git','-C',MH,'show','HEAD:makehuman/data/'+p]).decode()
V=[];F=[];keep=False
for l in show('3dobjs/base.obj').splitlines():
    if l.startswith('v '): V.append([float(q) for q in l.split()[1:4]])
    elif l.startswith('g '): keep=l.split()[1] in('body','helper-l-eye','helper-r-eye')
    elif l.startswith('f ') and keep:
        q=[int(a.split('/')[0])-1 for a in l.split()[1:]]
        for a in range(1,len(q)-1): F.append([q[0],q[a],q[a+1]])
V=np.array(V);F=np.array(F)
def target(p):
    d=np.zeros_like(V)
    for l in show('targets/'+p+'.target').splitlines():
        if l and l[0]!='#': a=l.split(); d[int(a[0])]=[float(q) for q in a[1:4]]
    return d
HEADS={
 'king':dict(sex='male',age={'young':.35,'old':.65},t={'nose/nose-hump-incr':.5,'eyebrows/eyebrows-trans-down':.5,'cheek/l-cheek-bones-incr':.7,'cheek/r-cheek-bones-incr':.7,'chin/chin-prominent-incr':.5,'head/head-rectangular':.5}),
 'queen':dict(sex='female',age={'young':1},t={'cheek/l-cheek-bones-incr':.6,'cheek/r-cheek-bones-incr':.6,'mouth/mouth-lowerlip-volume-incr':.4,'nose/nose-greek-incr':.3,'head/head-oval':.6}),
 'bishop':dict(sex='male',age={'old':1},t={'nose/nose-scale-depth-incr':.5,'cheek/l-cheek-volume-decr':.8,'cheek/r-cheek-volume-decr':.8,'head/head-scale-vert-incr':.4}),
 'soldier':dict(sex='male',age={'young':1},t={'chin/chin-width-incr':.6,'head/head-square':.6,'eyebrows/eyebrows-trans-down':.5,'neck/neck-scale-horiz-incr':.5}),
}
def build(n):
    c=HEADS[n]; v=V.copy()
    for a,w in c['age'].items():
        v+=w*target(f"macrodetails/caucasian-{c['sex']}-{a}"); v+=w*target(f"macrodetails/universal-{c['sex']}-{a}-averagemuscle-averageweight")
    for a,w in c['t'].items(): v+=w*target(a)
    v*=0.1
    used=np.unique(F); top=v[used,1].max(); f=F[(v[F][:,:,1].max(1)>top-0.36)&(np.abs(v[F][:,:,0]).max(1)<0.16)]
    n1=np.zeros_like(v); t=v[f]; fn=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0])
    for a in range(3): np.add.at(n1,f[:,a],fn)
    n1/=np.linalg.norm(n1,axis=1,keepdims=True)+1e-12
    P=[];N=[]; K=7
    for a in range(K+1):
        for b in range(K+1-a):
            w=np.array([a,b,K-a-b])/K; P.append((t*w[None,:,None]).sum(1)); N.append((n1[f]*w[None,:,None]).sum(1))
    P=np.concatenate(P);N=np.concatenate(N); tree=cKDTree(P)
    zc=(v[used][v[used,1]>top-0.2][:,2].min()+v[used][v[used,1]>top-0.2][:,2].max())/2
    org=np.array([-0.105,top-0.30,zc-0.135]);h=0.0028; dim=np.array([76,112,98])
    g=np.stack(np.meshgrid(*[org[a]+np.arange(dim[a])*h for a in range(3)],indexing='ij'),-1).reshape(-1,3)
    d,ix=tree.query(g,k=4,workers=2); q=((g[:,None]-P[ix])*N[ix]).sum(2).mean(1); s=np.where(q<0,-1,1)
    vol=(d[:,0]*s)
    near=d[:,0]<0.004; vol[near]=q[near]
    vol=vol.reshape(dim).astype(np.float32)
    # origin at the head joint: 0.24 below the crown, centred in depth
    o=org-np.array([0,top-0.24,zc]); print(n,'top',round(top,3),vol.min(),vol.max())
    return vol,o.astype(np.float32),h
if __name__=='__main__':
    out={}
    for n in HEADS: vol,o,h=build(n); out[n]=vol; out[n+'_o']=np.append(o,h).astype(np.float32)
    np.savez_compressed(HERE+'/heads.npz',**out)
