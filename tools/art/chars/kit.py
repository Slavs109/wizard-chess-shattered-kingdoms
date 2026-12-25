"""Shared anatomy, armour, robes and bones. Characters face +Z, .L is +X, metres."""
from sculpt import *
import math
V=lambda *a: np.array(a,float)
ORDER=['root','hips','spine','chest','neck','head','jaw','upper_arm.L','forearm.L','hand.L','upper_arm.R','forearm.R','hand.R','thigh.L','shin.L','foot.L','thigh.R','shin.R','foot.R','cape1','cape2','cape3']
PARENT={'hips':'root','spine':'hips','chest':'spine','neck':'chest','head':'neck','jaw':'head','upper_arm':'chest','forearm':'upper_arm','hand':'forearm','thigh':'hips','shin':'thigh','foot':'shin','cape1':'chest','cape2':'cape1','cape3':'cape2'}
def joints(sh=1.0,arm=1.0,hipw=1.0,dy=0):
    J={'root':V(0,0,0),'hips':V(0,.98,0),'spine':V(0,1.10,0),'chest':V(0,1.26,-.005),'neck':V(0,1.49,-.012),'head':V(0,1.575,0),'jaw':V(0,1.60,.02),
     'upper_arm.L':V(.195*sh,1.435,-.01),'thigh.L':V(.095*hipw,.94,0),'shin.L':V(.112*hipw,.51,.012),'foot.L':V(.122*hipw,.085,-.015),
     'cape1':V(0,1.42,-.13),'cape2':V(0,1.0,-.2),'cape3':V(0,.55,-.25)}
    J['forearm.L']=J['upper_arm.L']+V(.10,-.265,-.012)*arm; J['hand.L']=J['forearm.L']+V(.072,-.235,.035)*arm
    for k in list(J):
        if k.endswith('.L'): J[k[:-1]+'R']=J[k]*V(-1,1,1)
    return {k:J[k]+(0,dy,0) for k in ORDER}
def grip(J): # point the fist closes on, in rest pose
    d=J['hand.L']-J['forearm.L']; d/=np.linalg.norm(d); return J['hand.L']+d*.078

def fist(s,J,mat=STONE,r=1.0,bone=False):
    w=J['hand.L']; g=grip(J); d=(g-w)/np.linalg.norm(g-w); side=np.cross(d,V(0,0,1)); side/=np.linalg.norm(side); 
    if side[0]<0: side=-side
    R=np.stack([side,-d,np.cross(side,-d)],1); Rz=R@rot(x=90)
    p=[]
    t=.0075 if bone else .0125
    for q,z in enumerate((-.036,-.012,.012,.036)):
        p.append(ring(g+R[:,2]*z,.0265*r,.0265*r,t*r,R=Rz@rot(z=0),k=.003))
    p.append(cap(w+side*.012,g+side*.028,.024*r if not bone else .012,.02*r if not bone else .01,k=.012,flat=1.5))
    p.append(cap(w+R[:,2]*.03,g+R[:,2]*.052-side*.02,.013*r if not bone else .008,.011*r if not bone else .007,k=.008))
    s.add('hand.L',mat,p,both=True,k=.008)

def plate_arm(s,J,r=1.0,body=STONE,trim=TRIM,rough=0):
    a,b,c=J['upper_arm.L'],J['forearm.L'],J['hand.L']
    s.add('upper_arm.L',body,[cap(a,b,.056*r,.047*r,k=.02),ell(a+(b-a)*.35+V(.012,0,.01),(.05*r,.09*r,.052*r),align(a,b),k=.03)],both=True,k=.012,rough=rough)
    R=align(b,c); L=np.linalg.norm(c-b)
    s.add('forearm.L',body,[loft([(0,.045*r,.045*r),(.06,.056*r,.054*r),(.16,.047*r,.045*r),(L-.02,.038*r,.036*r)],at=b,R=R,k=.01)],both=True,rough=rough)
    s.add('forearm.L',body,[loft([(L-.075,.040*r,.038*r),(L-.03,.05*r,.047*r),(L,.064*r,.058*r)],at=b,R=R,shell=.005)],both=True)
    s.add('forearm.L',trim,[ring(b+(c-b)/L*(L),.064*r,.058*r,.0065,R=R),ring(b+(c-b)/L*.055,.057*r,.055*r,.005,R=R)],both=True)
    n=V(.55,0,-.8); n/=np.linalg.norm(n)
    s.add('forearm.L',body,[ell(b+n*.014*r,(.058*r,.056*r,.058*r),k=.008),ell(b+V(.05,0,-.035)*r,(.012*r,.052*r,.05*r),rot(y=35),k=.006)],both=True,k=.006)
    s.add('forearm.L',trim,[ell(b+n*.066*r,(.016*r,.016*r,.016*r))],both=True)

def pauldron(s,J,r=1.0,lames=3,body=STONE,trim=TRIM,drop=.055,spike=0):
    a=J['upper_arm.L']; out=V(.42,.9,0); out/=np.linalg.norm(out)
    for q in range(lames):
        c=a+V(.012+.018*q,.012-drop*q*.75,0); k=1-.06*q; e=(.108*r*k,.084*r*k,.114*r*k); R=rot(z=-28-9*q)
        s.add('upper_arm.L',body,[ell(c,e,R,shell=.0065,clip=[(0,-1,0,.018)])],both=True,k=.002,tag='paul')
        s.add('upper_arm.L',trim,[ring(c+R@V(0,-.018,0),e[0]*.975,e[2]*.975,.0065,R=R)],both=True,k=.002)
    R=rot(z=-28); s.add('upper_arm.L',trim,[ring(a+V(.012,.012,0),.1*r,.084*r,.0055,R=R@rot(z=90),clip=[(1,0,0,.0)])],both=True,k=.003,tag='paul')
    if spike: s.add('upper_arm.L',trim,[cap(a+out*.08*r,a+out*(.08+spike)*r+V(.03,0,0),.02*r,.002,k=.01)],both=True,tag='paul')

def plate_leg(s,J,r=1.0,body=STONE,trim=TRIM,rough=0):
    h,k,a=J['thigh.L'],J['shin.L'],J['foot.L']
    s.add('thigh.L',body,[cap(h,k,.088*r,.062*r,k=.02),ell(h+(k-h)*.4+V(.004,0,.018),(.078*r,.16,.075*r),align(h,k),k=.03)],both=True,k=.014,rough=rough)
    L=np.linalg.norm(a-k);R=align(k,a)
    s.add('shin.L',body,[loft([(-.01,.056*r,.056*r),(.09,.064*r,.07*r,0,-.012),(.2,.055*r,.058*r,0,-.008),(L-.03,.044*r,.046*r),(L+.015,.056*r,.058*r)],at=k,R=R,k=.01)],both=True,rough=rough)
    s.add('shin.L',trim,[ring(k+(a-k)/L*(L+.012),.056*r,.058*r,.0065,R=R),cap(k+V(0,-.09,.062*r),a+V(0,.09,.046*r),.007,.005)],both=True)
    s.add('shin.L',body,[ell(k+V(0,.005,.02),(.066*r,.066*r,.058*r),k=.01),ell(k+V(.062*r,.0,.0),(.012,.05*r,.045*r),k=.006)],both=True)
    s.add('shin.L',trim,[ell(k+V(0,.005,.08*r),(.018,.03,.012)),ring(k+V(0,-.05,.004),.062*r,.064*r,.006)],both=True)
    f=a
    s.add('foot.L',body,[ell(f+V(0,-.03,.02),(.046*r,.05,.075),k=.02),ell(f+V(.006,-.052,.105),(.047*r,.034,.085),k=.03),box(f+V(0,-.076,.055),(.043*r,.009,.12),round=.008,k=.01)]
      +[ring(f+V(.004,-.045,.05+.034*q),.052*r,.04,.0045,R=rot(x=80),k=.004) for q in range(4)],both=True,k=.01)

def cuirass(s,r=1.0,body=STONE,trim=TRIM,depth=1.0,keel=.012,rough=0,dy=0):
    d=depth
    s.add('spine',body,[loft([(.98,.128*r,.108*d),(1.06,.12*r,.098*d),(1.16,.138*r,.112*d,0,.004),(1.24,.155*r,.126*d,0,.008)],k=.01)],k=.015,rough=rough)
    s.add('chest',body,[loft([(1.15,.142*r,.114*d,0,.004),(1.25,.166*r,.138*d,0,.01),(1.34,.182*r,.142*d,0,.008),(1.42,.166*r,.112*d,0,-.004),(1.47,.098*r,.08*d,0,-.012),(1.50,.07*r,.065*d,0,-.014)],k=.01),
        ell((.072*r,1.325,.098*d),(.082*r,.072,.05*d),rot(y=18),k=.03),ell((-.072*r,1.325,.098*d),(.082*r,.072,.05*d),rot(y=-18),k=.03),
        cap((0,1.18,.128*d),(0,1.40,.135*d),.012,.008,k=.03)],k=.015,rough=rough)
    s.add('chest',trim,[ring((0,1.155,.004),.146*r,.118*d,.0075),ring((0,1.475,-.012),.105*r,.09*d,.011,R=rot(x=12))],k=.004)
    # gorget
    s.add('chest',body,[loft([(1.455,.118*r,.1*d,0,-.012),(1.49,.082,.078,0,-.012),(1.535,.073,.074,0,-.01)],shell=.007)],k=.006)
    s.add('chest',trim,[ring((0,1.537,-.01),.073,.074,.006)],k=.004)
def belt(s,r=1.0,y=1.0,trim=TRIM,body=DARK,buckle=True):
    s.add('hips',body,[loft([(y-.024,.138*r,.118),(y+.024,.134*r,.114)])]); s.add('hips',trim,[ring((0,y+.026,0),.135*r,.115,.006),ring((0,y-.026,0),.14*r,.12,.006)])
    if buckle: s.add('hips',trim,[poly([(0,.045),(.04,.012),(.026,-.045),(-.026,-.045),(-.04,.012)],.012,at=(0,y,.12),round=.006)]); s.add('hips',GLOW,[ell((0,y,.134),(.013,.018,.008))])
def tassets(s,r=1.0,n=7,y0=.985,length=.23,body=STONE,trim=TRIM,skip_back=False):
    for q in range(n):
        th=2*math.pi*(q+.5)/n; x,z=math.sin(th),math.cos(th)
        if skip_back and z<-.6: continue
        R=rot(y=math.degrees(th))@rot(x=-10); c=V(x*.145*r,y0,z*.125)
        w=2*math.pi*.15*r/n*.52
        pts=[(-w*.85,0),(w*.85,0),(w*1.1,-length*.75),(0,-length),(-w*1.1,-length*.75)]
        s.add('hips',body,[poly(pts,.009,at=c,R=R,round=.004,dome=-1.2,domey=0)],k=.002,tag='skirt'); 
        for a,b in zip(pts[1:],pts[2:]+pts[:0]):
            A=c+R@V(*a,.006);B=c+R@V(*b,.006); s.add('hips',trim,[cap(A,B,.0055,.0055)],k=.002,tag='skirt')
def skirt(s,st,mat=CLOTH,folds=14,shell=.008,phase=0,hem=TRIM,rag=0,seed=1,twist=0,rough=0):
    p=[loft(st,folds=folds,phase=phase,shell=shell,twist=twist)]
    y0=st[0][0]; rng=np.random.default_rng(seed)
    if rag:
        for q in range(rag):
            th=2*math.pi*(q+rng.uniform(-.3,.3))/rag; rx,rz=st[0][1],st[0][2]; oz=st[0][4] if len(st[0])>4 else 0; h=rng.uniform(.07,.2)
            a=V(math.sin(th)*rx,y0-.03,math.cos(th)*rz+oz); p.append(cap(a*V(1.03,1,1.03),V(a[0]*.93,y0+h,a[2]*.93),rng.uniform(.028,.05),.004,op=1,k=.004))
    s.add('hips',mat,p,tag='skirt',rough=rough)
    if hem is not None and not rag:
        s.add('hips',hem,[loft([(y0-.004,*st[0][1:3],*(st[0][3:6] if len(st[0])>3 else(0,0,0))),(y0+.035,*[a+(b-a)*.035/(st[1][0]-y0) for a,b in zip((list(st[0])+[0]*6)[1:6],(list(st[1])+[0]*6)[1:6])])],folds=folds,phase=phase,shell=shell+.004,twist=twist)],tag='skirt',k=.002)
def cape(s,w=1.0,y0=.12,mat=CLOTH,hem=TRIM,rag=0,flare=1.0,seed=3,top=1.44,folds=13):
    st=[(y0,.36*w*flare,.2*flare,0,-.17,.03),(.5,.31*w,.16,0,-.13,.024),(.95,.25*w,.13,0,-.075,.014),(1.25,.215*w,.13,0,-.04,.006),(top,.15*w,.11,0,-.02,0)]
    cl_=[(0,0,1,-.055)]
    p=[loft(st,folds=folds,shell=.009,clip=cl_)]; rng=np.random.default_rng(seed)
    for q in range(rag):
        th=math.pi+(q-(rag-1)/2)/rag*2.6; h=rng.uniform(.1,.34); a=V(math.sin(th)*.36*w*flare,y0-.03,math.cos(th)*.2*flare-.17)
        p.append(cap(a,V(a[0]*.9,y0+h,a[2]*.96),rng.uniform(.03,.055),.004,op=1,k=.004))
    s.add('cape1',mat,p,tag='cape',k=.003)
    if not rag and hem is not None: s.add('cape1',hem,[loft([(y0-.004,.361*w*flare,.201*flare,0,-.17,.03),(y0+.045,.356*w*flare,.197*flare,0,-.166,.0295)],folds=folds,shell=.013,clip=cl_)],tag='cape',k=.002)
def crown(s,c,r,h=.07,n=8,mat=TRIM,gem=GLOW,spread=1.12,R=None,bone='head',band=.02,rz=None):
    R=np.eye(3) if R is None else R; rz=rz or r
    s.add(bone,mat,[loft([(-band,r,rz),(band,r*1.02,rz*1.02)],at=c,R=R,shell=.006),ring(c+R@V(0,-band,0),r,rz,.007,R=R),ring(c+R@V(0,band,0),r*1.02,rz*1.02,.006,R=R)],k=.003)
    for q in range(n):
        th=2*math.pi*q/n; H=h*(1 if q%2==0 else .62)*(1.35 if q==0 else 1); d=V(math.sin(th)*r,0,math.cos(th)*rz)
        Rq=R@rot(y=math.degrees(th))@rot(x=8*(spread-1)/.12)
        s.add(bone,mat,[poly([(-r*.3,0),(r*.3,0),(r*.13,H*.5),(0,H),(-r*.13,H*.5)],.0065,at=c+R@(d*1.01+V(0,band*.6,0)),R=Rq,round=.003)],k=.004)
        s.add(bone,mat,[ell(c+R@(d*1.01+V(0,band*.6,0))+Rq@V(0,H,0),(.009,.009,.009))],k=.004)
        if q%2==0: s.add(bone,gem,[ell(c+R@(d*1.06),(.011,.013,.009),R@rot(y=math.degrees(th)))],k=.002)

# ---- bones -----------------------------------------------------------------
def bone_limb(a,b,r,k=.012): 
    d=(V(*b)-V(*a)); L=np.linalg.norm(d); d/=L; o=np.cross(d,V(0,0,1)); o/=np.linalg.norm(o)+1e-9
    return [cap(a+d*r*.8,b-d*r*.8,r*.62,r*.55,k=k),ell(a+o*r*.45+d*r*.3,(r*.85,)*3,k=k),ell(a-o*r*.45+d*r*.3,(r*.8,)*3,k=k),ell(b+o*r*.5-d*r*.2,(r*.85,)*3,k=k),ell(b-o*r*.5-d*r*.2,(r*.85,)*3,k=k)]
def skel_body(s,J,r=1.0,ribs=6,rough=.0025,wide=1.0):
    B=STONE
    for y in np.arange(1.0,1.56,.042): 
        bn='hips' if y<1.06 else 'spine' if y<1.2 else 'chest' if y<1.49 else 'neck'
        z=-.045-.035*math.sin((y-1.0)/.5*math.pi); s.add(bn,B,[ell((0,y,z),(.026*r,.017,.027*r),k=.006),cap((0,y,z),(0,y-.012,z-.052),.011,.006,k=.01),cap((-.036*r,y,z-.012),(.036*r,y,z-.012),.008,.008,k=.01)],k=.008,rough=rough)
    for q in range(ribs):
        t=q/(ribs-1); y=1.215+.215*t; rx=(.142+.03*math.sin(t*math.pi))*wide*(1-.28*t*t); rz=.105*(1-.18*t)
        s.add('chest' if q>0 else 'spine',B,[ring((0,y-.012,.005),rx,rz,.0125*r,.016*r,R=rot(x=16),clip=[(0,0,1,rz*(1.1 if q>1 else .55+.2*q))])],k=.008,rough=rough)
    s.add('chest',B,[loft([(1.23,.012,.008),(1.27,.02,.011),(1.36,.022,.012),(1.42,.034,.013)],at=(0,0,.098),R=rot(x=-6)@np.eye(3))],k=.012,rough=rough) if False else s.add('chest',B,[cap((0,1.25,.112),(0,1.40,.078),.017,.023,flat=.6)],k=.012,rough=rough)
    s.add('chest',B,[cap((.015,1.425,.075),J['upper_arm.L']+V(-.012,.012,.012),.012*r,.014*r,k=.01),poly([(0,0),(.1,.01),(.03,-.15)],.008,at=(.055,1.42,-.085),R=rot(y=-20,x=8),round=.006)],both=True,k=.012,rough=rough)
    s.add('hips',B,[ell((.062,1.0,-.01),(.062*r,.07*r,.028),rot(y=38,z=-20),k=.02),ell((.045,.935,.0),(.03,.04,.03),k=.02),cap((.0,.93,.055),(.07,.96,.03),.014,.02,k=.02)],both=True,k=.02,rough=rough)
    s.add('hips',B,[ell((0,.985,-.045),(.045,.065,.03))],k=.03,rough=rough)
def skel_arm(s,J,r=1.0,rough=.002):
    a,b,c=J['upper_arm.L'],J['forearm.L'],J['hand.L']; o=V(.016,0,.0)
    s.add('upper_arm.L',STONE,bone_limb(a,b,.030*r)+[ell(a,(.034*r,)*3,k=.01)],both=True,rough=rough)
    s.add('forearm.L',STONE,[cap(b+o,c+o*.9,.016*r,.013*r,k=.004),cap(b-o,c-o*.9,.013*r,.015*r,k=.004),ell(b+V(0,0,-.012),(.026*r,)*3,k=.012),ell(c,(.03*r,.018*r,.02*r),k=.012)],both=True,rough=rough)
def skel_leg(s,J,r=1.0,rough=.002):
    h,k,a=J['thigh.L'],J['shin.L'],J['foot.L']
    s.add('thigh.L',STONE,bone_limb(h,k,.036*r)+[ell(h,(.038*r,)*3,k=.01)],both=True,rough=rough)
    s.add('shin.L',STONE,bone_limb(k,a,.031*r)+[cap(k+V(.026,-.03,-.015),a+V(.022,.02,-.008),.011,.012,k=.006),ell(k+V(0,.0,.032),(.024,.03,.014),k=.006)],both=True,rough=rough)
    p=[ell(a+V(0,-.035,-.03),(.024,.032,.036),k=.02),ell(a+V(0,-.03,.03),(.032,.026,.05),k=.02)]
    for q in range(4): x=(q-1.5)*.019; p+=[cap(a+V(x*.6,-.045,.05),a+V(x*1.35,-.062,.125),.011,.0085,k=.008),cap(a+V(x*1.35,-.062,.128),a+V(x*1.5,-.072,.168),.0095,.006,k=.004)]
    s.add('foot.L',STONE,p,both=True,rough=rough)
def skull(s,at,sc=1.0,rough=.0015,jaw=.0,eyes=GLOW,horns=0):
    a=V(*at); q=lambda x,y,z: a+V(x,y,z)*sc; e=lambda *r:[v*sc for v in r]
    s.add('head',STONE,[ell(q(0,.135,-.018),e(.076,.082,.097),k=.0),ell(q(0,.085,.035),e(.058,.06,.05),k=.03*sc),ell(q(.05,.072,.045),e(.022,.016,.034),rot(y=-25),k=.018*sc),ell(q(-.05,.072,.045),e(.022,.016,.034),rot(y=25),k=.018*sc),
        ell(q(.03,.122,.068),e(.034,.012,.018),rot(z=-12),k=.014*sc),ell(q(-.03,.122,.068),e(.034,.012,.018),rot(z=12),k=.014*sc),box(q(0,.032,.052),e(.031,.022,.024),round=.012*sc,k=.02*sc),
        ell(q(.031,.094,.083),e(.0205,.0185,.032),rot(z=-14),k=.006*sc,op=1),ell(q(-.031,.094,.083),e(.0205,.0185,.032),rot(z=14),k=.006*sc,op=1),poly([(0,.026),(.014,-.012),(0,-.006),(-.014,-.012)],.03*sc,at=q(0,.06,.09),round=.002,op=1,k=.004*sc),
        ell(q(.062,.105,.02),e(.012,.03,.028),k=.016*sc,op=1),ell(q(-.062,.105,.02),e(.012,.03,.028),k=.016*sc,op=1)]
        +[box(q(x*.0098,.012,.078-abs(x)*.0035),e(.0012,.016,.012),round=.0005,op=1,k=.002) for x in(-2.5,-1.5,-.5,.5,1.5,2.5)],rough=rough)
    j=lambda x,y,z: q(x,y-jaw,z)
    s.add('jaw',STONE,[cap(j(.05,.055,.0),j(.043,.0,.012),.012*sc,.013*sc,k=.01),cap(j(-.05,.055,.0),j(-.043,.0,.012),.012*sc,.013*sc,k=.01),cap(j(.043,.0,.012),j(.014,-.022,.066),.013*sc,.015*sc,k=.012),cap(j(-.043,.0,.012),j(-.014,-.022,.066),.013*sc,.015*sc,k=.012),box(j(0,-.012,.07),e(.021,.013,.009),round=.006*sc,k=.012)]
        +[box(j(x*.0088,.0,.08-abs(x)*.003),e(.0012,.012,.01),round=.0005,op=1,k=.002) for x in(-1.5,-.5,.5,1.5)],rough=rough)
    if eyes is not None: s.add('head',eyes,[ell(q(.031,.092,.062),e(.0125,.0115,.012))],both=False); s.add('head',eyes,[ell(q(-.031,.092,.062),e(.0125,.0115,.012))])
    if horns:
        for sg in(1,-1):
            pts=[q(sg*.055,.165,.0),q(sg*.115,.195,-.02),q(sg*.15,.255,-.02),q(sg*.135,.33,.012)]
            s.add('head',DARK,[cap(pts[n],pts[n+1],(.026-.008*n)*sc,(.018-.0075*n)*sc,k=.02) for n in range(3)],k=.01)
def hood(s,at,sc=1.0,mat=CLOTH,rag=False):
    a=V(*at)
    s.add('head',mat,[ell(a+V(0,.115,-.03)*sc,(.108*sc,.135*sc,.13*sc),k=.0),cap(a+V(0,.2,-.07)*sc,a+V(0,.215,-.17)*sc,.05*sc,.012*sc,k=.05),loft([(-.07,.17,.135,0,-.02,.01),(.0,.115,.105,0,-.015,.006),(.07,.098,.1,0,-.02,0)],at=a,folds=9,k=.03),
      ell(a+V(0,.085,.085)*sc,(.077*sc,.112*sc,.125*sc),k=.012,op=1),ell(a+V(0,.1,-.01)*sc,(.092*sc,.112*sc,.112*sc),k=.01,op=1)],k=.004)
    # rim roll
    s.add('head',TRIM,[ring(a+V(0,.088,.066)*sc,.083*sc,.117*sc,.007,R=rot(x=82))],k=.004)
