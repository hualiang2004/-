"""掠夺者手里的家伙：python3 tools/art/raiders.py 输出文件夹 [名字…]
握在原点，往 +z 伸，刃口朝 -y（手指那边）；弩端平时上面朝 +y。
"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from yard import *
CLOTH='cloth:b4261e'; WRAP='cloth:3a2c26'; BOARD='paint:c23026'; WHITE='paint:e6e0d0'
def slab(m,pts,t,mt,edge=None):
    """侧面是 pts（z,y）围成的一块板，厚 t；edge 里的点收成刃。"""
    bm=bmesh.new(); L=[bm.verts.new((-(0 if i in(edge or()) else t/2),-z,y)) for i,(z,y) in enumerate(pts)]; R=[l if i in(edge or()) else bm.verts.new((t/2,-z,y)) for (i,(z,y)),l in zip(enumerate(pts),L)]; n=len(pts)
    bm.faces.new(L); bm.faces.new(R[::-1])
    for i in range(n):
        j=(i+1)%n; q=[]
        for v in(L[i],R[i],R[j],L[j]):
            if v not in q: q.append(v)
        if len(q)>2: bm.faces.new(q)
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,mt,False)
def raid_machete(m):
    """砍刀：割草机刀片磨的，刀背上锯出倒齿，柄上缠红布。长 0.72。"""
    m.t([(0,0,-.09),(0,.004,0),(0,0,.09)],[.017,.019,.017],WRAP,n=7)
    for z in(-.065,-.02,.025,.07): m.t([(0,.002,z-.010),(0,.002,z+.010)],.0215,CLOTH,n=7)
    m.b((.030,.090,.016),(0,0,.102),IRON,bev=.004); top=[(.10,.030)]
    for i in range(5): z=.17+.055*i; top+=[(z,.034),(z+.012,.054),(z+.030,.036)]
    top+=[(.50,.040),(.62,.012)]; low=[(.60,-.060),(.50,-.074),(.36,-.066),(.22,-.046),(.10,-.028)]; P=top+low; slab(m,P,.012,STEEL,edge=set(range(len(top)-1,len(top)+3)))
    slab(m,[(.13,.018),(.44,.022),(.44,-.012),(.13,-.010)],.016,BOARD); m.c(.010,.022,(0,.004,.17),BRASS,rot=(0,0,PI/2),n=6); m.c(.010,.022,(0,.006,.40),BRASS,rot=(0,0,PI/2),n=6)
    m.t([(0,-.010,-.09),(.008,-.05,-.115),(.0,-.10,-.11)],[.010,.012,.004],CLOTH,n=4)
def raid_crossbow(m):
    """弩：枪托是一截木方，弓是三片汽车弹簧钢板叠起来的，弦用刹车线。长 0.78，弓展 0.70。"""
    m.b((.045,.070,.30),(0,-.010,-.17),'wood:6a4426',rot=(-.10,0,0),bev=.012); m.b((.050,.105,.035),(0,-.030,-.33),IRON,bev=.008); m.b((.044,.052,.50),(0,.022,.20),'wood:7a5230',bev=.010); m.b((.020,.012,.46),(0,.052,.22),STEEL,bev=.003)
    m.t([(0,-.005,0),(0,-.055,-.022),(0,-.105,-.035)],[.020,.019,.016],WRAP,n=7); m.t([(0,.0,.075),(0,-.045,.070),(0,-.045,.020),(0,-.01,.012)],.005,IRON,n=4)
    for i,(w,o) in enumerate(((.70,0),(.50,-.017),(.32,-.033))):
        f=lambda t,w=w,o=o:(t*w/2,.030,.440+o-.100*(abs(t*w/.70))**1.7)
        for k in range(8): a,b=f(-1+k/4),f(-1+(k+1)/4); d=math.hypot(b[0]-a[0],b[2]-a[2]); m.b((d+.006,.040-.006*i,.011),((a[0]+b[0])/2,.030,(a[2]+b[2])/2),(STEEL,IRON,STEEL)[i],rot=(0,-math.atan2(b[2]-a[2],b[0]-a[0]),0),bev=0)
    m.b((.075,.075,.050),(0,.028,.418),YELLOW,bev=.008)
    for x in(-.025,.025): m.c(.008,.092,(x,.028,.445),BRASS,n=6,bev=0)
    for x in(-1,1): m.t([(x*.345,.034,.342),(0,.060,.075)],.0035,INK,n=4); m.c(.013,.050,(x*.345,.030,.342),IRON,n=7,bev=0)
    m.b((.030,.026,.035),(0,.062,.068),IRON,bev=.005); m.t([(0,.066,.08),(0,.066,.50)],.0065,'wood:a88858',n=5); m.t([(0,.066,.50),(0,.066,.555)],[.013,.001],STEEL,n=4)
    for y in(-.012,.012): m.b((.004 if y<0 else .030,.030 if y<0 else .004,.05),(0,.066,.105),CLOTH,bev=0)
    m.t([(.0,.045,-.05),(.0,.10,-.03),(.0,.10,.06),(.0,.055,.06)],.006,IRON,n=4); m.t([(0,.10,-.02),(0,.10,.10)],[.016,.020],INK,n=8); m.b((.052,.056,.05),(0,.020,.30),CLOTH,bev=.006); m.t([(.02,-.01,.30),(.035,-.07,.29),(.03,-.13,.31)],[.010,.012,.003],CLOTH,n=4)
def raid_hammer(m):
    """头目的大锤：排气管当柄，锤头是一截发动机缸体，一头焊着尖。长 1.0。"""
    m.t([(0,0,-.30),(0,0,.62)],.0185,IRON,n=8); m.t([(0,0,-.31),(0,0,-.29)],.026,BRASS,n=8)
    for z in(-.24,-.17,-.10,-.03,.04,.11): m.t([(0,0,z-.022),(0,0,z+.022)],.0235,WRAP if z<.05 else CLOTH,n=7)
    m.b((.150,.200,.165),(0,.010,.640),RED,bev=.018); m.b((.165,.030,.180),(0,.055,.640),IRON,bev=.006); m.b((.165,.030,.180),(0,-.045,.640),IRON,bev=.006)
    m.c(.080,.070,(0,-.120,.640),STEEL,n=12); m.c(.062,.030,(0,-.165,.640),IRON,n=12)
    for x in(-1,1):
        for z in(-.045,.045): m.t([(x*.060,.10,.640+z),(x*.045,.215,.640+z*.7)],[.026,.002],STEEL,n=5)
        m.c(.030,.012,(x*.078,.005,.640),BRASS,rot=(0,0,PI/2),n=6)
    m.c(.040,.030,(0,0,.735),BRASS,rot=(PI/2,0,0),n=6); m.t([(.0,-.02,.50),(.03,-.08,.49),(.02,-.16,.51)],[.012,.016,.004],CLOTH,n=4)
def raid_door(m):
    """盾牌手顶着的车门：皮卡的门拆下来，锈得不成样子。窗口焊上钢筋，顶上滚着带刺铁丝，两边焊着半截锯片，正中钉着一张从丧尸脸上剥下来的皮，挂着两颗风干的脑袋。原点在两手当中，正面朝 -z，宽 0.96、高 1.36。"""
    T='metal:4a4a3e'; D='metal:33302a'; R_='metal:7a3c1e'; HIDE='cloth:b08a62'; HIDED='cloth:7a4a38'; LIME='paint:a8e02c'; BLOOD='plain:5e120e'; WIRE='metal:7a6a5c'; BONE_='plain:d6cba6'; rr=random.Random(8); Y0=-.66; ys=.10
    skin=lambda x,y:-.030-.034*(1-(x/.5)**2)*(1-((y+.28)/.42)**4 if abs(y+.28)<.42 else 0)
    m.sheet(lambda u,v:(lambda x,y:(x*(1-.10*max(0,.18-v)/.18),y,skin(x,y)))(.48-.96*u,ys-(ys-Y0)*v),T,nx=8,nz=8); m.b((.95,.75,.030),(0,(ys+Y0)/2,-.012),D,bev=.010); m.b((.86,.62,.012),(0,-.28,.010),'cloth:4a4038',bev=.004)
    m.t([(.47,.10,-.02),(.47,.42,-.02),(.40,.66,-.02),(.30,.70,-.02),(-.36,.70,-.02),(-.44,.66,-.02),(-.47,.46,-.02),(-.47,.10,-.02)],.026,T,n=7); m.b((.98,.050,.060),(0,.105,-.020),D,bev=.010)
    for x in(-.30,-.10,.10,.30): m.t([(x+rr.uniform(-.015,.015),.10,-.030),(x+rr.uniform(-.015,.015),.69,-.030)],.0105,R_,n=5)
    m.t([(-.46,.30,-.040),(.46,.29,-.040)],.0105,R_,n=5)
    # 顶上一卷带刺铁丝。
    n=54; P=[(-.40+.80*i/n,.715+.048*math.sin(i*2*PI/9),-.02+.048*math.cos(i*2*PI/9)) for i in range(n+1)]; m.t(P,.0055,WIRE,n=3)
    for i in range(2,n,3): p=V(P[i]); o=(p-V((p.x,.715,-.02))).normalized(); m.t([tuple(p-o*.006),tuple(p+o*.034+V((.010,0,0)))],[.0055,.001],WIRE,n=3)
    # 两边焊着的半截圆锯片。
    for sx in(-1,1):
        for y in((-.02,-.40) if sx<0 else (-.18,-.52)):
            bm=bmesh.new(); k=11; R=.135; c=V((sx*.455,y,-.035)); f=[]
            for q in range(2*k+1): a=-PI/2+PI*q/(2*k); e=R*(1 if q%2 else .80); f.append(bm.verts.new((c.x+sx*math.cos(a)*e,-c.z,c.y+math.sin(a)*e)))
            g=bm.faces.new(f); h=bmesh.ops.duplicate(bm,geom=[g]+f)['geom']; [setattr(v,'co',v.co+V((0,.010,0))) for v in h if isinstance(v,bmesh.types.BMVert)]; f2=[x for x in h if isinstance(x,bmesh.types.BMFace)]
            g.normal_update(); (g.normal.y>0) and g.normal_flip(); f2[0].normal_update(); (f2[0].normal.y<0) and f2[0].normal_flip(); bmesh.ops.triangulate(bm,faces=bm.faces[:]); m.add(bm,'metal:9a9088',False)
    # 剥下来的一张脸皮，撑开钉住：两只眼洞、咧开的嘴、针脚、一圈钉子。
    fc=(0,-.265); W,H=.255,.285
    def hide(u,v): a=u*2*PI; k=v*(1+.10*math.sin(a*5+1)+.07*math.sin(a*8)); x=fc[0]+math.cos(a)*W*k; y=fc[1]+math.sin(a)*H*k; return (x,y,skin(x,y)-.016-.012*(1-v)-.006*math.sin(a*3+v*6))
    m.sheet(lambda u,v:hide(1-u,v),HIDE,26,4)
    at=lambda x,y,o=.036:(x,y,skin(x,y)-o)
    for sx in(-1,1): m.o(.055,at(sx*.088,-.190,.024),'plain:1a0c0a',sc=(1,.72,.32),rot=(0,0,sx*.35),n=2); m.t([at(sx*.088+.058*math.cos(a),-.190+.042*math.sin(a)+sx*.012*math.cos(a)) for a in[i*2*PI/10 for i in range(11)]],.009,HIDED,n=4)
    m.o(.026,at(0,-.265,.026),'plain:1a0c0a',sc=(.7,1.1,.35),n=1); m.o(.120,at(0,-.385,.020),'plain:1a0c0a',sc=(1,.40,.20),n=2); m.t([at(.128*math.cos(a),-.385+.052*math.sin(a)) for a in[i*2*PI/14 for i in range(15)]],.010,HIDED,n=4)
    for i in range(6): x=-.080+.032*i; m.t([at(x,-.345,.046),at(x+.003,-.375-.012*(i%2),.052)],[.012,.004],BONE_,n=4); m.t([at(x+.012,-.425,.046),at(x+.010,-.398+.010*(i%2),.052)],[.011,.004],BONE_,n=4)
    m.t([at(.035,-.030,.030),at(.060,-.110,.040),at(.150,-.260,.034),at(.170,-.400,.030)],.006,INK,n=3); [m.b((.040,.006,.006),at(.052+.026*i-.004*i*i*.3,-.090-.062*i,.040),INK,rot=(0,0,.5),bev=0) for i in range(5)]
    for i in range(9): a=i*2*PI/9+.3; p=hide(a/(2*PI),.90); m.t([p,(p[0],p[1],p[2]-.040)],[.013,.004],STEEL,n=5)
    # 皮边往下淌的血，喷漆的叉和圈。
    for x,l in((-.17,.16),(-.09,.10),(.05,.14),(.14,.09),(.20,.17)): y=-.515+abs(x)*.3; m.b((.016,l,.003),(x,y-l/2+.02,skin(x,y-l/2)-.006),BLOOD,bev=0)
    for x,y,s_ in((-.365,-.36,.10),(.365,-.05,.075)): [m.b((s_*1.7,.020,.004),(x,y,skin(x,y)-.010),LIME,rot=(0,0,a),bev=0) for a in(.8,-.8)]
    ring(m,(.355,-.355,skin(.355,-.355)-.012),.080,.010,LIME,n=14,axis='z',seg=3); m.b((.020,.190,.004),(.355,-.355,skin(.355,-.355)-.012),LIME,rot=(0,0,.35),bev=0); m.b((.150,.018,.004),(.355,-.375,skin(.355,-.375)-.012),LIME,bev=0)
    # 下沿一排大小不一的刺。
    m.b((.92,.034,.034),(0,-.600,-.055),IRON,bev=.004)
    for i in range(8): x=-.42+.12*i; L=(.15,.21,.13,.24,.17,.22,.14,.19)[i]; m.t([(x,-.600,-.060),(x+rr.uniform(-.03,.03),-.595+rr.uniform(-.02,.03),-.070-L)],[.021,.002],WIRE if i%2 else STEEL,n=5)
    # 两颗风干的脑袋，头发拴在钢筋上。
    for x,y,k,sk in((-.34,.03,1.,'plain:7d7a50'),(.33,.07,.86,'plain:6e5a44')):
        z=-.115; m.o(.078*k,(x,y,z),sk,sc=(.88,1.10,.95),n=2); m.o(.050*k,(x,y-.066*k,z-.016),sk,sc=(.9,.62,.9),n=1)
        for sx in(-1,1): m.o(.021*k,(x+sx*.029*k,y+.006,z-.066*k),INK,sc=(1,.8,.5),n=1); [m.b((.028*k,.005,.006),(x+sx*.029*k,y+.006,z-.079*k),BLOOD,rot=(0,0,a),bev=0) for a in(.8,-.8)]
        m.o(.012*k,(x,y-.026*k,z-.074*k),INK,n=1); m.b((.056*k,.024*k,.012),(x,y-.054*k,z-.062*k),INK,bev=0); [m.b((.008*k,.017*k,.008),(x+(q-1.5)*.013*k,y-.054*k+(.005 if q%2 else -.005),z-.069*k),BONE_,bev=0) for q in range(4)]
        for q in range(7): a=q*2*PI/7; m.t([(x+.050*k*math.cos(a),y+.060*k,z+.050*k*math.sin(a)),(x+.030*k*math.cos(a),y+.115*k,z+.03*math.sin(a)),(x+.01*math.cos(a),y+.24*k,-.050)],[.016,.013,.008],LIME if q%3==0 else INK,n=3)
        m.b((.030,.050,.004),(x+.01,y-.115*k,z),BLOOD,bev=0)
    # 后视镜，镜片裂了；门后两只握把。
    m.t([(-.47,.20,-.03),(-.55,.23,-.08)],.014,IRON,n=5); m.b((.115,.150,.045),(-.600,.26,-.090),T,bev=.012); m.b((.092,.124,.006),(-.600,.26,-.066),'glass:a8c0c4',bev=0); m.b((.004,.13,.003),(-.605,.26,-.062),INK,rot=(0,0,.5),bev=0)
    for x in(-.17,.17): m.t([(x,-.09,.012),(x,-.07,.075),(x,.07,.075),(x,.09,.012)],.0135,IRON,n=6); m.t([(x,-.055,.075),(x,.055,.075)],.021,WRAP,n=7)
    m.b((.060,.46,.006),(.02,-.33,.020),CLOTH,rot=(0,0,.9),bev=0)
    m.t([(.42,.44,-.05),(.46,.34,-.07),(.45,.21,-.09),(.48,.10,-.08)],[.012,.020,.016,.004],CLOTH,n=4)
if __name__=='__main__': run(globals())
