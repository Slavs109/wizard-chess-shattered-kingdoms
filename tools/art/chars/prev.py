import sys,time,importlib;sys.path.insert(0,'.')
from shot import *
W,SP,CY=[float(q) for q in (sys.argv[5] if len(sys.argv)>5 else ".58,2.15,.98").split(",")]
mod=importlib.import_module(sys.argv[1]);o=[]
for n in sys.argv[2].split(','):
    t=time.time();s,J=getattr(mod,n)();s.compile();v,f=s.mesh(.0045);print(n,len(s.parts),len(f),round(time.time()-t,1),v.min(0).round(2),v.max(0).round(2))
    for y in [float(q) for q in (sys.argv[3] if len(sys.argv)>3 else '0,45,180').split(',')]: o.append(shot(s,v,f,y,(int(520*W),520),SP,CY))
k=int(sys.argv[4]) if len(sys.argv)>4 else 8
rows=[np.hstack(o[i:i+k]+[np.zeros_like(o[0])]*(k-len(o[i:i+k]))) for i in range(0,len(o),k)]
Image.fromarray(np.vstack(rows)).save('/tmp/p.png')
