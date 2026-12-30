# 丧尸和队友的配方，一人一个函数。用法见 crew.sh
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from crew import *
def cloth(s,colors): # colors: 亮布（衬衫）、暗布（裤子袖子）、皮子 三种料子各染一种颜色
    a=s.tex['CLOTH']; c=a[...,:3]; l=lum(c); r,g,b=c[...,0],c[...,1],c[...,2]; light=sm(.38,.50,l)*(1-sm(1.35,1.6,r/(b+1e-3))); lea=sm(1.55,2.0,r/(b+1e-3))*sm(.14,.24,l)*(1-light); dark=1-light-lea; t=l[...,None]
    o=rgb(colors[0])*(t/.62)**.9*light[...,None]+rgb(colors[1])*np.clip(t/.16,0,2.2)**.6*dark[...,None]+rgb(colors[2])*np.clip(t/.33,0,2)**.8*lea[...,None]; s.tex['CLOTH']=np.dstack([o*s.relief,np.ones(l.shape)])
def fit(s,r):
    for o in s.cloth:
        for k,v in r.items():
            if k in o.name: s.thin(o,v)
def worn(c,P,M,k,k2): # 旧、脏：深浅不匀，裤脚鞋子沾泥
    cl=M['CLOTH']; c=np.where(cl[...,None],c*(.70+.55*k[...,None]),c); return mix(c,'54432f',.65*sm(.42,.10,P[...,1]+.10*(k-.5))*cl)
def gash(c,P,at,r,on,k2): # 伤口：衣服撕开，里面发黑带肉
    x,y=(P[...,0]-at[0]),(P[...,1]-at[1]); d=np.hypot(x*.62+y*.5,(y*.9-x*.45)*2.1)/r+.55*(k2-.5); c=mix(c,'3a0d0e',.8*sm(1.5,1.05,d)*on); c=mix(c,'140607',sm(1.02,.92,d)*on); return mix(c,'6d1a18',sm(.80,.62,d)*sm(.3,.6,k2)*on)
def plaid(c,P,on,a,b,size=.055):
    l=np.clip(lum(c)/.5,.4,1.5)[...,None]; q=sm(-.15,.15,np.sin(P[...,0]*T/size))+sm(-.15,.15,np.sin(P[...,1]*T/size)); z=rgb(a)+(rgb(b)-rgb(a))*(q/2)[...,None]; line=sm(.965,.985,np.sin(P[...,0]*T/size+1.2))+sm(.965,.985,np.sin(P[...,1]*T/size+1.2)); z=mix(z,'c9bfa4',.35*np.clip(line,0,1)); return np.where(on[...,None],z*l,c)
def tint(dark,light,p=1.):
    def f(a): x=a.copy(); l=lum(x[...,:3]); w=x[...,3]>.3; lo,hi=(l[w].min(),l[w].max()) if w.any() else (0,1); x[...,:3]=rgb(dark)+(rgb(light)-rgb(dark))*(np.clip((l-lo)/(hi-lo+1e-6),0,1)**p)[...,None]; return x
    return f
def alive(hair,brow,iris,skin):
    def look(k,a):
        if k.startswith('HAIR'): return tint(*hair,1.2)(a)
        if k=='BROW': return tint(*brow)(a)
        if k=='IRIS': return tint(*iris,1.1)(a)
        if k in('LASH','LINE'): return tint('140d0e','2c1c1a')(a)
        if k in('FACE','BODY'): a=a.copy(); a[...,:3]*=np.array(skin); a[...,3]=1
        return a
    return look
def dome(s,n,c,r,h,m,z0=0.,bone='Head',nu=16,nv=5): return s.add(n,s.grid(lambda u,v:(c[0]+r[0]*math.cos(u*T)*math.cos(v*math.pi/2),c[1]+r[1]*math.sin(u*T)*math.cos(v*math.pi/2),c[2]+h*math.sin(v*math.pi/2)),nu,nv),m,bone)
def can():
    s=Man('Male'); s.curl=.55; cloth(s,('d8702a','3d6796','6b4a2e')); fit(s,{'Arms':.30,'Body':.50,'Feet':.32,'Legs':1.})
    top=.155*1.17; s.vface('boy',alive(('3a1c10','a4582a'),('2a140c','6a341a'),('0c2438','69b4e6'),(.93,.80,.71)),face={'BRW_Joy':.5,'MTH_Fun':.55,'MTH_Up':.3},trim=lambda c:c.z>top-(.072 if c.y<-.04 else .050))
    x,y,z=s.at; r=(.137,.158); cz=z+top-.050
    dome(s,'cap',(x,y+.004,cz),r,.128,'CAP'); s.add('brim',s.grid(lambda u,v:(x+math.sin((u-.5)*2.5)*(r[0]*.98+.0*v),y+.004-math.cos((u-.5)*2.5)*r[1]*.98-.098*v*math.cos((u-.5)*2.5)**.8,cz+.004-.030*v-.018*v*(2*u-1)**2),10,3),'BRIM','Head')
    for i,(a,w,h) in enumerate(((-62,.034,.046),(58,.040,.036),(105,.036,.050),(-108,.034,.040))): q=math.radians(a); s.box(f'pouch{i}',(.176*math.sin(q),.035-.150*math.cos(q),.985),(w,.022,h),'POUCH','pelvis',(0,0,a)); s.box(f'flap{i}',(.182*math.sin(q),.035-.156*math.cos(q),.985+h*.62),(w*1.06,.022,h*.42),'FLAP','pelvis',(0,0,a))
    s.tube('wr',[(.196,.02,.86),(.200,.02,1.06)],.0095,'STEEL','pelvis',6); s.box('wr2',(.200,.02,1.075),(.013,.030,.022),'STEEL','pelvis'); s.solid('POUCH','6b472c'); s.solid('FLAP','4c301f'); s.solid('STEEL','9c9c98')
    s.tex['CAP']=np.ones((256,256,4)); s.solid('BRIM','24507e')
    def paint(img,P,n,M,J):
        c=img[...,:3].copy(); a=img[...,3].copy(); cl=M['CLOTH']; k=noise3(P,16,3); k2=noise3(P,55,4); X,Y,Z=P[...,0],P[...,1],P[...,2]; x=abs(X); body=M['Body']; l=np.clip(lum(c)/.42,.5,1.35)
        jean=lambda q:rgb(q)*(l*(.82+.35*k))[...,None]
        waist=1.0*.94; bib=body&(((x<.098)&(Y<1.175)&(Z<.02))|(Y<waist)|((abs(x-.078)<.020)&(Y>1.0))|((x<.105)&(Y<1.10)&(Z>.02))); tee=body&~bib; c=np.where(tee[...,None],rgb('d8702a')*(l*.92*(.85+.3*k))[...,None],c); c=np.where(bib[...,None],jean('3f6da0'),c)
        edge=body&(Z<.02)&(((abs(x-.098)<.004)&(Y<1.175)&(Y>waist))|((abs(Y-1.175)<.004)&(x<.098))|(abs(x-.060)<.0025)&(Y>1.03)&(Y<1.125)|(abs(Y-1.03)<.0025)&(x<.060)|(abs(Y-1.115)<.003)&(x<.060)); c=np.where(edge[...,None],rgb('d9a552'),c); btn=body&(Z<.02)&(np.hypot(x-.078,Y-1.160)<.013); c=np.where(btn[...,None],rgb('c9b27a'),c)
        hd=M['HAND']; c=np.where(hd[...,None],c*np.array([1.18,1.30,1.42]),c); sl=cl&M['Arms']&(lum(c)<.42); c=np.where(sl[...,None],rgb('b9ad94')*np.clip(lum(c)/.30,.45,1.15)[...,None],c); g=lum(c)[...,None]; c=np.where(cl[...,None],(g+(c-g)*.80)*.90,c); c=worn(c,P,M,k,k2)*1.03; c=mix(c,'6a5238',.40*sm(.50,.66,noise3(P,7,12))*cl); c=mix(c,'2a2320',.6*sm(.62,.70,k)*sm(.3,.6,k2)*cl)
        if 'FACE' in M: # 雀斑和机油印
            f=M['FACE']; g=noise3(P,150,9,1); e=(s.at.z*K,); d=np.abs(Y-(s.at.z+.062)*K); c=mix(c,'a8562f',.55*sm(.70,.76,g)*sm(.030,.012,d)*sm(.075,.045,x)*f); c=mix(c,'3a2a24',.50*sm(.018,.008,np.hypot((X-.050)*.6,Y-(s.at.z+.028)*K)+.02*(k2-.5))*f)
        q=M['CAP']; c=np.where(q[...,None],rgb('2f6296')*(.75+.4*k)[...,None],c); fz=q&(Z<0); yy=(s.at.z+top+.022)*K; pl=fz&(x<.042)&(abs(Y-yy)<.024); c=np.where(pl[...,None],rgb('e8dcc0')*(.85+.2*k2)[...,None],c); rr=np.hypot(X,Y-yy); c=np.where((pl&(rr<.015)&(rr>.007))[...,None],rgb('c8402a'),c); c=np.where((q&(Y<(cz+.012)*K))[...,None],rgb('24507e'),c)
        for m in('BROW','LASH','LINE','IRIS','SHINE','EXTRA'): 
            if m in M: pass
        return np.dstack([c,a])
    s.bake('can',{'CLOTH':640,'FACE':420,'HAND':224,'IRIS':160,'LASH':160,'LINE':180,'BROW':180,'HAIRV':256,'HAIRV01':256,'HAIRV02':256,'HAIRB':160,'BODY':96,'MOUTH':64,'SHINE':64,'WHITE':64,'EXTRA':32,'CAP':200},paint,fingers=True)

def dye(s,m,dark,light,p=1.): # 整件染成一种颜色，保留原来的褶子
    a=s.tex[m]; l=lum(a[...,:3]); lo,hi=np.percentile(l,3),np.percentile(l,97); t=np.clip((l-lo)/(hi-lo+1e-6),0,1.15)**p; s.tex[m]=np.dstack([(rgb(dark)+(rgb(light)-rgb(dark))*t[...,None])*(s.relief if m=='CLOTH' else 1),np.ones(l.shape)])
SZ={'CLOTH':600,'SKIN':352,'HAND':200,'HAIR':240,'EYES':64}; FIT={'Arms':.17,'Body':.30,'Feet':.20,'Legs':.95}
def stripes(c,on,q,col,k=None): return mix(c,col,q*on)
def finish(s,name,paint,extra={},skin={},glow=()):
    def full(img,P,n,M,J):
        c=rot(s,img[...,:3].copy(),P,n,M,J,**skin); a=img[...,3].copy(); k=noise3(P,18,3); k2=noise3(P,60,4); c,a=paint(c,a,P,n,M,J,k,k2)
        for g in('EYES',)+tuple(glow):
            if g in M: a[M[g]]=.75
        return np.dstack([c,a])
    s.bake(name,{**SZ,**extra},full)
def modern(c,P,M,col,k): # 抹掉古装的系带和菱形皮带扣，换成现代的门襟扣子和方扣
    b=M['Body']&(P[...,2]<.0); x=abs(P[...,0]); y=P[...,1]; s1=b&(x<.036)&(y>.955)&(y<1.20); c=np.where(s1[...,None],rgb(col)*(.62+.45*k)[...,None],c); c=np.where((s1&(x<.0022))[...,None],rgb(col)*.35,c); c=np.where((s1&(np.hypot(x,(y+.02)%.052-.026)<.0065))[...,None],rgb('d8cdb0')*.8,c)
    s2=b&(x<.055)&(y>.872)&(y<.955); c=np.where(s2[...,None],rgb('3a2a20')*(.7+.5*k)[...,None],c); q=np.maximum(x/1.25,abs(y-.913)); return np.where((s2&(q<.024)&(q>.015))[...,None],rgb('b9a36a')*(.7+.5*k)[...,None],c)
def lin(): # 林婶：草帽、花白头发、围裙
    s=Man('Female'); s.curl=.5; cloth(s,('5f8a4a','3f5872','5a3d28')); fit(s,{'Arms':.17,'Body':.7,'Feet':.32,'Legs':.8}); top=.155*1.15
    s.vface('aunt',alive(('6e6a68','c9c4bc'),('4a4442','8a827c'),('2a1a10','a8743c'),(.93,.80,.71)),size=1.15,face={'BRW_Joy':.35,'MTH_Fun':.7,'EYE_Joy':.42},trim=lambda c:c.z>top-.085 or c.z<-.055,thin=.20); x,y,z=s.at; cz=z+top-.055; r=(.140,.158)
    dome(s,'crown',(x,y+.004,cz),r,.150,'HAT'); s.add('brim',s.grid(lambda u,v:(x+(r[0]*.97+.150*v)*math.sin(u*T),y+.004-(r[1]*.97+.150*v)*math.cos(u*T),cz+.006-.030*v**1.5+.016*v*math.sin(u*T*3+1)+.012*v*math.cos(2*u*T)),20,3),'BRIM','Head'); s.tube('band',[(x+r[0]*1.03*math.sin(t),y+.004-r[1]*1.03*math.cos(t),cz+.022) for t in np.linspace(0,T,17)],.013,'BAND','Head',4)
    thick(s,{'spine_01':1.20,'spine_02':1.10,'pelvis':1.10,'upperarm':1.18,'lowerarm':1.10,'thigh':1.12,'calf':1.08}); skirt(s,'apron',1.03,.60,(.176,.156),(.232,.226),'APRON',22,4,ruff=.008); o=s.obs[-1]; g=bmesh.new(); g.from_mesh(o.data); bmesh.ops.delete(g,geom=[f for f in g.faces if f.calc_center_median().y>.07],context='FACES'); g.to_mesh(o.data); g.free()
    for i,q in enumerate((-.10,.10)): s.box(f'glove{i}',(q*1.80,-.02+.03*i,.985),(.030,.040,.040),'BAG','pelvis',(0,0,20*q))
    for m in('HAT','BRIM','APRON'): s.tex[m]=np.ones((256,256,4))
    s.solid('BAND','b8402e'); s.solid('BAG','8a5a34')
    def paint(img,P,n,M,J):
        c=img[...,:3].copy(); a=img[...,3].copy(); cl=M['CLOTH']; k=noise3(P,16,3); k2=noise3(P,55,4); X,Y,Z=P[...,0],P[...,1],P[...,2]; B=M['Body']; f=M['FACE']; l=np.clip(lum(c)/.42,.45,1.35)[...,None]
        c=np.where(B[...,None],rgb('668f4e')*l*(.85+.3*k)[...,None],c); dots=B&(np.hypot((X+.02)%.04-.02,(Y+.02)%.04-.02)<.0055); c=np.where(dots[...,None],rgb('d8dcb8')*.9,c); bib=B&(Z<.0)&(abs(X)<.082)&(Y<1.17); strap=B&(abs(abs(X)-.066)<.013)&(Y>=1.0); ap=M['APRON']|bib|strap|B&(abs(Y-.905)<.018); c=np.where(ap[...,None],rgb('cbbf9f')*(.78+.35*k)[...,None],c); poc=M['APRON']&(abs(abs(X)-.0)<.085)&(Y>.70)&(Y<.80); line=poc&((abs(X)>.081)|(Y<.704)|(Y>.793)|(abs(X)<.002)); c=np.where(line[...,None],rgb('8a7a58'),c)
        c=mix(c,'7a5a38',.55*sm(.56,.68,k)*ap); c=mix(c,'5d7a3a',.45*sm(.62,.7,k2)*sm(.75,.6,Y)*M['APRON']); gl=M['Arms']&(lum(c)<.40)&(Y<J['fore_L'][1]+.02); c=np.where(gl[...,None],rgb('9a7a4a')*np.clip(lum(c)/.28,.5,1.3)[...,None],c); c=worn(c,P,M,k,k2)*1.02
        e=(s.at.z+.062)*K; ax=abs(X); w=lambda x0,y0,sl,ln:sm(.0022,.0004,abs(Y-y0-sl*(ax-x0)))*sm(ln,ln*.4,abs(ax-x0-ln)); c=mix(c,'9a6048',.62*np.clip(w(.058,e+.004,.35,.010)+w(.058,e-.004,-.25,.010)+w(.050,e-.030,-.35,.012)+sm(.0025,.0005,abs(ax-.026-.35*(e-.040-Y)))*sm(.018,.008,abs(Y-e+.052)),0,1)*f); c=mix(c,'d8745a',.28*sm(.030,.008,np.hypot(ax-.048,Y-e+.034))*f)
        h=M['HAT']|M['BRIM']; th=np.arctan2(X,-Z); wv=.5+.5*np.sin(np.where(M['BRIM'],np.hypot(X,Z)*820,Y*820))*np.sin(th*60); c=np.where(h[...,None],rgb('d8b05a')*(.62+.30*wv+.25*k)[...,None],c); return np.dstack([c,a])
    s.bake('lin',{'CLOTH':560,'FACE':400,'HAND':180,'IRIS':150,'LASH':150,'LINE':160,'BROW':160,'HAIRB':120,'BODY':96,'MOUTH':64,'SHINE':64,'WHITE':64,'EXTRA':32,'HAT':150,'BRIM':170,'APRON':170,'HAIRV':110,**{f'HAIRV{i:02d}':110 for i in range(9)}},paint,fingers=True)

def xiaoman(): # 小满：快餐店厨子。船形帽、红白条衬衫、油渍围裙、瓶盖项链，背一口大铁锅当盾
    s=Man('Female'); metal(s); s.curl=.5; cloth(s,('c8442e','3b3f4c','4a3328')); fit(s,{'Arms':.14,'Body':.40,'Feet':.24,'Legs':.52}); top=.155*1.17
    s.vface('girl',alive(('3a1a10','c06a34'),('3a1a10','7a4020'),('2c1808','c8863a'),(.95,.83,.74)),size=1.17,face={'BRW_Joy':.4,'MTH_Fun':.75,'MTH_Up':.25},trim=lambda c:c.z<-.075,thin=.11); x,y,z=s.at
    cz=z+top+.040; tilt=lambda X:.30*(X-x)
    def cap(u,v): c_,s_=math.cos(u*T),math.sin(u*T); w=1-.72*max(v,0)**1.6; X=x+.014+.088*w*math.copysign(abs(s_)**.75,s_); return (X,y+.012-(.140-.026*v)*math.copysign(abs(c_)**.85,c_),cz-.052*(1-v)*(.4+.6*abs(s_))-.022+.088*v+.022*abs(c_)**3*max(v,0)-tilt(X))
    s.add('cap',s.grid(cap,24,5),'CAP','Head'); s.add('fold',s.grid(lambda u,v:(lambda q:(x+.014+(q[0]-x-.014)*1.07,y+.012+(q[1]-y-.012)*1.05,q[2]))(cap(u,-.04+.56*v)),24,2),'FOLD','Head'); s.tube('badge',[(x-.030,y-.112,cz+.012),(x-.032,y-.128,cz+.012)],.018,'CAPS','Head',10)
    thick(s,{'upperarm':1.05,'lowerarm':1.0}); skirt(s,'apron',1.02,.66,(.150,.132),(.205,.200),'APRON',22,4,ruff=.007); o=s.obs[-1]; g=bmesh.new(); g.from_mesh(o.data); bmesh.ops.delete(g,geom=[f for f in g.faces if f.calc_center_median().y>.06],context='FACES'); g.to_mesh(o.data); g.free()
    # 背上的铁锅，锅底朝外；锅铲和汤勺插在旁边。
    C=(0,.150,1.235); s.add('wok',s.grid(lambda u,v:(C[0]+.185*math.sin(v*1.45)/.993*math.cos(u*T),C[1]+.078*math.cos(v*1.45),C[2]+.185*math.sin(v*1.45)/.993*math.sin(u*T)),22,6),'WOK','spine_03'); s.tube('rim',[(C[0]+.186*math.cos(t),C[1]+.008,C[2]+.186*math.sin(t)) for t in np.linspace(0,T,23)],.0075,'RIM','spine_03',5)
    s.tube('wokh',[(.120,.158,1.372),(.150,.160,1.405),(.215,.160,1.480)],[.012,.015,.018],'WOOD','spine_03',7)
    s.tube('sp0',[(-.085,.140,1.18),(-.150,.150,1.46)],.0065,'RIM','spine_03',6); s.box('sp1',(-.166,.151,1.520),(.036,.004,.050),'RIM','spine_03',(0,-13,0),.10)
    s.tube('la0',[(-.185,-.01,1.02),(-.196,-.015,.86)],.006,'RIM','pelvis',5); ball(s,'la1',(-.198,-.018,.845),(.034,.034,.024),'RIM','pelvis',10,6)
    for i,t in enumerate(np.linspace(-1.05,1.05,7)): c=(.088*math.sin(t),-.050-.058*math.cos(t)-.022*(1-abs(t)),1.300-.055*math.cos(t)); s.tube(f'bc{i}',[c,(c[0]*1.05,c[1]-.008,c[2])],.0145,'CAPS' if i%2 else 'CAPS2','spine_03',8)
    tw=[Vector(q) for q in((.088,-.158,1.12),(.090,-.172,1.20),(.096,-.146,1.30),(.106,-.065,1.392),(.110,.010,1.408),(.110,.075,1.375),(.106,.112,1.30))]; s.add('towel',s.grid(lambda u,v:(lambda t,i:tuple(tw[i].lerp(tw[min(i+1,6)],t-i)+Vector((s.side*0+(v-.5)*.078,0,-.010*abs(v-.5)*2*(u>.35)*(u<.9)))))(u*6,min(int(u*6),6)),12,3),'TOWEL','spine_03')
    # 右肩扣一只锅盖当护肩。
    e='r'; sh=s.J('upperarm_r'); q=1 if sh.x>0 else -1; a0=Vector((q*.75,-.10,.65)).normalized(); b0=a0.cross(Vector((0,1,0))).normalized(); c0=a0.cross(b0); at=sh+a0*.052
    s.add('lid',s.grid(lambda u,v:tuple(at+a0*(.030*math.cos(v*1.5))+(b0*math.cos(u*T)+c0*math.sin(u*T))*.098*math.sin(v*1.5)),18,4),'LID','upperarm_r'); s.tube('lidrim',[tuple(at+a0*.004+(b0*math.cos(t)+c0*math.sin(t))*.098) for t in np.linspace(0,T,19)],.006,'RIM','upperarm_r',5); s.tube('knob',[tuple(at+a0*.026),tuple(at+a0*.040),tuple(at+a0*.056)],[.007,.016,.013],'RED','upperarm_r',8)
    for m in('CAP','FOLD','APRON','WOK','TOWEL','LID'): s.tex[m]=np.ones((256,256,4))
    s.solid('CAPS','d8a53a'); s.solid('CAPS2','b8bcc0'); s.solid('RED','c23a2a'); s.solid('RIM','8b9095'); s.solid('WOOD','7a4e2c')
    def paint(img,P,n,M,J):
        c=img[...,:3].copy(); a=img[...,3].copy(); cl=M['CLOTH']; k=noise3(P,16,3); k2=noise3(P,55,4); X,Y,Z=P[...,0],P[...,1],P[...,2]; B=M['Body']; f=M['FACE']; l=np.clip(lum(c)/.42,.30,1.35)[...,None]**.38
        th=np.arctan2(X,-Z)*.125; st=sm(-.10,.10,np.sin(th*T/.026)); shirt=B&(Y>.86); c=np.where(shirt[...,None],(rgb('c23a2c')*st[...,None]+rgb('ece0c6')*(1-st)[...,None])*l*(.88+.25*k)[...,None],c); v=B&(Z<-.02)&(abs(X)<.006)&(Y>.94); c=np.where(v[...,None],rgb('8c2419'),c); bt=B&(Z<-.02)&(np.hypot(X,(Y+.02)%.050-.025)<.0065); c=np.where(bt[...,None],rgb('f0dca0'),c); col=B&(Y>1.235); c=np.where(col[...,None],rgb('ece0c6')*l,c)
        sl=M['Arms']&cl; up=sl&(Y>J['fore_L'][1]+.035); c=np.where(up[...,None],rgb('c23a2c')*np.clip(lum(c)/.30,.5,1.35)[...,None],c); cuff=sl&(abs(Y-J['fore_L'][1]-.045)<.016); c=np.where(cuff[...,None],rgb('ece0c6')*(.75+.35*k)[...,None],c)
        gl=sl&(Y<J['fore_L'][1]+.029); c=np.where(gl[...,None],rgb('a06a38')*np.clip(lum(c)/.20,.55,1.3)[...,None],c)
        ld=M['LID']; c=np.where(ld[...,None],rgb('a9b0b4')*(.62+.6*k)[...,None],c); c=mix(c,'8a4a22',.6*sm(.58,.68,k2)*ld)
        ap=M['APRON']; bel=B&(abs(Y-.893)<.017); w=ap|bel; c=np.where(w[...,None],rgb('e6dcc4')*(.80+.30*k)[...,None],c); hem=ap&(Y<.592); c=np.where(hem[...,None],rgb('c23a2c')*(.8+.3*k)[...,None],c); po=ap&(abs(X)<.075)&(Y>.69)&(Y<.79); ln=po&((abs(X)>.0715)|(Y<.6935)|(Y>.783)); c=np.where(ln[...,None],rgb('a8937a'),c); c=mix(c,'8a5a2a',.55*sm(.56,.68,k)*w); c=mix(c,'b8301c',.8*sm(.030,.022,np.hypot(X-.085,(Y-.735)*.8)+.02*(k2-.5))*ap); c=mix(c,'d8952a',.8*sm(.022,.015,np.hypot(X+.10,(Y-.66)*.8)+.02*(k2-.5))*ap)
        c=worn(c,P,M,k,k2)*1.03
        q=M['CAP']|M['FOLD']; c=np.where(q[...,None],rgb('f0e8d6')*(.84+.22*k)[...,None],c); fo=M['FOLD']; e=(cz+.026)*K; bd=fo&(abs(np.sin((Y*1.0)*T/.034))>.80); c=np.where(bd[...,None],rgb('c23a2c')*(.85+.2*k)[...,None],c); c=mix(c,'9a7a52',.35*sm(.60,.70,k2)*q)
        wk=M['WOK']; R=np.hypot(X,Y-1.235*K); c=np.where(wk[...,None],rgb('34363a')*(.70+.7*k)[...,None],c); c=mix(c,'8a3f1c',.55*sm(.56,.66,k2)*wk*sm(.05,.13,R)); c=mix(c,'17181a',.8*sm(.09,.03,R+.05*(k-.5))*wk); sc=wk&(abs(np.sin(R*T/.021))<.10); c=mix(c,'74787c',.35*sc)
        t=M['TOWEL']; c=np.where(t[...,None],rgb('dfe4e0')*(.80+.3*k)[...,None],c); tl=t&(abs((Z+Y+.01)%.045-.022)<.004); c=np.where(tl[...,None],rgb('3f7f8c'),c)
        ax=abs(X); ey=(s.at.z+.062)*K; g=noise3(P,230,9,1); c=mix(c,'b8623a',.32*sm(.70,.76,g)*sm(.020,.008,abs(Y-ey+.026))*sm(.070,.045,ax)*f); c=mix(c,'e0705a',.30*sm(.028,.006,np.hypot(ax-.046,Y-ey+.034))*f); c=mix(c,'f0e6d8',.85*sm(.009,.006,np.hypot((X-.050)*.55,Y-ey+.040)+.006*(k2-.5))*f) # 脸上沾一点面粉
        return np.dstack([c,a])
    s.bake('xiaoman',{'CLOTH':560,'FACE':400,'HAND':180,'IRIS':150,'LASH':150,'LINE':160,'BROW':160,'HAIRB':150,'BODY':96,'MOUTH':64,'SHINE':64,'WHITE':64,'EXTRA':32,'CAP':110,'FOLD':150,'APRON':190,'WOK':170,'TOWEL':80,'LID':80,'HAIRV':130,**{f'HAIRV{i:02d}':130 for i in range(9)}},paint,fingers=True)
def dashan(): # 大山：伐木工。毛线帽、大胡子、红黑格子衫、背带裤，膀大腰圆，背着老斧头
    s=Man('Male'); metal(s); s.curl=.6; cloth(s,('a8302a','4a4a38','4e3422')); fit(s,{'Arms':.23,'Body':.40,'Feet':.26,'Legs':.85})
    top=.155*1.15; s.vface('boy',alive(('2a120a','8a4420'),('24100a','5a2c14'),('1c1208','8a5a2c'),(.86,.70,.58)),size=1.15,face={'BRW_Angry':.30,'MTH_Down':.15,'EYE_Joy':.18},trim=lambda c:c.z>top-.070 or c.y<-.07); x,y,z=s.at
    thick(s,{'spine_01':1.30,'spine_02':1.24,'spine_03':1.16,'pelvis':1.20,'upperarm':1.36,'lowerarm':1.32,'hand':1.14,'thigh':1.20,'calf':1.18,'neck_01':1.22,'foot':1.06},lambda X,Yy,q:(0,-.030*math.exp(-((q-1.08)/.11)**2-(X/.17)**2)*(Yy<.0),0))
    cz=z+top-.060; r=(.139,.158); dome(s,'beanie',(x,y+.006,cz),r,.142,'KNIT',nu=20,nv=6); s.add('cuff',s.grid(lambda u,v:(lambda R:(x+r[0]*R*math.sin(u*T),y+.006-r[1]*R*math.cos(u*T),cz-.018+.064*v+.012*math.cos(u*T)))(1.02+.055*math.sin(math.pi*min(1,.15+.80*v))),24,4),'CUFF','Head')
    ball(s,'pom',(x,y+.020,cz+.152),(.034,.034,.030),'POM','Head',9,6)
    # 大胡子：贴着下巴兜过来一整片，底下几绺尖。
    def beard(u,v):
        a=(u-.5)*2*1.62; f=math.cos(a/1.62*math.pi/2); zt=z+.050-.056*f**.7; zb=z-.040-.125*f**1.1+.014*math.sin(u*T*4.5); w=v; R=1+.16*math.sin(math.pi*min(1,w*1.15))**.8-.10*w**3
        return (x+.096*R*math.sin(a)*(1-.06*w*f),y+.018-(.098+.034*f*w)*R*math.cos(a)-.020*f,zt+(zb-zt)*w)
    s.add('beard',s.grid(beard,22,7),'BEARD','Head')
    for q in(-1,1): s.tube(f'mous{q}',[(x+q*.002,y-.128,z+.014),(x+q*.026,y-.130,z+.008),(x+q*.052,y-.112,z-.012),(x+q*.064,y-.092,z-.036)],[.012,.016,.013,.003],'MOUS','Head',6)
    # 背带、腰带扣和背上的斧头。
    A=lambda t:(s.side*(.16-.34*t),.205,.95+.58*t)
    s.tube('axh',[A(0),A(.3),A(.7),A(1.06)],[.016,.014,.014,.017],'WOOD','spine_03',7); h=Vector(A(.95)); s.box('axe0',tuple(h),(.036,.022,.040),'STEEL','spine_03',(0,30*s.side,0),.1)
    d=Vector((s.side*.86,0,.51)); up=Vector((-s.side*.51,0,.86)); vs=[h+d*.03+up*.034,h+d*.03-up*.034,h+d*.135+up*.082,h+d*.135-up*.090]; F=[]; 
    for o in(-.013,.013): F+=[tuple(v+Vector((0,o if i<2 else o*.12,0))) for i,v in enumerate(vs)]
    me=bpy.data.meshes.new('blade'); me.from_pydata(F,[],[(0,1,3,2),(4,6,7,5),(0,2,6,4),(1,5,7,3),(2,3,7,6),(0,4,5,1)]); me.uv_layers.new(name='UVMap'); me.update(); s.add('axe1',me,'EDGE','spine_03',False)
    s.tex['CHAIN'][...,:3]*=1.1; 
    for i,t in enumerate(np.linspace(0,T,27)[:-1]): c=Vector((.226*math.sin(t),.006-.196*math.cos(t),1.17+.17*math.sin(t))); s.box(f'link{i}',tuple(c),(.018,.006,.013 if i%2 else .009),'CHAIN','spine_02',(0,-36*math.cos(t),math.degrees(math.atan2(.232*math.sin(t),.236*math.cos(t)))),.12); (i%3==0) and spike(s,f'tooth{i}',tuple(c+Vector((0,0,.008))),tuple(c*1.0+Vector((.012*math.sin(t),-.012*math.cos(t),.034))),.008,'EDGE','spine_02',4)
    s.box('pouch',(s.side*-.205,-.02,.93),(.040,.062,.058),'POUCH','pelvis',(0,0,8)); s.solid('POUCH','6b472c'); s.solid('WOOD','a87442'); s.solid('EDGE','9ba1a5'); s.solid('STEEL','a8342a')
    for m in('KNIT','CUFF','BEARD','POM','MOUS'): s.tex[m]=np.ones((256,256,4))
    def paint(img,P,n,M,J):
        c=img[...,:3].copy(); a=img[...,3].copy(); cl=M['CLOTH']; k=noise3(P,16,3); k2=noise3(P,55,4); X,Y,Z=P[...,0],P[...,1],P[...,2]; B=M['Body']; ax=abs(X); f=M['FACE']; l=np.clip(lum(c)/.42,.5,1.35)[...,None]
        fa=J['fore_L'][1]; sl=M['Arms']&cl; el=sl&(Y>fa-.055); sh=(B&(Y>.86))|el; g=np.repeat(np.clip(lum(c),.24,.62)[...,None],3,-1); c=np.where(sh[...,None],plaid(g*1.15,P,sh,'c4372b','241c1e',.082),c)
        gl=sl&~el; hd=M['HAND']; c=np.where(gl[...,None],rgb('a8783e')*np.clip(lum(c)/.28,.55,1.3)[...,None],c); c=np.where(hd[...,None],c*np.array([1.12,1.16,1.18]),c); c=mix(c,'6a4028',.35*sm(.60,.70,noise3(P,90,14,1))*hd); gv=hd&(Y<J['hand_L'][1]+.050); c=np.where(gv[...,None],rgb('8a5a2e')*(.65+.6*k)[...,None],c); c=mix(c,'c89a5a',.9*(gv&(Y>J['hand_L'][1]+.036)))
        pl=B&(Z<-.02)&(ax<.0035)&(Y>.93); c=np.where(pl[...,None],rgb('2a1a18'),c); bt=B&(Z<-.02)&(np.hypot(X,(Y+.01)%.056-.028)<.0070); c=np.where(bt[...,None],rgb('e0cfa0'),c); st=B&(abs(ax-.088)<.015)&(Y>.89); c=np.where(st[...,None],rgb('5a3a22')*(.8+.4*k)[...,None],c); ed=B&(abs(abs(ax-.088)-.012)<.0016)&(Y>.89); c=np.where(ed[...,None],rgb('c89a5a'),c)
        by=B&(Y>.845)&(Y<.895); c=np.where(by[...,None],rgb('3a261a')*(.8+.4*k)[...,None],c); q=np.maximum(ax/1.3,abs(Y-.870)); bk=B&(Z<0)&(q<.023); c=np.where(bk[...,None],rgb('c8a252')*(.7+.5*k)[...,None],c); c=np.where((bk&(q<.013))[...,None],rgb('3a261a'),c); cp=B&(np.hypot(ax-.088,Y-.935)<.012)&(Z<0); c=np.where(cp[...,None],rgb('c8a252'),c)
        c=worn(c,P,M,k,k2)*1.05; c=mix(c,'c8a878',.45*sm(.64,.72,noise3(P,34,12))*(sh|M['Legs']&cl)*sm(.2,.6,k)) # 沾着木屑
        th=np.arctan2(X,-Z); kn=M['KNIT']; rb=.5+.5*np.sin(th*46); cb=.5+.5*np.sin(Y*T/.012+np.sign(np.sin(th*46))); c=np.where(kn[...,None],rgb('d8982a')*(.55+.30*rb+.18*cb+.15*k)[...,None],c); bd=kn&(abs(Y-(cz+.062)*K)<.010); c=np.where(bd[...,None],rgb('e8dcc0')*(.6+.3*rb+.15*cb)[...,None],c); cu=M['CUFF']; c=np.where(cu[...,None],rgb('8a4a1e')*(.62+.45*rb+.15*k)[...,None],c); c=np.where(M['POM'][...,None],rgb('e8dcc0')*(.62+.5*k2)[...,None],c)
        bd=M['BEARD']|M['MOUS']; w=.5+.5*np.sin(np.arctan2(X,-Z-.02)*52+5*k); w2=noise3(np.dstack([X*4,Y*.35,Z*4]),26,8,2); c=np.where(bd[...,None],(rgb('4a2010')*(1-w2[...,None])+rgb('b05e2c')*w2[...,None])*(.75+.45*w)[...,None],c); c=mix(c,'c8c0b0',.35*sm(.62,.72,noise3(P,30,31))*bd*(ax<.04))
        ey=(s.at.z+.062)*K; c=mix(c,'c86a48',.30*sm(.026,.008,np.hypot(ax-.045,Y-ey+.032))*f); sc=sm(.0026,.0008,abs((X-.050)+.35*(Y-ey-.012)))*sm(.034,.026,abs(Y-ey-.004)); c=mix(c,'e8b49a',.8*sc*f); return np.dstack([c,a])
    s.bake('dashan',{'CLOTH':600,'FACE':380,'HAND':190,'IRIS':140,'LASH':140,'LINE':150,'BROW':160,'HAIRV':150,'HAIRV01':150,'HAIRV02':150,'HAIRB':130,'BODY':96,'MOUTH':64,'SHINE':64,'WHITE':64,'EXTRA':32,'KNIT':190,'CUFF':130,'POM':48,'MOUS':70,'BEARD':200,'TIRE':96,'CHAIN':32,'STEEL':8},paint,fingers=True)

# ---- 废铁件：贴图按展开画，螺丝、锈、斜条都是死的，哪只丧尸都能用 ----
def metal(s):
    n=128; v,u=np.mgrid[0:n,0:n]/(n-1.); v=1-v; Q=np.dstack([u,v,u*0]); k=noise3(Q,5,201); k2=noise3(Q,17,202); O=np.ones((n,n)); R=lambda c:np.dstack([np.clip(c,0,1),O]); g=lambda h,a,b:rgb(h)*(a+b*k)[...,None]
    def aged(c,rust=.55): c=mix(c,'8f4319',.85*sm(rust,rust+.10,k)); return mix(c,'5a2812',.7*sm(.60,.68,k2)*sm(rust-.1,rust+.05,k))
    def bolts(c):
        for x in(.12,.88):
            for y in(.12,.88): d=np.hypot(u-x,v-y); c=mix(c,'2a221e',sm(.075,.055,d)); c=mix(c,'c4c2ba',sm(.050,.035,d))
        e=np.minimum(np.minimum(u,1-u),np.minimum(v,1-v)); return mix(c,'d8d4ca',.45*sm(.05,.02,e)*sm(.4,.6,k2))
    s.tex['IRON']=R(bolts(aged(g('727a80',.55,.7)))); st=sm(-.12,.12,np.sin((u+v)*T*2.4))[...,None]; s.tex['HAZ']=R(bolts(aged((rgb('e0a41c')*st+rgb('1c1c1e')*(1-st))*(.7+.5*k)[...,None],.62)))
    c=g('b4bac0',.62,.6); c=mix(c,'8a3c1c',.6*sm(.55,.65,k2)); s.tex['STEEL']=R(mix(c,'5a0f12',.80*sm(.66,.95,v+.35*(k-.5)))); s.tex['CHAIN']=R(g('8d9296',.5,.8))
    w=np.sin(u*T*9+np.where(np.sin(v*T*2)>0,0,1.6)); s.tex['TIRE']=R(g('2c2c2f',.55,.6)*(.75+.45*sm(-.2,.2,w))[...,None]); s.tex['MOHAWK']=R(mix(g('d02a1c',.6,.7),'2a0e0c',.8*sm(.45,.05,v))); s.tex['RUBBER']=R(g('1e1f22',.7,.6)); s.tex['BLUE']=R(bolts(aged(g('3a6a94',.6,.6),.5))); s.tex['RED']=R(bolts(aged(g('b8321f',.6,.6),.5)))
    d=np.hypot(u-.5,v-.5); c=g('c8241c',.75,.4); c=mix(c,'e6e0d0',(abs(v-.5)<.10)*(abs(u-.5)<.34)*1.); s.tex['SIGN']=R(aged(c,.60)); s.side=1 if s.rig.data.bones['upperarm_l'].head_local.x>0 else -1; s.J=lambda b:s.rig.data.bones[b].head_local.copy()
SCRAP={'IRON':104,'HAZ':104,'STEEL':56,'CHAIN':32,'TIRE':96,'MOHAWK':56,'RUBBER':40,'BLUE':104,'RED':96,'SIGN':112}
def spike(s,n,at,to,r,m,bone,k=5): at,to=Vector(at),Vector(to); return s.tube(n,[at,at+(to-at)*.98,to],[r,r*.12,r*.02],m,bone,k)
def mohawk(s,h=1.75,n=8,m='MOHAWK',r=.026,a=.22,b=2.45):
    for i,t in enumerate(np.linspace(a,b,n)): p=lambda R:(0,.020-R*.150*math.cos(t+.35),s.eye+.050+R*.125*math.sin(t+.35)); spike(s,f'mo{i}',p(.72),p(h-.045*abs(i-n*.4)**1.4),r,m,'Head')
def jaw(s,m='IRON',teeth=5):
    s.box('jaw',(0,-.098,s.mouth-.066),(.062,.040,.026),m,'Head',(10,0,0),.12)
    for i,x in enumerate(np.linspace(-.045,.045,teeth)): spike(s,f'fang{i}',(x,-.128+abs(x)*.3,s.mouth-.055),(x*1.05,-.142+abs(x)*.3,s.mouth-.012),.010,'STEEL','Head',4)
def nails(s,seed=1,n=3):
    r=np.random.RandomState(seed)
    for i in range(n): a=r.uniform(.2,2.9)*(1 if i%2 else -1); e=r.uniform(.5,1.1); d=Vector((math.sin(a)*math.cos(e),-math.cos(a)*math.cos(e),math.sin(e))); c=Vector((0,.02,s.eye+.035)); s.tube(f'nail{i}',[c+Vector((d.x*.085,d.y*.11,d.z*.09)),c+Vector((d.x*.16,d.y*.19,d.z*.17))],.0055,'STEEL','Head',4)
def tires(s,e='l',n=3,r=.115,spikes=6,k=1.):
    q=s.side*(1 if e=='l' else -1); sh=s.J('upperarm_'+e); cx=lambda j:q*(abs(sh.x)+.005+.042*j*k)
    for j in range(n): R=(r-.014*j)*k; s.tube(f'tire{e}{j}',[(cx(j),sh.y+R*math.cos(t),sh.z+.012+R*math.sin(t)) for t in np.linspace(-.35,math.pi+.35,9)],.026*k,'TIRE','upperarm_'+e,5)
    for j,(t,o) in enumerate(((.7,0),(1.57,0),(2.4,0),(1.1,1),(2.0,1),(1.57,2))[:spikes]): R=(r+.013-.014*o)*k; spike(s,f'sp{e}{j}',(cx(o),sh.y+R*math.cos(t),sh.z+.012+R*math.sin(t)),(cx(o)+q*.02,sh.y+(R+.075*k)*math.cos(t),sh.z+.012+(R+.075*k)*math.sin(t)),.015*k,'STEEL','upperarm_'+e)
def along(s,a,b): e=s.J(a); d=s.J(b)-e; return lambda t,oy=0,oz=0:tuple(e+d*t+Vector((0,oy,oz)))
def brace(s,e='r',m='HAZ',claws=3,k=1.,long=1.95):
    q=along(s,'lowerarm_'+e,'hand_'+e); s.tube('brace'+e,[q(.18),q(.22),q(.86),q(.90)],[.046*k,.058*k,.050*k,.040*k],m,'lowerarm_'+e,7)
    for j in range(claws): o=(j-(claws-1)/2)*.030*k; s.tube(f'blade{e}{j}',[q(.45,o*.7,.050*k),q(1.25,o*1.5,.040*k),q(long,o*2,.012)],[.010*k,.011*k,.001],'STEEL','lowerarm_'+e,4)
def chain(s,rx=.170,ry=.165,z=1.22,tilt=.13,bone='spine_02',n=26,name='chain',cy=.010): s.tube(name,[(rx*math.sin(t),cy-ry*math.cos(t),z+tilt*math.sin(t)) for t in np.linspace(0,T,n)],[.012 if i%2 else .007 for i in range(n)],'CHAIN',bone,4)
def pads(s,m='HAZ',es='r',z=0,w=.050,h=.066):
    for e in es: c=s.J('calf_'+e); s.box('pad'+e,(c.x,c.y-.082-(w-.05)*1.6,c.z+z),(w,.018,h),m,'calf_'+e,bevel=.10)
def ghoul(sex='Male',colors=('6a3a2c','3a3d42','33261d'),gape=20,hollow=1.3,big=1.15,fits={},outfit='Peasant',keep=('Body','Legs','Feet'),dyed=None,locks=None,**k):
    s=Man(sex,keep,outfit); s.curl=.1; (dye(s,'CLOTH',*dyed) if dyed else cloth(s,colors)); f=sex=='Female'; fit(s,{'Body':.45 if f else .28,'Feet':.16,'Legs':.6 if f else .9,**fits}); s.head(gape=gape,hollow=hollow,ratio=.36,keep=lambda c:abs(c.x)>(.150 if f else .165) and c.z>1.15,**k); locks and s.hair(*locks); s.bighead(big); metal(s); return s
def rags(a,M,P,k,k2,y0=.86,m='Body'): a[M[m]&(P[...,1]<y0+.14*(k-.5)+.06*(k2-.5))]=0
def done(s,name,paint,extra={},skin={},glow=()): finish(s,name,paint,{'SKIN':460,'CLOTH':460,**SCRAP,**extra},skin,glow)
def walker(): # 游荡者：红鸡冠头、铁下巴、轮胎护肩、小臂绑着刀
    s=ghoul(); mohawk(s); jaw(s); nails(s,3); tires(s); brace(s); chain(s); s.box('plate',(-s.side*.055,-.150,1.31),(.070,.016,.080),'IRON','spine_03',(6,0,s.side*8),.10); pads(s)
    def paint(c,a,P,n,M,J,k,k2): c=modern(c,P,M,'6a3a2c',k); c=worn(c,P,M,k,k2)*1.1; c=bleed(c,P,M,M['CLOTH'],102,.55); c=bleed(c,P,M,M['SKIN']&(P[...,1]<1.3),104,.42); rags(a,M,P,k,k2); return c,a
    done(s,'walker',paint,{},dict(skin='7f907a',shade='363e36',seed=101,eyes='ff7a22'))
def ribs(c,P,on,y0=.99,y1=1.24): # 皮包骨：一条条肋骨
    x=abs(P[...,0]); w=np.sin((P[...,1]-x*.55)*T/.040); f=on*sm(y0,y0+.03,P[...,1])*sm(y1,y1-.03,P[...,1])*sm(.012,.03,x)*sm(.175,.13,x); return mix(mix(c,'2a2019',.62*sm(.1,-.7,w)*f),'cbbd9c',.35*sm(.3,.95,w)*f)

def claws(s,e='lr',m='BONE',long=.085,r=.011): # 指尖长出的骨爪
    for x in e:
        for f in('index','middle','ring','pinky'):
            B=s.rig.data.bones[f'{f}_03_{x}']; h,t=B.head_local,B.tail_local; d=(t-h).normalized(); spike(s,f'claw{x}{f}',h+d*.010,h+d*(.025+long),r,m,f'{f}_03_{x}',5)
def bone(s): s.tex['BONE']=np.dstack([rgb('cbbd98')*np.ones((8,8,1)),np.ones((8,8))])
def walker_b(): # 小镇女孩：格子连衣裙、散乱长发，肋下被咬掉一块，光着一只脚
    s=ghoul('Female',('8fa6bd','c3b8a4','5a3a2c'),gape=16,hollow=1.0,locks=('Long','2a1a12','7a5636',.40)); bone(s); s.tex['BONE'][...,:3]=rgb('a8876c'); z=s.eye
    skirt(s,'skirt',1.03,.56,(.150,.128),(.275,.265),'SKIRT',22,5,ruff=.014); s.tex['SKIRT']=np.ones((256,256,4))
    s.tube('bow',[(-.085,.02,z+.115),(-.040,.0,z+.145),(0,-.005,z+.125),(.040,.0,z+.145),(.085,.02,z+.115)],[.008,.026,.010,.026,.008],'RIBBON','Head',5); s.solid('RIBBON','b8323a')
    for i in range(4): y=1.115+.034*i; s.tube(f'rib{i}',[(s.side*.030,-.112,y-.012),(s.side*.085,-.108,y),(s.side*.125,-.070,y+.010),(s.side*.138,-.020,y+.016)],.0075,'BONE','spine_02',4)
    def paint(c,a,P,n,M,J,k,k2):
        cl=M['CLOTH']; sk=M['SKIRT']; b=M['Body']; y=P[...,1]; top=b|sk; g=np.where(sk,.44*(.8+.4*k)*(.82+.25*np.sin(np.arctan2(P[...,0],-P[...,2])*9)),lum(c)*1.1); c=np.where(top[...,None],plaid(np.repeat(g[...,None],3,-1),P,top,'5a7da0','d5dade',.036),c); belt=top&(abs(y-.893)<.013); c=np.where(belt[...,None],rgb('a8323a')*(.7+.5*k)[...,None],c); col=b&(y>1.255); c=np.where(col[...,None],rgb('d8d2c2')*(.7+.4*k)[...,None],c)
        leg=M['Legs']; c=np.where((leg&cl)[...,None],rgb('8b9a86')*np.clip(lum(c)/.42,.55,1.15)[...,None],c); c=worn(c,P,M,k,k2)*1.05; c=mix(c,'5a4634',.55*sm(.62,.50,y+.12*(k-.5))*sk); X=s.side*-P[...,0]; d=np.hypot(X-.085,(y-1.012)*.9)+.035*(k2-.5); on=b&(P[...,2]<.03); c=mix(c,'5a1013',.95*sm(.085,.062,d)*on); c=mix(c,'1c0608',sm(.062,.050,d)*on); c=mix(c,'5a1013',.9*sm(.0,.05,.93-y)*sm(.09,.03,abs(X-.075+.03*(k-.5)))*sm(.66,.74,y)*sk*(P[...,2]<0)); c=bleed(c,P,M,top,112,.42); c=bleed(c,P,M,M['SKIN']&(y<1.25),113,.42); a[M['Legs']&(y>.60)&(y<.95)]=0; a[sk&(y<.525+.13*(k-.5)+.05*(k2-.5))]=0; return c,a
    done(s,'walker_b',paint,{'SKIRT':230,'HAIR':260,'SKIN':430,'CLOTH':440},dict(skin='8d9b86',shade='3c443c',seed=111,eyes='ffd23a'))
def worker(): # 建筑工：歪戴的黄安全帽和矿灯、反光背心、一身水泥灰，胸口插着钢筋，手里拖着大扳手
    s=ghoul(colors=('d9762c','38567c','6b4a2e')); z=s.eye+.058; r=(.120,.142); dome(s,'hat',(0,.030,z-.006),(.124,.154),.128,'HAT'); s.add('brim',s.grid(lambda u,v:((r[0]*.97+.030*v)*math.sin(u*T),.018-(r[1]*.97+(.030+.045*max(0,math.cos(u*T)))*v)*math.cos(u*T),z+.004-.012*v),18,1),'HAT','Head')
    for i,x in enumerate((-.045,0,.045)): h=.120*math.sqrt(1-(x/r[0])**2); s.tube(f'rib{i}',[(x,.018-r[1]*math.cos(t)*(h/.12),z+.004+h*math.sin(t)) for t in np.linspace(.25,math.pi-.25,7)],.0085,'HAT','Head',4)
    s.tube('lamp',[(0,-.110,z+.052),(0,-.165,z+.052)],[.030,.036],'RUBBER','Head',8); s.tube('light',[(0,-.160,z+.052),(0,-.170,z+.052)],.028,'LAMP','Head',8); s.solid('LAMP','ffdc7a'); s.tex['HAT']=np.ones((128,128,4))
    for e in 'lr': q=along(s,'lowerarm_'+e,'hand_'+e); s.tube('glove'+e,[q(.62),q(.64),q(.98),q(1.02)],[.040,.052,.046,.034],'GLOVE','lowerarm_'+e,8)
    s.tex['GLOVE']=np.ones((64,64,4)); h=s.J('hand_r'); d=(h-s.J('lowerarm_r')).normalized(); m=h+d*.085; f=Vector((0,-1,0)); p=lambda t,o=0:tuple(m+f*t+Vector((0,0,-.030))+d*o)
    s.tube('wr',[p(-.12),p(.40)],[.017,.021],'WRENCH','hand_r',7); s.tube('w0',[p(.38),p(.43),p(.47)],[.026,.042,.030],'WRENCH','hand_r',7); s.solid('WRENCH','a8352a'); s.solid('JAWM','8e9498')
    for i,o in enumerate((-.045,.030)): s.tube(f'wj{i}',[p(.43,o*.6),p(.47,o*1.2),p(.56,o*1.15)],[.020,.022,.016],'JAWM','hand_r',4)
    for i,(x,y1,q) in enumerate(((-.05,1.34,1.40),(-.085,1.27,1.35))): s.tube(f'rebar{i}',[(x*s.side,-.33+.07*i,y1-.05),(x*s.side*1.3,.27-.05*i,q)],.010,'REBAR','spine_03',5)
    s.solid('REBAR','7a4226'); s.box('bag',(-.165*s.side,-.02,.965),(.034,.060,.055),'POUCH','pelvis',(0,0,8)); s.solid('POUCH','6b472c')
    def paint(c,a,P,n,M,J,k,k2):
        y=P[...,1]; x=abs(P[...,0]); b=M['Body']; c=modern(c,P,M,'d9762c',k); l=np.clip(lum(c)/.45,.5,1.3)[...,None]; v=b&(y>.80); c=np.where(v[...,None],rgb('e0701f')*l,c); E=lambda w:v&((abs(y-.990)<w)|(abs(x-.085)<w*.85)&(y>.990)); c=np.where(E(.030)[...,None],rgb('d8d04a')*l,c); c=np.where(E(.020)[...,None],rgb('d5d6cc')*l,c)
        c=worn(c,P,M,k,k2); h=M['HAT']; c=np.where(h[...,None],rgb('eab01e')*(.75+.40*k)[...,None],c); c=mix(c,'f0e6cc',.7*sm(.70,.74,k2)*h); g=M['GLOVE']; c=np.where(g[...,None],rgb('b8925a')*(.65+.6*k)[...,None],c); hd=M['SKIN']&(y<J['hand_L'][1]+.01)&(x>.2); c=np.where(hd[...,None],rgb('b8925a')*(.6+.6*k)[...,None],c)
        dust=(M['CLOTH']|M['SKIN']|h|g)&~(E(.030)&(k2<.6)); c=mix(c,'b4b0a6',.75*sm(.54,.68,noise3(P,8,125))*sm(.30,.55,k2)*dust); c=mix(c,'a8a49a',.55*sm(.50,.20,y)*M['CLOTH']); d=np.hypot(P[...,0]+(.05*s.side),(y-1.125)*.8)+.02*(k2-.5); c=mix(c,'5a1013',.85*sm(.060,.030,d)*b); c=bleed(c,P,M,M['SKIN']&(y<1.3),123,.30); rags(a,M,P,k,k2,.82); return c,a
    done(s,'worker',paint,{'HAT':170,'LAMP':8,'GLOVE':64,'WRENCH':8,'JAWM':8,'REBAR':8,'POUCH':8},dict(skin='8b948c',shade='41464a',seed=121),('LAMP',))
def runner(): # 跑者：兜帽下皮包骨，光着上身，两手长骨爪，光脚
    s=Man('Male',('Legs',)); s.curl=-.05; cloth(s,('8a8070','4c4e58','33281e')); fit(s,{'Legs':.9}); s.head(gape=26,hollow=2.2,ratio=.36,keep=lambda c:c.z>.93 or c.z<.54); load_part(s,'Ranger','Hood','HOOD',.42); dye(s,'HOOD','1c1230','6a4696'); s.bighead(1.13); metal(s); bone(s); rag=(lambda a:a)
    thick(s,{'spine_01':.64,'spine_02':.76,'spine_03':.88,'neck_01':.85,'upperarm':.64,'lowerarm':.66,'hand':1.0,'thigh':.74,'calf':.74,'pelvis':.84,'foot':.95,'ball':.95}); claws(s,long=.13,r=.013)
    for i,z in enumerate(np.linspace(1.06,1.40,7)): spike(s,f'sp{i}',(0,.080+.030*math.sin((z-1.0)*5),z),(0,.150+.045*math.sin((z-1.0)*5),z+.030),.016,'BONE','spine_02' if z<1.25 else 'spine_03',5)
    skirt(s,'tatter',1.05,.78,(.125,.105),(.165,.155),'RAG',16,3); s.tex['RAG']=np.ones((128,128,4))
    for e in 'lr': q=along(s,'lowerarm_'+e,'hand_'+e); s.tube('wrap'+e,[q(.35),q(.38),q(.78),q(.82)],[.028,.036,.031,.026],'RAG','lowerarm_'+e,7)
    def paint(c,a,P,n,M,J,k,k2):
        sk=M['SKIN']; y=P[...,1]; front=P[...,2]<0; c=ribs(c,P,sk&front); c=mix(c,'2c2430',.6*sm(.080,.02,np.hypot(abs(P[...,0])*.8,y-.955))*sk*front); c=mix(c,'241c28',.5*sm(.52,.66,noise3(P,11,91))*sk*(y<1.33)); r=M['RAG']; c=np.where(r[...,None],rgb('55387c')*(.55+.7*k)[...,None],c); c=worn(c,P,M,k,k2); c=bleed(c,P,M,M['HOOD']|r|M['CLOTH'],132,.42); c=mix(c,'5a1013',.85*sm(J['hand_L'][1]+.05,J['hand_L'][1]-.08,y+.08*(k-.5))*sk*(abs(P[...,0])>.18)*(y>.5)); c=mix(c,'3a2c22',.6*sm(.16,.03,y)*sk); a[r&(y<.76+.16*(k-.5)+.08*(k2-.5))&(y<.86)]=0; a[M['Legs']&(y<.36+.10*(k-.5)+.05*(k2-.5))]=0; return c,a
    done(s,'runner',paint,{'HOOD':260,'RAG':100,'SKIN':520,'CLOTH':178,'BONE':16},dict(skin='8597a6',shade='2c3440',seed=131,eyes='ffd23a'))
def spitter(): # 吐酸者：脖子和肚子胀成发光毒囊，浑身脓包，皮肤往下淌
    s=Man('Male',('Legs','Feet')); s.curl=-.05; cloth(s,('5c4a34','3f3a2c','33271e')); fit(s,{'Feet':.18,'Legs':.9}); s.head(gape=30,hollow=1.0,ratio=.38,keep=lambda c:c.z>.93); s.bighead(1.15); metal(s); z=s.mouth-.105
    thick(s,{'neck_01':1.35,'spine_01':1.10,'spine_02':1.05,'upperarm':.78,'lowerarm':.86},lambda x,y,q:(x*.18*math.exp(-((q-1.10)/.12)**2)*(abs(x)<.3),-.090*math.exp(-((q-1.10)/.11)**2-(x/.15)**2)*(y<.02),0)); ball(s,'sac',(0,-.070,z-.012),(.108,.098,.082),'ACID','neck_01',16,9); ball(s,'sacl',(-.090,-.020,z+.012),(.052,.055,.050),'ACID','neck_01',9,6); ball(s,'belly',(0,-.120,1.105),(.112,.105,.100),'ACID','spine_01',14,8)
    r=np.random.RandomState(4)
    for i,(x,y,q,R,b) in enumerate(((.045,-.045,s.eye+.080,.026,'Head'),(-.070,.02,s.eye+.075,.034,'Head'),(.02,.085,s.eye+.095,.030,'Head'),(.085,.03,s.eye+.03,.022,'Head'),(-.150,.02,1.485,.050,'spine_03'),(.160,.03,1.475,.044,'spine_03'),(-.205,.0,1.455,.032,'clavicle_r' if s.side>0 else 'clavicle_l'),(.07,.130,1.42,.060,'spine_03'),(-.075,.135,1.35,.055,'spine_03'),(.03,.130,1.26,.046,'spine_02'),(-.10,-.120,1.30,.026,'spine_03'),(.115,-.100,1.26,.030,'spine_02'))): ball(s,f'boil{i}',(x,y,q),(R,R,R),'BOIL',b,8,5)
    V,U=np.mgrid[0:128,0:128]/127.; Q=np.dstack([np.cos(U*T)*.5,np.sin(U*T)*.5,V]); n1=noise3(Q,2.2,146); n2=noise3(Q,5,147,2); g=rgb('6cba1c')*(1-n1[...,None])+rgb('ecff84')*n1[...,None]; g=mix(g,'3f6a18',.8*sm(.035,.008,abs(n2-.5))); s.tex['ACID']=np.dstack([g,np.ones((128,128))]); s.tex['BOIL']=np.ones((64,64,4)); s.tube('drip',[(0,-.115,s.mouth-.035),(.004,-.135,s.mouth-.075),(.0,-.150,s.mouth-.125)],[.010,.007,.002],'ACID','Head',5)
    def paint(c,a,P,n,M,J,k,k2):
        a[M['ACID']]=.75; b=M['BOIL']; c=np.where(b[...,None],rgb('9fae48')*(.7+.6*k2)[...,None],c); hot=b&(n[...,1]>.35); c=np.where(hot[...,None],rgb('dcf060'),c); a[hot]=.75; c=worn(c,P,M,k,k2); sk=M['SKIN']; y=P[...,1]; ve=sm(.022,.006,abs(noise3(P,12,144,2)-.5)); c=mix(c,'35501a',.7*ve*sk*(y<1.34)); near=sm(.17,.09,np.hypot(P[...,0],(y-.955)))*sk*(P[...,2]<0); c=mix(c,'c4e84a',.6*near); run=sk&(P[...,2]<0)&(abs(P[...,0]+.02*np.sin(y*30))<.040)&(y>1.0)&(y<1.33); c=mix(c,'b4e03c',.75*run); c=bleed(c,P,M,M['CLOTH'],142,.6,'5a7a1c'); c=bleed(c,P,M,sk&(y<1.3),145,.35,'4a2a1c'); a[M['Legs']&(k2+.8*(k-.5)>.70)&(y<.55)]=0; return c,a
    done(s,'spitter',paint,{'ACID':140,'BOIL':60,'SKIN':560,'CLOTH':400},dict(skin='8aa44a',shade='384a20',seed=141,eyes='f4e85a'))
def screamer(): # 尖啸者：鬼新娘，长发盖脸、破婚纱、下巴撕到胸口，指尖又细又长
    s=ghoul('Female',('c4beb2','8a8680','4a3c38'),gape=36,hollow=1.8,big=1.13,locks=('Long','06060a','2a2a38',.50,(0,-.006,-.004),1.08)); bone(s); thick(s,{'spine_01':.88,'spine_02':.92,'upperarm':.74,'lowerarm':.76,'thigh':.8,'calf':.78,'hand':.95}); claws(s,long=.11,r=.009); s.tex['BONE'][...,:3]=rgb('2a2028')
    skirt(s,'skirt',1.05,.10,(.150,.136),(.300,.300),'SKIRT',26,8,flare=1.25,ruff=.020); s.tex['SKIRT']=np.ones((256,256,4)); z=s.eye+.04
    vl=lambda u,v:(lambda t,R:(R*math.sin(t)*(1+.05*math.sin(t*9)*v),.030-R*1.12*math.cos(t)+.05*v,z+.090-.62*v))(math.pi*(.40+1.2*u),.070+.085*v**.35+.045*v); s.add('veil',s.grid(vl,14,6),'VEIL','Head'); o=s.obs[-1]; g=o.vertex_groups.new(name='spine_03'); H=o.vertex_groups['Head']
    for v in o.data.vertices: t=float(sm(z-.12,z-.34,v.co.z)); H.add([v.index],1-t,'REPLACE'); g.add([v.index],t,'REPLACE')
    s.tex['VEIL']=np.ones((192,192,4))
    for i,t in enumerate(np.linspace(-1.35,1.35,9)): c=(.118*math.sin(t),.020-.134*math.cos(t),z+.050); ball(s,f'fl{i}',c,(.022,.022,.018),'ROSE' if i%2 else 'ROSE2','Head',6,4)
    s.solid('ROSE','6a1a22'); s.solid('ROSE2','8a8272')
    def paint(c,a,P,n,M,J,k,k2):
        sk=M['SKIRT']; y=P[...,1]; ve=M['VEIL']; f=.5+.5*np.sin(np.arctan2(P[...,0],-P[...,2])*11); c=np.where(sk[...,None],rgb('cfc9bc')*(.55+.45*f)[...,None],c); l=lum(c)[...,None]; b=M['Body']; c=np.where(b[...,None],rgb('cbc5b8')*np.clip(l/.50,.45,1.15),c); lace=b&(noise3(P,70,154,1)>.60); c=mix(c,'8f887c',.5*lace); c=np.where((M['Legs']&M['CLOTH'])[...,None],rgb('9da29e')*np.clip(l/.42,.5,1.1),c); c=np.where(ve[...,None],rgb('c0bbb0')*(.65+.4*k)[...,None],c); c=worn(c,P,M,k,k2)*1.08; c=mix(c,'3c3028',.85*sm(.52,.08,y+.20*(k-.5))*sk); c=mix(c,'5a1012',.93*sm(.125,.05,np.hypot(P[...,0],(y-1.18)*.55)+.10*(k2-.5))*b*(P[...,2]<0)); c=mix(c,'5a1012',.85*sm(.10,.02,abs(P[...,0]+.02)+.10*(k-.5))*sm(.45,.80,y)*sk*(P[...,2]<0)); c=bleed(c,P,M,sk,152,.36); c=mix(c,'2a1c24',.8*sm(J['hand_L'][1]+.09,J['hand_L'][1]-.05,y)*M['SKIN']*(abs(P[...,0])>.16)); a[M['Legs']&(y>.30)&(y<.95)]=0; a[sk&(y<.16+.20*(k-.5)+.07*(k2-.5))]=0; a[ve&((y<J['head'][1]-.30+.24*(k-.5)+.08*(k2-.5))|(k2+.5*(k-.5)>.70))]=0; return c,a
    done(s,'screamer',paint,{'SKIRT':260,'HAIR':250,'VEIL':150,'SKIN':400,'CLOTH':400,'BONE':8,'ROSE':8,'ROSE2':8},dict(skin='b2b7b6',shade='4c4e58',seed=151,eyes='ff3a24'))
def bomber(): # 爆尸：整个人烧成焦炭，裂缝里透出岩浆，胸前绑满煤气罐
    s=ghoul(colors=('4a2a22','2c2a2c','1c1614'),gape=24,hollow=1.6); thick(s,{'spine_01':1.08,'spine_02':1.10,'spine_03':1.05,'lowerarm':1.05})
    for i,x in enumerate((-.082,0,.082)): y=-.165+.030*(x!=0); s.tube(f'gas{i}',[(x,y,1.090),(x,y,1.115),(x,y,1.275),(x,y,1.300),(x,y,1.318)],[.024,.040,.040,.026,.011],'GAS','spine_02',9)
    for i,x in enumerate((-.075,.075)): s.tube(f'back{i}',[(x,.190,1.02),(x,.190,1.05),(x,.190,1.42),(x,.190,1.455),(x,.190,1.49)],[.045,.074,.074,.048,.018],'GAS','spine_03',10)
    for i,z in enumerate((1.145,1.245)): s.add(f'strap{i}',s.grid(lambda u,v:(.178*math.sin(u*T),-.005-.205*math.cos(u*T)*(1 if math.cos(u*T)>0 else .82),z-.012+.024*v),16,1),'RUBBER','spine_02')
    s.tube('wire',[(-.082,-.135,1.318),(-.05,-.20,1.36),(0,-.165,1.318),(.05,-.20,1.36),(.082,-.135,1.318),(.13,-.07,1.41)],.0065,'WIRE','spine_02',4); s.box('timer',(.0,-.222,1.195),(.040,.016,.028),'RUBBER','spine_02'); s.box('led',(.0,-.236,1.197),(.028,.005,.014),'LED','spine_02'); s.solid('LED','ff3a1a'); s.solid('WIRE','d8b02a'); s.tex['GAS']=np.ones((128,128,4)); s.tube('fuse',[(.075,.190,1.49),(.10,.20,1.57),(.07,.17,1.64)],.007,'WIRE','spine_03',4); ball(s,'spark',(.07,.17,1.65),(.024,.024,.024),'LED','spine_03',6,4)
    r=np.random.RandomState(8); z=s.eye+.06
    for i in range(7): t=i/7*T; h=r.uniform(.07,.15); spike(s,f'flame{i}',(.050*math.sin(t),.030-.060*math.cos(t),z+.025),(.060*math.sin(t)+r.uniform(-.05,.05),.085-.060*math.cos(t),z+.035+h*(1 if i%2 else .6)),.030,'FLAME','Head',5)
    v=np.linspace(1,0,64)[:,None]*np.ones((1,8)); s.tex['FLAME']=np.dstack([rgb('ffb43a')+(rgb('d8300a')-rgb('ffb43a'))*v[...,None],np.ones(v.shape)])
    def paint(c,a,P,n,M,J,k,k2):
        cl=M['CLOTH']; sk=M['SKIN']; y=P[...,1]; q=noise3(P,11,51,2); q2=noise3(P,23,53,2); crack=np.maximum(sm(.024,.008,abs(q-.5)),.9*sm(.020,.006,abs(q2-.5))*sm(.45,.6,k)); fr=sk&~((P[...,2]<-.075)&(abs(y-s.eye*K)<.028)); c=mix(c,'120d0c',.80*sm(.30,.65,k)*fr); c=mix(c,'c23a10',.85*sm(.060,.020,abs(q-.5))*fr); hot=fr&(crack>.5); c=np.where(hot[...,None],rgb('ff9a2a'),c); c=modern(c,P,M,'4a2a22',k); c=worn(c,P,M,k,k2); c=mix(c,'100c0b',.8*sm(.45,.60,k)*cl); em=cl&(sm(.014,.004,abs(q-.5))*sm(.5,.6,k2)>.5); c=np.where(em[...,None],rgb('ff7a1e'),c); g=M['GAS']; c=np.where(g[...,None],rgb('b23a22')*(.65+.5*k)[...,None],c); c=mix(c,'2a201c',.8*sm(.56,.66,k)*sm(.4,.6,k2)*g); f=g&(P[...,2]<0)&(abs(y-1.03)<.022); c=np.where(f[...,None],rgb('ffa52a'),c); a[hot|f|em]=.75; rags(a,M,P,k,k2,.88); return c,a
    done(s,'bomber',paint,{'GAS':150,'LED':8,'WIRE':8,'FLAME':16,'SKIN':500},dict(skin='3e2f2a',shade='140f0e',seed=51,eyes='ffc23a'),('LED','FLAME'))
def riot(): # 防暴尸：警用头盔面罩碎了半边、防弹背心、护膝，左臂举着防暴盾，右手警棍
    s=ghoul(outfit='Ranger',keep=('Arms','Body','Legs','Feet'),dyed=('0e131c','44536a',.9),fits={'Bracer':.08,'Feet':.10,'Legs':.9,'Belt':.25,'Body':.35,'Arms':.16},big=1.12); thick(s,{'spine_02':1.05,'spine_03':1.05}); z=s.eye
    for o in [o for o in s.obs if o.data.materials and o.data.materials[0].name=='SKIN']: b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b,geom=[f for f in b.faces if abs(f.calc_center_median().x)>.16],context='FACES'); b.to_mesh(o.data); b.free()
    dome(s,'helm',(0,.016,z+.028),(.130,.150),.140,'HELM',nv=6); s.add('neckg',s.grid(lambda u,v:(.131*math.sin(u*T*.62+T*.19),.016-.151*math.cos(u*T*.62+T*.19),z+.036-.125*v),12,2),'HELM','Head'); s.add('visor',s.grid(lambda u,v:((.139+.012*math.sin(v*math.pi))*math.sin((u-.5)*2.7),.010-(.160+.016*math.sin(v*math.pi))*math.cos((u-.5)*2.7),z+.050-.112*v),12,3),'VISOR','Head'); s.tube('rim',[(.137*math.sin(t),.012-.158*math.cos(t),z+.052) for t in np.linspace(-1.5,1.5,9)],.010,'RUBBER','Head',5)
    s.box('plate',(0,-.182,1.330),(.132,.026,.115),'VEST','spine_03',(8,0,0),.10); s.box('plate2',(0,-.165,1.165),(.112,.024,.052),'KEV','spine_02',(0,0,0),.10); bp=s.box('bplate',(0,.165,1.32),(.130,.028,.140),'VEST','spine_03',(-6,0,0),.10)
    for q in bp.data.uv_layers[0].data: q.uv=(1-q.uv[0],q.uv[1])
    for i,x in enumerate((-.070,0,.070)): s.box(f'mag{i}',(x,-.198,1.150),(.026,.016,.036),'KEV','spine_02',bevel=.12)
    for e in 'lr': u=s.J('upperarm_'+e); w=1 if u.x>0 else -1; s.box('sho'+e,(u.x+w*.045,u.y,u.z+.050),(.066,.072,.030),'KEV','upperarm_'+e,(0,w*14,0),.2); c=s.J('calf_'+e); s.box('knee'+e,(c.x,c.y-.080,c.z),(.050,.022,.066),'KEV','calf_'+e,bevel=.14); s.box('shin'+e,(c.x,c.y-.068,c.z-.17),(.042,.018,.090),'KEV','calf_'+e,bevel=.12)
    v,u=np.mgrid[0:128,0:128]/127.; from PIL import ImageDraw,ImageFont; im=Image.new('L',(128,128)); d=ImageDraw.Draw(im); d.rectangle((14,30,114,62),fill=60); d.text((64,46),'POLICE',fill=255,anchor='mm',font=ImageFont.load_default(26)); t=np.asarray(im)/255.; ns=noise3(np.dstack([u,v,u*0]),9,66); base=rgb('222a38')*(.75+.5*ns)[...,None]; base=np.where((t>.5)[...,None],rgb('d8dad4')*(.6+.6*ns)[...,None],base); s.tex['VEST']=np.dstack([base,np.ones((128,128))]); s.tex['KEV']=np.dstack([rgb('1c222c')*(.7+.7*ns)[...,None],np.ones((128,128))])
    q=along(s,'lowerarm_l','hand_l'); e=Vector(q(.62)); dr=(s.J('hand_l')-s.J('lowerarm_l')).normalized(); up=Vector((0,-1,0)); nr=dr.cross(up).normalized(); nr=nr if nr.z>0 else -nr
    sh=lambda u,v:tuple(e+nr*(.080-.050*(2*u-1)**2)+up*((u-.5)*.40)+dr*((v-.45)*.80)); o=s.add('shield',s.grid(sh,8,6),'SHIELD','lowerarm_l')
    for q in o.data.uv_layers[0].data: q.uv=(1-q.uv[0],1-q.uv[1])
    s.add('shieldb',s.grid(lambda u,v:tuple(Vector(sh(1-u,v))-nr*.008),8,2),'KEV','lowerarm_l')
    im=Image.new('L',(256,256)); ImageDraw.Draw(im).text((128,120),'POLICE',fill=255,anchor='mm',font=ImageFont.load_default(58)); 
    V,U=np.mgrid[0:256,0:256]/255.; Q=np.dstack([U,V,U*0]); ns=noise3(Q,5,67); n2=noise3(Q,19,68); g=rgb('5f8190')*(.55+.5*V+.35*sm(.06,.0,abs(U*.6+V-.75)))[...,None]; t=np.asarray(im)/255.; g=np.where((t>.5)[...,None],rgb('eef0ea'),g); e2=np.minimum(np.minimum(U,1-U),np.minimum(V,1-V)); g=np.where((e2<.045)[...,None],rgb('1c222c'),g); sc=sm(.012,.003,abs(noise3(Q*np.array([1,2.5,1]),9,69,2)-.5)); g=mix(g,'d4e0e4',.6*sc*(e2>.05)); g=mix(g,'5a0f12',.85*sm(.60,.66,ns)*sm(.35,.55,n2)); s.tex['SHIELD']=np.dstack([g,np.ones((256,256))])
    h=s.J('hand_r'); d2=(h-s.J('lowerarm_r')).normalized(); m=h+d2*.085+Vector((0,0,-.03)); s.tube('baton',[tuple(m+Vector((0,.10,0))),tuple(m-Vector((0,.46,0)))],[.016,.018],'RUBBER','hand_r',7)
    for m in('HELM','VISOR'): s.tex[m]=np.ones((128,128,4))
    def paint(c,a,P,n,M,J,k,k2):
        h=M['HELM']; v=M['VISOR']; y=P[...,1]; c=np.where(h[...,None],rgb('27324a')*(.75+.5*k)[...,None],c); c=mix(c,'8a94a2',.6*sm(.030,.010,abs(noise3(P*np.array([1,3,1]),24,61)-.5))*sm(.5,.6,k)*h); band=h&(abs(y-(z+.075)*K)<.014); c=np.where(band[...,None],rgb('d8dcd8')*(.7+.4*k2)[...,None],c); c=np.where(v[...,None],rgb('33586a')*(.40+.70*sm((z-.06)*K,(z+.05)*K,y)+.25*sm(.02,.0,abs(P[...,0]*.7+y-(z+.02)*K-.03)))[...,None],c)
        d=np.hypot(P[...,0]*s.side+.045,y-(z-.012)*K)+.035*(noise3(P,60,65,1)-.5); a[v&(d<.045)]=0; c=mix(c,'e4f0f4',.8*v*sm(.012,.004,abs(d-.052)))
        for sx in(-1,1): d=np.hypot(P[...,0]-sx*.036,y-(z+.004)*K); c=mix(c,'f8e08a',sm(.015,.009,d)*v); a[v&(d<.012)&(a>.5)]=.75
        c=worn(c,P,M,k,k2); return bleed(c,P,M,M['CLOTH']|h|v,63,.50),a
    done(s,'riot',paint,{'HELM':160,'VISOR':130,'SKIN':220,'EYES':32,'CLOTH':540,'VEST':110,'KEV':80,'SHIELD':200,'HAND':130},dict(skin='8a9c8c',seed=61))
def fat(): # 胖子：屠夫。厨师帽、沾满血的白围裙，肚皮缝着线，一手剁骨刀
    s=ghoul(colors=('b9b5a6','36506e','3a2c20'),gape=20,hollow=-.6,big=1.17); z=s.eye+.062
    thick(s,{'pelvis':1.30,'spine_01':1.52,'spine_02':1.50,'spine_03':1.28,'neck_01':1.45,'clavicle':1.18,'upperarm':1.50,'lowerarm':1.45,'hand':1.18,'thigh':1.36,'calf':1.22},lambda x,y,q:(x*.18*math.exp(-((q-1.13)/.17)**2)*(abs(x)<.4),-.125*math.exp(-((q-1.12)/.15)**2-(x/.20)**2)*(y<.02),0))
    s.tube('hat',[(0,.022,z-.005),(0,.022,z+.055),(.004,.022,z+.075),(.010,.024,z+.125),(.014,.026,z+.160),(.014,.026,z+.172)],[.128,.130,.158,.172,.130,.050],'CHEF','Head',12); s.tex['CHEF']=np.ones((128,128,4))
    ap=lambda u,v:(lambda t,q:((.215+.055*math.exp(-((q-1.10)/.15)**2)+.03*max(0,.9-q))*math.sin(t),-.02-(.205+.150*math.exp(-((q-1.10)/.16)**2)+.05*max(0,.95-q))*math.cos(t)-.012*v*math.sin(t*6),q))((u-.5)*(1.5+1.3*sm(0,.35,v)),1.40-.86*v); s.add('apron',s.grid(ap,14,9),'APRON','spine_02'); o=s.obs[-1]; o.vertex_groups.clear(); G5={b:o.vertex_groups.new(name=b) for b in('spine_03','spine_02','spine_01','pelvis','thigh_l','thigh_r')}
    for v in o.data.vertices:
        q=v.co.z; w={'spine_03':float(sm(1.24,1.36,q)),'pelvis':float(sm(1.10,.98,q))}; lg=.65*float(sm(.92,.55,q)); side=float(sm(-.09,.09,v.co.x*s.side)); w['thigh_l']=w['pelvis']*lg*side; w['thigh_r']=w['pelvis']*lg*(1-side); w['pelvis']*=1-lg; w['spine_02']=max(0,1-sum(w.values()))*.5; w['spine_01']=w['spine_02']
        for b,t in w.items(): G5[b].add([v.index],t,'REPLACE')
    s.tex['APRON']=np.ones((256,256,4)); s.solid('TIE','c4bcab')
    for w in(-1,1): s.tube(f'tie{w}',[(w*.150,-.165,1.385),(w*.150,-.110,1.470),(w*.115,.030,1.555),(.0,.120,1.560)],.011,'TIE','spine_03',4)
    h=s.J('hand_r'); d=(h-s.J('lowerarm_r')).normalized(); m=h+d*.095+Vector((0,0,-.035)); f=Vector((0,-1,0)); p=lambda t,o=0,w=0:tuple(m+f*t+d*o+Vector((0,0,w))); s.tube('grip',[p(-.08),p(.12)],.020,'WOOD','hand_r',7); s.solid('WOOD','5a3a24')
    vs=[p(.11,-.030,o) for o in(-.006,.006)]+[p(.42,-.030,o) for o in(-.006,.006)]+[p(.42,.130,0),p(.13,.130,0)]; me=bpy.data.meshes.new('cl'); me.from_pydata(vs,[],[(0,2,4,5),(1,5,4,3),(0,1,3,2),(0,5,1),(2,3,4)]); u=me.uv_layers.new(name='UVMap')
    for l in me.loops: u.data[l.index].uv=((.05,.95),(.05,.95),(.95,.95),(.95,.95),(.95,.05),(.05,.05))[l.vertex_index]
    me.update(); s.add('cleaver',me,'BLADE','hand_r',False); V,U=np.mgrid[0:96,0:96]/95.; Q=np.dstack([U,V,U*0]); n1=noise3(Q,5,75); g=rgb('9aa2a6')*(.65+.6*n1)[...,None]; g=mix(g,'dfe4e6',.8*sm(.80,.90,V)); g=mix(g,'5a0e12',.9*sm(.50,.60,n1+.35*(V-.4))); hole=np.hypot(U-.86,V-.18)<.05; g=np.where(hole[...,None],rgb('1a1a1c'),g); s.tex['BLADE']=np.dstack([g,np.ones((96,96))])
    for i,x in enumerate((-.10,.0,.10)): t=x/.24; s.tube(f'hook{i}',[(x,-.02-.262*math.cos(t),1.015),(x,-.02-.300*math.cos(t),.985)],.006,'STEEL','pelvis',4) if False else None
    def paint(c,a,P,n,M,J,k,k2):
        b=M['Body']; y=P[...,1]; l=lum(c)[...,None]; X=P[...,0]; c=np.where(b[...,None],rgb('8a7f74')*np.clip(l/.45,.45,1.2),c); st=b&(np.sin(X*T/.030)>.2); c=mix(c,'4a5a72',.75*st); c=worn(c,P,M,k,k2); ap=M['APRON']; c=np.where(ap[...,None],rgb('d8d2c4')*(.72+.4*k)[...,None],c); e=np.hypot(X*.9,(y-.92)*.8)+.045+.12*(k-.5)+.05*(k2-.5); c=mix(c,'6a1014',.93*sm(.170,.125,e)*ap); c=mix(c,'3a080a',.8*sm(.080,.04,e)*ap); dr=ap&(np.sin(X*95+3*k)>.55)&(y<.94)&(y>.60+.22*k); c=mix(c,'6a1014',.9*dr); c=bleed(c,P,M,ap,76,.50); c=mix(c,'8a7a58',.45*sm(.55,.68,k2)*ap); pk=ap&(abs(abs(X)-.085)<.003)&(y>.70)&(y<.79)|ap&(abs(y-.79)<.003)&(abs(X)<.085); c=np.where(pk[...,None],rgb('7a7264'),c)
        h=M['CHEF']; c=np.where(h[...,None],rgb('dcd8cc')*(.70+.35*k+.12*np.sin(np.arctan2(X,-P[...,2])*12))[...,None],c); c=np.where((h&(y<(z+.050)*K))[...,None],rgb('b8b2a4')*(.8+.3*k)[...,None],c); c=bleed(c,P,M,h,77,.45); sk=M['SKIN']&(y<1.3); c=bleed(c,P,M,sk,74,.55); c=mix(c,'6a1014',.8*sm(J['hand_L'][1]+.12,J['hand_L'][1]-.02,y+.10*(k-.5))*sk); a[ap&(y<.505+.10*(k-.5)+.04*(k2-.5))]=0; return c,a
    done(s,'fat',paint,{'APRON':280,'CHEF':130,'BLADE':80,'WOOD':8,'CLOTH':440,'SKIN':440},dict(skin='a08e84',shade='4c3a38',seed=71,eyes='ffd23a'))
def brute(): # 巨尸：防化服被撑裂，一条巨臂和后背长满紫色晶体
    s=ghoul(gape=0,hollow=0,big=1.08,dyed=('4a360e','c89a24',.8),fits={'Body':.34}); load_part(s,'Ranger','Hood','HOOD',.42); dye(s,'HOOD','5a420f','c89a24',.8); z=s.eye; S=-s.side; E='r'
    thick(s,{'pelvis':1.24,'spine_01':1.30,'spine_02':1.46,'spine_03':1.50,'neck_01':1.35,'clavicle_r':1.9,'clavicle_l':1.45,'upperarm_r':2.15,'lowerarm_r':2.75,'hand_r':2.0,'index':1.0,'upperarm_l':1.45,'lowerarm_l':1.45,'hand_l':1.2,'thigh':1.38,'calf':1.30,'foot':1.14},lambda x,y,q:(0,-.03*math.exp(-((q-1.12)/.15)**2)*(y<.02),(.03+.05*(x*S>0))*math.exp(-((q-1.50)/.08)**2)*(.08<abs(x)<.28)))
    for f in('index','middle','ring','pinky'): B=s.rig.data.bones[f'{f}_02_r']; h,t=B.head_local,s.rig.data.bones[f'{f}_03_r'].tail_local; d=(t-h).normalized(); o=(h-s.J('hand_r')); o=o-d*o.dot(d); h=h+o*.9; s.tube('fin'+f,[h-d*.03,h+d*.02,h+d*.075,h+d*.170],[.026,.030,.026,.002],'TALON',f'{f}_02_r',6)
    s.box('mask',(0,-.118,z-.006),(.082,.040,.052),'MASK','Head',(0,0,0),.16); s.box('snout',(0,-.150,z-.078),(.044,.042,.036),'RUBBER','Head',(0,0,0),.16); s.box('glass',(0,-.156,z+.002),(.066,.006,.030),'GLASS','Head',(0,0,0),.10); s.solid('MASK','33383c'); s.tex['GLASS']=np.ones((96,96,4)); s.solid('CAN','7e8488')
    for i,sx in enumerate((-1,1)): s.tube(f'can{i}',[(sx*.045,-.150,z-.085),(sx*.052,-.160,z-.088),(sx*.105,-.190,z-.110)],[.034,.036,.036],'CAN','Head',9)
    sh=s.J('upperarm_r'); el=s.J('lowerarm_r'); wr=s.J('hand_r'); at=lambda a,b,t,y,q:a+(b-a)*t+Vector((0,y,q))
    def gem(n,p,q,r,b): p,q=Vector(p),Vector(q); s.tube(n,[p,p+(q-p)*.68,q],[r*.75,r,r*.03],'GEM',b,6)
    L=[((S*.10,.16,1.50),(S*.16,.40,1.86),.060,'spine_03'),((S*.02,.18,1.45),(S*.02,.46,1.72),.050,'spine_03'),((S*.17,.10,1.55),(S*.28,.24,1.92),.052,'clavicle_r'),((S*.10,.20,1.32),(S*.15,.46,1.46),.044,'spine_03'),((-S*.07,.18,1.42),(-S*.13,.38,1.62),.036,'spine_03'),((S*.02,.18,1.26),(-S*.02,.38,1.32),.032,'spine_02'),(sh+Vector((S*.03,0,.12)),sh+Vector((S*.07,-.03,.44)),.050,'upperarm_r'),(at(sh,el,.45,.05,.10),at(sh,el,.55,.12,.36),.044,'upperarm_r'),(at(sh,el,.75,-.03,.09),at(sh,el,.90,-.10,.27),.032,'upperarm_r'),(at(el,wr,.15,.06,.09),at(el,wr,.10,.17,.33),.046,'lowerarm_r'),(at(el,wr,.45,-.02,.11),at(el,wr,.50,-.05,.33),.040,'lowerarm_r'),(at(el,wr,.75,.05,.09),at(el,wr,.85,.12,.24),.030,'lowerarm_r'),((S*.06,-.20,1.40),(S*.10,-.34,1.52),.030,'spine_03')]
    for i,(p,q,r,b) in enumerate(L): gem(f'gem{i}',p,q,r,b)
    s.tex['GEM']=np.ones((96,96,4)); s.tex['TALON']=np.dstack([rgb('2a1c30')*np.ones((8,8,1)),np.ones((8,8))]); s.add('belt',s.grid(lambda u,v:(.222*math.sin(u*T),.006-.215*math.cos(u*T),1.030+.045*v),18,1),'RUBBER','spine_01')
    def paint(c,a,P,n,M,J,k,k2):
        cl=M['CLOTH']; on=cl|M['HOOD']; b=M['Body']; y=P[...,1]; X=-S*P[...,0]; sk=M['SKIN']; c=np.where((cl&M['Feet'])[...,None],rgb('24262a')*np.clip(lum(c)/.30,.5,1.5)[...,None],c); c=worn(c,P,M,k,k2)*1.05; c=mix(c,'4a2f18',.6*sm(.56,.66,k)*on); q=noise3(P,7,112,2); vein=sm(.028,.008,abs(q-.5)); arm=sk&(X>.13)&(y<1.36); la=sk&(X<-.13)&(y<1.36); c=np.where((arm|la)[...,None],rgb('7a5470')*np.clip(lum(c)/.36,.45,1.35)[...,None],c); c=np.where(la[...,None],c*np.array([1.0,.92,.86]),c)
        tear=b&(X>.030+.09*(k-.5)+.05*(k2-.5)+.10*sm(1.10,1.0,y))&(y>.98+.10*(k-.5)); edge=b&~tear&(X>.010+.09*(k-.5)+.05*(k2-.5)+.10*sm(1.10,1.0,y))&(y>.96+.10*(k-.5)); c=np.where(tear[...,None],rgb('6e4a66')*(.55+.7*k)[...,None],c); c=mix(c,'3a2a10',.8*edge); fl=arm|tear; c=mix(c,'c25aee',.95*vein*fl); hot=fl&(vein>.55); a[hot]=.75; g=M['GEM']; c=np.where(g[...,None],(rgb('8a2ee0')+(rgb('f0b8ff')-rgb('8a2ee0'))*np.clip(.45+.7*n[...,1],0,1)[...,None])*(.75+.5*k2)[...,None],c); a[g]=.75
        c=bleed(c,P,M,on&~tear,82,.50); g=M['GLASS']; c=np.where(g[...,None],rgb('16262c')*(.8+.6*k)[...,None],c)
        for sx in(-1,1): d=np.hypot(P[...,0]-sx*.028,y-(z+.004)*K); c=mix(c,'e06aff',sm(.013,.008,d)*g); a[g&(d<.011)]=.75
        r=np.hypot(X+.095,y-1.09); th=np.arctan2(y-1.09,X+.095); f=b&(P[...,2]<0)&~tear; c=np.where((f&(r<.046))[...,None],rgb('18181a'),c); c=np.where((f&(r<.041)&((np.cos(3*th+1.57)<0)&(r>.012)|(r>.038)))[...,None],rgb('e8c23a'),c); return c,a
    done(s,'brute',paint,{'HOOD':200,'MASK':8,'CAN':8,'GLASS':64,'SKIN':480,'EYES':16,'CLOTH':430,'GEM':64,'TALON':8},dict(skin='7a5470',shade='2c1c30',seed=81))
if __name__=='__main__':
    for n in sys.argv[1:]: globals()[n]()
