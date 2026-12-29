# 把衣服和脸的贴图换成废土配色
import os; SRC,WORK=os.environ['HERO_SRC'],os.environ['HERO_WORK'] # 素材放哪、做到一半的东西放哪，见 build.sh
import numpy as np, json, struct, io, sys
from PIL import Image
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
rgb=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)])
def save(a,n): Image.fromarray((np.clip(a,0,1)*255).astype('u1')).save(WORK+f'/t/{n}.png',compress_level=1)
a=np.asarray(Image.open(SRC+'/outfit/T_Ranger_BaseColor.png').convert('RGB').resize((2048,2048),Image.LANCZOS))/255.; r,g,b=a[...,0],a[...,1],a[...,2]
L=a@np.array([.3,.59,.11]); green=sm(1.0,1.18,g/(r+1e-3))*sm(1.0,1.12,g/(b+1e-3)); vest=green*sm(.19,.27,g); dark=green-vest
def paint(x,m,hexc,ref,k=1.0): t=np.clip(L/ref,0,2.2)[...,None]**k*rgb(hexc); return x*(1-m[...,None])+t*m[...,None]
o=a.copy(); o=paint(o,vest,'c98a1e',.36,.9); o=paint(o,dark,'34343b',.085,.6)
brown=(1-green)*sm(1.35,1.75,r/(b+1e-3))*(1-sm(.42,.55,b)); o=paint(o,brown,'3b2f2c',.33,1.35)
yy,xx=np.mgrid[0:2048,0:2048]*1400/2048
sl=((xx>372)&(xx<645)&(yy>500)&(yy<885))*dark; stripe=(np.sin((yy-xx*-.18)*.165)>-.1)[...,None]; o=np.where((sl>.5)[...,None]&stripe,rgb('b9a884')*np.clip(L/.10,.55,1.25)[...,None]**.5,o) # 一只袖子是脏白条纹
steel=(1-green)*(1-brown)*sm(.38,.5,b); o=paint(o,steel,'9a9a98',.72,1.4)
rs=np.random.RandomState(3)
def noise(n,o=4,s0=6):
    z=np.zeros((n,n))
    for k in range(o): m=s0*2**k; z+=np.asarray(Image.fromarray(rs.rand(m,m).astype('f')).resize((n,n),Image.BICUBIC))/2**k
    z-=z.min(); return z/z.max()
g1=noise(2048,6,5); grime=sm(.44,.66,g1)[...,None]; o=o*(1-.42*grime)+(o*.45+rgb('6b4a30')*.30)*.42*grime; chip=sm(.62,.65,noise(2048,6,24))[...,None]*vest[...,None]; o=o*(1-.55*chip)+rgb('3a2a22')*.55*chip
def cloth(n,name,col,dark,weave=.10,stripes=None,s=512):
    y,x=np.mgrid[0:s,0:s]/s; k=noise(s,5,4); w=1+weave*(np.sin(x*s*1.6)*np.sin(y*s*1.6)); c=(rgb(dark)+(rgb(col)-rgb(dark))*sm(.15,.75,k)[...,None])*w[...,None]
    if stripes: c=stripes(x,y,c,k)
    save(c,name)
bone=rgb('e6d3ab')
cloth(0,'scarf','c8341f','7c1c14',.10,lambda x,y,c,k:c*(.72+.42*np.sin(y*3*6.283+4*np.sin(x*6.283))[...,None]*.5+.14))
cloth(0,'tail','c8341f','7c1c14',.10,lambda x,y,c,k:np.where((((y<.22)&(y>.15))|((y<.10)&(y>.06)))[...,None],bone*(.7+.3*k[...,None]),c))
cloth(0,'canvas','5a5640','34311f',.10); cloth(0,'leather','4a3830','261c19',.03); cloth(0,'rubber','4a4a50','2a2a2e',.05); cloth(0,'tin','c43a22','7a2417',.0,lambda x,y,c,k:np.where((k>.72)[...,None],rgb('6a4632'),c)); cloth(0,'steel','a7a7a4','55504c',.02,lambda x,y,c,k:np.where((k>.66)[...,None],rgb('7a4427'),c))
cloth(0,'roll','8a7a5a','574a36',.08,lambda x,y,c,k:np.where((np.sin(x*40)>.72)[...,None],rgb('7e3b2a')*(.7+.4*k[...,None]),c))
cloth(0,'hazard','e2a92c','a87a20',.0,lambda x,y,c,k:np.where((((x+y)*4)%1<.5)[...,None],rgb('26252a')*(.8+.4*k[...,None]),np.where((k>.75)[...,None],rgb('6d5a45'),c)))
cloth(0,'rust','8a4a2a','4a2618',.0,lambda x,y,c,k:np.where((k<.3)[...,None],rgb('8d8a86'),c)); cloth(0,'bone','ddcfae','a08a66',.0); cloth(0,'rag','3a3036','201a1e',.12,lambda x,y,c,k:np.where((np.sin(x*50)>.80)[...,None],rgb('7e2a1e')*(.7+.4*k[...,None]),c))
cloth(0,'plate','cf921f','8a5f18',.0,lambda x,y,c,k:np.where(((k>.70)|(np.abs(y-.5)>.44)|(np.abs(x-.5)>.46))[...,None],rgb('5c3a26'),c))
def teeth(x,y,c,k):
    tr=lambda q:2*np.abs((q%1)-.5); up=.17+.27*(1-tr(x*6)); dn=.83-.24*(1-tr(x*6+.5)); b=.10*(2*x-1)**2; m=(y>.13+b)&(y<.87-b)&(x>.04)&(x<.96); w=m&((y<up+b)|(y>dn-b)); c=c*.0+rgb('1b191c'); c=np.where(m[...,None],rgb('8e1f18'),c); c=np.where(w[...,None],rgb('e8dcc0')*(.75+.3*k[...,None]),c); return np.where((k>.78)[...,None],c*.5+rgb('6a4632')*.4,c)
cloth(0,'teeth','000000','000000',.0,teeth); cloth(0,'flag','c98a1e','8a5a16',.10,lambda x,y,c,k:np.where((np.hypot((x-.45)*1.5,y-.5)<.24)[...,None],rgb('1d1a1c'),c))
for n in('Normal','ORM'): Image.open(SRC+f'/outfit/T_Ranger_{n}.png').convert('RGB').resize((2048,2048),Image.LANCZOS).save(WORK+f'/t/{n}.png',compress_level=1)
save(o,'cloth')
h=np.asarray(Image.open(SRC+'/outfit/T_Regular_Male_Dark_BaseColor.png').convert('RGB').resize((1024,1024)))/255.; save(h*np.array([1.12,1.04,1.0]),'hand')
f=open(SRC+'/face.glb','rb').read(); n=struct.unpack('<I',f[12:16])[0]; j=json.loads(f[20:20+n]); bo=28+n
def im(i): v=j['bufferViews'][j['images'][i]['bufferView']]; return np.asarray(Image.open(io.BytesIO(f[bo+v.get('byteOffset',0):][:v['byteLength']])).convert('RGBA'))/255.
tan=np.array([.95,.83,.75])
for i,nm in((9,'face'),(16,'body')):
    x=im(i).copy(); x[...,:3]*=tan
    if nm=='face': # 只抹灰，不改五官
        N=x.shape[0]; v,u=np.mgrid[0:N,0:N]*400/N; k=noise(N,5,8); d=lambda cx,cy,rx,ry:np.exp(-(((u-cx)/rx)**2+((v-cy)/ry)**2)**2); m=.50*d(264,262,30,11)*sm(.42,.62,noise(N,5,14))+.0*k+.35*d(205,150,60,20)*sm(.45,.7,k)
        x[...,:3]=x[...,:3]*(1-m[...,None])+rgb('4a3228')*m[...,None]
        for a0 in(246,258): q=np.maximum(np.abs((v-a0)-(u-118)*.10)-3.2,np.abs(u-118)-17)+3*(k-.5); w=sm(1,-1,q)[...,None]*.85; x[...,:3]=x[...,:3]*(1-w)+rgb('241c1e')*w
    save(x,nm)
def ramp(i,nm,lo,hi,p=1.):
    x=im(i).copy(); l=x[...,:3]@np.array([.3,.59,.11]); l=(l-l.min())/(np.ptp(l)+1e-6); x[...,:3]=rgb(lo)+(rgb(hi)-rgb(lo))*(l**p)[...,None]; save(x,nm)
ramp(25,'hair1','1f1a22','5d4038',1.3); ramp(28,'hair2','1f1a22','5d4038',1.3); ramp(22,'hairb','19151b','42302e',1.2); ramp(0,'brow','1c1414','3c2824')
x=im(6).copy(); l=x[...,:3].max(-1); x[...,:3]=np.where((l>.5)[...,None],rgb('ffc445'),1)*0+ (rgb('2a1206')+(rgb('ffb63a')-rgb('2a1206'))*(np.clip(l*1.05,0,1)**1.1)[...,None]); save(x,'iris')
for i,nm in((4,'mouth'),(7,'shine'),(8,'white'),(15,'extra')): save(im(i),nm)
for i,nm in((13,'lash'),(14,'line')): ramp(i,nm,'140d0e','2c1c1a')
