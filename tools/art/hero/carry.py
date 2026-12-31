# 扛尸体：搭在右肩的（普通丧尸、狼）和横在背上的（胖子），站、走、扛起、放下、丢进去。
# 两条腿怎么迈借 Universal Animation Library 的慢跑和走路，腰、背、胳膊照扛着重东西的样子重摆；尸体和手的位置由 corpse_load.gd 对齐
from skills import *
from brawl import cycle
H_LIGHT=((-.14,-.10,.52),(.5,-1,.1)); H_FREE=((.26,-.86,-.02),(.6,-.4,-1)); UPHOLD={'_L':((.42,.10,.42),(.9,-1,.2)),'_R':((.42,.10,.42),(.9,-1,.2))}
def steps(name,stretch,drop,sway,lean,bend,free,title):
    """腿从动作库里拿，步子放大 stretch 倍；free(t 0..1) 给出两只手"""
    c,end=M.AR.clip(name); p=M.AR.world(c,'root',np.array([0,end]),{})[1]; pace=abs(p[1][2]-p[0][2])/end*M.K*stretch; q=M.take(M.A,name); n=len(q[1])-1; feet={s:M.fk(q,'foot'+s) for s,_ in SIDE}; k0=int(np.argmin(feet['_L'][:n,2]))
    low=min(feet[s][:,1].min() for s in feet); my=q[1][:n,1]; F=[]
    for i in range(n+1):
        k=(k0+i)%n; a=2*np.pi*i/n; fe={}; air=min(feet[s][k][1] for s,_ in SIDE)-low # 扛着东西腾不了空，总有一只脚踩着地
        for s,g in SIDE:
            f=feet[s][k].copy(); f[2]*=stretch; f[0]=HOME[s][0]+(f[0]-HOME[s][0])*.4; f[1]=low+(f[1]-low-air)*.72; T=q[3][IX['foot'+s]][k]*FOOT[s].inv(); heel=-np.degrees(T.as_euler('YXZ')[1]); fe[s]=(f,heel*.85,7)
        side=sway*np.cos(a+.35) # 左脚踩着时身子压到左边
        H=np.array([-side,drop+(my[k]-my.mean())*.75,0]); roll=np.degrees(side)*.9; twist=5*np.cos(a)
        F.append(body(H,(lean[0],lean[1]-roll,twist*.6),(bend[0]+1.6*np.cos(2*a+.6),bend[1]+roll*.6,-twist),(-lean[0]*.2+3,0),fe,free(a),.75,.12))
    M.put(title,[(np.array([x for _,x in F]),np.array([h for h,_ in F]),q[2],None)],True,0,pace)
def stand(title,sec,drop,lean,bend,hands,wide,sag):
    W=2*np.pi/sec
    def f(t):
        b=np.sin(2*W*t); c=np.sin(W*t); fe={s:(HOME[s]+np.array([g*wide,0,-g*.05]),0,12) for s,g in SIDE}
        return body(np.array([.022*c,drop+sag*b,0]),(lean[0],lean[1]-1.6*c,0),(bend[0]+2.0*b,bend[1]+1.2*c,2*c),(-4+2*b,6*np.sin(W*t+1)),fe,hands(b),.75,.12+.03*b)
    cycle(title,sec,f)
def over(way): return lambda a:{'_L':((.30+.05*np.cos(a),-.80,.30*way*np.cos(a)+.10),(.6,-.5,-1)),'_R':H_LIGHT}
def lift(title,sec,heavy):
    """弯腰蹲下去抄住，借腿劲一挺甩上肩，沉一下再站稳；胖子蹲得更深、起身时晃一晃"""
    k=1. if heavy else .8; d=-.42 if heavy else -.36
    H=track({0:(0,0,0),.20:(.03,d*.8,-.02),.28:(.03,d,-.03),.36:(.03,d*.95,-.02),.56:(-.02,-.03,-.03),.68:(0,-.12*k,0),.82:(0,-.05*k,0),1:(0,(-.10 if heavy else -.045),0)})
    tl=track({0:(3,0,0),.24:(40,4,-6),.36:(38,2,-4),.54:(2,-6,6),.68:((22,0,0) if heavy else (9,-5,0)),1:((15,0,0) if heavy else (5,-4,0))}); bd=track({0:(4,0,0),.24:(38,4,-8),.36:(30,2,-4),.54:(-10,-6,8),.70:((26,0,0) if heavy else (13,-4,0)),1:((20,0,0) if heavy else (8,-4,0))})
    end=UPHOLD if heavy else {'_L':H_FREE,'_R':H_LIGHT}
    hl=track({0:GUARD[0],.22:(.05,-.60,.76),.36:(.05,-.56,.74),.50:(.05,-.05,.84),.62:(.05,.25,.70) if not heavy else (.30,.30,.55),1:end['_L'][0]}); hr=track({0:GUARD[0],.22:(.05,-.60,.76),.36:(.05,-.56,.74),.50:(.0,.0,.78),.64:(-.05,.10,.55) if not heavy else (.30,.30,.55),1:end['_R'][0]})
    look=track({0:(0,0),.24:(-20,0),.40:(-10,0),.60:(6,4),1:(-3,0)}); ft=track({0:0,.16:1,1:1}); wide=.08 if heavy else .05
    def f(t):
        x=t/sec; w=ft(x)[0]; fe={s:(HOME[s]+np.array([g*wide*w,0,-g*.05*w])+Y*.03*np.sin(np.pi*min(x/.16,1)),0,12*w) for s,g in SIDE}
        return body(H(x),tl(x),bd(x),look(x),fe,{'_L':(hl(x),mix(GUARD[1],end['_L'][1],min(x,1))),'_R':(hr(x),mix(GUARD[1],end['_R'][1],min(x,1)))},.8,.12*w)
    play(title,sec,.28,f)
def drop(): # 肩膀往右一塌，任它滑下去，人往左让开半步
    H=track({0:(0,-.045,0),.12:(.03,-.10,0),.26:(-.05,-.06,.02),.5:(0,0,0)}); tl=track({0:(5,-4,0),.12:(8,12,-8),.28:(2,-5,6),.5:(0,0,0)}); bd=track({0:(8,-4,0),.12:(14,16,-10),.28:(0,-6,6),.5:(2,0,0)}); r=track({0:H_LIGHT[0],.10:(.30,-.05,.55),.20:(.72,-.25,.40),.5:GUARD[0]}); l=track({0:H_FREE[0],.16:(.60,-.30,.20),.5:GUARD[0]})
    f=lambda t:body(H(t),tl(t),bd(t),(-6,-8*np.sin(np.pi*t/.5)),{s:(HOME[s]+np.array([g*.05,0,-g*.05])*(1-t/.5),0,12*(1-t/.5)) for s,g in SIDE},{'_L':(l(t),mix(H_FREE[1],GUARD[1],t/.5)),'_R':(r(t),mix(H_LIGHT[1],GUARD[1],t/.5))},.6,.1*(1-t/.5)); play('h_unload',.5,.2,f)
def toss(title,sec,heavy):
    """先一沉、往右拧着蓄劲，左脚迈出去，肩膀带着两只胳膊往前上方一送，送完人往前赶半步再收回来"""
    st=(-.10 if heavy else -.045); a0=(15,0,0) if heavy else (5,-4,0); b0=(20,0,0) if heavy else (8,-4,0); e=UPHOLD if heavy else {'_L':H_FREE,'_R':H_LIGHT}; sh=.05 if heavy else 0
    H=track({0:(0,st,0),.20:(.03,st-.13-sh,.08),.28:(.03,st-.14-sh,.08),.45:(-.02,-.02,-.20),.60:(-.02,-.09,-.24),.80:(0,-.05,-.10),1:(0,0,0)}); tl=track({0:a0,.24:(a0[0]-6,3,-14),.45:(16,0,8),.60:(22,0,8),1:(0,0,0)}); bd=track({0:b0,.24:(b0[0]+4,4,-16),.45:(10,0,12),.60:(24,0,8),1:(2,0,0)})
    r=track({0:e['_R'][0],.24:e['_R'][0],.38:(.10,.40,.62),.47:(.05,.22,.97),.60:(.10,-.10,.95),1:GUARD[0]}); l=track({0:e['_L'][0],.16:(.10,.10,.60),.30:(-.05,.20,.62),.47:(.05,.18,.97),.60:(.12,-.12,.92),1:GUARD[0]})
    lf=track({0:(0,0,0),.24:(0,0,0),.34:(0,.09,-.18),.44:(0,0,-.34),.76:(0,0,-.34),.88:(0,.05,-.15),1:(0,0,0)}); rh=track({0:0,.30:4,.46:38,.64:46,.84:16,1:0})
    def f(t):
        x=t/sec; o=1-x; return body(H(x),tl(x),bd(x),(-4-8*np.sin(np.pi*x),0),{'_L':(HOME['_L']+np.array([-.06*o,0,0])+lf(x),0,10*o),'_R':(HOME['_R']+np.array([.06,0,.05])*o,rh(x)[0],14*o)},{'_L':(l(x),mix(e['_L'][1],GUARD[1],x)),'_R':(r(x),mix(e['_R'][1],GUARD[1],x))},.5,.12*o)
    play(title,sec,.46,f)
def make():
    stand('h_carry',4.,-.045,(5,-4),(8,-4),lambda b:{'_L':H_FREE,'_R':H_LIGHT},.03,.008); stand('h_carry_big',3.,-.10,(15,0),(20,0),lambda b:UPHOLD,.07,.014)
    steps('Jog_Fwd_Loop',.58,-.075,.028,(9,-4),(9,-4),over(1),'h_carry_walk'); steps('Jog_Fwd_Loop',.44,-.120,.050,(17,0),(21,0),lambda a:UPHOLD,'h_carry_big_walk')
    lift('h_lift',.8,False); lift('h_lift_big',.8,True); drop(); toss('h_toss',.9,False); toss('h_toss_big',1.0,True)
