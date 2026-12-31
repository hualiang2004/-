# 主角三个技能的动作：急闪、震开、硬撑。没有现成的动捕，照人怎么使劲一段段摆：重心先走，脚踩住就不滑，腿和胳膊按两截骨头反推，手指和脖子用动作库里的
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation as R
import moves as M
FPS=60; NM,IX,RP=M.NM,M.IX,M.RP; X,Y,Z=np.eye(3); SIDE=(('_L',-1),('_R',1))
idle=M.take(M.A,'Idle_Loop',0,.1); fist=M.take(M.A,'Punch_Jab',0,.1); I0=[g[0] for g in idle[3]]; F0=[g[0] for g in fist[3]]
HOME={s:M.fk(idle,'foot'+s)[0] for s,_ in SIDE}; FOOT={s:I0[IX['foot'+s]] for s,_ in SIDE}; UP=dict(map(tuple,NM))
unit=lambda v:v/np.linalg.norm(v)
def track(keys): # 关键姿势之间平滑走，不过冲
    t=sorted(keys); f=PchipInterpolator(t,np.array([np.atleast_1d(np.asarray(keys[k],float)) for k in t]),axis=0); return lambda x:f(np.clip(x,t[0],t[-1]))
def aim(g,c,to): # 把 g 转一转，让骨头 c 指向 to
    a=unit(g.apply(c)); b=unit(to); ax=np.cross(a,b); s=np.linalg.norm(ax); return R.from_rotvec(ax/max(s,1e-9)*np.arctan2(s,a@b))*g
def limb(g,j0,to,u,v,pole): # 两截骨头够到 to，中间那一节朝 pole 弯
    lu,lv=np.linalg.norm(u),np.linalg.norm(v); d=to-j0; n=min(np.linalg.norm(d),(lu+lv)*.995); n=max(n,abs(lu-lv)+.02); d=unit(d); x=(lu*lu-lv*lv+n*n)/(2*n); p=unit(pole-d*(pole@d)); k=j0+d*x+p*np.sqrt(max(lu*lu-x*x,0)); return aim(g,u,k-j0),aim(g,v,j0+d*n-k)
def body(hips,tilt,bend,look,feet,hands,clench=1.,shrug=0.):
    """hips 胯挪多少；tilt 胯往前倒、往右倒、往左转多少度；bend 上身再加多少；look 头抬多少、往左转多少；
    feet 每只脚 (脚踝在哪, 脚跟抬几度, 脚尖往外几度)；hands 每只手 (离肩膀往外、往上、往前几成胳膊长, 肘子朝哪)，都照胸口的方向算"""
    G=[None]*len(NM); w=RP['hips']+hips; E=lambda a:R.from_euler('yxz',[a[2],-a[0],-a[1]],degrees=True); G[0]=E(tilt)
    for b,k in(('waist',.30),('spine',.35),('chest',.35)): G[IX[b]]=G[IX[UP[b]]]*E(np.array(bend)*k)
    face=R.from_euler('yx',[look[1],look[0]],degrees=True); G[IX['head']]=face; mid=(G[IX['chest']].inv()*face).as_rotvec(); G[IX['neck']]=G[IX['chest']]*R.from_rotvec(mid*.45)
    P={'hips':w}
    for a in('waist','spine','chest'): P[a]=P[UP[a]]+G[IX[UP[a]]].apply(RP[a]-RP[UP[a]])
    for s,g in SIDE:
        an,heel,out=feet[s]; T=R.from_euler('y',-g*out,degrees=True)*R.from_euler('x',-heel,degrees=True)*FOOT[s]; j=w+G[0].apply(RP['leg'+s]-RP['hips'])
        knee=R.from_euler('y',-g*(out*.7+4),degrees=True).apply(-Z)+Y*.25; A,B=limb(G[0],j,an,RP['shin'+s]-RP['leg'+s],RP['foot'+s]-RP['shin'+s],knee); G[IX['leg'+s]],G[IX['shin'+s]],G[IX['foot'+s]]=A,B,T
        G[IX['toe'+s]]=T*R.from_euler('x',max(0,heel)*.75,degrees=True)
        C=G[IX['chest']]; h,pole=hands[s]; cl=C*R.from_euler('z',g*shrug,degrees=True); G[IX['clav'+s]]=cl; c0=P['chest']+C.apply(RP['clav'+s]-RP['chest']); sh=c0+cl.apply(RP['arm'+s]-RP['clav'+s])
        u,v=RP['fore'+s]-RP['arm'+s],RP['hand'+s]-RP['fore'+s]; L=np.linalg.norm(u)+np.linalg.norm(v); flip=np.array([g,1,-1]); A,B=limb(C,sh,sh+C.apply(np.array(h)*flip*L),u,v,C.apply(np.array(pole)*flip)); G[IX['arm'+s]],G[IX['fore'+s]]=A,B
        for a,_ in NM:
            if a=='hand'+s: G[IX[a]]=B
            elif a.endswith(s) and a[:4] in('thum','inde','grip'):
                r=[(Q[IX['hand'+s]].inv()*Q[IX[a]]) for Q in(I0,F0)]; G[IX[a]]=B*r[0]*R.from_rotvec((r[0].inv()*r[1]).as_rotvec()*clench)
    return hips,[(G[IX[u]].inv()*G[b] if u else G[b]).as_quat() for b,(a,u) in enumerate(NM)]
def play(title,sec,land,f):
    n=round(sec*FPS)+1; F=[f(t) for t in np.linspace(0,sec,n)]; M.put(title,[(np.array([q for _,q in F]),np.array([h for h,_ in F]),sec,None)],False,land)
GUARD=((.10,-.52,.50),(.5,-1,-.35)); mix=lambda a,b,k:np.array(a)*(1-k)+np.array(b)*k
# 急闪：0.4 秒冲 3.6 米，先快后慢。一脚蹬出去，身子压低，前脚伸出去擦着地刹住，后脚拖过来，重心越过去再站直
FAR,GO,END=3.6,.40,.65
def dash(title,way,lead):
    d=np.array([way[0],0,-way[1]],float); side=d[0]; ahead=way[1]; trail='_R' if lead=='_L' else '_L'
    went=lambda t:FAR*(1-(1-min(t/GO,1))**2)
    low=track({0:-.03,.05:-.13,.15:-.17,.30:-.25,.40:-.21,.52:-.09,.65:0}); lean=track({0:6,.05:26,.18:24,.28:4,.36:-15,.44:-9,.55:3,.65:0}); drift=track({0:0,.06:.05,.2:.02,.32:-.10,.42:-.03,.65:0})
    a_=track({0:0,.05:.10,.12:.36,.20:.52,.30:.54}); lift=track({0:0,.05:.10,.12:.13,.20:.05,.245:.0,.52:0,.58:.035,.65:0}); toe=track({0:0,.06:12,.14:-14,.22:-20,.29:0,.65:0})
    b_=track({0:0,.04:.42,.12:.60,.22:.52,.32:.30,.42:.06,.50:0,.65:0}); up=track({0:0,.04:.03,.12:.12,.22:.10,.32:.05,.42:.03,.50:0,.65:0}); heel=track({0:0,.04:44,.14:58,.26:46,.36:30,.46:10,.52:0,.65:0})
    far=1 if ahead>=0 else .74; hold=.54*far-(FAR-went(.30)) # 前脚从 0.30 秒起踩死在地上，人自己往前赶上去
    chest=track({0:4,.05:16,.2:14,.32:16,.42:10,.65:0}); arms=track({0:0,.06:1,.26:1,.38:.55,.65:0}); wide=track({0:0,.22:0,.34:1,.46:.5,.65:0})
    def f(t):
        reach=a_(t)[0]*far if t<.30 else hold+FAR-went(t)
        if t>.46: reach*=1-float(track({.46:0,.62:1})(t)[0])
        L=lean(t)[0]; H=np.array([0,low(t)[0],0])+d*drift(t)[0]; tilt=(L*ahead*.55+4*(ahead<=0),L*side*.55,0); bend=(L*ahead*.45+chest(t)[0]*(1 if ahead>=0 else 1.3),L*side*.45,(10*side)*arms(t)[0])
        cross=.10*abs(side)*np.array([0,0,1.]); fe={lead:(HOME[lead]+d*reach+Y*lift(t)[0]-cross*0,toe(t)[0]*(1 if ahead>=0 else -.6),14*abs(side)),trail:(HOME[trail]-d*b_(t)[0]+Y*up(t)[0],heel(t)[0]*(1 if ahead>=0 else .5),10*abs(side))}
        k,w=arms(t)[0],wide(t)[0]; hands={}
        for s,g in SIDE:
            back=s==lead; run=(.22,-.55,-.62) if back else (.02,-.46,.58); pole=(.6,-.2,-1) if back else (.6,-1,.0); out=(.72,-.36,.22); h=mix(mix(GUARD[0],run,k*abs(ahead)+k*.55*abs(side)),out,w*.75); hands[s]=(h,mix(GUARD[1],pole,k))
        return body(H,tilt,bend,(-4-6*arms(t)[0],0),fe,hands,.35+.4*k)
    play(title,END,0,f)
# 震开：重心移到左腿，右膝提到肚子，0.30 秒整脚跺下去，两膝一沉，胳膊跟着往下一甩
def stomp():
    H=track({0:(0,0,0),.10:(-.045,-.05,0),.20:(-.070,.015,.02),.30:(.01,-.15,-.05),.35:(.02,-.235,-.06),.44:(.015,-.215,-.055),.60:(.0,-.09,-.03),.80:(0,0,0)})
    tl=track({0:(0,0,0),.10:(3,-3,0),.20:(-9,-7,8),.30:(12,2,-4),.35:(19,3,-6),.46:(17,2,-5),.62:(6,0,-1),.80:(0,0,0)}); bd=track({0:(2,0,0),.10:(8,0,4),.20:(-13,5,12),.29:(16,0,-4),.36:(27,0,-10),.46:(22,0,-8),.62:(8,0,-2),.80:(2,0,0)})
    foot=track({0:(0,0,0),.05:(0,.03,.02),.19:(.035,.43,-.20),.23:(.045,.42,-.24),.30:(.075,0,-.24),.62:(.075,0,-.24),.70:(.03,.05,-.10),.80:(0,0,0)}); pitch=track({0:0,.05:24,.18:4,.23:-14,.30:0,.62:0,.70:14,.80:0})
    left=track({0:0,.30:0,.36:6,.50:4,.70:0,.80:0}); look=track({0:(0,0),.18:(-2,0),.31:(-20,0),.46:(-14,0),.66:(2,0),.80:(0,0)})
    h=track({0:GUARD[0],.10:(.20,-.30,.42),.20:(.52,.30,.10),.24:(.54,.32,.08),.31:(.52,-.60,.26),.36:(.58,-.70,-.18),.48:(.54,-.68,-.10),.80:GUARD[0]}); p=track({0:GUARD[1],.20:(1,-.4,-.4),.32:(.8,.1,-1),.80:GUARD[1]}); c=track({0:.4,.14:1,.55:1,.80:.3}); s_=track({0:0,.20:10,.32:-4,.80:0})
    def f(t): g=h(t); return body(H(t),tl(t),bd(t),look(t),{'_L':(HOME['_L'],left(t)[0],6),'_R':(HOME['_R']+foot(t),pitch(t)[0],10)},{'_L':(g,p(t)),'_R':(g*[1,.96,1],p(t))},c(t)[0],s_(t)[0])
    play('h_stomp',.80,.30/.80,f)
# 硬撑：抱着肚子弓下去，浑身绷着抖，0.35 秒猛地挺起来仰头吼，胳膊往后下方绷直，再喘着松下来
def brace():
    H=track({0:(0,0,0),.16:(0,-.08,.03),.29:(0,-.11,.03),.38:(0,-.03,-.035),.60:(0,-.045,-.02),.90:(0,0,0)}); tl=track({0:(0,0,0),.16:(9,0,0),.29:(12,0,0),.38:(-5,0,0),.60:(-3,0,0),.90:(0,0,0)})
    bd=track({0:(2,0,0),.16:(24,0,0),.29:(33,0,0),.385:(-19,0,0),.60:(-13,0,0),.74:(6,0,0),.90:(2,0,0)}); look=track({0:(0,0),.16:(-24,0),.29:(-34,0),.39:(24,0),.60:(17,0),.76:(-6,0),.90:(0,0)})
    h=track({0:GUARD[0],.16:(-.14,-.36,.44),.29:(-.24,-.30,.36),.38:(.46,-.66,-.10),.60:(.44,-.72,-.12),.90:GUARD[0]}); p=track({0:GUARD[1],.16:(1,-.6,.1),.30:(1,-.5,.2),.38:(.8,.1,-1),.62:(.8,0,-1),.90:GUARD[1]}); c=track({0:.4,.14:1,.70:1,.90:.4}); s_=track({0:0,.16:8,.29:14,.39:9,.60:7,.90:0}); sh=track({0:0,.10:.6,.30:1,.38:1.2,.60:.8,.75:0,.90:0})
    def f(t): q=sh(t)[0]*np.array([np.sin(t*121),np.sin(t*143+1),np.sin(t*167+2)]); g=h(t)+q*.012; return body(H(t),tl(t),bd(t)+q*1.1,look(t)+q[:2]*1.2,{s:(HOME[s],0,6) for s,_ in SIDE},{s:(g,p(t)) for s,_ in SIDE},c(t)[0],s_(t)[0])
    play('h_brace',.90,.35/.90,f)
def make():
    dash('h_dash',(0,1),'_L'); dash('h_dash_b',(0,-1),'_R'); dash('h_dash_l',(-1,0),'_L'); dash('h_dash_r',(1,0),'_R'); stomp(); brace()
