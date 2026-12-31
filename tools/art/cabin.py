"""车里面的东西：驾驶台、方向盘、座椅、顶上的吊铺、后门，还有照新样子做的家具。
用法：python cabin.py <输出目录> [名字…]
这里的坐标直接按游戏里写：x 往右，y 往上，z 往车尾。inner_ 开头的是车自带的，原点在前墙的地板中线上（后门在后墙）；
home_ 开头的是家具，外框要和 part_models.gd 里同名的那件一致，摆放规则靠它，靠背朝 -x，正面朝 +x。"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from sculpt import *
OUT=(sys.argv[1] if len(sys.argv)>1 else '.')+'/'; PI=math.pi
HONEY='wood:b07a48'; OAK='wood:8f6038'; DARK='wood:5a3b26'; PALE='wood:c99a66'; WOODS=('wood:b07a48','wood:a06d40','wood:bb8552','wood:976239')
CREAM='paint:e8dcc2'; TEAL='paint:3f6f6b'; GREEN='paint:6d8a62'; MUSTARD='paint:d39a35'; RUST='paint:b2563a'; INK='rubber:1c1c1f'; COAL='rubber:2b2b30'
STEEL='metal:9aa0a2'; IRON='metal:4a4c50'; BRASS='metal:b88a3e'; WARM='glow:ffd48a'; FIRE='glow:ff9a3c'
WOOL='cloth:e9dcc3'; CLAY='cloth:b85f42'; GOLD='cloth:d6a045'; MOSS='cloth:71804f'; SEA='cloth:3f6a72'; PLUM='cloth:7a4048'; LEATHER='cloth:7c4a30'; PINE='leaf:4f7a45'; LEAF='leaf:6c9a4e'; TERRA='plain:b9653f'
class Room(Model):
    """换成游戏坐标的 Model。"""
    def b(s,size,at,mt,rot=(0,0,0),bev=.012,seg=1,sub=0): return s.box((size[0],size[2],size[1]),(at[0],-at[2],at[1]),mt,rot=(rot[0],-rot[2],rot[1]),bev=bev,seg=seg,sub=sub)
    def c(s,r,h,at,mt,rot=(0,0,0),r2=None,n=12,bev=.008): return s.cyl(r,h,(at[0],-at[2],at[1]),mt,rot=(rot[0],-rot[2],rot[1]),r2=r2,n=n,bev=bev,sub=0)
    def o(s,r,at,mt,sc=(1,1,1),n=2,rot=(0,0,0)): return s.ball(r,(at[0],-at[2],at[1]),mt,sc=(sc[0],sc[2],sc[1]),rot=(rot[0],-rot[2],rot[1]),n=n)
    def t(s,pts,r,mt,n=6): return s.tube([(x,-z,y) for x,y,z in pts],r if isinstance(r,list) else [r]*len(pts),mt,n=n)
    def soft(s,size,at,mt,rot=(0,0,0),n=6,puff=.45,wave=0.0):
        """鼓起来的垫子、枕头。"""
        bm=bmesh.new(); sx,sy,sz=size; g=[]
        for side in(1,-1):
            rows=[]
            for i in range(n+1):
                r=[]
                for j in range(n+1):
                    u,v=i/n*2-1,j/n*2-1; k=max(0,(1-abs(u)**3.2)*(1-abs(v)**3.2))**puff
                    pin=1-.07*(1-abs(u))*abs(v)**6-.07*(1-abs(v))*abs(u)**6
                    r.append(bm.verts.new((u*sx/2*pin,-v*sz/2*pin,side*sy/2*k*(1+wave*math.sin(u*5+v*3)))))
                rows.append(r)
            for a,b in zip(rows,rows[1:]):
                for i in range(n): bm.faces.new((a[i],a[i+1],b[i+1],b[i]) if side<0 else (b[i],b[i+1],a[i+1],a[i]))
        bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.0005); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        return s.add(bm,mt,True,Matrix.Translation(V((at[0],-at[2],at[1])))@Euler((rot[0],-rot[2],rot[1])).to_matrix().to_4x4())
    def sheet(s,f,mt,nx=8,nz=8,double=False):
        """一块布：f(u,v) 给出 (x,y,z)，默认朝上的一面看得见。"""
        bm=bmesh.new(); g=[]
        for j in range(nz+1):
            g.append([bm.verts.new((lambda p:(p[0],-p[2],p[1]))(f(i/nx,j/nz))) for i in range(nx+1)])
        for a,b in zip(g,g[1:]):
            for i in range(nx): bm.faces.new((b[i],b[i+1],a[i+1],a[i]))
        bm.normal_update()
        if double:
            q=bmesh.ops.duplicate(bm,geom=bm.faces[:]+bm.edges[:]+bm.verts[:])['geom']; bmesh.ops.reverse_faces(bm,faces=[x for x in q if isinstance(x,bmesh.types.BMFace)])
        return s.add(bm,mt,True)
    def spine(s,at,n,rng,tall=.20,deep=.13,along='z',face=1):
        """一排书脊。返回排了多长。"""
        p=0
        for i in range(n):
            w=rng.uniform(.018,.040); h=tall*rng.uniform(.74,1); mt=rng.choice(('paint:9c4a35','paint:3f6f6b','paint:d9b46a','paint:5d6a48','paint:e4d6b8','paint:4b5570','paint:7a4048')); lean=.0 if rng.random()>.14 else .10
            s.b((deep,h,w) if along=='z' else (w,h,deep),(at[0],at[1]+h/2,at[2]+p+w/2) if along=='z' else (at[0]+p+w/2,at[1]+h/2,at[2]),mt,rot=(lean,0,0) if along=='z' else (0,0,lean),bev=.003)
            p+=w+.002+lean*.05
        return p
    def mug(s,at,mt=CREAM,r=.038):
        x,y,z=at; s.c(r,.085,(x,y+.0425,z),mt,n=10); s.c(r*.82,.006,(x,y+.086,z),'plain:3a2216',n=10,bev=0); s.t([(x,y+.065,z+r*.8),(x,y+.06,z+r*1.7),(x,y+.03,z+r*1.6),(x,y+.022,z+r*.8)],.007,mt,n=4)
    def pot(s,at,r,h,mt=TERRA): x,y,z=at; s.c(r*.78,h,(x,y+h/2,z),mt,r2=r,n=12); s.c(r*1.08,h*.22,(x,y+h*.92,z),mt,n=12); s.c(r*.9,.01,(x,y+h*1.02,z),'plain:3a2a1e',n=10,bev=0)
    def frond(s,a,b,w,mt,lift=.05,n=4):
        """一片长叶子，从 a 弯到 b。"""
        a,b=V(a),V(b); d=(b-a); side=V((-d.z,0,d.x)); side=side.normalized()*w if side.length>.001 else V((w,0,0)); bm=bmesh.new(); L=[];R=[];C=[]
        for i in range(n+1):
            t=i/n; p=a.lerp(b,t)+V((0,lift*4*t*(1-t),0)); k=math.sin(PI*min(1,t*.86+.12))**.8; f=lambda q:(q.x,-q.z,q.y)
            C.append(bm.verts.new(f(p))); L.append(bm.verts.new(f(p+side*k+V((0,w*.35*k,0))))); R.append(bm.verts.new(f(p-side*k+V((0,w*.35*k,0)))))
        for i in range(n): bm.faces.new((C[i],C[i+1],L[i+1],L[i])); bm.faces.new((R[i],R[i+1],C[i+1],C[i]))
        q=bmesh.ops.duplicate(bm,geom=bm.faces[:]+bm.edges[:]+bm.verts[:])['geom']; bmesh.ops.reverse_faces(bm,faces=[x for x in q if isinstance(x,bmesh.types.BMFace)]); s.add(bm,mt,True)
def slats(m,axis,span,at,size,n,mts=WOODS,gap=.006):
    """一排木板，沿 axis 排开。"""
    w=span/n
    for i in range(n):
        p=list(at); q=list(size); k='xyz'.index(axis); p[k]+=(i-(n-1)/2)*w; q[k]=w-gap; m.b(q,p,mts[(i*7)%len(mts)],bev=.005)
# ---- 车自带的 ----
def inner_dash(m):
    """驾驶台，宽 2 米，台面高 0.82。仪表、收音机、手套箱，台上摆着小东西。"""
    H=.80
    m.b((2.0,.50,.30),(0,.52,.17),TEAL,bev=.04,seg=2); m.b((2.0,.30,.24),(0,.15,.13),COAL)
    # 台面往里弯下来，一条皮边。
    m.b((2.0,.07,.42),(0,H-.02,.19),LEATHER,bev=.03,seg=2); m.b((2.0,.05,.10),(0,H+.02,.05),COAL)
    m.b((1.98,.035,.02),(0,.47,.325),BRASS,bev=.006)
    x=-.52
    # 仪表罩和三块表。
    m.b((.54,.20,.15),(x,H+.09,.24),COAL,rot=(-.25,0,0),bev=.05,seg=3)
    for dx,r in((-.14,.068),(.06,.085),(.20,.040)):
        m.c(r*1.14,.03,(x+dx,H+.10,.325),BRASS,rot=(PI/2-.25,0,0),n=16); m.c(r,.032,(x+dx,H+.101,.329),WARM,rot=(PI/2-.25,0,0),n=16,bev=0); m.c(r*.84,.033,(x+dx,H+.102,.332),'plain:2a2420',rot=(PI/2-.25,0,0),n=16,bev=0)
        for k in range(7): a=PI*1.2-k*PI*1.4/6; m.b((.006,r*.18,.004),(x+dx+math.cos(a)*r*.68,H+.107+math.sin(a)*r*.66,.352-math.sin(a)*r*.17),WARM,rot=(-.25,0,a-PI/2),bev=0)
        m.b((.007,r*.62,.004),(x+dx+r*.16,H+.118,.352),'glow:ff7a3a',rot=(-.25,0,-.5),bev=0)
    # 中间：收音机、旋钮和一排开关。
    m.b((.36,.15,.03),(0,.63,.33),INK,bev=.012); m.b((.20,.045,.012),(0,.655,.348),WARM,bev=.004); m.b((.004,.05,.014),(.03,.655,.35),'glow:ff7a3a',bev=0)
    for q in(-.14,.14): m.c(.026,.035,(q,.655,.352),BRASS,rot=(PI/2,0,0),n=10)
    for i in range(5): m.b((.028,.022,.02),(-.08+i*.04,.598,.348),CREAM if i%2 else MUSTARD,bev=.004)
    m.b((.36,.07,.03),(0,.525,.33),IRON,bev=.01); [m.b((.034,.045,.03),(-.12+i*.06,.525,.342),STEEL,rot=(.3 if i%2 else -.3,0,0),bev=.006) for i in range(5)]
    # 手套箱，贴着胶带和贴纸。
    m.b((.52,.24,.025),(.56,.62,.325),TEAL,bev=.02,seg=2); m.b((.10,.025,.025),(.56,.70,.342),BRASS); m.b((.13,.10,.006),(.70,.58,.341),MUSTARD,rot=(0,0,.2),bev=0); m.b((.09,.07,.006),(.43,.57,.341),'paint:e4d6b8',rot=(0,0,-.15),bev=0); m.b((.20,.03,.007),(.62,.53,.341),'paint:9a9488',rot=(0,0,.5),bev=0)
    for q in(-.88,.88): # 出风口
        m.b((.16,.13,.03),(q,.66,.325),INK,bev=.01); [m.b((.14,.008,.02),(q,.62+i*.028,.34),STEEL,rot=(.4,0,0),bev=0) for i in range(4)]
    # 台面上：马克杯、摊开的地图、小盆多肉、一排子弹壳、骷髅摆件。
    m.mug((.20,H+.015,.20),RUST)
    m.sheet(lambda u,v:(.40+u*.34+.03*v,H+.022+.012*abs(math.sin(u*PI*3))+.006*v,.05+v*.25),'paint:e2d3ac',9,2); m.sheet(lambda u,v:(.47+u*.20+.03*v,H+.027+.012*abs(math.sin((.2+u*.6)*PI*3)),.12+v*.012),'paint:b2563a',6,1); m.sheet(lambda u,v:(.50+u*.02+.10*v,H+.029+.012*abs(math.sin((.3+u*.05+v*.3)*PI*3)),.09+v*.16),'paint:4f7a8a',1,5)
    m.pot((.86,H+.01,.14),.055,.085); [m.o(.03,(.86+math.cos(a)*.032,H+.12+(i%2)*.012,.14+math.sin(a)*.032),LEAF,sc=(.7,1.3,.7),n=1) for i,a in enumerate(k*PI/3 for k in range(6))]; m.o(.028,(.86,H+.14,.14),LEAF,sc=(.8,1.5,.8),n=1)
    for i in range(6): m.c(.011,.05,(-.12+i*.03,H+.04,.09),BRASS,n=6,bev=0)
def inner_duck(m):
    """跟着车晃脑袋的小黄鸭，戴着焊工镜。"""
    Y='plain:f2bf2c'; m.o(.062,(0,.050,0),Y,sc=(1,.8,1.15)); m.o(.045,(0,.125,.018),Y); m.o(.022,(0,.118,.062),'plain:e8742a',sc=(1.2,.45,1),n=1); m.o(.03,(0,.07,-.062),Y,sc=(.8,.8,1.2),n=1)
    m.t([(-.046,.138,.0),(-.03,.140,.046),(.03,.140,.046),(.046,.138,.0)],.008,LEATHER,n=4)
    for q in(-1,1): m.c(.017,.016,(q*.020,.140,.058),IRON,rot=(PI/2,0,0),n=8,bev=0); m.c(.013,.018,(q*.020,.140,.059),'glass:2c4a50',rot=(PI/2,0,0),n=8,bev=0)
def inner_wheel(m):
    """方向盘，原点在转轴上，面朝 +z，缠着皮绳。"""
    R=.20; ring=[(math.cos(i*PI/12)*R,math.sin(i*PI/12)*R,0) for i in range(25)]; m.t(ring,.017,LEATHER,n=7)
    for i in range(24): a=i*PI/12+.06; m.t([(math.cos(a)*(R-.018),math.sin(a)*(R-.018),.008),(math.cos(a)*R,math.sin(a)*R,.019),(math.cos(a+.06)*(R+.018),math.sin(a+.06)*(R+.018),.008)],.0035,'cloth:3a241a',n=3)
    for a in(PI*1.5,PI*.08,PI*.92): m.t([(math.cos(a)*.04,math.sin(a)*.04,-.03),(math.cos(a)*(R-.01),math.sin(a)*(R-.01),0)],[.016,.012],STEEL,n=6)
    m.c(.058,.045,(0,0,-.018),COAL,rot=(PI/2,0,0),n=14,bev=.014); m.c(.032,.05,(0,0,-.015),BRASS,rot=(PI/2,0,0),n=10); m.c(.028,.30,(0,0,-.18),COAL,rot=(PI/2,0,0),n=8,bev=0)
def inner_seat(m):
    """驾驶座，坐垫中心在原点上方；搭着一条毛线毯，后面塞着地图。"""
    m.b((.42,.10,.40),(0,.09,0),IRON); m.b((.46,.06,.44),(0,.17,0),COAL); m.soft((.56,.22,.54),(0,.28,0),LEATHER,n=8,puff=.32)
    for q in(-1,1): m.soft((.14,.20,.52),(q*.24,.31,0),'cloth:6a3e28',n=6,puff=.35)
    m.soft((.56,.20,.70),(0,.66,.27),LEATHER,rot=(PI/2+.14,0,0),n=8,puff=.32); [m.soft((.13,.19,.64),(q*.235,.66,.255),'cloth:6a3e28',rot=(PI/2+.14,0,0),n=6,puff=.35) for q in(-1,1)]
    for q in(-.06,.06): m.t([(q,.96,.30),(q,1.08,.33)],.012,STEEL,n=5)
    m.soft((.32,.13,.20),(0,1.12,.33),LEATHER,rot=(PI/2+.14,0,0),n=6,puff=.35)
    # 毯子搭在靠背上：三色横条，底下一排穗子。
    f=lambda u,v:((u-.5)*.50+.06+.012*math.sin(v*9),1.005-abs(v-.42)*(1.0 if v>.42 else 1.25)+.012*math.sin(u*9),(.305+(v-.42)*.34 if v>.42 else .305-(.42-v)*.30)+(.085 if v>.42 else -.075)*min(1,abs(v-.42)*9)+.008*math.sin(u*14+v*4))
    for i,mt in enumerate((GOLD,WOOL,CLAY,WOOL,SEA,WOOL,GOLD,CLAY)): m.sheet(lambda u,v,i=i:f(u,(i+v)/8),mt,7,2,double=True)
    for i in range(13): x,y,z=f(i/12,1); m.t([(x,y,z),(x+.004,y-.05,z+.004)],[.006,.003],WOOL,n=3)
def inner_loft(m):
    """驾驶室顶上的吊铺，宽 2 米、深 0.62，底面在 y=0：木板、护网、铺盖卷、木箱、暖灯。"""
    slats(m,'z',.62,(0,.015,.31),(2.0,.03,0),5); m.b((2.0,.085,.035),(0,.045,.63),OAK,bev=.010)
    for i in range(15): x=-.93+i*.133; m.o(.010,(x,.045,.650),BRASS,n=1)
    m.soft((.66,.20,.40),(-.60,.13,.33),SEA,n=6,puff=.30)
    m.c(.095,.62,(-.60,.155,.50),MOSS,rot=(0,0,PI/2),n=12,bev=.03); [m.c(.099,.03,(-.60+q,.155,.50),LEATHER,rot=(0,0,PI/2),n=12,bev=0) for q in(-.2,.2)]; [m.c(.05+.012*k,.622+.002*(3-k),(-.60,.155,.50),(WOOL,MOSS)[k%2],rot=(0,0,PI/2),n=10,bev=0) for k in range(2)]
    m.b((.40,.17,.34),(.10,.12,.40),PALE,bev=.008); [m.b((.41,.018,.006),(.10,.065+i*.055,.573),DARK,bev=0) for i in range(3)]; m.b((.16,.05,.008),(.10,.12,.576),CREAM,rot=(0,0,.03),bev=0)
    m.spine((.36,.03,.44),7,random.Random(4),.17,.12,along='x'); m.b((.30,.15,.32),(.76,.11,.40),RUST,bev=.03,seg=2); m.b((.10,.025,.02),(.76,.17,.57),BRASS); [m.b((.03,.155,.326),(.76+q,.11,.40),LEATHER,bev=.004) for q in(-.09,.09)]
def inner_mirror(m):
    """后视镜和挂在下面的小物件，原点在挡风玻璃上沿。"""
    m.t([(0,.02,.0),(0,-.05,.05),(0,-.08,.08)],.010,IRON,n=5); m.b((.30,.09,.03),(0,-.10,.09),COAL,rot=(.12,.0,0),bev=.02,seg=2); m.b((.27,.066,.006),(0,-.10,.107),'glass:7f979c',rot=(.12,0,0),bev=0)
def inner_charm(m):
    """晃来晃去的护身符：弹壳、羽毛和一颗骰子，原点在绳头。"""
    m.t([(0,0,0),(0,-.12,0)],.003,'cloth:3a241a',n=3); m.t([(math.cos(i*PI/6)*.045,-.165+math.sin(i*PI/6)*.045,0) for i in range(13)],.006,LEATHER,n=4)
    for a in(0,PI/3,2*PI/3): m.t([(math.cos(a)*.043,-.165+math.sin(a)*.043,0),(-math.cos(a)*.043,-.165-math.sin(a)*.043,0)],.0018,WOOL,n=3)
    for x,l,mt in((-.03,.09,CLAY),(0,.12,WOOL),(.03,.09,SEA)): m.t([(x,-.205,0),(x,-.225,0)],.002,WOOL,n=3); m.frond((x,-.225,0),(x+.001,-.225-l,.002),.014,mt.replace('cloth','plain'),lift=0,n=3); m.o(.007,(x,-.222,0),BRASS,n=1)
def inner_door(m):
    """后墙上的双开门，宽 1.7、高 1.86，贴着墙，往里凸不到 3 厘米；窗洞留空，玻璃由游戏里装。原点在地上，朝 -z 看。"""
    for q in(-1,1):
        x=q*.43
        m.b((.82,.92,.022),(x,.50,-.011),TEAL,bev=.010); m.b((.62,.56,.010),(x,.50,-.024),'paint:4c807a',bev=.008); [m.b((.56,.012,.006),(x,.30+i*.10,-.030),TEAL,bev=0) for i in range(5)]
        for y,h in((1.005,.11),(1.76,.14)): m.b((.82,h,.022),(x,y,-.011),TEAL,bev=.008)
        for d in(-.36,.36): m.b((.10,.66,.022),(x+d,1.38,-.011),TEAL,bev=.008)
        for y in(.18,1.02,1.72): m.b((.05,.09,.028),(q*.86,y,-.014),BRASS,bev=.006)
    m.b((.05,1.84,.028),(0,.93,-.014),'paint:345c58',bev=.008); m.t([(.09,.98,-.02),(.09,1.0,-.05),(.09,.84,-.05),(.09,.82,-.02)],.011,BRASS,n=6); m.b((.32,.07,.022),(0,.72,-.032),IRON,bev=.008); m.b((.10,.10,.012),(-.12,.72,-.040),BRASS,bev=.004)
def inner_door_one(m):
    """车厢后墙上的单开门，宽 0.84、高 1.84，窗洞留空，和车厢外面那扇是同一扇。"""
    m.b((.80,1.02,.022),(0,.55,-.011),TEAL,bev=.010); m.b((.60,.70,.010),(0,.55,-.024),'paint:4c807a',bev=.008); m.b((.80,.20,.022),(0,1.70,-.011),TEAL,bev=.008)
    for q in(-1,1): m.b((.16,.54,.022),(q*.32,1.33,-.011),TEAL,bev=.008); m.b((.06,1.86,.030),(q*.43,.93,-.012),OAK,bev=.006)
    m.b((.92,.06,.030),(0,1.86,-.012),OAK,bev=.006)
    for y in(.22,1.02,1.70): m.b((.05,.09,.028),(-.40,y,-.016),BRASS,bev=.006)
    m.c(.034,.05,(.30,.96,-.045),BRASS,rot=(PI/2,0,0),n=12); m.b((.07,.16,.012),(.30,.94,-.026),BRASS,bev=.004); m.b((.30,.06,.012),(-.04,.92,-.030),IRON,bev=.004)
def inner_lamp(m):
    """车顶正中的圆吸顶灯，往下 7 厘米。"""
    m.c(.17,.025,(0,-.012,0),BRASS,n=16); m.c(.10,.045,(0,-.045,0),WARM,r2=.145,n=16,bev=.012); [m.t([(math.cos(a)*.15,-.02,math.sin(a)*.15),(math.cos(a)*.115,-.06,math.sin(a)*.115),(0,-.074,0)],.005,BRASS,n=4) for a in(0,PI/2,PI,PI*1.5)]
def inner_wiper(m):
    """雨刷，原点在转轴上，往上伸 0.62。"""
    m.c(.02,.03,(0,0,-.01),INK,rot=(PI/2,0,0),n=8); m.t([(0,0,-.02),(.0,.40,-.03)],.008,INK,n=4); m.b((.016,.46,.014),(0,.40,-.016),INK,bev=0)
def inner_curtain(m):
    """收在窗边的布帘，宽 0.24、高 0.86，原点在挂杆那一头的上沿，往 +z 展开、往 +x 鼓；腰上扎着带子。"""
    def f(u,v):
        k=1-.62*math.exp(-((v-.66)/.17)**2); return (.030+.017*math.sin(u*PI*6+.6)*(.55+.45*k),-.86*v,.012+u*.235*k)
    m.sheet(f,CLAY,18,10,double=True); m.sheet(lambda u,v:(lambda p:(p[0]+.004,p[1],p[2]))(f(u,.955+v*.03)),WOOL,18,1,double=True); m.sheet(lambda u,v:(lambda p:(p[0]+.004,p[1],p[2]))(f(u,.905+v*.02)),WOOL,18,1,double=True)
    m.c(.040,.030,(.030,-.57,.055),GOLD,n=10,bev=.008); m.t([(.0,-.57,.02),(.03,-.60,.05)],.008,GOLD,n=4)
# ---- 家具 ----
def home_bed(m):
    """0.96×1.96，高 0.80。z 正的一头是床头。"""
    for x in(-.44,.44):
        for z in(-.94,.94): m.b((.07,.80 if z>0 else .46,.07),(x,.40 if z>0 else .23,z),OAK,bev=.01)
    slats(m,'y',.44,(0,.55,.955),(.84,0,.03),4); m.b((.96,.045,.07),(0,.777,.945),HONEY,bev=.012); m.b((.84,.18,.03),(0,.26,-.955),HONEY); [m.b((.035,.16,1.84),(q*.455,.24,0),HONEY) for q in(-1,1)]
    # 床底两个抽屉。
    for z in(-.45,.42): m.b((.02,.15,.78),(.468,.10,z),PALE,bev=.008); m.b((.014,.02,.12),(.478,.11,z),BRASS,bev=0)
    m.soft((.90,.24,1.86),(0,.36,0),WOOL,n=8,puff=.16)
    # 拼布被子：六乘七块，边上垂下来。
    pal=(CLAY,WOOL,SEA,GOLD,MOSS,PLUM,WOOL); rng=random.Random(9)
    def q(u,v):
        x=(u-.5)*1.02; z=-.955+v*1.30; e=max(0,abs(x)-.42); y=.475-e*e*22-.012*math.sin(x*17+z*9)*.6+.014*math.sin(z*11+x*4)-max(0,-.86-z)*1.3; return (max(-.478,min(.478,x*.965)),y,z)
    for i in range(6):
        for j in range(7):
            mt=pal[(i*3+j*5+rng.randrange(2))%7]; m.sheet(lambda u,v,i=i,j=j:(lambda p:(p[0],p[1]+.012*(math.sin(u*PI)*math.sin(v*PI))**.6,p[2]))(q((i+u)/6,(j+v)/7)),mt,3,3)
    m.sheet(lambda u,v:(lambda p:(p[0],p[1]+.030*math.sin(v*PI)+.004,p[2]))(q(u,1.0+(v-.4)*.13)),WOOL,10,4)
    m.soft((.52,.17,.34),(-.17,.53,.70),WOOL,rot=(-.35,.08,0),n=6); m.soft((.42,.15,.30),(.22,.54,.64),GOLD,rot=(-.45,-.18,0),n=6); m.soft((.26,.12,.24),(-.02,.56,.50),CLAY,rot=(-.5,.25,0),n=5)
def home_sofa(m):
    """0.44×0.96，高 0.80。"""
    for z in(-.42,.42):
        for x in(-.17,.19): m.c(.022,.09,(x,.045,z),DARK,n=8)
    m.b((.44,.20,.94),(.02,.19,0),PLUM,bev=.05,seg=2)
    for z in(-.19,.19): m.soft((.40,.19,.39),(.05,.36,z),'cloth:8e4c54',n=6,puff=.26); m.soft((.18,.44,.39),(-.12,.58,z),'cloth:8e4c54',rot=(0,0,.16),n=6,puff=.30)
    m.b((.12,.52,.94),(-.18,.53,0),PLUM,bev=.05,seg=3)
    for z in(-.42,.42): m.soft((.44,.44,.13),(.02,.38,z),PLUM,n=6,puff=.24); m.c(.062,.42,(.02,.555,z),PLUM,rot=(0,0,PI/2),n=10,bev=.03)
    m.soft((.12,.26,.28),(.045,.60,.24),GOLD,rot=(.2,.3,.3),n=6); m.soft((.11,.22,.24),(.02,.55,-.26),SEA,rot=(-.2,-.3,.32),n=6)
    f=lambda u,v:(-.255+.50*min(1,v*1.0)*(.10 if v<.35 else 1)*(1 if v>=.35 else v/.35),0,0)
    # 搭在扶手上的毛毯。
    g=lambda u,v:(.02+(u-.5)*.34,.628-max(0,abs(v-.5)-.17)*1.1,-.42+(max(-.075,min(.075,(v-.5)*.30)))+.004*math.sin(u*18))
    for i,mt in enumerate((WOOL,CLAY,WOOL,GOLD,WOOL)): m.sheet(lambda u,v,i=i:g((i+u)/5,v),mt,2,10,double=True)
def home_table(m):
    m.c(.235,.035,(0,.7075,0),HONEY,n=16,bev=.010); m.c(.20,.02,(0,.68,0),OAK,n=16); m.c(.035,.62,(0,.36,0),OAK,n=10); m.c(.05,.05,(0,.62,0),OAK,n=10)
    for a in(0,PI/2,PI,PI*1.5): m.t([(math.cos(a)*.03,.14,math.sin(a)*.03),(math.cos(a)*.13,.09,math.sin(a)*.13),(math.cos(a)*.21,.022,math.sin(a)*.21)],[.026,.022,.018],OAK,n=6)
    m.b((.32,.004,.32),(0,.727,0),CLAY,rot=(0,PI/4,0),bev=0); m.b((.26,.005,.26),(0,.728,0),WOOL,rot=(0,PI/4,0),bev=0)
def home_bookshelf(m):
    """0.38×0.48，高 1.50。"""
    m.b((.02,1.48,.46),(-.21,.75,0),DARK); [m.b((.38,1.50,.025),(-.03,.75,q*.228),OAK) for q in(-1,1)]; r=random.Random(3)
    ys=(.03,.40,.76,1.12,1.485)
    for y in ys: m.b((.37,.03,.44),(-.03,y,0),HONEY)
    m.spine((.03,.415,-.205),8,r,.27,.20); m.spine((.03,.775,-.205),12,r,.28,.20); m.spine((.03,1.135,-.10),9,r,.27,.20)
    m.b((.26,.22,.38),(0,.155,0),PALE,bev=.02); [m.b((.262,.012,.382),(0,.09+i*.05,0),OAK,bev=0) for i in range(4)]; m.b((.01,.05,.10),(.133,.20,0),INK,bev=0)
    m.pot((.05,.415,.13),.045,.07); [m.frond((.05,.49,.13),(.05+math.cos(a)*.085,.53+(i%2)*.05,.13+math.sin(a)*.065),.018,LEAF,lift=.05,n=3) for i,a in enumerate(k*PI/3 for k in range(6))]
    m.c(.035,.09,(.06,1.18,-.16),BRASS,n=10); m.c(.028,.05,(.06,1.18,-.16),WARM,n=10,bev=0)
def home_stove(m):
    """圆肚铸铁炉，直径 0.42，烟囱到 1.92。正面有一扇透火光的门。"""
    for a in(PI/4,PI*.75,PI*1.25,PI*1.75): m.t([(math.cos(a)*.13,.12,math.sin(a)*.13),(math.cos(a)*.17,.0,math.sin(a)*.17)],[.024,.018],IRON,n=5)
    m.c(.165,.05,(0,.13,0),IRON,n=16); m.c(.16,.18,(0,.24,0),COAL,r2=.198,n=16,bev=0); m.c(.198,.16,(0,.41,0),COAL,n=16,bev=0); m.c(.198,.12,(0,.55,0),COAL,r2=.15,n=16,bev=0); [m.c(.205,.018,(0,y,0),IRON,n=16) for y in(.335,.49)]; m.c(.18,.03,(0,.625,0),IRON,n=16)
    m.b((.045,.20,.23),(.185,.41,0),IRON,bev=.012); m.b((.03,.135,.165),(.200,.41,0),FIRE,bev=.004); [m.b((.012,.15,.014),(.217,.41,z),IRON,bev=0) for z in(-.055,0,.055)]; m.b((.012,.014,.18),(.217,.41,0),IRON,bev=0); m.c(.014,.05,(.222,.41,.10),BRASS,rot=(0,0,PI/2),n=6,bev=0)
    m.b((.05,.02,.20),(.19,.255,0),IRON,bev=.006); m.c(.05,1.28,(-.10,1.28,0),IRON,n=12,bev=0); [m.c(.058,.03,(-.10,y,0),STEEL,n=12) for y in(.70,1.18,1.70)]
    m.c(.075,.10,(.06,.69,.03),RUST,r2=.06,n=12,bev=.015); m.o(.02,(.06,.752,.03),INK,n=1); m.t([(.12,.68,.03),(.17,.72,.03),(.175,.745,.03)],[.016,.011,.009],RUST,n=5); m.t([(.06-.055,.735,.03),(.06-.03,.80,.03),(.06+.03,.80,.03),(.06+.055,.735,.03)],.006,INK,n=4)
def home_lamp(m):
    m.c(.13,.03,(0,.015,0),IRON,n=16); m.t([(0,.03,0),(0,.7,0),(0,1.34,0)],[.016,.013,.013],BRASS,n=8); m.c(.03,.05,(0,.62,0),OAK,n=8)
    m.c(.14,.23,(0,1.455,0),'glow:ffcf86',r2=.085,n=16,bev=0); m.c(.143,.02,(0,1.345,0),CLAY,n=16); m.c(.09,.018,(0,1.572,0),CLAY,n=16); [m.t([(math.cos(a)*.142,1.335,math.sin(a)*.142),(math.cos(a)*.142,1.30,math.sin(a)*.142)],.004,CLAY,n=3) for a in(i*PI/8 for i in range(16))]
def home_kitchen(m):
    """0.48×0.98，台面高 0.88。z 正的一头是炉子，负的一头是水槽。"""
    m.b((.42,.10,.94),(-.02,.05,0),INK); m.b((.44,.74,.96),(-.01,.46,0),GREEN,bev=.01); m.b((.48,.04,.98),(0,.86,0),HONEY,bev=.010)
    for z,w in((-.315,.29),(0,.29),(.315,.29)): m.b((.014,.46,w),(.214,.36,z),'paint:7d9a70',bev=.008); m.b((.010,.34,w-.09),(.221,.36,z),GREEN,bev=.004); m.b((.014,.12,w),(.214,.68,z),'paint:7d9a70',bev=.008); m.b((.018,.016,.09),(.226,.68,z),BRASS,bev=.004); m.c(.012,.02,(.228,.52,z+.10),BRASS,rot=(0,0,PI/2),n=6,bev=0)
    m.b((.32,.015,.34),(.01,.883,.27),INK,bev=.006)
    for z,r in((.19,.055),(.35,.055)): m.c(r,.012,(.01,.892,z),IRON,n=12,bev=0); [m.b((r*2.2,.010,.010),(.01,.902,z),INK,rot=(0,a,0),bev=0) for a in(0,PI/2)]
    m.c(.075,.10,(.01,.955,.35),CLAY.replace('cloth','paint'),n=14,bev=.015); m.c(.078,.014,(.01,1.01,.35),STEEL,n=14); m.o(.013,(.01,1.025,.35),INK,n=1); [m.b((.03,.014,.03),(.01+q*.09,.975,.35),INK) for q in(-1,1)]
    m.b((.30,.012,.32),(.01,.884,-.24),STEEL,bev=.004); m.b((.24,.014,.26),(.01,.885,-.24),'metal:565b5e',bev=.004); m.t([(-.18,.88,-.24),(-.18,1.07,-.24),(-.13,1.115,-.24),(-.05,1.10,-.24),(-.04,1.05,-.24)],.012,BRASS,n=6); [m.c(.016,.04,(-.18,.90,-.24+q*.06),BRASS,n=6) for q in(-1,1)]
    # 靠墙一块瓷砖挡板，挂着锅铲。
    m.b((.012,.20,.98),(-.234,.98,0),CREAM,bev=0); [m.b((.014,.004,.98),(-.232,.93+i*.065,0),'paint:b9ab8e',bev=0) for i in range(3)]; [m.b((.014,.2,.004),(-.232,.98,-.42+i*.12),'paint:b9ab8e',bev=0) for i in range(8)]
    m.c(.04,.11,(-.15,.935,.05),TERRA,n=10); [m.t([(-.15,.96,.05),(-.15+dx,1.09,.05+dz)],[.006,.009],mt,n=4) for dx,dz,mt in((.02,.02,HONEY),(-.01,.03,PALE),(.01,-.03,STEEL))]; m.b((.02,.014,.24),(.235,.79,-.24),BRASS,bev=0); m.sheet(lambda u,v:(.247+.004*math.sin(u*12),.795-v*.22,-.32+u*.16),CLAY,5,3,double=True)
def home_fridge(m):
    """圆角小冰箱，0.47×0.46，高 1.40，贴满了东西。"""
    B='paint:d9e0cf'; m.b((.42,1.34,.46),(-.01,.70,0),B,bev=.05,seg=3); [m.c(.02,.04,(x,.02,z),INK,n=6,bev=0) for x in(-.15,.15) for z in(-.17,.17)]
    m.b((.04,.90,.43),(.205,.50,0),B,bev=.02,seg=2); m.b((.04,.36,.43),(.205,1.16,0),B,bev=.02,seg=2); m.b((.03,.012,.42),(.20,.965,0),INK,bev=0); [m.t([(.225,y-l,.17),(.245,y-l+.03,.17),(.245,y+l-.03,.17),(.225,y+l,.17)],.009,STEEL,n=5) for y,l in((.78,.10),(1.13,.07))]
    m.b((.008,.05,.14),(.228,1.27,-.06),BRASS,bev=.003)
    for y,z,w,h,mt,r in((.80,-.08,.13,.16,'paint:e9e0c8',.08),(.78,.05,.09,.11,MUSTARD,-.12),(.60,-.05,.12,.09,'paint:7fa3a8',.05),(1.13,-.10,.10,.13,'paint:c98a6a',-.06),(.62,.09,.06,.06,RUST,.2)): m.b((.004,h,w),(.2275,y,z),mt,rot=(r,0,0),bev=0); m.o(.010,(.232,y+h*.42,z),(RUST,TEAL)[int(y*50)%2],n=1)
def home_locker(m):
    """0.47×0.46，高 1.60，旧铁皮柜，门缝里夹着外套。"""
    m.b((.42,1.56,.46),(-.01,.80,0),TEAL,bev=.012); m.b((.40,.04,.44),(-.01,.02,0),INK)
    for q in(-1,1):
        z=q*.112; m.b((.02,1.44,.215),(.208,.81,z),'paint:4c807a',bev=.008); [m.b((.008,.010,.13),(.220,1.38-i*.035,z),INK,bev=0) for i in range(4)]; [m.b((.008,.010,.13),(.220,.28-i*.035,z),INK,bev=0) for i in range(3)]
    m.b((.03,.13,.022),(.226,.86,.03),STEEL,bev=.006); m.b((.004,.15,.11),(.2195,1.05,-.11),'paint:e2d3ac',rot=(.08,0,0),bev=0); m.b((.004,.07,.07),(.2195,.62,.12),MUSTARD,rot=(.78,0,0),bev=0); m.b((.004,.03,.16),(.2195,.50,-.10),'paint:9a9488',rot=(-.4,0,0),bev=0)
def home_armchair(m):
    for x in(-.17,.20):
        for z in(-.24,.24): m.c(.022,.09,(x,.045,z),DARK,n=8)
    m.b((.52,.18,.58),(.02,.18,0),SEA,bev=.05,seg=2); m.soft((.42,.18,.38),(.06,.36,0),'cloth:4f7f86',n=6,puff=.28); m.soft((.20,.62,.56),(-.19,.55,0),SEA,rot=(0,0,.10),n=7,puff=.26); m.soft((.14,.40,.38),(-.09,.60,0),'cloth:4f7f86',rot=(0,0,.14),n=6,puff=.3)
    for z in(-.262,.262): m.soft((.48,.40,.14),(.03,.38,z),SEA,n=6,puff=.24)
    m.soft((.10,.24,.26),(.0,.57,.02),GOLD,rot=(.35,0,.3),n=5)
def home_guitar(m):
    """挂在墙上：原点贴墙，往 +x 凸。"""
    for y,r in((-.24,.165),(-.05,.120),(-.145,.115)): m.c(r,.075,(.045,y,0),'wood:c98d4e',rot=(0,0,PI/2),n=16,bev=.010)
    for y,r in((-.24,.157),(-.05,.112)): m.c(r,.004,(.085,y,0),'wood:d9a566',rot=(0,0,PI/2),n=16,bev=0)
    m.c(.048,.006,(.086,-.12,0),INK,rot=(0,0,PI/2),n=14,bev=0); m.b((.012,.022,.12),(.090,-.27,0),DARK,bev=0); m.b((.022,.46,.045),(.088,.20,0),DARK,bev=.004); m.b((.02,.10,.068),(.080,.46,0),OAK,bev=.008); [m.b((.004,.004,.046),(.100,.02+i*.05,0),BRASS,bev=0) for i in range(8)]
    for i in range(4): m.b((.002,.72,.0022),(.1015,.09,-.015+i*.010),STEEL,bev=0)
    for q in(-1,1): [m.c(.008,.03,(.08,.44+i*.03,q*.045),STEEL,rot=(PI/2,0,0),n=5,bev=0) for i in range(2)]
def home_pendant(m):
    m.c(.06,.03,(0,-.015,0),BRASS,n=12); m.t([(0,-.03,0),(0,-.20,0)],.006,INK,n=4); m.c(.18,.13,(0,-.26,0),RUST,r2=.05,n=16,bev=.004); m.c(.168,.006,(0,-.3285,0),'plain:f0e2c0',n=16,bev=0); m.o(.055,(0,-.32,0),WARM,n=2)
def home_hanging_plant(m):
    for a in(0,PI*2/3,PI*4/3): m.t([(0,0,0),(math.cos(a)*.10,-.20,math.sin(a)*.10)],.004,WOOL,n=3)
    m.c(.075,.11,(0,-.24,0),WOOL.replace('cloth','plain'),r2=.105,n=12); m.c(.108,.02,(0,-.20,0),CLAY.replace('cloth','plain'),n=12,bev=0); r=random.Random(5)
    for i in range(16): a=i*2.4; l=r.uniform(.10,.15); m.frond((math.cos(a)*.03,-.19,math.sin(a)*.03),(math.cos(a)*l,-.20-r.uniform(-.06,.07),math.sin(a)*l),.024,(LEAF,PINE)[i%2],lift=.05,n=3)
    for a,l in((.4,.34),(2.6,.28),(4.3,.38)):
        x,z=math.cos(a)*.115,math.sin(a)*.115; m.t([(x*.7,-.19,z*.7),(x,-.24,z),(x*1.05,-.20-l,z*1.05)],.003,PINE,n=3)
        for k in range(6): q=.25+k*l/6.5; s=1 if k%2 else -1; m.frond((x,-q,z),(x+s*.045*math.sin(a),-q-.03,z-s*.045*math.cos(a)),.015,LEAF,lift=.01,n=2)
def home_long_rug(m):
    """0.66×1.80 的编织毯，两头有穗。"""
    pal=(CLAY,WOOL,CLAY,SEA,GOLD,SEA,CLAY,WOOL,PLUM,GOLD,PLUM,WOOL,CLAY,SEA,GOLD,SEA,CLAY,WOOL,CLAY)
    n=len(pal); L=1.72
    for i,mt in enumerate(pal): z=(i-(n-1)/2)*L/n; m.b((.64,.012,L/n+.001),(0,.006,z),mt,bev=0)
    for i in(4,9,14): z=(i-(n-1)/2)*L/n; [m.b((.050,.002,.050),(-.26+k*.104,.013,z),WOOL,rot=(0,PI/4,0),bev=0) for k in range(6)]
    for q in(-1,1): [m.b((.010,.006,.04),(-.31+i*.031,.004,q*(L/2+.02)),WOOL,bev=0) for i in range(21)]
def home_cat_bed(m):
    m.t([(math.cos(i*PI/8)*.215,.07,math.sin(i*PI/8)*.215) for i in range(17)],.055,MOSS,n=7); m.c(.20,.05,(0,.035,0),WOOL,n=14); O='plain:d98a3e'; W='plain:f0e4cc'; S='plain:b5652a'
    # 蜷着睡觉的橘猫。
    m.blob([((-.02,.12,.11),(.075,.075,.065),(-.055,-.05,.11),(.085,.085,.075)),((.02,.055,.13),(.05,.05,.05),(-.02,.12,.11),.055),((.075,.02,.145),(.058,.052,.050),(.095,.02,.140),(.040,.035,.032)),((-.03,-.12,.09),(.055,.05,.05),(-.05,.0,.10),.06)],O,vox=.012,tris=700)
    m.t([(-.03,.10,.15),(.06,.075,.15),(.12,.06,.09),(.135,.07,.02)],[.024,.026,.024,.014],O,n=6)
    for z in(-.052,.012): m.c(.018,.04,(.075,.198,z),O,r2=.002,n=4,bev=0)
    m.o(.022,(.128,.130,-.02),W,sc=(.8,.7,1.2),n=1); m.o(.006,(.146,.138,-.02),'plain:c4615a',n=1); [m.b((.004,.003,.018),(.124,.152,z),INK,bev=0) for z in(-.040,.0)]
    for i in range(4): a=.5+i*.45; m.t([(-.10+.02*i,.17,.02+.035*i-.05),(-.055+.02*i,.193,.02+.035*i-.05),(-.0+.02*i,.170,.02+.035*i-.05)],.006,S,n=4)
def home_painting(m):
    m.b((.03,.44,.62),(.015,0,0),OAK,bev=.008); m.b((.006,.37,.55),(.031,0,0),'paint:f0b56a',bev=0)
    def leafy(pts,mt,x):
        bm=bmesh.new(); f=bm.faces.new([bm.verts.new((x,-z,y)) for y,z in pts]); f.normal_update()
        if f.normal.x<0: f.normal_flip()
        bmesh.ops.triangulate(bm,faces=bm.faces[:]); m.add(bm,mt,False)
    m.c(.055,.004,(.035,.07,.10),'paint:fff0c0',rot=(0,0,PI/2),n=16,bev=0); leafy([(-.02,-.275),(.05,-.16),(.0,-.06),(.07,.06),(.01,.17),(.05,.275),(-.185,.275),(-.185,-.275)],'paint:8a7f9c',.0365); leafy([(-.08,-.275),(-.03,-.12),(-.09,.03),(-.05,.18),(-.08,.275),(-.185,.275),(-.185,-.275)],'paint:55748a',.038); leafy([(-.185,-.06),(-.09,.0),(-.09,.02),(-.185,.10)],'paint:3b3a40',.0395); leafy([(-.13,-.275),(-.11,-.12),(-.185,-.04),(-.185,-.275)],'paint:6d8a62',.0395)
def home_photos(m):
    r=random.Random(2)
    for y,z,h,w,f,s in((.14,-.14,.20,.16,OAK,'c98a6a'),(.12,.10,.16,.22,CREAM,'7fa3a8'),(-.12,-.10,.18,.24,CREAM,'d9b46a'),(-.11,.15,.22,.17,DARK,'8a9c78')):
        m.b((.022,h,w),(.011,y,z),f,bev=.006); m.b((.004,h-.045,w-.045),(.024,y,z),'paint:'+s,bev=0); m.b((.005,(h-.045)*.35,w-.045),(.0245,y-(h-.045)*.325,z),'paint:5d5548',bev=0)
        for k in(-1,1): m.c(.013,.004,(.028,y-.002,z+k*w*.13),'plain:e0b48c',rot=(0,0,PI/2),n=8,bev=0); m.b((.004,h*.20,w*.17),(.0275,y-.012-h*.12,z+k*w*.13),(CLAY,SEA,GOLD,MOSS)[r.randrange(4)],bev=0)
def home_shelf(m):
    m.b((.23,.028,.80),(.118,.014,0),HONEY,bev=.008); [m.t([(.01,-.11,z),(.03,-.06,z),(.10,-.012,z),(.20,-.004,z)],.009,IRON,n=5) for z in(-.30,.30)]
def home_tea(m):
    m.b((.22,.016,.32),(0,.008,0),OAK,bev=.006); m.o(.062,(0,.075,.06),SEA.replace('cloth','paint'),sc=(1,.92,1)); m.c(.028,.012,(0,.132,.06),SEA.replace('cloth','paint'),n=10); m.o(.010,(0,.145,.06),BRASS,n=1); m.t([(0,.075,.115),(0,.10,.145),(0,.118,.155)],[.014,.010,.008],SEA.replace('cloth','paint'),n=5); m.t([(0,.115,.012),(0,.12,-.018),(0,.06,-.022),(0,.05,.005)],.007,BRASS,n=4); m.mug((.055,.016,-.09),CREAM,.030); m.mug((-.05,.016,-.10),MUSTARD,.030)
def home_books(m):
    for i,(mt,a,h) in enumerate((('paint:9c4a35',0,.036),('paint:3f6f6b',.2,.034),('paint:d9b46a',-.15,.038),('paint:5d6a48',.35,.026))): y=.018+i*.036; m.b((.17-i*.007,h*.8,.23-i*.01),(0,y,0),'paint:efe6cf',rot=(0,a,0),bev=0); [m.b((.175-i*.007,.005,.24-i*.01),(0,y+q*h*.44,0),mt,rot=(0,a,0),bev=0) for q in(-1,1)]; m.b((.006,h*.9,.24-i*.01),(-.0875*math.cos(a),y,.0875*math.sin(a)),mt,rot=(0,a,0),bev=0)
HANG=('guitar','pendant','hanging_plant','painting','photos','boy_drawing','boss_keys','shelf','long_rug','poster','clock','mirror','wall_lamp','dartboard','curtain','bunting','star_lights','lantern','chime','round_rug','bear_rug')
def run(space):
    """把 inner_ 和 home_ 开头的都导出来，命令行里写了名字就只导那几个。"""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    every={k:v for k,v in space.items() if k.startswith(('inner_','home_','yard_','raid_','mount_')) and v.__module__==space['__name__']}
    loose={'home_'+k for k in HANG}|{'inner_lamp','inner_charm','inner_mirror','inner_wiper','inner_wheel','inner_loft','yard_mill_blade','yard_saw_blade','yard_drill_bit','yard_haul_log','yard_nest_heart','yard_crust_a','yard_crust_b','yard_crust_a_d','yard_crust_b_d','yard_kerchief','yard_kerchief_b','raid_machete','raid_crossbow','raid_hammer','raid_door','raid_saw','yard_log_loose','yard_rig_bit','yard_ore_bucket','yard_extractor_beam','yard_extractor_plate','yard_extractor_weight','yard_extractor_wheel','yard_extractor_screw','yard_extractor_lid','yard_extractor_piston','yard_extractor_needle','yard_extractor_oil'}
    for n in sys.argv[2:] or every:
        random.seed(1); m=Room(n); every[n](m); m.export(OUT+n+'.glb',rays=32,dist=.45,ground=n not in loose,weigh=True)
if __name__=='__main__': run(globals())
