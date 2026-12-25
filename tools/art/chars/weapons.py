"""Weapons in three styles. Modelled along +Y with the edge on +X, exported so the grip is the origin and the weapon points +Z."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
Rw=np.array([[0,0,-1],[-1,0,0],[0,1,0]],float)
def shaft(s,a,b,r,mat=DARK,rings=5):
    s.add('a',mat,[cap((0,a,0),(0,b,0),r,r)]); s.add('a',TRIM,[ring((0,a+(b-a)*t,0),r*1.05,r*1.05,r*.35,r*.6) for t in np.linspace(.04,.97,rings)],k=.003)
def leafblade(L,W,n=9,p=1.6,base=.35): 
    R_=[(W*(base+(1-base)*math.sin(min(1,t*1.9)*math.pi/2))*(1-max(0,(t-.35)/.65)**p),L*t) for t in np.linspace(0,1,n)]; return R_[:-1]+[(0,L)]+[(-x,y) for x,y in reversed(R_[:-1])]
def sword(s,st):
    s.add('a',DARK,[cap((0,-.115,0),(0,.075,0),.0165,.0165)]); s.add('a',TRIM,[ring((0,y,0),.0165,.0165,.0035,R=rot(z=14)) for y in np.linspace(-.1,.06,9)],k=.002)
    if st==0:
        s.add('a',STONE,[poly([(.036,.08),(.034,.8),(.024,.96),(0,1.08),(-.024,.96),(-.034,.8),(-.036,.08)],.011,edge=.03,round=.001),cap((0,.08,.0165),(0,.72,.0165),.009,.008,op=1,k=.004),cap((0,.08,-.0165),(0,.72,-.0165),.009,.008,op=1,k=.004)] ); s.add('a',TRIM,[cap((-.15,.095,0),(.15,.095,0),.013,.013,k=.02),ell((.155,.098,0),(.024,.024,.018)),ell((-.155,.098,0),(.024,.024,.018)),ell((0,.09,0),(.038,.03,.026)),ell((0,-.14,0),(.032,.032,.024))],k=.006); s.add('a',GLOW,[ell((0,.09,g*.024),(.013,.013,.006)) for g in(1,-1)])
    elif st==1:
        s.add('a',STONE,[poly([(.045,.1),(.03,.3),(.036,.7),(.05,.86),(0,1.09),(-.05,.86),(-.036,.7),(-.03,.3),(-.045,.1)],.012,edge=.03,round=.001)]); s.add('a',GLOW,[cap((0,.16,0),(0,.84,0),.007,.004,flat=1.9)]); s.add('a',TRIM,[cap((0,.09,0),(g*.1,.12,0),.016,.013,k=.02) for g in(1,-1)]+[cap((g*.1,.12,0),(g*.17,.07,0),.013,.006,k=.02) for g in(1,-1)]+[poly([(-.03,.02),(0,.13),(.03,.02)],.017,at=(0,.09,0)),ring((0,-.145,0),.026,.026,.009,R=rot(x=90))],k=.008); s.add('a',GLOW,[ell((0,-.145,0),(.018,.018,.014))])
    else:
        e=[(.04,.08),(.055,.2),(.034,.26),(.058,.42),(.036,.48),(.06,.64),(.038,.7),(.056,.86),(0,1.12),(-.03,.9),(-.042,.7),(-.03,.5),(-.044,.3),(-.038,.08)]; s.add('a',STONE,[poly(e,.013,edge=.026,round=.001)],rough=.002); s.add('a',GLOW,[cap((0,.14,0),(.006,.44,0),.005,.005,flat=2.6),cap((.006,.5,0),(0,.8,0),.005,.002,flat=2.6)]); s.add('a',TRIM,[cap((0,.09,0),(g*.13,.13,0),.018,.011,k=.02) for g in(1,-1)]+[cap((g*.13,.13,0),(g*.16,.23,0),.011,.001,k=.02) for g in(1,-1)]+[ell((0,-.14,0),(.028,.034,.028)),ell((.011,-.14,.022),(.007,.008,.01),op=1),ell((-.011,-.14,.022),(.007,.008,.01),op=1)],k=.006,rough=.001)
def spear(s,st):
    shaft(s,-1.02,.70,.0165,rings=6)
    if st==0: s.add('a',STONE,[poly(leafblade(.32,.05),.013,at=(0,.70,0),edge=.04,round=.001)]); s.add('a',TRIM,[loft([(-.08,.02,.02),(.0,.028,.028),(.05,.012,.012)],at=(0,.70,0)),ell((0,-1.02,0),(.022,.035,.022))])
    elif st==1: s.add('a',STONE,[poly(leafblade(.36,.042,base=.6),.013,at=(0,.72,0),edge=.035,round=.001)]); s.add('a',TRIM,[poly([(.02,0),(.12,.09),(.10,.0),(.03,-.07),(-.03,-.07),(-.10,.0),(-.12,.09),(-.02,0)],.012,at=(0,.72,0),round=.004),ell((0,-1.02,0),(.026,.045,.026))]); s.add('a',GLOW,[ell((0,.71,0),(.016,.024,.018))])
    else: s.add('a',STONE,[poly([(.03,0),(.06,.05),(.03,.09),(.052,.15),(.02,.24),(0,.36),(-.03,.2),(-.022,.13),(-.05,.08),(-.03,0)],.012,at=(0,.70,0),edge=.03,round=.001)],rough=.002); s.add('a',TRIM,[cap((0,.66,0),(g*.07,.74,0),.013,.002,k=.01) for g in(1,-1)]+[ring((0,.655,0),.02,.02,.008)],rough=.001); s.add('a',CLOTH,[cap((.0,.63,0),(.05*g,.42,.02*g),.013,.004,flat=.4) for g in(1,-1)])
def shield(s,st):
    if st==0: P=[(-.19,.24),(0,.29),(.19,.24),(.19,-.02),(.13,-.2),(0,-.34),(-.13,-.2),(-.19,-.02)]
    elif st==1: P=[(math.sin(a)*.25,math.cos(a)*.25) for a in np.linspace(0,2*math.pi,24,endpoint=False)]
    else: P=[(-.2,.27),(-.1,.2),(0,.3),(.1,.2),(.2,.27),(.17,.0),(.2,-.1),(.1,-.2),(0,-.36),(-.1,-.24),(-.2,-.1),(-.17,0)]
    P2=[(x*.86,y*.86) for x,y in P]; o=(0,-.02,.07)
    s.add('a',STONE if st<2 else DARK,[poly(P,.011,at=o,dome=1.0,domey=.5,round=.004)],rough=0 if st<2 else .003); s.add('a',TRIM,[poly(P,.017,at=o,dome=1.0,domey=.5,round=.006),poly(P2,.05,at=o,dome=1.0,domey=.5,round=.002,op=1)],rough=0 if st<2 else .001); s.add('a',CLOTH,[poly([(x*.8,y*.8) for x,y in P],.0145,at=o,dome=1.0,domey=.5,round=.002)] if st==0 else [ring((0,-.02,.06),.15,.15,.006,.02,R=rot(x=90))],k=.002)
    if st==0: import legion; s.add('a',TRIM,legion.sun(0,.0,.09,.085,12),k=.002); s.add('a',GLOW,[ell((0,0,.104),(.022,.022,.012))])
    elif st==1: s.add('a',TRIM,[ell((0,-.02,.055),(.075,.075,.045))]+[cap((0,-.02,.066),(math.sin(a)*.22,math.cos(a)*.22-.02,.028),.012,.007) for a in np.arange(8)*math.pi/4],k=.004); s.add('a',GLOW,[ell((0,-.02,.095),(.03,.03,.014))])
    else: 
        s.names=['a','head','jaw']; skull(s,(0,-.09,.02),.95); s.names=['a']; s.parts=[(('a',)+p[1:]) for p in s.parts]
    s.add('a',DARK,[cap((0,-.06,0),(0,.06,0),.012,.012),box((0,.07,.03),(.015,.012,.03)),box((0,-.07,.03),(.015,.012,.03))])
def hammer(s,st):
    shaft(s,-.42,.72,.021,rings=7); o=(0,.70,0)
    if st==0: s.add('a',STONE,[loft([(-.17,.085,.085),(-.13,.075,.075),(-.05,.06,.06),(.05,.06,.06),(.13,.075,.075),(.17,.085,.085)],at=o,R=rot(z=90),power=5)]); s.add('a',TRIM,[loft([(-.012,.08,.08),(.012,.08,.08)],at=V(*o)+(g*.125,0,0),R=rot(z=90),power=5) for g in(1,-1)]+[poly([(-.03,.03),(0,.13),(.03,.03)],.024,at=(0,.74,0)),ell((0,-.43,0),(.03,.04,.03))]); s.add('a',GLOW,[poly([(0,.034),(.03,0),(0,-.034),(-.03,0)],.064,at=o,round=.004)])
    elif st==1: s.add('a',STONE,[loft([(-.19,.05,.05),(-.17,.095,.095),(-.09,.085,.085),(-.05,.055,.055),(.05,.055,.055),(.09,.085,.085),(.17,.095,.095),(.19,.05,.05)],at=o,R=rot(z=90))]); s.add('a',TRIM,[ring(V(*o)+(x,0,0),.09,.09,.01,R=rot(z=90)) for x in(-.17,-.09,.09,.17)]+[ell((0,.80,0),(.024,.05,.024))]); s.add('a',GLOW,[ring(V(*o)+(x,0,0),.0885,.0885,.006,.012,R=rot(z=90)) for x in(-.13,.13)])
    else: s.add('a',STONE,[box(o,(.16,.08,.075),round=.02),box((.11,.7,0),(.06,.105,.1),round=.02,k=.02)],rough=.008,freq=18); s.add('a',TRIM,[cap((.16,.7+y,z),(.225,.7+y*1.3,z*1.3),.02,.002,k=.004) for y in(-.06,.06) for z in(-.055,.055)]+[cap((-.14,.7,0),(-.27,.66,0),.045,.002,flat=.6)],rough=.001); s.add('a',GLOW,[cap((-.06,.75,.07),(.03,.67,.078),.008,.006),cap((.03,.67,.078),(.09,.73,.1),.006,.005)])
def staff(s,st):
    shaft(s,-1.10,.52,.0155,rings=6)
    if st==0: s.add('a',TRIM,[cap((0,.5,0),(0,.58,0),.02,.014)]+[ring((0,.70,0),.095,.095,.013,R=rot(x=90),clip=[(1,0,-.6,.05)])]+[cap((g*.06,.62,0),(g*.1,.7,0),.012,.01,k=.02) for g in(1,-1)]+[cap((0,.77,0),(0,.88,0),.012,.004),cap((-.04,.825,0),(.04,.825,0),.008,.008)],k=.01); s.add('a',GLOW,[ell((0,.70,0),(.04,.046,.04))])
    elif st==1: s.add('a',TRIM,[loft([(0,.02,.02),(.05,.05,.05),(.08,.03,.03)],at=(0,.5,0),folds=6)]+[cap((math.sin(a)*.04,.58,math.cos(a)*.04),(math.sin(a)*.075,.68,math.cos(a)*.075),.011,.009,k=.02) for a in np.arange(5)*2*math.pi/5]+[cap((math.sin(a)*.075,.68,math.cos(a)*.075),(math.sin(a)*.02,.84,math.cos(a)*.02),.009,.003,k=.02) for a in np.arange(5)*2*math.pi/5],k=.008); s.add('a',GLOW,[poly([(0,.1),(.036,.0),(0,-.09),(-.036,0)],.034,at=(0,.70,0),edge=.03),poly([(0,.1),(.036,.0),(0,-.09),(-.036,0)],.034,at=(0,.70,0),R=rot(y=90),edge=.03)])
    else:
        s.add('a',STONE,[cap((0,y,0),(0,y+.05,0),.02,.016,k=.01) for y in np.arange(-.9,.5,.12)],k=.004,rough=.002); s.names=['a','head','jaw']; skull(s,(0,.54,-.0),.72); s.names=['a']; s.parts=[(('a',)+p[1:]) for p in s.parts]; s.add('a',TRIM,[cap((g*.04,.66,-.01),(g*.12,.72,-.02),.018,.013,k=.02) for g in(1,-1)]+[cap((g*.12,.72,-.02),(g*.11,.86,0),.013,.001,k=.02) for g in(1,-1)],rough=.001)
def scepter(s,st):
    shaft(s,-.30,.36,.0125,rings=4)
    if st==0: s.add('a',TRIM,[loft([(0,.013,.013),(.05,.035,.035),(.07,.02,.02)],at=(0,.34,0))]+[cap((math.sin(a)*.025,.40,math.cos(a)*.025),(math.sin(a)*.055,.47,math.cos(a)*.055),.009,.004,k=.01) for a in np.arange(6)*math.pi/3]+[ell((0,-.31,0),(.02,.028,.02))]); s.add('a',GLOW,[ell((0,.47,0),(.042,.046,.042))])
    elif st==1: s.add('a',TRIM,[poly([(math.sin(a)*r,math.cos(a)*r) for q in range(12) for a,r in [(q*math.pi/6,.095 if q%2==0 else .04)]],.011,at=(0,.47,0),round=.003),ell((0,-.31,0),(.022,.03,.022))]); s.add('a',GLOW,[ell((0,.47,0),(.032,.032,.028))])
    else: s.add('a',TRIM,[cap((0,.34,0),(g*.07,.42,0),.014,.012,k=.02) for g in(1,-1)]+[cap((g*.07,.42,0),(g*.035,.56,0),.012,.001,k=.02) for g in(1,-1)]+[cap((0,.34,0),(0,.42,g*.05),.012,.001,k=.02) for g in(1,-1)],rough=.001); s.add('a',GLOW,[ell((0,.46,0),(.03,.044,.03))])
def lance(s,st):
    s.add('a',DARK,[cap((0,-.55,0),(0,.12,0),.024,.022)]); s.add('a',TRIM,[loft([(.10,.105,.105),(.13,.075,.075),(.22,.034,.034)],shell=.01),ring((0,.10,0),.105,.105,.009),ell((0,-.56,0),(.034,.045,.034))])
    body=[(.12,.034,.034),(.5,.041,.041),(1.2,.026,.026),(1.62,.014,.014)]
    s.add('a',CLOTH if st==0 else STONE,[loft(body,folds=0 if st==2 else 6,twist=7) if st else loft(body)],rough=.003 if st==2 else 0)
    if st==0: s.add('a',STONE,[loft([(y0,.043-.012*abs(y0-.4),.043-.012*abs(y0-.4)),(y0+.09,.042-.012*abs(y0-.32),.042-.012*abs(y0-.32))]) for y0 in(.28,.5,.72,.94,1.16)],k=.002)
    s.add('a',TRIM,[ring((0,1.6,0),.017,.017,.008)]); s.add('a',STONE if st<2 else GLOW,[loft([(1.6,.02,.02),(1.66,.03,.03),(1.86,.002,.002)],power=2)])
    if st==1: s.add('a',GLOW,[ring((0,y,0),.036,.036,.005) for y in(.45,.85,1.25)])
    if st==2: s.add('a',TRIM,[cap((math.sin(a)*.03,y,math.cos(a)*.03),(math.sin(a)*.08,y+.06,math.cos(a)*.08),.012,.001,k=.004) for y,a in((.4,0),(.62,2),(.84,4),(1.06,6))],rough=.001)
ALL=dict(sword=(sword,2000),spear=(spear,1300),shield=(shield,1900),hammer=(hammer,2000),staff=(staff,1900),scepter=(scepter,1300),lance=(lance,1700))
def go(only=None):
    import bake; from glb import GLB; import bpy
    os.makedirs(bake.ROOT+'/assets/models/weapons',exist_ok=True)
    for n,(fn,nt) in ALL.items():
        for st in range(3):
            if only and f'{n}_{st}' not in only: continue
            bpy.ops.wm.read_factory_settings(use_empty=True); s=Statue({'a':V(0,0,0)}); fn(s,st); s.compile(); v,f=s.mesh(.0038 if n!='lance' else .0045); lv,lf=bake.clean(*bake.decimate(v,f,nt)); lv=bake.snap(s,lv,.006); lv,lf=bake.cull(s,*bake.clean(lv,lf))
            X=lv[lf]; c=X.mean(1,keepdims=True); FN=np.cross(X[:,1]-X[:,0],X[:,2]-X[:,0]); FN/=np.linalg.norm(FN,axis=1,keepdims=True)+1e-12; FN=np.repeat(FN,3,0); q=(X*.88+c*.12).reshape(-1,3).astype(np.float32); X=X.reshape(-1,3); N=s.normal(q,.003); N=np.where(((N*FN).sum(1)<.35)[:,None],FN,N); N/=np.linalg.norm(N,axis=1,keepdims=True)
            mt=s.mats[s.eval((X*.7+np.repeat(c,3,1).reshape(-1,3)*.3).astype(np.float32),True)[1]]; col=np.c_[bake.ao(s,X,N,.6),(mt==TRIM)|(mt==GLOW),(mt==CLOTH)|(mt==GLOW),mt==DARK].astype(np.float32); uv=bake.boxuv(X,FN,2.2)
            key=np.c_[np.round(X*8192),np.round(N*40),np.round(col*24),np.round(uv*512)].astype(np.int64); _,fi,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); RR=Rw if n!='shield' else np.eye(3)
            g=GLB(); m=g.material('statue'); nd=g.node(name=n,mesh=g.mesh(n,[g.prim((X@RR.T)[fi],(N@RR.T)[fi],inv.ravel(),None,uv[fi],None,col[fi],None,None,m)])); g.j['scenes'][0]['nodes'].append(nd); g.save(f'{bake.ROOT}/assets/models/weapons/{n}_{st}.glb'); np.savez(f'{bake.CACHE}/w_{n}_{st}',v=v,f=f); print(n,st,len(lf),len(fi),flush=True)
if __name__=='__main__': go(sys.argv[1:])
