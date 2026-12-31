"""生物燃油提取器的三级外形：python3 tools/art/extractor.py 输出文件夹 [名字…]
坐标和 yard.py 一样，原点在地面正中，正面朝 +x，长边沿 z，三级都占 1.0×1.5。
丢尸体的大口三级都在 (0, 1.0, -0.28) 上方，存油的玻璃筒都在 z=+0.45 那头。
会动的部分和油柱是单独的模型，怎么摆、怎么动写在 scripts/art/extractor.gd。
"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from yard import *
RUSTY='metal:8a4a26'; TAR='plain:17130f'; SLUDGE='plain:2a1d10'; BRICK='stone:9a5a44'; ROPE='cloth:c8a868'; COPPER='metal:b8703c'; OIL='glow:e0901c'; TANK='paint:4c6b5a'; BONE='paint:e6dcc0'; OCHRE='paint:c98a2a'
MZ=-.28; OZ=.45
class Lean:
    """省面：细的板条不倒角，圆的少分几段，远近都看不出来。"""
    def __init__(s,m,thin,cut): s.m,s.thin,s.cut=m,thin,cut
    def __getattr__(s,k): return getattr(s.m,k)
    def b(s,size,at,mt,rot=(0,0,0),bev=.012,seg=1,**k): s.m.b(size,at,mt,rot=rot,bev=0 if min(size)<s.thin else bev,seg=1,**k)
    def c(s,r,h,at,mt,rot=(0,0,0),r2=None,n=12,bev=.008): s.m.c(r,h,at,mt,rot=rot,r2=r2,n=max(5,round(n*s.cut)) if r<.2 else n,bev=bev if r>.12 else 0)
    def t(s,pts,r,mt,n=6): s.m.t(pts,r,mt,n=max(4,round(n*s.cut)))
def lathe(m,at,pts,mt,n=16,wob=0,seed=1,double=True):
    """绕竖轴转出来的薄壳，pts 是 (半径, 高)；wob 是边缘砸得多歪。"""
    r=random.Random(seed); w=[r.uniform(-1,1)*wob for _ in range(n)]; x,y,z=at
    def f(u,v):
        i=round(u*n)%n; j=round(v*(len(pts)-1)); R,h=pts[j]; k=j/(len(pts)-1); a=i*2*PI/n; return (x+math.cos(a)*(R+w[i]*k),y+h+w[(i*5)%n]*k*.6,z+math.sin(a)*(R+w[i]*k))
    m.sheet(f,mt,n,len(pts)-1,double=double)
def spike(m,a,b,r,mt=STEEL): m.t([a,b],[r,.002],mt,n=5)
def skull(m,x,y,z,k=1.):
    """白漆刷的骷髅，贴在朝 +x 的面上。"""
    m.b((.006,.15*k,.17*k),(x,y+.03*k,z),BONE,bev=.003); m.b((.006,.07*k,.10*k),(x,y-.07*k,z),BONE,bev=.002)
    for q in(-1,1): m.c(.027*k,.010,(x,y+.02*k,z+q*.040*k),TAR,rot=(0,0,PI/2),n=8,bev=0)
    m.b((.010,.026*k,.018*k),(x,y-.025*k,z),TAR,bev=0); [m.b((.010,.05*k,.006*k),(x,y-.08*k,z+q*.024*k),TAR,bev=0) for q in(-1,0,1)]
def drip(m,x,y,z,l,r=.012,mt=TAR): m.t([(x,y,z),(x+.004,y-l*.6,z),(x+.004,y-l,z)],[r,r*.8,r*1.15],mt,n=5)
def puddle(m,x,z,R,seed=1,mt=TAR):
    r=random.Random(seed); n=14; w=[r.uniform(.72,1.15) for _ in range(n+1)]; w[n]=w[0]
    m.sheet(lambda u,v:(x+math.cos(u*2*PI)*R*w[round(u*n)]*v,.012+.004*(1-v),z-math.sin(u*2*PI)*R*w[round(u*n)]*v*1.2),mt,n,2)
def jug(m,x,z,y,h,R,bars=6,mt=BRASS,back=True):
    """看油的玻璃筒：上下两个箍、一圈护条，背后衬一片暗色，油柱另算（半径 R、高 h，底在 y）。"""
    for q in(y-.02,y+h+.02): m.c(R*1.22,.045,(x,q,z),mt,n=16,bev=.006)
    ring(m,(x,y+h*.5,z),R*1.12,.010,mt,n=16)
    for i in range(bars): a=(i+.5)*2*PI/bars; m.t([(x+math.cos(a)*R*1.12,y,z+math.sin(a)*R*1.12),(x+math.cos(a)*R*1.12,y+h,z+math.sin(a)*R*1.12)],.010,mt,n=5)
    if back: m.sheet(lambda u,v:(x+math.cos(PI*.5+u*PI)*R*1.05,y+h*v,z+math.sin(PI*.5+u*PI)*R*1.05),'plain:3a4a48',8,1,double=True)
def home_extractor(m):
    """1 级：半截油桶加一根压杆，坠着石头自己往下压。漏油。"""
    r=random.Random(5)
    # 砖头垫着的油桶，桶口接了一圈砸弯的铁皮。
    for a in(.6,2.7,4.7):
        for i in range(2): m.b((.15,.085,.24),(math.cos(a)*.25,.045+i*.087,MZ+math.sin(a)*.25),BRICK,rot=(0,-a+i*.25,0),bev=.010)
    lathe(m,(0,0,MZ),[(.02,.20),(.345,.19),(.36,.22),(.36,.42),(.375,.44),(.36,.46),(.36,.66),(.375,.68),(.36,.70),(.36,.88)],RUSTY,18,.006)
    lathe(m,(0,.86,MZ),[(.345,0),(.40,.07),(.50,.17)],OCHRE,14,.030,3); lathe(m,(0,.83,MZ),[(.375,0),(.385,.03),(.375,.06)],IRON,18)
    m.c(.35,.02,(0,.50,MZ),TAR,n=16,bev=0)
    for i in range(9): a=i*2*PI/9+.2; m.c(.014,.02,(math.cos(a)*.375,.86,MZ+math.sin(a)*.375),STEEL,rot=(PI/2,0,-a+PI/2) if 0 else (0,-a,PI/2),n=6,bev=0)
    skull(m,.366,.57,MZ,1.15)
    for q,l in((-.52,.20),(-.12,.28),(-.02,.12)): drip(m,.372 if abs(q-MZ)<.2 else .29,.86,q,l,.013,SLUDGE)
    # 补丁和铁箍。
    m.b((.012,.16,.15),(.31,.32,-.49),STEEL,rot=(0,.72,.05),bev=.004); [m.c(.009,.014,(.318+s*.036,.32+q*.055,-.492+s*.045),IRON,rot=(0,.72,PI/2),n=6,bev=0) for q in(-1,1) for s in(-1,1)]
    # 两根木头立柱夹着杠杆，砸在桶后头。
    for x in(-.13,.13): log(m,(x,0,-.70),(x,1.76,-.70),.052,7); m.t([(x,1.38,-.70),(x*1.0,.06,-.40+.0)] if 0 else [(x*2.6,.03,-.62),(x,.80,-.70)],.032,BARK,n=6)
    m.c(.030,.40,(0,1.62,-.70),STEEL,rot=(0,0,PI/2),n=8); [m.c(.045,.02,(x,1.62,-.70),IRON,rot=(0,0,PI/2),n=6) for x in(-.20,.20)]
    for y in(1.20,.30):
        for k in range(3): m.t([(-.19,y+k*.028,-.755),(.19,y+k*.028+.012,-.755),(.19,y+k*.028+.014,-.645),(-.19,y+k*.028+.02,-.645),(-.19,y+k*.028,-.755)],.013,ROPE,n=4)
    # 前头那根叉柱，压杆落到底搁在上头，还挂着块红布。
    log(m,(-.30,0,.66),(-.18,1.04,.62),.040,7); m.t([(-.18,1.0,.62),(-.10,1.14,.58)],[.030,.020],BARK,n=6); m.t([(-.19,1.0,.62),(-.28,1.13,.66)],[.030,.020],BARK,n=6)
    # 出油的管子，拿布缠着，边漏边流进大玻璃瓶。
    m.t([(.20,.30,-.02),(.24,.44,.10),(.22,.74,.24),(.20,.80,.36),(.20,.76,OZ)],[.034,.030,.030,.030,.026],COPPER,n=8); m.o(.055,(.235,.52,.13),'cloth:a89878',sc=(1,1.3,1),n=1); m.c(.045,.05,(.20,.30,-.03),BRASS,n=8); drip(m,.24,.47,.13,.22)
    m.b((.42,.14,.42),(.20,.085,OZ),DARK,bev=.008); [m.b((.44,.035,.44),(.20,q,OZ),OAK,bev=.005) for q in(.045,.13)]
    jug(m,.20,OZ,.20,.40,.150,5,RUSTY); lathe(m,(.20,.62,OZ),[(.17,0),(.13,.05),(.055,.10),(.055,.16)],'glass:5a8a80',12)
    puddle(m,.30,.10,.22,2); puddle(m,.10,.0-.62,.15,5); m.c(.10,.13,(.40,.075,.12),IRON,r2=.115,n=10); m.c(.095,.01,(.40,.135,.12),TAR,n=10,bev=0); m.t([(.40,.14,.02),(.40,.26,.12),(.40,.14,.22)],.006,STEEL,n=4)
def yard_extractor_beam(m):
    """1 级的压杆，原点在后头的转轴，往 +z 伸 1.30。"""
    log(m,(0,0,-.10),(0,0,1.24),.056,8); m.t([(0,0,1.16),(0,.01,1.42)],[.030,.026],DARK,n=7); m.c(.075,.10,(0,0,0),IRON,rot=(0,0,PI/2),n=10)
    for z in(.42,1.0): [m.t([(math.cos(i*PI/4)*.062,math.sin(i*PI/4)*.062,z+k*.026) for i in range(9)],.013,ROPE,n=4) for k in(-1,0,1)]
def yard_extractor_plate(m):
    """1 级的压盘，原点在挂钩，往下吊 0.55；坠着一只磨旧的井盖。"""
    ring(m,(0,-.03,0),.045,.012,STEEL,n=10,axis='x'); m.t([(0,-.06,0),(0,-.50,0)],.028,RUSTY,n=8); m.c(.30,.055,(0,-.535,0),IRON,n=18,bev=.010); m.c(.10,.07,(0,-.49,0),RUSTY,n=10); [m.b((.26,.012,.030),(0,-.505,0),STEEL,rot=(0,a,0),bev=0) for a in(0,PI/3,2*PI/3)]
    for i in range(8): a=i*PI/4; spike(m,(math.cos(a)*.24,-.555,math.sin(a)*.24),(math.cos(a)*.24,-.62,math.sin(a)*.24),.022)
def yard_extractor_weight(m):
    """1 级吊在杆头的石头，原点在绳结，往下吊。"""
    m.t([(0,0,0),(0,-.20,0)],.014,ROPE,n=5); m.o(.165,(0,-.35,0),'stone:8a867c',sc=(1,.92,1.12),n=2)
    for a in(0,PI/2): m.t([(math.cos(a)*math.sin(q)*.172,-.35+math.cos(q)*.158,math.sin(a)*math.sin(q)*.190) for q in [i*2*PI/12 for i in range(13)]],.013,ROPE,n=4)
def hopper(m,y0,y1,R0,R1,mt,trim,n=4,turn=PI/4):
    """方口漏斗，里头是黑的。"""
    c=lambda R,i,y:(math.cos(turn+i*2*PI/n)*R,y,MZ+math.sin(turn+i*2*PI/n)*R)
    for i in range(n): m.sheet(lambda u,v:tuple(V(c(R0,i,y0)).lerp(V(c(R0,i+1,y0)),u).lerp(V(c(R1,i,y1)).lerp(V(c(R1,i+1,y1)),u),v)),mt,4,2,double=True); m.t([c(R1,i,y1),c(R1,i+1,y1)],.022,trim,n=6); m.t([c(R0,i,y0),c(R1,i,y1)],.016,trim,n=5)
def home_extractor_2(m):
    """2 级：工字钢架子、马达带皮带轮，螺杆往下拧。"""
    m=Lean(m,.06,.8)
    for z in(-.70,.16):
        for x in(-.40,.40): m.b((.075,.86,.075),(x,.45,z),RED,bev=.010); m.b((.14,.025,.14),(x,.013,z),IRON,bev=.005)
        m.b((.86,.075,.075),(0,.86,z),RED,bev=.010); m.b((.86,.05,.05),(0,.16,z),RED,bev=.008)
        for q in(-1,1): m.t([(q*.38,.20,z),(-q*.0,.52,z)],.018,IRON,n=5)
    for x in(-.40,.40): m.b((.075,.075,.90),(x,.86,-.27),RED,bev=.010)
    # 立架和顶梁，螺杆从正中穿下来。
    for z in(-.70,.16): m.b((.085,1.12,.085),(-.40,1.44,z),RED,bev=.010); m.t([(-.40,1.02,z),(-.18,.90,z)],.020,IRON,n=5); m.b((.46,.085,.085),(-.20,1.96,z),RED,bev=.010)
    m.b((.12,.11,.98),(0,1.985,-.27),RED,bev=.014); hazard(m,(.126,.05,.94),(0,1.985,-.27),13); m.c(.085,.16,(0,1.985,MZ),BRASS,n=10)
    m.b((.05,.05,.90),(-.40,1.96,-.27),RED,bev=.006)
    # 榨桶：铆钉铁桶，外头三道箍，方口漏斗。
    m.c(.33,.50,(0,.50,MZ),STEEL,n=18,bev=.012)
    for y in(.30,.50,.70): ring(m,(0,y,MZ),.335,.018,IRON,n=20); [m.c(.012,.012,(math.cos(a)*.352,y,MZ+math.sin(a)*.352),BRASS,rot=(0,-a,PI/2),n=6,bev=0) for a in [i*2*PI/10+.1 for i in range(10)]]
    hopper(m,.74,1.04,.36,.68,OCHRE,IRON); m.c(.335,.02,(0,.765,MZ),TAR,n=16,bev=0)
    for q in(-.62,-.45,-.28,-.11,.06): spike(m,(.475,1.03,q),(.53,1.14,q),.022)
    m.b((.012,.20,.20),(.413,.56,-.27),YELLOW,bev=.004); skull(m,.424,.575,-.27,.85); [m.b((.008,.20,.022),(.360,.45,q),INK,bev=0) for q in()]
    for q,l in((-.52,.14),(-.02,.20)): drip(m,.435,.93,q,l,.011,SLUDGE)
    # 马达、烟囱和传动。
    m.b((.32,.05,.44),(-.12,.80,.46),IRON,bev=.006); m.b((.26,.24,.34),(-.14,.95,.48),GREY,bev=.03,seg=2); [m.b((.275,.014,.30),(-.14,.87+i*.045,.48),IRON,bev=0) for i in range(5)]; m.b((.16,.08,.20),(-.14,1.11,.48),IRON,bev=.02); m.c(.055,.10,(-.14,.95,.27),STEEL,rot=(PI/2,0,0),n=10)
    [m.b((.05,.78,.05),(x,.40,z),IRON,bev=.006) for x in(-.25,.0) for z in(.64,)]; m.b((.28,.05,.05),(-.12,.16,.64),IRON,bev=.006)
    m.t([(-.22,1.10,.58),(-.30,1.18,.64),(-.30,1.62,.64),(-.36,1.72,.66)],[.028,.030,.030,.040],RUSTY,n=8); ring(m,(-.30,1.40,.64),.036,.009,BRASS,n=8); m.b((.16,.13,.16),(-.06,1.22,.52),MUSTARD,bev=.03,seg=2); m.c(.022,.035,(-.06,1.30,.56),INK,n=8)
    for q in(-.055,.055): m.t([(-.14+q,.95,.235),(-.14+q*2.3,1.60,.235)],.011,INK,n=4)
    m.t([(-.14,1.64,.235),(-.14,1.64,.14)],.030,STEEL,n=8); m.b((.10,.14,.05),(-.26,1.64,.16),IRON,bev=.006); m.t([(-.14,1.64,.15),(-.06,1.80,-.05),(-.02,1.90,-.20)],.012,INK,n=4)
    # 滤油的盘管和看油的长玻璃筒。
    m.t([(.0,.28,.03),(.10,.24,.10),(.26,.24,.12),(.33,.40,.14)]+[(.24+math.cos(i*.9)*.10,.42+i*.026,.24+math.sin(i*.9)*.10) for i in range(15)]+[(.24,.98,.32),(.26,1.22,.40),(.26,1.22,OZ),(.26,1.12,OZ)],.020,COPPER,n=6)
    m.b((.36,.20,.36),(.26,.12,OZ+.04),TANK,bev=.03,seg=2); m.b((.37,.03,.37),(.26,.12,OZ+.04),IRON,bev=.004); jug(m,.26,OZ,.28,.78,.115,6,BRASS); [m.b((.012,.008,.07),(.392,.38+i*.13,OZ),BONE,bev=0) for i in range(6)]
    m.c(.020,.07,(.46,.14,OZ),BRASS,rot=(0,0,PI/2),n=8); ring(m,(.49,.17,OZ),.035,.008,RED,n=10,axis='x'); m.b((.05,.16,.13),(.425,.60,.10),IRON,bev=.010) if 0 else None
    m.b((.05,.17,.14),(.425,1.0,.16) if 0 else (.445,.62,.16),YELLOW,bev=.012); m.c(.018,.02,(.474,.66,.13),GREEN_ON,rot=(0,0,PI/2),n=8); m.c(.022,.03,(.478,.59,.17),'plain:c8321f',rot=(0,0,PI/2),n=8); puddle(m,.30,-.30,.15,4)
def yard_extractor_wheel(m):
    """2 级的大皮带轮，绕 z 轴转，原点在轴心。"""
    ring(m,(0,0,0),.20,.026,IRON,n=20,axis='z',seg=6); m.c(.045,.08,(0,0,0),BRASS,rot=(PI/2,0,0),n=8)
    for i in range(5): a=i*2*PI/5; m.t([(math.cos(a)*.04,math.sin(a)*.04,0),(math.cos(a)*.19,math.sin(a)*.19,0)],.016,YELLOW if i==0 else RED,n=5)
def yard_extractor_screw(m):
    """2 级的螺杆和压头，原点在螺杆顶，往下 0.72，绕竖轴拧着下去。"""
    m.c(.036,.86,(0,-.24,0),STEEL,n=8,bev=0); n=48; m.sheet(lambda u,v:(lambda a,q:(math.cos(a)*q,.16-u*.72,math.sin(a)*q))(u*9*2*PI,.034+v*.022),IRON,n,1,double=True)
    m.b((.42,.045,.045),(0,.19,0),IRON,bev=.008); [m.o(.045,(q*.21,.19,0),RED,n=1) for q in(-1,1)]; m.c(.13,.05,(0,-.60,0),BRASS,n=12); m.c(.25,.07,(0,-.665,0),STEEL,n=16,bev=.012)
    for i in range(8): a=i*PI/4; spike(m,(math.cos(a)*.19,-.69,math.sin(a)*.19),(math.cos(a)*.19,-.76,math.sin(a)*.19),.024)
def home_extractor_3(m):
    """3 级：卡车头改的整机。大灯当眼、水箱格栅当牙，液压口盖，两根活塞，大油表和高玻璃筒。"""
    m=Lean(m,.07,.72)
    # 底座和机身。
    m.b((.94,.12,1.46),(0,.09,0),IRON,bev=.02); hazard(m,(.02,.07,1.42),(.475,.095,0),16); [m.c(.07,.06,(x,.03,z),INK,n=10) for x in(-.38,.38) for z in(-.62,.62)]
    m.b((.74,.60,.80),(-.02,.45,MZ),OCHRE,bev=.05,seg=2); m.b((.76,.06,.82),(-.02,.72,MZ),IRON,bev=.01)
    # 车脸：两只大灯、竖格栅、保险杠上焊的尖刺。
    m.b((.04,.26,.46),(.355,.42,MZ),INK,bev=.01); [m.b((.03,.24-.05*(abs(i)%2),.028),(.385,.42,MZ+i*.054),STEEL,bev=.004) for i in range(-4,5)]
    for q in(-1,1): m.c(.090,.07,(.365,.61,MZ+q*.27),STEEL,rot=(0,0,PI/2),n=16); m.c(.070,.02,(.405,.61,MZ+q*.27),'glow:ffcf6a',rot=(0,0,PI/2),n=14,bev=0); m.b((.09,.03,.20),(.385,.695,MZ+q*.27),INK,rot=(q*.38,0,.15),bev=.006)
    m.b((.09,.10,.86),(.42,.235,MZ),STEEL,bev=.02,seg=2)
    for i in range(6): z=MZ-.36+i*.144; spike(m,(.45,.235,z),(.58,.25,z),.030)
    # 大口：八角漏斗，里头两排粗牙。
    hopper(m,.76,1.06,.40,.56,RED,STEEL,8,PI/8); m.c(.37,.02,(0,.79,MZ),TAR,n=16,bev=0)
    for i in range(8): a=PI/8+(i+.5)*PI/4; spike(m,(math.cos(a)*.44,.92,MZ+math.sin(a)*.44),(math.cos(a)*.28,.95,MZ+math.sin(a)*.28),.034,TOOTHY)
    # 盖子后头的铰链架和两根油缸的座。
    for q in(-1,1): m.b((.10,.42,.06),(-.42,.94,MZ+q*.30),IRON,bev=.012); m.t([(-.40,.30,MZ+q*.45),(-.40,.92,MZ+q*.45)],.034,STEEL,n=8)
    m.c(.03,.72,(-.42,1.13,MZ),STEEL,rot=(PI/2,0,0),n=8)
    # 右边：立式气缸、烟囱、油罐、大玻璃筒。
    m.b((.62,.34,.52),(-.08,.32,.44),TANK,bev=.04,seg=2); m.b((.64,.035,.54),(-.08,.40,.44),IRON,bev=.004)
    for x in(-.32,-.10): m.c(.085,.34,(x,.66,.34),GREY,n=12); [ring(m,(x,.54+i*.06,.34),.088,.010,IRON,n=12) for i in range(5)]
    for x,h in((-.36,2.02),(-.20,1.84)): m.t([(x,.48,.62),(x,h-.06,.62),(x-.05,h,.65)],[.045,.045,.056],COPPER if x<-.3 else RUSTY,n=9); [ring(m,(x,y,.62),.050,.011,BRASS,n=10) for y in(.80,1.30)]; m.c(.040,.01,(x-.052,h+.002,.651),TAR,n=9,bev=0)
    jug(m,.22,OZ,.52,.92,.135,8,BRASS); [m.b((.012,.010,.09 if i%2 else .06),(.378,.60+i*.105,OZ),BONE,bev=0) for i in range(8)]
    m.t([(.22,1.50,OZ),(.22,1.60,OZ),(.12,1.66,.38),(-.02,1.60,.22),(-.05,1.10,.16),(-.05,.70,.14)],[.045,.034,.032,.032,.032,.032],COPPER,n=8); m.c(.06,.05,(.22,1.52,OZ),BRASS,n=10)
    # 大油表，指针另算。
    m.t([(.16,1.02,.12),(.16,1.34,.12)],.030,IRON,n=7); m.t([(.10,.70,.12),(.16,1.02,.12)],.030,IRON,n=7); m.c(.165,.07,(.17,1.44,.10),BRASS,rot=(0,0,PI/2),n=20,bev=.008); m.c(.142,.012,(.207,1.44,.10),'plain:efe6cf',rot=(0,0,PI/2),n=20,bev=0)
    for i in range(9): a=-2.2+i*.55; m.b((.008,.034 if i%2==0 else .02,.010),(.214,1.44+math.cos(a)*.118,.10+math.sin(a)*-.118),'plain:b4261e' if i<2 else INK,rot=(-a,0,0),bev=0)
    # 管线、阀门、警灯和控制盒。
    m.t([(.36,.34,.16),(.42,.30,.22),(.42,.24,.36),(.30,.26,.44)],.024,COPPER,n=7); ring(m,(.36,.46,.62),.055,.011,RED,n=12,axis='x'); [m.t([(.36,.46-math.cos(a)*.05,.62-math.sin(a)*.05),(.36,.46+math.cos(a)*.05,.62+math.sin(a)*.05)],.007,RED,n=4) for a in(0,PI/2)]; m.t([(.22,.44,.62),(.36,.46,.62)],.018,BRASS,n=6)
    m.b((.06,.20,.16),(.255,.36,.60),YELLOW,bev=.012) if 0 else None; m.b((.05,.12,.22),(.255,.30,.42),INK,bev=.010); [m.c(.016,.02,(.284,.30,.36+i*.055),(GREEN_ON,'glow:ffb52e','plain:c8321f')[i],rot=(0,0,PI/2),n=8) for i in range(3)]
    m.c(.045,.03,(-.42,1.20,MZ+.30),IRON,n=10); m.o(.042,(-.42,1.24,MZ+.30),'glow:ff5a2a',n=1); skull(m,.232,.0+.0+.53 if 0 else .47,.24,.0+.55) if 0 else None
    for q in(-1,1): spike(m,(-.30,.74,MZ+q*.40),(-.36,1.0,MZ+q*.52),.030)
TOOTHY='metal:d4d8d8'
def yard_extractor_lid(m):
    """3 级的液压口盖，原点在铰链，盖着的时候往 +x 伸 0.90，正中刷着骷髅。"""
    m.c(.43,.05,(.43,.0,0),RED,n=12,bev=.012); m.c(.30,.09,(.43,.02,0),IRON,n=12,bev=.02); ring(m,(.43,.03,0),.40,.018,STEEL,n=16)
    m.b((.46,.05,.08),(.14,.03,.30),IRON,bev=.010); m.b((.46,.05,.08),(.14,.03,-.30),IRON,bev=.010); m.t([(.62,.06,-.14),(.70,.14,-.10),(.70,.14,.10),(.62,.06,.14)],.018,YELLOW,n=6)
    for i in range(10): a=i*2*PI/10; spike(m,(.43+math.cos(a)*.34,-.02,math.sin(a)*.34),(.43+math.cos(a)*.32,-.13,math.sin(a)*.32),.030,TOOTHY)
def yard_extractor_piston(m):
    """3 级的活塞头，原点在缸口，上下起落。"""
    m.c(.030,.30,(0,.05,0),STEEL,n=8,bev=0); m.c(.070,.06,(0,.20,0),BRASS,n=12); m.c(.030,.05,(0,.25,0),RED,n=6)
def yard_extractor_needle(m):
    """3 级大油表的指针，绕 x 轴转，原点在表心，指着 +y。"""
    m.t([(0,-.03,0),(0,.105,0)],[.010,.003],'plain:b4261e',n=4); m.c(.016,.016,(0,0,0),INK,rot=(0,0,PI/2),n=8,bev=0)
def yard_extractor_oil(m):
    """玻璃筒里的油柱，半径 1、高 1，底在原点；用的时候按筒的大小和存了几成拉伸。"""
    m.c(1,1,(0,.5,0),OIL,n=16,bev=0)
if __name__=='__main__': run(globals())
