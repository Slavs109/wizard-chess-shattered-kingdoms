"""Quick clay preview: point-splat z-buffer shading, no renderer needed."""
import numpy as np
from PIL import Image
PAL=np.array([[.86,.83,.77],[.85,.62,.25],[.48,.2,.22],[.3,.95,.8],[.25,.25,.3]])
def shot(s,v,f,yaw,size=(420,720),span=2.1,cy=0.95,cx=0,pal=PAL):
    a=np.radians(yaw);R=np.array([[np.cos(a),0,-np.sin(a)],[0,1,0],[np.sin(a),0,np.cos(a)]])
    t=v[f]; c=t.mean(1); n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-12
    m=s.mats[s.eval(c,True)[1]]; ao=np.clip(s.eval(c+n*0.05)/0.05,0,1)*.5+np.clip(s.eval(c+n*0.02)/0.02,0,1)*.5
    n=n@R.T; W,H=size; sc=H/span; q=t@R.T
    img=np.full((H,W,3),.16);zb=np.full(H*W,-1e9); im=img.reshape(-1,3)
    col=pal[m]*(ao*.75+.25)[:,None]
    def L(d): d=np.array(d,float);d/=np.linalg.norm(d); return np.clip(n@d,0,1)
    hv=np.array([-.4,.6,1.7]);hv/=np.linalg.norm(hv)
    sh=(.22+.85*L((-.6,.8,.7))+.25*L((.9,.2,-.2)))[:,None]*col+.18*(np.clip(n@hv,0,1)**24)[:,None]
    vis=n[:,2]>-.1
    for w in((1/3,1/3,1/3),(.8,.1,.1),(.1,.8,.1),(.1,.1,.8)):
        p=(q*np.array(w)[None,:,None]).sum(1); x=((p[:,0]-cx)*sc+W/2).astype(int);y=(H/2-(p[:,1]-cy)*sc).astype(int)
        ok=vis&(x>=0)&(x<W)&(y>=0)&(y<H); idx=np.where(ok)[0]; k=y[idx]*W+x[idx]; o=np.argsort(p[idx,2]); idx=idx[o];k=k[o]
        uk,last=np.unique(k[::-1],return_index=True); last=len(k)-1-last; z=p[idx[last],2]; b=z>zb[uk]; zb[uk[b]]=z[b]; im[uk[b]]=sh[idx[last[b]]]
    return (np.clip(img,0,1)**(1/1.8)*255).astype(np.uint8)
