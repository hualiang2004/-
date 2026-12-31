# 主角硬撑时透出绿光的血管图：照站姿在胳膊、脖子、脸、胸口走线，按展开图烘成一张小图。红是血管，绿是离心口多远（光从心口往外推），蓝是眼睛
# HERO_WORK=做主角的文件夹 python3 tools/art/hero/veins.py，存到 assets/people/hero_veins.png
import json,os,numpy as np
from PIL import Image,ImageFilter
D=json.load(open(os.environ['HERO_WORK']+'/bake/hero.json')); P=np.array(D['p']); U=np.array(D['uv']); N=1024; J={b[0]:np.array(b[2:]) for b in D['bones']}
pos=np.zeros((N,N,3)); hit=np.zeros((N,N),bool); eyes=np.zeros((N,N)); other=np.zeros((N,N),bool); BODY=('shirt','fore','hand','vest','belt','head','scarf')
for part in D['parts']: # 护膝、背包这些和身上共用一块贴图的地方不能有血管
    for t in np.array(D['parts'][part]).reshape(-1,3):
        uv=U[t]*N-.5; lo=np.floor(uv.min(0)-1).astype(int).clip(0,N-1); hi=np.ceil(uv.max(0)+1).astype(int).clip(0,N-1); x,y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1)); a,b,c=uv; d=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
        if abs(d)<1e-9: continue
        v=((x-a[0])*(c[1]-a[1])-(c[0]-a[0])*(y-a[1]))/d; w=((b[0]-a[0])*(y-a[1])-(x-a[0])*(b[1]-a[1]))/d; e=.8/max(1,np.sqrt(abs(d))); m=(v>=-e)&(w>=-e)&(v+w<=1+e)
        if part not in BODY: other[y[m],x[m]]=True; continue
        pos[y[m],x[m]]=P[t[0]]*(1-v-w)[m][:,None]+P[t[1]]*v[m][:,None]+P[t[2]]*w[m][:,None]; hit[y[m],x[m]]=True
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); W=np.pi
def lines(u,th,r,seed,k,wide,fork): # 沿着 u 走 k 条弯弯的线，每条中途分一次叉；th 是绕着轴的角度，r 是半径
    g=np.random.RandomState(seed); best=np.zeros_like(u)
    for i in range(k):
        f=g.uniform(5,9,3); p=g.uniform(0,7,3); mid=2*W*i/k+g.uniform(-.3,.3); path=mid+.34*np.sin(u*f[0]+p[0])+.16*np.sin(u*f[1]*2.3+p[1])+.07*np.sin(u*f[2]*5+p[2]); at=g.uniform(*fork); s=g.choice([-1,1])
        for q,ok,z in((path,1.,1.),(path+s*np.clip(u-at,0,1)*2.6,(u>at),.7)): d=np.abs((th-q+W)%(2*W)-W)*r; best=np.maximum(best,ok*np.exp(-(d/(wide*z))**2))
    return best
p=pos.copy(); p[...,0]=np.abs(p[...,0]); vein=np.zeros((N,N)); far=np.zeros((N,N))
a0,a1=J['arm_R'],J['hand_R']; ax=(a1-a0)/np.linalg.norm(a1-a0); q=p-a0; u=q@ax; e1=np.cross(ax,[0,0,1.]); e1/=np.linalg.norm(e1); e2=np.cross(ax,e1); x,y=q@e1,q@e2; r=np.hypot(x,y); arm=(p[...,0]>.150)&(p[...,1]>.70)&(r<.14)&(u>-.06)
vein=np.where(arm,lines(u*1.6,np.arctan2(y,x),np.clip(r,.02,.07),3,4,.0054,(.15,.6))*(.35+.65*sm(.05,.24,u))*sm(-.02,.06,u),vein); far=np.where(arm,.25+u*1.15,far)
z=p[...,2]-.02; r=np.hypot(p[...,0],z); th=np.arctan2(pos[...,0],-z); h=pos[...,1]; neck=(h>1.27)&~arm&(r<.16); face=1-.95*sm(1.42,1.47,h)*(np.abs(th)<1.0); vein=np.where(neck,lines((h-1.27)*4.2,th,np.clip(r,.03,.08),8,6,.0040,(.2,.7))*face*(1-sm(1.55,1.62,h)),vein); far=np.where(neck,.2+(h-1.27)*1.3,far)
c=np.array([-.03,1.20]); dx,dy=pos[...,0]-c[0],h-c[1]; r=np.hypot(dx,dy); body=(h>.95)&(h<=1.27)&~arm; vein=np.where(body,.45*lines(r*4,np.arctan2(dy,dx),np.clip(r,.01,.12),5,6,.0052,(.25,.7))*(1-sm(.20,.30,r)),vein); far=np.where(body,r*.8,far)
Y,X=np.mgrid[0:N,0:N]/N; L=np.asarray(Image.open('assets/people/hero.png').convert('RGB').resize((N,N),Image.LANCZOS)).max(-1)/255.
iris=(X>.383)&(X<.543)&(Y>.567)&(Y<.648); eyes=np.where(iris,sm(.12,.5,L),0); vein=np.where(hit&~iris&~other,vein,0)
I=Image.fromarray((np.stack([vein,np.clip(far,0,1),eyes],-1)*255).astype('uint8')); I.save('assets/people/hero_veins.png',optimize=True); print('血管占',round((vein>.4).mean(),3))
