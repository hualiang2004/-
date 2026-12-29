# 把各块贴图拼成一张 2048，透明的地方给着色器抠掉
import os; SRC,WORK=os.environ['HERO_SRC'],os.environ['HERO_WORK'] # 素材放哪、做到一半的东西放哪，见 build.sh
import numpy as np, json
from PIL import Image
S=2048; sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
L=lambda n:np.asarray(Image.open(WORK+f'/t/{n}.png').convert('RGBA'))/255.
cl=L('cloth').copy(); orm=np.asarray(Image.open(WORK+'/t/ORM.png'))/255.; nm=np.asarray(Image.open(WORK+'/t/Normal.png'))/255.*2-1
cl[...,:3]*=(.35+.65*orm[...,:1])*(1+.38*nm[...,1:2]-.10*(1-nm[...,2:3])); 
flat=lambda h:np.dstack([np.full((8,8),int(h[i:i+2],16)/255) for i in(0,2,4)]+[np.ones((8,8))])
SRC={'CLOTH':(cl,1152),'FACE':(L('face'),780),'HAIR1':(L('hair1'),384),'HAIR2':(L('hair2'),384),'BODY':(L('body'),192),'HAND':(L('hand'),256),'HAIRB':(L('hairb'),256),
 'IRIS':(L('iris'),320),'LINE':(L('line'),320),'LASH':(L('lash'),256),'BROW':(L('brow'),320),'SHINE':(L('shine'),128),'WHITE':(L('white'),128),'MOUTH':(L('mouth'),128),'EXTRA':(L('extra'),64),
 'TEETH':(L('teeth'),256),'FLAG':(L('flag'),256),'PLATE':(L('plate'),160),'RAG':(L('rag'),192),'ROLL':(L('roll'),192),'SCARF':(L('scarf'),256),'SCARF2':(L('tail'),192),'CANVAS':(L('canvas'),160),'TIN':(L('tin'),128),'RUST':(L('rust'),128),'RUBBER':(L('rubber'),128),'LEATHER':(L('leather'),128),'STEEL':(L('steel'),128),'BONE':(L('bone'),96),
 'STRAP':(flat('2b2628'),32),'FRAME':(flat('a08a58'),32),'LENS':(flat('ffab2a'),32)}
im=np.zeros((S,S,4)); im[...,:3]=.2; im[...,3]=1; cell={}; g=4
free=[(0,0,S,S)]
def put(w,h):
    c=[f for f in free if f[2]>=w and f[3]>=h]; assert c,'放不下'
    f=min(c,key=lambda f:min(f[2]-w,f[3]-h)); free.remove(f); x,y,W,H=f
    if W-w<H-h: free.extend([(x+w,y,W-w,h),(x,y+h,W,H-h)])
    else: free.extend([(x+w,y,W-w,H),(x,y+h,w,H-h)])
    return x,y
print({n:(a.shape[1]/a.shape[0]) for n,(a,s) in SRC.items() if a.shape[0]!=a.shape[1]}, sum(s*s*a.shape[0]/a.shape[1] for a,s in SRC.values())/S/S)
for n,(a,s) in sorted(SRC.items(),key=lambda k:-k[1][1]):
    ar=a.shape[0]/a.shape[1]; w,h=s,max(16,int(round(s*ar))); q=s+2*g,h+2*g; x,y=put(*q)
    pm=a.copy(); al=pm[...,3:]; big=Image.fromarray((np.clip(pm,0,1)*255).astype('u1'))
    if al.min()<.5: # 透明处的颜色先用边上的填好，缩小时不会发灰
        from scipy.ndimage import distance_transform_edt as D; ix=D(al[...,0]<.35,return_distances=False,return_indices=True); pm[...,:3]=pm[ix[0],ix[1]][...,:3]; big=Image.fromarray((np.clip(pm,0,1)*255).astype('u1'))
    r=np.asarray(big.resize((w,h),Image.LANCZOS))/255.; r=np.pad(r,((g,g),(g,g),(0,0)),'edge'); im[y:y+h+2*g,x:x+w+2*g]=r; cell[n]=[(x+g+.5)/S,(y+g+.5)/S,(w-1)/S,(h-1)/S]
for n in('FACE','HAIR1','HAIR2','HAIRB','BODY','CLOTH','HAND','WHITE','MOUTH'): x,y,w,h=[int(round(v*S)) for v in cell[n]]; im[y-g:y+h+g,x-g:x+w+g,3]=1
json.dump(cell,open(WORK+'/t/atlas.json','w')); u8=lambda a:Image.fromarray((np.clip(a,0,1)*255).round().astype('u1'))
import os; os.makedirs(WORK+'/bake',exist_ok=True); u8(im).save(WORK+'/bake/hero.png')
# 变丧尸：皮肤发青，眼睛浑白，衣服发暗，溅血
z=im.copy(); rs=np.random.RandomState(5); k=sum(np.asarray(Image.fromarray(rs.rand(m,m).astype('f')).resize((S,S),Image.BICUBIC))/m**.5 for m in(24,60,140)); k=(k-k.min())/np.ptp(k)
def cellof(n): x,y,w,h=[int(round(v*S)) for v in cell[n]]; return slice(max(0,y-g),y+h+g),slice(max(0,x-g),x+w+g)
for n in('FACE','BODY','HAND'):
    a=z[cellof(n)]; l=a[...,:3].mean(-1,keepdims=True); kk=k[cellof(n)][...,None]; a[...,:3]=(a[...,:3]*.35+l*np.array([.62,.72,.56])*.65)*(.95-.35*sm(.5,.75,kk)); a[...,:3]=a[...,:3]*(1-.6*sm(.66,.72,kk))+np.array([.28,.05,.04])*.6*sm(.66,.72,kk)
a=z[cellof('IRIS')]; a[...,:3]=np.array([.86,.88,.74])*(.55+.6*a[...,:3].max(-1,keepdims=True)); z[cellof('WHITE')][...,:3]*=np.array([.93,.80,.66])
for n in SRC:
    if n in('FACE','BODY','HAND','IRIS','WHITE','SHINE','LENS'): continue
    a=z[cellof(n)]; kk=k[cellof(n)][...,None]; a[...,:3]*=.80; b=.7*sm(.62,.70,kk); a[...,:3]=a[...,:3]*(1-b)+np.array([.25,.04,.035])*b
u8(z).save(WORK+'/bake/zombie_hero.png'); print('剩',max(f[2]*f[3] for f in free))
