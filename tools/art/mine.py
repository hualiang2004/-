"""占矿营地的家当：柴油钻机、坑边的柴油机、吊着的矿石斗和吊臂。python3 tools/art/mine.py 输出文件夹 [名字…]
坐标和 yard.py 一样，原点在地面正中，正面朝 +x。会动的单独一个模型：钻杆绕 y 转、上下起落；矿石斗的原点在吊钩上，往下垂。
"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from yard import *
RUSTY='metal:7a4426'; CLOTH='cloth:b4261e'; ORE='metal:3f9a80'; OILY='rubber:1a1816'; AMBER='paint:d8891c'
def stone(m,at,r,mt,seed=1,sc=(1,1,1)):
    """一块有棱有角的矿石。"""
    rr=random.Random(seed); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=1,radius=1.); E=Euler((rr.random()*6,rr.random()*6,rr.random()*6)).to_matrix()
    for v in bm.verts: q=E@(v.co*(1-.28*rr.random())); v.co=V((at[0]+q.x*r*sc[0],-(at[2]+q.y*r*sc[2]),at[1]+q.z*r*sc[1]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,mt,False)
def ores(m,at,R,h,n,seed=1,r=.14):
    """一堆矿石，三块里有一块带铜绿。"""
    rr=random.Random(seed)
    for i in range(n): t=(i/n)**.5; a=i*2.4; stone(m,(at[0]+math.cos(a)*R*t,at[1]+h*(1-t*t)*rr.uniform(.7,1.05),at[2]+math.sin(a)*R*t),r*rr.uniform(.7,1.25),(ORE if i%4==1 else 'stone:8d8478' if i%2 else 'stone:6e665c'),seed*50+i)
def lattice(m,x,z,w,y0,y1,n,mt,r=.030):
    """四根立柱加斜撑的桁架。"""
    c=[(x+a*w/2,z+b*w/2) for a,b in((-1,-1),(1,-1),(1,1),(-1,1))]; [m.t([(p,y0,q),(p,y1,q)],r,mt,n=5) for p,q in c]
    for i in range(n):
        a,b=y0+(y1-y0)*i/n,y0+(y1-y0)*(i+1)/n
        for k in(0,1,2,3):
            if k==1: continue # 朝前那一面留空，钻杆在里面走
            p,q=c[k],c[(k+1)%4]; m.t([(p[0],a if i%2 else b,p[1]),(q[0],b if i%2 else a,q[1])],r*.7,mt,n=3); m.t([(p[0],b,p[1]),(q[0],b,q[1])],r*.7,mt,n=3)
def yard_rig(m):
    """坑底的柴油钻机：履带底盘，后头是冒黑烟的柴油机，前头一座 4.7 米高的铁架子。长 3.2、宽 2.0。钻杆是 yard_rig_bit，挂在 (1.05, 2.9, 0)，转着上下走 0.5 米。"""
    for z in(-.78,.78): # 履带
        loop=[(math.cos(a)*.26+(1.02 if math.cos(a)>0 else -1.02),.30+math.sin(a)*.26) for a in[i*2*PI/16+PI/16 for i in range(16)]]; loop.append(loop[0])
        for (xa,ya),(xb,yb) in zip(loop,loop[1:]):
            L=math.hypot(xb-xa,yb-ya); k=max(1,round(L/.23))
            for j in range(k): t=(j+.5)/k; m.b((L/k*.86,.050,.34),(xa+(xb-xa)*t,ya+(yb-ya)*t,z),'metal:3c3a38',rot=(0,0,math.atan2(yb-ya,xb-xa)),bev=0)
        m.b((1.9,.26,.20),(0,.30,z),RUSTY,bev=.03); [m.c(.13,.30,(x,.24,z),IRON,rot=(PI/2,0,0),n=8,bev=0) for x in(-.75,-.25,.25,.75)]; [m.c(.21,.32,(x,.30,z),IRON,rot=(PI/2,0,0),n=10,bev=0) for x in(-1.02,1.02)]
    m.b((2.7,.16,1.24),(-.05,.66,0),IRON,bev=.02); m.b((2.75,.05,1.30),(-.05,.75,0),AMBER,bev=0)
    # 机房：黄铁皮，散热百叶，敞着一扇盖，里头看得见缸头；排气管朝天，口上一圈黑。
    m.b((1.25,.80,1.05),(-.85,1.18,0),AMBER,bev=.04,seg=2); m.b((1.31,.06,1.11),(-.85,1.60,0),RUSTY,bev=0); [m.b((.03,.035,.80),(-1.485,.92+i*.085,0),INK,rot=(0,0,.4),bev=0) for i in range(7)]; [m.b((.36,.030,.02),(-1.10,1.00+i*.075,.535),INK,bev=0) for i in range(6)]
    m.b((.52,.42,.10),(-.52,1.18,.50),OILY,bev=0); [m.c(.052,.10,(-.68+i*.16,1.22,.545),STEEL,rot=(PI/2,0,0),n=8) for i in range(3)]; m.t([(-.70,1.36,.56),(-.35,1.36,.56),(-.30,1.20,.57)],.020,BRASS,n=5); m.b((.54,.44,.025),(-.52,1.60,.72),AMBER,rot=(-1.0,0,0),bev=.006)
    m.t([(-1.15,1.6,-.25),(-1.15,2.25,-.25),(-1.22,2.42,-.25)],[.060,.060,.066],RUSTY,n=7); m.t([(-1.215,2.40,-.25),(-1.235,2.455,-.25)],.070,OILY,n=7); m.c(.12,.30,(-.70,1.76,-.28),COAL,n=10); m.c(.14,.05,(-.70,1.92,-.28),IRON,n=10)
    [m.b((.10,.80,.012),(-1.36+i*.28,1.18,-.530),INK if i%2 else AMBER,rot=(0,0,.35),bev=0) for i in range(4)]
    # 卷扬机和钢缆，绕过顶上的滑轮。
    m.c(.17,.62,(-.02,.98,0),RUSTY,rot=(PI/2,0,0),n=10); [m.c(.25,.035,(-.02,.98,z),IRON,rot=(PI/2,0,0),n=10,bev=0) for z in(-.33,.33)]; [ring(m,(-.02,.98,-.24+i*.08),.182,.018,'metal:8c8a84',n=9,axis='z',seg=3) for i in range(5)]; [m.b((.10,.42,.05),(-.02,.92,z),IRON) for z in(-.38,.38)]
    lattice(m,1.05,0,.52,.70,4.62,5,'paint:b0382a',.034); m.b((.66,.09,.66),(1.05,4.66,0),IRON,bev=0); m.c(.15,.07,(.92,4.80,0),STEEL,rot=(PI/2,0,0),n=10); m.t([(.02,1.14,0),(.80,4.86,0),(.92,4.95,0),(1.05,4.84,0),(1.05,4.60,0)],.011,'metal:8c8a84',n=4)
    [m.t([(-.25,.78,z),(.82,3.0,z*.5)],.028,IRON,n=5) for z in(-.52,.52)]
    # 顶上一面破红旗、一盏灯；架子中间钉着红漆木牌。
    m.t([(1.3,4.68,.28),(1.3,5.35,.28)],.014,IRON,n=5); m.sheet(lambda u,v:(1.3-u*.62,5.32-v*.36*(1-u*.30)-.05*u,.28+.05*math.sin(u*7+v)),CLOTH,8,4,double=True); m.b((.10,.08,.16),(1.36,4.30,0),IRON); m.b((.03,.075,.14),(1.42,4.28,0),WARM,bev=0)
    # 操作台：三根拉杆、压力表、一只旧汽车座椅。
    m.b((.24,.42,.40),(.38,1.00,-.42),AMBER,bev=.02); m.b((.03,.18,.34),(.50,1.24,-.42),IRON,rot=(0,0,.35)); [dial(m,.525,1.26,-.52+i*.17,.045,.5+i) for i in range(2)]; [m.t([(.34,1.18,-.55+i*.13),(.28+.05*i,1.50,-.55+i*.13)],.012,STEEL,n=5) for i in range(3)]; [m.o(.030,(.28+.05*i,1.51,-.55+i*.13),(RED,'plain:e8c040',INK)[i],n=1) for i in range(3)]
    m.b((.36,.10,.36),(.30,.98,.42),LEATHER,bev=.03,seg=2); m.b((.09,.42,.36),(.12,1.20,.42),LEATHER,rot=(0,0,.15),bev=.03,seg=2)
    # 油管、地上的废泥和碎矿。
    for z,s in((-.18,1),(.18,-1)): m.t([(-.3,1.10,z*2.2),(.35,.95,z*2),(.80,1.4,z*1.6),(.86,2.2,z*1.5),(.95,2.95,z*.9)],.024,INK,n=4)
    m.sheet(lambda u,v:(1.05+math.cos(u*2*PI)*(.20+.52*v)*(1+.12*math.sin(u*19)),.17*math.sin(min(1,(1-v)*1.3)*PI/2)*(1-.2*math.sin(u*13)),math.sin(u*2*PI)*(.20+.52*v)*(1+.10*math.sin(u*15+1))),'plain:6a5a44',15,4,double=True); ores(m,(1.65,.0,.75),.40,.14,7,3,.11)
def yard_rig_bit(m):
    """钻机的液压马达和一根粗螺旋钻杆，原点在马达正中，往下伸 2.9。"""
    m.b((.40,.36,.40),(0,0,0),AMBER,bev=.04,seg=2); [m.b((.42,.02,.36),(0,-.10+i*.06,0),INK,bev=0) for i in range(4)]; m.c(.13,.16,(0,.24,0),IRON,n=12); ring(m,(0,.38,0),.06,.018,STEEL,n=10,axis='z'); m.c(.11,.12,(0,-.23,0),BRASS,n=12); [m.c(.022,.03,(math.cos(a)*.13,-.19,math.sin(a)*.13),STEEL,n=6,bev=0) for a in[i*PI/3 for i in range(6)]]
    m.c(.052,2.45,(0,-1.52,0),STEEL,n=10,bev=0); turns=7; n=84; m.sheet(lambda u,v:(lambda a,q:(math.cos(a)*q,-.62-u*2.05,math.sin(a)*q))(u*turns*2*PI,.045+v*(.150+.02*math.sin(u*PI))),'metal:8a7f72',n,1,double=True)
    m.c(.01,.24,(0,-2.79,0),BRASS,r2=.13,n=8,bev=0); [m.b((.05,.09,.03),(math.cos(a)*.13,-2.68,math.sin(a)*.13),STEEL,rot=(0,-a,.4)) for a in[i*2*PI/3 for i in range(3)]]
def diesel(m,on):
    """坑边那台能关的柴油机：木头滑橇上一台老单缸机，大飞轮，红拉杆，旁边一只油桶。朝 +x 是操作面。长 2.0、宽 1.1、高 1.5。"""
    for x in(-.38,.38): m.b((.16,.14,2.1),(x,.07,0),DARK,bev=.02)
    [m.b((.95,.08,.16),(0,.17,z),OAK,bev=.01) for z in(-.80,-.1,.62)]
    m.b((.56,.50,1.00),(0,.48,-.18),'paint:4f6b4a',bev=.05,seg=2); m.b((.40,.34,.46),(0,.90,-.30),'paint:4f6b4a',bev=.04); [m.b((.44,.020,.50),(0,.80+i*.055,-.30),IRON,bev=0) for i in range(6)]; m.c(.10,.10,(0,1.14,-.30),IRON,n=10)
    ring(m,(0,.62,.50),.42,.055,RUSTY,n=22,axis='z',seg=6); [m.b((.80,.06,.04),(0,.62,.50),RUSTY,rot=(0,0,a),bev=0) for a in(0,PI/3,2*PI/3)]; m.c(.09,.16,(0,.62,.50),IRON,rot=(PI/2,0,0),n=10)
    m.t([(-.14,1.02,-.42),(-.30,1.15,-.44),(-.32,1.72,-.44)],.045,RUSTY,n=8); m.t([(-.32,1.70,-.44),(-.32,1.76,-.44)],.054,OILY,n=8); m.c(.13,.34,(.0,1.06,-.62),COAL,rot=(PI/2,0,0),n=12)
    # 操作面：表、一盏灯、一根红拉杆。开着时拉杆朝上、灯是绿的。
    m.b((.05,.42,.46),(.32,.98,.02),IRON,bev=.01); [dial(m,.355,1.08,-.08+i*.17,.052,(.9 if on else 2.6)+i*.4) for i in range(2)]; m.o(.040,(.355,.92,-.10),GREEN_ON if on else 'glow:c8321e',n=2); m.b((.03,.24,.05),(.35,.94,.12),INK,bev=0)
    a=.55 if on else -.55; m.t([(.36,.94,.12),(.52,.94+a*.42,.12)],.016,STEEL,n=6); m.o(.046,(.535,.94+a*.46,.12),RED,n=1)
    m.b((.02,.16,.30),(.352,.66,-.10),'paint:e0b02c',bev=0); [m.b((.022,.16,.035),(.353,.66,-.20+i*.10),INK,rot=(.5,0,0),bev=0) for i in range(3)]
    m.c(.29,.86,(-.05,.43,-1.32),'paint:a8392c',n=18,bev=.01); [ring(m,(-.05,y,-1.32),.295,.016,RUSTY,n=18) for y in(.04,.30,.58,.86)]; m.t([(-.05,.88,-1.25),(-.05,1.02,-1.10),(0,.92,-.75),(0,.80,-.52)],.018,INK,n=5)
    m.t([(-.20,.30,.30),(-.45,.10,.80),(-.62,.03,1.10)],.026,INK,n=5); m.t([(-.10,.30,.30),(-.38,.08,.85),(-.55,.025,1.12)],.020,'rubber:7a2a1e',n=5)
    m.b((.06,.05,.26),(.16,.265,.85),STEEL,rot=(0,.5,0)); m.sheet(lambda u,v:(.30+math.cos(u*2*PI)*.34*v,.012,-.95+math.sin(u*2*PI)*.26*v*(1+.2*math.sin(u*14))),OILY,16,2)
def yard_diesel(m): diesel(m,True)
def yard_diesel_off(m): diesel(m,False)
def bucket(m,at=(0,0,0),tilt=0.):
    """铆起来的铁斗，口宽底窄，外面箍三道，刷着红手印似的几道漆。at 是斗底正中。"""
    x,y,z=at; c,s=math.cos(tilt),math.sin(tilt); P=lambda p:(x+p[0]*c-p[1]*s,y+p[0]*s+p[1]*c,z+p[2]); R=lambda t:.50+.24*t
    m.sheet(lambda u,v:P((math.cos(u*2*PI)*R(1-v),1.05*(1-v),math.sin(u*2*PI)*R(1-v))),RUSTY,16,3,double=True); m.sheet(lambda u,v:P((math.cos(u*2*PI)*.50*v,.01,math.sin(u*2*PI)*.50*v)),IRON,16,1,double=True)
    for t,r in((.04,.030),(.52,.024),(1.0,.038)): m.t([P((math.cos(i*PI/8)*R(t)*1.01,1.05*t,math.sin(i*PI/8)*R(t)*1.01)) for i in range(17)],r,IRON,n=6)
    [m.o(.022,P((math.cos(i*PI/8+.2)*(R(t)+.012),1.05*t,math.sin(i*PI/8+.2)*(R(t)+.012))),STEEL,n=1) for i in range(16) for t in(.14,.62)]
    [m.t([P((math.cos(a+.0)*(R(.30)+.015),.32,math.sin(a)*(R(.30)+.015))),P((math.cos(a+.05)*(R(.85)+.015),.90,math.sin(a+.05)*(R(.85)+.015)))],[.045,.030],'plain:a8301e',n=4) for a in(-.25,-.05,.15,.36)]
    return P
def yard_ore_bucket(m):
    """吊着的矿石斗：原点在吊钩，斗底在下面 2.2 米，直径 1.5，装满了矿石。"""
    P=bucket(m,(0,-2.2,0)); ores(m,(0,-1.32,0),.56,.36,20,5,.18)
    for a in(PI/4,3*PI/4,5*PI/4,7*PI/4):
        p,q=V((math.cos(a)*.74,-1.15,math.sin(a)*.74)),V((0,-.16,0)); k=22; m.t([tuple(p.lerp(q,i/k)) for i in range(k+1)],[.030 if i%2 else .014 for i in range(k+1)],STEEL,n=5)
    ring(m,(0,-.13,0),.07,.022,STEEL,n=12,axis='z'); m.t([(0,.06,0),(0,-.04,0),(.055,-.10,0),(.04,-.17,0),(-.03,-.17,0)],[.030,.034,.032,.026,.008],IRON,n=6)
def yard_ore_spill(m):
    """砸下来以后：斗歪倒在地上，矿石撒了一地。原点在地面，占地直径约 3 米。"""
    bucket(m,(.45,.42,0),1.25); ores(m,(-1.0,.0,0),.85,.42,22,6,.20); ores(m,(.6,.0,.9),.5,.10,7,7,.12); ores(m,(.5,.0,-.9),.5,.08,6,8,.12); m.t([(.9,.95,.1),(.6,1.05,.5),(.2,.30,.95),(-.3,.05,1.25),(-.9,.04,1.15)],.020,'cloth:a08858',n=5)
def yard_ore_crane(m):
    """坑边的吊臂：两根圆木立柱，一根横梁往 +x 伸出 3.0 米，矿石斗挂在 (3.0, 3.35, 0)；绳子绕过滑轮，绑在后面 (-1.5, 0.7, 0) 的木桩上，砍那里。"""
    for z in(-.85,.85): log(m,(-.15,0,z),(0,3.75,z*.42),.105); log(m,(-1.35,0,z*.9),(-.10,2.6,z*.55),.075)
    log(m,(-.75,3.55,0),(3.25,3.62,0),.115); log(m,(0,3.42,-.60),(0,3.42,.60),.085); log(m,(-.05,2.45,0),(1.55,3.50,0),.070)
    for x,z in((0,-.36),(0,.36),(0,0)): ring(m,(x,3.50,z),.145,.026,'cloth:a08858',n=12,axis='z' if z==0 else 'x')
    for x in(3.0,-.55): [m.b((.16,.26,.025),(x,3.42,z),IRON) for z in(-.07,.07)]; m.c(.12,.09,(x,3.40,0),STEEL,rot=(PI/2,0,0),n=12)
    m.t([(3.0,3.29,0),(2.9,3.50,.0),(1.4,3.44,.0),(-.4,3.46,0),(-.66,3.34,0),(-1.10,1.9,0),(-1.5,.74,0)],.022,'cloth:b89a62',n=5)
    log(m,(-1.5,0,0),(-1.56,1.0,0),.095); [ring(m,(-1.53,.60+i*.045,0),.112,.024,'cloth:b89a62',n=12) for i in range(5)]; m.t([(-1.42,.64,.05),(-1.36,.40,.16),(-1.30,.05,.24)],[.022,.022,.010],'cloth:b89a62',n=5); m.t([(-1.53,.88,.10),(-1.50,.72,.17),(-1.52,.52,.16)],[.018,.016,.004],CLOTH,n=4)
    m.b((.03,.26,.40),(-.02,1.55,-.78),DARK,rot=(.1,0,0)); m.b((.032,.20,.34),(-.0,1.55,-.78),'paint:e0b02c',rot=(.1,0,0),bev=0); [m.b((.034,.035,.16),(.004,1.55+.03*q,-.78),CLOTH.replace('cloth','plain'),rot=(q*.75,0,0),bev=0) for q in(-1,1)]
if __name__=='__main__': run(globals())
