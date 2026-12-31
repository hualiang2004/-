# 巢穴里睡着的丧尸：站着打盹（脑袋耷拉、胳膊垂着，慢慢晃，隔一阵抽一下），蹲在墙根抱着膝盖。摆法和 skills.py 一样
from skills import *
from brawl import cycle
def doze():
    W=2*np.pi/6.
    def f(t):
        a=np.sin(W*t); b=np.sin(2*W*t+.6); j=np.exp(-((t-4.3)/.07)**2)-.6*np.exp(-((t-4.45)/.09)**2) # 抽一下
        H=np.array([.025*a,-.075+.008*b,.02+.012*np.sin(W*t+1)])
        return body(H,(8+1.5*b,4+2.2*a,5),(27+2.5*b+3*j,5+2.5*a,7),(-62-3*b+9*j,-14+3*a),{'_L':(HOME['_L']+np.array([-.02,0,-.05]),0,4),'_R':(HOME['_R']+np.array([.03,0,.08]),0,24)},
            {'_L':((.10+.02*a+.05*j,-.93,.26+.03*b),(.5,-.6,-.8)),'_R':((.16+.02*a,-.90+.05*j,.20-.03*b+.06*j),(.7,-.5,-.8))},.35,-.06)
    cycle('h_doze',6.,f)
def huddle():
    W=2*np.pi/4.8; hip=RP['hips'][1]
    def f(t):
        b=np.sin(W*t); c=np.sin(2*W*t+1); H=np.array([0,.17-hip+.004*b,.20])
        return body(H,(-6,2,0),(38+2.*b,4+1.2*b,0),(-58-3*b,16+1.5*c),{'_L':(HOME['_L']+np.array([.0,0,-.16]),0,2),'_R':(HOME['_R']+np.array([.0,0,-.11]),0,12)},
            {'_L':((-.28,-.40+.01*b,.80),(1,-.3,.1)),'_R':((-.24,-.52+.01*b,.78),(1,-.3,.1))},.5,-.02)
    cycle('h_huddle',4.8,f)
def make(): doze(); huddle()
