"""木料堆营地的机关：捕兽夹和滚木垛。python3 tools/art/timber.py 输出文件夹 [名字…]
坐标和 yard.py 一样。捕兽夹和整垛的原点在底面正中；单根原木的原点在圆心，长边沿 x，玩法让它绕 x 转着滚。
"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from yard import *
RUSTY='metal:8a4a26'; BLOOD='plain:5e120e'; BLAZE='paint:f0641e'; ROPE='cloth:c8a868'; ROPED='cloth:8a6c3c'; TOOTH='metal:d4d8d8'; WIRE='metal:7a6a5c'; BARKS=('wood:5c4330','wood:4e3828','wood:66492f'); MOSS='cloth:5c6a34'; CLOTH='cloth:b4261e'
def jaw(m,side,lift,seed,k=1.):
    """半圈夹齿，绕 x 轴掀起来 lift 弧度；side 是哪一边。锯片剪出来的尖牙一长一短，尖朝上，合拢时朝里。"""
    R=.43; c,s=math.cos(lift),math.sin(lift); rr=random.Random(seed)
    at=lambda a,r,h:(math.cos(a)*r,.075+math.sin(a)*r*s+h*c,side*(math.sin(a)*r*c-h*s))
    n=14; m.t([at(PI*i/n,R,0) for i in range(n+1)],.024,RUSTY,n=5); m.t([at(PI*i/n,R,.020) for i in range(n+1)],.011,TOOTH,n=4)
    for i in range(9):
        a=PI*(i+.5+(.18 if side>0 else -.18))/9; h=(.150,.105)[i%2]*k; m.t([at(a,R,.004),at(a+rr.uniform(-.02,.02),R-.010,h*.55),at(a,R-.022,h)],[.030,.017,.001],TOOTH,n=4)
        if rr.random()<.45: m.t([at(a,R-.008,h*.45),at(a,R-.021,h*.93)],[.0215,.004],BLOOD,n=4)
def trap(m,shut):
    m.b((1.02,.022,.085),(0,.016,0),RUSTY,bev=.005); m.b((.085,.022,.80),(0,.014,0),RUSTY,bev=.005); ring(m,(0,.018,0),.30,.014,IRON,n=18)
    for x in(-1,1): # 两头的弹簧：汽车板簧弯成的
        m.t([(x*.34,.050,0),(x*.43,.085,0),(x*.52,.055 if shut else .115,0)],.030,IRON,n=6); m.c(.030,.115,(x*.43,.075,0),BRASS,rot=(PI/2,0,0),n=8); m.b((.030,.10,.12),(x*.475,.055,0),IRON,bev=.006)
        for i in range(4): ring(m,(x*(.345+.022*i),.052,0),.036,.007,STEEL,n=8,axis='x',seg=3)
    jaw(m,-1,1.36 if shut else .10,3,.72 if shut else 1.); jaw(m,1,1.36 if shut else .10,5,.72 if shut else 1.)
    # 中间的踏板：剪下来的路牌，喷了一个橙色的叉。
    y=.020 if shut else .066; m.c(.145,.012,(0,y,0),'paint:d8d4c4',rot=(.10 if shut else 0,0,0),n=8,bev=.002)
    for a in(.785,-.785): m.b((.235,.006,.034),(0,y+.008,0),BLAZE,rot=(.10 if shut else 0,a,0),bev=0)
    # 链子拴在一根钉进土里的钢筋上，钢筋顶上系着红布条。
    P=[(.55,.030,.02),(.60,.026,.10),(.565,.024,.19),(.50,.024,.27),(.47,.028,.35),(.44,.05,.41)]
    for a,b in zip(P,P[1:]):
        for i in range(2): p=V(a).lerp(V(b),i/2); q=V(a).lerp(V(b),i/2+.42); m.t([tuple(p),tuple(q)],(.0135,.009)[i],STEEL,n=4)
    m.t([(.44,0,.41),(.43,.17,.42)],[.016,.013],RUSTY,n=5); m.t([(.43,.14,.42),(.47,.10,.46),(.455,.05,.50)],[.018,.021,.004],CLOTH,n=4); m.t([(.43,.14,.42),(.39,.11,.46),(.385,.07,.47)],[.016,.018,.003],CLOTH,n=4)
    if shut: # 夹断在里头的一截骨头和破裤腿
        m.t([(.03,.12,0),(.04,.30,.01),(.02,.47,.0),(.05,.56,-.01)],[.030,.022,.024,.006],'plain:d6cba6',n=6); m.t([(.055,.34,.02),(.05,.50,.02),(.075,.53,.02)],[.012,.011,.003],'plain:d6cba6',n=5)
        m.b((.095,.075,.235),(.03,.072,-.055),'cloth:2c2420',bev=.022); m.t([(.03,.08,.02),(.035,.20,.02),(.035,.25,.02)],[.050,.052,.060],'cloth:2c2420',n=8); m.t([(.035,.245,.02),(.04,.30,.012)],[.050,.026],BLOOD,n=7); m.b((.105,.022,.245),(.03,.032,-.055),INK,bev=.006)
def yard_bear_trap(m):
    """张开的捕兽夹，直径一米，平放。两排牙朝天，牙尖磨得发亮，踏板上喷着橙色的叉。"""
    trap(m,False)
def yard_bear_trap_b(m):
    """夹上以后：两排牙咬在一起立着，里头夹着一截断骨头。"""
    trap(m,True)
def timber(m,at,seed,spikes=True,r=.315,L=5.0,turn=0.):
    """一根五米长的原木：皮掉了几条，两头露年轮，喷着橙色记号，树节上插着削尖的钢筋。"""
    rr=random.Random(seed); X,Y,Z=at; n=11 if spikes else 10; h=L/2; bk=BARKS[seed%3]; P=lambda x,a,k:(x,Y+math.cos(a+turn)*k,Z+math.sin(a+turn)*k)
    m.t([(X-h,Y,Z),(X-h*.96,Y,Z),(X-h*.3,Y+.004,Z),(X+h*.35,Y,Z+.004),(X+h*.96,Y,Z),(X+h,Y,Z)],[r*.93,r,r*1.01,r*.985,r,r*.93],bk,n=n)
    for e in(-1,1):
        for i,(k,mt) in enumerate(((.90,CUT),(.64,HONEY),(.55,CUT),(.28,HONEY))[:4 if spikes else 3]): x=X+e*(h+.003+.004*i); m.t([(x-e*.006,Y,Z),(x,Y,Z)],r*k,mt,n=n if i==0 else 8)
        if (seed+e)%3: # 橙色的叉
            for a in(.785,-.785): m.b((.006,.42,.055),(X+e*(h+.024),Y,Z),BLAZE,rot=(a+turn,0,0),bev=0)
        else: # 裂纹
            for a in(.4,2.3,4.1): p=P(X+e*(h+.024),a,r*.82); m.t([(X+e*(h+.024),Y,Z),p],[.004,.012],INK,n=3)
    for i in range(3 if spikes else 2): # 剥掉皮的白木条
        a,x0,l=rr.uniform(0,2*PI),rr.uniform(-1.9,.9),rr.uniform(.5,1.1); m.t([P(X+x0,a,r*.935),P(X+x0+l*.5,a+.05,r*.955),P(X+x0+l,a,r*.935)],[.010,.060,.010],HONEY if i else CUT,n=5)
    for i in range(3 if spikes else 1): # 砍断的枝杈
        a,x0=rr.uniform(0,2*PI),rr.uniform(-2.,2.); m.t([P(X+x0,a,r*.9),P(X+x0+.03,a,r*1.10)],[.060,.045],bk,n=6); m.t([P(X+x0+.029,a,r*1.08),P(X+x0+.032,a,r*1.115)],.036,CUT,n=6)
    if spikes:
        for i in range(8): a,x0=i*2.4+turn,-1.75+.5*i; m.t([P(X+x0,a,r*.9),P(X+x0+.01,a,r*1.18),P(X+x0+.02,a,r*1.62)],[.030,.023,.001],RUSTY,n=5)
        n_=33; m.t([P(X-.9+1.8*i/n_,i*2*PI/11,r*1.035) for i in range(n_+1)],.010,WIRE,n=3)
        for i in range(1,n_,2): x0,a=-.9+1.8*i/n_,i*2*PI/11; m.t([P(X+x0-.02,a,r*1.0),P(X+x0+.02,a+.05,r*1.20)],[.008,.001],WIRE,n=3)
def yard_log_loose(m):
    """滚下来的一根原木，长 5 米、直径 0.64，原点在圆心。身上缠着带刺铁丝，插着钢筋尖。"""
    timber(m,(0,0,0),4)
def yard_log_rack(m):
    """滚木垛：三二一摞六根，宽 5、高 1.8、厚 2，两道粗绳勒着，绳头打在前面的木桩上，系着红布条，看得出该砍哪儿。前面朝 -z。"""
    dz,dy=.66,.565; k=0
    for row in range(3):
        for i in range(3-row): timber(m,(0,.325+row*dy,(i-(2-row)/2)*dz),k+1,False,turn=k*1.3); k+=1
    for x in(-1.45,1.45):
        R=.355; a0=(-dz,.325); a1=(dz,.325); a2=(0,.325+2*dy); pts=[]
        for (z,y),lo,hi in((a0,PI*1.0,PI*.835-.0),(a2,PI*.835,PI*.165),(a1,PI*.165,0.)):
            for i in range(5): t=lo+(hi-lo)*i/4; pts.append((y+math.sin(t)*R,z+math.cos(t)*R))
        for j,o in enumerate((-.032,.032)): m.t([(x+o+.012*math.sin(i*2+j),y,z) for i,(y,z) in enumerate([(.03,-dz-.36)]+pts+[(.03,dz+.36)])],.040,ROPE if j%2 else ROPED,n=4)
        # 绳结和红布条，在前面齐胸高。
        y,z=1.02,-.755; m.t([(x-.10,y,z),(x-.02,y+.03,z-.05),(x+.06,y-.01,z-.05),(x+.11,y+.02,z)],[.035,.062,.062,.035],ROPE,n=6)
        for o in(-.06,.05): m.t([(x+o,y-.03,z-.03),(x+o*1.8,y-.18,z-.12),(x+o*2.2,y-.36,z-.13)],[.030,.055,.008],CLOTH,n=4)
        for z in(-1.0,1.0): m.t([(x+.22,0,z*.93),(x+.22,.46,z*1.0),(x+.22,.50,z*1.0)],[.055,.060,.030],BARKS[1],n=6) # 挡木头的短桩
if __name__=='__main__': run(globals())
