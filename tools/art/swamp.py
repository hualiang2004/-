"""毒雾沼泽的摆设：车用过滤器，寨子里的毒气桶（完好和打破两种）。python3 tools/art/swamp.py 输出文件夹 [名字…]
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
if __name__=='__main__': run(globals())
