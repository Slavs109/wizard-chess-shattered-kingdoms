from kit import *
import legion, undead
HB=['h_body','h_chest','h_neck1','h_neck2','h_head','h_jaw','h_fu.L','h_fl.L','h_fh.L','h_fu.R','h_fl.R','h_fh.R','h_bu.L','h_bm.L','h_bl.L','h_bh.L','h_bu.R','h_bm.R','h_bl.R','h_bh.R','h_tail1','h_tail2']
HP={'h_body':'root','h_chest':'h_body','h_neck1':'h_chest','h_neck2':'h_neck1','h_head':'h_neck2','h_jaw':'h_head','h_fu':'h_chest','h_fl':'h_fu','h_fh':'h_fl','h_bu':'h_body','h_bm':'h_bu','h_bl':'h_bm','h_bh':'h_bl','h_tail1':'h_body','h_tail2':'h_tail1','hips':'h_body'}
OFF=V(0,.46,-.04)
def hjoints():
    J={'h_body':V(0,1.12,-.42),'h_chest':V(0,1.12,.2),'h_neck1':V(0,1.30,.46),'h_neck2':V(0,1.62,.66),'h_head':V(0,1.86,.76),'h_jaw':V(0,1.80,.82),
     'h_fu.L':V(.13,.98,.36),'h_fl.L':V(.13,.56,.37),'h_fh.L':V(.13,.17,.35),'h_bu.L':V(.135,1.08,-.5),'h_bm.L':V(.15,.80,-.40),'h_bl.L':V(.14,.54,-.62),'h_bh.L':V(.14,.17,-.57),'h_tail1':V(0,1.24,-.74),'h_tail2':V(0,.95,-.93)}
    for k in list(J):
        if k.endswith('.L'): J[k[:-1]+'R']=J[k]*V(-1,1,1)
    return {k:J[k] for k in HB}
def rider(sh):
    J=joints(sh); 
    J['thigh.L']=V(.09,.96,.0); J['shin.L']=V(.285,.80,.27); J['foot.L']=V(.30,.40,.13); J['cape2']=V(0,1.05,-.22); J['cape3']=V(0,.82,-.36)
    for k in('thigh','shin','foot'): J[k+'.R']=J[k+'.L']*V(-1,1,1)
    return J
def make(sh):
    J=rider(sh); H=hjoints(); allJ={'root':V(0,0,0)}; allJ.update(H); allJ.update({k:v+OFF for k,v in J.items() if k!='root'})
    s=Statue(allJ); return s,J,H,allJ
LEG_F=[('h_fu.L','h_fl.L'),('h_fl.L','h_fh.L')]; LEG_B=[('h_bu.L','h_bm.L'),('h_bm.L','h_bl.L'),('h_bl.L','h_bh.L')]
def hoof(s,c,bone,mat=DARK,r=1.0): s.add(bone,mat,[loft([(-.165,.066*r,.075*r,0,.045),(-.10,.052*r,.056*r,0,.02),(-.085,.044*r,.046*r,0,.012)],at=c)],both=True)
def warhorse(s,H):
    B=STONE
    s.add('h_body',B,[ell((0,1.10,-.44),(.225,.255,.31),k=.0),ell((0,1.07,-.12),(.215,.235,.33),k=.12),ell((.09,1.05,-.56),(.13,.21,.18),k=.08),ell((-.09,1.05,-.56),(.13,.21,.18),k=.08)],k=.05)
    s.add('h_chest',B,[ell((0,1.07,.16),(.215,.25,.3),k=.0),ell((.075,1.0,.4),(.115,.16,.12),k=.07),ell((-.075,1.0,.4),(.115,.16,.12),k=.07),ell((0,1.28,.2),(.09,.09,.2),k=.09)],k=.05)
    n1,n2,h=H['h_neck1'],H['h_neck2'],H['h_head']
    s.add('h_neck1',B,[cap(n1+V(0,-.13,-.08),n2,.175,.115,k=.08,flat=1.25,fwd=(0,.5,-1))],k=.07); s.add('h_neck2',B,[cap(n2+V(0,-.05,-.02),h+V(0,-.02,-.02),.12,.085,k=.05,flat=1.25,fwd=(0,.5,-1))],k=.05)
    d=V(0,-.62,.78); d/=np.linalg.norm(d); R=align(h,h+d,(0,1,.8))
    s.add('h_head',B,[loft([(-.03,.075,.085),(.08,.088,.112,0,-.012),(.2,.062,.078,0,.004),(.33,.047,.052,0,.012),(.42,.05,.052,0,.006),(.455,.03,.034,0,0)],at=h,R=R),ell(h+R@V(.06,.09,.045),(.028,.045,.026),R,k=.02),ell(h+R@V(-.06,.09,.045),(.028,.045,.026),R,k=.02),
        ell(h+R@V(.068,.1,.03),(.014,.022,.016),R,op=1,k=.008),ell(h+R@V(-.068,.1,.03),(.014,.022,.016),R,op=1,k=.008),ell(h+R@V(.036,.415,.03),(.012,.02,.013),R,op=1,k=.008),ell(h+R@V(-.036,.415,.03),(.012,.02,.013),R,op=1,k=.008)],k=.03)
    s.add('h_jaw',B,[cap(h+R@V(0,.07,-.07),h+R@V(0,.39,-.035),.05,.024,k=.02,flat=.8)],k=.015); s.add('h_head',GLOW,[ell(h+R@V(g*.066,.1,.032),(.012,.018,.012),R) for g in(1,-1)])
    s.add('h_head',B,[loft([(0,.022,.016),(.05,.026,.014,0,.006),(.12,.004,.004)],at=h+V(.045,.05,-.03),R=rot(z=-12,x=-8))],both=True,k=.012)
    for (a,b),(r1,r2) in zip(LEG_F,((.105,.058),(.05,.04))): s.add(a,B,[cap(H[a],H[b],r1,r2,k=.03)],both=True,k=.035)
    s.add('h_fl.L',B,[ell(H['h_fl.L'],(.058,.062,.06),k=.02)],both=True,k=.02)
    for (a,b),(r1,r2) in zip(LEG_B,((.155,.105),(.105,.055),(.056,.041))): s.add(a,B,[cap(H[a],H[b],r1,r2,k=.03)],both=True,k=.05)
    for q in('h_fh.L','h_bh.L'): s.add(q,B,[ell(H[q],(.05,.05,.052)),cap(H[q],H[q]+V(0,-.085,.03),.044,.05,k=.02)],both=True,k=.02); hoof(s,H[q],q,TRIM)
    # mane and tail in carved locks
    rng=np.random.default_rng(2); L=[]
    for q in range(15):
        t=q/14; A=(n1+V(0,.09,-.16))*(1-t)+(h+V(0,.07,-.07))*t; g=1 if q%2 else -1; L+=[cap(A,A+V(g*.06,-.03,-.05),.03,.03,k=.02),cap(A+V(g*.06,-.03,-.05),A+V(g*.1,-.17-rng.uniform(0,.07),-.06),.03,.004,k=.015)]
    s.add('h_neck1',CLOTH,L[:16],k=.006); s.add('h_neck2',CLOTH,L[16:],k=.006)
    t1,t2=H['h_tail1'],H['h_tail2']; s.add('h_tail1',CLOTH,[loft([(0,.035,.03),(.12,.055,.05,0,0,.006),(.36,.075,.06,0,0,.012)],at=t1,R=align(t1,t2),folds=9,twist=6)],k=.02); s.add('h_tail2',CLOTH,[loft([(-.02,.072,.058,0,0,.012),(.2,.07,.055,0,0,.014),(.5,.012,.012,0,0,.003)],at=t2,R=align(t2,t2+V(0,-1,-.1)),folds=9,twist=6)],k=.02)
    return R
def barding(s,H,R,mat=STONE,trim=TRIM):
    h=H['h_head']
    # chanfron, crinet, peytral, crupper
    s.add('h_head',mat,[loft([(-.02,.08,.095),(.09,.095,.125,0,-.01),(.2,.07,.09,0,.004),(.34,.054,.064,0,.012)],at=h,R=R,shell=.008,clip=[(0,0,-1,-.02)]),ell(h+R@V(.075,.1,.05),(.03,.034,.03),R,op=1,k=.004),ell(h+R@V(-.075,.1,.05),(.03,.034,.03),R,op=1,k=.004)],k=.003)
    s.add('h_head',trim,[cap(h+R@V(0,.0,.09),h+R@V(0,.33,.078),.011,.008),ring(h+R@V(0,.34,.012),.056,.066,.007,R=R,clip=[(0,0,-1,-.01)]),cap(h+R@V(0,.09,.11),h+R@V(0,.03,.29),.02,.002,k=.01)],k=.004); s.add('h_head',GLOW,[ell(h+R@V(0,.15,.105),(.016,.026,.01),R)])
    n1,n2=H['h_neck1'],H['h_neck2']; ax=h-n1; Rn=align(n1,n2+V(0,.06,.03),(0,.5,-1))
    for q in range(5):
        s.add('h_neck1' if q<3 else 'h_neck2',mat,[ring(n1+Rn@V(0,.06+.085*q,0),.158-.012*q,.2-.017*q,.011,.044,R=Rn,clip=[(0,0,-1,-.02)])],k=.002); s.add('h_neck1' if q<3 else 'h_neck2',trim,[ring(n1+Rn@V(0,.022+.085*q,0),.166-.012*q,.208-.017*q,.006,R=Rn,clip=[(0,0,-1,-.02)])],k=.002)
    for bn,z,sg in(('h_chest',.2,1),('h_body',-.42,-1)):
        st=[(-.36,.285,.33,0,0,.016),(-.18,.262,.31,0,0,.01),(.0,.24,.30),(.14,.2,.27),(.2,.12,.2)]
        c=[(0,0,-sg,-.03)]
        s.add(bn,CLOTH,[loft(st,at=(0,1.08,z+sg*.03),folds=15,shell=.009,clip=c)],k=.002,tag='bard'); s.add(bn,trim,[loft([(-.365,.286,.331,0,0,.016),(-.33,.282,.327,0,0,.0155)],at=(0,1.08,z+sg*.03),folds=15,shell=.013,clip=c),ring((0,1.08,z+sg*.03),.243,.303,.008,clip=c)],k=.002,tag='bard')
        s.add(bn,mat,[loft([(-.04,.252,.312),(.06,.232,.298),(.15,.2,.27),(.2,.13,.21)],at=(0,1.08,z+sg*.03),shell=.012,clip=c)],k=.002)
        s.add(bn,trim,[ell((0,1.10,z+sg*.345),(.045,.05,.016)),ell((.16,1.10,z+sg*.27),(.026,.03,.026)),ell((-.16,1.10,z+sg*.27),(.026,.03,.026))]); s.add(bn,GLOW,[ell((0,1.10,z+sg*.36),(.02,.024,.01))])
def saddle(s,mat=DARK):
    s.add('h_body',mat,[ell((0,1.30,-.06),(.2,.075,.25),k=.02),cap((-.1,1.36,-.29),(.1,1.36,-.29),.05,.05,k=.06),cap((-.05,1.38,.15),(.05,1.38,.15),.035,.035,k=.05)],k=.01); s.add('h_body',CLOTH,[loft([(.86,.262,.21,0,0,.004),(1.1,.236,.215),(1.3,.16,.2),(1.36,.08,.16)],at=(0,0,-.08),folds=9,shell=.007)],k=.002); s.add('h_body',TRIM,[loft([(.855,.263,.211,0,0,.004),(.885,.26,.211,0,0,.004)],at=(0,0,-.08),folds=9,shell=.011),cap((-.11,1.40,-.3),(.11,1.40,-.3),.012,.012)],k=.002)
def legion_knight():
    s,J,H,A=make(.97); R=warhorse(s,H); barding(s,H,R); saddle(s); s.off=OFF
    cuirass(s,.98); belt(s,.96); plate_arm(s,J,.98); pauldron(s,J,1.0,lames=3); plate_leg(s,J,.95); fist(s,J)
    s.add('hips',STONE,[ell((0,.96,0),(.13,.08,.12))],k=.02); s.add('chest',TRIM,legion.sun(0,1.335,.168,.045,8),k=.003)
    h=J['head']; c=h+V(0,.125,0)
    s.add('neck',STONE,[cap(V(0,1.46,-.012),h+V(0,.03,-.01),.062,.06)],k=.01)
    # sallet with pointed visor and flowing plume
    s.add('head',STONE,[loft([(-.12,.09,.098),(-.05,.099,.118),(.03,.1,.12),(.085,.08,.098),(.125,.035,.05),(.135,.01,.015)],at=c),loft([(-.115,.088,.12,0,.01),(-.045,.1,.165,0,.012),(.02,.105,.13,0,.004),(.05,.1,.118)],at=c,shell=.009,clip=[(0,0,-1,-.02)]),box(c+V(0,.022,.15),(.08,.0075,.09),round=.003,op=1,k=.003)]+[box(c+V(g*(.028+.016*q),-.045,.15),(.0042,.026,.05),R=rot(y=g*28),round=.002,op=1,k=.002) for g in(1,-1) for q in range(3)],k=.003)
    s.add('head',TRIM,[ring(c+V(0,-.118,.004),.092,.108,.0085),cap(c+V(0,.05,.12),c+V(0,-.1,.125),.008,.006),cap(c+V(0,.1,.08),c+V(0,.14,-.05),.012,.014),ell(c+V(.103,.03,0),(.012,.024,.024)),ell(c+V(-.103,.03,0),(.012,.024,.024))],k=.004); s.add('head',GLOW,[box(c+V(0,.022,.108),(.07,.006,.006),round=.002)])
    s.add('head',CLOTH,[loft([(0,.02,.02),(.1,.05,.045,0,0,.01),(.25,.07,.055,0,-.03,.018),(.42,.05,.04,0,-.1,.014),(.55,.008,.008,0,-.2,.002)],at=c+V(0,.13,-.05),R=rot(x=-118),folds=7,twist=5)],k=.006)
    cape(s,.98,y0=.80,flare=.86,top=1.44); return s,A
def undead_knight():
    s,J,H,A=make(1.0); B=STONE; q0=.003
    # skeletal steed
    for t in np.linspace(0,1,13): 
        z=-.62+1.0*t; s.add('h_body' if t<.6 else 'h_chest',B,[ell((0,1.24+.02*math.sin(t*3.1),z),(.036,.03,.036)),cap((0,1.25,z),(0,1.33+.04*(t>.7),z-.03),.014,.008,k=.012)],k=.01,rough=q0)
    for q in range(8):
        z=-.22+.085*q; k_=1-.05*abs(q-4); s.add('h_body' if q<4 else 'h_chest',B,[ring((0,1.06,z),.185*k_,.2*k_,.0165,.02,R=rot(x=90-8))],k=.01,rough=q0)
    s.add('h_chest',B,[cap((0,.87,-.05),(0,.90,.4),.026,.03,k=.02),ell((.1,1.12,.36),(.035,.16,.1),rot(x=-20,z=10),k=.02),ell((-.1,1.12,.36),(.035,.16,.1),rot(x=-20,z=-10),k=.02)],k=.015,rough=q0)
    s.add('h_body',B,[ell((.085,1.16,-.56),(.05,.09,.16),rot(x=25,z=20),k=.03),ell((-.085,1.16,-.56),(.05,.09,.16),rot(x=25,z=-20),k=.03),ell((0,1.2,-.6),(.05,.04,.1),k=.03)],k=.02,rough=q0)
    s.add('h_body',GLOW,[ell((0,1.05,.02),(.06,.07,.1))]); 
    n0,n2,h=H['h_neck1'],H['h_neck2'],H['h_head']; P=[n0+V(0,-.04,-.04),n0+V(0,.1,.06),n0+V(0,.21,.13),n2,n2+V(0,.13,.06),h]
    for q in range(5):
        for t in(0,.5): c=P[q]*(1-t)+P[q+1]*t; s.add('h_neck1' if q<3 else 'h_neck2',B,[ell(c,(.05-.003*q,.042,.055)),cap(c,c+V(0,.05,-.09),.016,.007,k=.015),cap(c+V(-.06,0,0),c+V(.06,0,0),.012,.012,k=.015)],k=.014,rough=q0)
    d=V(0,-.62,.78); d/=np.linalg.norm(d); R=align(h,h+d,(0,1,.8))
    s.add('h_head',B,[loft([(-.03,.062,.07),(.08,.075,.09,0,.0),(.2,.045,.055,0,.02),(.33,.034,.034,0,.026),(.42,.036,.03,0,.018),(.45,.02,.018,0,.012)],at=h,R=R)]+[ell(h+R@V(g*.055,.1,.03),(.035,.046,.035),R,op=1,k=.01) for g in(1,-1)]+[ell(h+R@V(g*.026,.36,.045),(.013,.05,.018),R,op=1,k=.01) for g in(1,-1)]+[cap(h+R@V(g*.062,.02,-.02),h+R@V(g*.05,.2,-.012),.012,.01,k=.012) for g in(1,-1)],k=.01,rough=q0)
    s.add('h_jaw',B,[cap(h+R@V(g*.045,.01,-.06),h+R@V(g*.045,.1,-.105),.018,.022,k=.02) for g in(1,-1)]+[cap(h+R@V(g*.045,.1,-.105),h+R@V(g*.014,.4,-.038),.02,.012,k=.02) for g in(1,-1)],k=.01,rough=q0); s.add('h_head',GLOW,[ell(h+R@V(g*.045,.1,.032),(.018,.024,.018),R) for g in(1,-1)])
    s.add('h_head',DARK,[cap(h+R@V(0,.05,.07),h+R@V(0,-.02,.2),.026,.016,k=.02),cap(h+R@V(0,-.02,.2),h+R@V(0,.04,.33),.016,.002,k=.02)],k=.01,rough=q0)
    for a,b in LEG_F+LEG_B: s.add(a,B,bone_limb(H[a],H[b],.052 if a in('h_fu.L','h_bu.L','h_bm.L') else .042,k=.02),both=True,k=.012,rough=q0)
    for q in('h_fh.L','h_bh.L'): s.add(q,B,[cap(H[q],H[q]+V(0,-.09,.025),.036,.034,k=.02)],both=True,k=.012,rough=q0); hoof(s,H[q],q,DARK,.95)
    rng=np.random.default_rng(5)
    for q in range(12):
        t=q/11; Aa=(n0+V(0,.08,-.15))*(1-t)+(h+V(0,.06,-.07))*t; g=1 if q%2 else -1; s.add('h_neck1' if t<.55 else 'h_neck2',CLOTH,[cap(Aa,Aa+V(g*.03,.02,-.1),.022,.018,k=.02),cap(Aa+V(g*.03,.02,-.1),Aa+V(g*.07,-.08-rng.uniform(0,.1),-.2),.018,.002,k=.02)],k=.006)
    t1,t2=H['h_tail1'],H['h_tail2']; s.add('h_tail1',B,[ell(t1*(1-t)+t2*t,(.026,.03,.026)) for t in np.linspace(0,1,7)],k=.012); s.add('h_tail2',CLOTH,[cap(t2,t2+V(rng.uniform(-.09,.09),-rng.uniform(.25,.5),-rng.uniform(0,.2)),.024,.002,k=.02) for q in range(8)],k=.006)
    st=[(-.42,.29,.34,0,0,.022),(-.2,.255,.31,0,0,.012),(.0,.235,.29),(.14,.2,.27),(.2,.12,.2)]
    for bn,z,sg in(('h_chest',.18,1),('h_body',-.42,-1)):
        p=[loft(st,at=(0,1.08,z+sg*.03),folds=13,shell=.008,clip=[(0,0,-sg,-.03)])]
        for q in range(9):
            th=(q-4)*.36+(0 if sg>0 else math.pi); a=V(math.sin(th)*.29,.63,math.cos(th)*.34+z+sg*.03); p.append(cap(a,V(a[0]*.92,.63+rng.uniform(.12,.34),(a[2]-z)*.95+z),rng.uniform(.035,.06),.004,op=1,k=.004))
        s.add(bn,CLOTH,p,k=.002,tag='bard',rough=.002)
    saddle(s); s.off=OFF
    skel_body(s,J,1.05); skel_arm(s,J,1.1); fist(s,J,bone=True); skel_leg(s,J,1.05); pauldron(s,J,.98,lames=2,body=DARK)
    s.add('chest',DARK,[loft([(1.16,.145,.12,0,.004),(1.3,.18,.14,0,.006),(1.42,.15,.105,0,-.006)],shell=.009),ell((.05,1.22,.13),(.05,.06,.05),op=1,k=.01),ell((-.07,1.34,.14),(.03,.07,.05),rot(z=25),op=1,k=.01)],rough=.003); s.add('chest',TRIM,[ring((0,1.165,0),.147,.122,.009),ring((0,1.42,-.006),.15,.106,.009)],rough=.001)
    belt(s,.95,buckle=False); h=J['head']+V(0,-.01,.02); s.add('neck',STONE,[cap((0,1.49,-.03),h+V(0,.05,-.02),.02,.02)]); skull(s,h,1.05,jaw=.004)
    c=h+V(0,.13,-.01); s.add('head',DARK,[loft([(-.08,.1,.115),(.0,.1,.12),(.07,.085,.102),(.115,.03,.04)],at=c,shell=.009),ell(c+V(0,-.05,.13),(.07,.075,.08),op=1,k=.006)],rough=.002,k=.003); s.add('head',TRIM,[ring(c+V(0,.02,0),.101,.121,.009)]+[cap(c+V(g*.1,.03,0),c+V(g*.17,.12,-.05),.022,.013,k=.02) for g in(1,-1)]+[cap(c+V(g*.17,.12,-.05),c+V(g*.15,.24,-.03),.013,.001,k=.02) for g in(1,-1)],k=.006)
    hood(s,h+V(0,-.02,-.02),1.16) if False else None
    cape(s,1.0,y0=.76,rag=9,flare=.9,hem=None); return s,A
