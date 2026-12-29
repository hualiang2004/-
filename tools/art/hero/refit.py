# 防具是照旧主角的身材做的，这里按每根骨头的新旧位置，把它们撑到新主角身上
import json, sys, os, numpy as np
from collections import defaultdict
src,hero,out=sys.argv[1:4]; N={b[0]:np.array(b[2:],float) for b in json.load(open(hero))['bones']}
names=[b[0] for b in json.load(open(hero))['bones']]
Y=np.array([[.08,.075],[.305,.469],[.545,.84],[.575,.845],[.665,.90],[.775,1.06],[.905,1.262],[.975,1.325],[1.05,1.40]])
WIDE,DEEP,MOVE=1.30,1.30,.012 # 身上：横向、前后放大几倍，往后挪多少
HEAD=np.array([.735,.66,.80]); HEAD_AT=(np.array([0,.90,0.]),np.array([0,1.345,.012]))
def limb(a0,b0,a1,b1,fat,to=0):
    u0,u1=b0-a0,b1-a1; l0,l1=np.linalg.norm(u0),np.linalg.norm(u1); u0,u1=u0/l0,u1/l1
    def go(p):
        d=p-a0; t=d@u0; side=d-t[:,None]*u0; return a1+(t*l1/l0)[:,None]*u1+side*fat
    return go
for f in sorted(os.listdir(src)):
    d=json.load(open(f'{src}/{f}')); O={b[0]:np.array(b[2:],float) for b in d['bones']}; on=[b[0] for b in d['bones']]
    p=np.array(d['p']); n=np.array(d['n']); b=np.array(d['b'],int).reshape(-1,4); w=np.array(d['w']).reshape(-1,4); w/=w.sum(1,keepdims=True)
    if b.max()>15: # 锅盔底下原来垫了一圈旧头发，新主角自己有
        idx=np.array(d['i'],int).reshape(-1,3); near={}; ids=np.array([near.setdefault(tuple(np.round(x,4)),len(near)) for x in p]); bad=np.zeros(len(near),bool); bad[ids[((b>15)*w).sum(1)>0]]=True
        for _ in range(80):
            t=bad[ids[idx]].any(1); bad[ids[idx[t]]]=True
        idx=idx[~bad[ids[idx]].any(1)]; keep=np.unique(idx); new=np.full(len(p),-1); new[keep]=range(len(keep)); p,n,b,w=p[keep],n[keep],b[keep],w[keep]; d['uv']=[d['uv'][k] for k in keep]; d['t']=np.array(d['t']).reshape(-1,4)[keep].tolist(); d['i']=new[idx].reshape(-1).tolist()
    body=lambda p: np.stack([p[:,0]*WIDE,np.interp(p[:,1],Y[:,0],Y[:,1]),p[:,2]*DEEP+MOVE+.02*np.clip((p[:,1]-.75)/.2,0,1)],1)
    go={k:body for k in('hips','spine','chest')}; go['head']=lambda p: HEAD_AT[1]+(p-HEAD_AT[0])*HEAD
    for s in('_L','_R'):
        go['arm'+s]=limb(O['arm'+s],O['fore'+s],N['arm'+s],N['fore'+s],1.42); go['fore'+s]=limb(O['fore'+s],O['hand'+s],N['fore'+s],N['hand'+s],1.38)
        go['hand'+s]=lambda p,s=s: N['hand'+s]+(p-O['hand'+s])*1.3
        go['leg'+s]=limb(O['leg'+s],O['shin'+s],N['leg'+s],N['shin'+s],1.2); go['shin'+s]=limb(O['shin'+s],O['foot'+s],N['shin'+s],N['foot'+s],1.18); go['foot'+s]=lambda p,s=s: N['foot'+s]+(p-O['foot'+s])*1.2
    def warp(p):
        q=np.zeros_like(p)
        for k in go:
            m=((b==on.index(k))*w).sum(1); i=m>0
            if i.any(): q[i]+=m[i,None]*go[k](p)[i]
        return q
    q=warp(p); e=1e-3; J=np.stack([(warp(p+np.eye(3)[k]*e)-q)/e for k in range(3)],2) # 法线跟着形状变
    m=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),n); m/=np.linalg.norm(m,axis=1,keepdims=True)
    d['p'],d['n']=np.round(q,5).tolist(),np.round(m,4).tolist(); d['t']=np.array(d['t']).reshape(-1,4).tolist(); d['b']=[[names.index(on[k]) for k in r] for r in b]; d['w']=w.tolist(); d['i']=[int(x) for x in d['i']]; d['bones']=json.load(open(hero))['bones']
    json.dump(d,open(f'{out}/{f}','w')); print(f,q.min(0).round(3),q.max(0).round(3))
