"""废土的零碎：补墙的铁皮、钉窗的木板、沙袋、铁丝网、屋顶棚屋，还有焊在自己车上的尖刺、骷髅和破旗。
用法：python scrap.py <输出目录> [名字…]
scrap_ 开头的给房子用，正面朝 -Y，进了游戏朝 +Z；贴墙的东西背面在 Y=0。
cab_punk_ 开头的给车用，Y 就是车的 Z；贴在车边上的，X 往外长，原点在车壳上。"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from rides import *
RUST='metal:7a4326'; RUSTS=('metal:7a4326','metal:8f5530','metal:5f3a26','metal:6d5a4a'); FADED=('paint:5d7a7c','paint:b58a3c','paint:8f3b2a','paint:a39c88')
BONE='plain:d8ccb0'; OLD=('wood:6b4c33','wood:7d5b3e','wood:59402c','wood:8a6a4a'); ROPE='cloth:5c4a34'; RAGS=('cloth:8f3426','cloth:b58a3c','cloth:4d5a4a','cloth:9a8f7a','cloth:3c4c5c')
def both(bm):
    """布和铁皮两面都看得见。"""
    q=bmesh.ops.duplicate(bm,geom=bm.faces[:]+bm.edges[:]+bm.verts[:])['geom']; bmesh.ops.reverse_faces(bm,faces=[f for f in q if isinstance(f,bmesh.types.BMFace)])
def tin(m,w,h,at,mt,rot=(0,0,0),n=7,bend=0.0,deep=.035,back=True):
    """一张波纹铁皮，立着，竖纹；bend 是右下角翘起来多少。"""
    bm=bmesh.new(); rows=[]
    for z in(-h/2,-h*.18,h/2):
        r=[]
        for i in range(n*2+1):
            t=i/(n*2); lift=bend*max(0,t-.55)*2.2*max(0,-z/h+.10)*1.6
            r.append(bm.verts.new(((t-.5)*w,(-deep if i%2 else 0)-lift,z)))
        rows.append(r)
    for a,b in zip(rows,rows[1:]):
        for i in range(n*2): bm.faces.new((a[i],a[i+1],b[i+1],b[i]))
    bm.normal_update()
    if bm.faces[:][0].normal.y>0: bmesh.ops.reverse_faces(bm,faces=bm.faces[:])
    if back: both(bm)
    m.add(bm,mt,False,Matrix.Translation(V(at))@Euler(rot).to_matrix().to_4x4())
def plank(m,a,b,wide,mt,thick=.035):
    """钉在墙上的一条板，两头是 (x,z)，贴着 Y=-off。"""
    (x0,z0,y0),(x1,z1,y1)=a,b; m.box((math.hypot(x1-x0,z1-z0),thick,wide),((x0+x1)/2,(y0+y1)/2,(z0+z1)/2),mt,rot=(0,-math.atan2(z1-z0,x1-x0),0),bev=0,sub=0)
def spike(m,a,b,r,mt=STEEL,n=5):
    a,b=V(a),V(b); bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=n,radius1=r,radius2=.004,depth=(b-a).length)
    m.add(bm,mt,True,Matrix.Translation((a+b)/2)@V((0,0,1)).rotation_difference(b-a).to_matrix().to_4x4())
def flat(m,pts,mt,both_sides=False):
    bm=bmesh.new(); bm.faces.new([bm.verts.new(p) for p in pts]); bmesh.ops.triangulate(bm,faces=bm.faces[:])
    if both_sides: both(bm)
    else:
        bm.normal_update()
        for f in bm.faces:
            if f.normal.y>0: f.normal_flip()
    m.add(bm,mt,False)
def cloth(m,p,mt,nx=6,nz=5):
    """p(u,v) 给出布上每一点的位置。"""
    bm=bmesh.new(); g=[[bm.verts.new(p(i/nx,j/nz)) for i in range(nx+1)] for j in range(nz+1)]
    for a,b in zip(g,g[1:]):
        for i in range(nx): bm.faces.new((a[i],a[i+1],b[i+1],b[i]))
    both(bm); m.add(bm,mt,True)
def coil(m,long,r,turns,along,at=(0,0,0),mt='metal:6d6a66',n=9):
    """滚成筒的铁丝网。"""
    pts=[]
    for i in range(turns*n+1):
        t=i/(turns*n); a=i*2*PI/n; q=((t-.5)*long if along=='x' else t*long); c,s=math.cos(a)*r,math.sin(a)*r+r*.9
        pts.append(V(at)+(V((q,c,s)) if along=='x' else V((c,q,s))))
    m.tube(pts,[.011]*len(pts),mt,n=3)
    for i in range(1,len(pts)-1,3): p=pts[i]; bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=False,segments=3,radius1=.012,radius2=.002,depth=.12); m.add(bm,mt,False,Matrix.Translation(p)@Euler((i*1.3,i*.7,0)).to_matrix().to_4x4())
def skull(m,at,s=1.0,horns=True,tilt=0):
    """牛头骨，脸朝 -Y。"""
    n=len(m.parts)
    m.blob([((0,.02,.10),(.17,.13,.14),(0,-.06,-.02),(.13,.12,.12)),((0,-.08,-.06),(.10,.10,.10),(0,-.16,-.34),(.065,.07,.06)),((-.11,-.03,.03),.075,(.11,-.03,.03),.075)],BONE,vox=.02,tris=260)
    for q in(-1,1):
        m.ball(.056,(q*.105,-.125,.035),INK,sc=(1,.6,1.1),n=1); m.ball(.022,(q*.028,-.222,-.31),INK,sc=(1,.7,1.8),n=1)
        if horns: m.tube([(q*.13,.02,.13),(q*.34,.0,.17),(q*.52,-.06,.30),(q*.56,-.12,.50)],[.062,.052,.034,.006],'plain:8a765a',n=7)
    M=Matrix.Translation(V(at))@Euler((tilt,0,0)).to_matrix().to_4x4()@Matrix.Scale(s,4)
    for o in m.parts[n:]: o.data.transform(o.matrix_world); o.matrix_world=Matrix.Identity(4); o.data.transform(M)
def chain(m,a,b,sag,links=14,mt=IRON,r=.030):
    a,b=V(a),V(b)
    for i in range(links):
        t=(i+.5)/links; p=a.lerp(b,t)-V((0,0,sag*4*t*(1-t))); d=(b-a)/links-V((0,0,sag*4*(1-2*t)/links)); R=V((0,1,0)).rotation_difference(d).to_matrix().to_4x4()@Matrix.Rotation(PI/2*(i%2),4,'Y')
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.transform(bm,matrix=Matrix.Diagonal(V((r*2.0,d.length*1.25,r*.7,1))),verts=bm.verts[:]); m.add(bm,mt,False,Matrix.Translation(p)@R)
def tyre(m,at,r=.42,w=.24,rot=(0,0,0),n=12,tread=True):
    M=Matrix.Translation(V(at))@Euler(rot).to_matrix().to_4x4(); k=len(m.parts); m.cyl(r,w,(0,0,0),RUB,n=n,bev=.05 if tread else 0); m.cyl(r*.60,w+.01,(0,0,0),INK,n=n if tread else 8,bev=0)
    for i in range(n if tread else 0): a=i*2*PI/n; m.box((.05,.10,w*.8),(math.cos(a)*r*.99,math.sin(a)*r*.99,0),RUB,rot=(0,0,a),bev=0,sub=0)
    for o in m.parts[k:]: o.data.transform(o.matrix_world); o.matrix_world=Matrix.Identity(4); o.data.transform(M)
# ---- 房子上的 ----
def patch_a(m):
    """2.6×2.3 米的一片补丁：三张铁皮叠着，压两条木板。"""
    tin(m,1.25,2.1,(-.62,-.02,-.02),RUSTS[0],(0,.05,0),bend=.10,back=False); tin(m,1.15,1.7,(.42,-.05,.16),FADED[0],(0,-.09,0),back=False); tin(m,1.0,1.25,(.60,-.09,-.50),RUSTS[1],(0,.12,0),bend=.22,back=False)
    plank(m,(-1.25,.62,-.11),(1.15,.72,-.11),.16,OLD[0]); plank(m,(-1.15,-.40,-.11),(1.05,-.62,-.15),.14,OLD[2])
def patch_b(m):
    """2.4×1.8 米：一扇旧车门、一张路牌和一块铁皮。"""
    tin(m,1.5,1.55,(-.35,-.02,.05),RUSTS[2],(0,-.06,0),bend=.08,back=False); m.box((1.05,.05,.80),(.55,-.07,-.32),FADED[2],rot=(0,.10,0),bev=0,sub=0); m.box((.80,.02,.30),(.55,-.10,-.12),INK,rot=(0,.10,0),bev=0,sub=0); m.box((.16,.03,.04),(.86,-.11,-.36),STEEL,rot=(0,.1,0),bev=0)
    m.box((.74,.03,.74),(.42,-.05,.58),FADED[1],rot=(0,.72,0),bev=0,sub=0); m.box((.07,.02,.34),(.42,-.075,.62),INK,bev=0); m.box((.08,.02,.07),(.42,-.075,.38),INK,bev=0)
    plank(m,(-1.15,-.55,-.09),(.25,-.70,-.09),.15,OLD[1])
def boards(m):
    """钉死一扇 1.7×1.5 米窗户的木板。"""
    for i,(a,b,w) in enumerate((((-.92,.52),(.90,.62),.20),((-.88,.22),(.92,.10),.18),((-.95,-.12),(.86,-.06),.21),((-.84,-.50),(.93,-.40),.19),((-.70,-.72),(.66,.70),.17))): y=-.03-(.04 if i==4 else 0); plank(m,(*a,y),(*b,y),w,OLD[i%4])
def bags(m):
    """2.3 米长的沙袋墙，三层。"""
    for r,(n,off) in enumerate(((5,0),(4,.0),(3,.12))):
        for i in range(n): m.ball(.5,((i-(n-1)/2)*.455+off,(.02 if (i+r)%2 else -.02),.10+r*.165),('cloth:8f7c58','cloth:9c8963','cloth:7e6c4c')[(i+r)%3],rot=(0,(.05 if i%2 else -.04),(.10 if i%2 else -.08)),sc=(.58,.36,.27),n=1)
def stakes(m):
    """2.4 米长的拒马。"""
    rod(m,(-1.25,0,.48),(1.25,0,.48),.06,OLD[0],6)
    for i in range(7):
        x=(i-3)*.36; s=1 if i%2 else -1; a,b=V((x,s*.52,0)),V((x+.03,-s*.62,1.02)); rod(m,a,a.lerp(b,.82),.045,OLD[i%4],6); spike(m,a.lerp(b,.80),b,.047,OLD[3],6)
    coil(m,2.2,.17,5,'x',(0,-.02,.42),n=7)
def wire(m): coil(m,2.0,.20,6,'x',(0,0,0)); [rod(m,(x,0,0),(x,0,.46),.02,RUST,4) for x in(-.98,.98)]
def tarp(m):
    """2.8×2.2 米的篷布，平铺，四角绑着，中间塌下去。颜色跟着给的漆色。"""
    cloth(m,lambda u,v:V(((u-.5)*2.8+.10*math.sin(v*7),(v-.5)*2.2+.08*math.sin(u*9),.06+.05*math.sin(u*8+v*5)+.03*math.sin(v*13)-(.05 if 0<u<1 and 0<v<1 else 0))),'cloth:tint',7,5)
    for x in(-1.25,1.2): tyre(m,(x*.72,x*.35,.16),.30,.18,n=9,tread=False)
def awn(m):
    """破遮棚：2.8 米宽、往外 1.8 米，铁皮和破布拼的，两根斜撑。"""
    tin(m,1.5,1.8,(-.66,-.86,.16),RUSTS[1],(-1.30,0,0)); tin(m,1.45,1.6,(.62,-.78,.20),FADED[3],(-1.34,0,.06),bend=-.1)
    for x,l in((-1.28,-1.62),(1.22,-1.48)): rod(m,(x,0,-.55),(x,l*.7,.02),.035,OLD[2],5)
    rod(m,(-1.42,-1.62,-.12),(1.40,-1.5,-.08),.045,OLD[1],6)
    cloth(m,lambda u,v:V(((u-.5)*2.5,-1.60-.05*math.sin(u*14),-.14-v*(.34+.22*math.sin(u*11)))),RAGS[0],9,2)
def hut(m):
    """楼顶上搭的棚屋，3.4×2.6×2.5 米，底在 Z=0。"""
    W,D=1.6,1.2
    m.box((W*2,D*2,.10),(0,0,.05),OLD[2],bev=0,sub=0); m.box((W*2-.2,D*2-.2,2.0),(0,0,1.05),INK,bev=0,sub=0)
    for i,(x,w,c) in enumerate(((-1.18,.95,RUSTS[0]),(1.15,1.0,FADED[0]))): tin(m,w,2.05,(x,-D,1.10),c,(0,.02*(-1)**i,0),back=False)
    tin(m,1.7,2.1,(-.85,D,1.1),RUSTS[1],(0,0,PI),back=False); tin(m,1.65,2.0,(.8,D+.02,1.08),FADED[1],(0,0,PI),back=False)
    for s in(-1,1): tin(m,1.3,2.05,(s*W,-.55,1.10),RUSTS[1 if s>0 else 2],(0,0,s*PI/2),back=False); tin(m,1.25,1.95,(s*(W+.02),.6,1.08),FADED[3] if s>0 else RUSTS[0],(0,0,s*PI/2),back=False)
    m.box((.66,.05,.56),(1.05,-D-.05,1.42),OLD[0],bev=0,sub=0); m.box((.50,.04,.40),(1.05,-D-.08,1.42),'glow:ffb45a',bev=0); m.box((.05,.05,.42),(1.05,-D-.10,1.42),OLD[0],bev=0)
    cloth(m,lambda u,v:V((-.28+(u-.5)*.95,-D-.04-.05*math.sin(u*12),2.0-v*(1.75+.12*math.sin(u*9)))),RAGS[2],6,2)
    for x,w,c in((-.95,1.75,RUSTS[1]),(.85,1.95,RUSTS[2])): tin(m,w,3.05,(x,-.02,2.36+.03*(x>0)),c,(-PI/2+.16,0,0),n=8)
    m.cyl(.09,1.1,(-1.05,.55,2.8),RUST,n=8,bev=0); m.cyl(.16,.10,(-1.05,.55,3.38),RUSTS[2],n=8,r2=.03,bev=0); tyre(m,(.7,.1,2.52),.34,.2,(.16,0,0),9,False); m.box((.5,.2,.2),(1.0,.75,2.50),'stone:8d867a',bev=0)
def tank(m):
    """木架上的锈水箱，高 4.2 米。"""
    for x in(-1,1):
        for y in(-1,1): rod(m,(x*.95,y*.95,0),(x*.78,y*.78,2.1),.075,OLD[0],6)
        rod(m,(x*.92,-.92,.3),(x*.80,.80,1.9),.04,OLD[2],5); rod(m,(-.92,x*.92,.3),(.80,x*.80,1.9),.04,OLD[1],5)
    m.box((2.1,2.1,.10),(0,0,2.14),OLD[1],bev=0,sub=0); m.cyl(.98,1.7,(0,0,3.04),RUSTS[0],n=16,bev=0,sub=0)
    for z in(2.35,3.0,3.7): m.cyl(1.0,.07,(0,0,z),RUSTS[2],n=16,bev=0,sub=0)
    m.cyl(1.06,.42,(0,0,4.08),RUSTS[1],n=16,r2=.10,bev=0,sub=0); m.tube([(.5,-.95,2.3),(.55,-1.12,2.0),(.55,-1.12,.0)],[.05]*3,RUST,n=6)
    tin(m,1.0,.8,(-.2,-1.0,3.1),FADED[0],(0,.1,0))
def rags(m):
    """4 米长的一串破布条，挂在两点之间。"""
    P=lambda t:V(((t-.5)*4,0,-.45*4*t*(1-t))); m.tube([P(i/8) for i in range(9)],[.014]*9,ROPE,n=3)
    for i in range(9): t=(i+.7)/10.2; p=P(t); w,h=.13+.03*(i%3),.42+.12*(i*5%4)/3; flat(m,[p+V((-w,0,0)),p+V((w,0,-.01)),p+V((w*.7,.05,-h*.8)),p+V((w*.15,.02,-h)),p+V((-w*.4,.04,-h*.72)),p+V((-w*.8,-.02,-h*.95))],RAGS[i%5],True)
def tires(m):
    """一摞旧轮胎，一个斜靠着。"""
    for i in range(4): tyre(m,((i%2)*.07-.03,(i%3)*.05-.04,.12+i*.235),.42,.23,n=10,tread=False)
    tyre(m,(.72,-.05,.38),.42,.23,(0,1.15,0),10,False)
def slab(m):
    """炸断的一截楼板，从墙里伸出来：3 米宽，露着钢筋，碎块挂在上面。背面在 Y=.3。"""
    bm=bmesh.new(); edge=[(-1.5,-.35),(-1.12,-.62),(-.8,-.42),(-.45,-.95),(-.05,-.74),(.38,-1.10),(.72,-.60),(1.1,-.72),(1.5,-.22)]
    a=[bm.verts.new((x,y,0)) for x,y in edge+[(1.5,.3),(-1.5,.3)]]; f=bm.faces.new(a); r=bmesh.ops.extrude_face_region(bm,geom=[f])['geom']; bmesh.ops.translate(bm,verts=[v for v in r if isinstance(v,bmesh.types.BMVert)],vec=(0,0,-.22)); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bmesh.ops.triangulate(bm,faces=bm.faces[:]); m.add(bm,'stone:7d7264',False)
    for i,(x,y) in enumerate(edge[1:-1]): m.tube([(x,y+.2,-.10),(x+.02,y-.30,-.12),(x+.10*(-1)**i,y-.55,-.12-.25*(i%3)*.7)],[.02]*3,RUST,n=3)
    m.box((.42,.30,.26),(.40,-1.25,-.52),'stone:746a5d',rot=(.5,.3,.2),bev=.04,sub=0)
def scaffold(m):
    """3.2×1.1×5.6 米的脚手架，两层木板。背面在 Y=0。"""
    for x in(-1.6,1.6):
        for y in(-.08,-1.12): rod(m,(x,y,0),(x+.03,y,5.6),.04,RUSTS[1],3)
        for z in(.5,2.5,4.9): rod(m,(x,.05,z),(x,-1.2,z),.035,RUST,3)
    for z in(2.5,3.4,4.9): rod(m,(-1.75,-1.12,z),(1.75,-1.12,z),.035,RUSTS[1],3)
    rod(m,(-1.6,-1.12,.1),(1.6,-1.12,2.5),.03,RUST,3); rod(m,(1.6,-1.12,2.5),(-1.6,-1.12,4.9),.03,RUST,3)
    for k,z in enumerate((2.56,4.96)):
        for i in range(4):
            if not(k and i==2): m.box((3.5-.3*(i%2),.24,.05),(.06*(-1)**i,-.20-i*.26,z),OLD[(i+k)%4],rot=(0,.01*(-1)**i,0),bev=0,sub=0)
    for x in(.55,.95): rod(m,(x,-1.25,0),(x,-1.18,2.9),.03,OLD[3],3)
    for i in range(8): rod(m,(.55,-1.24,.3+i*.32),(.95,-1.24,.3+i*.32),.02,OLD[3],3)
    cloth(m,lambda u,v:V((-1.5+u*1.7,-1.17-.06*math.sin(u*10+v*3),4.85-v*(2.0+.25*math.sin(u*8)))),'cloth:tint',6,4)
def totem(m):
    """路口的警告桩：木桩上挂着牛头骨、破布和一只轮胎，高 2.9 米。"""
    rod(m,(0,0,0),(.05,0,2.7),.08,OLD[0],7); rod(m,(-.70,0,1.86),(.72,0,1.96),.05,OLD[2],6); skull(m,(.05,-.16,2.42),1.05); tyre(m,(0,0,.12),.40,.23,tread=False)
    for i,x in enumerate((-.6,-.36,.34,.60)): h=.5+.2*(i%2); flat(m,[(x-.10,-.05,1.90),(x+.10,-.05,1.92),(x+.07,-.10,1.9-h*.8),(x,-.06,1.9-h),(x-.09,-.09,1.9-h*.75)],RAGS[i%5],True)
    for i in range(5): spike(m,(.02,0,1.0+i*.16),(.30*(-1)**i,-.12,1.12+i*.16),.03,RUST,4)
def paint_skull(m,mt='plain:c9bfa8'):
    """喷在墙上的骷髅，1.5 米见方，贴在 Y=0。"""
    e=lambda cx,cz,a,b,n=14:[(cx+a*math.cos(i*2*PI/n),-.006,cz+b*math.sin(i*2*PI/n)) for i in range(n)]
    flat(m,e(0,.18,.46,.42),mt); flat(m,[(-.26,-.006,-.18),(.26,-.006,-.18),(.22,-.006,-.52),(-.22,-.006,-.52)],mt)
    for s in(-1,1): flat(m,[(x,-.012,z) for x,_,z in e(s*.18,.12,.13,.14,8)],INK); flat(m,[(s*.72,-.004,-.62),(s*.60,-.004,-.74),(-s*.70,-.004,.02),(-s*.62,-.004,.12)],mt)
    flat(m,[(-.06,-.012,-.12),(.06,-.012,-.12),(0,-.012,.02)],INK); [flat(m,[(x-.012,-.012,-.50),(x+.012,-.012,-.50),(x+.012,-.012,-.26),(x-.012,-.012,-.26)],INK) for x in(-.12,-.04,.04,.12)]
    for x,h in((-.3,.5),(.12,.34),(.33,.62)): flat(m,[(x-.02,-.004,-.1),(x+.02,-.004,-.1),(x+.012,-.004,-.52-h),(x-.012,-.004,-.52-h)],mt)
def paint_x(m,mt='plain:9c2a1c'):
    """喷的警告：一个圈，里面打叉，往下淌。"""
    n=16; R=lambda i,r:(r*math.cos(i*2*PI/n),-.006,r*math.sin(i*2*PI/n))
    for i in range(n-1): flat(m,[R(i,.62),R(i+1,.60+.03*(i%2)),R(i+1,.50),R(i,.51)],mt)
    for s in(-1,1): flat(m,[(-s*.42,-.008,.34),(-s*.34,-.008,.42),(s*.44,-.008,-.32),(s*.34,-.008,-.42)],mt)
    for x,h in((-.42,.5),(-.05,.7),(.30,.42)): flat(m,[(x-.022,-.005,-.40),(x+.022,-.005,-.40),(x+.012,-.005,-.45-h),(x-.012,-.005,-.45-h)],mt)
# ---- 焊在车上的 ----
def p_skull(m): skull(m,(0,0,0),1.0,tilt=.12)
def p_spikes(m):
    """1 米长的尖刺条，往外往上扎。"""
    m.box((.05,1.0,.13),(.02,.5,0),RUSTS[2],bev=.01,sub=0)
    for i in range(5): y=.1+i*.2; spike(m,(.02,y,0),(.46 if i%2 else .34,y,.16 if i%2 else .08),.065)
def p_plate_a(m):
    """1 米长、.8 高的补丁装甲：锈铁皮压着两道钢条，焊疤露着。"""
    n=len(m.parts); tin(m,.98,.74,(0,0,0),RUSTS[1],(0,.03,0),n=6,deep=.03,back=False); m.box((.52,.03,.36),(-.20,-.06,-.12),FADED[3],rot=(0,.10,0),bev=.01,sub=0); m.box((1.0,.035,.07),(0,-.05,.27),IRON,rot=(0,-.03,0),bev=0,sub=0)
    bolts(m,[(x,-.085,z) for x,z in((-.42,.02),(.02,-.02),(-.38,-.26),(.02,-.24),(-.42,.27),(.42,.27),(0,.27))],STEEL,.022); turn(m,n)
def p_plate_b(m):
    """1 米长：一块旧路牌和一块钢板，铁条交叉压住。"""
    n=len(m.parts); m.box((.62,.03,.66),(-.17,-.02,0),RUSTS[0],rot=(0,-.06,0),bev=.01,sub=0); m.box((.52,.03,.52),(.22,-.05,.04),FADED[1],rot=(0,.13,0),bev=.02,sub=0)
    for i in range(3): m.box((.09,.012,.50),(.08+i*.16,-.07,.04),INK,rot=(0,.55,0),bev=0,sub=0)
    for s in(-1,1): m.box((1.08,.03,.06),(0,-.085,0),IRON,rot=(0,s*.55,0),bev=0,sub=0)
    bolts(m,[(x,-.11,z) for x,z in((-.42,.26),(.42,.26),(-.42,-.26),(.42,-.26),(0,0))],STEEL,.024); turn(m,n)
def turn(m,n):
    """贴墙的（朝 -Y）转成贴车的（朝 +X，长边沿 Y，从 0 到 1）。"""
    M=Matrix.Translation((0,.5,0))@Matrix.Rotation(PI/2,4,'Z')
    for o in m.parts[n:]: o.data.transform(o.matrix_world); o.matrix_world=Matrix.Identity(4); o.data.transform(M)
def p_wire(m): coil(m,1.0,.13,3,'y',n=7); rod(m,(0,.02,0),(0,.02,.32),.016,RUST,4)
def p_chain(m): chain(m,(-.8,0,0),(.8,0,0),.20,15); [m.cyl(.05,.06,(s*.8,0,0),STEEL,rot=(PI/2,0,0),n=8,bev=0) for s in(-1,1)]
def p_ram(m):
    """2.2 米宽的破拆梁：工字钢，一排削尖的钢管，两头是獠牙。"""
    m.box((2.2,.12,.05),(0,0,.09),RUSTS[2],bev=0,sub=0); m.box((2.2,.12,.05),(0,0,-.09),RUSTS[2],bev=0,sub=0); m.box((2.2,.04,.16),(0,0,0),RUSTS[0],bev=0,sub=0)
    for i in range(8): x=(i-3.5)*.27; r=.05; l=.34 if i%2 else .24; rod(m,(x,.0,0),(x,-.12,0),r,IRON,6); spike(m,(x,-.10,0),(x,-.12-l,0),r,STEEL,6)
    for s in(-1,1): m.tube([(s*1.06,.05,0),(s*1.24,-.18,.02),(s*1.26,-.50,.18),(s*1.12,-.74,.46)],[.085,.075,.05,.006],'plain:cbbd9c',n=7); m.box((.10,.16,.24),(s*1.06,.02,0),IRON,bev=.02,sub=0); m.box((.10,.5,.08),(s*.62,.24,.02),IRON,bev=0,sub=0)
def p_barrel(m):
    """横绑在车边的锈油桶，长 .95。"""
    m.cyl(.25,.90,(.26,.5,0),RUSTS[1],rot=(PI/2,0,0),n=12,bev=.02,sub=0)
    for y in(.22,.5,.78): m.cyl(.268,.035,(.26,y,0),RUSTS[2],rot=(PI/2,0,0),n=12,bev=0,sub=0)
    for y in(.34,.66): m.cyl(.275,.05,(.26,y,0),IRON,rot=(PI/2,0,0),n=12,bev=0,sub=0); m.box((.30,.06,.06),(.12,y,-.24),IRON,bev=0,sub=0)
    m.cyl(.13,.02,(.26,.035,0),YEL,rot=(PI/2,0,0),n=3,bev=0)
def p_tire(m): tyre(m,(.14,.5,0),.40,.24,(0,PI/2,0)); chain(m,(.28,.10,.30),(.28,.90,-.30),0,9); chain(m,(.28,.90,.30),(.28,.10,-.30),0,9)
def p_banner(m):
    """斜插在车尾的破战旗，旗面有骷髅。旗子在 YZ 面里，往后飘。"""
    m.tube([(0,0,0),(0,.35,1.5),(0,.50,2.3)],[.028,.024,.016],OLD[2],n=6); spike(m,(0,.50,2.28),(0,.56,2.62),.035)
    at=lambda u,v:V((.05*math.sin(u*5+v*1.5),.42+u*(1.25-.22*math.sin(v*17)),2.18-.25*(1-u)*v-v*.86-.12*u)); cloth(m,at,'cloth:tint',8,4)
    o=len(m.parts)
    for s in(-1,1):
        for (cu,cv,a,b,mt) in((.42,.42,.17,.26,'plain:d8ccb0'),(.42,.68,.09,.12,'plain:d8ccb0'),(.35,.44,.045,.07,INK),(.50,.44,.045,.07,INK)):
            q=.060 if mt==INK else .045; flat(m,[at(cu+a*math.cos(i*PI/5),cv+b*math.sin(i*PI/5))+V((s*q,0,0)) for i in range(10)][::s],mt,True)
def p_rags(m):
    """挂在车边上的一串破布和小骷髅，长 1 米。"""
    chain(m,(.03,0,0),(.03,1,0),.08,9,r=.02)
    for i in range(5): y=.1+i*.2; h=.30+.12*(i%2); flat(m,[(.05,y-.07,-.03),(.05,y+.07,-.03),(.08,y+.05,-h*.8),(.06,y,-h),(.07,y-.06,-h*.7)],RAGS[i%5],True)
SCRAP=dict(scrap_patch_a=patch_a,scrap_patch_b=patch_b,scrap_boards=boards,scrap_bags=bags,scrap_stakes=stakes,scrap_wire=wire,scrap_tarp=tarp,scrap_awning=awn,scrap_hut=hut,scrap_tank=tank,scrap_rags=rags,scrap_tires=tires,scrap_slab=slab,scrap_scaffold=scaffold,scrap_totem=totem,scrap_skull=paint_skull,scrap_cross=paint_x,
cab_punk_skull=p_skull,cab_punk_spikes=p_spikes,cab_punk_plate_a=p_plate_a,cab_punk_plate_b=p_plate_b,cab_punk_wire=p_wire,cab_punk_chain=p_chain,cab_punk_ram=p_ram,cab_punk_barrel=p_barrel,cab_punk_tire=p_tire,cab_punk_banner=p_banner,cab_punk_rags=p_rags)
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in sys.argv[2:] or SCRAP:
        m=Model(n); SCRAP[n](m); m.export(OUT+n+'.glb',rays=20,ground=n in('scrap_bags','scrap_stakes','scrap_tires','scrap_scaffold','scrap_totem'))
