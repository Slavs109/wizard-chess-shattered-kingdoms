"""Keyframed poses solved with two-bone IK, sampled at 30 fps. Units are metres in the rest pose; +Z forward, .R is -X."""
import numpy as np, math, os
from scipy.interpolate import PchipInterpolator
from sculpt import rot
FPS=30
def unit(v): v=np.asarray(v,float); return v/(np.linalg.norm(v)+1e-9)
def frame(y,z): y=unit(y); z=np.asarray(z,float); z=unit(z-y*z.dot(y)); return np.stack([np.cross(y,z),y,z],1)
def quat(R):
    out=np.empty((len(R),4))
    for i,m in enumerate(R):
        t=np.trace(m)
        if t>0: s=math.sqrt(t+1)*2; q=[(m[2,1]-m[1,2])/s,(m[0,2]-m[2,0])/s,(m[1,0]-m[0,1])/s,s/4]
        else:
            k=int(np.argmax(np.diag(m))); a,b,c=k,(k+1)%3,(k+2)%3; s=math.sqrt(max(1e-12,1+m[a,a]-m[b,b]-m[c,c]))*2; q=[0]*4; q[a]=s/4; q[b]=(m[b,a]+m[a,b])/s; q[c]=(m[c,a]+m[a,c])/s; q[3]=(m[c,b]-m[b,c])/s
        q=np.array(q); 
        if i and q.dot(out[i-1])<0: q=-q
        out[i]=q
    return out
DEF=dict(hip=(0,0,0),hr=(0,0,0),sp=(0,0,0),ch=(0,0,0),nk=(0,0,0),hd=(0,0,0),jaw=(0,),RH=(-.33,.86,.10),RD=(0,0,1),LH=(.33,.86,.10),LD=(0,0,1),LG=(0,),lg=(.45,),RP=(-.55,-1,-.5),LP=(.55,-1,-.5),RF=(0,0,0,0,0),LF=(0,0,0,0,0),cape=(0,0),
 hb=(0,0,0),hbr=(0,0,0),hc=(0,0,0),hn=(0,0,0),hh=(0,0,0),tail=(0,0),FL=(0,0,0),FR=(0,0,0),BL=(0,0,0),BR=(0,0,0))
class Rig:
    def __init__(s,names,J,par,off):
        s.n=list(names); s.J={k:J[i] for i,k in enumerate(s.n)}; s.p={k:(None if par[i]=='None' else par[i]) for i,k in enumerate(s.n)}; s.off=np.array(off,float); s.horse='h_body' in s.n
        d=unit(s.J['hand.L']-s.J['forearm.L']); s.g={'L':d*.078,'R':d*[-1,1,1]*.078}
    def solve(s,P):
        R={k:np.eye(3) for k in s.n}; T={k:s.J[k]-(s.J[s.p[k]] if s.p[k] else 0) for k in s.n}
        e=lambda v: rot(*v)
        if s.horse:
            T['h_body']=T['h_body']+np.array(P['hb']); R['h_body']=e(P['hbr']); R['h_chest']=e(P['hc']); R['h_neck1']=e(P['hn']); R['h_neck2']=e(np.array(P['hn'])*.6); R['h_head']=e(P['hh']); R['h_tail1']=rot(P['tail'][0],0,P['tail'][1]); R['h_tail2']=rot(P['tail'][0]*.8,0,P['tail'][1]*1.4)
        T['hips']=T['hips']+np.array(P['hip']); R['hips']=e(P['hr']); R['spine']=e(P['sp']); R['chest']=e(P['ch']); R['neck']=e(P['nk']); R['head']=e(P['hd']); R['jaw']=rot(x=P['jaw'][0])
        c0,c1=P['cape']; R['cape1']=rot(x=c0*.3-P['ch'][0]*.35); R['cape2']=rot(x=c0*.55-P['ch'][0]*.3,y=c1*.5); R['cape3']=rot(x=c0*.6,y=c1)
        W={};X={}
        def fk(k):
            if k in W: return
            if s.p[k] is None: W[k]=R[k];X[k]=T[k]; return
            fk(s.p[k]); W[k]=W[s.p[k]]@R[k]; X[k]=X[s.p[k]]+W[s.p[k]]@T[k]
        def ik(a,b,c,target,pole,end=None):
            fk(s.p[a]); pa=X[s.p[a]]+W[s.p[a]]@T[a]; v1=s.J[b]-s.J[a];v2=s.J[c]-s.J[b]; l1,l2=np.linalg.norm(v1),np.linalg.norm(v2); d=np.asarray(target,float)-pa; L=min(max(np.linalg.norm(d),abs(l1-l2)+.03),(l1+l2)*.9985); u=unit(d); pole=np.asarray(pole,float); w=unit(pole-u*pole.dot(u)); ca=(l1*l1+L*L-l2*l2)/(2*l1*L); sa=math.sqrt(max(0,1-ca*ca)); kn=pa+u*l1*ca+w*l1*sa; en=pa+u*L
            # rest reference frames share the bend direction so twist stays natural
            rp=s.restpole[a]; Wa=frame(kn-pa,w)@frame(v1,rp).T; Wb=frame(en-kn,w)@frame(v2,rp).T
            W[a]=Wa;X[a]=pa;R[a]=W[s.p[a]].T@Wa; W[b]=Wb;X[b]=kn;R[b]=Wa.T@Wb; X[c]=en; return en
        s.restpole={'thigh.L':(0.0,0,1),'thigh.R':(0,0,1),'upper_arm.L':(.35,0,-1),'upper_arm.R':(-.35,0,-1)}
        for sd in 'LR':
            if not s.horse:
                f=P[sd+'F']; k='foot.'+sd; fr=rot(x=f[3],y=f[4]); piv=np.array([0,-s.J[k][1],.13]) if f[3]>0 else np.array([0,-s.J[k][1],-.05])
                t=s.J[k]+np.array(f[:3])+piv-fr@piv; yaw=rot(y=f[4]*.7)@np.array([.12 if sd=='L' else -.12,0,1]); ik('thigh.'+sd,'shin.'+sd,k,t,yaw); W[k]=fr;R[k]=W['shin.'+sd].T@fr
        def hand(sd,g,wd):
            g=np.asarray(g,float)+s.off; wd=unit(wd); a,b,c='upper_arm.'+sd,'forearm.'+sd,'hand.'+sd; pole=np.array(P[sd+'P'],float); fk('chest'); yaw=W['chest']; pole=yaw@pole; f=unit(g-X['chest']); H=None
            for _ in range(4):
                H=frame(-(f-wd*f.dot(wd)*.999),wd) if abs(f.dot(wd))<.985 else frame(np.cross(wd,[1,0,0]),wd); rg=s.g[sd]; H0=frame(-rg,[0,0,1]); H_=H@H0.T; t=g-H_@rg; ik(a,b,c,t,pole); f=unit(X[c]-X[b])
            W[c]=H_;R[c]=W[b].T@H_; return X[c]+H_@rg
        if s.horse: # hands ride with the body
            fk('h_body'); B=W['h_body']; bp=X['h_body']; rest=s.J['h_body']; tr=lambda v: bp+B@(np.asarray(v,float)+s.off-rest)-s.off
        else: B=np.eye(3); tr=lambda v: np.asarray(v,float)
        gr=hand('R',tr(P['RH']),B@np.array(P['RD'],float))
        lg=P['LG'][0]; lh=np.array(tr(P['LH']))*(1-lg)+(gr-s.off+B@unit(P['RD'])*P['lg'][0])*lg; ld=unit(np.array(P['LD'],float)*(1-lg)+unit(P['RD'])*lg+1e-6); hand('L',lh,B@ld)
        if s.horse:
            for q,(a,b,c,pz) in {'FL':('h_fu.L','h_fl.L','h_fh.L',1),'FR':('h_fu.R','h_fl.R','h_fh.R',1)}.items():
                s.restpole[a]=(0,0,1); ik(a,b,c,s.J[c]+np.array(P[q]),(0,.2,1)); lift=P[q][1]; W[c]=rot(x=min(75,max(0,lift)*230)); R[c]=W[b].T@W[c]
            for q,sd in(('BL','L'),('BR','R')):
                u,m,l,h='h_bu.'+sd,'h_bm.'+sd,'h_bl.'+sd,'h_bh.'+sd; o=np.array(P[q]); fk('h_body'); R[u]=rot(x=-o[2]*38-max(0,o[1])*55); fk(u); s.restpole[m]=(0,0,-1); ik(m,l,h,s.J[h]+o,(0,.1,-1)); W[h]=rot(x=min(70,max(0,o[1])*220)); R[h]=W[l].T@W[h]
        for k in s.n: fk(k)
        return R,T
    def clip(s,keys,dur=None,loop=False,base=None,wave=None):
        """keys: [(t, {param: value})]; missing params hold their neighbours"""
        base={**DEF,**(base or {})}; ts=[k[0] for k in keys]; dur=dur or ts[-1]; N=int(round(dur*FPS))+1; tt=np.linspace(0,dur,N); tr={}
        for p in {q for k in keys for q in k[1]}:
            a=[(t,k[p]) for t,k in keys if p in k]
            if a[0][0]>0: a=[(0,a[-1][1] if loop else base[p])]+a
            if a[-1][0]<dur: a=a+[(dur,a[0][1] if loop else a[-1][1])]
            X_=np.array([q[0] for q in a],float);Y=np.array([np.array(q[1],float) for q in a]); tr[p]=PchipInterpolator(X_,Y,axis=0)(tt) if len(a)>1 else np.repeat(Y,N,0)
        Rs={k:[] for k in s.n};Ts={k:[] for k in s.n}
        for i,t in enumerate(tt):
            P={k:np.array(v,float) for k,v in base.items()}
            for p in tr: P[p]=tr[p][i]
            if wave: wave(P,t/dur*2*math.pi,t)
            R,T=s.solve(P)
            for k in s.n: Rs[k].append(R[k]);Ts[k].append(T[k])
        moving={k for k in s.n if np.ptp(np.array(Ts[k]),0).max()>1e-5 or np.abs(np.array(Ts[k])-(s.J[k]-(s.J[s.p[k]] if s.p[k] else 0))).max()>1e-5}
        return tt,{k:quat(np.array(Rs[k])) for k in s.n if k!='root'},{k:np.array(Ts[k]) for k in moving}
S=math.sin;C=math.cos
def breathe(a=1.0):
    def w(P,p,t):
        P['hip'][1]+=-.004*a+.004*a*S(p*2); P['ch'][0]+=-1.4*a*S(p*2); P['sp'][0]+=-.6*a*S(p*2); P['hd'][0]+=1.2*a*S(p*2-.5); P['hd'][1]+=5*a*S(p); P['hr'][1]+=1.2*a*S(p); P['RH'][1]+=.006*a*S(p*2-.3); P['LH'][1]+=.006*a*S(p*2-.3); P['cape'][0]+=1.6*S(p*2-.8); P['cape'][1]+=2.5*S(p-.5); P['tail'][1]+=9*S(p*2); P['hn'][0]+=2*S(p); P['hh'][0]+=2.5*S(p*2+.8); P['hh'][1]+=4*S(p)
    return w
def walk(stride=.34,lift=.10,bob=.022,sway=.02,lean=4,arm=.10,wild=0):
    def w(P,p,t):
        for sd,ph in(('L',0),('R',math.pi)):
            q=(p+ph)%(2*math.pi)/(2*math.pi)
            if q<.6: u=q/.6; z=stride*(1-2*u); y=0; pt=(-14*max(0,1-u*6))+(26*max(0,(u-.72)/.28))
            else: u=(q-.6)/.4; uu=u*u*(3-2*u); z=stride*(-1+2*uu); y=lift*S(math.pi*u); pt=26*(1-u)**2-14*u*u+18*S(math.pi*u)*(1-u)
            P[sd+'F'][2]+=z;P[sd+'F'][1]+=y;P[sd+'F'][3]+=pt
        P['hip'][1]+=-.03-bob*C(2*p-.4); P['hip'][0]+=sway*S(p-.2); P['hr'][1]+=-7*C(p); P['hr'][2]+=2.5*S(p); P['hr'][0]+=lean; P['ch'][1]+=9*C(p); P['hd'][1]+=-3*C(p); P['hd'][0]+=-lean; P['LH'][2]+=-arm*C(p); P['RH'][2]+=arm*.5*C(p); P['RH'][1]+=.01*S(2*p); P['cape'][0]+=14+3*S(2*p); P['cape'][1]+=5*S(p)
        if wild: P['hd'][2]+=wild*S(p); P['sp'][2]+=wild*.7*S(p+.6)
    return w
def gallop(P,p,t):
    for k,ph,st in(('FL',.0,.52),('FR',.9,.52),('BL',3.0,.5),('BR',3.8,.5)):
        q=(p+ph)%(2*math.pi)/(2*math.pi)
        if q<.42: u=q/.42; P[k]+=(0,0,st*(1-2*u))
        else: u=(q-.42)/.58; P[k]+=(0,.34*S(math.pi*u),st*(-1+2*u*u*(3-2*u)))
    P['hb'][1]+=.05*S(p+.6); P['hbr'][0]+=6*S(p+1.6); P['hc'][0]+=-3*S(p+1.6); P['hn'][0]+=9-7*S(p+1.2); P['hh'][0]+=6*S(p+1.0); P['tail'][0]+=38+8*S(p); P['hr'][0]+=6-5*S(p+1.6); P['ch'][0]+=5+3*S(p); P['hd'][0]+=-8; P['cape'][0]+=34+8*S(p+1)
