"""毒雾沼泽的摆设：车用过滤器，寨子里的毒气桶、巢穴里的菌囊（各有完好和打破两种），菌母从地下钻出来的菌须，车顶的净化塔。python3 tools/art/swamp.py 输出文件夹 [名字…]
坐标和 homeware.py 一样，原点在地面正中，正面朝 +x。
"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from yard import *
SHIP='paint:3f6f86'; SHIPD='paint:2b4c5e'; BILE='paint:a9b52c'; BILED='paint:5d6a22'; GOO='glow:b4ff3c'; BONE='plain:ece4c8'; VIOLET='paint:5a3f6e'
def hose(m,pts,r,mt=INK,n=8,k=9):
    """波纹软管，一粗一细地排过去。"""
    P=[V(p) for p in pts]; L=[(P[i+1]-P[i]).length for i in range(len(P)-1)]; S=sum(L); out=[]; rad=[]
    for j in range(k*2+1):
        d=S*j/(k*2); i=0
        while i<len(L)-1 and d>L[i]: d-=L[i]; i+=1
        out.append(tuple(P[i].lerp(P[i+1],min(1,d/L[i])))); rad.append(r*(1.0 if j%2 else .78))
    m.t(out,rad,mt,n=n)
def home_filter(m):
    """车用过滤器，0.46×0.46，高 1.3。货轮上拆的滤网装进一截船舱管子，圆窗里看得见干净的光。"""
    for a in(-1,1):
        for b in(-1,1): m.t([(a*.16,.16,b*.16),(a*.195,.0,b*.195)],[.022,.018],IRON,n=6)
    m.c(.200,.05,(0,.15,0),SHIPD,n=16); m.c(.185,.66,(0,.49,0),SHIP,n=16,bev=.012); m.c(.200,.05,(0,.83,0),SHIPD,n=16); m.c(.150,.10,(0,.90,0),SHIP,r2=.085,n=16,bev=0); ring(m,(0,.30,0),.188,.008,'paint:e4e2d8',n=18)
    for i in range(10): a=i*2*PI/10; m.c(.012,.022,(math.cos(a)*.180,.862,math.sin(a)*.180),BRASS,n=6,bev=0)
    # 正面的圆窗：铜圈、滤网、里头透出来的绿光。
    m.c(.125,.06,(.165,.55,0),BRASS,rot=(0,0,PI/2),n=16,bev=.010); m.c(.098,.064,(.168,.55,0),'glow:7be0b0',rot=(0,0,PI/2),n=16,bev=0)
    for q in(-.06,-.02,.02,.06): h=math.sqrt(.098**2-q*q); m.b((.006,h*2,.008),(.203,.55,q),IRON,bev=0); m.b((.006,.008,h*2),(.204,.55+q,0),IRON,bev=0)
    bolts(m,.198,[(.55+math.cos(a)*.112,math.sin(a)*.112) for a in(i*PI/3+.5 for i in range(6))],.010,STEEL)
    dial(m,.190,.755,-.045,.028); m.c(.014,.02,(.190,.755,.045),GREEN_ON,rot=(0,0,PI/2),n=8); hazard(m,(.012,.05,.20),(.186,.225,0),6)
    # 两边各一只旋上去的滤芯，和防毒面罩上的罐子一个样。
    for q in(-1,1):
        m.c(.062,.055,(-.01,.60,q*.195),STEEL,rot=(PI/2,0,0),n=12); m.c(.058,.026,(-.01,.60,q*.215),MUSTARD.replace('cloth','paint'),rot=(PI/2,0,0),n=12,bev=.004); [m.b((.085,.008,.006),(-.01,.60+i*.022,q*.230),INK,bev=0) for i in(-1,0,1)]
    # 顶上的风机和通到车顶的软管。
    m.c(.095,.09,(0,.975,0),IRON,n=14); [m.b((.004,.07,.03),(math.cos(a)*.097,.975,math.sin(a)*.097),STEEL,rot=(0,-a,0),bev=0) for a in(i*PI/5 for i in range(10))]
    hose(m,[(0,1.01,0),(0,1.10,0),(-.03,1.17,.0),(-.09,1.22,0),(-.13,1.29,0)],.062,k=8); m.c(.080,.03,(-.13,1.30,0),STEEL,n=12)
    m.t([(-.12,.88,.10),(-.17,.96,.15),(-.18,.60,.14),(-.17,.22,.12)],.011,BRASS,n=6); m.c(.034,.012,(-.175,.70,.175),RED,rot=(PI/2,0,0),n=8)
def home_glow_lamp(m):
    """荧光灯，0.30×0.30，高 0.6。玻璃罐里养着一丛荧光菌，铁箍上拴着提手，不用电。"""
    GLOW='glow:4ce8bc'; CAP='plain:2f9c86'; GLASS='plain:bfe0d6'
    m.c(.135,.05,(0,.035,0),DARK,n=16,bev=.008); m.c(.120,.05,(0,.080,0),'plain:3a2f22',n=16,bev=0); [ring(m,(0,y,0),.128,.008,BRASS,n=18) for y in(.075,.455)]
    [m.t([(math.cos(a)*.126,.075,math.sin(a)*.126),(math.cos(a)*.132,.27,math.sin(a)*.132),(math.cos(a)*.126,.455,math.sin(a)*.126)],.005,GLASS,n=4) for a in(i*PI/3 for i in range(6))]
    for x,z,h,r in((.0,.0,.30,.078),(.052,.040,.17,.045),(-.050,.046,.21,.050),(.020,-.066,.14,.038),(-.056,-.040,.12,.032)):
        m.t([(x*.7,.09,z*.7),(x*1.1,.09+h*.5,z),(x,.09+h,z)],[r*.24,r*.18,r*.20],WARM,n=6); m.c(r,r*.72,(x,.09+h+r*.20,z),GLOW,r2=r*.18,n=12,bev=0); m.c(r*.96,.010,(x,.09+h-r*.16,z),CAP,n=12,bev=0); [m.o(r*.11,(x+math.cos(b)*r*.56,.09+h+r*.26,z+math.sin(b)*r*.56),WARM,n=1) for b in(.4,2.3,4.4)]
    m.c(.132,.05,(0,.485,0),IRON,n=16,bev=.010); m.c(.060,.035,(0,.525,0),IRON,n=12); [m.c(.010,.016,(math.cos(a)*.095,.514,math.sin(a)*.095),BRASS,n=6,bev=0) for a in(i*PI/2 for i in range(4))]
    m.t([(0,.49,-.120),(0,.56,-.085),(0,.595,0),(0,.56,.085),(0,.49,.120)],.007,STEEL,n=5)
def skull(m,x,y,z,r):
    """正面钉的一只骷髅头。"""
    m.o(r,(x,y,z),BONE,sc=(.42,.95,1.0)); m.b((r*.5,r*.60,r*1.0),(x+r*.10,y-r*.92,z),BONE,bev=r*.14)
    for q in(-1,1): m.o(r*.30,(x+r*.34,y-r*.12,z+q*r*.40),INK,sc=(.45,1.05,1),n=1)
    m.o(r*.13,(x+r*.42,y-r*.52,z),INK,sc=(.4,1.3,1),n=1); [m.b((r*.06,r*.42,r*.055),(x+r*.36,y-r*1.02,z+i*r*.24),INK,bev=0) for i in(-1.5,-.5,.5,1.5)]
def body(m,top=.86):
    m.c(.285,top-.04,(0,top/2,0),BILE,n=16,bev=.012); [m.c(.300,.045,(0,y,0),BILED,n=16,bev=.010) for y in(.03,.30,.585,.85) if y<=top]
def yard_gas_drum(m):
    """毒气桶，占地 0.75，高 1.3。胆汁黄绿的桶，两边绑着细长的气瓶，桶身鼓包裂口，往外渗发光的毒水。"""
    body(m); m.c(.262,.012,(0,.862,0),VIOLET,n=16,bev=0)
    skull(m,.285,.50,0,.120)
    for a,b in((.5,-.8),(-.5,-.8)): m.t([(.292,.50+a*.30,b*.24),(.300,.50,0),(.292,.50-a*.30,-b*.24)],.016,BONE,n=5)
    # 两只气瓶，一高一矮，用铁链似的箍子绑住。
    for x,z,h,mt in((-.05,-.335,1.12,VIOLET),(-.10,.325,.92,'paint:7a8288')):
        m.c(.075,h-.16,(x,(h-.16)/2+.01,z),mt,n=12,bev=.01); m.o(.075,(x,h-.15,z),mt,sc=(1,.9,1)); m.c(.022,.07,(x,h-.055,z),BRASS,n=8); ring(m,(x,h-.005,z),.038,.008,RED if z<0 else BRASS,n=9); [ring(m,(x,y,z),.078,.007,BONE if y>.5 else INK,n=12) for y in(.25,.62)]
        hose(m,[(x,h-.05,z),(x+.03,h+.05,z*.75),(x*.5,h+.03,z*.40),(0,.95,z*.18)],.020,INK,n=6,k=7)
    [m.t([(.0,y,-.40),(.10,y,-.30),(.29,y,-.09),(.29,y,.09),(.08,y,.30),(-.02,y,.41)],.010,IRON,n=5) for y in(.70,.17)]
    # 顶上的阀门，冒着毒气泡。
    m.c(.055,.10,(0,.91,0),IRON,n=10); ring(m,(0,.985,0),.080,.012,RED,n=14); [m.b((.15,.012,.014),(0,.985,0),RED,rot=(0,a,0),bev=0) for a in(0,PI/2)]; m.c(.016,.07,(0,.965,0),STEEL,n=6)
    # 裂口和流下来的毒水。
    for z,y0,y1,w in((.175,.80,.40,.018),(-.165,.72,.52,.013),(.215,.62,.10,.022),(-.215,.78,.05,.020)): x=math.sqrt(max(.0,.291**2-z*z)); m.t([(x,y0,z),(x+.012,(y0+y1)/2,z+.008),(x+.008,y1,z)],[w*.5,w*.8,w*1.2],GOO,n=5); m.o(w*1.5,(x+.008,y1,z),GOO,n=1)
    puddle(m,.10,.34,1)
    r=random.Random(5)
    for i in range(7): a=r.uniform(0,2*PI); m.o(r.uniform(.022,.045),(math.cos(a)*.17,.885,math.sin(a)*.17),GOO,sc=(1,.7,1),n=1)
def puddle(m,x,r,seed):
    q=random.Random(seed); m.c(r,.012,(x,.008,0),GOO,n=16,bev=0)
    for i in range(6): a=q.uniform(-1.6,1.6); d=r*q.uniform(1.0,1.25); m.c(r*q.uniform(.16,.30),.010,(x+math.cos(a)*d*.9,.006,math.sin(a)*d),GOO,n=9,bev=0)
def yard_gas_drum_b(m):
    """打破以后：上半截炸开翻出去，气瓶倒在地上，毒水淌了一地。"""
    m.c(.285,.36,(0,.18,0),BILE,n=16,bev=0); [m.c(.300,.045,(0,y,0),BILED,n=16,bev=.010) for y in(.03,.30)]; m.c(.262,.02,(0,.355,0),GOO,n=16,bev=0)
    for i in range(9): # 炸开的铁皮，一片片往外卷
        a=i*2*PI/9+.2; h=(.20,.34,.12,.27,.38,.16,.30,.10,.24)[i]; w=.095; c,s=math.cos(a),math.sin(a)
        m.sheet(lambda u,v,c=c,s=s,h=h:(lambda R,t:(c*R-s*t,.355+h*v-.10*h*v**3*3,s*R+c*t))(.284+.20*h/.38*v**1.7,(u-.5)*2*w*(1-.82*v)),BILE if i%3 else VIOLET,3,3,double=True)
    for x,z,a,h in((-.05,-.46,.25,.95),(.08,.44,-.5,.74)): d=V((math.cos(a),0,math.sin(a))); c=V((x,.078,z)); m.t([tuple(c-d*h*.45),tuple(c-d*h*.42),tuple(c+d*h*.30),tuple(c+d*h*.40),tuple(c+d*h*.44)],[.040,.075,.075,.045,.018],VIOLET if z<0 else 'paint:7a8288',n=10)
    m.c(.262,.018,(.42,.06,.18),BILED,rot=(.12,0,.22),n=16); skull(m,.50,.12,-.16,.085); puddle(m,.12,.56,3)
    r=random.Random(9)
    for i in range(9): a=r.uniform(0,2*PI); m.o(r.uniform(.03,.065),(math.cos(a)*r.uniform(.05,.2),.37,math.sin(a)*.16),GOO,sc=(1,.8,1),n=1)
FLESH='plain:9aa05a'; FLESHD='plain:6d5a5e'; VEIN='plain:5a3658'; ROOTS='plain:7a6248'; WHIPS='plain:744858'; EGGS='glow:dcff5a'
def bag(m,R,H,mt,seed=0,cut=1.,nx=22,ny=12,dent=0.):
    """一只皮口袋：底下大上头小，表面坑坑洼洼。cut 是只留下面几成。返回表面上一点的算法。"""
    f=lambda a,v:(lambda q,k:(math.cos(a)*q*k,H*(v+.02*math.sin(4*a+seed)*v),math.sin(a)*q*k))(R*(math.sin(math.pi*min(1,.10+.90*v))**.62*(1-.18*v)),1+.055*math.sin(5*a+v*7+seed)+.035*math.sin(9*a-v*11)-dent*v*(.5+.5*math.sin(3*a)))
    m.sheet(lambda u,v:f(u*2*PI,v*cut),mt,nx,ny,double=cut<1); return f
def feet(m,n,r0,r1,seed,mt=ROOTS,h=.30,w=.075):
    """底下扒着地的根。"""
    q=random.Random(seed)
    for i in range(n): a=(i+q.uniform(-.25,.25))*2*PI/n; b=a+q.uniform(-.35,.35); L=r1*q.uniform(.85,1.12); m.t([(math.cos(a)*r0,h,math.sin(a)*r0),(math.cos(a)*(r0+.12),h*.55,math.sin(a)*(r0+.12)),(math.cos(b)*L*.82,.07,math.sin(b)*L*.82),(math.cos(b)*L,.0,math.sin(b)*L)],[w,w*.9,w*.62,w*.16],mt,n=7)
def cap(m,at,r,h,mt=VIOLET):
    x,y,z=at; m.t([(x,y,z),(x,y+h,z)],[r*.34,r*.22],'plain:cfc6a4',n=6); m.o(r,(x,y+h,z),mt,sc=(1,.55,1),n=2)
def yard_spore_sac(m):
    """菌囊，占地半径 0.8，高 1.75。一只胀得透亮的皮口袋，爬满紫筋，顶上几个冒雾的气孔。"""
    f=bag(m,.74,1.52,FLESH,1)
    m.sheet(lambda u,v:(lambda p:(p[0]*1.03,p[1],p[2]*1.03))(f(u*2*PI,v*(.30+.10*math.sin(u*2*PI*6)))),FLESHD,30,5); feet(m,9,.52,1.02,2)
    for i in range(7): # 紫筋从底下往上爬，越往上越细
        a=i*2*PI/7+.3; m.t([(lambda p:(p[0]*1.035,p[1],p[2]*1.035))(f(a+.22*math.sin(v*9+i),v)) for v in(.06,.20,.34,.48,.62,.76)],[.034,.030,.025,.020,.014,.005],VEIN,n=5)
    q=random.Random(4)
    for i in range(15): a=i*2.4; v=.20+.55*((i*.37)%1); p=f(a,v); r=q.uniform(.065,.145)*(1.1-.4*v); m.o(r,p,EGGS,sc=(1,1.05,1),n=2); m.c(r*.98,.022,p,FLESHD,rot=(math.sin(a)*PI/2,0,-math.cos(a)*PI/2),n=12,bev=0) if i%3==0 else None
    for x,z,h,r,l in((0,0,.30,.17,.0),(.27,.10,.20,.115,.35),(-.20,.20,.22,.12,-.3),(-.10,-.27,.18,.11,-.1)): # 气孔，喇叭口
        y=1.42-.35*(x*x+z*z); d=(x*.45,z*.45); m.t([(x,y-.10,z),(x+d[0]*.3,y+h*.5,z+d[1]*.3),(x+d[0],y+h,z+d[1])],[r*.95,r*.62,r*.92],FLESHD,n=10); m.o(r*.78,(x+d[0],y+h-.005,z+d[1]),EGGS,sc=(1,.30,1),n=2)
    for a,r,k in((.3,.80,.10),(.75,.86,.07),(2.3,.82,.09),(3.9,.84,.11),(4.3,.92,.07),(5.4,.83,.08)): cap(m,(math.cos(a)*r,.02,math.sin(a)*r),k,k*2.0,VIOLET if k>.075 else EGGS)
def yard_spore_sac_b(m):
    """打破以后：皮瘪下去摊在地上，边上撕成一条条，里头的浆流了一地。"""
    bag(m,.80,.95,FLESHD,1,cut=.34,dent=.2); feet(m,9,.52,1.02,2,h=.20); m.c(.56,.03,(0,.17,0),GOO,n=16,bev=0)
    for i in range(10): # 撕开的皮往外翻，耷拉到地上
        a=i*2*PI/10+.15; c,s=math.cos(a),math.sin(a); L=(.34,.22,.40,.28,.18,.38,.25,.33,.20,.36)[i]; w=.17
        m.sheet(lambda u,v,c=c,s=s,L=L:(lambda R,t:(c*R-s*t,.31+.16*math.sin(v*2.6)-.34*v*v*(L/.4),s*R+c*t))(.66+L*v,(u-.5)*2*w*(1-.80*v)),FLESH if i%2 else FLESHD,3,5,double=True)
    for i in range(5): a=i*2*PI/5+.5; m.t([(math.cos(a)*.40,.16,math.sin(a)*.40),(math.cos(a)*.52,.42,math.sin(a)*.52),(math.cos(a+.15)*.44,.62+.12*(i%2),math.sin(a+.15)*.44)],[.045,.032,.006],'plain:d8caa0',n=6)
    puddle(m,.55,.52,3); puddle(m,-.62,.36,7)
    for a,r,k in((.3,.92,.10),(2.3,.90,.09),(3.9,.94,.11)): cap(m,(math.cos(a)*r,.02,math.sin(a)*r),k,k*2.0)
    q=random.Random(9); [m.o(q.uniform(.03,.07),(math.cos(i*2.4)*q.uniform(.1,.45),.19,math.sin(i*2.4)*q.uniform(.1,.45)),EGGS,sc=(1,.8,1),n=1) for i in range(9)]
def yard_mire_root(m):
    """菌母从人脚底下钻出来的菌须，高 2.2，和它右手那根一个样：紫皮、倒刺、脓包，尖上一根骨钩。"""
    P=lambda t:V((.20*math.sin(t*4.2)*t**.6,2.02*t,.14*math.sin(t*5.5+1)*t)); R=lambda t:.27*(1-t)**.72+.045; n=22
    m.t([tuple(P(i/n)) for i in range(n+1)],[R(i/n)*(1.07 if i%2 else .93) for i in range(n+1)],WHIPS,n=10)
    for j in range(3): m.t([tuple(P(i/20)+V((math.cos(i*.62+j*2.1),0,math.sin(i*.62+j*2.1)))*R(i/20)*1.02) for i in range(20)],[.044-.0018*i for i in range(20)],ROOTS,n=5)
    for i in range(16):
        t=.10+.82*i/15; a=i*2.4; d=V((math.cos(a),.25,math.sin(a))); p=P(t)+d*R(t)*.85; k=1-.45*t
        if i%2: m.t([tuple(p),tuple(p+d*.16*k+V((0,.05,0))),tuple(p+d*.25*k+V((0,.16*k,0)))],[.042*k,.026*k,.003],'plain:d8caa0',n=6)
        else: m.o(.092*k,tuple(p),EGGS,n=2)
    e=P(1); m.t([tuple(e-V((0,.06,0))),tuple(e+V((.0,.08,0))),tuple(e+V((-.07,.17,0))),tuple(e+V((-.19,.18,0)))],[.055,.066,.040,.004],'plain:d8caa0',n=8)
    for i in range(7): a=i*2*PI/7+.4; L=(.42,.60,.36,.52,.44,.62,.38)[i]; m.t([(math.cos(a)*.16,.02,math.sin(a)*.16),(math.cos(a)*.30,.24+.10*(i%3),math.sin(a)*.30),(math.cos(a+.2)*(.30+L*.35),.30+L*.6,math.sin(a+.2)*(.30+L*.35))],[.060,.040,.006],WHIPS if i%2 else ROOTS,n=6)
def mount_purifier(m):
    """车顶的净化塔，占地 0.9×0.8，高 1.15。菌母喉囊里的发光浆装进大玻璃罐，两边的风扇把毒雾抽进来，顶上的烟囱帽吐干净的气。"""
    m.b((.90,.08,.78),(0,.04,0),IRON,bev=.012); hazard(m,(.012,.055,.70),(.455,.045,0),12)
    for a in(-1,1):
        for b in(-1,1): m.c(.022,.80,(a*.265,.50,b*.265),STEEL,n=8); m.c(.036,.03,(a*.265,.915,b*.265),BRASS,n=6,bev=0)
    m.c(.300,.09,(0,.125,0),SHIPD,n=18); m.c(.262,.06,(0,.20,0),BRASS,n=18); m.c(.225,.56,(0,.50,0),'glow:7be0b0',n=18,bev=0)
    for y in(.36,.50,.64): ring(m,(0,y,0),.232,.012,IRON,n=20)
    for i in range(8): a=i*2*PI/8+.39; m.c(.011,.56,(math.cos(a)*.236,.50,math.sin(a)*.236),IRON,n=5,bev=0)
    m.c(.262,.06,(0,.80,0),BRASS,n=18); m.c(.300,.07,(0,.86,0),SHIP,n=18); bolts(m,.302,[(.86,z) for z in(-.12,0,.12)],.012,STEEL)
    m.c(.215,.10,(0,.94,0),SHIP,r2=.115,n=16,bev=0); m.c(.105,.10,(0,1.02,0),STEEL,n=12); m.c(.190,.035,(0,1.085,0),SHIPD,r2=.030,n=14,bev=0); [m.c(.007,.09,(math.cos(a)*.10,1.05,math.sin(a)*.10),BRASS,n=5,bev=0) for a in(i*PI/2 for i in range(4))]
    for q in(-1,1): # 两边抽气的风扇
        m.c(.175,.10,(-.02,.36,q*.335),SHIP,rot=(PI/2,0,0),n=16); m.c(.145,.104,(-.02,.36,q*.337),INK,rot=(PI/2,0,0),n=16,bev=0); m.c(.036,.115,(-.02,.36,q*.340),BRASS,rot=(PI/2,0,0),n=8)
        for i in range(5): a=i*2*PI/5; m.b((.052,.115,.010),(-.02+math.sin(a)*.082,.36+math.cos(a)*.082,q*.385),STEEL,rot=(q*.25,0,-a),bev=0)
        for i in range(3): a=i*PI/3; m.b((.300,.008,.008),(-.02,.36,q*.396),IRON,rot=(0,0,a),bev=0)
        hose(m,[(-.02,.52,q*.335),(-.02,.68,q*.350),(-.02,.80,q*.330),(0,.86,q*.27)],.040,INK,n=8,k=6)
    # 前面的表盘和阀门，后面两只滤罐。
    m.b((.05,.17,.24),(.335,.21,0),SHIPD,bev=.010); dial(m,.362,.235,-.055,.042); dial(m,.362,.235,.055,.042); m.c(.012,.02,(.364,.155,0),GREEN_ON,rot=(0,0,PI/2),n=8)
    for q in(-1,1): m.c(.080,.34,(-.350,.26,q*.12),MUSTARD.replace('cloth','paint'),n=12); m.c(.050,.04,(-.350,.45,q*.12),STEEL,n=10); m.t([(-.350,.46,q*.12),(-.350,.56,q*.12),(-.24,.60,q*.09)],.018,BRASS,n=6); m.c(.083,.03,(-.350,.20,q*.12),INK,n=12,bev=0)
if __name__=='__main__': run(globals())
