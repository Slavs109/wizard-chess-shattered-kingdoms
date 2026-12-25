from kit import *
RG=.0035
def tatter(s,y0,r,top=1.0,rag=11,seed=2,mat=CLOTH,folds=13):
    skirt(s,[(y0,r,r*.86,0,-.01,.018),((y0+top)/2,r*.76,r*.66,0,0,.012),(top,.125,.105)],mat=mat,folds=folds,rag=rag,seed=seed,hem=None)
def pawn():
    J=joints(.95); s=Statue(J); skel_body(s,J,1.05); skel_arm(s,J,1.1); skel_leg(s,J,1.1); fist(s,J,bone=True)
    h=J['head']; s.add('neck',STONE,[cap((0,1.49,-.03),h+V(0,.05,-.02),.02,.02)],k=.01); skull(s,h,1.12,jaw=.012); belt(s,.88,buckle=False); tatter(s,.6,.2,rag=10)
    # split kettle helm, one shoulder plate, broken chest strap
    c=h+V(0,.2,-.018)
    s.add('head',DARK,[loft([(-.035,.155,.17),(-.02,.1,.118),(.03,.095,.11),(.07,.07,.082),(.098,.02,.025)],at=c,R=rot(x=-7,z=4),shell=.007),cap(c+V(.09,-.06,.12),c+V(.035,.11,.05),.016,.004,op=1,k=.004)],rough=.004)
    s.add('head',TRIM,[ring(c+V(0,-.034,0),.155,.17,.0065,R=rot(x=-7,z=4))],rough=.003)
    a=J['upper_arm.L']; s.add('upper_arm.L',DARK,[ell(a+V(.012,.015,0),(.098,.08,.105),rot(z=-28),shell=.007,clip=[(0,-1,0,.02)]),cap(a+V(.1,.1,.08),a+V(.04,-.02,.09),.014,.004,op=1)],rough=.004); s.add('upper_arm.L',TRIM,[ring(a+V(.003,-.004,0),.095,.103,.006,R=rot(z=-28))],rough=.003)
    s.add('chest',DARK,[loft([(1.23,.15,.12,0,.004),(1.33,.176,.13,0,.004),(1.44,.12,.09,0,-.01)],shell=.008,clip=[(-.75,.62,0,.72),(0,0,-1,-.0)])],rough=.004,k=.004)
    s.add('chest',TRIM,[cap((.15,1.42,.06),(-.12,1.2,.115),.012,.012,flat=.6),ell((.0,1.31,.115),(.022,.022,.012))],k=.004,rough=.002)
    for g in('L','R'):
        k=J['shin.'+g]; a_=J['foot.'+g]
    s.add('shin.L',DARK,[loft([(.06,.058,.062,0,-.004),(.2,.054,.056),(.33,.05,.05)],at=J['shin.L'],R=align(J['shin.L'],J['foot.L']),shell=.006,clip=[(0,0,-1,.0)])],rough=.004)
    return s,J
def rook():
    J=joints(1.36,1.12,1.25); s=Statue(J); R0=.007
    # a golem of gravestones and bone
    s.add('spine',STONE,[loft([(.95,.17,.14),(1.08,.15,.125),(1.24,.2,.15)],folds=0)],rough=R0,k=.02); skel_body(s,J,1.35,wide=1.28)
    s.add('chest',DARK,[ell((0,1.33,-.03),(.23,.16,.14),k=.02),ell((.12,1.42,-.07),(.13,.1,.12),k=.04),ell((-.12,1.42,-.07),(.13,.1,.12),k=.04)],rough=.01,freq=14)
    s.add('chest',GLOW,[ell((0,1.32,.075),(.05,.06,.045))]); 
    a,b,c=J['upper_arm.L'],J['forearm.L'],J['hand.L']
    s.add('upper_arm.L',STONE,[cap(a,b,.09,.07,k=.02)],both=True,rough=R0,freq=16,k=.015); s.add('forearm.L',STONE,[loft([(0,.07,.07),(.1,.095,.09),(.22,.08,.078)],at=b,R=align(b,c)),box(b+V(.055,-.09,0),(.028,.085,.062),align(b,c),round=.012,k=.02)],both=True,rough=R0,freq=16)
    s.add('forearm.L',TRIM,[ring(b+(c-b)*q,.092,.09,.011,R=align(b,c)) for q in(.3,.75)],both=True,rough=.002); fist(s,J,r=1.5); skel_leg(s,J,1.5)
    for q,m in(('L',1),):
        k,f_=J['shin.L'],J['foot.L']; h_=J['thigh.L']
        s.add('thigh.L',STONE,[cap(h_,k,.105,.08,k=.02)],both=True,rough=R0,freq=16,k=.012); s.add('shin.L',STONE,[loft([(0,.08,.08),(.12,.098,.1),(.33,.075,.075),(.42,.09,.09)],at=k,R=align(k,f_))],both=True,rough=R0,freq=16); s.add('foot.L',DARK,[box(f_+V(.0,-.04,.045),(.075,.04,.125),round=.02)],both=True,rough=.006); s.add('shin.L',TRIM,[ring(k+(f_-k)*.8,.085,.085,.01)],both=True)
    # gravestone shoulders: arch-topped slabs, cracked, with a cross
    g=[(-.105,-.12),(.105,-.12),(.105,.08),(.085,.14),(.045,.178),(0,.19),(-.045,.178),(-.085,.14),(-.105,.08)]
    for dz,yw,sc in((.075,12,1),(-.065,-12,.92)):
        s.add('upper_arm.L',STONE,[poly([(x*sc,y*sc) for x,y in g],.034,at=a+V(.045,.06,dz),R=rot(z=-16,y=yw),round=.008),poly([(x*sc*.78,y*sc*.78) for x,y in g],.02,at=a+V(.045,.06,dz)+rot(z=-16,y=yw)@V(0,0,.04*(1 if dz>0 else -1)),R=rot(z=-16,y=yw),round=.004,op=1,k=.003)],both=True,tag='tower',rough=.006,k=.006)
        if dz>0:
            P=a+V(.045,.075,dz)+rot(z=-16,y=yw)@V(0,0,.024); Q=rot(z=-16,y=yw); s.add('upper_arm.L',TRIM,[box(P,(.0125,.068,.013),Q,round=.004),box(P+Q@V(0,.022,0),(.043,.0125,.013),Q,round=.004)],both=True,tag='tower',k=.003)
    h=J['head']+V(0,-.035,.05); s.add('neck',DARK,[cap((0,1.46,-.02),h+V(0,.06,-.02),.075,.07)],rough=.006); skull(s,h,1.38,jaw=.012,rough=.003)
    for q in range(5):
        th=(q-2)*.52; s.add('head',DARK,[box(h+V(math.sin(th)*.105,.29,math.cos(th)*.1-.04),(.027,.04,.018),rot(y=math.degrees(th)),round=.005)],rough=.004)
    s.add('head',DARK,[ring(h+V(0,.225,-.03),.108,.132,.02,.028)],rough=.004)
    tatter(s,.55,.27,rag=9,seed=5); belt(s,1.35,buckle=False)
    s.add('hips',TRIM,[ring((x,.99-.02*math.cos(x*9),.16),.019,.013,.006,R=rot(x=90 if n%2 else 20,z=0)) for n,x in enumerate(np.linspace(-.15,.15,10))],k=.002)
    s.add('hips',STONE,[],k=.002) if False else None
    return s,J
def bishop():
    J=joints(.95); s=Statue(J); skel_body(s,J,1.0); skel_arm(s,J,1.05); fist(s,J,bone=True); skel_leg(s,J)
    skirt(s,[(.03,.29,.27,0,-.03,.03),(.3,.23,.215,0,-.01,.022),(.7,.17,.15,0,0,.011),(1.02,.13,.11)],folds=17,shell=.01,rag=14,seed=8,hem=None)
    s.add('chest',CLOTH,[loft([(1.0,.133,.113,0,0,.004),(1.2,.165,.14,0,0,.008),(1.36,.2,.15,0,-.008,.008),(1.46,.13,.105,0,-.012,.004)],folds=15,shell=.009,clip=[(0,0,1,.095)])],tag='robe',rough=.003)
    a,b,c=J['upper_arm.L'],J['forearm.L'],J['hand.L']; L=np.linalg.norm(c-b)
    s.add('upper_arm.L',CLOTH,[cap(a+V(-.02,.01,0),b,.075,.06,k=.02)],both=True,rough=.004); s.add('forearm.L',CLOTH,[loft([(-.03,.06,.06,0,0,.002),(.08,.068,.085,0,-.02,.008),(L-.06,.08,.14,0,-.08,.014)],at=b,R=align(b,c),folds=9,shell=.008)]+[cap(b+(c-b)*1.0+V(0,0,-.05-.05*q)+V(.02,-.03,0),b+(c-b)*.55+V(0,0,-.06-.045*q),.026,.004,op=1,k=.004) for q in range(3)],both=True,rough=.003)
    h=J['head']+V(0,-.015,.025); s.add('neck',STONE,[cap((0,1.49,-.03),h+V(0,.05,-.02),.02,.02)]); skull(s,h,1.05,jaw=.004); hood(s,h+V(0,-.005,.0),1.13)
    # collar of ribs and a hanging soul lantern
    for q in range(7):
        th=(q-3)*.36; d=V(math.sin(th),0,math.cos(th)*.8); s.add('chest',STONE,[cap(V(0,1.45,-.01)+d*.13,V(0,1.36,.0)+d*.235,.012,.003,k=.004)],rough=.001)
    s.add('chest',TRIM,[ring((0,1.45,-.01),.135,.11,.012),cap((0,1.44,.1),(0,1.31,.155),.005,.005),ring((0,1.305,.16),.03,.018,.007),ring((0,1.245,.16),.03,.018,.007)]+[cap((x,1.305,.16),(x,1.245,.16),.004,.004) for x in(-.028,0,.028)],k=.003,rough=.001); s.add('chest',GLOW,[ell((0,1.275,.16),(.018,.026,.012))])
    belt(s,.95,buckle=False)
    for g in(1,-1): s.add('hips',TRIM,[cap((g*.05,.98,.118),(g*.07,.66,.16),.018,.024,flat=.3)],tag='skirt',rough=.002)
    return s,J
def queen():
    J=joints(.86,1.0,.95); s=Statue(J); skel_body(s,J,.82,wide=.86); skel_arm(s,J,.9); fist(s,J,bone=True,r=.9); skel_leg(s,J,.8)
    s.add('chest',DARK,[loft([(1.0,.108,.094),(1.1,.088,.078),(1.2,.112,.096,0,.006),(1.3,.14,.112,0,.01),(1.35,.145,.108,0,.006)],shell=.01,clip=[(0,1,-.25,1.31)]),ell((.055,1.29,.08),(.058,.056,.052),k=.02),ell((-.055,1.29,.08),(.058,.056,.052),k=.02)],tag='robe',rough=.002)
    s.add('chest',TRIM,[cap((g*.0,1.02,.1),(g*.09,1.33,.1),.006,.006) for g in(1,-1)]+[cap((-.05+.0*y,y,.09+.01*(y>1.15)),(.05,y+.02,.09+.01*(y>1.15)),.0045,.0045) for y in(1.06,1.12,1.18)],k=.003,rough=.001); s.add('chest',GLOW,[ell((0,1.335,.112),(.016,.022,.012))])
    skirt(s,[(.02,.36,.35,0,-.06,.045),(.22,.28,.265,0,-.035,.032),(.58,.19,.175,0,-.01,.016),(.87,.142,.126,0,0,.005),(1.0,.112,.098)],folds=15,shell=.011,rag=17,seed=4,hem=None,mat=CLOTH)
    skirt(s,[(.36,.265,.25,0,-.03,.03),(.6,.205,.19,0,-.01,.018),(.87,.155,.138,0,0,.006),(1.0,.12,.105)],folds=11,shell=.008,rag=9,seed=9,hem=None,mat=DARK)
    s.add('hips',TRIM,[ring((0,1.0,0),.116,.102,.011,.02,R=rot(x=10)),ell((0,.985,.115),(.026,.03,.014))]); s.add('hips',GLOW,[ell((0,.985,.128),(.011,.014,.008))])
    a,b,c=J['upper_arm.L'],J['forearm.L'],J['hand.L']; L=np.linalg.norm(c-b)
    s.add('upper_arm.L',DARK,[ell(a+V(.012,.012,0),(.07,.06,.075),rot(z=-28),shell=.007,clip=[(0,-1,0,.018)])]+[cap(a+V(.03,.05,z),a+V(.09,.16-abs(z)*.6,z*1.6),.016,.002,k=.008) for z in(-.04,0,.04)],both=True,rough=.002,k=.004)
    s.add('forearm.L',CLOTH,[loft([(.04,.036,.04),(.14,.05,.075,0,-.02,.006),(L+.02,.066,.15,0,-.09,.016)],at=b,R=align(b,c),folds=9,shell=.006)]+[cap(b+(c-b)*1.2+V(0,0,-.04-.06*q),b+(c-b)*.6+V(0,0,-.05-.05*q),.028,.004,op=1,k=.004) for q in range(3)],both=True,rough=.002)
    h=J['head']; s.add('neck',STONE,[cap((0,1.48,-.03),h+V(0,.05,-.02),.022,.022)],rough=.002); skull(s,h,1.0,jaw=.006)
    # wild hair streaming back
    rng=np.random.default_rng(7); H=[ell(h+V(0,.165,-.035),(.086,.065,.09),k=0)]
    for q in range(17):
        th=math.pi+(q-8)*.24; A=h+V(math.sin(th)*.075,.16,math.cos(th)*.08-.02); B=A+V(math.sin(th)*.05+rng.uniform(-.02,.02),-.16,math.cos(th)*.05-.03); C=B+V(math.sin(th)*.06+rng.uniform(-.04,.04),-rng.uniform(.16,.32),-.05)
        H+=[cap(A,B,.026,.019,k=.012),cap(B,C,.019,.003,k=.012)]
    s.add('head',DARK,H,k=.006,rough=.002)
    # crown of thorns: tall, uneven blades
    c0=h+V(0,.178,-.012); s.add('head',TRIM,[ring(c0,.084,.096,.012,.02,R=rot(x=-8))],k=.003)
    for q in range(11):
        th=2*math.pi*q/11; H=[.24,.11,.17,.09,.14,.1][min(q,11-q)]; d=V(math.sin(th)*.086,0,math.cos(th)*.098); s.add('head',TRIM,[cap(c0+d,c0+d*1.28+V(0,H*.6,0),.013,.009,k=.01,flat=.6),cap(c0+d*1.28+V(0,H*.6,0),c0+d*1.3+V(0,H,-.01),.009,.001,k=.01)],k=.004)
    s.add('head',GLOW,[ell(c0+V(0,.03,.108),(.014,.02,.01))])
    s.add('chest',DARK,[poly([(-.05,-.02),(-.2,.16),(-.13,.13),(-.13,.24),(-.07,.16),(0,.2),(.07,.16),(.13,.24),(.13,.13),(.2,.16),(.05,-.02)],.007,at=(0,1.44,-.075),R=rot(x=-24),round=.003,dome=2.2,domey=0)],rough=.002)
    return s,J
def king():
    J=joints(1.1,1.04); s=Statue(J); skel_body(s,J,1.12,wide=1.08); fist(s,J,r=1.0); skel_arm(s,J,1.15)
    s.add('chest',DARK,[loft([(1.1,.15,.122),(1.25,.18,.145,0,.008),(1.36,.195,.146,0,.004),(1.45,.13,.1,0,-.01)],shell=.01),ell((0,1.16,.13),(.05,.07,.06),op=1,k=.02),ell((.0,1.25,.15),(.02,.1,.05),op=1,k=.02)]+[cap((g*.17,1.2+.05*q,.09),(g*.05,1.18+.055*q,.152),.007,.007,k=.004,op=1) for g in(1,-1) for q in range(4)],rough=.003)
    s.add('chest',TRIM,[ring((0,1.105,0),.153,.125,.0095),cap((.03,1.16,.146),(.13,1.38,.12),.008,.008),cap((-.03,1.16,.146),(-.13,1.38,.12),.008,.008),ring((0,1.45,-.01),.132,.105,.013)],k=.004,rough=.001); s.add('chest',GLOW,[ell((0,1.26,.115),(.03,.05,.03))])
    a,b,c=J['upper_arm.L'],J['forearm.L'],J['hand.L']; L=np.linalg.norm(c-b)
    pauldron(s,J,1.15,lames=3,body=DARK); 
    for z in(-.05,.01,.07): s.add('upper_arm.L',TRIM,[cap(a+V(.05,.08,z),a+V(.12,.2-abs(z-.01)*.8,z*1.3),.02,.002,k=.01)],both=True)
    s.add('forearm.L',DARK,[loft([(.05,.052,.052),(.12,.058,.056),(L-.02,.045,.043),(L+.005,.064,.06)],at=b,R=align(b,c),shell=.008)]+[cap(b+(c-b)*q+V(.03,0,-.03),b+(c-b)*q+V(.085,.05,-.07),.013,.002,k=.008) for q in(.3,.5,.7)],both=True,rough=.002); s.add('forearm.L',TRIM,[ring(b+(c-b),.063,.06,.007,R=align(b,c))],both=True)
    skel_leg(s,J,1.1); k,f_=J['shin.L'],J['foot.L']; s.add('shin.L',DARK,[loft([(.02,.062,.066),(.12,.066,.072,0,-.008),(.3,.052,.054),(.43,.062,.064)],at=k,R=align(k,f_),shell=.008),cap(k+V(0,.0,.05),k+V(0,.08,.1),.024,.003,k=.02)],both=True,rough=.002); s.add('shin.L',TRIM,[ring(k+(f_-k)*.98,.062,.064,.007)],both=True)
    s.add('foot.L',DARK,[ell(f_+V(.0,-.05,.07),(.052,.034,.11),k=.02),cap(f_+V(0,-.05,.15),f_+V(0,-.045,.215),.022,.002,k=.02)],both=True,rough=.002)
    belt(s,1.08); tassets(s,1.1,n=7,length=.27,body=DARK); tatter(s,.34,.24,rag=11,seed=11,folds=15); cape(s,1.16,y0=.06,rag=12,flare=1.12,hem=None)
    h=J['head']+V(0,-.005,.01); s.add('neck',STONE,[cap((0,1.49,-.03),h+V(0,.05,-.02),.026,.026)]); skull(s,h,1.14,jaw=.01)
    c0=h+V(0,.2,-.02); s.add('head',TRIM,[loft([(-.03,.092,.112),(.02,.098,.116)],at=c0,shell=.009),ring(c0+V(0,-.03,0),.093,.113,.009),ring(c0+V(0,.02,0),.098,.117,.008)],k=.003,rough=.001)
    for q in range(9):
        th=2*math.pi*q/9; H=[.2,.1,.15,.09,.12][min(q,9-q)]; d=V(math.sin(th)*.097,.01,math.cos(th)*.115); s.add('head',TRIM,[cap(c0+d,c0+d*1.16+V(0,H,-.01),.018,.0015,k=.01,flat=.55)],k=.004,rough=.001)
    s.add('head',GLOW,[ell(c0+V(0,.0,.12),(.014,.02,.01))])
    for g in(1,-1):
        P=[c0+V(g*.09,-.01,-.02),c0+V(g*.17,.02,-.05),c0+V(g*.225,.1,-.04),c0+V(g*.215,.2,.01),c0+V(g*.17,.28,.05)]
        s.add('head',STONE,[cap(P[n],P[n+1],.036-.0085*n,.0275-.0085*n,k=.02) for n in range(4)]+[ring(P[1]+(P[2]-P[1])*t,.029,.029,.004,R=align(P[1],P[2]),k=.004) for t in(.1,.4,.7)],rough=.002)
    # mantle of dark feathers
    rng=np.random.default_rng(3); fe=[]
    for row in range(3):
        for q in range(15):
            th=math.pi+(q-7)*.33+(.16 if row%2 else 0); d=V(math.sin(th)*1.25,0,math.cos(th)*.85); A=V(0,1.5-.03*row,-.02)+d*(.11+.045*row); B=A+d*.075+V(0,-.085,0); fe.append(cap(A,B,.026,.004,flat=.45,fwd=d+V(0,.6,0),k=.003))
    s.add('chest',CLOTH,fe,k=.003)
    return s,J
