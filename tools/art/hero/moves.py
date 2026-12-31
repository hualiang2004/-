# 主角的动作：整副骨架从 Universal Animation Library（Quaternius，CC0）原样搬过来，连锁骨、脖子、手指、脚趾一起
import os; SRC,WORK=os.environ['HERO_SRC'],os.environ['HERO_WORK'] # 素材放哪、做到一半的东西放哪，见 build.sh
import numpy as np, json, struct, sys
from scipy.spatial.transform import Rotation as R, Slerp
D=SRC+'/ual/'; bind=json.load(open(WORK+'/t/bind.json')); NM=bind['names']; SRC=bind['src']; K=bind['scale']; IX={a:i for i,(a,_) in enumerate(NM)}
class Lib:
    def __init__(s,f):
        b=open(D+f,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; s.G=json.loads(b[20:20+n]); s.B=b[28+n:]; s.N=s.G['nodes']; s.up={c:i for i,x in enumerate(s.N) for c in x.get('children',[])}; s.id={x.get('name'):i for i,x in enumerate(s.N)}
    def read(s,i): a=s.G['accessors'][i]; v=s.G['bufferViews'][a['bufferView']]; k={'SCALAR':1,'VEC3':3,'VEC4':4}[a['type']]; return np.frombuffer(s.B,'<f4',a['count']*k,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k)
    def clip(s,name):
        an=next(a for a in s.G['animations'] if a['name']==name); c={}
        for h in an['channels']: q=an['samplers'][h['sampler']]; c.setdefault(h['target']['node'],{})[h['target']['path']]=(s.read(q['input'])[:,0],s.read(q['output']))
        return c,max(t[-1] for x in c.values() for t,_ in x.values())
    def world(s,c,name,T,memo):
        if name in memo: return memo[name]
        i=s.id[name]; ch=c.get(i,{}); x=s.N[i]; n=len(T)
        if 'rotation' in ch and len(ch['rotation'][0])>1: t,v=ch['rotation']; q=Slerp(t,R.from_quat(v))(np.clip(T,t[0],t[-1]))
        else: q=R.from_quat(np.tile(ch['rotation'][1][0] if 'rotation' in ch else x.get('rotation',[0,0,0,1]),(n,1)))
        if 'translation' in ch: t,v=ch['translation']; p=np.stack([np.interp(T,t,v[:,k]) for k in range(3)],1)
        else: p=np.tile(x.get('translation',[0,0,0]),(n,1))
        if i in s.up and 'name' in s.N[s.up[i]]: Q,P=s.world(c,s.N[s.up[i]]['name'],T,memo); q,p=Q*q,P+Q.apply(p)
        memo[name]=(q,p); return memo[name]
A,B=Lib('UAL1_Standard.glb'),Lib('UAL2_Standard.glb'); AR=Lib('UAL1_Standard_RM.glb'); HALF=R.from_quat([0,1,0,0]); out={}
bent=[R.from_quat(q) for q in bind['bent']]
def take(lib,name,t0=0,t1=None,fps=30,speed=1.0):
    c,end=lib.clip(name); t1=end if t1 is None else t1; n=max(2,round((t1-t0)*fps/speed)+1); T=np.linspace(t0,t1,n); m={}; r={}; G=[]
    for b,s in enumerate(SRC):
        q,p=lib.world(c,s,T,m); q0,p0=lib.world({},s,T[:1],r); G.append(HALF*(q*q0[0].inv())*HALF.inv()*bent[b].inv())
        if b==0: move=(p-p0)*[-1,1,-1]*K
    L=[]
    for b,(a,u) in enumerate(NM): L.append((G[IX[u]].inv()*G[b] if u else G[b]).as_quat())
    return np.stack(L,1),move,(t1-t0)/speed,G
def put(title,parts,loop=False,land=0.,pace=0.):
    q=np.concatenate([p[0] if i==0 else p[0][1:] for i,p in enumerate(parts)]); h=np.concatenate([p[1] if i==0 else p[1][1:] for i,p in enumerate(parts)]); sec=sum(p[2] for p in parts)
    if loop: q[-1],h[-1]=q[0],h[0]
    for i in range(1,len(q)): q[i]*=np.where((q[i]*q[i-1]).sum(-1,keepdims=True)>=0,1,-1)
    out[title]=dict(seconds=round(float(sec),3),loop=loop,frames=len(q),pace=round(float(pace),3),land=round(float(land),3),bones=len(NM),turns=np.round(q,4).reshape(-1).tolist(),hips=np.round(h,4).reshape(-1).tolist()); print(title,round(sec,2),len(q),'步速',round(pace,2),'中',round(float(land),2),'胯',h.min(0).round(2),h.max(0).round(2))
def roll(p,k): f=lambda a:np.concatenate([np.roll(a[:-1],-k,0),a[k:k+1]]); return f(p[0]),f(p[1]),p[2],p[3]
rest=json.load(open(WORK+'/bake/hero.json'))['bones']; RP={b[0]:np.array(b[2:]) for b in rest}
def fk(p,b):
    G=p[3]; a=b; ch=[]
    while a: ch.append(a); a=dict(map(tuple,NM))[a]
    ch=ch[::-1]; x=RP['hips']+p[1]
    for u,v in zip(ch,ch[1:]): x=x+G[IX[u]].apply(RP[v]-RP[u])
    return x
def gait(title,name,**how):
    c,end=AR.clip(name); p=AR.world(c,'root',np.array([0,end]),{})[1]; pace=abs(p[1][2]-p[0][2])/end*K; q=tidy(take(A,name),**how); z=fk(q,'foot_L')[:,2]; k=int(np.argmin(z[:-1])); put(title,[roll(q,k)],True,0,pace) # 从左脚最靠前起头
def tidy(p,step=1.0,bob=1.0,out=12.0,twist=1.0):
    # 步幅收一点、步子密一点，像真人跑步；上臂贴着身子前后摆，不往外张
    q,move,sec,G=p; G=[R.from_quat(g.as_quat()) for g in G]; n=len(move); w=RP['hips']
    foot={s:fk(p,'foot'+s) for s in('_L','_R')}; ball={s:fk(p,'toe'+s) for s in('_L','_R')}; m=move.copy(); mid=move[:,1].max(); low=min(foot[s][:,1].min() for s in foot)
    m[:,1]=mid+(move[:,1]-mid)*bob; hip0=w+move; hip1=w+m; IXY=np.eye(3)
    for s in('_L','_R'):
        j0=np.stack([hip0[k]+G[0][k].apply(RP['leg'+s]-w) for k in range(n)]); j1=j0+(m-move); a=foot[s].copy(); a[:,2]=j0[:,2]+(a[:,2]-j0[:,2])*step
        a[:,1]=low+(a[:,1]-low)*(.5+.5*step)
        knee0=fk(p,'shin'+s); u=RP['shin'+s]-RP['leg'+s]; v=RP['foot'+s]-RP['shin'+s]; lu,lv=np.linalg.norm(u),np.linalg.norm(v); A,B2=[],[]
        for k in range(n):
            to=a[k]-j1[k]; d=min(np.linalg.norm(to),(lu+lv)*.998); to/=np.linalg.norm(to); x=(lu*lu-lv*lv+d*d)/(2*d); side=knee0[k]-j0[k]; side=side-to*(side@to); side/=np.linalg.norm(side); kn=j1[k]+to*x+side*np.sqrt(max(lu*lu-x*x,0)); an=j1[k]+to*d
            def turn(g,c,t):
                c=g.apply(c); c/=np.linalg.norm(c); t=t/np.linalg.norm(t); ax=np.cross(c,t); si=np.linalg.norm(ax); return R.from_rotvec(ax/max(si,1e-9)*np.arctan2(si,c@t))*g
            A.append(turn(G[IX['leg'+s]][k],u,kn-j1[k]).as_quat()); B2.append(turn(G[IX['shin'+s]][k],v,an-kn).as_quat())
        G[IX['leg'+s]]=R.from_quat(A); G[IX['shin'+s]]=R.from_quat(B2)
    dn=np.array([-.6157,-.7880,0.])
    for s,sg in(('_L',-1),('_R',1)):
        C=G[2]; d=C.inv().apply(G[IX['arm'+s]].apply(dn*[-sg*-1 if 0 else (1 if sg<0 else -1),1,1])); o=np.degrees(np.arcsin(np.clip(d[:,0]*sg,-1,1))); t=np.minimum(o,out+(o-out)*.12); print('   外张',s,o.min().round(),o.max().round(),'->',t.max().round())
        fix=C*R.from_rotvec(np.stack([np.zeros(n),np.zeros(n),-sg*np.radians(o-t)],1))*C.inv()
        for a,_ in NM:
            if a in('arm'+s,'fore'+s,'hand'+s) or a[:4] in('thum','inde','grip') and a.endswith(s): G[IX[a]]=fix*G[IX[a]]
    L=[(G[IX[u]].inv()*G[b] if u else G[b]).as_quat() for b,(a,u) in enumerate(NM)]; return np.stack(L,1),m,sec*step,G
def strike(title,*seg,hand='hand_R',at=None):
    P=[take(*s) for s in seg]; x=np.concatenate([fk(p,hand) if i==0 else fk(p,hand)[1:] for i,p in enumerate(P)]); v=np.linalg.norm(np.diff(x,axis=0),axis=1); put(title,P,False,at if at is not None else (np.argmax(v)+1)/len(v))
if __name__=='__main__':
    put('h_breathe',[take(A,'Idle_Loop')],True); put('h_two',[take(A,'Sword_Idle')],True)
    gait('h_stroll','Walk_Loop'); gait('h_jog','Jog_Fwd_Loop',step=.80,bob=.55)
    put('h_leap',[take(A,'Jump_Start')]); put('h_air',[take(A,'Jump_Loop')],True); put('h_land',[take(A,'Jump_Land')])
    strike('h_punch',(A,'Punch_Jab'),hand='hand_L'); strike('h_punch_b',(A,'Punch_Cross')); strike('h_punch_c',(B,'Melee_Hook'),(B,'Melee_Hook_Rec'))
    strike('h_chop',(A,'Sword_Attack')); strike('h_slash',(B,'Sword_Regular_A'),(B,'Sword_Regular_A_Rec')); strike('h_reap',(B,'Sword_Regular_B'),(B,'Sword_Regular_B_Rec')); strike('h_heavy',(B,'Sword_Regular_C'))
    put('h_aim',[take(A,'Pistol_Aim_Neutral')],True); put('h_sit',[take(A,'Driving_Loop')],True); put('h_hit',[take(A,'Hit_Chest')]); put('h_hit_b',[take(A,'Hit_Head')]); put('h_die',[take(A,'Death01')])
    # 掠夺者的：端弩站着、伸手拦人、举刀挡、上弦、放箭、蹲在掩体后、蹲着挪、逃跑、把哨子塞进嘴里。
    put('h_ready',[take(A,'Pistol_Idle_Loop')],True); put('h_stop',[take(A,'Spell_Simple_Idle_Loop')],True); put('h_block',[take(B,'Sword_Block')]); put('h_reload',[take(A,'Pistol_Reload')],False,.5); strike('h_shoot',(A,'Pistol_Shoot'),at=.12)
    put('h_crouch',[take(A,'Crouch_Idle_Loop')],True); gait('h_sneak','Crouch_Fwd_Loop'); gait('h_flee','Sprint_Loop'); put('h_puff',[take(B,'Consume')])
    sys.modules['moves']=sys.modules['__main__']; import skills,brawl,sleep,carry; skills.make(); brawl.make(); sleep.make(); carry.make() # 急闪、震开、硬撑、打法、睡姿、扛尸体
    json.dump(out,open(WORK+'/bake/moves_hero.json','w'))
