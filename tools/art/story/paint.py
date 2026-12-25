"""Painted finish for staged scenes: edge-preserving brush (generalised Kuwahara), warm grade, canvas and vignette."""
import sys,glob,os,numpy as np
from PIL import Image
from scipy import ndimage as nd
src,dst=sys.argv[1:3]; rng=np.random.default_rng(4)
def kuwahara(a,r):
    best=None;out=None; L=a.mean(2); n=8
    for k in range(n):
        t=2*np.pi*k/n; o=(int(round(np.sin(t)*r)),int(round(np.cos(t)*r))); m=np.stack([nd.uniform_filter(a[...,c],r+1) for c in range(3)],-1) if k==0 else m0
        if k==0: m0=m; v0=nd.uniform_filter(L*L,r+1)-nd.uniform_filter(L,r+1)**2
        mm=np.roll(m0,o,(0,1)); vv=np.roll(v0,o,(0,1)); w=1/(1e-5+np.maximum(vv,0))**2
        out=mm*w[...,None] if out is None else out+mm*w[...,None]; best=w if best is None else best+w
    return out/best[...,None]
for p in sorted(glob.glob(src+'/*.png')):
    im=Image.open(p).convert('RGB'); W,H=im.size; h=int(W*9/16); im=im.crop((0,(H-h)//2,W,(H-h)//2+h)).resize((1280,720),Image.LANCZOS); a=np.asarray(im)/255.; b=kuwahara(a,3); b=b*.72+a*.28
    y,x=np.mgrid[0:720,0:1280]; g=nd.gaussian_filter(rng.normal(size=(720,1280)),(.7,1.6)); b*=1+g[...,None]*.045; r=np.hypot((x-640)/760,(y-360)/470); b*=np.clip(1.12-.55*np.clip(r-.35,0,1)**1.5,0,1.2)[...,None]; lum=b.mean(2,keepdims=True); b=lum+(b-lum)*1.12; b=np.clip(b,0,1); b=b*b*(3-2*b)*.45+b*.55; b*=[1.03,1.0,.95]
    Image.fromarray((np.clip(b,0,1)*255).astype(np.uint8)).resize((1024,576),Image.LANCZOS).save(f'{dst}/{os.path.basename(p)[:-4]}.webp',quality=84,method=6)
