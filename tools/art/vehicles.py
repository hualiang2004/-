"""车头、车轮和报废车。车头的 y 就是游戏里车的 z，宽高对应 Catalog.BODIES。
用法：python vehicles.py <输出目录>"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from sculpt import *
OUT=(sys.argv[1] if len(sys.argv)>1 else '.')+'/'; PI=math.pi
DARK='rubber:26272b'; MET='metal:a9a59c'; GLASS='glass:1d2a33'; LAMP='glow:fff0c8'; RUB='rubber:232224'; CREAM='paint:e8dcc2'
def prof(m,pts,w,mt,bev=.05,top=None,z0=None,z1=None,x=0,sub=.7,seg=2):
    """侧面轮廓(y,z)沿 x 拉伸；top<1 时往上收窄（车窗部分）。"""
    bm=bmesh.new(); a=[bm.verts.new((-w/2,y,z)) for y,z in pts]; b=[bm.verts.new((w/2,y,z)) for y,z in pts]
    bm.faces.new(a); bm.faces.new(b[::-1]); n=len(pts)
    for i in range(n): bm.faces.new((a[i],b[i],b[(i+1)%n],a[(i+1)%n]))
    if top:
        for v in bm.verts: v.co.x*=1-(1-top)*max(0,min(1,(v.co.z-z0)/(z1-z0)))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=seg,profile=.6,affect='EDGES'); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); cut(bm,sub)
    return m.add(bm,mt,True,Matrix.Translation(V((x,0,0))))
def wheel(m,x,y,r=.34,w=.24,rim=MET,z=None,lugs=0,n=16):
    R=(0,PI/2,0); s=1 if x>0 else -1; z=r if z is None else z
    m.cyl(r,w,(x,y,z),RUB,rot=R,n=n,bev=.045); m.cyl(r*.62,w+.012,(x,y,z),rim,rot=R,n=n-2,bev=.02); m.cyl(r*.46,.03,(x+s*w*.5,y,z),DARK,rot=R,n=n-4,bev=.0)
    m.cyl(r*.2,.05,(x+s*w*.52,y,z),rim,rot=R,n=8,bev=.012)
    for i in range(5): a=i*2*PI/5; m.box((.042,r*.5,.06),(x+s*w*.5,y+math.cos(a)*r*.3,z+math.sin(a)*r*.3),rim,rot=(a,0,0),bev=0)
    for i in range(lugs): a=i*2*PI/lugs; m.box((w*.86,.06,.03),(x,y+math.cos(a)*r*.995,z+math.sin(a)*r*.995),RUB,rot=(a+PI/2,0,0),bev=0)
def arch(m,x,y,r,mt,z=.34,deep=.03):
    s=1 if x>0 else -1
    m.tube([(x+s*.02,y+math.cos(t)*r,z+math.sin(t)*r) for t in [i*PI/9-.12 for i in range(0,11)]],[.045]*11,mt,n=5,flat=1.2); m.cyl(r*.97,.10,(x-s*deep,y,z),DARK,rot=(0,PI/2,0),n=16,bev=0)
def far_wreck(name,pick=False):
    """20 米外换上的报废车，900 面以内。外形尺寸、颜色和 wreck 一样，只留远处看得出来的东西。"""
    m=Model(name); W=1.74; P='paint:tint'; far=dict(seg=1,sub=0)
    if not pick:
        prof(m,[(-2.12,.30),(-2.16,.62),(-2.02,.76),(-.85,.88),(1.25,.90),(2.08,.84),(2.14,.55),(2.08,.30)],W,P,bev=.06,**far)
        prof(m,[(-.98,.84),(-.28,1.36),(.95,1.37),(1.62,.86)],W*.93,GLASS,bev=.02,top=.80,z0=.85,z1=1.37,**far); m.box((W*.735,1.22,.075),(0,.33,1.375),P,bev=0)
        posts=[((-1.0,.85),(-.28,1.36)),((.36,.86),(.36,1.37)),((1.66,.86),(.96,1.37))]; tail=2.14
        m.box((.5,.5,.012),(.35,-1.4,.829),'metal:8d4f2f',rot=(Matrix.Rotation(.1022,3,'X')@Matrix.Rotation(.3,3,'Z')).to_euler(),bev=0); m.box((.6,.02,.35),(-.45,-.62,1.12),'cloth:cfc4a6',rot=(-.95,0,.1),bev=0)
    else:
        prof(m,[(-2.35,.40),(-2.38,.80),(-2.24,.94),(-1.05,1.02),(.55,1.02),(.55,.40)],W,P,bev=.06,**far)
        prof(m,[(-1.12,.98),(-.52,1.56),(.42,1.57),(.52,.98)],W*.92,GLASS,bev=.02,top=.82,z0=1.0,z1=1.57,**far); m.box((W*.75,.98,.08),(0,-.06,1.575),P,bev=0)
        posts=[((-1.14,1.0),(-.52,1.56)),((.53,1.0),(.42,1.57))]; tail=2.36
        for s in(-1,1): m.box((.12,1.8,.58),(s*(W/2-.06),1.45,.71),P,bev=0); m.box((.13,1.8,.035),(s*(W/2-.06),1.45,1.01),DARK,bev=0)
        m.box((W-.1,1.8,.08),(0,1.45,.56),DARK,bev=0); m.box((W-.14,.09,.5),(0,2.33,.74),P,bev=0)
        m.box((.5,.44,.34),(.32,1.1,.77),'wood:a8703f',bev=0); m.cyl(.2,.5,(-.36,1.0,.85),CREAM,n=7,bev=0)
    k,tp=(.93,.80) if not pick else (.92,.82)
    fr=-2.14 if not pick else -2.37; zb=.36 if not pick else .5; zl=.62 if not pick else .78
    for y in(fr-.02,tail+.02): m.box((W+.05,.15,.17),(0,y,zb),MET,bev=0)
    m.box((W*.60,.05,.19),(0,fr+.005,zl),DARK,bev=0); m.box((W*.58,.03,.05),(0,fr-.025,zl),MET,bev=0)
    for s in(-1,1):
        for (y0,z0),(y1,z1) in posts: m.tube([(s*W/2*k*1.005,y0,z0),(s*W/2*k*(tp+.012),y1,z1)],[.036,.036],P,n=4)
        m.box((.22,.07,.17),(s*W*.40,fr-.018,zl),'plain:d8d2bc',bev=0); m.box((.26,.05,.13),(s*W*.40,tail+.005,zl+.03),'paint:8f241c',bev=0)
        my,mz=(-.78,.99) if not pick else (-.92,1.14); m.box((.16,.09,.12),(s*(W/2+.09),my,mz),P,bev=0)
        for y in((-1.36,1.36) if not pick else(-1.55,1.45)):
            R=(0,PI/2,0); x=s*(W/2-.10)
            m.tube([(s*W/2+s*.02,y+math.cos(t)*.42,.34+math.sin(t)*.42) for t in [i*PI/4 for i in range(5)]],[.045]*5,P,n=4,flat=1.2); m.cyl(.4284,.10,(s*(W/2-.046),y,.34),DARK,rot=R,n=10,bev=0)
            m.cyl(.34,.24,(x,y,.34),RUB,rot=R,n=10,bev=0); m.cyl(.19,.03,(x+s*.115,y,.34),'metal:77746d',rot=R,n=8,bev=0)
    m.box((W*.85,3.6,.2),(0,0,.32),DARK,bev=0); m.export(OUT+name+'.glb',rays=28,cull=True)
def wreck(name,pick=False):
    m=Model(name); W=1.74; P='paint:tint'
    if not pick:
        prof(m,[(-2.12,.30),(-2.16,.62),(-2.02,.76),(-.85,.88),(1.25,.90),(2.08,.84),(2.14,.55),(2.08,.30)],W,P,bev=.07)
        prof(m,[(-.98,.84),(-.28,1.36),(.95,1.37),(1.62,.86)],W*.93,GLASS,bev=.03,top=.80,z0=.85,z1=1.37,seg=1); m.box((W*.735,1.22,.075),(0,.33,1.375),P,bev=.03)
        posts=[((-1.0,.85),(-.28,1.36)),((.36,.86),(.36,1.37)),((1.66,.86),(.96,1.37))]; tail=2.14
        m.box((.5,.5,.012),(.35,-1.4,.829),'metal:8d4f2f',rot=(Matrix.Rotation(.1022,3,'X')@Matrix.Rotation(.3,3,'Z')).to_euler(),bev=0); m.box((.6,.02,.35),(-.45,-.62,1.12),'cloth:cfc4a6',rot=(-.95,0,.1),bev=0)
    else:
        prof(m,[(-2.35,.40),(-2.38,.80),(-2.24,.94),(-1.05,1.02),(.55,1.02),(.55,.40)],W,P,bev=.07)
        prof(m,[(-1.12,.98),(-.52,1.56),(.42,1.57),(.52,.98)],W*.92,GLASS,bev=.03,top=.82,z0=1.0,z1=1.57,seg=1); m.box((W*.75,.98,.08),(0,-.06,1.575),P,bev=.03)
        posts=[((-1.14,1.0),(-.52,1.56)),((.53,1.0),(.42,1.57))]
        for s in(-1,1): prof(m,[(.56,.42),(.56,1.0),(2.34,.98),(2.36,.42)],.12,P,bev=.04,x=s*(W/2-.06),seg=1); m.box((.13,1.8,.035),(s*(W/2-.06),1.45,1.01),DARK,bev=.01)
        m.box((W-.1,1.8,.08),(0,1.45,.56),DARK,bev=0); m.box((W-.14,.09,.5),(0,2.33,.74),P,bev=.03); m.box((W-.1,.08,.47),(0,.62,.77),P,bev=.03)
        m.box((.5,.44,.34),(.32,1.1,.77),'wood:a8703f',bev=.02); m.cyl(.2,.5,(-.36,1.0,.85),CREAM,bev=.02); tail=2.36
    k,tp=(.93,.80) if not pick else (.92,.82)
    for s in(-1,1):
        for (y0,z0),(y1,z1) in posts: m.tube([(s*W/2*k*1.005,y0,z0),(s*W/2*k*(tp+.012),y1,z1)],[.034,.034],P,n=5)
    fr=-2.14 if not pick else -2.37; zb=.36 if not pick else .5; zl=.62 if not pick else .78
    for y in(fr-.02,tail+.02): m.box((W+.05,.15,.17),(0,y,zb),MET,bev=.045)
    m.box((W*.60,.05,.19),(0,fr+.005,zl),DARK,bev=.0)
    for i in range(3): m.box((W*.58,.03,.02),(0,fr-.025,zl-.05+i*.05),MET,bev=0)
    for s in(-1,1):
        m.box((.27,.07,.19),(s*W*.40,fr,zl),MET,bev=.03); m.cyl(.078,.04,(s*W*.40,fr-.035,zl),'plain:d8d2bc',rot=(PI/2,0,0),n=10,bev=.012); m.box((.26,.05,.13),(s*W*.40,tail+.005,zl+.03),'paint:8f241c',bev=.02)
        for yy in ((-.32,.42),(.42,1.22)) if not pick else ((-.95,.45),):
            zd=.62 if not pick else .74; m.box((.012,.014,.5),(s*(W/2+.002),yy[1],zd),DARK,bev=0); m.box((.03,.15,.035),(s*(W/2+.016),yy[1]-.14,zd+.17),MET,bev=.01)
        my,mz=(-.78,.99) if not pick else (-.92,1.14)
        m.box((.16,.09,.12),(s*(W/2+.09),my,mz),P,bev=.03); m.tube([(s*(W/2-.07),my+.01,mz-.15),(s*(W/2+.05),my,mz-.02)],[.02,.016],DARK,n=4) # 后视镜的支架
        for y in((-1.36,1.36) if not pick else(-1.55,1.45)): arch(m,s*W/2,y,.42,P,deep=.046); wheel(m,s*(W/2-.10),y)
    m.box((W*.85,3.6,.2),(0,0,.32),DARK,bev=0); m.export(OUT+name+'.glb',rays=28)
def tag(m,body,z):
    """车牌，贴着车头这个高度的斜面。"""
    (y0,z0),(y1,z1)=next((a,b) for a,b in zip(body,body[1:]) if a[1]<=z<=b[1])
    m.box((.62,.03,.12),(0,y0+(y1-y0)*(z-z0)/(z1-z0)-.008,z),CREAM,rot=(-math.atan2(y1-y0,z1-z0),0,0),bev=.012)
def cab(name,W,body,screen,side,seam,wheel_y,r,lamp,grille,bumper,roof,stripe=None,m=None,P='paint:tint',LAMP=LAMP,fine=True):
    whole=m is None; m=m or Model(name); zt=max(z for _,z in body); fr=min(y for y,_ in body)
    prof(m,body,W,P,bev=.11,top=.94,z0=1.2,z1=zt,seg=3 if fine else 2,sub=.6 if fine else 1.4)
    (y0,z0),(y1,z1)=screen; d=.07
    prof(m,[(y0-d,z0),(y1-d,z1),(y1+.05,z1),(y0+.05,z0)],W*.84,GLASS,bev=.02,top=.95,z0=z0,z1=z1,seg=1)
    # 挡风玻璃四周的胶条和雨刮
    n=V((0,-(z1-z0),(y1-y0))).normalized(); front=-n.y*d; seal=n*(front-.014); wipe=n*(front+.008)
    for s in(-1,1):
        m.tube([V((s*W*.422,y0,z0-.02))+seal,V((s*W*.402,y1,z1+.02))+seal],[.038,.038],P,n=5); m.tube([V((s*W*.22-.16,y0,z0+.02))+wipe,V((s*W*.22+.2,y0+(y1-y0)*.5,z0+(z1-z0)*.5))+wipe],[.014,.009],DARK,n=4)
        X=s*(W/2-.012); prof(m,side,.05,GLASS,bev=.012,x=X-s*.03,seg=1)
        ys=[p[0] for p in side]; zs=[p[1] for p in side]; dz=min(zs)
        m.tube([(X-s*.005,y,z) for y,z in side+[side[0]]],[.022]*(len(side)+1),DARK,n=4)
        m.box((.014,.016,dz-body[0][1]-.25),(s*W/2,max(ys)+.05,(dz+body[0][1])/2+.12),DARK,bev=0); m.box((.05,.18,.05),(s*(W/2+.008),max(ys)-.12,dz-.16),MET,bev=.012)
        m.tube([(s*(W/2-.04),min(ys)+.1,dz+.12),(s*(W/2+.17),min(ys)-.05,dz+.2),(s*(W/2+.17),min(ys)-.05,dz+.34)],[.016]*3,DARK,n=4); m.box((.17,.06,.32),(s*(W/2+.17),min(ys)-.06,dz+.38),DARK,bev=.03)
        ly,lz,lr=lamp; m.cyl(lr*1.28,.07,(s*(W/2-.27),ly,lz),MET,rot=(PI/2,0,0),n=14,bev=.012); m.cyl(lr,.05,(s*(W/2-.27),ly-.03,lz),LAMP,rot=(PI/2,0,0),n=14,bev=.02); m.box((.14,.05,.09),(s*(W/2-.10),ly+.01,lz),'glow:ee8a1c',bev=.02)
        arch(m,s*W/2,wheel_y,r+.09,P,z=r)
    gy,gz,gw,gh=grille; m.box((gw,.06,gh),(0,gy+.01,gz),DARK,bev=.0)
    k=max(3,round(gh/.055))
    for i in range(k): m.box((gw*.96,.03,.022),(0,gy-.025,gz-gh/2+(i+.5)*gh/k),MET,bev=0)
    bz=bumper; m.box((W+.10,.20,.24),(0,fr-.04,bz),MET,bev=.05,seg=2)
    for i in range(7): m.box((.10,.012,.25),((i-3)*W*.145,fr-.145,bz),'paint:f0b429',rot=(0,.6,0),bev=0)
    m.box((W*.88,roof[1]-roof[0],.10),(0,(roof[0]+roof[1])/2,zt+.02),CREAM,bev=.045,seg=2); tag(m,body,gz+gh/2+.11)
    if stripe: 
        for s in(-1,1): m.box((.02,seam-fr-.12,stripe[1]),(s*(W/2+.002),(seam+fr)/2+.06,stripe[0]),CREAM,bev=0)
    m.box((W-.1,seam-fr-.3,.2),(0,(seam+fr)/2+.1,body[0][1]+.02),DARK,bev=0)
    if whole: m.export(OUT+name+'.glb',rays=36)
CABS=dict(
taxi=(1.96,[(-2.95,.40),(-2.98,.86),(-2.86,1.05),(-2.40,1.20),(-2.12,2.32),(-1.94,2.46),(-.74,2.50),(-.74,.40)],((-2.39,1.27),(-2.17,2.16)),[(-2.12,1.30),(-1.94,2.14),(-1.08,2.14),(-1.08,1.30)],-.74,-2.10,.38,(-2.985,.80,.105),(-2.985,.80,.86,.22),.50,(-2.02,-.80)),
van=(2.46,[(-3.04,.48),(-3.10,.98),(-3.02,1.42),(-2.68,2.36),(-2.44,2.58),(-1.0,2.62),(-1.0,.48)],((-2.99,1.50),(-2.73,2.24)),[(-2.72,1.56),(-2.50,2.26),(-1.42,2.26),(-1.42,1.56)],-1.0,-2.20,.44,(-3.10,.98,.13),(-3.09,.98,1.1,.24),.55,(-2.5,-1.05),(1.36,.10)),
fire=(2.96,[(-3.50,.55),(-3.56,1.20),(-3.52,1.62),(-3.32,2.66),(-3.10,2.86),(-1.34,2.90),(-1.34,.55)],((-3.52,1.72),(-3.36,2.56)),[(-3.24,1.76),(-3.10,2.54),(-1.95,2.54),(-1.95,1.76)],-1.34,-2.65,.56,(-3.555,1.16,.15),(-3.55,1.16,1.5,.36),.66,(-3.1,-1.4),(1.56,.16)))
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n,c in CABS.items(): cab('cab_'+n,*c)
    m=Model('wheel'); wheel(m,.0001,0,r=.5,w=.32,z=0,lugs=16); m.export(OUT+'wheel.glb',rays=24,ground=False)
    wreck('sedan'); wreck('pickup',True); far_wreck('sedan_far'); far_wreck('pickup_far',True)
