"""路上突发事件的摆设：侧翻的厢式货车和车厢里能撬的箱子。python3 tools/art/roadside.py 输出文件夹 [名字…]
坐标和 yard.py 一样。货车先按站着的样子做，再整个放倒：车头朝 -x，车厢后门朝 +x 敞着，人能走进去；车顶朝 +z。
"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from yard import *
RUSTY='metal:7a4426'; BODY='paint:d9cdb0'; STRIPE='paint:c4512c'; CAB='paint:3f7f86'; CABD='paint:2c5a62'; FRAME='metal:3a3634'; GLASS='glass:1d2a33'; RUB='rubber:232224'; PLY='wood:8a6a44'
def tyre(m,x,z,r=.44,w=.27,twin=False):
    s=1 if z>0 else -1; m.c(r,w,(x,r,z),RUB,rot=(PI/2,0,0),n=14,bev=.05); m.c(r*.58,.03,(x,r,z+s*w*.5),RUSTY if twin else STEEL,rot=(PI/2,0,0),n=12,bev=0); m.c(r*.24,.09,(x,r,z+s*w*.52),FRAME,rot=(PI/2,0,0),n=8,bev=0)
    for i in range(5): a=i*2*PI/5; m.c(.045,.012,(x+math.cos(a)*r*.41,r+math.sin(a)*r*.41,z+s*(w*.5+.016)),INK,rot=(PI/2,0,0),n=4,bev=0)
def slab(m,pts,w,mt,bev=.05,narrow=1.,y0=0,y1=1):
    """侧面轮廓 (x,y) 沿 z 拉宽，往上收窄。"""
    bm=bmesh.new(); A=[]
    for z in(-w/2,w/2): A.append([bm.verts.new((x,-z*(1-(1-narrow)*max(0,min(1,(y-y0)/(y1-y0)))),y)) for x,y in pts])
    bm.faces.new(A[0]); bm.faces.new(A[1][::-1]); n=len(pts)
    for i in range(n): bm.faces.new((A[0][i],A[1][i],A[1][(i+1)%n],A[0][(i+1)%n]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    if bev: bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=1,profile=.6,affect='EDGES')
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); m.add(bm,mt,bev>0)
def truck(m):
    W=2.24; q=random.Random(4)
    # 大梁、车桥、传动轴、油箱、排气管，侧翻以后全露在外面。
    for z in(-.42,.42): m.b((5.9,.17,.09),(-.2,.62,z),FRAME,bev=0)
    [m.b((.09,.12,.84),(x,.62,0),FRAME,bev=0) for x in(-2.0,-1.0,.0,.9,2.4)]
    for x in(-2.42,1.45): m.c(.075,1.9,(x,.44,0),RUSTY,rot=(PI/2,0,0),n=8,bev=0); [m.b((1.0,.05,.08),(x,.54,z),FRAME,bev=0) for z in(-.52,.52)]
    m.o(.19,(1.45,.44,0),RUSTY,sc=(1,1,1),n=1); m.t([(-1.9,.58,0),(1.3,.46,0)],.05,STEEL,n=6); m.t([(-2.0,.40,.25),(-1.2,.36,.25),(-.6,.36,.28),(.6,.38,.30),(2.3,.40,.34)],[.04,.04,.10,.04,.045],RUSTY,n=7)
    m.c(.24,.85,(-.55,.45,-.72),STEEL,rot=(0,0,PI/2),n=12,bev=.02); [m.b((.05,.50,.50),(-.55+k*.28,.45,-.72),FRAME,bev=0) for k in(-1,1)]
    for z in(-.92,.92): tyre(m,-2.42,z); tyre(m,1.45,z*1.02,twin=True); m.b((.05,.42,.34),(2.02,.42,z),RUB,rot=(0,0,.15),bev=0)
    # 车厢：五块板，后头敞着，里面看得见木衬板和横梁。
    x0,x1=-1.35,2.75; L=x1-x0; c=(x0+x1)/2; H=2.2; y0=.74; h=W/2
    m.b((L,.07,W),(c,y0,0),PLY,bev=0); m.b((L,.05,W),(c,y0+H,0),BODY,bev=0); [m.b((L,H,.04),(c,y0+H/2,z*(h-.02)),BODY,bev=0) for z in(-1,1)]; m.b((.05,H,W),(x0,y0+H/2,0),BODY,bev=0)
    for z in(-1,1): m.b((L-.06,H-.1,.02),(c,y0+H/2,z*(h-.055)),PLY,bev=0); [m.b((L-.06,.07,.02),(c,y0+.45+i*.55,z*(h-.075)),'wood:6a4e30',bev=0) for i in range(4)]
    m.b((.02,H-.1,W-.1),(x0+.04,y0+H/2,0),PLY,bev=0); m.b((L-.06,.02,W-.08),(c,y0+H-.04,0),'plain:b9ae94',bev=0); [m.b((.05,.05,W-.1),(x0+.5+i*.78,y0+H-.07,0),STEEL,bev=0) for i in range(5)]
    for x in(x0,x1): [m.b((.09,H+.10,.09),(x,y0+H/2,z*(h-.02)),STEEL,bev=0) for z in(-1,1)]; [m.b((.09,.09,W+.02),(x,y,0),STEEL,bev=0) for y in(y0,y0+H)]
    for z in(-1,1): [m.b((L,.08,.07),(c,y,z*(h-.01)),STEEL,bev=0) for y in(y0,y0+H)]; [m.b((.045,H-.12,.02),(x0+.42+i*.47,y0+H/2,z*(h+.006)),'paint:c8bb9c',bev=0) for i in range(8)]
    # 两侧的橙条、掉漆的招牌：一只啃玉米的公鸡，被人喷了红叉。
    for z in(-1,1):
        s=z*(h+.02); m.b((L-.1,.26,.012),(c,1.25,s),STRIPE,bev=0); m.b((L-.1,.05,.012),(c,1.44,s),MUSTARD,bev=0)
    # 车顶朝着人，画上招牌才看得见。
    t=y0+H+.03; m.c(.62,.012,(.75,t,0),MUSTARD,n=16,bev=0); m.c(.54,.014,(.75,t+.002,0),STRIPE,n=16,bev=0)
    m.sheet(lambda u,v:(.75-.30+.60*v,t+.016,(u-.5)*(.18+.62*math.sin(v*PI)**.8)),BODY,5,5,double=True); [m.o(.07,(.36-.02*k,t+.01,-.09+k*.09),RED,sc=(1,.18,1),n=1) for k in range(3)]; m.o(.035,(.60,t+.022,-.07),INK,sc=(1,.3,1),n=1); m.o(.035,(.60,t+.022,.07),INK,sc=(1,.3,1),n=1); m.sheet(lambda u,v:(.70+.16*v,t+.026,(u-.5)*.16*(1-v)),AMBER_,2,2,double=True)
    for a in(.75,-.75): m.b((1.5,.012,.07),(.75,t+.034,0),'paint:b3231c',rot=(0,a,0),bev=0)
    for i in range(7): m.b((q.uniform(.12,.4),.010,q.uniform(.05,.16)),(q.uniform(x0+.2,x1-.2),t-.002,q.uniform(-.95,.95)),RUSTY,rot=(0,q.uniform(-.4,.4),0),bev=0)
    # 车头。
    slab(m,[(-3.52,.52),(-3.60,1.02),(-3.50,1.32),(-3.16,2.16),(-2.98,2.30),(-1.52,2.34),(-1.52,.52)],2.10,CAB,.075,.90,1.2,2.34)
    a,b=V((-3.485,1.40,0)),V((-3.20,2.10,0)); n=V((-(b.y-a.y),b.x-a.x,0)).normalized()
    def ws(u,v,o=.02): p=a.lerp(b,v)+n*o; return (p.x,p.y,(u-.5)*(1.84-.14*v))
    m.sheet(lambda u,v:ws(1-u,v),GLASS,1,1); [m.t([ws(.52,.45,.028),ws(.52+math.cos(k)*.13,.45+math.sin(k)*.2,.028),ws(.52+math.cos(k+.2)*.32,.45+math.sin(k+.2)*.42,.028)],[.010,.007,.003],'plain:c9d6d8',n=3) for k in[i*2*PI/9 for i in range(9)]]
    m.t([ws(0,0),ws(1,0),ws(1,1),ws(0,1),ws(0,0)],.028,INK,n=4)
    for z in(-1,1):
        X=lambda y:z*(1.05-.105*max(0,(y-1.2)/1.14)+.012); P=[(-3.18,1.38),(-2.94,2.04),(-2.10,2.08),(-2.10,1.38)]
        bm=bmesh.new(); f=bm.faces.new([bm.verts.new((x,-X(y),y)) for x,y in P]); f.normal_update(); (f.normal.y*(-z)<0) and f.normal_flip(); m.add(bm,GLASS,False); m.t([(x,y,X(y)) for x,y in P+[P[0]]],.022,INK,n=4)
        m.t([(-1.98,.66,X(.7)),(-1.98,2.12,X(2.12))],.010,INK,n=3); m.b((.16,.045,.04),(-2.16,1.20,X(1.2)),STEEL,bev=0); m.b((1.7,.10,.012),(-2.6,.92,X(.9)),MUSTARD,bev=0)
        m.t([(-3.14,1.5,z*1.0),(-3.34,1.62,z*1.24),(-3.34,1.86,z*1.26)],.018,INK,n=4); m.b((.06,.36,.20),(-3.35,1.80,z*1.28),INK,bev=.02)
        m.c(.15,.07,(-3.60,.96,z*.76),STEEL,rot=(0,0,PI/2),n=12,bev=0); m.c(.115,.05,(-3.635,.96,z*.76),'glow:fff0c8' if z>0 else INK,rot=(0,0,PI/2),n=12,bev=0); m.b((.05,.10,.15),(-3.59,.96,z*.98),'paint:e08a2c',bev=0)
        m.t([(-2.42+math.cos(i*PI/8)*.56,.44+math.sin(i*PI/8)*.56,z*1.05) for i in range(9)],.05,CABD,n=5); m.c(.53,.03,(-2.42,.46,z*1.045),INK,rot=(PI/2,0,0),n=16,bev=0)
    m.b((.05,.34,.96),(-3.60,1.0,0),INK,bev=0); [m.b((.03,.022,.92),(-3.635,.88+i*.058,0),STEEL,bev=0) for i in range(5)]
    m.b((.16,.20,2.2),(-3.62,.58,0),STEEL,rot=(0,.07,0),bev=.03); [m.b((.012,.205,.11),(-3.71,.58,-.8+i*.27),INK if i%2 else MUSTARD,rot=(.5,.07,0),bev=0) for i in range(7)]
    m.b((.9,.10,1.5),(-2.2,2.40,0),CABD,bev=.03); [m.o(.05,(-2.62,2.46,-.6+i*.3),'glow:ff9a3c' if i==3 else 'paint:8a4a24',n=1) for i in range(5)]
    # 鼓起来的引擎盖板，底下冒烟；断掉的水管。
    m.b((.03,.42,1.1),(-3.76,1.38,.1),CABD,rot=(.05,.12,.75),bev=.008); m.t([(-3.5,.7,.3),(-3.8,.62,.45),(-3.95,.80,.6)],.028,INK,n=5)
AMBER_='paint:e0922c'
def roll(m,M):
    """把已经做好的零件整个转过去。"""
    for o in m.parts: o.data.transform(o.matrix_world); o.matrix_world=Matrix.Identity(4); o.data.transform(M)
def yard_truck(m):
    """侧翻的货车，长约 7.4、宽 2.6、高 2.3。车厢里净长 4 米、净高 2.1。箱子靠一边排：(2.25,0.1,-0.68) (1.3,0.1,-0.68) (0.35,0.1,-0.68) (-0.6,0.1,-0.68)，都转 -90 度；最里面 (-0.95,0.1,0.45) 不转。"""
    truck(m); roll(m,Matrix.Translation(V((0,1.78,1.13)))@Matrix.Rotation(PI/2,4,'X')) # 车顶转到 +z
    q=random.Random(8); O=lambda y:y-1.78 # 站着时离地 y，倒下以后在 z=y-1.78
    # 下面那扇后门摊在地上，上面那扇耷拉下来半掩着。
    m.b((1.15,.045,2.12),(3.36,.06,.07),BODY,rot=(0,.05,-.03),bev=.01); m.b((1.0,.02,.26),(3.36,.088,-.52),STRIPE,rot=(0,.05,-.03),bev=0); [m.t([(2.95+k*.55,.10,-.95),(2.95+k*.55,.10,1.05)],.020,STEEL,n=5) for k in(0,1)]
    m.b((1.12,.045,2.12),(3.24,2.42,.07),BODY,rot=(0,0,.30),bev=.01); m.t([(3.0,2.32,-.9),(3.0,2.32,1.0)],.020,STEEL,n=5); m.b((1.0,.02,.26),(3.24,2.45,-.52),STRIPE,rot=(0,0,.30),bev=0)
    # 滑过来刮的一道土、碎玻璃、漏的油、滚出来的罐头。
    m.sheet(lambda u,v:(-3.2+7.0*u,.02+.16*math.sin(v*PI)*(1+.4*math.sin(u*23))*(1-u*.5),1.10+.75*v+.10*math.sin(u*17)),'plain:a58c62',16,3)
    m.sheet(lambda u,v:(-.6+math.cos(u*2*PI)*1.0*v*(1+.2*math.sin(u*19)),.016,-1.75-math.sin(u*2*PI)*.62*v*(1+.2*math.sin(u*25+1))),'rubber:15130f',18,1)
    for i in range(11): m.sheet(lambda u,v,x=-4.0+q.uniform(-.5,.6),z=q.uniform(-1.0,1.2),a=q.uniform(0,6),k=q.uniform(.03,.08):(x+math.cos(a+u*1.5)*k*v,.02+.02*u,z+math.sin(a+u*1.5)*k*v),'plain:bcd0d2',1,1,double=True)
    for i in range(6): x,z,a=3.6+q.uniform(-.6,1.0),q.uniform(-1.2,1.5),q.uniform(0,3); m.c(.055,.13,(x,.17 if x<3.9 else .058,z),(RED,MUSTARD,STEEL)[i%3],rot=(PI/2,0,a),n=8,bev=0)
def crate(m,army,opened):
    """撬得开的箱子，0.8×0.55×0.55。army 是军绿的铁皮箱。"""
    A,B=('paint:566144','paint:434c36') if army else ('wood:b08a56','wood:8a6638'); q=random.Random(5)
    if army: 
        for x in(-.27,.27): m.b((.025,.46,.80),(x,.26,0),A,bev=.006)
        for z in(-.39,.39): m.b((.54,.46,.025),(0,.26,z),A,bev=.006)
        m.b((.54,.03,.80),(0,.04,0),B,bev=0); [m.b((.565,.035,.82),(0,y,0),B,bev=.006) if not opened or y<.3 else [m.b((.03,.035,.82),(x,y,0),B,bev=0) for x in(-.275,.275)] for y in(.08,.47)]
        m.b((.012,.18,.30),(.286,.27,-.1),'paint:e4d6b8',bev=0); m.b((.014,.05,.24),(.288,.27,-.1),B,bev=0); [m.t([(0-.10,.33,z*.405),(-.10,.36,z*.45),(.10,.36,z*.45),(.10,.33,z*.405)],.012,STEEL,n=4) for z in(-1,1)]
        hazard(m,(.010,.05,.76),(.288,.13,0),9)
    else:
        for x in(-.255,.255): [m.b((.025,.145,.78),(x,.09+i*.155,0),A,bev=.005) for i in range(3)]; [m.b((.03,.48,.07),(x*1.10,.26,z),B,bev=.005) for z in(-.35,.35)]; m.b((.028,.07,.72),(x*1.10,.26,0),B,rot=(.52,0,0),bev=0)
        for z in(-.375,.375): [m.b((.50,.145,.025),(0,.09+i*.155,z),A,bev=.005) for i in range(3)]
        m.b((.50,.03,.74),(0,.035,0),B,bev=0); m.b((.012,.13,.16),(.300,.28,.18),STRIPE,bev=0); [m.c(.010,.012,(.300,y,z),STEEL,rot=(0,0,PI/2),n=6,bev=0) for y in(.08,.46) for z in(-.35,.35)]
    lid=lambda at,rot:([m.b((.135,.03,.82),(at[0]+(i-1.5)*.142*math.cos(rot[2]),at[1]+(i-1.5)*.142*math.sin(rot[2]),at[2]),A,rot=rot,bev=.005) for i in range(4)],[m.b((.56,.025,.07),(at[0]-.026*math.sin(rot[2]),at[1]+.026*math.cos(rot[2]),at[2]+z),B,rot=rot,bev=0) for z in(-.30,.30)]) if not army else (m.b((.58,.05,.84),at,A,rot=rot,bev=.012),m.b((.40,.02,.60),(at[0]-.03*math.sin(rot[2]),at[1]+.03*math.cos(rot[2]),at[2]),B,rot=rot,bev=0))
    if not opened:
        lid((0,.52,0),(0,0,0)); m.t([(.20,.56,.30),(.34,.50,.36),(.36,.20,.40)],.010,'cloth:b89a62',n=4) if not army else [m.b((.03,.09,.06),(.292,.47,z),STEEL,bev=.004) for z in(-.24,.24)]
    else: # 撬开以后：盖子靠在后面，里头只剩稻草
        lid((-.47,.30,.05),(0,0,1.25)); m.sheet(lambda u,v:((u-.5)*.47,.24+.05*math.sin(u*9+v*5)+.04*math.sin(v*17),(v-.5)*.72),'cloth:c9a85c',5,7)
        for i in range(14): x,z,a=q.uniform(-.2,.2),q.uniform(-.32,.32),q.uniform(0,6); m.t([(x,.25,z),(x+math.cos(a)*.08,.33+q.uniform(-.02,.06),z+math.sin(a)*.08),(x+math.cos(a)*.17,.31,z+math.sin(a)*.17)],[.007,.006,.003],'cloth:e0c47c',n=3)
        [m.t([(.262,.50,z),(.275,.56,z+.02)],.006,STEEL,n=3) for z in(-.3,-.1,.22)]
def yard_crate(m): crate(m,False,False)
def yard_crate_b(m): crate(m,False,True)
def yard_crate_army(m): crate(m,True,False)
def yard_crate_army_b(m): crate(m,True,True)
if __name__=='__main__': run(globals())
