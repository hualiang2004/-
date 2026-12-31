"""丧尸巢穴：靠墙长的黑菌壳，中间裂开露出会跳的心。python3 tools/art/nest.py 输出文件夹 [名字…]
坐标和 yard.py 一样。巢穴和墙上的菌壳背面平，贴着 x=0 的墙往 +x 长；心单独一个模型，原点在心的正中，挂在 HEART 上，跟着心跳缩放。
地上的菌脉长 3 米，粗的一头在 -x，朝着巢穴。名字带 _d 的是打掉以后发灰的样子。
"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from swamp import *
HEART=(.62,1.22,0) # 心挂在这儿
LIVE=dict(crust='plain:2b2430',crust2='plain:43323f',lip='plain:6e2f3a',root='plain:382a30',tip='glow:ff5a2c',bone='plain:d9ceb0',shelf='plain:5a4038',rim='plain:c98a5a')
DEAD=dict(crust='plain:4a4744',crust2='plain:5c5852',lip='plain:6e6660',root='plain:54504a',tip='plain:7a746a',bone='plain:b8b09c',shelf='plain:66605a',rim='plain:8c8476')
def lump(a,b,seed): return .5*math.sin(a*3+seed)+.3*math.sin(a*7-b*5+seed*2)+.25*math.sin(b*9+seed*3)
def husk(m,W,H,D,mt,seed,hole=0.,y0=0.,nx=26,ny=18,oy=None,rag=0.):
    """靠墙的一大坨，宽 W、高 H、往外鼓 D。hole 是正中裂口的大小，壳从裂口边往里卷。"""
    oy=H*.51 if oy is None else oy
    def f(u,v):
        a=u*2*PI; r=hole+(1-hole)*v; c,s=math.cos(a),math.sin(a); k=1+.07*lump(a,v*3,seed)*(.4+v)
        jag=1+(.16*math.sin(a*5+seed)+.10*math.sin(a*11))*(1-v)**2
        k*=1+rag*v*(.55*math.sin(a*3+seed)+.35*math.sin(a*7+seed*2)); z=c*W/2*r*k*jag; y=oy+s*H/2*r*k*jag; x=D*max(0,1-r**2.3)**.62*(1+.10*lump(a*2,v*6,seed+4))
        if hole and v<.14: x-=(.14-v)/.14*D*.32
        return (max(x,0),max(y,y0),z)
    m.sheet(lambda u,v:f(1-u,v),mt,nx,ny); return f
def shelf(m,at,a,r,c,tilt=.15):
    """一层檐一样的菌子，朝 a 方向伸出来。"""
    def f(u,v): t=(u-.5)*PI*.95; q=r*v*(1+.08*math.sin(t*7)); return (at[0]+math.cos(t)*q*.95,at[1]+.05*r*math.sin(v*PI)+tilt*q*.5,at[2]+math.sin(t)*q*1.15)
    m.sheet(f,c['shelf'],6,2,double=True); m.t([f(i/6,1) for i in range(7)],[.012+.018*r*3*math.sin(i/6*PI) for i in range(7)],c['rim'],n=4)
def root(m,a,b,r0,r1,c,seed=1,lift=.10,n=9,mt=None,k=5):
    """贴着地爬的一根，弯弯扭扭。"""
    a,b=V(a),V(b); d=b-a; s=V((-d.z,0,d.x)); s=s.normalized() if s.length>.01 else V((0,0,1)); P=[]
    for i in range(n+1): t=i/n; P.append(tuple(a+d*t+s*(.10*d.length*math.sin(t*6.5+seed)*math.sin(t*PI))+V((0,lift*math.sin(t*PI)*(1+.5*math.sin(t*11+seed)),0))))
    m.t(P,[(r0+(r1-r0)*i/n)*(1+.16*math.sin(i*2.1+seed)) for i in range(n+1)],mt or c['root'],n=k); return P
def hand(m,at,d,c,s=1.):
    """从壳里伸出来的一只手。"""
    p=V(at); d=V(d).normalized(); q=p+d*.42*s; m.t([tuple(p),tuple(p+d*.22*s+V((0,.03,0))),tuple(q)],[.050*s,.044*s,.034*s],'plain:7d8468' if c is LIVE else c['crust2'],n=6)
    side=d.cross(V((0,1,0))).normalized(); up=side.cross(d)
    for i in range(4): e=(i-1.5)*.030*s; m.t([tuple(q+side*e*.7),tuple(q+d*.09*s+side*e*1.6+up*.03*s),tuple(q+d*.15*s+side*e*2.0-up*.03*s)],[.017*s,.014*s,.007*s],'plain:7d8468' if c is LIVE else c['crust2'],n=4)
def nest(m,c,broken):
    q=random.Random(3); f=husk(m,2.7,2.55,1.02,c['crust'],2,hole=.50 if broken else .36,nx=24,ny=13)
    # 裂口里头：发红的肉衬；打破以后只剩一个黑窟窿。
    m.sheet(lambda u,v:(.20+.26*(1-v)**2*(0 if broken else 1),1.30-math.sin(u*2*PI)*.80*v,math.cos(u*2*PI)*.84*v),'plain:1c1618' if broken else 'plain:7a2430',16,4)
    # 裂口一圈翻起来的边和獠牙一样的骨刺，往里合。
    R=lambda a:f(a/(2*PI),.13)
    m.t([R(i*2*PI/20) for i in range(21)],[.055+.030*math.sin(i*2.3) for i in range(21)],c['lip'],n=5)
    for i in range(11):
        a=i*2*PI/11+.2; p=V(R(a)); inn=V((0,1.30-p.y,-p.z)).normalized(); L=(.40,.26,.34,.22,.38)[i%5]*(.6 if broken and i%2 else 1)
        if broken and i%3==0: continue
        if broken: inn=-inn*.6+V((.8,0,0))
        m.t([tuple(p-inn*.10),tuple(p+inn*L*.5+V((.12,0,0))),tuple(p+inn*L+V((.05,0,0)))],[.055,.036,.004],c['bone'],n=5)
    # 外面一片片硬壳，像瓦一样叠着。
    for i in range(13):
        a=i*2.4+.4; v=.42+.42*((i*.618)%1); p=V(f((a/(2*PI))%1,v)); out=V((.55,.25+math.sin(a)*.5,math.cos(a))).normalized()
        r=q.uniform(.20,.34); s=out.cross(V((0,1,0))).normalized(); up=s.cross(out).normalized()
        m.sheet(lambda x,y,p=p,s=s,up=up,out=out,r=r:tuple(p+s*(x-.5)*2*r*math.cos((y-.4)*1.5)+up*(.5-y)*1.8*r+out*(.05+.16*r*math.cos((x-.5)*3)+.30*r*y*y)),c['crust2'] if i%3 else c['crust'],3,2,double=True)
    # 往四周爬的粗筋，顺着墙脚和地面出去。
    for i,(z,x,r) in enumerate(((-1.95,.35,.13),(-1.35,1.25,.12),(-.45,1.75,.10),(.50,1.70,.12),(1.40,1.15,.13),(2.0,.30,.12))):
        s=V((.55 if abs(z)<1 else .30,.50,z*.42)); root(m,tuple(s),(x,.02,z),r*1.5,r*.35,c,i,.10,6); root(m,(s.x+.1,.35,z*.5),(x*.85+.25,.01,z*.85+.3),r*.55,r*.12,c,i+7,.05,4,k=4)
    for i,(z,y) in enumerate(((-1.55,2.45),(-.55,2.95),(.75,2.85),(1.65,2.20))): root(m,(.22,1.9,z*.55),(.05,y,z),.11,.03,c,i+3,.0,4)
    if not broken: # 筋里透着光的脓头
        for i in range(12): a=i*2.4+1; v=.30+.5*((i*.37)%1); p=f((a/(2*PI))%1,v); m.o(q.uniform(.045,.085),(p[0]+.02,p[1],p[2]),c['tip'],n=1)
    for at,a,r in(((.62,.62,.92),0,.30),((.52,.88,1.08),0,.22),((.70,.55,-.88),0,.28),((.45,1.95,-.80),0,.26),((.35,2.15,-.62),0,.18),((.52,1.78,.92),0,.20)): shelf(m,at,a,r,c)
    skull(m,.80,.40,-.42,.15); skull(m,.52,2.05,.38,.13)
    hand(m,(.72,.78,.62),(1,.35,.35),c); hand(m,(.55,1.95,-.30),(1,.55,-.3),c,.9); hand(m,(.80,.45,.10),(1,.05,-.35),c)
    if broken: # 翻出来的皮，流干的一摊
        for i in range(9):
            a=i*2*PI/9+.1; p=V(R(a)); c1,s1=math.cos(a),math.sin(a); L=(.42,.30,.50,.34,.26,.46,.32,.40,.36)[i]
            m.sheet(lambda u,v,p=p,c1=c1,s1=s1,L=L:(p.x+.22*math.sin(v*2.4)*L*2,p.y+s1*L*v-.45*v*v*L-c1*(u-.5)*.36*(1-.8*v),p.z+c1*L*v+s1*(u-.5)*.36*(1-.8*v)),c['lip'],2,3,double=True)
        m.sheet(lambda u,v:(1.25+math.cos(u*2*PI)*.70*v*(1+.2*math.sin(u*19)),.015*(1-v)+.012,-math.sin(u*2*PI)*.80*v*(1+.2*math.sin(u*25+1))),'plain:4a2028',14,1)
        for i in range(8): m.o(q.uniform(.04,.10),(1.0+q.uniform(-.3,.6),.03,q.uniform(-.7,.7)),c['crust2'],sc=(1.3,.5,1),n=1)
def yard_nest(m):
    """巢穴，宽约 4、高 2.9、往外 1.9 米。心另挂。"""
    nest(m,LIVE,False)
def yard_nest_b(m): nest(m,DEAD,True)
def yard_nest_heart(m):
    """裂口里那颗心，直径约 1 米：透亮的膜里裹着东西，爬满粗筋。原点在正中。"""
    P=lambda a,v,k=1.:(lambda r,y:(math.cos(a)*r*.82*k,y*k,math.sin(a)*r*k))((.52*math.sin(v*PI)**.72)*(1+.10*math.sin(a*2+1)+.05*math.sin(a*5+v*6)),-.60*math.cos(v*PI)+.05*math.sin(a+1))
    m.sheet(lambda u,v:P(u*2*PI,v),'glow:c8321e',18,12)
    for i in range(9): a=i*2*PI/9; m.t([P(a+.35*math.sin(j*.9+i),.04+j*.115,1.03) for j in range(9)],[.050,.046,.040,.034,.030,.028,.030,.036,.044],'plain:5a1a26',n=5)
    for i in range(16): a=i*2.4; v=.18+.64*((i*.37)%1); m.o(.05+.035*((i*.73)%1),P(a,v,.99),'glow:ffb04a',n=1)
    for i in range(7): a=i*2*PI/7; b=a+.9; m.t([P(a,.30+.06*(i%3),1.03),P((a+b)/2,.42+.05*(i%2),1.04),P(b,.52,1.03)],[.020,.016,.012],'plain:5a1a26',n=4)
    for a,y in((.3,.62),(2.4,.66),(4.4,.60)): m.t([(math.cos(a)*.14,.46,math.sin(a)*.14),(math.cos(a)*.24,y+.10,math.sin(a)*.24),(math.cos(a)*.20-.10,y+.36,math.sin(a)*.34)],[.105,.085,.070],'plain:7a2430',n=7)
def crust(m,W,H,D,seed,c,strands):
    """墙上的一片菌壳，中心在原点，背面贴墙。"""
    q=random.Random(seed); f=husk(m,W,H,D,c['crust'],seed,y0=-9,nx=28,ny=6,oy=0,rag=.42)
    for i in range(7):
        a=i*2.4+seed; p=f((a/(2*PI))%1,.35+.5*((i*.618)%1)); m.o(q.uniform(.07,.15),p,c['crust2'],sc=(.55,1,1),n=1)
    for i in range(3): a=i*2.1+seed; p=f((a/(2*PI))%1,.45); shelf(m,(p[0]-.02,p[1],p[2]),0,q.uniform(.13,.24),c)
    if c is LIVE: [m.o(q.uniform(.025,.05),f(((i*2.4+seed)/(2*PI))%1,.2+.6*((i*.37)%1)),c['tip'],n=1) for i in range(8)]
    for i in range(9): # 往四面爬出去的细筋
        a=i*2*PI/9+seed; p=V(f((a/(2*PI))%1,.80)); e=V((.015,math.sin(a)*H*.5*q.uniform(1.15,1.6),math.cos(a)*W*.5*q.uniform(1.15,1.6))); k=(p+e)/2+V((.02,q.uniform(-.08,.08),q.uniform(-.08,.08))); m.t([tuple(p),tuple(k),tuple(e)],[.045,.028,.006],c['root'],n=4)
    for i in range(strands): z=(i-(strands-1)/2)*W*.62/max(strands-1,1); L=q.uniform(.35,.9); p=(D*.5,-H*.32,z); m.t([p,(p[0]+.04,p[1]-L*.5,z+.03),(p[0]+.02,p[1]-L,z-.02)],[.030,.018,.022],c['lip'],n=4)
def yard_crust_a(m): crust(m,1.5,1.2,.24,3,LIVE,0)
def yard_crust_b(m): crust(m,2.7,1.7,.36,8,LIVE,5)
def yard_crust_a_d(m): crust(m,1.5,1.2,.24,3,DEAD,0)
def yard_crust_b_d(m): crust(m,2.7,1.7,.36,8,DEAD,5)
def vein(m,kind,c):
    """地上的菌脉。a 粗的一段，b 分岔，c 细的梢。"""
    k={'a':1.,'b':.85,'c':.5}[kind]; q=random.Random(ord(kind)); T=[]
    T.append(root(m,(-1.5,.0,.0),(1.5,0,0),.125*k,.105*k if kind!='c' else .015,c,1,.05*k,14,k=6))
    T.append(root(m,(-1.5,.0,.13*k),(1.5 if kind!='c' else .6,0,-.10),.07*k,.05*k if kind!='c' else .010,c,3.4,.05,12))
    if kind=='b': T.append(root(m,(-.3,.02,.05),(1.25,0,1.15),.090,.035,c,2,.05,10)); T.append(root(m,(-.6,.02,-.05),(.55,0,-1.05),.060,.012,c,5,.04,8))
    if kind=='a': T.append(root(m,(-.9,.02,-.05),(.3,0,-.75),.050,.010,c,5,.03,8))
    for t in T:
        for i in range(1,len(t)-1,2): # 往两边扎的须子
            p=V(t[i]); s=1 if (i//2)%2 else -1; L=q.uniform(.18,.42)*k; m.t([tuple(p),(p.x+.10,p.y*.5,p.z+s*L*.55),(p.x+.22,.0,p.z+s*L)],[.030*k,.016*k,.004],c['root'],n=3)
    if c is LIVE:
        for t in T[:2]: [m.o((.040+.018*(i%3))*k,(t[i][0],t[i][1]+.075*k,t[i][2]),c['tip'],n=1) for i in range(2,len(t)-1,4)]
    for i in range(5 if kind!='c' else 2): t=T[i%len(T)]; p=t[2+(i*3)%(len(t)-3)]; m.o(.085*k,(p[0],p[1]-.01,p[2]),c['crust2'],sc=(1.5,.8,1.2),n=1)
for _k in 'abc':
    globals()['yard_vein_'+_k]=lambda m,k=_k: vein(m,k,LIVE); globals()['yard_vein_'+_k+'_d']=lambda m,k=_k: vein(m,k,DEAD)
if __name__=='__main__': run(globals())
