"""拖斗、车厢、加固小屋的铁甲，和主线要搬的几样大件。
用法：python rigs.py <输出目录> [名字…]
拖斗和车厢的原点在车轮正中的地面上，挂钩在 -Y 那头；大件的原点在底部正中。"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from vehicles import *
IRON='metal:4a4e54'; RUST='metal:8d4f2f'; STEEL='metal:848b8f'; WOODS=('wood:a87547','wood:99683c','wood:b58354','wood:8a5d38'); OAK='wood:5e4028'; YEL='plain:f0b429'
def rod(m,a,b,r,mt,n=5): m.tube([a,b],[r,r],mt,n=n)
def rivets(m,pts,r=.018,mt=STEEL,face='x'):
    for p in pts: m.box((r*2,)*3,p,mt,rot=(.6,.6,0) if face=='x' else (0,.6,.6),bev=0)
def drawbar(m,x,y0,y1,z,jockey=True):
    """A 字形牵引架，y1 是挂钩。"""
    for s in(-1,1): m.box((.09,math.hypot(x,y0-y1),.10),(s*x/2,(y0+y1)/2,z),IRON,rot=(0,0,-s*math.atan2(x,y0-y1)),bev=.012,sub=0)
    m.box((.15,.26,.13),(0,y1+.06,z+.02),STEEL,bev=.03); m.ball(.075,(0,y1-.06,z),IRON,n=1); m.tube([(.05,y1+.12,z+.08),(.05,y1+.02,z+.17),(.05,y1-.05,z+.14)],[.018]*3,'paint:b8402c',n=4)
    m.tube([(-.06,y1+.2,z),(-.2,y1+.05,z-.16),(-.07,y1-.12,z-.03)],[.012]*3,STEEL,n=4)
    if jockey:
        y=y1+.34; m.cyl(.035,.62,(.17,y,z+.02),STEEL,n=8,bev=0); m.cyl(.09,.06,(.17,y,.09),RUB,rot=(0,PI/2,0),n=10,bev=.015); rod(m,(.17,y,z+.33),(.32,y,z+.33),.014,DARK,4); m.box((.03,.03,.09),(.32,y,z+.37),'wood:7c522f',bev=0)
def tyre(m,x,y,r,rim=MET,flat=False,n=14):
    wheel(m,x,y,r=r,rim=rim,n=n,z=r-.05 if flat else r)
    if flat: m.box((.30,r*1.15,.07),(x,y,.035),RUB,bev=.03)
def fender(m,x,y,r,mt,w=.30,n=5):
    for i in range(n):
        a=PI*(i+.5)/n; m.box((w,r*2*math.sin(PI/n/2)+.03,.035),(x,y+math.cos(a)*r,r*.86+math.sin(a)*r),mt,rot=(a-PI/2,0,0),bev=0,sub=0)
def flower(m,x,y,z,s,wide):
    m.box((.15,wide,.13),(x,y,z),OAK,bev=.012,sub=0)
    for i in range(4):
        q=y+wide*(i-1.5)*.24; m.ball(.075,(x,q,z+.10),'leaf:5f8a34',sc=(1,1.15,.8),n=1); m.ball(.032,(x+s*.03,q+.02,z+.165),('paint:e8655a','paint:f4c542')[i%2],n=1)

def tow_cart(m):
    W,Y,Z=.76,1.0,.56
    for s in(-1,1): m.box((.08,2.0,.11),(s*.5,0,.45),IRON,bev=.012,sub=0)
    for y in(-.8,0,.8): m.box((1.4,.07,.07),(0,y,.47),IRON,bev=0)
    for i in range(6): m.box((.245,2.0,.045),((i-2.5)*.252,0,Z-.02),WOODS[(i*7)%4],bev=.006,sub=0)
    for k in range(3):
        z=Z+.10+k*.158
        for s in(-1,1): m.box((.045,2.02-.03*(k%2),.145),(s*W,0,z),WOODS[(k+(s>0)*2+1)%4],rot=(.006*(k-1),0,0),bev=.01,sub=0); m.box((1.50,.045,.145),(0,s*Y,z),WOODS[(k*3+(s>0))%4],rot=(0,.008*(k-1),0),bev=.01,sub=0)
    # 立柱、铁包角和一块路牌补丁
    for s in(-1,1):
        for y in(-.5,.42): m.box((.05,.09,.56),(s*(W+.04),y,Z+.22),OAK,bev=.01); rivets(m,[(s*(W+.07),y,Z+.1+j*.158) for j in range(3)])
        for t in(-1,1):
            m.box((.025,.13,.54),(s*(W+.032),t*(Y-.045),Z+.22),STEEL,bev=.005); m.box((.13,.025,.54),(s*(W-.045),t*(Y+.032),Z+.22),STEEL,bev=.005)
            rivets(m,[(s*(W+.05),t*(Y-.05),Z+.05+j*.17) for j in range(3)],mt=IRON); m.box((.08,.08,.05),(s*W,t*Y,Z+.51),IRON,bev=.012)
        m.box((.018,.62,.34),(s*(W+.03),-.04,Z+.24),('paint:3f7fae','paint:c9503a')[s>0],rot=(.05*s,0,0),bev=.004); m.box((.012,.44,.05),(s*(W+.043),-.04,Z+.24),CREAM,rot=(.05*s,0,0),bev=0)
        m.tube([(s*(W+.05),-.78,Z+.36),(s*(W+.12),-.74,Z+.30),(s*(W+.05),-.70,Z+.36)],[.012]*3,STEEL,n=4)
        m.cyl(.055,.03,(s*.62,Y+.05,Z+.02),'glow:c23a22',rot=(PI/2,0,0),n=10,bev=.008)
        tyre(m,s*.90,.08,.38); fender(m,s*.93,.08,.46,STEEL if s<0 else RUST,w=.24)
        m.box((.05,.30,.04),(s*.86,-.38,.62),IRON,bev=0)
    m.cyl(.045,1.7,(0,.08,.38),IRON,rot=(0,PI/2,0),n=8,bev=0); drawbar(m,.5,-.96,-1.85,.46)
    m.box((.46,.02,.13),(0,Y+.035,Z+.13),YEL,bev=.006); m.box((.34,.012,.05),(0,Y+.048,Z+.13),DARK,bev=0)
    for s in(-1,1): m.cyl(.022,.12,(s*.5,Y+.05,Z+.43),STEEL,rot=(0,PI/2,0),n=6,bev=0)
def tow_load(m):
    """拖斗装满时放在斗里的一堆东西，和 tow_cart 同一个原点。"""
    z=.565
    def crate(x,y,z,w,l,h,r,c):
        R=Matrix.Rotation(r,4,'Z'); m.box((w,l,h),(x,y,z+h/2),c,rot=(0,0,r),bev=.012,sub=0)
        for s in(-1,1):
            for t in(-1,1): q=R@V((s*w/2,t*l/2,0)); m.box((.05,.05,h+.02),(x+q.x,y+q.y,z+h/2),OAK,rot=(0,0,r),bev=0)
        for t in(-1,1): q=R@V((0,t*l/2,0)); m.box((w,.03,.05),(x+q.x,y+q.y,z+h*.5),OAK,rot=(0,0,r),bev=0)
    crate(-.38,-.55,z,.62,.72,.52,0,WOODS[2]); crate(.36,-.62,z,.60,.60,.44,.05,WOODS[0]); crate(-.30,-.58,z+.53,.5,.46,.34,.22,WOODS[3])
    m.cyl(.23,.66,(.40,.02,z+.33),'paint:3f7f86',n=14,bev=.02); [m.cyl(.24,.03,(.40,.02,z+h),'paint:3f7f86',n=14,bev=.008) for h in(.03,.24,.45,.64)]
    for x,y,h,c,r in((-.36,.12,.17,'cloth:b79a6a',.1),(-.32,.14,.40,'cloth:a78a5c',.35),(.12,.66,.15,'cloth:c2a878',1.4)): m.blob([((x-.16*math.cos(r),y-.16*math.sin(r),z+h),(.22,.19,.13),(x+.16*math.cos(r),y+.16*math.sin(r),z+h),(.22,.19,.13))],c,vox=.03,tris=150)
    m.blob([((-.42,.66,z+.18),(.27,.27,.2),(-.36,.62,z+.36),(.16,.2,.12))],'cloth:5f6f45',vox=.035,tris=150)
    for x in(.40,.52): rod(m,(x,-.35,z+.52),(x-.12,.92,z+.72),.03,STEEL,6)
    m.box((.16,1.5,.05),(.22,.05,z+.72),WOODS[0],rot=(-.03,0,.08),bev=.006,sub=0)
    m.cyl(.30,.18,(.42,.66,z+.40),RUB,rot=(.25,0,0),n=14,bev=.04); m.cyl(.17,.19,(.42,.66,z+.40),DARK,rot=(.25,0,0),n=12,bev=0)
def cabin(m,old=False,dy=0):
    """能住人的车厢：下半铁皮、上半木板。old 是扔在谷仓里的旧样子。"""
    H,L,F,T=1.16,1.60,.50,2.50; mid=1.34
    low,trim=('paint:7f918f','paint:cfc3a2') if old else ('paint:7d959c','paint:e8dcc2'); wood=('wood:7d6a52','wood:6d5c48','wood:8a765c','wood:74624c') if old else WOODS; roof='paint:59564e' if old else 'paint:34383e'
    m.box((2.1,L*2-.05,.16),(0,dy,F-.02),IRON,bev=.0,sub=0)
    prof(m,[(-L+dy,F),(-L+dy,mid),(L+dy,mid),(L+dy,F)],H*2,low,bev=.045,seg=2,sub=1.7)
    m.box((H*2-.10,L*2-.10,T-mid),(0,dy,(T+mid)/2),OAK,bev=0,sub=0)
    n=5; st=(T-mid-.04)/n
    for i in range(n):
        z=mid+.05+st*(i+.5)
        for s in(-1,1): m.box((.055+.01*(i*7%3),L*2-.06,st-.012),(s*(H-.03),dy,z),wood[(i+(s>0))%4],bev=0,sub=0); m.box((H*2-.08,.055+.01*(i*5%3),st-.012),(0,dy+s*(L-.03),z),wood[(i*3+(s>0))%4],bev=0,sub=0)
    m.box((H*2+.07,L*2+.07,.085),(0,dy,mid+.01),trim,bev=.02,sub=0); m.box((H*2+.05,L*2+.05,.07),(0,dy,F+.05),IRON,bev=.012,sub=0)
    for s in(-1,1):
        for t in(-1,1): m.box((.11,.11,T-mid),(s*(H-.01),dy+t*(L-.01),(T+mid)/2),OAK,bev=.015,sub=0); m.box((.13,.13,mid-F),(s*(H-.03),dy+t*(L-.03),(F+mid)/2),STEEL,bev=.02,sub=0)
    # 平顶，四边压条，留得下一座炮台
    m.box((H*2+.24,L*2+.28,.10),(0,dy,T+.04),roof,bev=.03,sub=0); m.box((H*2+.06,L*2+.10,.05),(0,dy,T+.105),roof,bev=.015,sub=0)
    for y in(-.95,0,.95): m.box((H*2+.05,.05,.03),(0,dy+y,T+.135),IRON if not old else RUST,bev=.0)
    if not old: m.cyl(.07,.34,(-.86,dy+1.25,T+.28),STEEL,n=10,bev=0); m.cyl(.12,.09,(-.86,dy+1.25,T+.47),IRON,r2=.03,n=10,bev=0)
    m.cyl(.12,.04,(-.86,dy+1.25,T+.13),IRON,n=10,bev=.01)
    glass='glass:8fb9c4' if old else 'glass:f0b45a'
    def window(s,y,w,h,boarded=False):
        x=s*(H+.005); z=1.93; m.box((.05,w+.14,h+.14),(x,y,z),trim,bev=.012,sub=0); m.box((.05,w,h),(x+s*.008,y,z),glass,bev=0,sub=0); m.box((.04,.04,h),(x+s*.022,y,z),trim,bev=0,sub=0); m.box((.04,w,.035),(x+s*.022,y,z),trim,bev=0,sub=0)
        if boarded: [m.box((.03,w+.28,.13),(x+s*.05,y,z+q),wood[k],rot=(r,0,0),bev=.006,sub=0) for k,(q,r) in enumerate(((.14,.12),(-.12,-.18)))]
        elif not old: flower(m,s*(H+.10),y,1.47,s,w)
        m.box((.16,w+.18,.03),(s*(H+.07),y,z+h/2+.10),roof,rot=(0,s*.35,0),bev=.006,sub=0)
    for s in(-1,1):
        for y in(-.78,.62): window(s,dy+y,.72,.54,old and (s>0)==(y>0))
        tyre(m,s*1.10,dy+.10,.42,flat=old and s>0); fender(m,s*1.13,dy+.10,.52,low if not old else RUST,w=.26,n=6)
        rivets(m,[(s*(H+.005),dy+y,mid-.10) for y in(-1.35,-1.0,-.65,.85,1.2,1.4)],mt=IRON)
        m.box((.02,.55,.42),(s*(H+.004),dy-1.15,.92),RUST if old else STEEL,bev=.004); m.box((.08,.05,.24),(s*.98,dy+L+.03,.86),IRON,bev=.01); m.box((.07,.05,.10),(s*.98,dy+L+.05,.91),'paint:7a2418' if old else 'glow:c23a22',bev=.01)
    # 车尾的门和踏板
    y=dy+L+.02; m.box((.88,.05,1.78),(-.18,y,1.46),trim,bev=.012,sub=0); m.box((.74,.06,1.64),(-.18,y+.01,1.46),'paint:9c5a3c' if not old else 'paint:7f6a55',bev=.012,sub=0); m.box((.40,.05,.42),(-.18,y+.03,1.90),glass,bev=0); m.box((.04,.03,.42),(-.18,y+.05,1.90),trim,bev=0); m.ball(.035,(.10,y+.07,1.36),'metal:c9a44a',n=1)
    m.box((.78,.26,.05),(-.18,y+.16,.44),IRON,bev=.01); m.box((.70,.24,.05),(-.18,y+.24,.24),IRON,bev=.01); [m.box((.04,.22,.26),(-.18+s*.34,y+.17,.34),IRON,bev=0) for s in(-1,1)]
    m.cyl(.05,.10,(.46,y+.07,2.18),IRON if old else 'glow:ffd98a',n=8,bev=.01); m.box((.14,.12,.03),(.46,y+.06,2.25),IRON,bev=0)
    # 车头那面的小窗、气瓶、牵引架
    y=dy-L-.01; m.box((.98,.05,.56),(0,y,1.95),trim,bev=.012,sub=0); m.box((.84,.06,.42),(0,y-.006,1.95),glass,bev=0,sub=0); m.box((.04,.04,.42),(0,y-.025,1.95),trim,bev=0)
    for x,c in((-.30,'paint:b8402c'),(.12,'paint:4f7d8a')): m.cyl(.15,.50,(x,y-.26,.80),c if not old else RUST,n=12,bev=.05); m.cyl(.06,.10,(x,y-.26,1.09),STEEL,n=8,bev=.01)
    m.box((.95,.42,.05),(-.08,y-.26,.53),IRON,bev=.01); m.tube([(-.58,y-.03,.86),(-.58,y-.48,.86),(.40,y-.48,.86),(.40,y-.03,.86)],[.018]*4,IRON,n=4)
    drawbar(m,.72,dy-L+.06,dy-L-1.05,.46); m.cyl(.05,2.0,(0,dy+.1,.42),IRON,rot=(0,PI/2,0),n=8,bev=0)
    if old:
        for p,z,r in(((H+.004,.95),.72,.3),((-H-.004,-.2),1.12,-.2),((H+.004,-.35),.66,.1)): m.box((.016,.42,.24),(p[0],dy+p[1],z),RUST,rot=(r,0,0),bev=0)
        for x,yy,r in((.5,-.9,.34),(-.4,.3,.42),(.7,.9,.3)): m.ball(r,(x,dy+yy,T+.10),'leaf:5b6f35',sc=(1,1.2,.16),n=2)
def tow_armor(m):
    """两节都换钢板时套在 tow_cabin 外面的铁甲。"""
    for s in(-1,1):
        x=s*1.215
        for y,l in((-1.10,.94),(1.13,.86)):
            m.box((.05,l,.62),(x,y,.98),STEEL,bev=.012,sub=0); rivets(m,[(x+s*.03,y+a*(l/2-.07),.98+b*.24) for a in(-1,0,1) for b in(-1,1)],mt=IRON)
        for i in range(4): m.box((.02,.09,.62),(x+s*.022,-1.42+i*.2,.98),YEL,rot=(.5,0,0),bev=0)
        for y in(-.78,.62):
            for k in(-1,0,1): m.box((.03,.03,.72),(s*1.24,y+k*.22,1.93),IRON,bev=0)
            for z in(1.62,2.24): m.box((.04,.86,.05),(s*1.24,y,z),STEEL,bev=.008,sub=0)
        m.box((.06,.20,.98),(x,-.08,1.96),STEEL,bev=.012); rivets(m,[(x+s*.04,-.08,1.55+k*.27) for k in range(4)],mt=IRON)
        for t in(-1,1): m.box((.16,.16,2.0),(s*1.17,t*1.61,1.55),STEEL,bev=.02,sub=0)
    m.box((2.3,.05,.70),(0,-1.66,1.0),STEEL,bev=.012,sub=0); rivets(m,[(x*.32,-1.70,.75) for x in(-3,-1,1,3)]+[(x*.32,-1.70,1.25) for x in(-3,-1,1,3)],mt=IRON,face='y')
    for k in(-1,0,1): m.box((.03,.03,.60),(k*.24,-1.68,1.95),IRON,bev=0)
    for s in(-1,1): m.box((.06,3.4,.14),(s*1.27,0,2.62),STEEL,bev=.012,sub=0); m.box((2.5,.06,.14),(0,s*1.72,2.62),STEEL,bev=.012,sub=0)

def cooler(m):
    C='paint:9fb9b4'; W,L=1.96,1.56
    for s in(-1,1): m.box((2.1,.16,.18),(0,s*.62,.09),IRON,bev=.015,sub=0); [m.box((.30,.10,.10),(q*.6,s*.62,.12),DARK,bev=0) for q in(-1,1)]
    prof(m,[(-L/2,.18),(-L/2,2.02),(L/2,2.02),(L/2,.18)],W,C,bev=.05,seg=2,sub=1.0)
    for s in(-1,1):
        for t in(-1,1): m.box((.12,.12,1.96),(s*(W/2-.02),t*(L/2-.02),1.12),STEEL,bev=.02,sub=0)
    f=-L/2
    for x in(-.48,.48):
        m.cyl(.43,.06,(x,f-.015,1.40),IRON,rot=(PI/2,0,0),n=16,bev=.012); m.cyl(.375,.03,(x,f-.045,1.40),DARK,rot=(PI/2,0,0),n=16,bev=0)
        for i in range(5): a=i*2*PI/5+x; m.box((.15,.02,.33),(x+math.sin(a)*.19,f-.075,1.40+math.cos(a)*.19),STEEL,rot=(.0,a,.45),bev=0)
        m.cyl(.075,.07,(x,f-.085,1.40),IRON,rot=(PI/2,0,0),n=10,bev=.012)
        for r in(.18,.30,.42): m.tube([(x+math.cos(t)*r,f-.13,1.40+math.sin(t)*r) for t in [i*PI/7 for i in range(15)]],[.010]*15,MET,n=3)
        for a in(0,PI/2): m.box((.86,.02,.022),(x,f-.13,1.40),MET,rot=(0,a+.4,0),bev=0)
    for i in range(7): m.box((1.12,.04,.035),(-.30,f-.02,.36+i*.075),IRON,rot=(.5,0,0),bev=0)
    m.box((.46,.07,.56),(.64,f-.03,.60),'paint:d9d2bd',bev=.02); m.box((.32,.03,.14),(.64,f-.07,.76),'glow:7fd4ff',bev=.0); [m.cyl(.035,.04,(.54+i*.1,f-.075,.52),('paint:b8402c','paint:f0b429','paint:4f8a4a')[i],rot=(PI/2,0,0),n=8,bev=0) for i in range(3)]
    # 顶上的冷凝管和吊环，侧面的压缩机
    for i in range(6): y=-.5+i*.2; m.tube([(-.72,y,2.05),(-.72,y,2.16),(.72,y,2.16),(.72,y+.1,2.16)],[.032]*4,'metal:b8794a',n=5)
    for s in(-1,1):
        for t in(-1,1): m.tube([(s*.88,t*.6,2.0),(s*.88,t*.6,2.22),(s*.88,t*.6+.12,2.22),(s*.88,t*.6+.12,2.0)],[.024]*4,IRON,n=4)
    x=W/2; m.cyl(.17,.62,(x-.02,.20,.62),'paint:3d5a66',n=12,bev=.07); m.tube([(x,.20,.95),(x+.02,.20,1.35),(x-.02,-.2,1.5),(x-.06,-.2,1.5)],[.03]*4,'metal:b8794a',n=6); m.tube([(x,.36,.5),(x+.04,.56,.5),(x+.04,.56,1.2),(x-.06,.56,1.25)],[.03]*4,'metal:b8794a',n=6)
    m.box((.02,.8,.5),(-x-.004,0,1.25),'paint:3f7fae',bev=.004); 
    for a in(0,PI/3,2*PI/3): m.box((.02,.40,.04),(-x-.016,0,1.25),'paint:eef4f2',rot=(a,0,0),bev=0)
    for p,z,w in((.45,.45,.5),(-.4,.40,.36)): m.box((.016,w,.26),(-x-.004,p,z),RUST,rot=(.2,0,0),bev=0)
    for i in range(6): m.box((1.3,.03,.10),(0,L/2+.005,.5+i*.2),IRON,rot=(-.5,0,0),bev=0)
def big_gen(m):
    P='paint:d8a62c'; L=1.55
    for s in(-1,1): m.box((.18,3.2,.20),(s*.78,0,.10),IRON,bev=.015,sub=0); [m.box((.20,.26,.16),(s*.79,q,.12),DARK,bev=0) for q in(-.6,.6)]
    prof(m,[(-L,.20),(-L,.56),(L,.56),(L,.20)],1.86,'paint:3c4147',bev=.04,seg=1,sub=1.2); m.cyl(.06,.05,(.7,-1.3,.59),YEL,n=8,bev=.01)
    # 一头水箱，中间露着发动机，另一头是带棚的发电机
    prof(m,[(-1.52,.56),(-1.52,1.86),(-1.10,1.86),(-1.10,.56)],1.72,P,bev=.04,seg=1,sub=1.2)
    m.box((1.40,.04,1.05),(0,-1.53,1.22),DARK,bev=0)
    for i in range(9): m.box((1.42,.05,.045),(0,-1.55,.76+i*.115),STEEL,rot=(.5,0,0),bev=0)
    for s in(-1,1): m.box((.08,.07,1.16),(s*.74,-1.55,1.22),P,bev=.012)
    m.box((.66,1.30,.66),(0,-.36,.96),'metal:54705a',bev=.06,seg=2,sub=1); m.box((.44,1.16,.20),(0,-.36,1.38),'metal:3f5746',bev=.04)
    for i in range(4):
        y=-.80+i*.29; m.box((.18,.16,.10),(0,y,1.52),STEEL,bev=.02); m.tube([(.30,y,1.18),(.46,y,1.20),(.50,y+.08,1.32)],[.05]*3,RUST,n=6); m.cyl(.05,.16,(-.40,y,1.08),'paint:c9503a',rot=(0,PI/2,0),n=8,bev=.01)
    m.tube([(.50,-.80,1.32),(.50,.22,1.32),(.50,.30,1.42),(.50,.30,2.02)],[.075]*4,RUST,n=8); m.cyl(.11,.34,(.50,.30,1.86),STEEL,n=10,bev=.02); m.box((.20,.22,.02),(.50,.26,2.20),RUST,rot=(.5,0,0),bev=0); m.cyl(.075,.12,(.50,.30,2.12),RUST,n=8,bev=0)
    m.cyl(.34,.05,(0,-1.04,1.05),IRON,rot=(PI/2,0,0),n=14,bev=0); m.cyl(.15,.40,(-.46,.12,1.38),'paint:3f7fae',rot=(PI/2,0,0),n=12,bev=.03); m.tube([(-.46,-.1,1.38),(-.44,-.3,1.4),(-.2,-.36,1.42)],[.05]*3,DARK,n=6)
    m.cyl(.44,.50,(0,.52,1.02),IRON,rot=(PI/2,0,0),n=16,bev=.03)
    prof(m,[(.72,.56),(.72,1.98),(.86,2.08),(1.52,2.08),(1.52,.56)],1.72,P,bev=.05,seg=2,sub=1.2)
    for s in(-1,1):
        for i in range(6): m.box((.05,.52,.05),(s*.86,1.12,.80+i*.11),IRON,rot=(0,s*.5,0),bev=0)
        m.box((.02,.70,.12),(s*.865,1.12,1.66),DARK,bev=0); [m.box((.014,.055,.12),(s*.876,.84+i*.14,1.66),YEL,rot=(.6,0,0),bev=0) for i in range(5)]
        for y in(-1.06,.68): m.box((.07,.07,1.36),(s*.80,y,1.26),IRON,bev=0,sub=0)
        m.box((.09,1.9,.07),(s*.80,-.19,1.93),P,bev=.012,sub=0)
    m.box((1.72,1.9,.05),(0,-.19,1.985),P,bev=.012,sub=0); m.box((.9,.5,.012),(-.2,-.5,2.012),RUST,rot=(0,0,.2),bev=0)
    y=1.53; m.box((1.0,.06,.62),(0,y,1.45),'paint:2f3a42',bev=.02); m.box((.40,.03,.20),(-.22,y+.03,1.58),'glow:8fe08a',bev=0)
    for i in range(3): m.cyl(.085,.03,(.12+(i%3)*.16-.02,y+.035,1.60),CREAM,rot=(PI/2,0,0),n=10,bev=.008)
    for i in range(4): m.box((.07,.04,.10),(-.34+i*.2,y+.04,1.30),('paint:b8402c',YEL,'paint:4f8a4a',CREAM)[i],bev=.01)
    for i in range(3): m.cyl(.07,.09,(-.3+i*.3,y+.04,.80),('paint:b8402c',YEL,'paint:3f7fae')[i],rot=(PI/2,0,0),n=8,bev=.012)
    m.tube([(.3,y+.08,.80),(.5,y+.10,.35),(.75,y+.05,.06),(.4,y+.02,.05)],[.04]*4,RUB,n=6)
    m.tube([(-.10,.1,2.0),(-.10,.1,2.20),(-.10,.36,2.20),(-.10,.36,2.0)],[.03]*4,IRON,n=5)
def roof_kit(m):
    """一套屋架：三榀木桁架立在垫木上，前面捆着檩条，后面是一摞瓦楞铁。"""
    for x in(-1.35,0,1.35): m.box((.18,1.9,.14),(x,0,.07),OAK,bev=.015,sub=0)
    def beam(a,b,y,c,t=.11,w=.09):
        a,b=V(a),V(b); d=b-a; m.box((d.length,w,t),((a.x+b.x)/2,y,(a.y+b.y)/2),c,rot=(0,-math.atan2(d.y,d.x),0),bev=.010,sub=0)
    for k,y in enumerate((-.12,.22,.56)):
        c=WOODS[k]; z=.20; h=2.02-.06*k; o=(.03,-.05,.02)[k]
        beam((-1.92+o,z+.05),(1.92+o,z+.05),y,c,.14); beam((-1.98+o,z+.05),(o,z+h),y,c,.14); beam((1.98+o,z+.05),(o,z+h),y,c,.14); beam((o,z+.1),(o,z+h-.1),y,WOODS[(k+1)%4])
        for s in(-1,1):
            beam((o,z+.12),(s*.98+o,z+1.0),y,WOODS[(k+2)%4]); beam((s*.98+o,z+.1),(s*.98+o,z+.98),y,WOODS[(k+1)%4],.09)
            if k!=1: 
                q=y+(-.055 if k==0 else .055); m.box((.40,.014,.24),(s*1.74+o,q,z+.14),STEEL,bev=0); m.box((.26,.014,.26),(s*.98+o,q,z+1.0),STEEL,rot=(0,s*.8,0),bev=0)
        if k!=1: m.box((.42,.014,.30),(o,y+(-.055 if k==0 else .055),z+h-.12),STEEL,bev=0); m.box((.42,.014,.22),(o,y+(-.055 if k==0 else .055),z+.12),STEEL,bev=0)
    for i in range(7): r,q=divmod(i,4); m.box((3.3-.12*(i%3),.13,.12),(.05*(i%3-1),-.84+q*.145+r*.07,.21+r*.125),WOODS[i%4],bev=.012,sub=0)
    for x in(-.95,.95):
        m.tube([(x,-.93,.14),(x,-.93,.42),(x,-.33,.42),(x,-.33,.14)],[.024]*4,'cloth:c9b27a',n=5); m.tube([(x*.9,-.22,.98),(x*.9,.66,1.0)],[.024]*2,'cloth:c9b27a',n=5); rod(m,(x*1.25,.9,.12),(x*1.0,.60,1.05),.045,OAK,6)
    for i in range(4):
        m.box((1.9,.03,.86),(.1*(i%2),.74+i*.045,.60),('paint:a24a36','paint:9a5540')[i%2],rot=(-.08,0,.0),bev=0,sub=0)
    for i in range(11): m.cyl(.035,.86,(-.85+i*.17,.915,.60),'paint:a24a36',rot=(-.08,0,0),n=5,bev=0,sub=0)
def blast_plate(m):
    S='metal:6f787e'
    for s in(-1,1):
        m.box((.14,1.36,.14),(s*1.15,0,.07),IRON,bev=.012,sub=0); rod(m,(s*1.15,.58,.10),(s*1.15,.10,1.62),.05,IRON,6); m.box((.10,.10,.34),(s*1.15,-.46,.28),IRON,bev=.01)
    m.box((2.5,.12,.10),(0,.36,.19),IRON,bev=.01,sub=0)
    for k in range(3):
        y=-.30+k*.17; r=-.24; w=3.06-.14*k; h=1.86-.05*k; c=(0,y+.20,.15+h/2); ax=Euler((r,0,0)).to_matrix(); at=lambda x,z,d=-.05:tuple(V(c)+ax@V((x,d,z)))
        bm=bmesh.new(); q=.22; o=[(-w/2+q,-h/2),(w/2-q,-h/2),(w/2,-h/2+q),(w/2,h/2-q),(w/2-q,h/2),(-w/2+q,h/2),(-w/2,h/2-q),(-w/2,-h/2+q)]
        a=[bm.verts.new((x,-.045,z)) for x,z in o]; b=[bm.verts.new((x,.045,z)) for x,z in o]; bm.faces.new(a); bm.faces.new(b[::-1]); [bm.faces.new((a[i],b[i],b[(i+1)%8],a[(i+1)%8])) for i in range(8)]
        bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bmesh.ops.bevel(bm,geom=bm.edges[:],offset=.014,segments=1,affect='EDGES'); m.add(bm,S,True,Matrix.Translation(V(c))@ax.to_4x4())
        if k==0:
            R=(r,0,0)
            for s in(-1,1):
                m.box((.12,.05,h-.5),at(s*(w/2-.10),0),STEEL,rot=R,bev=.01,sub=0)
                for z in(-.6,-.2,.2,.6): m.cyl(.042,.05,at(s*(w/2-.10),z,-.085),IRON,rot=(PI/2+r,0,0),n=6,bev=.008)
            for z in(-h/2+.13,h/2-.13):
                m.box((w-.60,.02,.18),at(0,z,-.05),DARK,rot=R,bev=0,sub=0)
                for i in range(9): m.box((.09,.012,.17),at((i-4)*.27,z,-.062),YEL,rot=(Matrix.Rotation(r,3,'X')@Matrix.Rotation(.35,3,'Y')).to_euler(),bev=0,sub=0)
            m.box((.62,.03,.42),at(.0,.0,-.05),'glass:2b3a42',rot=R,bev=.01); 
            for a,b,w2,h2 in((0,.25,.78,.08),(0,-.25,.78,.08),(-.35,0,.08,.58),(.35,0,.08,.58)): m.box((w2,.07,h2),at(a,b,-.06),STEEL,rot=R,bev=.012)
            for x in(-1.0,1.0): m.tube([at(x-.14,.12,-.05),at(x-.14,.12,-.15),at(x+.14,.12,-.15),at(x+.14,.12,-.05)],[.022]*4,IRON,n=5)
            m.box((.5,.012,.3),at(-.95,-.32,-.049),RUST,rot=(r,.2,0),bev=0)
        for s in(-1,1): m.tube([at(s*.9,h/2-.02,0),at(s*.9,h/2+.09,0),at(s*.9+.14,h/2+.09,0),at(s*.9+.14,h/2-.02,0)],[.022]*4,IRON,n=5) if k==0 else None
    for s in(-1,1): m.tube([(s*.75,-.42,.55),(s*.75,.05,.42),(s*.75,.50,.60)],[.02]*3,'cloth:c9b27a',n=4)

def hut_armor(m):
    """3 级加固小屋：套在七排长的铁皮小屋外面。y 是游戏里车的 z。"""
    x0,F,B,T=1.045,-2.2,3.45,2.51
    for s in(-1,1):
        x=s*x0
        # 腰下一圈钢板，三块接起来，颜色不一样
        for (a,b,c) in((F+.02,-.62,STEEL),(-.58,1.66,'metal:747c80'),(1.70,B,STEEL)):
            m.box((.05,b-a,.40),(x,(a+b)/2,1.06),c,bev=.012,sub=0); k=max(2,round((b-a)/.42)); rivets(m,[(x+s*.03,a+.08+(b-a-.16)*i/k,1.06+t*.14) for i in range(k+1) for t in(-1,1)],mt=IRON)
        for i in range(5): m.box((.02,.10,.40),(x+s*.022,F+.24+i*.24,1.06),YEL,rot=(.5,0,0),bev=0)
        # 窗间的立柱和斜撑
        for y in(-.32,1.57):
            m.box((.05,.62,1.10),(x,y,1.86),'metal:747c80' if y>0 else STEEL,bev=.012,sub=0); rivets(m,[(x+s*.03,y+a*.25,1.86+b*.46) for a in(-1,1) for b in(-1,0,1)],mt=IRON)
            for t in(-1,1): m.box((.035,.07,1.15),(x+s*.035,y,1.86),IRON,rot=(t*.44,0,0),bev=.006,sub=0)
        # 窗上的铁栏
        for y in(-1.258,.625,2.508):
            for k in(-1,0,1): m.box((.025,.025,.74),(s*1.11,y+k*.21,1.84),IRON,bev=0)
            for z in(1.55,2.18): m.box((.10,.92,.045),(s*1.075,y,z),IRON,bev=.008,sub=0)
        for y in(F,B): m.box((.17,.17,T-.88),(s*.985,y,(T+.88)/2),STEEL,bev=.02,sub=0); rivets(m,[(s*1.08,y,1.1+k*.4) for k in range(4)],mt=IRON)
        m.box((.07,B-F+.3,.12),(s*1.13,(F+B)/2,T+.045),STEEL,bev=.012,sub=0)
        # 门两边和挡风窗两边的护板
        m.box((.42,.05,1.3),(s*.68,B+.06,1.60),STEEL,bev=.012,sub=0); rivets(m,[(s*(.68+a*.14),B+.095,1.6+b*.5) for a in(-1,1) for b in(-1,0,1)],mt=IRON,face='y')
        m.box((.10,.05,1.0),(s*.86,F-.10,1.78),STEEL,bev=.012,sub=0)
    for y in(F-.14,B+.15): m.box((2.32,.07,.12),(0,y,T+.045),STEEL,bev=.012,sub=0)
    for z in(1.52,1.76,2.0): m.box((1.7,.03,.03),(0,F-.13,z),IRON,bev=0,sub=0)
    for x in(-.42,.42): m.box((.03,.03,.86),(x,F-.145,1.78),IRON,bev=0)
    # 车头的防撞架
    y=-3.14
    for z in(.46,.98): rod(m,(-.92,y,z),(.92,y,z),.055,STEEL,8)
    for x in(-.90,-.34,.34,.90): rod(m,(x,y,.36),(x,y+(.06 if abs(x)>.5 else 0),1.10),.05,STEEL,8)
    m.box((1.02,.04,.42),(0,y+.02,.72),IRON,bev=.01); [m.box((.11,.02,.42),((i-2)*.21,y-.006,.72),YEL,rot=(0,.5,0),bev=0) for i in range(5)]
    for s in(-1,1): rod(m,(s*.62,y,.60),(s*.55,-2.45,.60),.045,IRON,6); m.cyl(.085,.08,(s*.62,y-.06,.80),STEEL,rot=(PI/2,0,0),n=10,bev=.012); m.cyl(.065,.03,(s*.62,y-.105,.80),LAMP,rot=(PI/2,0,0),n=10,bev=0)
def wreck_fire(m,bare=False):
    """报废消防车。bare 是车壳已经被切走，只剩底盘。"""
    P='paint:9c4334'; D=-.62; B=4.12; W=2.90; back=-1.96
    for s in(-1,1): m.box((.16,7.3,.24),(s*.52,.25,.72),IRON,bev=.0,sub=0)
    for y in(-2.4,-.6,1.2,3.6): m.box((1.2,.12,.16),(0,y,.72),IRON,bev=0)
    for k,y in enumerate((D-2.65,1.55,2.80)):
        m.cyl(.09,2.4,(0,y,.52),IRON,rot=(0,PI/2,0),n=8,bev=0)
        for s in(-1,1): tyre(m,s*(1.38 if k else 1.27),y,.56,rim=RUST,flat=(k+(s>0))%2==0,n=10)
    if not bare:
        n=len(m.parts); c=list(CABS['fire']); cab('',*c,m=m,P=P,LAMP='plain:8f8a78',fine=False)
        for o in m.parts[n:]: o.location.y+=D
        bpy.context.view_layer.update()
        prof(m,[(back,.62),(back,2.72),(B,2.72),(B,.62)],W,P,bev=.05,seg=1,sub=0)
        m.box((W+.06,B-back,.12),(0,(B+back)/2,2.74),STEEL,bev=.012,sub=0); m.box((W+.05,B-back,.14),(0,(B+back)/2,.68),IRON,bev=.012,sub=0)
        for s in(-1,1):
            x=s*W/2; m.box((.03,B-back-.05,.17),(x+s*.004,(B+back)/2,1.62),'paint:d8cdb4',bev=0,sub=0)
            for i in range(3):
                y=back+.30+1.02*i+.72 if i else back+.62; w=.92 if i else .98; y=(back+.62,back+1.75,back+4.9)[i]; op=(i==1 and s>0)
                m.box((.05,w,.72),(x-s*.012,y,1.14),DARK,bev=0,sub=0)
                if op:
                    for r in(.27,.17,.08): m.cyl(r,.05,(x+s*(.03+.02*(.3-r)),y,1.12),('cloth:c9b27a','cloth:a8453a')[r>.1 and r<.2],rot=(0,PI/2,0),n=12,bev=.01)
                else:
                    for j in range(5): m.box((.03,w-.06,.12),(x+s*.012,y,.86+j*.14),STEEL if (i+j)%4 else RUST,bev=0,sub=0)
                m.box((.05,.92,.60),(x-s*.012,(back+.7,back+1.95,back+3.2)[i],2.14),DARK,bev=0,sub=0); m.box((.05,.82,.50),(x-s*.004,(back+.7,back+1.95,back+3.2)[i],2.14),'glass:1d2a33',bev=0,sub=0)
            for y,z,w,h in((back+3.6,1.25,.7,.34),(back+4.7,2.2,.9,.5),(back+.4,2.5,.5,.2)): m.box((.018,w,h),(x+s*.004,y,z),RUST,rot=(.15*s,0,0),bev=0)
            for q in(.12,.42): m.box((.05,4.6,.07),(s*(W/2-.12)-s*q*.0-(s*(q-.12)),.9,2.92),STEEL,bev=0,sub=0) if s>0 else None
            for y in(1.55,2.80): m.box((.05,1.2,.66),(x-s*.0,y,.62),DARK,bev=0); fender(m,x+s*.02,y,.64,P,w=.12,n=5)
        for i in range(10): m.box((.32,.05,.05),(W/2-.27,-1.2+i*.46,2.92),STEEL,bev=0)
        m.box((1.4,.34,.08),(0,D-2.35,2.98),IRON,bev=.015); m.box((.5,.28,.17),(.40,D-2.35,3.03),'glass:2f5f9a',bev=.03); m.box((.24,.26,.10),(-.46,D-2.35,3.0),'glass:7a2418',bev=.02)
        for i in range(3): m.cyl(.44-.13*i,.10+.02*i,(-.3,B+.04,1.42),('cloth:a89468','cloth:8a4038')[i%2],rot=(PI/2,0,0),n=14,bev=.01)
        for i in range(6): m.box((.36,.05,.05),(1.0,B+.08,.8+i*.32),STEEL,bev=0)
        for q in(.82,1.18): m.box((.05,.05,2.0),(q,B+.08,1.65),STEEL,bev=0,sub=0)
        for x,y,r in((-.7,1.2,.5),(.2,3.2,.6),(-.3,-1.0,.4)): m.ball(r,(x,y,2.78),'leaf:5b6f35',sc=(1,1.3,.14),n=2)
        m.box((.5,.018,.34),(-.75,D-3.60,1.50),RUST,rot=(-.05,.2,0),bev=0); m.box((W+.02,.20,.20),(0,B,.62),STEEL,bev=.03)
    else:
        m.box((1.0,1.3,.7),(0,-2.75,1.10),'metal:4c5a52',bev=.06,seg=1); m.box((.64,1.1,.24),(0,-2.75,1.52),RUST,bev=.04)
        for i in range(4): m.tube([(.48,-3.2+i*.3,1.2),(.64,-3.2+i*.3,1.2),(.68,-3.15+i*.3,1.0)],[.05]*3,RUST,n=6)
        m.box((1.3,.12,.80),(0,-3.62,1.18),STEEL,bev=.02); m.box((1.16,.04,.66),(0,-3.69,1.18),DARK,bev=0); [m.box((1.16,.03,.03),(0,-3.72,.92+i*.13),IRON,bev=0) for i in range(5)]
        m.cyl(.07,3.4,(0,-.35,.70),STEEL,rot=(PI/2,0,0),n=8,bev=0); m.cyl(.30,1.1,(.95,-.55,.72),STEEL,rot=(PI/2,0,0),n=12,bev=.04); m.box((.46,.9,.44),(-.95,-.6,.72),IRON,bev=.03)
        m.box((W,.26,.22),(0,-4.06,.66),MET,bev=.05); m.box((2.5,1.5,.06),(0,-1.25,.88),RUST,bev=0,sub=0)
        for s in(-1,1):
            m.box((.56,.52,.16),(s*.55,-1.35,1.12),'cloth:3a3230',bev=.05); m.box((.56,.14,.62),(s*.55,-1.08,1.45),'cloth:3a3230',rot=(-.15,0,0),bev=.05); m.box((.4,.4,.2),(s*.55,-1.35,.98),IRON,bev=0)
            # 切口：参差不齐的立柱茬子，切边发亮
            for k,y in enumerate((-1.95,-.4,.6,3.4,4.0)): h=.22+.13*((k*5+(s>0)*3)%4); m.box((.09,.13,h),(s*1.36,y,.86+h/2),P,rot=(0,0,.1),bev=0); m.box((.10,.14,.03),(s*1.36,y,.87+h),'metal:d9c6a0',rot=(.25,0,.1),bev=0)
            m.box((.10,6.1,.12),(s*1.36,1.05,.84),IRON,bev=0,sub=0)
        for y in(-.35,.55,3.5,4.0): m.box((2.7,.12,.10),(0,y,.84),IRON,bev=0,sub=0)
        rod(m,(-.55,-2.05,1.0),(-.55,-1.82,1.55),.03,IRON,6); m.tube([(-.55+math.cos(t)*.24,-1.80+math.sin(t)*.10,1.58+math.sin(t)*.2) for t in [i*PI/6 for i in range(13)]],[.022]*13,RUB,n=5)
        m.box((1.1,.8,.03),(.6,1.7,.92),P,rot=(.05,.08,.4),bev=0); m.box((W,.20,.20),(0,B,.62),STEEL,bev=.03)
ALL=dict(tow_cart=tow_cart,tow_load=tow_load,tow_cabin=cabin,tow_armor=tow_armor,old_trailer=lambda m:cabin(m,True,.45),cooler=cooler,big_gen=big_gen,roof_kit=roof_kit,blast_plate=blast_plate,hut_armor=hut_armor,wreck_fire=wreck_fire,wreck_fire_bare=lambda m:wreck_fire(m,True))
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in sys.argv[2:] or ALL: m=Model(n); ALL[n](m); m.export(OUT+n+'.glb',rays=28,low=.5,cull=True) # 大块平面的角常压在立柱里，不留底就整面发黑
