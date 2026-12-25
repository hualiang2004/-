"""小推车的轮子、路边的报废车和校车。自己开的车在 rides.py；cab 只剩工地那辆消防车壳还在用。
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
SHINE='glass:41616f'; TRIM='rubber:1d1e21'
def loft(m,secs,mt,bev=.035,seg=2,sub=1.2):
    """一节节截面连起来的车身。每节是 (y, 半宽, 底, 腰, 顶)，腰最宽，往上往下都收一点。"""
    bm=bmesh.new(); rings=[]
    for y,w,b,z,t in secs:
        half=[(w-.07,b),(w,b+.12),(w+.015,z),(w-.09,t)]; rings.append([bm.verts.new((x,y,h)) for x,h in half+[(-x,h) for x,h in half[::-1]]])
    n=len(rings[0])
    for p,q in zip(rings,rings[1:]):
        for i in range(n): bm.faces.new((p[i],p[(i+1)%n],q[(i+1)%n],q[i]))
    bm.faces.new(rings[0]); bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    if bev: bmesh.ops.bevel(bm,geom=[e for e in bm.edges if e.calc_face_angle(0)>.35],offset=bev,segments=seg,profile=.5,affect='EDGES')
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); cut(bm,sub); return m.add(bm,mt,True)
def leaf(m,pts,mt,out):
    """贴一片平的东西，pts 是一圈空间坐标，正面朝 out。"""
    bm=bmesh.new(); f=bm.faces.new([bm.verts.new(p) for p in pts]); f.normal_update()
    if f.normal.dot(V(out))<0: f.normal_flip()
    bmesh.ops.triangulate(bm,faces=bm.faces[:]); m.add(bm,mt,False)
def wreck(name,pick=False,fine=True):
    """路边的报废车：方头方脑的老轿车和皮卡，漆褪了，轮胎瘪了一只。fine 为假是 20 米外换上的简模。"""
    m=Model(name); W=.87; P='paint:tint'; seg,sub,n=(2,1.2,12 if pick else 14) if fine else (1,0,8); bev=.04 if fine else 0
    if not pick:
        secs=[(-2.14,.78,.36,.60,.74),(-2.02,.85,.31,.66,.82),(-1.05,W,.28,.72,.91),(1.30,W,.28,.74,.95),(2.02,.85,.31,.70,.91),(2.14,.79,.37,.64,.84)]
        base,roof=[(-1.08,.90),(1.60,.94)],[(-.36,1.38),(1.06,1.39)]; k,tp=.92,.80; posts=(.30,); fr,tail,zl,zb=-2.14,2.14,.64,.42; axle=(-1.38,1.36)
    else:
        secs=[(-2.37,.80,.44,.74,.90),(-2.24,.86,.38,.80,.98),(-1.15,W,.36,.88,1.05),(.56,W,.36,.90,1.06)]
        base,roof=[(-1.18,1.04),(.52,1.05)],[(-.56,1.58),(.40,1.59)]; k,tp=.93,.83; posts=(); fr,tail,zl,zb=-2.37,2.36,.80,.52; axle=(-1.56,1.45)
    loft(m,secs,P,bev,seg,sub); (b0,zb0),(b1,zb1)=base; (r0,zr0),(r1,zr1)=roof; G=W*2*k
    prof(m,[(b0,zb0-.06),(r0,zr0),(r1,zr1),(b1,zb1-.06)],G,GLASS,bev=.02 if fine else .0001,top=tp,z0=zb0-.06,z1=zr1,seg=1,sub=0)
    prof(m,[(r0-.10,zr0-.01),(r0+.02,zr0+.06),(r1-.02,zr1+.06),(r1+.10,zr1-.01)],G*tp+.05,P,bev=.025 if fine else .0001,seg=seg,sub=0)
    xb,xt=G/2,G/2*tp
    def at(s,y,z,o=.0): t=(z-zb0)/(zr0-zb0); return V((s*(xb+(xt-xb)*t+o),y,z))
    for s in(-1,1):
        for (y0,z0),(y1,z1) in [((b0,zb0-.02),(r0,zr0+.02)),((b1,zb1-.02),(r1,zr1+.02))]+[((q,zb0-.02),(q-.02,zr0+.02)) for q in posts]: m.tube([at(s,y0,z0,-.005),at(s,y1,z1,-.005)],[.042,.042],P,n=6 if fine else 4)
        # 玻璃上斜着的反光
        for q,w in ((-.42,.16),(-.20,.05),(.62,.14)) if not pick else ((-.36,.16),(-.14,.05)):
            leaf(m,[at(s,q-.10,zb0+.06,.012),at(s,q-.10+w,zb0+.06,.012),at(s,q+.14+w,zr0-.06,.012),at(s,q+.14,zr0-.06,.012)],SHINE,(s,0,.3))
    for q,w in((-.42,.20),(-.14,.06),(.34,.14)):
        f=lambda x,t:(x*(1-t*.12),b0+(r0-b0)*t-.012,zb0+(zr0-zb0)*t+.012); leaf(m,[f(q,.10),f(q+w,.10),f(q+w+.12,.86),f(q+.12,.86)],SHINE,(0,-1,.6))
    if pick: # 车斗
        for s in(-1,1): loft(m,[(.60,.065,.42,.90,1.05),(2.30,.065,.42,.90,1.03),(2.37,.06,.48,.86,.98)],P,.02 if fine else 0,1,0); m.parts[-1].data.transform(Matrix.Translation((s*(W-.05),0,0))); m.box((.15,1.76,.05),(s*(W-.07),1.47,1.045),TRIM,bev=0,sub=0)
        m.box((W*2-.16,1.8,.08),(0,1.45,.60),TRIM,bev=0,sub=0); m.box((W*2-.14,.08,.50),(0,2.34,.76),P,bev=.02 if fine else 0,sub=0); m.box((W*2-.14,.08,.48),(0,.63,.80),P,bev=0,sub=0); m.box((W*1.1,.02,.17),(0,2.385,.80),CREAM,bev=0,sub=0)
        m.box((.50,.44,.34),(.34,1.1,.81),'wood:a8703f',rot=(0,0,.2),bev=0); m.cyl(.2,.5,(-.38,1.0,.89),'paint:3f6f86',n=n,bev=0); m.box((.55,.40,.20),(-.2,1.8,.74),'cloth:6b7046',rot=(0,.08,.3),bev=.06 if fine else 0)
    # 前脸：黑底格栅、方灯、镀铬杠；车尾两盏红灯
    m.box((W*1.62,.06,.22),(0,fr-.005,zl),TRIM,bev=0,sub=0)
    for i in range(4 if fine else 2): m.box((W*.98,.03,.022),(0,fr-.045,zl-.066+i*(.044 if fine else .1)),MET,bev=0,sub=0)
    for y,d in((fr,-1),(tail,1)): m.box((W*2+.06,.15,.15),(0,y+d*.045,zb),MET,bev=.03 if fine else 0,sub=0); m.box((W*2+.08,.05,.04),(0,y+d*.12,zb),TRIM,bev=0,sub=0)
    for s in(-1,1):
        m.box((.30,.05,.17),(s*W*.74,fr-.03,zl),'plain:e6dfc6',bev=.015 if fine else 0,sub=0); m.box((.08,.05,.17),(s*W*.965,fr-.01,zl),'paint:d9791f',bev=0,sub=0)
        m.box((.30,.05,.16),(s*W*.72,tail+.012,zl+.05),'paint:a52a1f',bev=.015 if fine else 0,sub=0); m.box((.09,.05,.16),(s*W*.47,tail+.012,zl+.05),'plain:e6dfc6',bev=0,sub=0)
        # 腰线、下面一条黑边、门缝和把手
        ys=(-1.05,1.30) if not pick else (-1.15,.56); m.box((.02,ys[1]-ys[0]+1.0,.05 if not pick else .15),(s*(W+.012),(ys[0]+ys[1])/2 if not pick else -.75,.585 if not pick else .70),MET if not pick else CREAM,bev=0,sub=0)
        if pick: m.box((.02,1.74,.15),(s*(W+.018),1.47,.70),CREAM,bev=0,sub=0)
        m.box((.05,2.0 if not pick else 1.9,.12),(s*(W-.01),0,secs[2][2]+.07),TRIM,bev=0,sub=0)
        if fine:
            for y0 in((-.92,.30,1.22) if not pick else(-1.0,.44)): m.box((.012,.016,.52),(s*(W+.012),y0,.66 if not pick else .76),TRIM,bev=0,sub=0)
            for y0 in((.14,1.06) if not pick else(.26,)): m.box((.03,.16,.04),(s*(W+.02),y0,.80 if not pick else .95),MET,bev=.008,sub=0)
            m.tube([(s*(W-.09),b0+.26,zb0+.02),(s*(W+.05),b0+.22,zb0+.10)],[.018]*2,TRIM,n=4)
        m.box((.15,.09,.13),(s*(W+.095),b0+.21,zb0+.13),P,bev=.025 if fine else 0,sub=0)
        for i,y in enumerate(axle):
            r=.35; flat=.05 if (s>0 and i==1) else 0
            m.cyl(r*1.22,.10,(s*(W-.035),y,.35),TRIM,rot=(0,PI/2,0),n=n+2 if fine else 10,bev=0)
            pts=[(math.cos(t)*r*1.26,math.sin(t)*r*1.26) for t in [j*PI/(6 if fine else 4) for j in range(7 if fine else 5)]]
            for (c0,s0),(c1,s1) in zip(pts,pts[1:]): m.box((.13,math.hypot(c1-c0,s1-s0)+.02,.05),(s*(W-.005),y+(c0+c1)/2,.35+(s0+s1)/2),P,rot=(math.atan2(s1-s0,c1-c0),0,0),bev=0,sub=0)
            if fine: wheel(m,s*(W-.09),y,r=r,w=.25,z=r-flat,n=n); m.cyl(r*.70,.012,(s*(W+.036),y,r-flat),CREAM,rot=(0,PI/2,0),n=14,bev=0); m.cyl(r*.60,.02,(s*(W+.037),y,r-flat),MET,rot=(0,PI/2,0),n=14,bev=0); m.cyl(r*.22,.05,(s*(W+.045),y,r-flat),MET,rot=(0,PI/2,0),n=8,bev=.01)
            else: m.cyl(r,.25,(s*(W-.09),y,r),RUB,rot=(0,PI/2,0),n=10,bev=0); m.cyl(r*.60,.02,(s*(W+.04),y,r),MET,rot=(0,PI/2,0),n=8,bev=0)
    # 发动机盖上一块没漆的补丁、两道筋，挡风玻璃上夹着的纸
    y0,y1=(secs[1][0]+.12,b0-.12); q=(secs[2][4]-secs[1][4])/(secs[2][0]-secs[1][0]); hz=lambda y:secs[1][4]+(y-secs[1][0])*q
    for s in(-1,1): m.box((.05,abs(y1-y0),.03),(s*.42,(y0+y1)/2,hz((y0+y1)/2)+.008),P,rot=(math.atan(q),0,0),bev=0,sub=0)
    m.box((.46,.42,.012),(.10,(y0+y1)/2,hz((y0+y1)/2)+.012),'metal:8d4f2f',rot=(math.atan(q),0,0),bev=0,sub=0)
    m.box((W*1.7,3.5,.2),(0,0,.34 if not pick else .42),DARK,bev=0,sub=0); m.export(OUT+name+'.glb',rays=28,cull=not fine,weigh=True)
def bus():
    """横在街上的校车，长 10.4 米。"""
    m=Model('bus'); W,P=1.25,'paint:tint'
    prof(m,[(-5.2,.55),(-5.2,1.75),(-4.95,2.80),(-4.7,3.0),(5.0,3.0),(5.2,2.8),(5.2,.55)],W*2,P,bev=.12,top=.93,z0=1.7,z1=3.0,seg=2,sub=2.6)
    side=lambda z:W*(1-.07*max(0,(z-1.7)/1.3))
    for s in(-1,1):
        for i in range(8):
            y=-3.75+i*1.12; m.box((.05,.98,.80),(s*(side(2.2)+.0),y,2.2),TRIM,rot=(0,-s*.067,0),bev=.02,sub=0); m.box((.04,.86,.68),(s*(side(2.2)+.02),y,2.2),GLASS,rot=(0,-s*.067,0),bev=0,sub=0)
            m.box((.05,.88,.03),(s*(side(2.25)+.025),y,2.25),TRIM,bev=0,sub=0); leaf(m,[(s*(side(1.9)+.05),y-.30,1.9),(s*(side(1.9)+.05),y-.16,1.9),(s*(side(2.5)+.05),y+.06,2.5),(s*(side(2.5)+.05),y-.08,2.5)],SHINE,(s,0,0))
        for z,h in((1.58,.07),(1.22,.07),(.86,.07)): m.box((.03,10.0,h),(s*(W+.008),.05,z),TRIM,bev=0,sub=0)
        for y in(-3.5,3.2):
            m.cyl(.60,.08,(s*(W-.02),y,.52),TRIM,rot=(0,PI/2,0),n=16,bev=0); wheel(m,s*(W-.12),y,r=.50,w=.30,n=14)
        lamp_y=-5.23
        m.cyl(.13,.06,(s*.95,lamp_y,.98),'plain:e6dfc6',rot=(PI/2,0,0),n=12,bev=.01); m.box((.46,.05,.40),(s*.95,lamp_y+.02,.98),TRIM,bev=.02,sub=0); m.cyl(.09,.05,(s*.78,-5.0,2.72),'paint:b5301f',rot=(PI/2,0,0),n=10,bev=0)
        m.box((.22,.05,.34),(s*1.0,5.22,1.1),'paint:a52a1f',bev=.02,sub=0); m.tube([(s*1.15,-5.05,2.0),(s*1.42,-5.35,2.1),(s*1.42,-5.35,1.8)],[.025]*3,TRIM,n=5); m.box((.24,.06,.40),(s*1.42,-5.37,1.72),TRIM,bev=.03,sub=0)
    a=math.atan2(.25,1.05); m.box((2.1,.05,.98),(0,-5.10,2.24),TRIM,rot=(-a,0,0),bev=.03,sub=0)
    for s in(-1,1): m.box((.96,.05,.84),(s*.51,-5.125,2.24),GLASS,rot=(-a,0,0),bev=0,sub=0); leaf(m,[(s*.51-.25,-5.27,1.9),(s*.51-.05,-5.27,1.9),(s*.51+.14,-5.11,2.6),(s*.51-.06,-5.11,2.6)],SHINE,(0,-1,0))
    m.box((1.5,.10,.26),(0,-4.93,2.90),'paint:e8dcc2',bev=.02,sub=0); m.box((1.15,.05,.62),(0,-5.21,1.10),TRIM,bev=.02,sub=0); [m.box((1.05,.03,.05),(0,-5.245,.86+i*.12),MET,bev=0,sub=0) for i in range(5)]
    for y in(-5.28,5.28): m.box((2.56,.18,.24),(0,y,.58),TRIM,bev=.04,sub=0)
    m.box((1.1,.05,1.5),(0,5.21,1.75),TRIM,bev=.02,sub=0); m.box((.98,.05,.66),(0,5.225,2.1),GLASS,bev=0,sub=0); m.box((.98,.05,.60),(0,5.225,1.40),P,bev=.02,sub=0)
    for y in(-2,2): m.box((.9,.9,.10),(0,y,3.03),P,bev=.03,sub=0)
    m.box((2.2,9.8,.3),(0,0,.55),DARK,bev=0,sub=0); m.export(OUT+'bus.glb',rays=28,weigh=True)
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
    m=Model('wheel'); wheel(m,.0001,0,r=.5,w=.32,z=0,lugs=16); m.export(OUT+'wheel.glb',rays=24,ground=False)
    wreck('sedan'); wreck('pickup',True); wreck('sedan_far',fine=False); wreck('pickup_far',True,False); bus()
