"""停车以后摆在车外的机器，和伐木站里那张旧锯台：python3 tools/art/yard.py 输出文件夹 [名字…]
坐标和 homeware.py 一样，原点在地面正中，正面朝 +x。会动的部分单独一个模型，原点在转轴或起落的中心，位置写在 PartModels.MOVING。
"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from homeware import *
YELLOW='paint:e0a01c'; RED='paint:b0382a'; GREY='paint:7c8288'; BARK='wood:5c4330'; CUT='wood:d2a566'; TYRE='rubber:26262a'
def log(m,a,b,r,n=9,cut=CUT):
    """一截带皮的木头，两头露着年轮。"""
    a,b=V(a),V(b); d=(b-a).normalized(); s=V((-d.z,0,d.x)) if abs(d.y)<.9 else V((1,0,0)); s.normalize(); u=d.cross(s)
    m.t([tuple(a),tuple(a.lerp(b,.33)+s*.006),tuple(a.lerp(b,.66)-s*.005),tuple(b)],[r,r*.97,r*1.02,r*.95],BARK,n=n)
    for p,o in((a,-1),(b,1)):
        for k,mt in((.90,cut),(.60,HONEY),(.52,cut),(.22,HONEY)): q=p+d*o*(.002+.004*(1-k)); m.t([tuple(q-d*o*.004),tuple(q)],r*k,mt,n=n)
def blade(m,R=.30,teeth=22,mt=STEEL):
    """圆锯片，绕 x 轴转，原点在轴心。"""
    bm=bmesh.new(); pts=[]
    for i in range(teeth): a=i*2*PI/teeth; pts+=[(R*.90,a),(R,a+.02),(R*.93,a+.10)]
    for x,f in((-.006,-1),(.006,1)):
        c=bm.verts.new((x,0,0)); v=[bm.verts.new((x,-math.cos(a)*q,math.sin(a)*q)) for q,a in pts]
        for i in range(len(v)): t=(c,v[i],v[(i+1)%len(v)]); bm.faces.new(t if f<0 else t[::-1])
        if f<0: L=v
        else:
            for i in range(len(v)): j=(i+1)%len(v); bm.faces.new((L[i],v[i],v[j],L[j]))
    bm.normal_update(); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,mt,False)
    m.c(.085,.030,(0,0,0),IRON,rot=(0,0,PI/2),n=16); m.c(.034,.060,(0,0,0),BRASS,rot=(0,0,PI/2),n=6)
    for i in range(5): a=i*2*PI/5; m.c(.022,.0145,(0,math.cos(a)*.165,math.sin(a)*.165),INK,rot=(0,0,PI/2),n=10,bev=0)
    ring(m,(0,0,0),.235,.0072,RED,n=26,axis='x',seg=4)
def dust(m,at,r,h,n=9,seed=1):
    """一小堆木屑。"""
    q=random.Random(seed); m.c(r,h,(at[0],at[1]+h/2,at[2]),'cloth:d8b27a',r2=r*.25,n=12,bev=0)
    for i in range(n): a=q.uniform(0,2*PI); k=q.uniform(.7,1.35)*r; m.b((.04,.008,.02),(at[0]+math.cos(a)*k,at[1]+.006,at[2]+math.sin(a)*k),CUT,rot=(0,a*2,0),bev=0)
def hazard(m,size,at,n,axis='z'):
    """黄黑相间的一条边。"""
    for i in range(n):
        p=list(at); s=list(size); k='xyz'.index(axis); s[k]=size[k]/n; p[k]+=(i-(n-1)/2)*s[k]; m.b(s,p,YELLOW if i%2 else INK,bev=0)
def home_sawmill(m):
    """锯木架，1.6×0.9。汽车大梁焊的架子，一头是发动机，一头伸着抓木头的吊臂；锯片在台面的缝里，另算。"""
    for x in(-.34,.34): m.b((.07,.10,1.50),(x,.62,0),RED,bev=.012); m.b((.05,.05,1.40),(x,.20,0),IRON,bev=.008)
    for z in(-.66,0,.66):
        m.b((.70,.08,.07),(0,.62,z),RED,bev=.010)
        for x in(-.34,.34): m.b((.075,.60,.075),(x,.32,z),RED,bev=.012); m.b((.15,.025,.15),(x,.013,z),IRON,bev=.006)
    # 台面留一条缝给锯片。
    for x,w in((-.235,.40),(.235,.40)): m.b((w,.045,.98),(x,.695,.25),GREY,bev=.008); hazard(m,(.020,.047,.98),(x+(.20 if x>0 else -.20),.696,.25),10)
    m.b((.07,.045,.20),(0,.695,-.14),GREY,bev=.004); m.b((.07,.045,.12),(0,.695,.68),GREY,bev=.004)
    # 正锯着的一根木头，压在滑架上，锯开的口子朝着锯片。
    log(m,(-.17,.835,-.20),(-.17,.835,.66),.105); log(m,(.17,.775,.10),(.17,.775,.70),.055)
    for z in(.0,.50): m.b((.24,.035,.05),(-.17,.735,z),IRON,bev=.006); m.t([(-.29,.73,z),(-.30,.88,z),(-.24,.955,z),(-.16,.95,z)],.013,YELLOW,n=5)
    # 锯片罩子。
    m.t([(0,.70,-.20),(0,.98,-.20),(0,1.10,-.08),(0,1.13,.10)],[.018]*4,YELLOW,n=6); m.b((.060,.060,.42),(0,1.13,.12),YELLOW,bev=.02,seg=2); m.b((.064,.012,.30),(0,1.155,.12),INK,bev=0)
    # 发动机：缸体、散热片、风扇轮、烟囱、油箱和皮带。
    m.b((.42,.30,.34),(.02,.84,-.50),GREY,bev=.03,seg=2); [m.b((.44,.016,.30),(.02,.76+i*.045,-.50),IRON,bev=0) for i in range(5)]; m.b((.24,.13,.24),(.02,1.04,-.50),IRON,bev=.03,seg=2); m.c(.045,.06,(.02,1.13,-.50),BRASS,n=10)
    m.t([(-.16,.92,-.62),(-.26,.94,-.68),(-.28,1.05,-.68),(-.28,1.38,-.68),(-.33,1.45,-.68)],[.030,.030,.034,.034,.038],'metal:8a4a2c',n=8); ring(m,(-.28,1.22,-.68),.040,.010,BRASS,n=10)
    m.b((.17,.15,.25),(.30,1.06,-.52),MUSTARD,bev=.04,seg=2); m.c(.028,.04,(.30,1.15,-.44),INK,n=8); m.b((.004,.07,.14),(.387,1.06,-.52),INK,bev=0)
    m.c(.13,.045,(.255,.80,-.34),IRON,rot=(0,0,PI/2),n=16); m.c(.05,.055,(.257,.80,-.34),BRASS,rot=(0,0,PI/2),n=10); m.c(.07,.045,(.255,.62,.14),IRON,rot=(0,0,PI/2),n=14)
    m.t([(.255,.93,-.36),(.255,.70,.16)],.012,INK,n=4); m.t([(.255,.68,-.40),(.255,.55,.12)],.012,INK,n=4); m.c(.022,.36,(.08,.62,.14),STEEL,rot=(0,0,PI/2),n=8,bev=0)
    # 控制盒和警示灯。
    m.b((.05,.18,.20),(.385,.56,.44),YELLOW,bev=.015); m.c(.020,.02,(.414,.60,.40),GREEN_ON,rot=(0,0,PI/2),n=10); m.c(.026,.03,(.418,.53,.48),'plain:c8321f',rot=(0,0,PI/2),n=10); m.b((.006,.03,.07),(.411,.61,.47),INK,bev=0)
    m.t([(-.32,.70,.68),(-.32,1.50,.70)],[.040,.034],RED,n=8); m.t([(-.32,1.48,.70),(-.14,1.62,.60),(.12,1.58,.40)],[.034,.030,.024],RED,n=7); m.t([(-.32,1.02,.70),(-.20,1.50,.62)],.016,STEEL,n=6); m.t([(.12,1.57,.40),(.12,1.36,.40)],.007,INK,n=4)
    for a in(0,2.1,4.2): m.t([(.12,1.36,.40),(.12+math.cos(a)*.09,1.30,.40+math.sin(a)*.09),(.12+math.cos(a)*.08,1.20,.40+math.sin(a)*.08),(.12+math.cos(a)*.03,1.15,.40+math.sin(a)*.03)],[.016,.015,.012,.004],YELLOW,n=5)
    m.c(.035,.025,(-.32,1.515,.70),IRON,n=10); m.o(.034,(-.32,1.55,.70),'glow:ff7a2a',n=1)
    # 底下码着锯好的板子，旁边一堆木屑。
    r=random.Random(3)
    for i in range(6): m.b((.13,.034,.78),(-.18+(i%3)*.16,.250+(i//3)*.038,.10+r.uniform(-.05,.05)),(CUT,HONEY,PALE)[i%3],rot=(0,r.uniform(-.04,.04),0),bev=.003)
    dust(m,(.02,0,.30),.19,.13); m.t([(-.02,.66,.52),(.0,.40,.56),(.04,.16,.40)],[.045,.050,.056],IRON,n=8)
def yard_mill_blade(m): blade(m)
def home_drill(m):
    """钻机，1×1，高 1.8。三脚井架，钻头和马达另算，在正中上下动。"""
    for i in range(3):
        a=PI+i*2*PI/3; f=(math.cos(a)*.43,.02,math.sin(a)*.43); t=(math.cos(a)*.085,1.66,math.sin(a)*.085); m.t([f,t],[.036,.028],YELLOW,n=6); m.c(.075,.035,(f[0],.018,f[2]),IRON,n=10)
        b=a+2*PI/3
        for h in(.40,.85,1.28): k=1-h/1.66*.80; m.t([(math.cos(a)*.43*k,h,math.sin(a)*.43*k),(math.cos(b)*.43*k,h,math.sin(b)*.43*k)],.013,INK if h==.85 else YELLOW,n=5)
        for h in(.55,.70): k=1-h/1.66*.80; m.c(.040,.05,(math.cos(a)*.43*k,h,math.sin(a)*.43*k),INK,n=6,bev=0)
    m.c(.125,.05,(0,1.67,0),RED,n=12); m.c(.050,.10,(0,1.69,.0),IRON,rot=(PI/2,0,0),n=14); m.o(.034,(0,1.752,0),'glow:ff7a2a',n=2)
    # 钻下去的那圈土和崩开的碎石。
    m.c(.20,.05,(0,.025,0),'plain:5b4a3a',r2=.15,n=14,bev=0); m.c(.115,.056,(0,.028,0),'plain:2a211b',n=14,bev=0); r=random.Random(7)
    for i in range(12): a=r.uniform(0,2*PI); q=r.uniform(.17,.27); m.o(r.uniform(.020,.042),(math.cos(a)*q,.03,math.sin(a)*q),('plain:8a857c','plain:6f6a62','plain:a06a48')[i%3],sc=(1,.7,1.1),n=1)
    # 前面的矿斗，里头有石头、铁、铜和硫磺。
    bx,bz=.33,.20; m.b((.26,.02,.34),(bx,.06,bz),IRON); [m.b((.02,.24,.34),(bx+q*.13,.17,bz),RED,bev=.006) for q in(-1,1)]; [m.b((.26,.24,.02),(bx,.17,bz+q*.17),RED,bev=.006) for q in(-1,1)]
    for i in range(13): m.o(r.uniform(.040,.062),(bx+r.uniform(-.075,.075),.25+r.uniform(-.02,.06),bz+r.uniform(-.11,.11)),('plain:8f8a82','plain:a5573a','plain:c9772f','plain:d8c23a','plain:77726b')[i%5],sc=(1,.85,1.05),n=1)
    hazard(m,(.022,.05,.34),(bx+.132,.26,bz),7)
    # 后面的发动机、油桶和绞盘。
    m.b((.26,.26,.34),(-.18,.24,-.26),GREY,bev=.03,seg=2); [m.b((.28,.014,.30),(-.18,.18+i*.05,-.26),IRON,bev=0) for i in range(4)]; m.b((.18,.09,.20),(-.18,.41,-.26),IRON,bev=.02); m.t([(-.22,.44,-.32),(-.27,.62,-.36),(-.27,.92,-.36),(-.31,.98,-.38)],[.022,.024,.024,.028],'metal:8a4a2c',n=7)
    m.b((.15,.28,.20),(.20,.19,-.30),RED,bev=.03,seg=2); m.t([(.20,.33,-.37),(.20,.37,-.36),(.20,.37,-.25),(.20,.33,-.24)],.012,RED,n=5); m.c(.022,.04,(.25,.345,-.36),INK,n=8); [m.b((.006,.012,.20),(.278,.19,-.30),INK,rot=(q,0,0),bev=0) for q in(.75,-.75)]
    m.t([(.16,.30,-.28),(.02,.36,-.34),(-.08,.34,-.28)],.012,INK,n=5); m.c(.060,.16,(-.02,.56,-.24),IRON,rot=(PI/2,0,0),n=12); ring(m,(-.02,.56,-.24),.052,.016,INK,n=12,axis='z'); m.t([(-.02,.62,-.24),(-.03,1.10,-.12),(0,1.74,-.02)],.007,INK,n=4)
    m.b((.05,.17,.15),(.245,.78,.0),IRON,bev=.012); dial(m,.274,.815,.0,.036); m.c(.016,.02,(.274,.735,-.03),GREEN_ON,rot=(0,0,PI/2),n=8); m.c(.016,.02,(.274,.735,.03),'plain:c8321f',rot=(0,0,PI/2),n=8)
def yard_drill_bit(m):
    """钻机的马达和螺旋钻杆，原点在马达正中，往下伸 0.92。"""
    m.b((.17,.17,.17),(0,0,0),RED,bev=.03,seg=2); [m.b((.18,.014,.15),(0,-.05+i*.034,0),INK,bev=0) for i in range(4)]; m.c(.055,.07,(0,.11,0),IRON,n=10); ring(m,(0,.17,0),.030,.010,STEEL,n=10,axis='z')
    m.c(.050,.05,(0,-.105,0),BRASS,n=10); m.c(.022,.72,(0,-.49,0),STEEL,n=8,bev=0)
    turns=4.0; n=44; m.sheet(lambda u,v:(lambda a,q:(math.cos(a)*q,-.24-u*.60,math.sin(a)*q))(u*turns*2*PI,.020+v*(.075+.012*math.sin(u*PI))),STEEL,n,1,double=True); m.c(.004,.12,(0,-.89,0),BRASS,r2=.050,n=8,bev=0)
def yard_saw_table(m):
    """伐木站里那张旧锯台，1.6×0.9，台面高 0.8，长边沿 z，中间留着锯片的缝。"""
    slats(m,'x',.36,(-.27,.775,0),(0,.05,1.60),3,(OAK,DARK,HONEY)); slats(m,'x',.36,(.27,.775,0),(0,.05,1.60),3,(HONEY,OAK,DARK)); m.b((.16,.05,.44),(0,.775,-.58),OAK); m.b((.16,.05,.44),(0,.775,.58),DARK)
    for z in(-.62,.62): m.b((.84,.09,.07),(0,.70,z),DARK,bev=.008); m.b((.70,.06,.05),(0,.22,z),OAK,bev=.006); [m.b((.09,.74,.09),(x,.37,z),DARK,rot=(0,0,.05 if x<0 else -.05),bev=.010) for x in(-.36,.36)]
    m.b((.05,.07,1.24),(-.33,.30,0),OAK,bev=.006); m.t([(-.33,.30,-.55),(-.33,.68,.45)],.022,OAK,n=5)
    for x in(-.075,.075): m.b((.022,.012,.76),(x,.805,0),'metal:8a4a2c',bev=0)
    m.b((.035,.07,1.10),(.24,.835,.0),PALE,bev=.004); [m.c(.012,.012,(.24,.875,z),STEEL,n=6,bev=0) for z in(-.4,0,.4)]
    m.b((.20,.22,.26),(-.16,.52,-.30),'metal:8a4a2c',bev=.03,seg=2); [m.b((.22,.012,.22),(-.16,.45+i*.045,-.30),IRON,bev=0) for i in range(4)]; m.c(.08,.04,(-.02,.52,-.30),IRON,rot=(0,0,PI/2),n=12); m.t([(-.02,.60,-.30),(-.02,.76,.0)],.010,INK,n=4); m.t([(-.02,.44,-.30),(-.02,.66,.03)],.010,INK,n=4); m.c(.020,.30,(0,.70,0),STEEL,rot=(0,0,PI/2),n=8,bev=0)
    dust(m,(.05,0,.10),.24,.14,12,2); dust(m,(-.30,.80,.45),.09,.03,5,4); log(m,(.33,.855,-.62),(.33,.855,-.15),.052)
    m.b((.03,.006,.10),(-.30,.803,-.40),STEEL,rot=(0,.4,0),bev=0); m.b((.035,.03,.13),(-.33,.815,-.51),RED,rot=(0,.4,0),bev=.006)
def yard_saw_blade(m): blade(m,mt='metal:a06a4a')
def yard_haul_log(m):
    """大山扛在肩上的一根木头，长 1.5，沿 z，原点在正中。"""
    log(m,(0,0,-.75),(0,.01,.75),.095,n=10); m.t([(.0,.08,-.42),(.05,.17,-.46)],[.026,.018],BARK,n=6); m.t([(-.05,.05,.30),(-.13,.10,.34)],[.024,.016],BARK,n=6)
    for q,a in((.05,.17),(-.13,.10)): m.c(.017,.006,(q,a,-.46 if q>0 else .34),CUT,n=8,bev=0)
def yard_spatula(m):
    """小满翻锅用的铲子，握在原点，往 +z 伸。"""
    m.t([(0,0,-.06),(0,0,.07)],.013,DARK,n=7); m.t([(0,0,.06),(0,.01,.24)],.006,STEEL,n=5); m.b((.075,.005,.10),(0,.012,.285),STEEL,rot=(.10,0,0),bev=.002)
def job_lamp(m,on):
    """据点门口的黄灯，有活才亮：轮胎里灌了水泥插一根水管，弯头上吊一盏带铁网的罩灯，杆上系着黄布条。灯朝 +z。"""
    r=random.Random(3); T='rubber:26262a'; P='metal:6f6a5e'; Y='paint:d9a23a'
    m.t([(math.cos(i*2*PI/18)*.25,.105,math.sin(i*2*PI/18)*.25) for i in range(19)],.105,T,n=8); m.c(.20,.13,(0,.075,0),'stone:8b857a',n=16)
    [m.b((.05,.05,.03),(math.cos(a)*.345,.105,math.sin(a)*.345),T,rot=(0,-a,0),bev=0) for a in [i*2*PI/16 for i in range(16)]]
    m.t([(0,.10,0),(.012,1.2,0),(0,2.42,0),(0,2.56,.05),(0,2.62,.17),(0,2.62,.42)],.030,P,n=8); [m.c(.040,.05,(q,y,0),RUST,n=8,bev=.006) for q,y in((.010,.92),(.004,1.92))]
    m.t([(0,2.18,.0),(0,2.40,.16),(0,2.60,.30)],.012,IRON,n=5)
    # 罩灯：铁皮罩、灯座、玻璃灯泡和外面的铁网。
    m.t([(0,2.61,.42),(0,2.55,.42)],.012,IRON,n=5); m.c(.055,.09,(0,2.51,.42),IRON,r2=.040,n=10); m.c(.215,.10,(0,2.42,.42),Y,r2=.065,n=16,bev=.004); m.c(.205,.006,(0,2.372,.42),'paint:efe2bd',n=16,bev=0)
    m.o(.098,(0,2.315,.42),'glow:ffb52e' if on else 'plain:8a6a2c',sc=(1,1.12,1)); 
    [m.t([(math.cos(a)*q,y,.42+math.sin(a)*q) for q,y in((.112,2.37),(.124,2.31),(.098,2.235),(.0,2.195))],.0055,IRON,n=4) for a in [i*PI/3 for i in range(6)]]; m.t([(math.cos(i*PI/7)*.122,2.31,.42+math.sin(i*PI/7)*.122) for i in range(15)],.0055,IRON,n=4)
    # 电线顺着杆子绕下来，接到脚边一只旧电瓶上。
    m.t([(.0,2.50,.40),(.03,2.56,.20),(.036,2.40,.02),(-.030,2.0,.03),(.040,1.6,.02),(-.022,1.2,.034),(.045,.8,.018),(.02,.35,.06),(.18,.24,.22),(.33,.27,.24)],.008,INK,n=4)
    m.b((.24,.20,.16),(.44,.10,.24),COAL,bev=.010); m.b((.25,.025,.17),(.44,.205,.24),'paint:7a2f26',bev=.004); [m.c(.014,.04,(.44+q*.07,.235,.24),BRASS,n=8) for q in(-1,1)]; m.b((.13,.07,.004),(.44,.105,.322),Y,bev=0)
    # 黄布条打了结，被风吹向一边。
    m.t([(math.cos(i*PI/4)*.040+.005,1.62+.010*(i%2),math.sin(i*PI/4)*.040) for i in range(9)],.014,'cloth:e2ad2f',n=5)
    for q,l in((0,.42),(1,.30)): m.sheet(lambda u,v:(.03+u*l,1.62-q*.03-u*u*.22-(v-.5)*.075*(1-u*.35),.035+.045*math.sin(u*6+q*2)),'cloth:e2ad2f',nx=8,nz=2,double=True)
def kerchief(m,a,b):
    """招手用的黄头巾，攥在原点往下垂；分成 a 到 b 两截，接缝在 -0.20。"""
    w=lambda t:.035+.30*min(1,t*1.5)**.8*(1-.25*t); y=lambda t:.03-t*.47; fold=lambda u,t:.030*math.sin(u*7+.6)*min(1,t*2.2)
    off=.20 if a>0 else 0
    m.sheet(lambda u,v:(lambda t:((u-.5)*w(t),y(t)+off-.05*abs(u-.5)*t,fold(u,t)))(a+(b-a)*v),'cloth:e8b22c',nx=8,nz=5,double=True)
    for i in range(3): t=(.62,.80,.93)[i]; a<=t<=b and [m.sheet(lambda u,v:(q*w(t)+(u-.5)*.022,y(t)+off-.05*abs(q)*t+(v-.5)*.022,fold(q+.5,t)+s*.004),'cloth:f6ecd0',nx=1,nz=1,double=True) for q in(-.33,-.11,.11,.33) for s in(-1,1)]
    if a==0: m.o(.030,(0,.0,0),'cloth:e8b22c',sc=(1,1.1,1),n=1)
def yard_kerchief(m): kerchief(m,0,.49)
def yard_kerchief_b(m): kerchief(m,.488,1)
def yard_job_lamp(m): job_lamp(m,False)
def yard_job_lamp_on(m): job_lamp(m,True)
if __name__=='__main__': run(globals())
