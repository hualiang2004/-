"""自己开的车：骨架车、铁皮小屋、面包车、消防车，还有加盖的楼层。
用法：python rides.py <输出目录> [名字…]
车厢有长有短，所以拆成车头、一节节车身和车尾，游戏里由 scripts/art/ride_models.gd 按长度拼起来。
每件都是正面朝 -Y，Y 就是游戏里车的 Z；车身和车尾的 Y 从 0 往后数，车头的 Y 是车里的真坐标。"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from vehicles import *
COAL='lacquer:2c3036'; IRON='metal:43474d'; STEEL='metal:8d9499'; CHROME='chrome:c4c9cc'; TINT='lacquer:tint'; INK='plain:17181b'; GLASS='glass:16232c'; SHINE='glass:3f5f6e'
WARM='glass:f0b45a'; WHITE='lacquer:ece4d2'; YEL='lacquer:f0a91e'; HOT='glow:fff0c8'; AMBER='glow:ff9a1c'; TAIL='glow:e0301e'; COOL='glow:9fe6ff'; OAK='wood:4f3626'; WOODS=('wood:a06f42','wood:8f6038','wood:ad7b4b','wood:845734')
def rod(m,a,b,r,mt,n=6): m.tube([a,b],[r,r],mt,n=n)
def skin(m,right,y0,y1,mt,bev=.05,lean=None,cap=False,seg=2,sub=.8):
    """沿 Y 拉的一段车壳。right 是右半边的轮廓 (x,z)，从下往上写，左边照镜子；lean(z) 是前端往后让多少；cap 把前端封上。"""
    pts=right+[(-x,z) for x,z in right[::-1]]; bm=bmesh.new()
    a=[bm.verts.new((x,y0+(lean(z) if lean else 0),z)) for x,z in pts]; b=[bm.verts.new((x,y1,z)) for x,z in pts]
    along=[]
    for i in range(len(pts)-1): bm.faces.new((a[i],a[i+1],b[i+1],b[i]))
    if cap: bm.faces.new(a)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    es=[e for e in bm.edges if len(e.link_faces)==2]
    if bev: bmesh.ops.bevel(bm,geom=es,offset=bev,segments=seg,profile=.5,affect='EDGES')
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); cut(bm,sub)
    # 开口的壳子，法线统一朝外
    c=V((0,(y0+y1)/2,sum(z for _,z in pts)/len(pts)))
    f=max(bm.faces,key=lambda f:f.calc_area())
    if (f.calc_center_median()-c).dot(f.normal)<0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    return m.add(bm,mt,True)
def plate(m,s,at,size,mt,tilt=0,bev=.012,out=0):
    """贴在侧面的板：at 是 (x,y,z)，size 是 (厚,长,高)，tilt 是墙往里倒的角度。"""
    x,y,z=at; m.box(size,(s*(x+out*math.cos(tilt)),y,z+out*math.sin(tilt)),mt,rot=(0,-s*tilt,0),bev=bev,sub=0)
def shine(m,s,at,wide,tall,tilt,off):
    """玻璃上斜着的一道反光。"""
    x,y,z=at; w=wide*.16
    for k,q in((-.12,w),(.10,w*.4)):
        bm=bmesh.new(); h=tall/2*.96
        vs=[bm.verts.new((s*(x+off-math.tan(tilt)*dz),y+k*wide+dy-dz*.35,z+dz)) for dy,dz in((-q/2,-h),(q/2,-h),(q/2,h),(-q/2,h))]
        f=bm.faces.new(vs); f.normal_update()
        if f.normal.x*s<0: f.normal_flip()
        m.add(bm,SHINE,False)
def lamp(m,x,y,z,r,mt=HOT,rim=CHROME,deep=.10):
    m.cyl(r*1.2,deep,(x,y+deep*.3,z),rim,rot=(PI/2,0,0),n=14,bev=.015); m.cyl(r,.03,(x,y-deep*.25,z),mt,rot=(PI/2,0,0),n=14,bev=.01)
    m.box((r*2.1,.02,.022),(x,y-deep*.25-.02,z),rim,bev=0)
def bolts(m,pts,mt=STEEL,r=.02):
    for p in pts: m.box((r*2,)*3,p,mt,rot=(.6,.6,0),bev=0)
def flames(m,s,x,y0,z,long,tall,mt,inner=None,tilt=0):
    """拉花：从车头往后飘的一片火苗，几条尖舌头。"""
    for colour,k,off in((mt,1.0,.0),(inner,.58,.004)):
        if not colour: continue
        bm=bmesh.new(); f0=[]
        up=[(0,-.5),(0,.5),(.34,.42),(.62,.66),(.50,.26),(.80,.30),(1.0,.52),(.84,.08),(.72,.0),(.92,-.16),(.66,-.18),(.52,-.12),(.60,-.40),(.30,-.34)]
        cy,cz=.12,0
        vs=[bm.verts.new((s*(x+off),y0+(cy+(a-cy)*k if k<1 else a)*long,z+(b*k)*tall)) for a,b in up]
        f=bm.faces.new(vs); f.normal_update()
        if f.normal.x*s<0: f.normal_flip()
        bmesh.ops.triangulate(bm,faces=bm.faces[:]); m.add(bm,colour,False)
def teeth(m,y,z,wide,n,tall,mt=WHITE,up=False):
    for i in range(n):
        x=((i+.5)/n-.5)*wide; w=wide/n*.5; h=tall*(1.0 if 0<i<n-1 else .7); t=1 if up else -1
        m.cyl(w*1.05,h,(x,y,z+t*h/2),mt,rot=(0 if up else PI,0,0),r2=.006,n=4,bev=0)
def v8(m,y,z,s=1.0):
    """露在外面的发动机：两排气缸盖、增压器和三个进气口。"""
    m.box((.56*s,.78*s,.40*s),(0,y,z),IRON,bev=.05); m.box((.24*s,.60*s,.16*s),(0,y,z+.26*s),IRON,bev=.03)
    for q in(-1,1):
        m.box((.22*s,.74*s,.15*s),(q*.25*s,y,z+.22*s),TINT,rot=(0,q*.7,0),bev=.03)
        for i in range(4): yy=y+(i-1.5)*.17*s; m.tube([(q*.30*s,yy,z+.08*s),(q*.44*s,yy+.03,z+.05*s),(q*.50*s,yy+.12*s,z-.12*s)],[.038*s]*3,CHROME,n=6)
        m.tube([(q*.50*s,y-.2*s,z-.12*s),(q*.50*s,y+.62*s,z-.16*s)],[.05*s]*2,CHROME,n=8)
    m.box((.32*s,.56*s,.20*s),(0,y,z+.44*s),CHROME,bev=.04)
    for i in range(5): m.box((.335*s,.03,.05*s),(0,y+(i-2)*.11*s,z+.44*s),IRON,bev=0)
    m.box((.38*s,.50*s,.13*s),(0,y,z+.60*s),TINT,bev=.03)
    for i in(-1,0,1): m.cyl(.055*s,.05*s,(i*.115*s,y-.25*s,z+.61*s),INK,rot=(PI/2,0,0),n=10,bev=0)
    m.cyl(.15*s,.06*s,(0,y-.42*s,z+.40*s),CHROME,rot=(PI/2,0,0),n=14,bev=.01); m.cyl(.17*s,.06*s,(0,y-.42*s,z+.02),CHROME,rot=(PI/2,0,0),n=14,bev=.01)
    m.box((.05*s,.05*s,.40*s),(.14*s,y-.43*s,z+.20*s),INK,bev=0); m.box((.05*s,.05*s,.40*s),(-.14*s,y-.43*s,z+.20*s),INK,bev=0)
# ---- 轮子和加装的东西 ----
def rig_wheel(m):
    """半径 0.5、宽 0.44 的越野胎，轮圈跟着车漆。"""
    R=(0,PI/2,0); w=.40; n=15
    m.cyl(.455,w,(0,0,0),RUB,rot=R,n=16,bev=.06)
    for i in range(n):
        for t in(-1,1):
            a=(i+(.5 if t>0 else 0))*2*PI/n; m.box((w*.56,.115,.075),(t*w*.265,math.cos(a)*.462,math.sin(a)*.462),RUB,rot=(a+PI/2,0,t*.0),bev=.012,sub=0)
    for t in(1,):
        m.cyl(.315,.05,(t*w*.5,0,0),IRON,rot=R,n=16,bev=.015); m.cyl(.275,.055,(t*w*.505,0,0),INK,rot=R,n=16,bev=0)
        for i in range(6): a=i*PI/3; m.box((.05,.12,.20),(t*w*.53,math.cos(a)*.17,math.sin(a)*.17),TINT,rot=(a-PI/2,0,0),bev=.015,sub=0)
        for i in range(12): a=(i+.5)*PI/6; m.box((.03,.03,.03),(t*w*.565,math.cos(a)*.295,math.sin(a)*.295),CHROME,rot=(a,0,0),bev=0)
        m.cyl(.095,.10,(t*w*.55,0,0),CHROME,rot=R,n=10,bev=.02)
    # 轮毂上一圈尖刺，中间一根长的。
    for k in range(6):
        a=k*PI/3+PI/6; y,z=math.cos(a)*.20,math.sin(a)*.20; m.cyl(.034,.13,(.255,y,z),STEEL,rot=R,r2=.004,n=5,bev=0)
    m.cyl(.055,.24,(.30,0,0),CHROME,rot=R,r2=.005,n=6,bev=0)

def flare(m):
    """轮眉，罩住半径 1 的轮子；宽 0.34。"""
    pts=[(-1.16,-.34),(-1.10,.52),(-.66,1.10),(.66,1.10),(1.10,.52),(1.16,-.34)]
    for (y0,z0),(y1,z1) in zip(pts,pts[1:]):
        l=math.hypot(y1-y0,z1-z0); m.box((.34,l+.05,.07),(0,(y0+y1)/2,(z0+z1)/2),COAL,rot=(math.atan2(z1-z0,y1-y0),0,0),bev=.02,sub=0)
    for y,z in((-1.13,.1),(-.88,.86),(-.35,1.15),(.35,1.15),(.88,.86),(1.13,.1)): m.box((.05,.09,.09),(.17,y,z),STEEL,rot=(.5,0,0),bev=0)
def stack(m):
    """竖着的镀铬排气管，下面有护网。"""
    m.cyl(.075,2.0,(0,0,1.0),CHROME,n=12,bev=0); m.cyl(.115,1.0,(0,0,.78),STEEL,n=12,bev=.02)
    for i in range(7): m.cyl(.122,.035,(0,0,.36+i*.14),INK,n=12,bev=0)
    m.tube([(0,0,1.96),(0,.03,2.08),(0,.15,2.20)],[.08,.085,.09],CHROME,n=12); m.cyl(.07,.012,(0,.157,2.205),INK,rot=(-.9,0,0),n=10,bev=0)
    for z in(.3,1.26): m.box((.20,.05,.05),(-.08,0,z),IRON,bev=0)
def lamps(m):
    """车顶一排大灯，宽 1.7。"""
    rod(m,(-.85,.04,.07),(.85,.04,.07),.035,IRON); rod(m,(-.80,.10,.27),(.80,.10,.27),.025,IRON)
    for s in(-1,1): m.box((.05,.20,.30),(s*.80,.08,.13),IRON,bev=.01)
    for i in range(5): x=(i-2)*.325; m.box((.29,.12,.25),(x,.02,.17),COAL,bev=.03,sub=0); m.box((.235,.03,.19),(x,-.045,.17),HOT if i%2==0 else AMBER,bev=.02,sub=0); m.box((.24,.02,.018),(x,-.066,.17),INK,bev=0)
def bull(m):
    """防撞杠，宽 2.1：粗钢管、绞盘和两盏雾灯。"""
    for z in(.0,.36): m.tube([(-1.05,.30,z),(-.92,.02,z),(.92,.02,z),(1.05,.30,z)],[.055]*4,IRON,n=8)
    m.tube([(-.62,.02,.36),(-.50,-.02,.50),(.50,-.02,.50),(.62,.02,.36)],[.05]*4,IRON,n=8)
    for x in(-.62,-.22,.22,.62): rod(m,(x,.0,-.02),(x,.0,.38 if abs(x)>.5 else .50),.04,IRON)
    m.box((1.30,.10,.26),(0,.10,.0),COAL,bev=.03,sub=0); m.cyl(.085,.42,(0,.03,.0),CHROME,rot=(0,PI/2,0),n=12,bev=0); m.box((.12,.10,.10),(0,-.08,-.04),YEL,bev=.02)
    for i in range(4):
        for s in(-1,1): m.box((.075,.012,.27),(s*(.30+i*.105),.045,.0),YEL,rot=(0,s*.55,0),bev=0)
    for s in(-1,1): lamp(m,s*.40,-.08,.20,.10,AMBER)
def plough(m):
    """消防车前面的铲子，宽 3.1。中间往前尖，能把路上的东西推开。"""
    bm=bmesh.new(); rows=[]
    for x,y in((-1.55,.42),(-.8,.05),(0,-.30),(.8,.05),(1.55,.42)):
        k=1-abs(x)/1.55*.25; rows.append([bm.verts.new((x,y+dy,z)) for dy,z in((-.16,.10),(.02,.34),(.05,.62*k+.06),(-.04,.86*k+.06))])
    for a,b in zip(rows,rows[1:]):
        for i in range(3): bm.faces.new((a[i],b[i],b[i+1],a[i+1]))
    r=bmesh.ops.solidify(bm,geom=bm.faces[:],thickness=-.05); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,STEEL,False)
    # 黄黑警示条贴在铲面上，底边一排钢齿
    for s in(-1,1):
        for i in range(7):
            x=.12+i*.205; t=x/1.55; y=-.30+t*.72+.02-.055; k=1-t*.25
            bm=bmesh.new(); h0,h1=.36,.60*k+.05; vs=[bm.verts.new((s*(x+a),y+a*.465-.012,z)) for a,z in((0,h0),(.10,h0),(.20,h1),(.10,h1))]; f=bm.faces.new(vs); f.normal_update()
            if f.normal.y>0: f.normal_flip()
            m.add(bm,YEL if i%2==0 else INK,False)
        for i in range(5): x=.16+i*.32; y=-.30+x/1.55*.72; m.box((.12,.16,.10),(s*x,y-.18,.09),IRON,rot=(.3,0,s*.43),bev=.015,sub=0)
        rod(m,(s*.7,.10,.40),(s*.7,.75,.55),.06,IRON); rod(m,(s*1.2,.30,.66),(s*1.2,.80,.80),.04,CHROME)
def rack(m):
    """车顶边上的行李架，长 1 米；原点在车顶边线上，东西往 -X 放。"""
    rod(m,(0,0,.17),(0,1,.17),.028,IRON); [rod(m,(0,y,0),(0,y,.17),.022,IRON) for y in(.02,.5)]
def load_a(m):
    m.blob([((-.02,.12,.17),.16,(-.02,.88,.17),.16)],'cloth:5f6d48',vox=.03,tris=170); [m.cyl(.168,.05,(-.02,y,.17),'cloth:3b2a1e',rot=(PI/2,0,0),n=10,bev=0) for y in(.3,.7)]
    m.blob([((-.05,.2,.42),.11,(-.05,.8,.42),.11)],'cloth:b5553a',vox=.03,tris=120)
def load_b(m):
    for i,c in enumerate(('lacquer:9c2f22','lacquer:49603a')): m.box((.17,.32,.40),(0,.22+i*.38,.22),c,bev=.03,sub=0); m.box((.05,.20,.05),(0,.22+i*.38,.45),c,bev=0); m.box((.19,.05,.34),(0,.22+i*.38,.21),IRON,bev=0)
    m.box((.34,.22,.24),(-.05,.90,.14),'wood:8f6038',bev=.015,sub=0)
def flag(m):
    m.tube([(0,0,0),(0,.05,1.2),(0,.22,2.1)],[.014,.011,.007],IRON,n=5)
    bm=bmesh.new(); vs=[bm.verts.new(p) for p in((0,.10,1.62),(0,.21,2.06),(.05,.72,1.90),(-.03,1.0,1.82),(.03,.62,1.72))]; bm.faces.new(vs); q=bmesh.ops.duplicate(bm,geom=bm.faces[:])['geom']
    bmesh.ops.reverse_faces(bm,faces=[f for f in q if isinstance(f,bmesh.types.BMFace)]); bmesh.ops.triangulate(bm,faces=bm.faces[:]); m.add(bm,TINT,False)
# ---- 面包车 ----
class Van: h=1.23; z0=.45; w=1.62; zt=2.60; s=.09
class Fire: h=1.48; z0=.50; w=1.86; zt=2.90; s=.08
def side(k): return [(k.h-.05,k.z0),(k.h,k.z0+.16),(k.h,k.w),(k.h-k.s,k.zt-.30),(k.h-.30,k.zt)]
def slope(k): return math.atan2(k.s,k.zt-.30-k.w)
def wall(k): return (k.w+k.zt-.30)/2,(k.zt-.30-k.w)
def pane(m,k,y,wide,frac=.80,glass=GLASS,frame=INK,guard=False):
    zc,t=wall(k); a=slope(k); x=k.h-k.s/2
    for s in(-1,1):
        plate(m,s,(x,y,zc),(.07,wide+.10,t*frac+.10),frame,a,.02,.005); plate(m,s,(x,y,zc),(.05,wide,t*frac),glass,a,0,.028); shine(m,s,(x,y,zc),wide,t*frac,a,.057)
        if guard:
            for q in(-.22,.0,.22): rod(m,(s*(x+.075-math.tan(a)*q),y-wide/2,zc+q),(s*(x+.075-math.tan(a)*q),y+wide/2,zc+q),.013,IRON,4)
def van_bay(m):
    k=Van; skin(m,side(k),0,1,TINT); pane(m,k,.5,.80,guard=False)
    for s in(-1,1):
        m.box((.07,1.0,.34),(s*(k.h+.015),.5,k.z0+.17),COAL,bev=0,sub=0); bolts(m,[(s*(k.h+.055),y,k.z0+.27) for y in(.2,.8)])
        m.box((.02,1.0,.13),(s*(k.h+.004),.5,1.27),WHITE,bev=0,sub=0); m.box((.02,1.0,.04),(s*(k.h+.004),.5,1.16),WHITE,bev=0,sub=0)
        rod(m,(s*(k.h-k.s+.0),0,k.zt-.29),(s*(k.h-k.s),1,k.zt-.29),.028,COAL,6)
        m.box((.16,1.0,.05),(s*(k.h+.09),.5,k.z0+.02),IRON,bev=0,sub=0)
    for y in(.25,.75): m.box((k.h*2-.72,.09,.035),(0,y,k.zt+.005),TINT,bev=0,sub=0)
def tailend(m,k,trim=WHITE):
    """车尾一截，后墙是平的。Y 从 0 到 0.4。"""
    n=len(m.parts); skin(m,side(k),-.4,0,TINT,cap=True,bev=.07)
    for o in m.parts[n:]: o.data.transform(Matrix.Rotation(PI,4,'Z')) # 封口本来朝前，转过去朝后
    zc,t=wall(k); y=.4
    m.box((k.h*1.25,.05,t*.80),(0,y,zc),INK,bev=.02,sub=0); m.box((k.h*1.25-.12,.04,t*.80-.12),(0,y+.02,zc),GLASS,bev=0,sub=0); m.box((.05,.06,t*.8),(0,y+.02,zc),INK,bev=0)
    m.box((k.h*2+.02,.12,.32),(0,y-.03,k.z0+.16),COAL,bev=.03,sub=0); m.box((k.h*2-.1,.16,.10),(0,y+.06,k.z0+.06),STEEL,bev=.03,sub=0)
    for s in(-1,1):
        m.box((.20,.05,.46),(s*(k.h-.17),y+.01,k.w-.42),INK,bev=.02,sub=0); m.box((.14,.04,.24),(s*(k.h-.17),y+.03,k.w-.33),TAIL,bev=.015,sub=0); m.box((.14,.04,.09),(s*(k.h-.17),y+.03,k.w-.55),AMBER,bev=.01,sub=0)
        m.box((.07,.4,.34),(s*(k.h+.015),.2,k.z0+.17),COAL,bev=0,sub=0)
    m.box((k.h*2-.55,.02,.11),(0,y+.006,k.w-.10),trim,bev=0,sub=0)
    return y
def van_tail(m):
    k=Van; y=tailend(m,k); m.box((.02,.02,1.7),(0,y+.004,1.35),INK,bev=0); m.box((.20,.05,.05),(-.16,y+.04,1.10),CHROME,bev=.01); m.box((.52,.03,.15),(0,y+.02,.86),WHITE,bev=.01)
    for s in(-1,1): m.box((.02,.4,.13),(s*(k.h+.004),.2,1.27),WHITE,bev=0); m.box((.02,.4,.04),(s*(k.h+.004),.2,1.16),WHITE,bev=0)
def van_cab(m):
    """鲨鱼脸：黑色大嘴、两排牙、压低的眉毛和一排顶灯。"""
    k=Van; y1=-1.0
    prof(m,[(-3.02,.52),(-3.12,.78),(-3.12,1.38),(-3.02,1.52),(-2.74,1.62),(-2.42,2.36),(-2.20,2.56),(-1.95,2.60),(y1,2.60),(y1,.52)],k.h*2,TINT,bev=.09,top=.86,z0=1.62,z1=2.60,seg=3,sub=1.0)
    d=V((0,-.74,.32)).normalized() # 挡风玻璃朝外的方向
    a=math.atan2(.32,.74); mid=V((0,-2.58,1.99))
    m.box((1.98,.05,.70),mid+d*.012,INK,rot=(-a,0,0),bev=.02,sub=0); m.box((1.84,.05,.58),mid+d*.028,GLASS,rot=(-a,0,0),bev=0,sub=0); m.box((.05,.05,.60),mid+d*.045,INK,rot=(-a,0,0),bev=0)
    for x,w in((-.62,.16),(-.42,.06),(.36,.16)): m.box((w,.01,.58),mid+d*.056+V((x,0,0)),SHINE,rot=(-a,.34,0),bev=0,sub=0)
    m.box((2.10,.42,.06),(0,-2.60,2.44),COAL,rot=(.16,0,0),bev=.02,sub=0) # 遮阳檐
    for i in range(5): m.box((.13,.06,.05),((i-2)*.40,-2.80,2.43),AMBER,bev=.01,sub=0)
    # 脸
    m.box((1.86,.08,.56),(0,-3.11,1.00),INK,bev=.05,sub=0)
    for i in range(3): m.box((1.0,.04,.035),(0,-3.155,1.02+(i-1)*.13),IRON,bev=0,sub=0)
    teeth(m,-3.17,1.25,1.46,9,.19); teeth(m,-3.17,.75,1.46,9,.17,up=True)
    for s in(-1,1):
        lamp(m,s*.94,-3.13,1.02,.135); m.box((.44,.13,.10),(s*.92,-3.14,1.23),TINT,rot=(0,s*-.24,0),bev=.03,sub=0); m.box((.26,.05,.06),(s*.96,-3.15,.80),AMBER,bev=.01,sub=0)
        # 门窗、门缝、把手、后视镜
        t=(2.60-1.62); x=k.h-.075; tilt=math.atan2(k.h*.14,.98)
        plate(m,s,(x,-1.80,2.02),(.07,.92,.62),INK,tilt,.02,.0); plate(m,s,(x,-1.80,2.02),(.05,.80,.50),GLASS,tilt,0,.022); shine(m,s,(x,-1.80,2.02),.8,.5,tilt,.052)
        for y in(-2.34,-1.24): m.box((.012,.018,.90),(s*(k.h+.001),y,1.18),INK,bev=0)
        m.box((.04,.18,.05),(s*(k.h+.015),-1.40,1.46),CHROME,bev=.01); m.box((.02,1.3,.13),(s*(k.h+.004),-1.65,1.27),WHITE,bev=0,sub=0); m.box((.02,1.3,.04),(s*(k.h+.004),-1.65,1.16),WHITE,bev=0,sub=0)
        rod(m,(s*(k.h-.06),-2.46,1.76),(s*(k.h+.20),-2.62,1.86),.022,IRON,5); m.box((.09,.09,.36),(s*(k.h+.23),-2.64,1.94),COAL,bev=.03,sub=0); m.box((.07,.02,.30),(s*(k.h+.23),-2.595,1.94),SHINE,bev=0)
        m.box((.10,.62,.30),(s*(k.h+.02),-1.30,.60),COAL,bev=.02,sub=0); m.box((.24,.80,.05),(s*(k.h+.10),-1.38,.48),IRON,bev=.01,sub=0)
    skin(m,side(k),y1-.05,y1,COAL,cap=True,bev=.03) # 和车身接缝的一圈框
    # 右边的涉水喉
    m.tube([(-k.h-.02,-2.52,1.30),(-k.h-.08,-2.52,1.62),(-k.h+.03,-2.28,2.50),(-k.h+.05,-2.24,2.74)],[.055]*4,COAL,n=8); m.box((.15,.20,.16),(-k.h+.05,-2.27,2.80),COAL,bev=.03,sub=0)
    for y in(-1.75,-1.30): m.box((1.55,.09,.035),(0,y,2.605),TINT,bev=0,sub=0)
# ---- 消防车 ----
def fire_bay(m):
    k=Fire; skin(m,side(k),0,1,TINT); pane(m,k,.5,.78,.74,guard=True)
    for s in(-1,1):
        m.box((.05,.86,.80),(s*(k.h-.005),.5,1.10),INK,bev=.02,sub=0)
        for i in range(6): m.box((.05,.78,.105),(s*(k.h+.008),.5,.78+i*.125),STEEL,rot=(0,s*.16,0),bev=0,sub=0)
        m.box((.05,.30,.05),(s*(k.h+.045),.5,.72),YEL,bev=.01,sub=0)
        m.box((.02,1.0,.14),(s*(k.h+.004),.5,1.70),WHITE,bev=0,sub=0); m.box((.02,1.0,.035),(s*(k.h+.004),.5,1.585),YEL,bev=0,sub=0)
        m.box((.08,1.0,.14),(s*(k.h+.02),.5,k.z0+.08),COAL,bev=0,sub=0); m.box((.18,1.0,.05),(s*(k.h+.09),.5,k.z0+.02),STEEL,bev=0,sub=0)
        rod(m,(s*(k.h-k.s),0,k.zt-.29),(s*(k.h-k.s),1,k.zt-.29),.032,CHROME,6)
    for y in(.25,.75): m.box((k.h*2-.72,.09,.035),(0,y,k.zt+.005),TINT,bev=0,sub=0)
def fire_tail(m):
    k=Fire; y=tailend(m,k)
    for s in(-1,1): # 黄红斜纹
        for i in range(4): m.box((.13,.012,.62),(s*(.24+i*.22),y+.008,1.14),YEL,rot=(0,s*.6,0),bev=0,sub=0)
        m.box((.02,.4,.14),(s*(k.h+.004),.2,1.70),WHITE,bev=0); m.box((.02,.4,.035),(s*(k.h+.004),.2,1.585),YEL,bev=0)
def fire_cab(m):
    """方头重卡：镀铬大格栅、三联大灯、铁网护窗。"""
    k=Fire; y1=-1.34
    prof(m,[(-3.40,.60),(-3.52,.90),(-3.52,1.72),(-3.44,1.84),(-3.34,1.90),(-3.12,2.66),(-2.92,2.86),(-2.7,2.90),(y1,2.90),(y1,.60)],k.h*2,TINT,bev=.10,top=.92,z0=1.9,z1=2.9,seg=3,sub=1.1)
    d=V((0,-.76,.22)).normalized(); a=math.atan2(.22,.76); mid=V((0,-3.23,2.28))
    m.box((2.56,.05,.74),mid+d*.012,INK,rot=(-a,0,0),bev=.02,sub=0)
    for s in(-1,1): m.box((1.18,.05,.62),mid+d*.028+V((s*.62,0,0)),GLASS,rot=(-a,0,0),bev=0,sub=0); [m.box((w,.01,.62),mid+d*.056+V((s*.62+x,0,0)),SHINE,rot=(-a,.30,0),bev=0,sub=0) for x,w in((-.16,.18),(.06,.07))]
    for i in range(4): p=mid+d*.12+V((0,0,-.24+i*.16)); m.box((2.60,.025,.03),p-V((0,(-.24+i*.16)*-.22/.76*1,0)),IRON,bev=0,sub=0)
    m.box((2.62,.44,.07),(0,-3.30,2.72),COAL,rot=(.14,0,0),bev=.02,sub=0)
    for i in range(7): m.box((.14,.06,.055),((i-3)*.37,-3.52,2.71),AMBER,bev=.01,sub=0)
    skin(m,side(k),y1-.05,y1,COAL,cap=True,bev=.03)
    m.box((1.50,.08,.86),(0,-3.52,1.28),CHROME,bev=.05,sub=0); m.box((1.34,.05,.72),(0,-3.555,1.28),INK,bev=0,sub=0)
    for i in range(9): m.box((.05,.05,.70),((i-4)*.148,-3.58,1.28),CHROME,bev=0,sub=0)
    m.box((1.36,.07,.09),(0,-3.60,1.28),TINT,bev=.01,sub=0); m.box((2.7,.02,.10),(0,-3.535,1.80),WHITE,bev=0,sub=0)
    for s in(-1,1):
        m.box((.48,.07,.74),(s*1.10,-3.52,1.22),COAL,bev=.04,sub=0); lamp(m,s*1.10,-3.56,1.40,.135); lamp(m,s*1.10,-3.56,1.06,.10,AMBER); m.box((.44,.10,.07),(s*1.10,-3.56,1.62),COAL,rot=(0,s*-.16,0),bev=.02,sub=0)
        x=k.h-.045; tilt=math.atan2(k.h*.08,1.0)
        plate(m,s,(x,-2.42,2.34),(.07,1.12,.66),INK,tilt,.02,.0); plate(m,s,(x,-2.42,2.34),(.05,1.0,.54),GLASS,tilt,0,.022); shine(m,s,(x,-2.42,2.34),1.0,.54,tilt,.052)
        for y in(-3.04,-1.76): m.box((.012,.018,1.05),(s*(k.h+.001),y,1.36),INK,bev=0)
        m.box((.04,.20,.05),(s*(k.h+.015),-1.95,1.62),CHROME,bev=.01); m.box((.02,2.0,.14),(s*(k.h+.004),-2.36,1.74),WHITE,bev=0,sub=0); m.box((.02,2.0,.035),(s*(k.h+.004),-2.36,1.625),YEL,bev=0,sub=0)
        for z in(2.10,2.52): rod(m,(s*(k.h-.08),-3.10,z),(s*(k.h+.26),-3.30,z),.024,CHROME,5)
        m.box((.10,.12,.56),(s*(k.h+.28),-3.31,2.31),COAL,bev=.03,sub=0); m.box((.08,.02,.48),(s*(k.h+.28),-3.245,2.31),SHINE,bev=0)
        for i in range(2): m.box((.26,.62,.05),(s*(k.h+.04+.05*(1-i)),-1.68,.46+i*.34),STEEL,bev=.01,sub=0)
        m.box((.06,.60,.60),(s*(k.h+.01),-1.68,.72),COAL,bev=.01,sub=0)
        # 顶上的号角
        m.cyl(.05,.52,(s*.95,-2.62,3.02),CHROME,rot=(PI/2,0,0),n=10,r2=.03,bev=0); m.cyl(.09,.10,(s*.95,-2.92,3.02),CHROME,rot=(PI/2,0,0),n=12,r2=.055,bev=0)
# ---- 铁皮小屋 ----
class Hut: h=.98; z0=.44; w=1.28; zt=2.50
def hut_bay(m):
    k=Hut; m.box((k.h*2-.04,1,k.zt-k.w),(0,.5,(k.w+k.zt)/2),OAK,bev=0,sub=0)
    n=5; st=(k.zt-.10-k.w)/n
    for s in(-1,1):
        for i in range(n): m.box((.07+.012*(i*7%3),1.0,st-.014),(s*(k.h-.015),.5,k.w+st*(i+.5)),WOODS[(i+(s>0))%4],bev=0,sub=0)
        # 下半截是刷了车漆的铁皮，铆在骨架上，往外张一点
        m.box((.06,1.0,k.w-k.z0),(s*(k.h+.02),.5,(k.w+k.z0)/2),TINT,rot=(0,s*-.05,0),bev=0,sub=0); m.box((.09,1.0,.09),(s*(k.h+.02),.5,k.w+.01),IRON,bev=0,sub=0); m.box((.10,1.0,.16),(s*(k.h+.03),.5,k.z0+.06),COAL,bev=0,sub=0)
        m.box((.02,1.0,.06),(s*(k.h+.053),.5,1.12),WHITE,bev=0,sub=0)
        m.box((.13,.10,k.zt-k.z0),(s*(k.h+.02),.0,(k.zt+k.z0)/2),IRON,bev=.015,sub=0); bolts(m,[(s*(k.h+.09),.0,z) for z in(.75,1.1,1.6,2.1)])
        m.box((.08,.74,.70),(s*(k.h+.02),.52,1.86),IRON,bev=.02,sub=0); m.box((.05,.60,.56),(s*(k.h+.045),.52,1.86),WARM,bev=0,sub=0); m.box((.03,.04,.56),(s*(k.h+.066),.52,1.86),IRON,bev=0); m.box((.03,.60,.035),(s*(k.h+.066),.52,1.86),IRON,bev=0)
        m.box((.34,.80,.035),(s*(k.h+.18),.52,2.27),TINT,rot=(0,s*.42,0),bev=.008,sub=0); rod(m,(s*(k.h+.04),.18,1.98),(s*(k.h+.30),.18,2.20),.014,IRON,4); rod(m,(s*(k.h+.04),.86,1.98),(s*(k.h+.30),.86,2.20),.014,IRON,4)
    hut_roof(m,0,1)
def hut_roof(m,a,b):
    k=Hut; m.box((k.h*2+.22,b-a,.07),(0,(a+b)/2,k.zt+.0),IRON,bev=0,sub=0)
    n=round((b-a)/.125); [m.box((k.h*2+.14,.075,.035),(0,a+(i+.5)*(b-a)/n,k.zt+.05),COAL,bev=0,sub=0) for i in range(n)]
def hut_tail(m):
    k=Hut; y=.14; m.box((k.h*2+.05,y,k.zt-k.z0),(0,y/2,(k.zt+k.z0)/2),OAK,bev=0,sub=0)
    for s in(-1,1):
        m.box((.16,.18,k.zt-k.z0),(s*(k.h+.01),y-.02,(k.zt+k.z0)/2),IRON,bev=.02,sub=0); m.box((.56,.05,.72),(s*.68,y+.02,.86),TINT,bev=.01,sub=0); bolts(m,[(s*x,y+.05,z) for x in(.46,.88) for z in(.56,1.16)])
        for i in range(4): m.box((.52,.05,.27),(s*.68,y+.005+.01*(i%2),1.40+i*.29),WOODS[(i+(s>0))%4],bev=0,sub=0)
        m.box((.16,.07,.30),(s*.86,y+.06,.92),INK,bev=.02,sub=0); m.box((.11,.04,.15),(s*.86,y+.095,.97),TAIL,bev=.01); m.box((.11,.04,.07),(s*.86,y+.095,.83),AMBER,bev=0)
    m.box((.84,.07,1.86),(0,y+.02,1.42),IRON,bev=.02,sub=0); m.box((.70,.06,1.72),(0,y+.045,1.42),TINT,bev=.015,sub=0); m.box((.42,.05,.44),(0,y+.06,1.88),IRON,bev=.01,sub=0); m.box((.34,.05,.36),(0,y+.07,1.88),WARM,bev=0)
    m.box((.52,.02,.10),(0,y+.078,1.36),WHITE,bev=0); m.box((.06,.08,.20),(.26,y+.09,1.22),CHROME,bev=.01)
    m.box((1.9,.16,.14),(0,y+.10,.44),STEEL,bev=.04,sub=0); m.box((.80,.30,.05),(0,y+.22,.36),IRON,bev=.01,sub=0); hut_roof(m,0,.24)
def hut_cab(m):
    """热血改装车头：露在外面的八缸机、火焰拉花的翼子板、大圆灯。"""
    k=Hut; y1=-2.2
    v8(m,-2.62,.92,1.05)
    for s in(-1,1):
        m.box((.12,1.3,.16),(s*.42,-2.60,.50),IRON,bev=.02,sub=0)
        # 翼子板：盖着前轮，前面收圆
        # 前轮归 ride_models 放，这里只留外形
        pts=[(-3.12,.62),(-3.10,.96),(-2.92,1.20),(-2.56,1.30),(-2.08,1.28),(-2.08,.98),(-2.50,1.10),(-2.84,1.02),(-2.98,.82),(-3.0,.62)]
        prof(m,pts,.42,TINT,bev=.03,x=s*.86,seg=2,sub=0)
        lamp(m,s*.62,-3.04,.98,.155); m.box((.05,.10,.26),(s*.62,-2.96,.78),IRON,bev=0)
        flames(m,s,1.074,-3.0,1.10,.92,.20,YEL,'lacquer:d8431c')
        # 侧排，四根合一根
        m.tube([(s*.52,-2.30,.72),(s*.98,-2.12,.58),(s*1.12,-1.9,.50),(s*1.12,-.75,.50)],[.05,.06,.07,.075],CHROME,n=8); m.cyl(.058,.02,(s*1.12,-.735,.50),INK,rot=(PI/2,0,0),n=8,bev=0)
        for i in range(5): m.box((.17,.05,.17),(s*1.12,-1.75+i*.17,.50),INK,bev=0,sub=0)
    # 散热格栅，像盾牌
    prof(m,[(-3.12,.50),(-3.16,1.18),(-3.08,1.30),(-2.99,1.30),(-2.99,.50)],.74,CHROME,bev=.04,seg=2,sub=0); m.box((.58,.05,.62),(0,-3.15,.84),INK,rot=(.06,0,0),bev=0,sub=0)
    for i in range(6): m.box((.035,.04,.62),((i-2.5)*.095,-3.175,.84),CHROME,rot=(.06,0,0),bev=0)
    # 前墙：两块斜玻璃，铁框，遮阳檐
    m.box((k.h*2+.06,.12,.52),(0,y1+.0,1.22),TINT,bev=.03,sub=0); m.box((k.h*2+.02,.10,1.06),(0,y1+.03,1.96),IRON,rot=(-.08,0,0),bev=.03,sub=0)
    for s in(-1,1): m.box((.84,.05,.72),(s*.46,y1-.035,1.90),GLASS,rot=(-.08,0,0),bev=0,sub=0); [m.box((w,.01,.72),(s*.46+x,y1-.066,1.90),SHINE,rot=(-.08,.32,0),bev=0,sub=0) for x,w in((-.10,.15),(.08,.05))]; m.box((.13,.14,k.zt-.95),(s*(k.h+.02),y1+.02,(k.zt+.95)/2),IRON,bev=.02,sub=0)
    m.box((k.h*2+.24,.46,.05),(0,y1-.18,2.44),TINT,rot=(.18,0,0),bev=.015,sub=0)
    for i in range(3): m.box((.12,.05,.05),((i-1)*.62,y1-.40,2.39),AMBER,bev=0)
def hut_plate(m):
    """加固小屋的钢板，盖在一节车身的下半截，长 1 米。"""
    k=Hut
    for s in(-1,1):
        m.box((.05,.86,.62),(s*(k.h+.075),.52,.86),STEEL,rot=(0,s*-.05,0),bev=.015,sub=0); bolts(m,[(s*(k.h+.115),y,z) for y in(.16,.88) for z in(.62,1.10)],IRON,.026)
        for i in range(4): m.box((.012,.09,.40),(s*(k.h+.107),.26+i*.17,.86),YEL if i%2==0 else INK,rot=(.5,0,0),bev=0,sub=0)
        for y in(.22,.82): rod(m,(s*(k.h+.10),y,1.52),(s*(k.h+.10),y,2.20),.018,IRON,5)
        for z in(1.70,1.98): rod(m,(s*(k.h+.10),.18,z),(s*(k.h+.10),.86,z),.018,IRON,5)
# ---- 加盖的楼层，半宽 1.23、高 2.16 ----
class Loft: h=1.23; H=2.16
def loft_side(): k=Loft; return [(k.h-.10,0),(k.h,.16),(k.h,1.62),(k.h-.10,k.H-.24),(k.h-.30,k.H)]
def loft_bay(m):
    k=Loft; skin(m,loft_side(),0,1,COAL)
    for s in(-1,1):
        m.box((.03,1.0,.10),(s*(k.h+.004),.5,.40),TINT,bev=0,sub=0)
        # 斜着的一道车漆色
        bm=bmesh.new(); vs=[bm.verts.new((s*(k.h+.008),y,z)) for y,z in((.02,.46),(.30,.46),(.62,.72),(.34,.72))]; f=bm.faces.new(vs); f.normal_update()
        if f.normal.x*s<0: f.normal_flip()
        m.add(bm,TINT,False)
        m.box((.07,.84,.80),(s*k.h,.5,1.16),INK,bev=.025,sub=0); m.box((.05,.72,.68),(s*(k.h+.025),.5,1.16),WARM,bev=0,sub=0); m.box((.03,.04,.68),(s*(k.h+.05),.5,1.16),INK,bev=0); m.box((.03,.72,.04),(s*(k.h+.05),.5,1.30),INK,bev=0)
        m.box((.36,.90,.04),(s*(k.h+.17),.5,1.72),TINT,rot=(0,s*.34,0),bev=.01,sub=0)
        m.tube([(s*(k.h-.02),0,.02),(s*(k.h+.07),0,.20),(s*(k.h+.07),0,1.66),(s*(k.h-.06),0,k.H-.20),(s*(k.h-.28),0,k.H+.03)],[.045]*5,IRON,n=6)
    for y in(.3,.7): m.box((k.h*2-.72,.08,.03),(0,y,k.H+.005),IRON,bev=0,sub=0)
def loft_nose(m):
    """楼上的前脸，往前探的大玻璃，下面一条冷光。Y 从 0 到 0.9。"""
    k=Loft; r=.34; lean=lambda z:r*(1-z/k.H); skin(m,loft_side(),0,.9,COAL,lean=lean,cap=True,bev=.07)
    a=math.atan2(r,k.H)
    def on(z,o): return V((0,lean(z)-o*math.cos(a),z-o*math.sin(a)))
    m.box((k.h*2-.34,.06,.98),on(1.28,.0),INK,rot=(a,0,0),bev=.03,sub=0)
    for s in(-1,1): m.box((.94,.05,.84),on(1.28,.022)+V((s*.50,0,0)),GLASS,rot=(a,0,0),bev=0,sub=0); [m.box((w,.01,.84),on(1.28,.05)+V((s*.50+x,0,0)),SHINE,rot=(a,.34,0),bev=0,sub=0) for x,w in((-.14,.17),(.06,.06))]
    m.box((k.h*2-.40,.05,.05),on(.66,.02),COOL,rot=(a,0,0),bev=0,sub=0); m.box((k.h*2-.30,.04,.14),on(.48,.01),TINT,rot=(a,0,0),bev=0,sub=0)
    m.box((k.h*2-.30,.50,.06),(0,-.12,k.H-.14),TINT,rot=(.12,0,0),bev=.02,sub=0)
    for s in(-1,1):
        m.box((.03,.9,.10),(s*(k.h+.004),.60,.40),TINT,bev=0,sub=0); m.tube([(s*(k.h-.02),.36,.02),(s*(k.h+.06),.33,.20),(s*(k.h+.06),.10,1.62),(s*(k.h-.08),.03,k.H-.22)],[.045]*4,IRON,n=6)
        m.box((.07,.48,.62),(s*k.h,.56,1.20),INK,bev=.02,sub=0); m.box((.05,.38,.52),(s*(k.h+.022),.56,1.20),GLASS,bev=0,sub=0)
def loft_tail(m):
    """楼上的后墙。Y 从 0 到 0.4，右边挂梯子。"""
    k=Loft; n=len(m.parts); skin(m,loft_side(),-.4,0,COAL,cap=True,bev=.07)
    for o in m.parts[n:]: o.data.transform(Matrix.Rotation(PI,4,'Z'))
    y=.4; m.box((1.10,.06,.80),(.30,y,1.20),INK,bev=.03,sub=0); m.box((.98,.05,.68),(.30,y+.02,1.20),WARM,bev=0,sub=0); m.box((.05,.05,.68),(.30,y+.035,1.20),INK,bev=0)
    m.box((k.h*2-.3,.03,.10),(0,y+.004,.40),TINT,bev=0,sub=0)
    for x in(-.96,-.56): rod(m,(x,y+.09,-.1),(x,y+.09,k.H+.08),.024,YEL,6)
    for i in range(8): rod(m,(-.96,y+.09,.06+i*.28),(-.56,y+.09,.06+i*.28),.018,YEL,5)
    for s in(-1,1): m.box((.09,.05,.30),(s*(k.h-.12),y+.01,1.66),TAIL,bev=.01,sub=0); m.box((.03,.4,.10),(s*(k.h+.004),.2,.40),TINT,bev=0,sub=0)
# ---- 骨架车 ----
def buggy_frame(m):
    """沙滩车的架子：两根大梁、整圈防滚架、前后杠和一排灯。"""
    for s in(-1,1):
        m.tube([(s*.46,-2.62,.56),(s*.46,-1.4,.50),(s*.46,1.9,.50),(s*.42,2.25,.66)],[.065]*4,IRON,n=8)
        m.tube([(s*.66,-1.18,.52),(s*.68,-1.02,1.02),(s*.56,-.46,1.92),(s*.54,.66,2.02),(s*.58,1.02,1.40),(s*.48,2.10,.72)],[.05]*6,TINT,n=8)
        m.tube([(s*.66,-1.10,.98),(s*.66,.70,.98)],[.04]*2,TINT,n=8); rod(m,(s*.60,.66,.52),(s*.54,.66,2.0),.05,TINT,8); rod(m,(s*.66,-.15,.52),(s*.66,-.15,.98),.035,TINT,6)
        rod(m,(s*.46,-1.4,.52),(s*.67,-1.15,.55),.045,IRON,6); rod(m,(s*.46,.66,.52),(s*.62,.66,.55),.045,IRON,6)
        # 前后轮的叉臂和避震
        for y in(-2.10,1.60): rod(m,(s*.44,y-.16,.48),(s*.80,y,.44),.032,IRON,6); rod(m,(s*.44,y+.16,.48),(s*.80,y,.44),.032,IRON,6); rod(m,(s*.70,y,.46),(s*.48,y,.92),.045,YEL,8)
        lamp(m,s*.40,-2.76,.86,.135); rod(m,(s*.40,-2.70,.56),(s*.40,-2.70,.80),.025,IRON,5)
        # 捡来的铁皮当翼子板
        m.box((.32,.80,.04),(s*.90,-2.12,.98),TINT,rot=(0,0,0),bev=.012,sub=0); m.box((.32,.36,.04),(s*.90,-2.62,.84),TINT,rot=(.72,0,0),bev=.012,sub=0); m.box((.32,.34,.04),(s*.90,-1.62,.86),TINT,rot=(-.72,0,0),bev=.012,sub=0)
        m.box((.05,1.5,.34),(s*.68,-.30,.74),TINT,bev=.015,sub=0); flames(m,s,.710,-1.0,.74,1.0,.24,WHITE)
    for a,z in((-.46,1.92),(.66,2.02)): rod(m,(-.55,a,z),(.55,a,z),.05,TINT,8)
    rod(m,(-.55,-.46,1.92),(.54,.66,2.02),.03,TINT,6); rod(m,(.55,-.46,1.92),(-.54,.66,2.02),.03,TINT,6)
    for y in(-2.5,-1.45,-.3,.85,1.95): m.box((.92,.10,.09),(0,y,.50),IRON,bev=0,sub=0)
    for y in(-2.10,1.60): rod(m,(-.80,y,.44),(.80,y,.44),.05,IRON,8)
    for i in range(6): m.box((1.16,.27,.05),(0,-1.05+i*.29,.59),WOODS[i%4],bev=.008,sub=0)
    m.tube([(-.74,-2.60,.50),(-.60,-2.84,.54),(.60,-2.84,.54),(.74,-2.60,.50)],[.055]*4,IRON,n=8); m.tube([(-.42,-2.82,.54),(-.32,-2.86,.98),(.32,-2.86,.98),(.42,-2.82,.54)],[.04]*4,IRON,n=8)
    for i in range(4): x=(i-1.5)*.25; m.box((.21,.10,.17),(x,-.52,2.06),COAL,bev=.02,sub=0); m.box((.165,.02,.125),(x,-.575,2.06),HOT if i in(0,3) else AMBER,bev=0)
    # 车尾的货架和两只油桶
    m.box((1.0,.62,.05),(0,1.98,1.02),IRON,bev=.01,sub=0); [m.box((.18,.34,.40),(s*.36,2.02,1.25),c,bev=.03,sub=0) for s,c in((-1,'lacquer:9c2f22'),(1,'lacquer:49603a'))]
def buggy_engine(m): v8(m,-2.06,.82,.95); rod(m,(0,-1.6,.52),(0,1.5,.48),.05,CHROME,8)
def buggy_seat(m):
    m.box((.58,.52,.10),(.30,.12,.72),COAL,bev=.03,sub=0); m.box((.50,.50,.15),(.30,.10,.82),TINT,bev=.06,seg=2,sub=0); m.box((.50,.17,.74),(.30,.42,1.16),TINT,rot=(-.17,0,0),bev=.06,seg=2,sub=0); m.box((.34,.15,.20),(.30,.50,1.62),COAL,rot=(-.17,0,0),bev=.05,seg=2,sub=0)
    for s in(-1,1): m.box((.10,.46,.22),(.30+s*.26,.12,.88),COAL,bev=.03,sub=0); m.box((.09,.14,.60),(.30+s*.26,.38,1.14),COAL,rot=(-.17,0,0),bev=.03,sub=0); m.box((.05,.02,.62),(.30+s*.11,.325,1.16),YEL,rot=(-.17,0,0),bev=0,sub=0)
ALL=dict(cab_van=van_cab,cab_van_bay=van_bay,cab_van_tail=van_tail,cab_fire=fire_cab,cab_fire_bay=fire_bay,cab_fire_tail=fire_tail,cab_hut=hut_cab,cab_hut_bay=hut_bay,cab_hut_tail=hut_tail,cab_hut_plate=hut_plate,
cab_loft_bay=loft_bay,cab_loft_nose=loft_nose,cab_loft_tail=loft_tail,rig_wheel=rig_wheel,rig_flare=flare,cab_stack=stack,cab_lamps=lamps,cab_bull=bull,cab_plough=plough,rig_rack=rack,rig_load_a=load_a,rig_load_b=load_b,cab_flag=flag,
cab_buggy=buggy_frame,cab_buggy_engine=buggy_engine,cab_buggy_seat=buggy_seat)
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in sys.argv[2:] or ALL:
        m=Model(n); ALL[n](m); lifted=n.startswith('rig_') or n in('cab_stack','cab_lamps','cab_bull','cab_flag') or 'loft' in n
        m.export(OUT+n+'.glb',rays=28,ground=not lifted,weigh=True)
