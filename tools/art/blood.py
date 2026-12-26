"""六个首领的血样，和合成机旁边插试管的架子。
用法：python blood.py <输出目录> [名字…]
blood_ 加首领编号是掉在地上的血样，高约 0.6 米，底在 0，正面朝 -Y。六份的瓶子形状、血的颜色、身上的零碎都不一样。
blood_rack 是空架子，blood_tube_ 加首领编号是交了血以后叠上去的一支，原点和架子相同。"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from scrap import *
STEELY='metal:8d9499'; BRASSY='metal:b98a3c'; CORK='wood:8a6238'; EMPTY='glass:2b4148'; GLINT='plain:dfe9ea'; TAR='plain:17130f'; FUR=('cloth:6d6a66','cloth:57534f','cloth:85807a'); WEED=('cloth:3d5a34','cloth:55743f')
# 血的颜色：[亮的, 暗的]
BLOOD=dict(captain=('glow:7a4dff','glow:4a25b8'),croaker=('glow:7fe01c','glow:4a9410'),alpha=('glow:5fe0ff','glow:2396c4'),oiler=('glow:ff7a12','glow:b83c06'),foreman=('glow:e01628','glow:8e0a18'),zero=('glow:ffe23a','glow:d09a10'))
ORDER=('croaker','oiler','alpha','captain','foreman','zero')
def lathe(m,prof,mt,at=(0,0,0),n=14,rot=(0,0,0),smooth=True):
    """轮廓 [(半径,高)…] 转一圈，从下往上写。"""
    bm=bmesh.new(); rows=[]
    for r,z in prof: rows.append([bm.verts.new((0,0,z))] if r==0 else [bm.verts.new((r*math.cos(i*2*PI/n),r*math.sin(i*2*PI/n),z)) for i in range(n)])
    for a,b in zip(rows,rows[1:]):
        for i in range(n):
            j=(i+1)%n
            if len(a)==1 and len(b)==1: continue
            if len(a)==1: bm.faces.new((a[0],b[j],b[i]))
            elif len(b)==1: bm.faces.new((a[i],a[j],b[0]))
            else: bm.faces.new((a[i],a[j],b[j],b[i]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,mt,smooth,Matrix.Translation(V(at))@Euler(rot).to_matrix().to_4x4())
def ring(m,r,z,t,mt,at=(0,0),n=12): m.tube([(at[0]+r*math.cos(i*2*PI/n),at[1]+r*math.sin(i*2*PI/n),z) for i in range(n+1)],[t]*(n+1),mt,n=5)
def gleam(m,x,y,z0,z1,w=.022):
    """瓶子上的一道高光。"""
    flat(m,[(x-w/2,y,z0),(x+w/2,y,z0+.02),(x+w/2,y,z1),(x-w/2,y,z1-.02)],GLINT)
def slab(m,pts,y,t,mt):
    """正面看是 pts 围成的一块板，厚 t，前脸在 y。"""
    bm=bmesh.new(); a=[bm.verts.new((x,y,z)) for x,z in pts]; b=[bm.verts.new((x,y+t,z)) for x,z in pts]; n=len(pts)
    bm.faces.new(a); bm.faces.new(b[::-1]); [bm.faces.new((a[i],b[i],b[(i+1)%n],a[(i+1)%n])) for i in range(n)]
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,mt,False,Matrix())
def bubbles(m,pts,mt):
    for x,y,z,r in pts: m.ball(r,(x,y,z),mt,n=1)

def captain(m):
    """方瓶子，外面夹着他那面盾的一角，还别着警徽。"""
    a,b=BLOOD['captain']; m.box((.24,.24,.10),(0,0,.09),b,bev=.03,sub=0); m.box((.25,.25,.26),(0,0,.25),a,bev=.035,sub=0); lathe(m,[(.10,.38),(.055,.44),(.055,.49)],EMPTY,n=10); lathe(m,[(0,.48),(.075,.48),(.075,.56),(0,.57)],'metal:3a4048',n=8,smooth=False)
    m.box((.30,.30,.035),(0,0,.02),'metal:3a4048',bev=.008,sub=0); m.box((.29,.29,.03),(0,0,.385),'metal:3a4048',bev=.008,sub=0)
    for x in(-1,1):
        for y in(-1,1): m.tube([(x*.135,y*.135,.02),(x*.135,y*.135,.39)],[.014]*2,'metal:59616a',n=5)
    slab(m,[(-.21,.03),(.06,.0),(.10,.17),(.02,.24),(-.06,.33),(-.20,.29)],-.178,.022,'paint:2c3a4e'); m.box((.20,.012,.055),(-.075,-.182,.12),'paint:e8e4d8',rot=(0,-.08,0),bev=0,sub=0)
    star=[(.055*(1 if i%2==0 else .45)*math.sin(i*PI/5)+.115,.30+.055*(1 if i%2==0 else .45)*math.cos(i*PI/5)) for i in range(10)]; slab(m,star,-.172,.02,'metal:e0b040')
    gleam(m,.08,-.128,.16,.23)
def croaker(m):
    """圆鼓鼓的烧瓶，绿血冒泡，缠着水草，像他的喉囊。"""
    a,b=BLOOD['croaker']; lathe(m,[(0,.03),(.12,.035),(.20,.10)],b); lathe(m,[(.20,.10),(.225,.19),(.20,.28)],a); lathe(m,[(.20,.28),(.14,.345),(.065,.39),(.06,.49)],EMPTY); lathe(m,[(0,.281),(.199,.281)],b)
    ring(m,.066,.49,.014,EMPTY,n=10); lathe(m,[(0,.47),(.05,.47),(.066,.56),(0,.57)],CORK,n=8)
    bubbles(m,[(.10,-.185,.17,.035),(-.07,-.205,.12,.026),(.02,-.20,.24,.028),(-.15,-.13,.22,.030),(.17,-.10,.24,.022)],'glow:c8ff70')
    for k in range(3): m.tube([(.232*math.cos(t*2*PI/12+k),.232*math.sin(t*2*PI/12+k),.12+.05*k+.05*math.sin(t*2*PI/12*2+k)) for t in range(13)],[.013]*13,WEED[k%2],n=4)
    for x,z,l in((-.10,.05,.16),(.13,.06,.13),(.02,.02,.10)): flat(m,[(x-.03,-.20,z+.10),(x+.03,-.20,z+.10),(x+.02,-.27,z-.01),(x-.012,-.30,-.0)],WEED[0],True)
    ring(m,.15,.02,.022,'metal:6a4a2a'); m.tube([(-.05,-.05,.40),(-.09,-.08,.33),(-.06,-.13,.31)],[.012]*3,WEED[1],n=4); gleam(m,-.10,-.176,.20,.26)
def alpha(m):
    """又细又长的冰蓝瓶子，裹着狼毛，挂两颗狼牙。"""
    a,b=BLOOD['alpha']; lathe(m,[(0,.05),(.06,.06),(.092,.12),(.092,.44)],a,n=12); lathe(m,[(.092,.30),(.094,.302),(.094,.345),(.092,.347)],b,n=12); lathe(m,[(.092,.44),(.092,.50),(.05,.55),(.05,.60)],EMPTY,n=12); lathe(m,[(0,.441),(.09,.441)],b,n=12); lathe(m,[(0,.59),(.07,.59),(.07,.65),(0,.66)],STEELY,n=8)
    rs=random.Random(4)
    for r in range(3):
        for i in range(11): t=i*2*PI/11+r*.3; z=.20-r*.055; spike(m,(.075*math.cos(t),.075*math.sin(t),z),((.17+.03*r)*math.cos(t),(.17+.03*r)*math.sin(t),max(.02,z-.13-rs.uniform(0,.05))),.034,FUR[(i+r)%3],4)
    m.tube([(.10*math.cos(i*2*PI/10),.10*math.sin(i*2*PI/10),.215) for i in range(11)],[.016]*11,'cloth:4f3323',n=5)
    for x,l in((-.045,.15),(.05,.12)): m.tube([(x,-.115,.215),(x,-.135,.215-l*.5),(x*1.35,-.115,.215-l)],[.022,.018,.002],'plain:efe6cc',n=6); ring(m,.020,.215,.006,BRASSY,at=(x,-.115),n=6)
    for x,y,h,t in((.10,.06,.24,.35),(-.11,.05,.18,-.4),(.02,.11,.28,.08)): q=V((math.sin(t),0,math.cos(t))); spike(m,V((x,y,.0)),V((x,y,.0))+q*h,.045,'glass:bfeefa',5)
    gleam(m,.03,-.094,.27,.42)
def oiler(m):
    """矮胖的油桶瓶，外面结着黑油壳，裂缝里透出火光。"""
    a,b=BLOOD['oiler']; lathe(m,[(0,.03),(.19,.03),(.20,.06),(.20,.36),(.17,.41),(.07,.43)],a,n=14); lathe(m,[(.07,.42),(.07,.47)],'metal:5f3a26',n=8); lathe(m,[(0,.46),(.10,.46),(.10,.52),(0,.53)],'paint:a8321f',n=6,smooth=False)
    for z in(.045,.215,.375): lathe(m,[(.205,z-.014),(.218,z),(.205,z+.014)],'metal:4a2c1c',n=14)
    rs=random.Random(9)
    for i in range(15):
        t=i*2.4; z=.08+.27*((i*7)%15)/15; o=V((math.cos(t)*.198,math.sin(t)*.198,z)); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=1,radius=rs.uniform(.045,.075)); m.add(bm,TAR,False,Matrix.Translation(o)@Euler((0,0,t)).to_matrix().to_4x4()@Matrix.Diagonal(V((.35,1.0,1.25,1))))
    for x,z in((-.09,.42),(.12,.41),(.02,.43)): m.tube([(x,-.13,z),(x*1.2,-.205,z-.06),(x*1.2,-.215,z-.20)],[.030,.024,.012],TAR,n=5)
    m.tube([(.12,.0,.45),(.24,-.0,.50),(.27,-.0,.40)],[.014]*3,'metal:5f3a26',n=5)
    for k,c in((1,'glow:ffb020'),(.6,'glow:fff0a0')): flat(m,[(-.0+q*k,-.222-.004*(k<1),.10+w*k) for q,w in((-.05,0),(.05,0),(.065,.06),(.03,.10),(.02,.17),(-.02,.11),(-.06,.075))],c,True)
def foreman(m):
    """粗瓶子锁在锈钢筋笼里，扣着半顶安全帽。"""
    a,b=BLOOD['foreman']; lathe(m,[(0,.05),(.12,.05),(.135,.08),(.135,.17)],b,n=12); lathe(m,[(.135,.17),(.135,.38)],a,n=12); lathe(m,[(.135,.38),(.135,.43),(.08,.46)],EMPTY,n=12); lathe(m,[(0,.381),(.133,.381)],b,n=12)
    for i in range(6): t=i*2*PI/6+PI/6; x,y=math.cos(t),math.sin(t); m.tube([(x*.185,y*.185,.0),(x*.175,y*.175,.24),(x*.185,y*.185,.44+.05*(i%2)),(x*.21,y*.21,.50+.07*(i%3))],[.017]*4,RUSTS[i%3],n=5)
    for z in(.07,.25,.41): ring(m,.185,z,.014,RUSTS[1])
    m.box((.40,.40,.05),(0,0,.02),'stone:8f8a80',rot=(0,0,.25),bev=.012,sub=0)
    lathe(m,[(.215,.455),(.165,.47),(.155,.53),(.11,.585),(0,.605)],'paint:e0a51c',n=14,rot=(-.10,.10,0)); m.box((.05,.30,.02),(.055,0,.598),'paint:b97e12',rot=(-.10,.14,0),bev=0,sub=0)
    chain(m,(-.16,-.19,.36),(.16,-.19,.36),.10,8,r=.02); gleam(m,-.05,-.140,.13,.22)
def zero(m):
    """金黄的安瓿，夹在两圈铜线圈中间，包着撕下来的防护服，往外迸电。"""
    a,b=BLOOD['zero']; lathe(m,[(0,.10),(.07,.115),(.115,.17),(.122,.22)],b,n=12); lathe(m,[(.122,.22),(.125,.27),(.105,.37),(.045,.43)],a,n=12); lathe(m,[(.045,.43),(.04,.50),(.055,.53),(0,.60)],EMPTY,n=10)
    for z0 in(.06,.42):
        m.tube([(.15*math.cos(i*2*PI/9),.15*math.sin(i*2*PI/9),z0+i*.0030) for i in range(28)],[.013]*28,'metal:c06a2c',n=4); lathe(m,[(.12,z0-.02),(.18,z0-.02),(.18,z0-.005),(.12,z0-.005)],'metal:2d3035',n=12)
    lathe(m,[(0,0),(.20,0),(.21,.02),(.19,.045),(0,.045)],'metal:2d3035',n=12)
    for i in range(3): t=i*2*PI/3+PI/2+.35; x,y=math.cos(t)*.185,math.sin(t)*.185; m.tube([(x,y,.03),(x,y,.50)],[.014]*2,STEELY,n=6); m.ball(.026,(x,y,.51),'metal:c06a2c',n=1)
    # 防护服的破布和辐射牌
    flat(m,[(-.20,-.165,.17),(.03,-.20,.13),(.20,-.15,.18),(.17,-.18,.03),(.09,-.205,.06),(.03,-.215,-.0),(-.05,-.21,.05),(-.13,-.19,.0)],'cloth:dba81e',True); m.box((.11,.012,.11),(-.02,-.214,.115),'paint:1d1e20',rot=(0,.78,0),bev=0,sub=0); m.box((.082,.012,.082),(-.02,-.219,.115),'paint:f2c21c',rot=(0,.78,0),bev=0,sub=0); m.box((.016,.012,.045),(-.02,-.226,.124),INK,bev=0,sub=0); m.box((.016,.012,.012),(-.02,-.226,.088),INK,bev=0,sub=0)
    for s in(-1,1): p=[(s*.12,-.03,.42),(s*.19,-.05,.37),(s*.15,-.06,.33),(s*.235,-.05,.26),(s*.185,-.05,.23),(s*.25,-.03,.15)]; m.tube(p,[.004,.013,.010,.013,.009,.002],'glow:bff4ff',n=4)

# ---- 架子 ----
GAP=.27; SLOT=[(i-2.5)*GAP for i in range(6)]; TUBE=(.62,1.18); FRONT=-.02
def rack(m):
    """拿水管、铁皮和旧仪表焊的架子，六根空玻璃管，每根底下一盏灭着的灯，后面拉着管子。"""
    for s in(-1,1):
        m.tube([(s*.86,.16,0),(s*.86,.16,1.42)],[.035]*2,'metal:59616a',n=8); m.tube([(s*.86,-.20,0),(s*.86,-.20,.50),(s*.86,.16,.64)],[.030]*3,'metal:59616a',n=8); m.box((.12,.50,.03),(s*.86,-.02,.015),IRON,bev=0,sub=0); m.cyl(.05,.05,(s*.86,.16,1.44),RUSTS[1],n=8,bev=0,sub=0)
    m.box((1.86,.46,.10),(0,-.02,.52),'metal:4b5056',bev=.02,sub=0); m.box((1.90,.05,.13),(0,-.26,.52),YEL.replace('lacquer','paint'),bev=.01,sub=0)
    for i in range(13): m.box((.055,.012,.15),((i-6)*.145,-.288,.52),INK,rot=(0,.6,0),bev=0,sub=0)
    m.box((1.80,.05,.62),(0,.19,.92),'metal:3b4247',bev=.01,sub=0); m.box((1.78,.30,.07),(0,.02,1.25),'metal:4b5056',bev=.015,sub=0); m.box((1.0,.04,.20),(0,.12,1.40),'paint:e8e0cc',bev=.01,sub=0); m.box((.86,.012,.030),(0,.095,1.44),'paint:a8321f',bev=0,sub=0); m.box((.60,.012,.022),(-.13,.095,1.385),INK,bev=0,sub=0)
    for k,x in enumerate(SLOT):
        lathe(m,[(0,TUBE[0]-.03),(.055,TUBE[0]-.01),(.074,TUBE[0]+.05),(.074,TUBE[1])],EMPTY,at=(x,FRONT,0),n=10); lathe(m,[(.095,.57),(.10,.60),(.085,.64),(.074,.64)],STEELY,at=(x,FRONT,0),n=10); lathe(m,[(.080,1.14),(.096,1.16),(.096,1.215),(0,1.215)],STEELY,at=(x,FRONT,0),n=10)
        m.cyl(.028,.03,(x,-.255,.595),'plain:33383a',n=8,bev=0,sub=0); m.box((.15,.012,.05),(x,-.165,.578),BLOOD[ORDER[k]][1].replace('glow','paint'),bev=0,sub=0); gleam(m,x-.035,FRONT-.077,.75,1.05,.016)
        m.tube([(x,.02,1.28),(x,.10,1.36+.04*(k%2)),(x*.9,.24,1.30),(x*.8,.25,.90)],[.018]*4,('rubber:23262b','rubber:7a2a22')[k%2],n=5)
    m.box((.34,.24,.34),(.62,.02,.30),'paint:5d7a7c',bev=.02,sub=0); m.box((.22,.012,.12),(.62,-.105,.36),INK,bev=0,sub=0); [m.box((.03,.02,.03),(.54+.05*i,-.11,.23),mt,bev=0,sub=0) for i,mt in enumerate((RUSTS[0],YEL.replace('lacquer','paint'),STEELY,'paint:a8321f'))]
    tin(m,.62,.42,(-.45,-.16,.24),RUSTS[1],n=6); m.cyl(.13,.36,(-.60,.05,.20),RUSTS[2],n=10,bev=.01,sub=0)
def filled(kind):
    """插进架子的一支：发亮的血，底下的灯亮了，管口挂着那个首领的小零碎。"""
    def make(m):
        x=SLOT[ORDER.index(kind)]; a,b=BLOOD[kind]
        lathe(m,[(0,TUBE[0]-.035),(.060,TUBE[0]-.012),(.080,TUBE[0]+.05),(.080,1.06)],a,at=(x,FRONT,0),n=10); lathe(m,[(0,1.061),(.079,1.061)],b,at=(x,FRONT,0),n=10); gleam(m,x-.035,FRONT-.084,.72,1.0,.018)
        bubbles(m,[(x+.03,FRONT-.075,.76,.014),(x+.015,FRONT-.078,.88,.018),(x+.04,FRONT-.068,.98,.012)],b); m.cyl(.034,.045,(x,-.255,.60),a,n=8,bev=.008,sub=0); m.box((.155,.016,.055),(x,-.166,.578),a,bev=0,sub=0)
        y=-.13
        if kind=='captain': flat(m,[(x-.065,y,1.30),(x+.065,y,1.30),(x+.065,y,1.20),(x,y,1.13),(x-.065,y,1.20)],'paint:2c3a4e',True); m.box((.10,.012,.022),(x,y-.008,1.235),'paint:e8e4d8',bev=0,sub=0)
        if kind=='croaker': [flat(m,[(x+q,y,1.28),(x+q+.035,y,1.28),(x+q+.03,y-.02,1.14-l),(x+q+.008,y-.02,1.10-l)],WEED[i%2],True) for i,(q,l) in enumerate(((-.07,.02),(-.02,.06),(.03,.0)))]
        if kind=='alpha': [m.tube([(x+q,y,1.28),(x+q,y-.02,1.21),(x+q*1.4,y,1.13)],[.022,.018,.002],'plain:efe6cc',n=6) for q in(-.035,.035)]
        if kind=='oiler': flat(m,[(x-.05,y,1.16),(x+.05,y,1.16),(x+.065,y,1.22),(x+.03,y,1.27),(x+.015,y,1.36),(x-.025,y,1.28),(x-.06,y,1.235)],'glow:ffb020',True)
        if kind=='foreman': lathe(m,[(.085,0),(.062,.012),(.055,.045),(0,.075)],'paint:e0a51c',at=(x,y+.0,1.17),n=10)
        if kind=='zero': flat(m,[(x+.03,y,1.34),(x-.055,y,1.23),(x-.005,y,1.23),(x-.03,y,1.12),(x+.055,y,1.25),(x+.005,y,1.25)],'glow:fff27a',True)
    return make
THINGS=dict(blood_captain=captain,blood_croaker=croaker,blood_alpha=alpha,blood_oiler=oiler,blood_foreman=foreman,blood_zero=zero,blood_rack=rack)
THINGS|={'blood_tube_'+k:filled(k) for k in ORDER}
if __name__=='__main__':
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in sys.argv[2:] or THINGS:
        m=Model(n); THINGS[n](m); m.export(OUT+n+'.glb',rays=20,ground=n=='blood_rack',dist=.9 if n=='blood_rack' else .3)
