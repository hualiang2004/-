"""拿在手里干活的工具，和地上的矿点。
用法：python tools.py <输出目录> [名字…]
tool_ 开头的是工具：右手握住的地方是原点，柄往前伸（-Y，进了游戏是 +Z），刃口朝下（-Z）。
ore_ 开头的是矿点：每种矿三个样子，完整、_b 裂开、_c 只剩碎块，占地一样大。"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from scrap import *
EDGE='metal:c3c9cc'; FORGED='metal:4b5056'; ASH='wood:8d6238'; HICK='wood:6e4526'; LEATHER='cloth:4f3323'; TAPE='cloth:23262b'; TWINE='cloth:b59a68'; FLINT='stone:5c6166'; FLINT2='stone:868c90'; REDP='paint:a8321f'; YELP='paint:d99a1c'; ORAP='paint:d0561b'
def at(f,s=0.0,x=0.0): return (x,-f,-s)
def blade(m,pts,mt,x=0.0):
    """一片刀板。pts 沿着轮廓写 (往前, 往下, 厚)，厚薄可以不一样，刃口写薄。"""
    bm=bmesh.new(); a=[bm.verts.new(at(f,s,x+t/2)) for f,s,t in pts]; b=[bm.verts.new(at(f,s,x-t/2)) for f,s,t in pts]
    bm.faces.new(a); bm.faces.new(b[::-1])
    for i in range(len(a)): j=(i+1)%len(a); bm.faces.new((a[j],a[i],b[i],b[j]))
    bmesh.ops.triangulate(bm,faces=bm.faces[:]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,mt,False)
def haft(m,f0,f1,r,mt,bow=.02,n=8):
    """木柄：尾巴鼓一点，中间细，稍微带弯。"""
    k=[0,.05,.14,.4,.7,1]; m.tube([at(f0+(f1-f0)*t,-bow*math.sin(t*PI)) for t in k],[r*q for q in(1.15,1.35,1.02,.92,1.0,1.08)],mt,n=n,flat=1.25)
def wrap(m,f0,f1,r,mt,turns,thick=.007,flat_=1.25):
    """一圈圈缠上去的皮条或绳子。"""
    step=(f1-f0)/turns
    for i in range(turns): f=f0+(i+.5)*step; m.tube([at(f-step*.44),at(f-step*.2),at(f+step*.2),at(f+step*.44)],[r+thick*.2,r+thick,r+thick,r+thick*.2],mt,n=8,flat=flat_)
def lash(m,f,s,rx,rs,mt,r=.010,wide=.05):
    """十字捆的绳子：两面各打一个叉，从边上绕过去。"""
    for q in(-1,1):
        for k in(-1.1,0,1.1):
            o=k*r*1.7; loop=[(-wide*q,-rs,-.75),(0,0,-1),(wide*q,rs,-.75),(wide*q*1.05,rs*1.12,0),(wide*q,rs,.75),(0,0,1),(-wide*q,-rs,.75),(-wide*q*1.05,-rs*1.12,0),(-wide*q,-rs,-.75)]
            m.tube([at(f+a+o,s+b,x*rx) for a,b,x in loop],[r]*9,mt,n=4)
def bolt(m,f,s,x,r=.016,mt=STEEL):
    for q in(-1,1): m.cyl(r,.012,at(f,s,q*x),mt,rot=(0,PI/2,0),n=6,bev=0,sub=0)
def tag(m,f,mt='cloth:8f3426',long=.16):
    """柄上系的破布条。"""
    for x,k in((.025,1.0),(-.02,.75)): flat(m,[at(f-.02,.02,x),at(f+.02,.02,x),at(f+.03,.02+long*k*.7,x*1.8),at(f-.005,.02+long*k,x*2.4),at(f-.03,.02+long*k*.75,x*1.6)],mt,True)

# ---- 斧头 ----
def axe_1(m):
    """石斧：打出来的石片夹在劈开的木柄里，麻绳捆死。"""
    haft(m,-.26,.68,.026,ASH,.03); wrap(m,-.17,.08,.027,LEATHER,6)
    blade(m,[(.47,-.10,.07),(.60,-.13,.06),(.66,-.05,.09),(.67,.08,.085),(.73,.19,.045),(.66,.245,.03),(.55,.262,.03),(.44,.235,.03),(.40,.17,.045),(.47,.07,.085),(.44,-.03,.08)],FLINT)
    blade(m,[(.71,.17,.066),(.735,.205,.012),(.665,.285,.006),(.55,.302,.006),(.435,.268,.006),(.40,.205,.012),(.43,.18,.066),(.50,.205,.07),(.57,.195,.066),(.64,.205,.07)],FLINT2)
    lash(m,.56,0,.062,.075,TWINE,.011,.065); wrap(m,.42,.49,.028,TWINE,3,.012); wrap(m,.63,.69,.028,TWINE,2,.012); tag(m,.40)
def axe_2(m):
    """铁斧：锻出来的大斧头，刃口磨亮，红漆掉了一半。"""
    haft(m,-.30,.76,.025,HICK,.035); wrap(m,-.20,.10,.026,LEATHER,7); m.cyl(.034,.05,at(.36),RUSTS[1],rot=(PI/2,0,0),n=8,bev=0,sub=0)
    body=[(.56,-.115,.075),(.70,-.115,.075),(.715,-.04,.082),(.71,.04,.075),(.755,.14,.034),(.80,.205,.022),(.47,.235,.022),(.535,.12,.034),(.55,.04,.075),(.545,-.04,.082)]; blade(m,body,FORGED)
    blade(m,[(.735,.075,.054),(.785,.18,.030),(.485,.205,.030),(.545,.075,.054)],REDP)
    blade(m,[(.797,.19,.026),(.835,.225,.005),(.80,.275,.004),(.72,.305,.004),(.62,.318,.004),(.51,.308,.004),(.425,.272,.004),(.475,.222,.026),(.56,.222,.032),(.68,.212,.032)],EDGE)
    m.box((.095,.17,.045),at(.63,-.125),FORGED,bev=.012,sub=0); bolt(m,.63,0,.045,.022); bolt(m,.60,.105,.031,.011); bolt(m,.68,.105,.031,.011)
    m.box((.03,.028,.05),at(.765),EDGE,bev=0,sub=0); wrap(m,.47,.535,.027,TAPE,2,.010); tag(m,.44,'cloth:b58a3c')
def teeth_run(m,pts,mt,r=.014):
    for i in range(len(pts)-1):
        a,b=pts[i],pts[i+1]; f,s=(a[0]+b[0])/2,(a[1]+b[1])/2; d=math.atan2(b[1]-a[1],b[0]-a[0]); nf,ns=math.sin(d),-math.cos(d)
        blade(m,[(f-r*math.cos(d),s-r*math.sin(d),.030),(f+r*math.cos(d),s+r*math.sin(d),.030),(f+nf*r*1.5+r*.6*math.cos(d),s+ns*r*1.5+r*.6*math.sin(d),.012)],mt)
def saw_body(m,mt):
    """油锯的机身和两个把手，右手握后把，左手托前面的横把。"""
    m.tube([at(-.06,-.05),at(-.075,.02),at(.02,.035),at(.12,.05)],[.020,.022,.022,.022],'rubber:1c1e22',n=6); m.tube([at(-.06,-.05),at(.04,-.075),at(.14,-.06)],[.020]*3,'rubber:1c1e22',n=6)
    m.box((.19,.32,.17),at(.27,.04),mt,bev=.035,seg=2,sub=0); m.box((.15,.22,.06),at(.25,-.065),'metal:3a3e44',bev=.02,sub=0); m.box((.205,.27,.05),at(.27,.125),'metal:2d3035',bev=.015,sub=0)
    for i in range(5): m.box((.014,.014,.085),at(.18+i*.030,.03,.097),INK,rot=(-.25,0,0),bev=0,sub=0)
    m.cyl(.066,.03,at(.30,.03,-.105),'metal:3a3e44',rot=(0,PI/2,0),n=12,bev=.008,sub=0); m.cyl(.026,.045,at(.30,.03,-.108),STEEL,rot=(0,PI/2,0),n=8,bev=0,sub=0)
    m.cyl(.028,.04,at(.19,-.10,.03),RUSTS[1],n=8,bev=.006,sub=0); m.cyl(.020,.09,at(.38,-.09,-.05),RUSTS[0],rot=(.5,0,0),n=7,bev=0,sub=0)
    m.tube([at(.31,.09,.115),at(.32,-.06,.135),at(.33,-.145,.09),at(.33,-.155,-.06),at(.32,-.09,-.135),at(.31,.07,-.115)],[.017]*6,'rubber:1c1e22',n=6)
def axe_3(m):
    """电锯：橙漆机身，长导板，链齿外翻，侧面喷了鲨鱼牙。"""
    saw_body(m,ORAP); L=[(.42,-.035),(1.02,-.035),(1.075,0),(1.085,.04),(1.065,.08),(1.02,.105),(.42,.105)]
    blade(m,[(f,s,.022) for f,s in L],'metal:9aa1a5'); blade(m,[(.50,.022,.026),(.95,.022,.026),(.975,.035,.026),(.95,.048,.026),(.50,.048,.026)],INK)
    run=[(f,-.045) for f in[.44+.058*i for i in range(11)]]+[(1.065,-.028),(1.095,.012),(1.095,.066),(1.065,.103)]+[(f,.115) for f in[1.02-.058*i for i in range(11)]]; m.tube([at(f,s) for f,s in run],[.012]*len(run),'metal:34373c',n=4); teeth_run(m,run,EDGE)
    for q in(-1,1):
        for i in range(5): f=.36+i*.014-.04*(i%2)*0; blade(m,[(.335+i*.018,.055,.003),(.353+i*.018,.055,.003),(.344+i*.018,.092,.003)],'paint:e8e0cc',q*.0965)
        m.ball(.017,at(.375,.005,q*.094),'paint:e8e0cc',sc=(.35,1,1),n=1); m.ball(.009,at(.380,.005,q*.099),INK,sc=(.35,1,1),n=1)
    for f in(.425,.445): spike(m,at(f,.09,.03),at(f+.06,.15,.03),.012,STEEL,4)
    m.box((.21,.05,.02),at(.17,.06),YELP,bev=0,sub=0); wrap(m,-.02,.0,.024,TAPE,1,.004,1)

# ---- 镐子 ----
def pick_1(m):
    """石镐：一长条尖石头横穿木柄，一头尖一头凿。"""
    haft(m,-.28,.66,.027,ASH,.03); wrap(m,-.18,.08,.028,LEATHER,6)
    blade(m,[(.50,-.10,.085),(.60,-.115,.085),(.655,-.02,.10),(.635,.12,.085),(.585,.24,.055),(.505,.365,.008),(.485,.33,.02),(.50,.20,.055),(.505,.09,.085),(.485,-.01,.10)],FLINT)
    blade(m,[(.505,-.09,.080),(.60,-.10,.080),(.585,-.21,.06),(.565,-.285,.012),(.475,-.27,.012),(.485,-.19,.06)],FLINT)
    blade(m,[(.575,.235,.060),(.50,.38,.005),(.482,.34,.012),(.50,.225,.060),(.54,.255,.064)],FLINT2); blade(m,[(.58,-.225,.052),(.57,-.30,.005),(.47,-.285,.005),(.483,-.215,.052)],FLINT2)
    lash(m,.575,0,.068,.085,TWINE,.012,.07); wrap(m,.42,.49,.029,TWINE,3,.012); tag(m,.40,'cloth:4d5a4a')
def pick_2(m):
    """铁镐：弯弯的锻铁头，一头磨尖一头扁，柄头包铁。"""
    haft(m,-.32,.72,.025,HICK,.03); wrap(m,-.22,.10,.026,'cloth:3c4c5c',7)
    C=lambda s:.665-.30*s*s*1.9-.02*abs(s)
    S=[-.36,-.28,-.18,-.08,0,.08,.18,.28,.37,.43]; W=[.030,.034,.038,.044,.052,.044,.038,.032,.024,.006]; X=[.020,.028,.036,.044,.050,.044,.038,.032,.024,.006]
    bm=bmesh.new(); R=[]
    for s,w,x in zip(S,W,X): f=C(s); d=-.60*1.9*s; n=math.hypot(1,d); R.append([bm.verts.new(at(f+a*w/n,s-a*w*d/n,b*x)) for a,b in((1,.55),(.55,1),(-.55,1),(-1,.55),(-1,-.55),(-.55,-1),(.55,-1),(1,-.55))])
    for a,b in zip(R,R[1:]):
        for i in range(8): bm.faces.new((a[i],a[(i+1)%8],b[(i+1)%8],b[i]))
    bm.faces.new(R[0]); bm.faces.new(R[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); m.add(bm,FORGED,False)
    f=C(-.36); blade(m,[(f+.034,-.345,.046),(f-.03,-.33,.046),(f-.085,-.425,.005),(f-.005,-.455,.005)],EDGE)
    f=C(.37); blade(m,[(f+.034,.335,.036),(f-.026,.345,.036),(C(.46)-.012,.478,.003),(C(.46)+.006,.48,.003)],EDGE)
    m.box((.115,.12,.125),at(.655),YELP,bev=.018,sub=0); m.box((.122,.03,.13),at(.655),FORGED,bev=.006,sub=0); m.box((.034,.03,.055),at(.735),EDGE,bev=0,sub=0); bolt(m,.685,-.035,.060,.014); bolt(m,.685,.035,.060,.014); bolt(m,.625,-.035,.060,.014); bolt(m,.625,.035,.060,.014)
    for f in(.50,.56): m.cyl(.033,.022,at(f),RUSTS[1],rot=(PI/2,0,0),n=8,bev=0,sub=0)
    tag(m,.44)
def pick_3(m):
    """风镐：气瓶绑在机身上，前头一根粗钎子。"""
    c=lambda r,l,f,mt,s=0,x=0,n=12,b=.012: m.cyl(r,l,at(f,s,x),mt,rot=(PI/2,0,0),n=n,bev=b,sub=0)
    m.tube([at(-.07,-.05),at(-.085,.03),at(.0,.05),at(.10,.05)],[.021]*4,'rubber:1c1e22',n=6); m.tube([at(-.07,-.05),at(.02,-.06),at(.10,-.05)],[.021]*3,'rubber:1c1e22',n=6)
    c(.088,.12,.15,'metal:3a3e44'); c(.078,.30,.34,YELP,b=.02); c(.090,.030,.235,FORGED); c(.090,.030,.445,FORGED); c(.062,.12,.55,FORGED,b=.02); c(.046,.10,.64,STEEL)
    for i in range(4): c(.070-.0*i,.012,.50+i*.028,'metal:2d3035',b=0)
    m.tube([at(.66),at(.90),at(1.0),at(1.12)],[.026,.026,.032,.004],'metal:7d8488',n=6); blade(m,[(1.0,-.036,.06),(1.13,-.006,.004),(1.13,.006,.004),(1.0,.036,.06)],EDGE)
    c(.048,.26,.33,'paint:4f6d63',-.115,0,10,.03); c(.018,.05,.485,STEEL,-.115,0,6,0); m.tube([at(.50,-.115),at(.56,-.13,.03),at(.55,-.07,.07),at(.48,-.03,.085)],[.011]*4,INK,n=5)
    for f in(.27,.39): m.box((.11,.022,.15),at(f,-.09),RUSTS[1],bev=0,sub=0)
    m.tube([at(.38,.04,.07),at(.38,.02,.18),at(.38,.02,.21)],[.018,.018,.022],'rubber:1c1e22',n=6); m.tube([at(.38,.04,-.07),at(.38,.02,-.18),at(.38,.02,-.21)],[.018,.018,.022],'rubber:1c1e22',n=6)
    for i in range(3): blade(m,[(.27+i*.055,.0795,.0),(.295+i*.055,.0795,.0),(.32+i*.055,.0795,.0)],INK) if False else m.box((.10,.018,.014),at(.29+i*.05,.074),INK,rot=(0,0,.5),bev=0,sub=0)

# ---- 别的工具 ----
def crowbar(m):
    """撬棍：六棱钢，一头弯钩带羊角叉，一头扁铲，红漆磨得只剩中间。"""
    m.tube([at(-.24),at(-.16),at(.62)],[.021,.022,.022],REDP,n=6); m.tube([at(-.24),at(-.31,.012)],[.023,.021],FORGED,n=6); blade(m,[(-.30,-.02,.05),(-.30,.026,.05),(-.40,.045,.008),(-.40,.03,.008)],EDGE)
    m.tube([at(.60),at(.70,-.005),at(.765,.03),at(.785,.10),at(.765,.165)],[.023,.025,.026,.026,.024],FORGED,n=6)
    for q in(-1,1): blade(m,[(.79,.15,.026),(.745,.15,.026),(.70,.265,.006),(.725,.275,.006)],EDGE,q*.020)
    wrap(m,-.12,.09,.022,TAPE,5,.007,1); wrap(m,.33,.40,.022,TWINE,3,.008,1); m.cyl(.026,.03,at(.52),RUSTS[1],rot=(PI/2,0,0),n=6,bev=0,sub=0)
def wrench(m):
    """大管钳：红漆柄，活动钳口带牙，滚花螺母。"""
    m.box((.040,.60,.062),at(.10),REDP,bev=.012,sub=0); m.box((.044,.40,.026),at(.10),'paint:7c2416',bev=0,sub=0); m.cyl(.040,.05,at(-.21),REDP,rot=(0,PI/2,0),n=10,bev=.008,sub=0); m.cyl(.018,.054,at(-.21),INK,rot=(0,PI/2,0),n=8,bev=0,sub=0)
    blade(m,[(.36,-.05,.05),(.50,-.075,.055),(.575,-.05,.055),(.60,.10,.05),(.545,.115,.05),(.525,.0,.055),(.46,.02,.055),(.36,.045,.05)],REDP)
    blade(m,[(.655,-.075,.042),(.71,-.05,.042),(.725,.115,.042),(.66,.125,.042),(.65,.0,.042)],FORGED); m.box((.036,.30,.036),at(.53,-.085),FORGED,bev=0,sub=0); blade(m,[(.59,-.0,.046),(.605,.11,.046),(.618,.11,.046),(.606,.0,.046)],EDGE); blade(m,[(.638,-.0,.046),(.646,.12,.046),(.662,.12,.046),(.654,.0,.046)],EDGE)
    m.cyl(.046,.055,at(.44,-.08),STEEL,rot=(PI/2,0,0),n=10,bev=.006,sub=0); wrap(m,-.13,.10,.036,TAPE,5,.004,.95)
def cutter(m):
    """切割机：油锯机身换成大锯片，半边护罩，焊过的补丁。"""
    saw_body(m,'paint:a8242a'); m.box((.05,.30,.07),at(.52,.04),FORGED,bev=.012,sub=0); c=(.70,.055); n=20
    m.cyl(.215,.016,at(*c),'metal:868d92',rot=(0,PI/2,0),n=16,bev=0,sub=0); m.cyl(.09,.030,at(*c),FORGED,rot=(0,PI/2,0),n=12,bev=.004,sub=0); m.cyl(.030,.065,at(*c),EDGE,rot=(0,PI/2,0),n=6,bev=0,sub=0)
    for i in range(n): a=i*2*PI/n; r=.208; blade(m,[(c[0]+math.cos(a-.10)*r,c[1]+math.sin(a-.10)*r,.022),(c[0]+math.cos(a+.10)*r,c[1]+math.sin(a+.10)*r,.022),(c[0]+math.cos(a+.13)*(r+.034),c[1]+math.sin(a+.13)*(r+.034),.014)],EDGE)
    arc=[(PI*.86+i*PI*.86/7) for i in range(8)]; g=[(c[0]+math.cos(a)*.262,c[1]+math.sin(a)*.262) for a in arc]; k=[(c[0]+math.cos(a)*.12,c[1]+math.sin(a)*.12) for a in arc[::-1]]
    blade(m,[(f,s,.074) for f,s in g]+[(f,s,.074) for f,s in k],YELP); 
    for i in(1,3,5): f,s=g[i]; bolt(m,c[0]+(f-c[0])*.8,c[1]+(s-c[1])*.8,.040,.012)
    for i in(2,4): f,s=g[i]; blade(m,[(c[0]+(f-c[0])*q+u,c[1]+(s-c[1])*q,.078) for q,u in((.55,-.02),(.55,.012),(.98,.012),(.98,-.02))],INK)

# ---- 矿点 ----
def lump(rs,loc,size,mt,m,n=10,rot=None):
    """一块有棱有角的石头：方块拿刀斜着削掉几个角，削 n 刀。"""
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=2)
    for i in range(n):
        z=1-2*(i+.5)/n; a=i*2.399963+rs.uniform(-.6,.6); q=math.sqrt(1-z*z); d=V((q*math.cos(a),q*math.sin(a),z)).normalized()
        r=bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=d*rs.uniform(.80,1.02),plane_no=d,clear_outer=True); es=[e for e in r['geom_cut'] if isinstance(e,bmesh.types.BMEdge)]
        if es: bmesh.ops.contextual_create(bm,geom=es)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.09); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    for v in bm.verts: v.co=V((v.co.x*size[0]/2,v.co.y*size[1]/2,v.co.z*size[2]/2))
    bm.transform(Matrix.Translation(V(loc))@Euler(rot or (rs.uniform(-.3,.3),rs.uniform(-.3,.3),rs.uniform(0,6))).to_matrix().to_4x4()); return bm
def keep(m,bm,mt,floor=True,bev=.03):
    """削掉地面以下的部分，棱上倒一点角，加进模型。"""
    if bev: bmesh.ops.dissolve_limit(bm,angle_limit=.05,verts=bm.verts[:],edges=bm.edges[:]); bmesh.ops.bevel(bm,geom=bm.edges[:],offset=bev,segments=1,profile=.5,affect='EDGES',clamp_overlap=True)
    if floor: bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,0,-.10),plane_no=(0,0,-1),clear_outer=True)
    bmesh.ops.triangulate(bm,faces=bm.faces[:]); m.add(bm,mt,False)
def seam(m,bm,c,no,wide,mt,puff=1.03):
    """石头身上鼓出来的一条矿脉：把同一块石头胀大一点，只留两个平面中间的一片。"""
    s=bm.copy(); c=V(c); no=V(no).normalized(); mid=sum((v.co for v in s.verts),V())/len(s.verts)
    for v in s.verts: v.co=mid+(v.co-mid)*puff
    bmesh.ops.subdivide_edges(s,edges=[e for e in s.edges if e.calc_length()>.16],cuts=2)
    for q in(-1,1): bmesh.ops.bisect_plane(s,geom=s.verts[:]+s.edges[:]+s.faces[:],plane_co=c+no*q*wide/2,plane_no=no*q,clear_outer=True)
    # 边上推得一高一低，有宽有窄，不像贴的胶带
    for v in s.verts: p=v.co; v.co=p+no*(math.sin(p.x*9+p.z*4)*.45+(.5 if (p-c).dot(no)>0 else -.5)*(math.sin(p.x*17+p.y*13)*.9-.25))*wide
    bmesh.ops.bisect_plane(s,geom=s.verts[:]+s.edges[:]+s.faces[:],plane_co=(0,0,-.05),plane_no=(0,0,-1),clear_outer=True); bmesh.ops.triangulate(s,faces=s.faces[:])
    if s.faces: m.add(s,mt,False)
    else: s.free()
def studs(m,rs,bm,tones,count,size,c=None,no=None,near=.2,crystal=False):
    """嵌在石头表面的矿粒，有矿脉时都长在脉边上。"""
    tree=BVHTree.FromBMesh(bm); mid=sum((v.co for v in bm.verts),V())/len(bm.verts); done=0
    for _ in range(count*14):
        d=V((rs.gauss(0,1),rs.gauss(0,1)-.35,abs(rs.gauss(0,1))*.8-.05)).normalized(); hit=tree.ray_cast(mid+d*4,-d)
        if hit[0] is None or hit[0].z<.08: continue
        if c is not None and abs((hit[0]-V(c)).dot(V(no).normalized()))>near: continue
        s=size*rs.uniform(.65,1.3); mt=tones[done%len(tones)]
        if crystal:
            q=V((0,0,1)).rotation_difference((hit[1]+V((rs.uniform(-.5,.5),rs.uniform(-.5,.5),.35))).normalized()); b=bmesh.new(); long=s*rs.uniform(2.0,3.4)
            bmesh.ops.create_cone(b,cap_ends=True,segments=5,radius1=s*.42,radius2=s*.50,depth=long*.72); bmesh.ops.translate(b,verts=b.verts[:],vec=(0,0,long*.36)); t=bmesh.new(); bmesh.ops.create_cone(t,cap_ends=False,segments=5,radius1=s*.50,radius2=.004,depth=long*.28); bmesh.ops.translate(t,verts=t.verts[:],vec=(0,0,long*.86))
            M=Matrix.Translation(hit[0]-hit[1]*s*.35)@q.to_matrix().to_4x4(); m.add(b,mt,False,M); m.add(t,tones[-1],False,M)
        else: b=lump(rs,(0,0,0),(s*1.25,s*1.25,s),mt,m,6); b.transform(Matrix.Translation(hit[0]-hit[1]*s*.10)); m.add(b,mt,False)
        done+=1
        if done>=count: return
# 每种矿：石头的几个颜色、矿脉、矿粒的颜色，矿粒多大、长不长成晶体
ORES=dict(
    stone=(('stone:7f8285','stone:6e7174','stone:8d8f8f'),'stone:a9a79f',('stone:9b9a95','stone:63666a'),.13,False),
    iron=(('stone:6b5a50','stone:5c4d45','stone:78655a'),'metal:a4481f',('metal:c2622c','metal:8e3a1c','metal:b9b3aa'),.15,False),
    copper=(('stone:77726a','stone:676259','stone:858077'),'stone:2c7f6d',('metal:d06d30','stone:3a9a83','metal:c9622a'),.15,False),
    sulfur=(('stone:75695a','stone:665b4e','stone:827564'),'stone:b8961f',('stone:d3ae22','stone:c09a1c','stone:e6cf52'),.12,True))
def ore(kind,state):
    def make(m):
        rocks,vein,tones,size,crystal=ORES[kind]; rs=random.Random(kind); no=(rs.uniform(-.45,.45),.15,1.0)
        plan=[((-.12,.10,.50),(1.10,.98,1.45)),((.46,.02,.24),(.70,.74,.80)),((-.52,-.22,.18),(.58,.60,.62)),((.12,-.42,.12),(.62,.46,.44))]
        if state=='b': plan=[((-.18,.12,.38),(.98,.88,1.08)),((.46,.04,.20),(.66,.68,.66)),((-.52,-.22,.14),(.54,.56,.50)),((.18,-.42,.08),(.50,.40,.34))]
        if state=='c': plan=[((-.14,.12,.08),(.80,.72,.42)),((.46,.06,.05),(.52,.50,.30)),((-.50,-.20,.05),(.44,.44,.28))]
        for i,(loc,sz) in enumerate(plan):
            k=1.0 if state!='c' else 1; bm=lump(rs,loc,[a*k for a in sz],None,m,13 if i==0 else 9); raw=bm.copy(); big=BVHTree.FromBMesh(raw) if i==0 else big; keep(m,bm,rocks[i%3],bev=.035 if i<2 else .025)
            c=(loc[0],loc[1],loc[2]+sz[2]*.05)
            if True:
                if i<3: seam(m,raw,c,no,sz[2]*(.17 if kind!='stone' else .09),vein,1.015)
                if state!='c' and i==0: seam(m,raw,(c[0],c[1],c[2]+sz[2]*.27),(no[0]+.3,no[1],no[2]),sz[2]*.08,vein,1.012)
            q=(9,5,3,2) if state=='a' else (6,4,3,2) if state=='b' else (4,2,2)
            studs(m,rs,raw,tones,q[i],size*(1.0 if kind!='stone' else .8),c if not crystal else None,no,.26 if kind!='stone' else 1,crystal); raw.free()
        if state!='a': # 掉下来的碎块，和凿开的新茬
            for i in range(9 if state=='b' else 15):
                a=i*2.4+rs.uniform(-.3,.3); r=rs.uniform(.45,.78) if state=='b' else rs.uniform(.12,.74); s=rs.uniform(.10,.24); mt=tones[i%len(tones)] if i%3==0 else rocks[i%3]
                keep(m,lump(rs,(math.cos(a)*r,math.sin(a)*r*.86-.05,s*.28),(s*1.2,s,s*.8),mt,m,6),mt,bev=0)
        if state=='b': # 裂缝
            for pts in([(-.06,.84),(-.16,.70),(-.10,.60),(-.24,.46),(-.16,.34)],[(-.16,.70),(-.28,.66),(-.38,.56)],[(-.24,.46),(-.34,.40)],[(-.10,.60),(.04,.54),(.12,.44)]):
                on=[h[0] for h in(big.ray_cast(V((x,-3,z)),V((0,1,0))) for x,z in pts) if h[0] is not None]
                if len(on)>1: m.tube(on,[.006]+[.021]*(len(on)-2)+[.005],INK,n=4)
    return make
TOOLS=dict(tool_axe_1=axe_1,tool_axe_2=axe_2,tool_axe_3=axe_3,tool_pick_1=pick_1,tool_pick_2=pick_2,tool_pick_3=pick_3,tool_crowbar=crowbar,tool_wrench=wrench,tool_cutter=cutter)
for _k in ORES: TOOLS|={'ore_'+_k+q:ore(_k,s) for q,s in(('','a'),('_b','b'),('_c','c'))}
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in sys.argv[2:] or TOOLS:
        m=Model(n); TOOLS[n](m); m.export(OUT+n+'.glb',rays=20,ground=n.startswith('ore_'),dist=.9 if n.startswith('ore_') else .25)
