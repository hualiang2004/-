"""人物：每个角色分成头、身体、上臂、前臂、大腿、小腿，动作由 actor_model.gd 用代码算。
用法：python actors.py <输出目录>"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from sculpt import *
bpy.ops.wm.read_factory_settings(use_empty=True)
OUT=sys.argv[1]+'/'; ONLY=sys.argv[2:]
PI=math.pi; O=V((0,0,0))
HAIR='skin:2b2433'; DARK='rubber:1c1a20'; EYE='glow:f6efda'
def save(m,name,**k):
    m.export(OUT+name+'.glb',rays=36,dist=.45,ground=False)
def want(n): return not ONLY or n in ONLY

# ---- 头，原点在头的中心 ----
def hair(m,c,seed,style,col=HAIR,R=.262):
    """分层的大块发束：从头顶向外梳，下层长、上层短。"""
    rnd=random.Random(seed); c=V(c)
    m.ball(R*1.02,c+V((0,.012,.012)),col,sc=(1.0,1.0,.98))
    rows={'messy':[(1.75,12,.30,.125),(1.25,11,.30,.13),(.75,8,.28,.135),(.25,5,.24,.12)],
          'bob':[(1.8,13,.42,.12),(1.35,12,.42,.125),(.85,9,.38,.13),(.3,5,.30,.12)],
          'thin':[(1.7,8,.22,.07),(1.0,6,.24,.07)]}[style]
    for th,n,ln,w in rows:
        for i in range(n):
            a=2*PI*(i+rnd.uniform(-.25,.25))/n+th; front=math.cos(a+PI/2)
            if front>.62 and th>1.6: continue
            t0=th-.42; L=ln*rnd.uniform(.85,1.15)*((.80 if th<1 else .42) if front>.45 else 1); pts=[];rad=[]; N=6
            for k in range(N):
                u=k/(N-1); t=t0+u*L/R*1.15; aa=a+u*rnd.uniform(-.05,.05)+u*.16
                lift=.015+.02*math.sin(u*3.1)+(u**2.2)*(.058 if style!='bob' else .03)*rnd.uniform(.7,1.3)
                tt=min(t,1.95 if style!='bob' else 1.9)
                p=c+V((math.sin(tt)*math.cos(aa),math.sin(tt)*math.sin(aa),math.cos(tt)))*(R+lift)
                if t>tt: p.z-=(t-tt)*R*(1. if style=='bob' else .7)
                pts.append(p); rad.append(w*.92*[.5,.95,1,.85,.5,.04][k])
            m.tube(pts,rad,col,n=6,flat=.42)
def face(m,skin,kind,eye=EYE):
    m.blob([((0,0,.03),(.262,.25,.245),(0,-.035,-.10),(.205,.185,.14))],skin,vox=.024,tris=700)
    m.tube([(0,.01,-.15),(0,.02,-.32)],[.07,.075],skin,n=8)
    for x in(-1,1):
        m.ball(.052,(x*.262,.0,-.045),skin,sc=(.5,.8,1),n=1)
        if kind=='zombie':
            m.ball(.052,(x*.098,-.222,-.02),eye,sc=(1,.45,1)); m.ball(.018,(x*.09,-.247,-.02),DARK,sc=(1,.5,1),n=1)
            m.box((.12,.03,.03),(x*.1,-.238,.055),skin,rot=(0,x*.35,0),bev=.012)
        else:
            m.ball(.042,(x*.095,-.222,-.03),DARK,sc=(.85,.4,1.25)); m.ball(.013,(x*.095-.012,-.241,-.006),'glow:ffffff',sc=(1,.5,1),n=1)
            m.box((.085,.02,.02),(x*.098,-.243,.052),HAIR,rot=(0,x*-.12,0),bev=.008)
    if kind=='zombie':
        m.ball(.075,(0,-.205,-.15),'skin:4a1a1e',sc=(1,.4,.55))
        for i in(-1.5,-.5,.5,1.5): m.box((.024,.012,.026),(i*.03,-.236,-.128),'plain:eee3c4',bev=0)
        m.ball(.05,(.16,-.17,-.12),'skin:7a3b34',sc=(1,.4,.8),n=1)
    else:
        m.ball(.022,(0,-.245,-.075),skin,n=1)
        m.tube([(x,-.226+abs(x)*.25,-.142+abs(x)*.12) for x in(-.035,-.012,.012,.035)],[.004,.007,.007,.004],'skin:5a1f22',n=4)
def dome(m,r,z,mt,sc=(1,1.06,.86),cut_z=None,n=3):
    o=m.ball(r,(0,.01,z),mt,sc=sc,n=n); bm=bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,0,z if cut_z is None else cut_z),plane_no=(0,0,1),clear_inner=True); bm.to_mesh(o.data); bm.free()
def under_hat(m,col,n=11,L=.17):
    """帽子底下露出来的一圈头发。"""
    m.ball(.27,(0,.02,.02),col,sc=(1,1,.8))
    for i in range(n):
        a=PI*(i/(n-1))*1.35-.55; p=V((.245*math.cos(a),.235*math.sin(a)+.01,.07)); m.tube([p,p+V((.035*math.cos(a),.035*math.sin(a),-.09)),p+V((.05*math.cos(a),.06*math.sin(a),-L-.03*(i%2)))],[.06,.07,.008],col,n=6,flat=.5)
def hardhat(m,col='paint:ee7f1a'):
    dome(m,.292,.09,col); m.cyl(.32,.03,(0,-.03,.09),col,n=16,bev=.01)
    for x in(-.07,0,.07): m.tube([(x,.01+.309*math.cos(t),.095+.258*math.sin(t)) for t in [i*PI/8 for i in range(1,8)]],[.018]*7,col,n=4)
    under_hat(m,HAIR,n=9)
GREEN='skin:8fa377'
def head(name,skin,kind='zombie',extra=None,eye=EYE):
    if not want('head_'+name): return
    m=Model(name); face(m,skin,kind,eye); extra(m); save(m,'head_'+name)
def goggles(m):
    m.tube([(.285*math.cos(t),.275*math.sin(t)+.005,.115+.03*math.sin(t)) for t in [i*PI/9 for i in range(19)]],[.02]*19,'cloth:4b3324',n=4,flat=1.4)
    for x in(-.085,.085): m.cyl(.072,.06,(x,-.285,.10),'metal:8a6a3a',rot=(PI/2-.25,0,0),n=12,bev=.012); m.cyl(.054,.02,(x,-.318,.108),'paint:e2a63a',rot=(PI/2-.25,0,0),n=12,bev=.006)
H0=(0,.015,.035)
def straw(m):
    under_hat(m,'skin:8d8a86',L=.36); m.cyl(.50,.03,(0,0,.17),'cloth:d9b45a',r2=.44,n=16,bev=.01); m.cyl(.29,.20,(0,.01,.26),'cloth:d9b45a',r2=.23,n=16,bev=.03); m.cyl(.298,.05,(0,.01,.20),'cloth:b5402f',r2=.29,n=16,bev=.01)
def cap(m):
    under_hat(m,'skin:7a4a2a',L=.20); dome(m,.315,.09,'cloth:2f5d94',sc=(1,1.02,.80)); m.box((.36,.30,.03),(0,-.36,.105),'cloth:2f5d94',rot=(.12,0,0),bev=.012); m.ball(.025,(0,.01,.35),'cloth:e8dcc2',n=1)
    m.box((.16,.02,.10),(0,-.30,.20),'cloth:e8dcc2',rot=(-.35,0,0),bev=.02)
def hood(m):
    m.blob([((0,.03,.06),(.31,.29,.29),(0,.10,-.12),(.27,.22,.18))],'cloth:5c4574',vox=.03,tris=420)
    m.tube([(.235*math.cos(t),-.205-.02*math.sin(t),.235*math.sin(t)-.0) for t in [i*PI/9 for i in range(19)]],[.05]*19,'cloth:5c4574',n=6)
def goo(m):
    m.ball(.16,(0,-.16,-.18),'glow:8edb4a',sc=(1.05,.75,.75))
    for p,r in(((-.2,.08,.18),.10),((.15,-.05,.23),.075),((.22,.10,.08),.085),((-.1,.2,.05),.09),((.02,.12,.26),.06)): m.ball(r,p,'skin:6f9a42' if r>.07 else 'glow:8edb4a')
def scream(m):
    hair(m,H0,12,'bob','skin:17151c'); m.ball(.09,(0,-.215,-.15),'skin:1a0a0c',sc=(.85,.45,1.25))
    for i,x in enumerate((-.25,-.21,.21,.25)): m.tube([(x,-.03+.05*(i%2),.0),(x*1.15,-.05,-.18),(x*1.1,-.08,-.42)],[.06,.075,.01],'skin:17151c',n=6,flat=.5)
def burnt(m):
    for p,r in(((-.17,.02,.17),.07),((.2,.05,.10),.08),((.05,.15,.21),.06)): m.ball(r,p,'glow:ff8a2a',sc=(1,1,.7),n=1)
    hair(m,(0,.03,.02),3,'thin','skin:3a2622')
def riot(m):
    dome(m,.32,.02,'rubber:2b2f38',sc=(1,1.02,.98),cut_z=-.06); m.tube([(.31*math.cos(t),.315*math.sin(t)+.01,-.06) for t in [i*PI/8 for i in range(17)]],[.024]*17,'rubber:1f2228',n=4)
    b=[(math.cos(a),math.sin(a)) for a in [PI+.35+i*(PI-.7)/6 for i in range(7)]]
    bm=bmesh.new(); up=[bm.verts.new((x*.335,y*.345,.11)) for x,y in b]; dn=[bm.verts.new((x*.345,y*.365,-.15)) for x,y in b]
    for i in range(6): bm.faces.new((up[i],dn[i],dn[i+1],up[i+1]))
    bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=.012); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,'glass:6f98a8')
    m.box((.5,.03,.05),(0,-.325,.12),'rubber:1f2228',bev=.012)
def bald(m): hair(m,(0,.04,-.01),4,'thin','skin:4a3526')
def hazmat(m):
    m.blob([((0,.02,.04),(.32,.31,.32),(0,.04,-.16),(.30,.27,.18))],'cloth:dba226',vox=.032,tris=450)
    m.box((.40,.10,.22),(0,-.285,.04),'rubber:26262a',bev=.05,seg=2); m.box((.32,.05,.14),(0,-.335,.045),'glass:3a4a3a',bev=.03)
    for x in(-.12,.12): m.cyl(.07,.10,(x,-.33,-.13),'metal:6a6e72',rot=(PI/2,0,x*2),n=12,bev=.015)
head('hero','skin:eeb896','human',lambda m:(hair(m,H0,5,'messy'),goggles(m)))
head('zombie_hero',GREEN,'zombie',lambda m:(hair(m,H0,5,'messy'),goggles(m)))
head('lin','skin:e8b48e','human',straw); head('can','skin:e9b18a','human',cap)
head('walker',GREEN,extra=lambda m:hair(m,H0,2,'messy','skin:4a3324')); head('walker_b','skin:98a886',extra=lambda m:hair(m,H0,9,'bob','skin:33291f'))
head('worker',GREEN,extra=hardhat); head('runner','skin:86a08a',extra=hood); head('spitter','skin:7d9c4c',extra=goo)
head('screamer','skin:c9c8b0',extra=scream,eye='glow:ff5040'); head('bomber','skin:a98a6a',extra=burnt,eye='glow:ffb030')
head('riot',GREEN,extra=riot); head('fat',GREEN,extra=bald); head('brute','skin:9a6a50',extra=hazmat,eye='glow:ff5040')

# ---- 身体，原点在胯，肩高 .41 ----
def torso(name,top,pants,trim=None,belt='cloth:5b3a22',extra=None,wide=1.0,belly=0.0):
    if not want('body_'+name): return
    m=Model(name); w=wide
    s=[((0,0,.06),(.150*w,.115*w,.07),(0,0,.36),(.165*w,.125*w,.10)),((0,0,.36),(.165*w,.125*w,.10),(0,0,.43),(.12*w,.09,.07))]
    if belly: s.append(((0,-.03,.16),(belly,belly*.9,belly*.8),(0,-.02,.26),(belly*.9,belly*.82,belly*.7)))
    m.blob(s,top,vox=.02,tris=520)
    m.blob([((0,0,.03),(.150*w,.117*w,.06),(0,0,-.01),(.15*w,.117*w,.06))],pants,vox=.024,tris=160)
    b=max(w,belly/.155*.98 if belly else 0)
    m.tube([(.165*w*math.cos(t),.130*w*math.sin(t),.055) for t in [i*PI/8 for i in range(17)]],[.026]*17,belt,n=4)
    m.box((.07,.03,.055),(0,-.137*w,.055),'metal:b9a565',bev=.008)
    if trim: m.tube([(.092*w*math.cos(t),.078*math.sin(t),.475+.014*math.sin(t)) for t in [i*PI/7 for i in range(15)]],[.03]*15,trim,n=6)
    if extra: extra(m)
    save(m,'body_'+name)
def pack(m):
    A='cloth:8b4f2c'; B='cloth:a5663a'; y=0; z0=-.52
    m.box((.33,.17,.36),(0,.215,.83+z0),A,bev=.05,seg=2,sub=.3); m.box((.35,.19,.12),(0,.222,.99+z0),B,bev=.045,seg=2,sub=.3)
    m.box((.22,.06,.15),(0,.315,.75+z0),B,bev=.025); m.box((.05,.03,.06),(0,.35,.80+z0),'metal:b9a565',bev=.01)
    for x in(-.1,.1): m.box((.035,.02,.3),(x,.309,.86+z0),'cloth:4b3324',bev=.006); m.box((.05,.026,.04),(x,.318,.92+z0),'metal:b9a565',bev=.006)
    m.cyl(.068,.42,(0,.225,1.075+z0),'cloth:4f7a5a',rot=(0,PI/2,0),n=12,bev=.02)
    for x in(-.12,.12): m.cyl(.074,.03,(x,.225,1.075+z0),'cloth:4b3324',rot=(0,PI/2,0),n=12,bev=.006)
    m.cyl(.042,.15,(.215,.2,.76+z0),'metal:9aa3a8',n=10,bev=.015); m.cyl(.03,.03,(.215,.2,.85+z0),'paint:ee7f1a',n=8,bev=.008)
    for x in(-.115,.115): m.tube([(x,.13,.48),(x,.02,.535),(x,-.09,.47),(x*1.15,-.13,.31),(x*1.35,-.02,.16)],[.022]*5,'cloth:4b3324',n=5,flat=1.4)
def scarf(m):
    pack(m); m.tube([(.115*math.cos(t),.10*math.sin(t)-.005,.475) for t in [i*PI/7 for i in range(15)]],[.045]*15,'cloth:b5402f',n=6); m.box((.09,.035,.2),(.06,-.135,.36),'cloth:b5402f',rot=(-.12,0,.1),bev=.015)
def apron(m): m.box((.26,.035,.34),(0,-.135,.20),'cloth:ece2cb',rot=(.04,0,0),bev=.015); m.box((.14,.02,.09),(0,-.158,.14),'cloth:d8c8a6',bev=.01)
def toolbelt(m):
    m.box((.24,.03,.22),(0,-.13,.28),'cloth:2f5d94',bev=.012)
    for x in(-.09,.09): m.tube([(x,-.13,.36),(x,-.05,.5),(x,.08,.47),(x,.13,.2)],[.022]*4,'cloth:2f5d94',n=4)
    m.box((.10,.12,.15),(-.19,0,.03),'cloth:7d5735',bev=.02); m.box((.10,.12,.15),(.19,.02,.03),'cloth:7d5735',bev=.02)
def torn(m):
    m.blob([((.05,-.105,.25),(.05,.03,.06),(.04,-.105,.28),(.04,.03,.05))],GREEN,tris=80); m.box((.15,.02,.07),(-.07,-.128,.38),'cloth:8a7a66',rot=(0,.2,0),bev=.006); m.ball(.05,(.05,-.128,.22),'skin:7a2f2c',sc=(1,.3,.7),n=1)
def vest(m):
    for x in(-.10,.10): m.box((.10,.285,.36),(x,0,.26),'cloth:ee7f1a',bev=.03); m.box((.035,.295,.365),(x,0,.26),'cloth:f0e06a',bev=.012)
    m.box((.31,.29,.045),(0,0,.17),'cloth:f0e06a',bev=.012)
def boils(m):
    for p,r in(((-.12,-.18,.30),.07),((.12,-.21,.18),.085),((.03,-.16,.40),.06),((.06,.2,.32),.08),((-.2,.05,.2),.075)): m.ball(r,p,'glow:ff8a2a')
def armor(m):
    m.box((.40,.32,.36),(0,-.01,.27),'rubber:2b2f38',bev=.05,seg=2,sub=.3); m.box((.24,.02,.07),(0,-.175,.36),'paint:e6e2d6',bev=.006)
    for x in(-.1,0,.1): m.box((.08,.05,.10),(x,-.185,.16),'cloth:3a3f4a',bev=.015)
    for x in(-.2,.2): m.ball(.10,(x,0,.42),'rubber:2b2f38',sc=(1,1.1,.8))
def tank(m):
    for x in(-.11,.11): m.cyl(.095,.42,(x,.26,.30),'metal:7f868c',n=12,bev=.035); m.cyl(.03,.06,(x,.26,.53),'metal:b9a565',n=8,bev=.006)
    m.box((.42,.03,.05),(0,.30,.30),'cloth:3a3f4a',bev=.008)
torso('hero','cloth:ddd3ba','cloth:3d5145','cloth:46688a',extra=scarf); torso('zombie_hero','cloth:9d9a86','cloth:3d5145','cloth:46688a',extra=pack)
torso('lin','cloth:6c8f4e','cloth:46618a','cloth:e8dcc2',extra=apron); torso('can','cloth:e2702a','cloth:4a4f58','cloth:c65a1c',extra=toolbelt)
torso('walker','cloth:8b4a3c','cloth:4d4a4c','cloth:6e382e',extra=torn); torso('walker_b','cloth:56698a','cloth:5a4a3a','cloth:44546e',extra=torn)
torso('worker','cloth:46618a','cloth:3f434a','cloth:364c6e',extra=vest); torso('runner','cloth:5c4574','cloth:7c8287','cloth:49365e')
torso('spitter','cloth:7a4638','cloth:4c3a2a',extra=lambda m:[m.ball(r,p,'glow:8edb4a') for p,r in(((.1,-.12,.2),.05),((-.08,-.125,.33),.06),((0,.13,.3),.07))])
torso('screamer','cloth:d8d6cc','cloth:c9c7bd','cloth:bdbbb0',extra=lambda m:m.cyl(.27,.30,(0,0,-.10),'cloth:d8d6cc',r2=.15,n=12,bev=.02))
torso('bomber','cloth:a8382c','cloth:4d4a4c',extra=boils,belly=.27); torso('riot','cloth:32363f','cloth:24262c',extra=armor)
torso('fat','cloth:d8ccae','cloth:46618a',extra=lambda m:m.ball(.12,(0,-.20,.09),GREEN,sc=(1.3,.7,.6)),wide=1.15,belly=.30); torso('brute','cloth:dba226','cloth:c48f20',extra=tank,wide=1.45,belly=.27)

# ---- 四肢，原点在关节，朝下伸 ----
def limbs(name,sleeve,skin,pants,boot,glove=None,fat=1.0,long=False,pad=None,sole='rubber:1c1a20'):
    f=fat
    if want('arm_'+name):
        m=Model('a'); m.blob([((0,0,0),.084*f,(0,0,-.16),.080*f)],sleeve,vox=.02,tris=220)
        if pad: m.ball(.115*f,(0,0,.0),pad,sc=(1,1,.8))
        save(m,'arm_'+name)
    if want('hand_'+name):
        m=Model('h')
        m.blob([((0,0,.02),.066*f if long else .056*f,(0,0,-.13),.052*f)],sleeve if long else skin,vox=.018,tris=170)
        g=glove or skin
        m.blob([((0,0,-.17),.054*f,(0,-.012,-.215),(.05*f,.062*f,.055*f)),((.0,-.04,-.17),.024*f,(0,-.075,-.195),.024*f)],g,vox=.016,tris=200)
        m.tube([(.058*f*math.cos(t),.058*f*math.sin(t),-.13) for t in [i*PI/5 for i in range(11)]],[.018]*11,g if glove else sleeve,n=4); save(m,'hand_'+name)
    if want('leg_'+name):
        m=Model('l'); m.blob([((0,0,.0),(.092*f,.098*f,.09*f),(0,0,-.19),.080*f)],pants,vox=.022,tris=200); save(m,'leg_'+name)
    if want('foot_'+name):
        m=Model('f'); m.blob([((0,0,.0),.080*f,(0,0,-.17),.072*f)],pants,vox=.022,tris=170)
        m.blob([((0,.01,-.215),(.074*f,.078*f,.055),(0,-.09,-.25),(.078*f,.09*f,.055))],boot,vox=.02,tris=230)
        m.tube([(.08*f*math.cos(t),.078*f*math.sin(t),-.165) for t in [i*PI/5 for i in range(11)]],[.022]*11,boot,n=4)
        m.box((.158*f,.27*f,.035),(0,-.045,-.295),sole,bev=.014); save(m,'foot_'+name)
limbs('hero','cloth:ddd3ba','skin:eeb896','cloth:3d5145','skin:4a3222','cloth:7d5735'); limbs('zombie_hero','cloth:9d9a86',GREEN,'cloth:3d5145','skin:4a3222')
limbs('lin','cloth:6c8f4e','skin:e8b48e','cloth:46618a','skin:5b3a22'); limbs('can','cloth:e2702a','skin:e9b18a','cloth:4a4f58','skin:2b2a2b','cloth:c98d3a')
limbs('walker','cloth:8b4a3c',GREEN,'cloth:4d4a4c','skin:4a3222'); limbs('walker_b','cloth:56698a','skin:98a886','cloth:5a4a3a','skin:2b2a2b')
limbs('worker','cloth:46618a',GREEN,'cloth:3f434a','skin:6b4a22'); limbs('runner','cloth:5c4574','skin:86a08a','cloth:7c8287','skin:a83a30',long=True,sole='plain:e6e2d6')
limbs('spitter','cloth:7a4638','skin:7d9c4c','cloth:4c3a2a','skin:2b2a2b'); limbs('screamer','cloth:d8d6cc','skin:c9c8b0','skin:c9c8b0','skin:c9c8b0',long=True)
limbs('bomber','cloth:a8382c','skin:a98a6a','cloth:4d4a4c','skin:2b2a2b',fat=1.1); limbs('riot','cloth:32363f',GREEN,'cloth:24262c','skin:1c1a20','rubber:1f2228',pad='rubber:2b2f38',long=True)
limbs('fat','cloth:d8ccae',GREEN,'cloth:46618a','skin:2b2a2b',fat=1.25); limbs('brute','cloth:dba226','skin:9a6a50','cloth:c48f20','skin:1c1a20','rubber:26262a',fat=1.55,long=True)

# ---- 狼 ----
if want('wolf'):
    F='skin:5a5650'; G='skin:7f7a70'
    m=Model('w'); m.blob([((0,0,.02),(.19,.19,.18),(0,-.12,-.01),(.13,.14,.12))],F,vox=.024,tris=380); m.blob([((0,-.16,-.05),(.095,.10,.075),(0,-.33,-.07),(.06,.07,.05))],G,vox=.018,tris=220)
    m.ball(.04,(0,-.40,-.045),DARK,n=1); m.box((.10,.18,.03),(0,-.28,-.135),'skin:4a1a1e',bev=.012)
    for x in(-1,1):
        for y in(-.36,-.30): m.cyl(.012,.05,(x*.04,y,-.115),'plain:eee3c4',rot=(PI,0,0),r2=.002,n=5,bev=0)
        m.tube([(x*.10,.03,.14),(x*.13,.03,.24),(x*.13,.02,.33)],[.065,.05,.006],F,n=6,flat=.5); m.ball(.03,(x*.085,-.165,.055),'glow:ff5040',sc=(1.1,.6,.7),n=1)
    for i in range(9): a=2*PI*i/9; m.tube([(.15*math.cos(a),.06,.15*math.sin(a)),(.22*math.cos(a),.16,.21*math.sin(a)),(.23*math.cos(a),.27,.22*math.sin(a))],[.07,.08,.01],G,n=5,flat=.5)
    save(m,'head_wolf')
    m=Model('w'); m.blob([((0,-.26,.14),(.20,.22,.22),(0,.30,.10),(.14,.18,.15))],F,vox=.03,tris=420)
    for i in range(7): m.tube([(0,-.34+i*.11,.30-i*.012),(0,-.26+i*.11,.40-i*.015),(0,-.17+i*.11,.40-i*.02)],[.06,.05,.008],G,n=5,flat=.6)
    m.tube([(0,.42,.16),(0,.60,.18),(0,.78,.06),(0,.88,-.08)],[.05,.09,.08,.01],G,n=6); m.ball(.10,(.13,.05,.17),'skin:8a2f2c',sc=(.5,1,.7)); save(m,'body_wolf')
    m=Model('w'); m.blob([((0,0,.02),(.085,.11,.11),(0,0,-.17),.062)],F,vox=.02,tris=180); save(m,'leg_wolf')
    m=Model('w'); m.blob([((0,0,.0),.062,(0,-.01,-.16),.045)],F,vox=.018,tris=140); m.blob([((0,-.01,-.20),(.055,.06,.035),(0,-.06,-.21),(.058,.05,.03))],DARK,vox=.016,tris=110); save(m,'foot_wolf')
