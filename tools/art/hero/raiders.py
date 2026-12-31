# 掠夺者的配方：砍刀手、弩手、头目。抢来的东西穿一身，人人都有红布条和红手印。用法和 people.py 一样，见 crew.sh
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from people import *
from PIL import ImageDraw,ImageFont
RED='b4261e'
def gang(sex,keep,fits): # 游侠装先染成灰的，各处颜色在 paint 里按部位上
    s=Man(sex,keep,'Ranger'); dye(s,'CLOTH','202020','d0d0d0',.9); fit(s,fits); metal(s); s.solid('RED2',RED); s.solid('BLACK','1c1b1d'); s.solid('BRASS','c8a04a'); return s
def coat(c,M,part,h,k,dark=.45): # 一个部位一种颜色，留着原来的褶子
    on=M.get(part)
    if on is None: return c
    return np.where((on&M['CLOTH'])[...,None],rgb(h)*np.clip(lum(c)/.42,dark,1.45)[...,None]*(.82+.36*k)[...,None],c)
def palm(X,Y,x0,y0,r,turn=0.): # 一只红手印：手掌加五根手指
    a=math.radians(turn); x=((X-x0)*math.cos(a)+(Y-y0)*math.sin(a))/r; y=((Y-y0)*math.cos(a)-(X-x0)*math.sin(a))/r; d=np.hypot(x/.50,y/.55)-1
    for ax,ay,l,w in((-.42,.42,.55,.13),(-.15,.55,.72,.13),(.13,.55,.68,.13),(.40,.42,.52,.12),(.52,-.10,.55,.13)):
        t=math.atan2(ax*.55,ay) if ay>0 else math.radians(62); ux,uy=math.sin(t),math.cos(t); q=np.clip((x-ax)*ux+(y-ay)*uy,0,l); d=np.minimum(d,np.hypot(x-ax-q*ux,y-ay-q*uy)/w-1)
    return d<0
def stamp(c,X,Y,on,k2,*a,**b): return mix(c,RED,.92*(palm(X,Y,*a,**b)&on)*sm(.22,.40,k2))
def board(w,h,draw,seed=1): # 一块路牌的贴图，掉漆、生锈
    im=Image.new('RGB',(w,h)); d=ImageDraw.Draw(im); draw(d,lambda n:ImageFont.load_default(n)); c=np.asarray(im)/255.; v,u=np.mgrid[0:h,0:w]/float(w); Q=np.dstack([u,v,u*0]); k=noise3(Q,6,seed); k2=noise3(Q,21,seed+1); c=c*(.78+.35*k)[...,None]; c=mix(c,'7a3a1a',.9*sm(.60,.66,k)*sm(.35,.5,k2)); c=mix(c,'a8a8a2',.7*sm(.71,.74,k2)); return np.dstack([c,np.ones((h,w))])
def plate(s,n,at,r,sides,normal,m,bone,spin=0.,dome=.03,up=(0,0,1)): # 一块多边形牌子，中间鼓一点，背面是铁
    N=Vector(normal).normalized(); A=Vector(up).cross(N).normalized(); B=N.cross(A); at=Vector(at); vs=[at+N*dome]; uv=[(.5,.5)]; fs=[]
    for i in range(sides): t=spin+(i+.5)/sides*T; x,y=math.cos(t),math.sin(t); vs.append(at+(A*x+B*y)*r); uv.append((.5+.5*x,.5+.5*y))
    fs=[(0,1+i,1+(i+1)%sides) for i in range(sides)]; q=len(vs); vs+=[v-N*.012 for v in vs[1:]]; uv+=[(.02,.02)]*sides; fs+=[(1+i,q+i,q+(i+1)%sides,1+(i+1)%sides) for i in range(sides)]+[tuple(range(q,q+sides))[::-1]]
    me=bpy.data.meshes.new(n); me.from_pydata([tuple(v) for v in vs],[],fs); w=me.uv_layers.new(name='UVMap')
    for l in me.loops: w.data[l.index].uv=uv[l.vertex_index]
    me.update(); return s.add(n,me,m,bone,False)
def ribbon(s,n,pts,w,m,bone,side=(1,0,0)): # 一条布，两头窄
    d=Vector(side); P=[Vector(p) for p in pts]; k=len(P)-1; return s.add(n,s.grid(lambda u,v:tuple(P[round(v*k)]+d*(u-.5)*w*(1-.35*v)),2,k),m,bone)
def knot(s,e,bone,t0,R,m='RAG'): # 胳膊上缠一圈红布，垂两条尾巴
    q=along(s,'upperarm_'+e,'lowerarm_'+e); s.tube('knot'+e,[q(t0-.10),q(t0-.08),q(t0+.08),q(t0+.10)],[R*.86,R,R,R*.86],m,bone,9)
    d=Vector(q(1))-Vector(q(0))
    for i,o in enumerate((-.022,.022)): a=Vector(q(t0,o+.01,R+.004)); ribbon(s,f'tail{e}{i}',[a,a+d*.22+Vector((0,o*.6,.018)),a+d*.48+Vector((0,o*1.2,.004))],.034,m,bone,(0,1,0))
def wrap(s,top=.050,low=-.085,m='MASK',R=(.101,.137),cy=.006): # 蒙住下半张脸的布，底下收成一个尖
    x,y,z=s.at
    def f(u,v): a=(u-.5)*2*1.85; c=math.cos(a); q=1+.05*math.sin(v*math.pi)-.16*v**2; return (x+R[0]*q*math.sin(a),y+cy-R[1]*q*max(c,-.3)**1-.010*math.sin(math.pi*v)*(c>0),z+top-.016*(1-c)-(top-low+(.045*max(c,0)**3))*v)
    s.add('mask',s.grid(f,20,6),m,'Head')
def base(img,P,M):
    k=noise3(P,16,3); k2=noise3(P,55,4); return img[...,:3].copy(),img[...,3].copy(),k,k2,P[...,0],P[...,1],P[...,2]
SIZE={'CLOTH':560,'FACE':360,'HAND':170,'IRIS':130,'LASH':130,'LINE':140,'BROW':150,'HAIRV':150,'HAIRV01':150,'HAIRV02':150,'HAIRB':120,'BODY':96,'MOUTH':56,'SHINE':56,'WHITE':56,'EXTRA':32,'CHAIN':32,'STEEL':56,'RED2':8,'BLACK':8,'BRASS':8,'IRON':96,'RAG':90,'MASK':190}

def brow(s,k=1.): # 压低眉骨、撑宽下巴，一脸凶相
    e,m=s.eye,s.mouth
    for v in s.face.data.vertices:
        c=v.co; f=1. if c.y<-.02 else 0.; w=math.exp(-((abs(c.x)-.026)/.024)**2-((c.z-e-.020)/.013)**2)*f*k; j=math.exp(-((c.z-m+.030)/.034)**2)*(c.z<e)*k; c.z-=w*(.010-.10*max(0,abs(c.x)-.020)); c.y-=w*.012; c.x*=1+.15*j; c.y-=.010*j*f
def flesh(c,P,M,k,k2,skin,shade,raw='8e3a34',vein='5a3450',veins=.35,seed=7): # 活人的皮：深浅、毛孔、青筋、蹭破的红印
    on=M['SKIN']; l=lum(c)[...,None]; o=rgb(shade)+(rgb(skin)-rgb(shade))*np.clip(l*2.1-.16,0,1.25); o=o*(.86+.28*k)[...,None]; q=noise3(P,9,seed,2); o=mix(o,vein,veins*sm(.022,.005,abs(q-.5))); o=mix(o,raw,.45*sm(.60,.74,noise3(P,13,seed+1))); return np.where(on[...,None],o,c)
def sockets(c,P,M,s,col,r0=.030,r1=.012): # 眼窝一圈抹黑，眼珠留白仁
    on=M['SKIN']&(P[...,2]<-.03); d=np.min([np.hypot((P[...,0]-q*.031*K*s.big)/1.25,P[...,1]-s.eye*K+.002) for q in(-1,1)],0)/s.big; c=mix(c,col,.95*sm(r0,r1,d)*on); e=M['EYES']; q=lum(c); return np.where(e[...,None],np.where((q<.42)[...,None],rgb('1a0c06'),rgb('efe6d2')),c)
def scar(c,X,Y,on,x0,y0,x1,y1,w=.0035,col='d8958a',stitch=True): # 一道缝过的疤
    dx,dy=x1-x0,y1-y0; L=math.hypot(dx,dy); t=((X-x0)*dx+(Y-y0)*dy)/L; d=abs((X-x0)*dy-(Y-y0)*dx)/L; i=(t>0)&(t<L); c=mix(c,'4a1614',.8*sm(w*2.4,w,d)*i*on); c=mix(c,col,.9*sm(w,w*.4,d)*i*on); return mix(c,'1a1010',.9*(d<w*3.4)*(abs((t/.012)%1-.5)<.13)*i*on) if stitch else c
BODY={'SKIN':520,'EYES':40,'GUM':24,'TOOTH':16,'HOOD':170}
def raider_blade(): # 砍刀手：光着膀子的壮汉，头上倒扣一只钉满钉子的破路锥，脸上按着红手印，张嘴一口铁牙；左肩摞着三块路牌，车链缠到拳头
    s=gang('Male',('Legs','Feet','Belt'),{'Belt':.16,'Feet':.085,'Legs':.9}); s.curl=.7; q=s.side; s.head(gape=15,hollow=.55,ratio=.40,keep=lambda c:c.z>.93); brow(s); s.bighead(1.10); s.solid('TOOTH','c8ccd0'); z=s.eye-.062
    thick(s,{'pelvis':1.10,'spine_01':1.20,'spine_02':1.26,'spine_03':1.28,'neck_01':1.42,'clavicle':1.25,'upperarm':1.52,'lowerarm':1.42,'hand':1.20,'thigh':1.18,'calf':1.12},lambda X,Yy,Q:(0,0,.030*math.exp(-((Q-1.53)/.05)**2)*(.05<abs(X)<.16)))
    # 头上倒扣一只砸烂的路锥，尖上断了一截，往一边歪着；钉子从里往外钉穿，沿边勒着一圈带刺铁丝，后脑勺用皮带兜住。
    E=s.eye; ax_=Vector((-q*.14,.10,1)).normalized(); e1=Vector((0,-1,0)); e1=(e1-ax_*e1.dot(ax_)).normalized(); e2=ax_.cross(e1); c0=Vector((0,.016,E+.052)); co=lambda t,h,r:c0+(e1*math.cos(t)*1.16+e2*math.sin(t))*r+ax_*h; R0=lambda h:.124-.078*(h/.30)
    s.add('cone',s.grid(lambda u,v:tuple(co(u*T,.300*v+(v>.99)*.030*math.sin(u*T*2+1)+(v>.99)*.020*math.sin(u*T*5),R0(.300*v))),16,6),'CONE','Head'); s.add('conei',s.grid(lambda u,v:tuple(co(-u*T,.290-.05*v,R0(.300)*(.92-.9*v))),8,1),'BLACK','Head')
    sq=lambda t:1/max(abs(math.cos(t+T/8)),abs(math.sin(t+T/8)))
    for n_,z0,sg,m in(('brim',-.002,1,'BLACK'),('brimb',-.018,-1,'BLACK')): s.add(n_,s.grid(lambda u,v:tuple(co(sg*u*T,z0+.016*v*math.sin(u*T*2+.8),.116*(1-v)+.158*sq(u*T)*v)),24,1),m,'Head')
    for i in range(11): t=i*2.4; h=.040+.020*i; r=R0(h); s.tube(f'mo{i}',[tuple(co(t,h,r-.006)),tuple(co(t,h+.006,r+.012)),tuple(co(t,h+.018,r+.075))],[.013,.010,.001],'STEEL','Head',4)
    n_=32; s.tube('bw',[tuple(co(i*T*1.5/n_,.012+.018*math.sin(i*.9),.136)) for i in range(n_+1)],.0055,'CHAIN','Head',3)
    for i in range(0,n_,2): p=co(i*T*1.5/n_,.012+.018*math.sin(i*.9),.136); d=(p-c0).normalized(); s.tube(f'bb{i}',[tuple(p-d*.004),tuple(p+d*.026+Vector((0,0,.012*(-1)**(i//2))))],[.005,.001],'CHAIN','Head',3)
    for g in(-1,1): s.tube(f'cst{g}',[(g*.108,-.010,E+.040),(g*.104,-.020,E-.040),(g*.070,-.052,s.mouth-.048),(0,-.066,s.mouth-.066)],.0085,'BLACK','Head',4)
    # 交叉皮带，腰上挂着一串牙。
    for g in(-1,1): s.tube(f'har{g}',[(g*.150,.02,1.545),(g*.130,-.135,1.455),(0,-.215,1.300),(-g*.155,-.120,1.110)],[.017,.017,.017,.017],'BLACK','spine_03',5)
    plate(s,'buckle',(0,-.236,1.300),.042,8,(0,-1,.05),'STEEL','spine_03',dome=.012)
    for i,x_ in enumerate(np.linspace(-.13,.13,8)): spike(s,f'tk{i}',(x_,-.165+abs(x_)*.45,1.015),(x_*1.05,-.180+abs(x_)*.45,.955),.011,'TOOTH','pelvis',4)
    X=q*1.
    sh=s.J('upperarm_l'); d=s.J('lowerarm_l')-sh; d.normalize()
    draw=lambda f:(lambda d,F:f(d,F)); s.tex['STOP']=board(192,192,lambda d,F:(d.rectangle((0,0,192,192),fill='#e8e4d8'),d.regular_polygon((96,96,86),8,22.5,fill='#c02018'),d.text((96,98),'STOP',fill='#f0ece0',anchor='mm',font=F(58))),31)
    s.tex['WARN']=board(128,128,lambda d,F:(d.rectangle((0,0,128,128),fill='#e8b01c'),d.regular_polygon((64,64,56),4,0,outline='#1a1a1a',width=5),d.polygon([(64,30),(88,58),(72,58),(72,96),(56,96),(56,58),(40,58)],fill='#1a1a1a')),33)
    s.tex['LIMIT']=board(128,128,lambda d,F:(d.rectangle((0,0,128,128),fill='#e6e2d6'),d.ellipse((6,6,122,122),outline='#c02018',width=15),d.text((64,65),'60',fill='#1a1a1a',anchor='mm',font=F(52))),35)
    b='clavicle_l'; plate(s,'stop',(sh.x+X*.110,sh.y+.005,sh.z+.125),.235,8,(X*.62,-.34,.70),'STOP',b,dome=.040)
    plate(s,'warn',(sh.x+X*.175,sh.y-.010,sh.z-.050),.160,4,(X*.93,-.30,.20),'WARN',b,spin=0,dome=.022); plate(s,'limit',(sh.x+X*.030,sh.y+.125,sh.z+.020),.120,12,(X*.55,.80,.25),'LIMIT',b,dome=.022)
    for i,(oy,h) in enumerate(((-.10,.10),(0,.13),(.10,.10))): spike(s,f'sk{i}',(sh.x+X*.075,sh.y+oy,sh.z+.235),(sh.x+X*(.115),sh.y+oy*1.3,sh.z+.240+h),.017,'STEEL',b)
    # 车链：小臂缠四圈，拳头上再绕一道，垂下一截。
    g=along(s,'lowerarm_r','hand_r'); n=46; s.tube('link',[g(.18+.86*i/n,.068*math.cos(i*T/10.5),.068*math.sin(i*T/10.5)) for i in range(n+1)],[.0125 if i%2 else .0075 for i in range(n+1)],'CHAIN','lowerarm_r',4)
    g=along(s,'lowerarm_r','hand_r'); s.tube('fist',[g(1.26,.050*math.cos(t),.004+.034*math.sin(t)) for t in np.linspace(0,T,13)],[.012 if i%2 else .008 for i in range(13)],'CHAIN','hand_r',4); s.tube('drop',[g(1.24+.075*i,.052+.004*math.sin(i),.004) for i in range(9)],[.012 if i%2 else .007 for i in range(9)],'CHAIN','hand_r',4)
    knot(s,'r','upperarm_r',.50,.100); ribbon(s,'sash0',[(-X*.10,-.150,.985),(-X*.115,-.175,.86),(-X*.105,-.165,.70)],.075,'RAG','pelvis'); ribbon(s,'sash1',[(-X*.145,-.120,.985),(-X*.170,-.140,.88),(-X*.165,-.130,.78)],.060,'RAG','pelvis')
    for e,h in(('l','IRON'),): pads(s,h,e)
    s.tex['RAG']=np.ones((128,128,4)); s.tex['CONE']=np.ones((128,128,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); ax=abs(X_); fr=Z<0; sk=M['SKIN']
        for p,h in(('Legs','4e4a3c'),('Boots','3c2c22'),('1','2e2420'),('2','2e2420')): c=coat(c,M,p,h,k)
        c=stamp(c,X_,Y,M['Legs']&fr,k2,.080*s.side,.60,.062,turn=-20); c=worn(c,P,M,k,k2)*1.12
        c=flesh(c,P,M,k,k2,'c08a68','4a2a20'); f=sk&fr&(Y>(s.mouth-.09)*K); E=s.eye*K
        # 刺青：右臂一圈圈倒刺，胸口一只大红手印。
        arm=sk&(X_*s.side<-.17*K)&(Y<1.34); w=.5+.5*np.sin(Y*T/.052+1.6*np.sin(np.arctan2(Z,ax-.2)*5)); c=mix(c,'1e2a30',.75*sm(.60,.72,w)*arm*(Y>1.02)); c=stamp(c,X_,Y,sk&fr&(Y<1.34),k2,-.055*s.side,1.215,.098,turn=14*s.side)
        c=scar(c,X_,Y,sk&fr,.02,1.09,.13,.99); c=scar(c,X_,Y,sk&fr&(Y<1.32),.10*s.side,1.28,.045*s.side,1.17)
        c=sockets(c,P,M,s,'120c0c'); c=stamp(c,X_,Y,f,k2,.004,E-.010,.082,turn=-8); c=sockets(c,P,M,s,'1a0e0e',.022,.010); c=scar(c,X_,Y,f,.018,E+.062,.050,E-.050,.0026)
        c=mix(c,'2a2022',.62*sk*sm(E+.040,E+.062,Y+.35*np.clip(Z,0,.06))*(.75+.4*k2)) # 剃过的头皮发青
        c=mix(c,'6a4a34',.45*sm(.55,.68,k)*sk*(Y<1.15)); r=M['RAG']; c=np.where(r[...,None],rgb(RED)*(.68+.55*k)[...,None],c); c=mix(c,'5a1210',.5*sm(.55,.70,k2)*r); cn=M['CONE']; h=(-X_*ax_.x+(Z-c0.y*K)*ax_.y+(Y-c0.z*K)*ax_.z)/K; c=np.where(cn[...,None],rgb('e8541a')*(.62+.55*k)[...,None],c); c=np.where((cn&(((h>.085)&(h<.155))|((h>.205)&(h<.245))))[...,None],rgb('e4e0d2')*(.68+.42*k)[...,None],c); c=mix(c,'3a2a20',.75*sm(.56,.66,noise3(P,17,97))*cn); c=mix(c,'5a100c',.85*sm(.62,.68,noise3(P,24,98,1))*cn*(h<.12)); return np.dstack([c,a])
    s.bake('raider_blade',{**SIZE,**BODY,'CLOTH':420,'STOP':180,'WARN':120,'LIMIT':96,'CONE':150},paint,fingers=True)

def raider_bow(): # 弩手：高大的猎手，兜帽底下扣着一副鹿头骨，断了一截的鹿角支出来，碎布斗篷，背一筒红尾巴的箭
    s=gang('Male',('Arms','Body','Legs','Feet','Hood'),{'Bracer':.07,'Arms':.13,'Belt':.16,'Body':.36,'Feet':.085,'Legs':.8,'Hood':.36}); s.curl=.6; q=s.side; s.head(gape=0,hollow=.5,ratio=.28,below=lambda c:c.y<-.035 and c.z>1.60); s.bighead(1.08); z=s.eye-.062; x=y=0.
    thick(s,{'pelvis':1.08,'spine_01':1.14,'spine_02':1.16,'spine_03':1.18,'clavicle':1.15,'upperarm':1.26,'lowerarm':1.22,'hand':1.14,'thigh':1.12,'calf':1.08,'neck_01':1.2})
    for o in s.obs:
        if 'Hood' in o.name: c0=Vector((0,.01,z+.02)); o.data.transform(Matrix.Translation(c0+Vector((0,.012,.004)))@Matrix.Diagonal((1.12,1.12,1.10,1))@Matrix.Translation(-c0))
    ey=s.eye
    # 头骨：额头宽、嘴长，往前下方伸，两边各一个黑眼洞，下面一排牙。
    def skull(u,v):
        a=(u-.5)*2*1.75; f=max(0.,math.cos(a)); w=.098*(1-.62*sm(.30,.85,v))+.010*sm(.88,1,v); hole=.020*math.exp(-((abs(a)-.62)/.26)**2-((v-.34)/.095)**2); d=.146+.085*sm(.25,.95,v)-.030*v; return (w*1.10*math.sin(a),.018-(d-hole*1.2)*f**.75-.0*v,ey+.110-.260*v+.018*(1-f)*(v<.5))
    s.add('skull',s.grid(skull,22,14),'SKULL','Head'); s.tex['SKULL']=np.ones((224,224,4))
    for w in(-1,1):
        for i in range(5): t=i/4; spike(s,f'tt{w}{i}',(w*(.036-.012*t),-.172-.028*t,ey-.120-.022*t),(w*(.036-.012*t),-.177-.028*t,ey-.150-.022*t),.0075,'TOOTH','Head',4)
        b=Vector((w*.060,-.050,ey+.105)); L=1. if w*q>0 else .62; P_=[b,b+Vector((w*.070,.010,.085))*L,b+Vector((w*.150,.045,.165))*L,b+Vector((w*.175,.030,.270))*L,b+Vector((w*.150,-.010,.350))*L]; s.tube(f'ant{w}',[tuple(p) for p in P_],[.021,.017,.015,.011,.002 if L==1 else .010],'ANT','Head',6)
        for k_,(i,o,l) in enumerate(((1,(w*.010,-.095,.075),.017),(2,(w*.105,-.030,.060),.014),(3,(w*.070,-.060,.060),.010))):
            if L==1 or k_<2: p=P_[i]; s.tube(f'an{w}{k_}',[tuple(p),tuple(p+Vector(o)*.6),tuple(p+Vector(o)+Vector((0,0,.030)))],[l,l*.7,.002],'ANT','Head',5)
        s.tube(f'rib{w}',[tuple(P_[1]),tuple(P_[1]+Vector((w*.012,.0,-.075))),tuple(P_[1]+Vector((w*.004,.0,-.150)))],[.010,.013,.002],'RAG','Head',4)
    s.solid('ANT','8a7048'); s.solid('TOOTH','d8ccaa')
    # 肩上一圈披肩，后背一片斗篷，下摆撕成条。
    Zs=1.505; mantle=lambda u,v:(lambda t:((.115+.185*v**.8)*math.sin(t),.012-(.095+.085*v)*math.cos(t),Zs+.035-.185*v**1.25-.022*math.cos(t*2)*v))(u*T); o=s.add('mantle',s.grid(mantle,24,4),'CLOAK','spine_03'); gl,gr,g3=o.vertex_groups.new(name='clavicle_l'),o.vertex_groups.new(name='clavicle_r'),o.vertex_groups['spine_03']
    for v in o.data.vertices: t=.55*float(sm(.07,.20,abs(v.co.x))); g3.add([v.index],1-t,'REPLACE'); (gl if v.co.x*q>0 else gr).add([v.index],t,'REPLACE')
    cape=lambda u,v:(lambda t:((.180+.110*v)*math.sin(t)+.010*math.sin(t*7)*v,.040+(.150+.120*v+.012*math.sin(t*6+1)*v)*math.cos(t),1.43-(.93-.05*math.cos(t*5))*v))((u-.5)*2*1.42); o=s.add('cape',s.grid(cape,18,8),'CLOAK',None); G_={b:o.vertex_groups.new(name=b) for b in('spine_03','spine_01','pelvis','thigh_l','thigh_r')}
    for v in o.data.vertices:
        h=v.co.z; a=float(sm(1.36,1.12,h)); b=float(sm(1.12,.92,h)); t=.55*float(sm(.92,.50,h)); l=float(sm(-.10,.10,v.co.x*q)); W={'spine_03':1-a,'spine_01':a*(1-b),'pelvis':b*(1-t),'thigh_l':b*t*l,'thigh_r':b*t*(1-l)}
        for n_,w in W.items(): G_[n_].add([v.index],w,'REPLACE')
    # 箭筒斜背在右肩，箭尾高出兜帽旁边。
    A=lambda t,r=0,u=0:(-q*(-.13+.27*t)+r,.225+u-.02*t,1.02+.50*t); s.tube('quiver',[A(0),A(.03),A(.93),A(.97)],[.040,.052,.060,.064],'QUIV','spine_03',9)
    for i,(r,u,l) in enumerate(((0,0,1.36),(.030,.012,1.30),(-.028,.010,1.33),(.012,-.030,1.27),(-.014,.034,1.40))):
        s.tube(f'bolt{i}',[A(.9,r,u),A(l,r,u)],.0055,'WOODB','spine_03',4); p=Vector(A(l-.13,r,u)); w=Vector(A(l,r,u)); 
        for j,o_ in enumerate(((.022,0,0),(0,.022,0))): O=Vector(o_); me=bpy.data.meshes.new('f'); me.from_pydata([tuple(p-O*.3),tuple(p+O*.3),tuple(w+O),tuple(w-O)],[],[(0,1,2,3)]); me.uv_layers.new(name='UVMap'); me.update(); s.add(f'fl{i}{j}',me,'RED2','spine_03',False)
    s.tube('qs',[(-q*.125,-.02,1.475),(-q*.040,-.140,1.33),(q*.115,-.085,1.12)],.012,'BLACK','spine_03',5); s.solid('WOODB','a88858'); knot(s,'l','upperarm_l',.62,.084)
    for i,xx in enumerate((-.085,.0,.075)): s.box(f'pk{i}',(xx,-.160+abs(xx)*.25,1.005),(.030,.020,.034),'QUIV','pelvis',(0,0,xx*220),.12)
    ribbon(s,'sash',[(q*.120,-.125,1.00),(q*.140,-.150,.88),(q*.135,-.135,.74)],.060,'RAG','pelvis')
    for m in('RAG','CLOAK','QUIV'): s.tex[m]=np.ones((160,160,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); ax=abs(X_); fr=Z<0
        for p,h in(('Body','4a4238'),('Arms','5c5648'),('Legs','3a3a40'),('Feet','33261e'),('Bracer','5a4028'),('1','2a201c'),('2','2a201c')): c=coat(c,M,p,h,k)
        cl=M['CLOAK']; hd=M['Hood']&M['CLOTH']; w=cl|hd; th=np.arctan2(X_,Z); g=np.where(hd,np.clip(lum(c)/.42,.4,1.3),.80+.22*np.sin(th*13+Y*7)); p1=noise3(P,7,41,2); c=np.where(w[...,None],(rgb('6e7044')+(rgb('4c5634')-rgb('6e7044'))*sm(.47,.53,p1)[...,None])*(g*(.80+.36*k))[...,None],c); c=mix(c,'8e7a4c',.85*sm(.57,.60,noise3(P,8,43,2))*w); st=w&(abs(noise3(P,8,43,2)-.572)<.010)&(np.sin((X_+Y)*T/.012)>0); c=np.where(st[...,None],rgb('d8c8a0'),c)
        c=stamp(c,X_,Y,cl&(Z>.05),k2,0,.93,.150,turn=8); he=hd&(Z<-.02)&(lum(c)>0); rim=cl&(abs(Y-1.255)<.010); c=np.where(rim[...,None],rgb(RED)*(.75+.4*k)[...,None],c)
        c=worn(c,P,M,k,k2)*1.12; c=mix(c,'5a4a34',.6*sm(.72,.42,Y+.10*(k-.5))*cl); rag=cl&(Y<.60+.10*np.sin(th*17)+.16*(k-.5)); a[rag&(Y<.62)]=0; a[cl&(Y>1.0)&(Y<1.17+.03*np.sin(th*21)+.05*(k2-.5))&(ax>.215)]=0
        r=M['RAG']; c=np.where(r[...,None],rgb(RED)*(.68+.55*k)[...,None],c); c=mix(c,'5a1210',.5*sm(.55,.70,k2)*r); c=flesh(c,P,M,k,k2,'b08466','3a241c')
        qv=M['QUIV']; c=np.where(qv[...,None],rgb('6a4426')*(.62+.65*k)[...,None],c); bd=qv&(np.sin(Y*T/.10)>.92); c=np.where(bd[...,None],rgb('b8a060')*(.7+.4*k)[...,None],c)
        h_=M['HAND']; c=np.where(h_[...,None],c*np.array([1.15,1.18,1.20]),c)
        sk=M['SKULL']; E=ey*K; g_=noise3(P,60,51,3); v_=(ey+.110-Y/K)/.260; c=np.where(sk[...,None],rgb('d8c8a0')*(.66+.42*g_)[...,None],c); c=mix(c,'6a5030',.75*sm(.52,.70,noise3(P,16,52))*sk); c=mix(c,'8a7450',.6*sm(.6,1.,v_)*sk)
        d=np.hypot((ax-.050*K)/1.15,Y-(ey+.004)*K); c=mix(c,'6a4a2a',.8*sm(.036,.024,d)*sk); c=mix(c,'0c0808',sm(.026,.019,d)*sk); gl=sk&(np.hypot(ax-.047*K,Y-(ey+.002)*K)<.0072); c=np.where(gl[...,None],rgb('ffb030'),c); a[gl]=.75
        no=sk&(ax<.014)&(v_>.74)&(v_<.93); c=mix(c,'150c0a',.9*no); cr=sm(.0024,.0008,abs(X_-.016-.010*np.sin(Y*190)))*(v_<.36)*sk; c=mix(c,'2a1c14',.9*cr); c=stamp(c,X_,Y,sk&(v_<.30),k2,-.030,E+.044,.030,turn=20)
        return np.dstack([c,a])
    s.bake('raider_bow',{**SIZE,**BODY,'SKIN':200,'CLOTH':480,'CLOAK':320,'QUIV':90,'WOODB':8,'SKULL':230},paint,fingers=True)

def raider_boss(): # 头目：两米多高的收费站长。帽子小一号扣在光头上，一只眼睛肿得鼓出来，脖子和肩上长着肉瘤，右胳膊肿成两倍粗、骨刺顶破了皮；毛领皮衣敞着，胸前一串车钥匙和哨子
    s=gang('Male',('Body','Legs','Feet'),{'Belt':.14,'Body':.36,'Feet':.085,'Legs':.8}); s.curl=.55; q=s.side; top=.170; s.head(gape=11,hollow=.35,ratio=.40,keep=lambda c:abs(c.x)>.150 and c.z>1.15 or c.z>1.02 and abs(c.x)<.10 and c.y<.02); brow(s,1.35); s.bighead(1.12); x,y,z=0.,0.,s.eye-.062; s.solid('TOOTH','b8a468'); W=-q
    for v in s.face.data.vertices: # 右眼那边肿起来，把眉骨和颧骨都顶歪
        c=v.co; k_=math.exp(-((c.x-W*.036)/.030)**2-((c.z-s.eye-.004)/.030)**2)*(c.y<-.02); c.y-=.016*k_; c.x+=W*.006*k_
    for v in s.face.data.vertices: # 皮衣底下的胸口往里收
        c=v.co; t_=float(sm(.068,.092,abs(c.x)))*(c.z<1.47)*(c.y<.03)*(abs(c.x)<.15); c.y+=.040*t_
    for o in s.cloth: # 皮衣撑开一点，肚子才不会从皮衣里戳出来
        if 'Body' in o.name:
            for v in o.data.vertices: v.co.x*=1.075; v.co.y=.02+(v.co.y-.02)*1.13
    thick(s,{'pelvis':1.40,'spine_01':1.54,'spine_02':1.60,'spine_03':1.56,'neck_01':1.95,'clavicle_r':1.75,'clavicle_l':1.50,'upperarm_r':2.30,'lowerarm_r':2.80,'hand_r':1.75,'upperarm_l':1.80,'lowerarm_l':1.75,'hand_l':1.35,'thigh':1.55,'calf':1.42,'foot':1.22},lambda X,Yy,Q:(0,-.075*math.exp(-((Q-1.12)/.13)**2-(X/.21)**2)*(Yy<.0),(.030+.030*(X*W>0))*math.exp(-((Q-1.52)/.06)**2)*(.06<abs(X)<.24)))
    ball(s,'eyeb',(W*.036,-.128,s.eye+.002),(.027,.024,.026),'BADEYE','Head',12,8)
    for t0,t1,R_ in((.15,2.99,.008),(3.4,6.0,.008)): s.tube(f'lid{t0}',[(W*.036+.027*math.cos(t),-.140-.004*abs(math.sin(t)),s.eye+.002+.024*math.sin(t)) for t in np.linspace(t0,t1,8)],[.003]+[R_]*6+[.003],'TUM','Head',5)
    # 肉瘤：脖子一侧连到肩膀，一串大小不一。
    for i,(a_,b_,c_,R_,bn) in enumerate(((.085,-.020,s.eye-.150,.040,'neck_01'),(.110,.030,s.eye-.120,.030,'neck_01'),(.070,-.075,s.eye-.170,.024,'neck_01'),(.150,-.030,1.560,.048,'clavicle_r'),(.195,.020,1.570,.036,'clavicle_r'),(.120,.060,1.575,.040,'spine_03'),(.082,.045,s.eye+.005,.022,'Head'),(.088,.010,s.eye-.050,.018,'Head'))): ball(s,f'tum{i}',(W*a_,b_,c_),(R_,R_,R_*.9),'TUM',bn,9,6)
    # 胀大的右臂上顶出来的骨刺。
    sh,el,wr=s.J('upperarm_r'),s.J('lowerarm_r'),s.J('hand_r')
    for i,(a_,b_,t,o,l,R_,bn) in enumerate(((el,wr,.10,(0,.10,.055),.120,.020,'lowerarm_r'),(el,wr,.38,(0,.085,.080),.105,.018,'lowerarm_r'),(el,wr,.66,(0,.060,.085),.080,.014,'lowerarm_r'),(sh,el,.78,(0,.100,.030),.100,.018,'upperarm_r'),(el,wr,.25,(0,-.02,.115),.070,.013,'lowerarm_r'))):
        p=a_+(b_-a_)*t; d=Vector(o); u=d.normalized(); s.tube(f'bone{i}',[tuple(p+d*.65),tuple(p+d*1.22),tuple(p+d*1.17+u*l+Vector((-W*.02,0,0)))],[R_*1.25,R_,.002],'BONE','%s'%bn,6)
    s.solid('BONE','d8caa0'); s.tex['TUM']=np.ones((96,96,4)); s.tex['BADEYE']=np.ones((64,64,4))
    # 大檐帽：帽圈、撑开的帽顶、漆皮帽檐，正中一只长翅膀的车标。
    cz=z+top-.036; r=(.130,.152); R=lambda n_,z0,z1,k0,k1,m,nv=1,lean=0.:s.add(n_,s.grid(lambda u,v:(x+r[0]*(k0+(k1-k0)*v)*math.sin(u*T),y+.006-r[1]*(k0+(k1-k0)*v)*math.cos(u*T),cz+z0+(z1-z0)*v+lean*v*math.cos(u*T)),22,nv),m,'Head')
    R('capband',-.012,.050,1.0,1.03,'CAPB',1); R('capside',.050,.092,1.03,1.36,'CAPT',2,.026); R('captop',.092,.104,1.36,.02,'CAPT',3,.012); R('piping',.088,.100,1.365,1.365,'RED2',1,.026)
    s.add('peak',s.grid(lambda u,v:(lambda a:(x+(r[0]*1.0+.012*v)*math.sin(a),y+.006-(r[1]*1.0+.076*v*math.cos(a)**.7)*math.cos(a),cz-.004-.024*v*math.cos(a)**.6))((u-.5)*2*1.25),14,3),'BLACK','Head')
    e=Vector((x,y-.176,cz+.070)); plate(s,'badge',e,.034,10,(0,-1,.25),'BRASS','Head',dome=.014)
    for w in(-1,1):
        for j in range(3): spike(s,f'wing{w}{j}',tuple(e+Vector((w*.022,.004,.010-.012*j))),tuple(e+Vector((w*(.115-.022*j),.030-.006*j,.030-.022*j))),.011,'BRASS','Head',4)
    # 皮大衣：下摆到小腿，前面敞开；毛领一圈。
    def tail(u,v): a=.42+u*(T-.84); f=1+.02*math.sin(a*9)*v; return ((.262+.100*v)*f*math.sin(a),.020-(.246+.085*v)*f*math.cos(a),1.02-.64*v+.02*math.sin(a*4)*v)
    o=s.add('coat',s.grid(tail,26,7),'COAT',None); H={b:o.vertex_groups.new(name=b) for b in('pelvis','thigh_l','thigh_r')}
    for v in o.data.vertices: t=.72*float(sm(1.0,.45,v.co.z)); l=float(sm(-.09,.09,v.co.x*q)); H['pelvis'].add([v.index],1-t,'REPLACE'); H['thigh_l'].add([v.index],t*l,'REPLACE'); H['thigh_r'].add([v.index],t*(1-l),'REPLACE')
    for i,t in enumerate(np.linspace(.35,T-.35,15)): c=(.205*math.sin(t),.030-.180*math.cos(t),1.550+.030*math.cos(t+math.pi)); ball(s,f'fur{i}',c,(.062,.058,.050),'FUR','spine_03',6,4)
    # 右肩扣一只轮毂盖，左臂红袖章。
    a=s.J('upperarm_l'); w=1 if a.x>0 else -1; plate(s,'hub',(a.x+w*.055,a.y-.01,a.z+.140),.165,14,(w*.66,-.25,.70),'HUB','clavicle_l',dome=.050); plate(s,'nut',(a.x+w*.090,a.y-.022,a.z+.180),.046,6,(w*.66,-.25,.70),'BRASS','clavicle_l',dome=.016)
    knot(s,'l','upperarm_l',.62,.122)
    # 胸前：粗链子挂一串车钥匙，另挂一只银哨子；肩上别着手电。
    ne=lambda t:(.190*math.sin(t),-.066-.225*max(0,math.cos(t))**.8,1.475-.150*max(0,math.cos(t))**1.2); s.tube('neck',[ne(t) for t in np.linspace(-1.45,1.45,23)],[.011 if i%2 else .006 for i in range(23)],'CHAIN','spine_03',4)
    for i,t in enumerate(np.linspace(-.62,.62,6)): c=Vector(ne(t))+Vector((0,-.012,-.010)); m=('RED2','BLACK','BRASS','BLACK','BLUE','BLACK')[i]; s.box(f'fob{i}',tuple(c+Vector((0,0,-.020))),(.015,.008,.022),m,'spine_03',(0,(i-2.5)*7,0),.14); s.box(f'key{i}',tuple(c+Vector(((i-2.5)*-.003,0,-.062))),(.0055,.003,.026),'STEEL','spine_03',(0,(i-2.5)*7,0),.05)
    s.tube('whs',[(-.055,-.255,1.39),(-.030,-.285,1.30),(-.012,-.300,1.235)],.004,'RED2','spine_03',4); ball(s,'wh',(-.008,-.310,1.212),(.026,.018,.026),'STEEL','spine_03',8,5); s.box('wh2',(.020,-.310,1.226),(.026,.010,.010),'STEEL','spine_03',bevel=.1)
    for i,xx in enumerate((-.05,.05)): s.box(f'buck{i}',(0,-.300,1.010),(.040,.010,.030),'BRASS','pelvis',bevel=.12) if i==0 else None
    n=128; vv,uu=np.mgrid[0:n,0:n]/(n-1.)-.5; rr=np.hypot(uu,vv); aa=np.arctan2(vv,uu); hc=np.repeat((.62+.25*np.cos(aa*8)*(rr>.17)*(rr<.38)+.12*(rr>.40))[...,None],3,-1)*np.array([.92,.96,1.]); hk=noise3(np.dstack([uu,vv,uu*0]),7,71); s.tex['HUB']=np.dstack([mix(hc,'7a3a1a',.8*sm(.58,.68,hk)),np.ones((n,n))])
    for m in('RAG','CAPB','CAPT','COAT','FUR'): s.tex[m]=np.ones((160,160,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); ax=abs(X_); fr=Z<0; B=M['Body']; sk=M['SKIN']; E=s.eye*K; f=sk&fr&(Y>(s.mouth-.09)*K)
        for p,h in(('Body','4a3024'),('Arms','4a3024'),('Legs','35343a'),('Boots','241c1a'),('Bracer','2c2220'),('1','1e1a1a'),('2','1e1a1a')): c=coat(c,M,p,h,k)
        th=np.arctan2(X_,-Z); ct=M['COAT']; fold=.80+.24*np.sin(th*15+Y*4); c=np.where(ct[...,None],rgb('4a3024')*(fold*(.80+.4*k))[...,None],c); lea=ct|(B&M['CLOTH']); c=mix(c,'8a6040',.55*sm(.62,.72,k2)*lea); c=mix(c,'9a7450',.5*sm(.395,.360,Y)*ct)
        op=B&fr&(ax<.066+.05*np.clip(Y-1.05,0,1)+.012*(k2-.5))&(Y>.90); a[op]=0; ed=B&fr&~op&(ax<.080+.05*np.clip(Y-1.05,0,1)); c=mix(c,'1e1410',.7*ed)
        rs=ct&(abs(Y-.505)<.022); c=np.where(rs[...,None],rgb('d8dc60')*(.75+.4*k)[...,None],c); rm=(ct&(abs(Y-.505)<.009)); c=np.where(rm[...,None],rgb('e8e8e0'),c); a[rm&(k2<.62)]=.75
        c=stamp(c,X_,Y,ct&(Z>.05),k2,.03,.74,.115,turn=-12); c=stamp(c,X_,Y,B&(Z>.02),k2,0,1.17,.10,turn=10)
        c=worn(c,P,M,k,k2)*1.12; c=mix(c,'6a5238',.55*sm(.52,.34,Y+.08*(k-.5))*ct); a[ct&(Y<.345+.03*np.sin(th*19)+.05*(k2-.5))]=0
        fu=M['FUR']; c=np.where(fu[...,None],(rgb('6a5844')*(1-k2[...,None])+rgb('d0c0a0')*k2[...,None])*(.60+.5*noise3(P,120,9,1))[...,None]*1.15,c)
        cb=M['CAPB']; c=np.where(cb[...,None],rgb('1e2028')*(.8+.4*k)[...,None],c); chk=cb&((np.floor(th/.13)+np.floor(Y/.0135))%2>0); c=np.where(chk[...,None],rgb('d8d8d0')*(.75+.3*k)[...,None],c); tp=M['CAPT']; c=np.where(tp[...,None],rgb('2c3a56')*(.72+.5*k)[...,None],c); c=mix(c,'a89a80',.5*sm(.64,.70,k2)*tp)
        r=M['RAG']; c=np.where(r[...,None],rgb(RED)*(.70+.5*k)[...,None],c); c=mix(c,'5a1210',.5*sm(.55,.70,k2)*r)
        c=flesh(c,P,M,k,k2,'b88870','4a2622',veins=.30); arm=sk&(X_*W>.17*K)&(Y<1.36); sw=sm(.13,.24,X_*W)*arm; q_=noise3(P,8,63,2); vein=sm(.030,.008,abs(q_-.5)); c=c*(1-.55*sw[...,None])+(rgb('a86a62')*(.62+.62*k)[...,None])*.55*sw[...,None]; c=mix(c,'4e2a52',.85*vein*sw)
        br=np.min([np.hypot(X_-W*0-p[0],np.hypot(Y-p[1],Z-p[2])) for p in [J['fore_R']+np.array([0,.06,.05]),J['fore_R']*.6+J['hand_R']*.4+np.array([0,.06,.05])]],0); c=mix(c,'6a1a1a',.6*sm(.06,.02,br)*arm)
        t_=M['TUM']; c=np.where(t_[...,None],(rgb('a8645c')*(1-k[...,None])+rgb('d8a088')*k[...,None])*(.72+.4*np.clip(n[...,1],0,1))[...,None],c); c=mix(c,'6a2a48',.7*sm(.030,.010,abs(noise3(P,22,64,2)-.5))*t_); c=mix(c,'d8c070',.8*sm(.70,.95,n[...,1])*sm(.5,.62,k2)*t_)
        c=sockets(c,P,M,s,'2a1214'); by=M['BADEYE']; d=np.hypot(X_-W*.034*K,Y-(s.eye+.001)*K); c=np.where(by[...,None],rgb('e8dcb0')*(.80+.25*k)[...,None],c); c=mix(c,'a8281e',.8*sm(.030,.010,abs(noise3(P,34,65,2)-.5))*sm(.006,.016,d)*by); c=mix(c,'b8901c',.95*sm(.0150,.0125,d)*by*fr); c=mix(c,'120808',sm(.0070,.0052,d)*by*fr); c=mix(c,'8a2a26',.6*sm(.046,.026,d)*sk*fr)
        c=stamp(c,X_,Y,sk&fr&(Y<1.36)&(ax<.16),k2,-W*.03,1.16,.085,turn=8); c=scar(c,X_,Y,f,-W*.055,E+.045,-W*.020,E-.075,.0032); c=scar(c,X_,Y,sk&fr&(ax<.14),W*.06,1.24,-W*.05,1.02,.0045); c=mix(c,'5a1614',.55*sm(.030,.016,np.hypot(X_/1.3,Y-(s.mouth-.012)*K))*f); return np.dstack([c,a])
    s.bake('raider_boss',{**SIZE,**BODY,'SKIN':500,'CLOTH':420,'COAT':250,'FUR':90,'CAPB':120,'CAPT':110,'HUB':110,'BLUE':24,'RAG':70,'TUM':90,'BADEYE':64,'BONE':8},paint,fingers=True)
def chunk(s,n,c,r,m,bone,seed=1,turn=None,rough=.30): # 一块有棱有角的石头
    R_=np.random.RandomState(seed); b=bmesh.new(); bmesh.ops.create_icosphere(b,subdivisions=1,radius=1.); E=Euler(turn if turn else tuple(R_.rand(3)*6)).to_matrix(); me=bpy.data.meshes.new(n)
    for v in b.verts: v.co*=1-rough*R_.rand()
    b.to_mesh(me); b.free(); w=me.uv_layers.new(name='UVMap'); base=[v.co.copy() for v in me.vertices]
    for l in me.loops: q=base[l.vertex_index].normalized(); w.data[l.index].uv=(.5+.48*q.x*(1 if q.y<0 else .55),.5+.48*q.z)
    for v,q in zip(me.vertices,base): v.co=Vector(c)+E@Vector((q.x*r[0],q.y*r[1],q.z*r[2]))
    me.update(); return s.add(n,me,m,bone,False)
def hug(s,pts,off=.012,n=6): # 一条带子贴着身子走：在几个点之间补密，每一点从外面往身子中线照，落在碰到的第一层上
    from mathutils.bvhtree import BVHTree
    vs,fs=[],[]
    for o in s.obs: k=len(vs); vs+=[v.co.copy() for v in o.data.vertices]; fs+=[[k+i for i in p.vertices] for p in o.data.polygons]
    tree=BVHTree.FromPolygons(vs,fs); P=[Vector(p) for p in pts]; out=[]
    for i in range(len(P)-1):
        for j in range(n+(i==len(P)-2)):
            c=P[i].lerp(P[i+1],j/n); ax=Vector((0,.02,c.z)); d=(c-ax).normalized(); hit=tree.ray_cast(ax+d*.55,-d)[0]; out.append(tuple((hit if hit else c)+d*off))
    return out
def hardhat(s,m,lamp=(0,),top=.170,k=1.,tip=0.): # 矿工帽：圆顶三道筋，前檐，额头上的矿灯
    x,y,z=0.,0.,s.eye-.062; r=(.132*k,.156*k); cz=z+top-.052; dome(s,'hat',(x,y+.004,cz),r,.128*k,m,nu=20,nv=5)
    for g in(-1,0,1): s.tube(f'rib{g}',[(x+g*.040*k,y+.004-r[1]*1.02*math.cos(t)*(1-.10*abs(g)),cz+.130*k*math.sin(t)*(1-.09*abs(g))) for t in np.linspace(.18,math.pi-.18,9)],.0095,m,'Head',5)
    s.add('brim',s.grid(lambda u,v:(x+(r[0]*.98+(.022+.012*max(0,math.cos(u*T)))*v)*math.sin(u*T),y+.004-(r[1]*.98+(.020+.050*max(0,math.cos(u*T))**2)*v)*math.cos(u*T),cz+.004-.012*v),24,2),m,'Head')
    for i,g in enumerate(lamp):
        c=Vector((x+g,y-.150*k+abs(g)*.35,cz+.056*k)); s.tube(f'lampb{i}',[tuple(c+Vector((0,.030,0))),tuple(c+Vector((0,-.020,.002))),tuple(c+Vector((0,-.034,.003)))],[.030,.036,.041],'STEEL','Head',10); s.tube(f'lamp{i}',[tuple(c+Vector((0,-.030,.003))),tuple(c+Vector((0,-.039,.003)))],[.034,.030],'LAMP','Head',10)
    s.solid('LAMP','ffd890')
def raider_shield(): # 盾牌手：正常人，可是又肥又脏。剃秃的头皮上烂着疮，中间一排抹了发胶的黄绿尖刺头；一只眼缝死，一只眼上铆着圆镜片；鼻子割没了，铁撑子把嘴扯开，露着烂牙淌口水。光着大肚子，一道钉书钉钉住的口子，带刺铁丝勒进肉里；背后两罐绿药水顺着管子打进脖子。盾是另做的，见 ../raiders.py 的 raid_door
    s=gang('Male',('Legs','Feet'),{'Feet':.085,'Legs':.9}); s.curl=.95; q=s.side; s.head(gape=26,hollow=.6,ratio=.36,keep=lambda c:c.z>.93); brow(s,1.2); s.solid('TOOTH','8a7634'); R_=np.random.RandomState(6); E,Mo=s.eye,s.mouth
    for v in s.face.data.vertices: # 鼻子削平，剩一个坑
        c=v.co; k_=math.exp(-(c.x/.017)**2-((c.z-(Mo+.037))/.017)**2)*(c.y<-.07); c.y+=.026*k_
    s.bighead(1.12)
    thick(s,{'pelvis':1.42,'spine_01':1.56,'spine_02':1.50,'spine_03':1.34,'neck_01':1.70,'clavicle':1.30,'upperarm':1.55,'lowerarm':1.42,'hand':1.22,'thigh':1.36,'calf':1.24,'foot':1.10},lambda X,Yy,Q:(0,-.150*math.exp(-((Q-1.10)/.125)**2-(X/.19)**2)*(Yy<.02),.030*math.exp(-((Q-1.53)/.05)**2)*(.05<abs(X)<.16)))
    # 刺头：五根又高又尖，两边各补几根短的，根上发黑。
    for i,t in enumerate(np.linspace(.42,2.15,6)): p=lambda R,g=0.:(g,.020-R*.150*math.cos(t+.35),E+.050+R*.125*math.sin(t+.35)); h=(1.95,2.25,2.35,2.25,2.05,1.80)[i]; s.tube(f'mo{i}',[p(.80),p(1.10),p(1.0+(h-1)*.6),p(h)],[.036,.031,.019,.001],'SPIKE','Head',6)
    # 缝死的那只眼上三道线，另一只铆着圆镜片，四颗螺丝拧在骨头里。
    c=Vector((-q*.038,-.140,E+.004)); s.tube('mono',[tuple(c+Vector((0,.026,0))),tuple(c),tuple(c+Vector((-q*.003,-.018,0)))],[.036,.039,.033],'IRON','Head',12); s.tube('lens',[tuple(c+Vector((-q*.002,-.010,0))),tuple(c+Vector((-q*.003,-.021,0)))],[.029,.023],'LENS','Head',12); s.solid('LENS','ff7a1c')
    e_=Vector((q*.036,-.122,E+.003)); ball(s,'lidb',tuple(e_),(.026,.017,.020),'FLAP','Head',8,5)
    for j in range(4): x_=(j-1.5)*.011; s.tube(f'sew{j}',[tuple(e_+Vector((x_,-.0135,.014))),tuple(e_+Vector((x_+.002,-.0200,0))),tuple(e_+Vector((x_-.001,-.0135,-.014)))],.0024,'BLACK','Head',4)
    s.tube('sewl',[tuple(e_+Vector((x_,-.0172*math.sqrt(max(0,1-(x_/.026)**2))-.001,-.002-.10*abs(x_)))) for x_ in np.linspace(-.023,.023,7)],.0030,'BLACK','Head',4)
    for j in range(4): a=j*T/4+.6; b=c+Vector((.041*math.cos(a),.004,.041*math.sin(a))); s.tube(f'scr{j}',[tuple(b+Vector((0,.012,0))),tuple(b+Vector((0,-.012,0)))],.0085,'STEEL','Head',6)
    # 铁撑子：嘴边一圈铁框，左右两只钩子把嘴角往后扯，皮带勒过后脑勺。
    m_=Mo-.016; s.tube('gag',[(.046*math.sin(t),-.124-.030*max(0,1-abs(math.sin(t))**2.2),m_+.040*math.cos(t)) for t in np.linspace(0,T,19)],.0078,'STEEL','Head',5)
    for w in(-1,1):
        s.tube(f'hook{w}',[(w*.046,-.128,m_+.004),(w*.070,-.118,m_+.012),(w*.104,-.070,m_+.026),(w*.118,-.010,m_+.040)],[.010,.008,.009,.012],'STEEL','Head',5); s.tube(f'st{w}',[(w*.118,-.012,m_+.040),(w*.112,.060,m_+.060),(w*.070,.135,m_+.075),(0,.160,m_+.080)],.012,'BLACK','Head',4)
        for i in range(2): z_=E+.030-.022*i; s.tube(f'pin{w}{i}',[(w*.082,-.085,z_),(w*.108,-.052,z_-.006),(w*.106,-.030,z_-.004)],.0035,'STEEL','Head',4) # 颧骨上别着别针
    for i,(x_,L) in enumerate(((-.030,.105),(.008,.150),(.031,.075))): s.tube(f'dr{i}',[(x_,-.146,m_-.034),(x_*1.05,-.158,m_-.034-L*.5),(x_*1.05,-.156,m_-.034-L*.9),(x_*1.05,-.156,m_-.034-L)],[.0065,.0030,.0062,.001],'DROOL','Head',5)
    s.solid('DROOL','b9c25a')
    # 脓包：头皮、脸、脖子、肩膀、肚子，一窝一窝。
    spots=[(q*.062,-.095,E+.052,.017,'Head'),(q*.082,-.062,E+.066,.021,'Head'),(q*.052,-.118,E+.034,.011,'Head'),(q*.080,-.092,Mo+.010,.015,'Head'),(q*.070,-.106,Mo-.012,.010,'Head'),(-q*.078,-.050,E+.075,.018,'Head'),(-q*.080,-.092,Mo+.006,.012,'Head'),(q*.100,.030,E+.030,.022,'Head'),(q*.092,-.045,E-.150,.030,'neck_01'),(q*.118,.010,E-.130,.024,'neck_01'),(-q*.085,-.055,E-.158,.020,'neck_01')]
    for i,(x_,y_,z_,r,b) in enumerate(spots): ball(s,f'boil{i}',(x_*.965,y_*.965,z_),(r*.86,r*.86,r*(.70+.1*(i%3))),'BOIL',b,7,4)
    for i,(x_,z_,r) in enumerate(((q*.115,1.20,.030),(q*.150,1.165,.022),(q*.095,1.155,.018),(-q*.125,1.06,.026),(-q*.095,1.035,.017),(q*.140,1.385,.026),(q*.112,1.405,.017),(-q*.150,1.30,.020),(q*.030,1.25,.014))): p=hug(s,[(x_,-.30,z_),(x_,-.30,z_)],-.004,1)[0]; ball(s,f'bel{i}',p,(r,r,r*.95),'BOIL','spine_03' if z_>1.27 else 'spine_01',7,4)
    # 带刺铁丝：勒着肚子两道，右胳膊一道。
    def wire(n,pts,bone,step=2):
        s.tube(n,pts,.0062,'WIRE',bone,3)
        for i in range(1,len(pts)-1,step): p=Vector(pts[i]); d=(Vector(pts[i+1])-Vector(pts[i-1])).normalized(); o=(p-Vector((p.x*.2,.02+(p.y-.02)*.2,p.z))); o=(o-d*o.dot(d)).normalized(); s.tube(f'{n}b{i}',[tuple(p-d*.012-o*.004),tuple(p+o*.026+d*.010)],[.0045,.001],'WIRE',bone,3)
    for i,(z_,tl) in enumerate(((1.255,.030),(1.035,-.022))): wire(f'wi{i}',hug(s,[(.4*math.sin(t),.02-.4*math.cos(t),z_+tl*math.sin(t*2+i)) for t in np.linspace(0,T,19)],.002,1),'spine_02' if i==0 else 'pelvis')
    g=along(s,'upperarm_l','lowerarm_l'); wire('wa',[g(.18+.62*i/20,.092*math.cos(i*T/6.6),.092*math.sin(i*T/6.6)) for i in range(21)],'upperarm_l')
    # 右肩半只轮胎，钉穿了五根道钉；左肩一只生锈的消音器盖。
    a=s.J('upperarm_r'); w=1 if a.x>0 else -1
    for j,(R0,rr,off) in enumerate(((.140,.056,.030),(.124,.048,.118))): s.tube(f'sh{j}',[(a.x+w*(off+.02*math.cos(t)),a.y-R0*math.cos(t),a.z-.030*j+R0*.92*math.sin(t)) for t in np.linspace(-.45,math.pi+.45,10)],[rr*.55]+[rr]*8+[rr*.55],'TIRE','upperarm_r' if j else 'clavicle_r',6)
    for i,t in enumerate(np.linspace(.35,2.8,5)): d=Vector((w*.35,-math.cos(t),.92*math.sin(t))).normalized(); p=Vector((a.x+w*.055,a.y-.150*math.cos(t),a.z+.145*math.sin(t))); s.tube(f'rs{i}',[tuple(p),tuple(p+d*.085),tuple(p+d*(.17+.03*(i%2)))],[.017,.014,.001],'WIRE','clavicle_r',5)
    # 背上两只药罐，绿水发着光，管子从肩上绕过来扎进脖子。
    for w in(-1,1):
        x_=w*.085; s.tube(f'tk{w}',[(x_,.235,1.10),(x_,.235,1.115),(x_,.235,1.42),(x_,.235,1.435)],[.060,.070,.070,.060],'GOO','spine_03',8)
        for z_ in(1.105,1.265,1.425): s.tube(f'tr{w}{z_}',[(x_,.235,z_-.016),(x_,.235,z_+.016)],.078,'IRON','spine_03',8)
        s.tube(f'cap{w}',[(x_,.235,1.43),(x_,.235,1.475),(x_,.235,1.50)],[.040,.034,.020],'STEEL','spine_03',8)
        s.tube(f'hs{w}',[(x_,.235,1.49),(w*.130,.200,1.590),(w*.165,.080,1.615),(w*.150,-.045,1.575),(w*.105,-.085,1.545),(w*.070,-.070,1.550)],[.015]*5+[.010],'HOSE','spine_03',6); s.tube(f'nd{w}',[(w*.088,-.082,1.548),(w*.060,-.062,1.552)],[.022,.016],'STEEL','spine_03',6)
    s.solid('GOO','4f8f14'); s.solid('HOSE','6f9a26')
    # 脖子上一串割下来的耳朵和指头；腰上一条宽皮带，挂着两只丧尸手。
    ne=lambda t:(.180*math.sin(t),-.066-.175*max(0,math.cos(t))**.8,1.475-.115*max(0,math.cos(t))**1.2); s.tube('neck',hug(s,[ne(t) for t in np.linspace(-1.35,1.35,13)],.008,1),.006,'BLACK','spine_03',4)
    for i,t in enumerate(np.linspace(-.75,.75,7)):
        p=Vector(hug(s,[ne(t),ne(t)],.016,1)[0]); m='DEAD' if i%2 else 'FLAP'
        if i%2: s.tube(f'fin{i}',[tuple(p+Vector((0,0,.004))),tuple(p+Vector((0,-.004,-.030))),tuple(p+Vector((.003,-.002,-.062)))],[.010,.011,.006],m,'spine_03',5)
        else: s.box(f'ear{i}',tuple(p+Vector((0,-.004,-.026))),(.017,.006,.027),m,'spine_03',(0,(i-3)*9,0),.25)
    bl=hug(s,[(.4*math.sin(t),.02-.4*math.cos(t),.985-.030*max(0,math.cos(t))) for t in np.linspace(0,T,17)],.006,1); s.tube('belt',bl,.026,'BLACK','pelvis',5); [s.tube(f'stud{i}',[bl[i],tuple(Vector(bl[i])+(Vector(bl[i])-Vector((0,.02,bl[i][2]))).normalized()*.050)],[.013,.002],'STEEL','pelvis',4) for i in range(16)]
    for w,L in((q,1.),(-q,.85)):
        b=Vector((w*.135,-.175,.955)); s.tube(f'hr{w}',[tuple(b+Vector((0,.01,.03))),tuple(b)],.006,'BLACK','pelvis',4); s.tube(f'hw{w}',[tuple(b+Vector((0,0,.004))),tuple(b+Vector((0,-.006,-.050*L))),tuple(b+Vector((0,-.010,-.105*L)))],[.024,.019,.029],'DEAD','pelvis',7)
        for i in range(4): o=(i-1.5)*.015; s.tube(f'hf{w}{i}',[tuple(b+Vector((o,-.010,-.100*L))),tuple(b+Vector((o*1.5,-.024,-.145*L))),tuple(b+Vector((o*1.6,-.012,-.180*L)))],[.0095,.0085,.004],'DEAD','pelvis',4)
    # 前面一块油腻的围裙片，小腿上绑着割开的轮胎皮。
    ribbon(s,'apron',[(0,-.225,.965),(0,-.245,.84),(0,-.230,.70),(q*.01,-.205,.58)],.215,'FLAP','pelvis')
    for e in('l','r'):
        c=s.J('calf_'+e); f=s.J('foot_'+e); s.add('shin'+e,s.grid(lambda u,v,c=c,f=f:((lambda p,t:(p.x+.086*math.sin(t),p.y-.012-.100*math.cos(t),p.z))(c.lerp(f,-.12+.86*v),(u-.5)*2.5)),6,4),'TIRE','calf_'+e)
        for i in range(3): p=c.lerp(f,.02+.24*i); s.tube(f'sn{e}{i}',[(p.x,p.y-.100,p.z),(p.x,p.y-.165,p.z+.012)],[.013,.001],'WIRE','calf_'+e,5)
    for m in('TIRE','SPIKE','BOIL','DEAD','FLAP','WIRE'): s.tex[m]=np.ones((128,128,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); fr=Z<0; ax=abs(X_); sk=M['SKIN']; Ey=E*K; f=sk&fr&(Y>(Mo-.09)*K)
        for p,h in(('Legs','3c3a34'),('Boots','2a211c'),('1','2a201c'),('2','2a201c')): c=coat(c,M,p,h,k)
        c=mix(c,'4a1210',.8*sm(.54,.62,noise3(P,11,84))*M['Legs']*(Y>.45)); c=worn(c,P,M,k,k2)*1.10
        c=flesh(c,P,M,k,k2,'b9a47c','5a4630',raw='a8382c',vein='5c4a6a',veins=.42); c=mix(c,'8a8a3c',.42*sm(.50,.68,noise3(P,7,85))*sk); c=mix(c,'a02c24',.62*sm(.60,.70,noise3(P,20,86))*sk); c=mix(c,'2c2018',.60*sm(.56,.74,noise3(P,10,87))*sk) # 发黄的皮，一片片红疹，再糊一层油泥
        # 头皮：青茬、烂疮、结痂。
        sc=sk&(Y>Ey+.030); c=mix(c,'5a5244',.35*sc); so=sm(.565,.60,noise3(P,26,88)); c=mix(c,'c8b450',.9*so*sc); c=mix(c,'7a1a14',.9*sm(.60,.635,noise3(P,26,88))*sc)
        c=sockets(c,P,M,s,'3a1014',.036,.014)
        # 缝死的眼：一道黑缝，几道粗线，周围肿得发紫；另一边流着锈水。
        dx=X_-q*.034*K*1.12; ey=np.hypot(dx/1.3,Y-Ey); lid=(sk|M['EYES'])&fr; c=mix(c,'8a5a5c',.95*sm(.026,.018,ey)*lid); c=mix(c,'140808',sm(.0032,.0018,abs(Y-Ey+.10*dx))*(abs(dx)<.026)*lid); c=mix(c,'140c0a',((abs(((dx/.0095)%1)-.5)<.14)&(abs(Y-Ey+.10*dx)<.0105)&(abs(dx)<.026))*1.*lid); c=mix(c,'b8a83c',.85*sm(.006,.002,abs(dx+.006))*(Y<Ey-.004)*(Y>Ey-.045)*f*(k2>.38))
        c=mix(c,'7a3414',.85*sm(.011,.004,abs(X_+q*.040*K*1.12+.004*np.sin(Y*160)))*(Y<Ey-.020)*(Y>Ey-.085)*f)
        nz=np.hypot(X_/.95,(Y-(Mo+.037)*K)/1.25); c=mix(c,'8a2018',.95*sm(.026,.017,nz)*f); c=mix(c,'0e0404',sm(.0135,.0095,np.hypot((ax-.0065)/.8,(Y-(Mo+.036)*K)/1.35)*1.4)*f) # 鼻子的窟窿
        d=np.hypot(X_/1.25,Y-(Mo-.024)*K); c=mix(c,'8a1c16',.85*sm(.052,.034,d)*f); c=mix(c,'8f8a3a',.6*sm(.012,.004,ax-.01)*(Y<(Mo-.05)*K)*f)
        # 肚子上的口子：竖一道，钉书钉横着钉；胸口拿刀刻的一道道计数。
        c=scar(c,X_,Y,sk&fr&(Y<1.36),-q*.035,1.235,q*.030,.985,.0075,'c23a30',False); st=sk&fr&(abs(((Y-1.0)/.030)%1-.5)<.10)&(abs(X_-(-q*.035+(1.235-Y)/.25*q*.065))<.026)&(Y>.985)&(Y<1.235); c=np.where(st[...,None],rgb('c8ccd0'),c)
        for i in range(5): c=scar(c,X_,Y,sk&fr&(Y<1.44),-q*(.050+.018*i),1.385,-q*(.054+.018*i),1.325,.0032,'b03028',False)
        c=mix(c,'6a100c',.75*sm(.018,.004,abs(Y-1.250-.03*np.sin(X_*9)))*sk*(ax<.35)*sm(.3,.6,k2)); c=stamp(c,X_,Y,sk&(Z>.05),k2,0,1.2,.10)
        hd=sk&(ax>.55); c=mix(c,'5a0e0c',.75*hd*sm(.35,.6,k)) # 手上的血
        t=M['TIRE']; u=np.arctan2(X_,-Z); tr=(np.sin(u*34+np.where((Y*42)%1>.5,1.6,0))>.35)|(((Y*21)%1)<.10); c=np.where(t[...,None],np.where(tr[...,None],rgb('17181a'),rgb('3a3b3e'))*(.8+.45*k)[...,None],c); c=mix(c,'6a5a44',.55*sm(.55,.70,k2)*t); c=mix(c,'5a1210',.7*sm(.60,.68,noise3(P,13,89))*t)
        sp=M['SPIKE']; hh=np.clip((np.hypot(Y-(E+.05)*K,Z-.02)-.14)/.16,0,1); c=np.where(sp[...,None],(rgb('1c2210')*(1-sm(.0,.45,hh)[...,None])+rgb('c6f02c')*sm(.0,.45,hh)[...,None])*(.72+.5*noise3(P,90,90,1))[...,None],c)
        b=M['BOIL']; ny=n[...,1]*0+np.clip(-n[...,2],0,1); c=np.where(b[...,None],rgb('b04a3c')*(.75+.4*k)[...,None],c); c=mix(c,'d8cc6a',.95*sm(.78,.94,ny)*b); c=mix(c,'f4eeb4',.8*sm(.965,.99,ny)*b); c=mix(c,'5a1a18',.5*sm(.35,.1,ny)*b)
        dd=M['DEAD']; c=np.where(dd[...,None],rgb('7f8a62')*(.62+.55*k)[...,None],c); c=mix(c,'4a2030',.7*sm(.55,.66,k2)*dd); c=mix(c,'7a100c',.95*(sm(.925,.945,Y)*(Y<1.0)+sm(1.385,1.40,Y))*dd)
        fl=M['FLAP']; c=np.where(fl[...,None],rgb('b58a68')*(.55+.6*k)[...,None],c); c=mix(c,'5a1410',.8*sm(.52,.64,noise3(P,14,91))*fl); se=fl&(Y<1.0)&(abs(np.sin(X_*31+Y*9))<.10); c=np.where(se[...,None],rgb('2a1a12'),c); a[fl&(Y<.60)&(Y<.575+.05*(k-.5)+.03*np.sin(X_*70))]=0
        wr=M['WIRE']; c=np.where(wr[...,None],rgb('6a5a4e')*(.6+.7*k)[...,None],c); c=mix(c,'8a3a1a',.8*sm(.48,.60,k2)*wr)
        a[M['LENS']]=.75; a[M['GOO']]=.75; return np.dstack([c,a])
    s.bake('raider_shield',{**SIZE,**BODY,'SKIN':540,'CLOTH':380,'TIRE':190,'LENS':16,'GOO':12,'HOSE':8,'DROOL':8,'SPIKE':96,'BOIL':100,'DEAD':90,'FLAP':110,'WIRE':70},paint,fingers=True)

def raider_miner(): # 占矿的头目：两米多的老矿工，右胳膊从拳头到肩膀长满石头硬壳，缝里露着红肉和铜绿，一直爬上脖子盖住半边脸和一只眼睛；裂开的矿工帽，大胡子编着铁环，皮围裙，胸前一排炸药
    s=gang('Male',('Legs','Feet'),{'Feet':.085,'Legs':.9}); s.curl=.85; q=s.side; s.head(gape=16,hollow=.45,ratio=.40,keep=lambda c:c.z>.93); brow(s,1.4); s.bighead(1.10); s.solid('TOOTH','b09a5c'); W=-q; R_=np.random.RandomState(12)
    thick(s,{'pelvis':1.36,'spine_01':1.50,'spine_02':1.52,'spine_03':1.52,'neck_01':1.85,'clavicle_r':1.65,'clavicle_l':1.40,'upperarm_r':1.95,'lowerarm_r':2.10,'hand_r':1.60,'upperarm_l':1.72,'lowerarm_l':1.62,'hand_l':1.35,'thigh':1.48,'calf':1.36,'foot':1.20},lambda X,Yy,Q:(0,-.060*math.exp(-((Q-1.12)/.14)**2-(X/.21)**2)*(Yy<.02),.036*math.exp(-((Q-1.53)/.05)**2)*(.05<abs(X)<.18)))
    # 石头胳膊：小臂一层硬壳，外面一块块岩石；拳头是一整坨；往上到肩膀、脖子，越来越碎。
    sh,el,wr=s.J('upperarm_r'),s.J('lowerarm_r'),s.J('hand_r'); d=(wr-el).normalized(); e1=Vector((0,1,0)); e1=(e1-d*e1.dot(d)).normalized(); e2=d.cross(e1); L=(wr-el).length
    s.tube('core',[tuple(el+d*L*t) for t in(-.05,.15,.45,.80,1.05,1.30)],[.085,.118,.128,.122,.118,.090],'FLESH','lowerarm_r',10)
    k_=0
    for t,n_,R0,r0 in((.06,4,.085,.088),(.36,5,.105,.108),(.68,5,.115,.116),(.98,5,.105,.104)):
        for i in range(n_):
            a=(i+.5*(k_%2)+.25*R_.rand())*T/n_; o=e1*math.cos(a)+e2*math.sin(a); r=r0*(.82+.36*R_.rand()); chunk(s,f'rk{k_}{i}',tuple(el+d*L*t+o*R0),(r,r*.90,r*1.15),'ROCK' if (i+k_)%3 else 'ROCK2','lowerarm_r',100*k_+i,rough=.22)
        k_+=1
    f=wr+d*.115 # 拳头
    chunk(s,'fist',tuple(f),(.165,.150,.170),'ROCK','hand_r',7,(0,0,0),.10)
    for i in range(7): a=i*2.4; v=1-2*(i+.5)/7; o=(e1*math.cos(a)+e2*math.sin(a))*math.sqrt(1-v*v)-d*v*.9; r=.092+.030*R_.rand(); chunk(s,f'fk{i}',tuple(f+o*.105),(r,r*.9,r),'ROCK' if i%3 else 'ROCK2','hand_r',40+i,rough=.20)
    for i,(a,l) in enumerate(((.2,.115),(1.15,.090),(-.9,.095),(2.4,.075),(3.4,.080))): o=(e1*math.cos(a)+e2*math.sin(a)); p=f+o*.10+d*.055; s.tube(f'cr{i}',[tuple(p),tuple(p+(o*.55+d*.75)*l*.7),tuple(p+(o*.60+d*.80)*l*1.35)],[.034,.026,.003],'ORE','hand_r',5) # 拳头上扎出来的铜矿
    for i,(t,a,l) in enumerate(((.25,.3,.085),(.62,-.4,.100),(.86,1.3,.075),(.45,2.5,.065))): o=(e1*math.cos(a)+e2*math.sin(a)); p=el+d*L*t+o*.135; s.tube(f'co{i}',[tuple(p),tuple(p+o*l*.6),tuple(p+(o-d*.35)*l*1.25)],[.028,.022,.002],'ORE','lowerarm_r',5)
    u=(el-sh); ul=u.length; u.normalize(); g1=(Vector((0,-1,.4))-u*Vector((0,-1,.4)).dot(u)).normalized(); g2=u.cross(g1)
    for i in range(10): t=.98-.95*(i/9)**1.0; a=i*2.4; o=g1*math.cos(a)+g2*math.sin(a); r=(.094-.022*(1-t))*(.85+.3*R_.rand()); chunk(s,f'uk{i}',tuple(sh+u*ul*t+o*(.098+.010*t)),(r,r*.8,r),'ROCK' if i%3 else 'ROCK2','upperarm_r',200+i,rough=.22)
    for i,(x_,y_,z_,r,b) in enumerate(((.215,-.020,1.570,.105,'clavicle_r'),(.165,.060,1.590,.085,'clavicle_r'),(.160,-.080,1.545,.078,'clavicle_r'),(.115,.010,1.600,.046,'clavicle_r'),(.120,-.115,1.500,.040,'spine_03'),(.165,-.110,1.465,.046,'spine_03'),(.175,-.105,1.385,.034,'spine_03'),(.095,-.140,1.440,.026,'spine_03'),(.140,.120,1.520,.050,'spine_03'),(.092,-.030,s.eye-.170,.036,'neck_01'),(.100,.020,s.eye-.130,.036,'neck_01'),(.072,-.075,s.eye-.175,.026,'neck_01'))): chunk(s,f'sk{i}',(W*x_,y_,z_),(r,r*.85,r*.8),'ROCK',b,300+i)
    for i,(x_,y_,dz,r) in enumerate(((.088,-.050,-.075,.050),(.098,-.030,-.005,.052),(.072,-.100,-.050,.042),(.056,-.122,.008,.044),(.082,-.085,.040,.046),(.040,-.132,.040,.030),(.062,-.100,-.100,.032),(.034,-.140,-.020,.020))): chunk(s,f'hk{i}',(W*x_,y_,s.eye+dz),(r,r*.62,r),'ROCK' if i%3 else 'ROCK2','Head',400+i,rough=.18)
    s.tube('co9',[(W*.085,-.080,s.eye+.030),(W*.115,-.105,s.eye+.062),(W*.128,-.110,s.eye+.092)],[.020,.015,.002],'ORE','Head',5)
    # 帽子和胡子：胡子三股辫，每股套一只铁环。
    hardhat(s,'HAT',lamp=(-W*.034,),k=1.03)
    for i,(x0,l) in enumerate(((-W*.062,.17),(-W*.030,.25),(.004*W,.22),(W*.034,.13))):
        y0=-.128+abs(x0)*.55; z0=s.mouth-.050; P_=[(x0*.9,y0+.030,z0+.030),(x0,y0-.016,z0-.010),(x0*1.05,y0-.034,z0-l*.45),(x0*.95,y0-.040,z0-l*.80),(x0,y0-.036,z0-l)]; s.tube(f'be{i}',P_,[.020,.034,.027,.022,.004],'BEARD','Head',6); s.tube(f'bn{i}',[P_[3],tuple(Vector(P_[3])+Vector((0,.001,.022)))],.028,'STEEL','Head',7)
    for g in(-1,1): s.tube(f'mu{g}',[(0,-.150,s.mouth+.020),(g*.032,-.150,s.mouth+.012),(g*.060,-.128,s.mouth-.014),(g*.074,-.112,s.mouth-.048)],[.012,.017,.014,.003],'BEARD','Head',5)
    # 皮围裙，只挡前面；上半截由两条皮带吊着。
    skirt(s,'apron',1.05,.50,(.240,.240),(.310,.318),'APR',26,6,flare=.55,ruff=.010); o=s.obs[-1]; b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b,geom=[f_ for f_ in b.faces if f_.calc_center_median().y>.02],context='FACES'); b.to_mesh(o.data); b.free()
    bib=lambda u,v:((u-.5)*(.30-.09*v),-.236-.018*v-.010*math.cos((u-.5)*5)+.55*(u-.5)**2+.075*v**2.2,1.04+.31*v); s.add('bib',s.grid(bib,8,6),'APR','spine_02')
    for g in(-1,1): s.tube(f'st{g}',hug(s,[(g*.100,-.18,1.330),(g*.120,-.14,1.440),(g*.125,-.08,1.530)],.006,4)+[(g*.125,.02,1.610)]+hug(s,[(g*.115,.13,1.540),(g*.060,.20,1.250)],.006,5),.016,'BLACK','spine_03',5)
    # 横挎一条炸药带，六根，引线拧在一起；背后背着镐头。
    way=hug(s,[(q*.170,-.14,1.430),(q*.040,-.25,1.300),(-q*.170,-.16,1.130)],.012,8); s.tube('tb',way,.015,'BLACK','spine_03',5)
    for i in range(6): c=Vector(way[2+2*i])+Vector((0,-.022,0)); s.tube(f'tnt{i}',[tuple(c+Vector((0,.0,-.052))),tuple(c+Vector((0,0,.052)))],.0205,'TNT','spine_03',7); s.tube(f'fu{i}',[tuple(c+Vector((0,0,.050))),tuple(c+Vector((.006,-.012,.075))),tuple(c+Vector((q*.020,-.010,.090)))],.0035,'ROPE','spine_03',3)
    s.tube('ph',[(-.21*q,.215,1.02),(.17*q,.250,1.66)],.018,'WOODB','spine_03',7); a=Vector((.17*q,.250,1.63)); s.tube('pk',[tuple(a+Vector((-.23*q,.0,.155))),tuple(a+Vector((-.10*q,0,.085))),tuple(a),tuple(a+Vector((.09*q,0,-.085))),tuple(a+Vector((.16*q,0,-.215)))],[.003,.022,.032,.022,.003],'STEEL','spine_03',6)
    s.solid('BEARD','4a3a30'); s.solid('ROPE','8a7046'); s.solid('WOODB','8a6238'); s.solid('ORE','2f9a86'); s.tex['TNT']=np.ones((24,24,4)); knot(s,'l','upperarm_l',.55,.116)
    for e in('l','r'): pads(s,'IRON',e)
    s.tube('rope',[(.236*math.sin(t),.012-.232*math.cos(t),1.045+.008*math.sin(t*3)) for t in np.linspace(0,T,25)],.013,'ROPE','pelvis',5); s.tube('rope2',[(-q*.09,-.245,1.045),(-q*.10,-.275,.97),(-q*.085,-.270,.86)],[.012,.011,.014],'ROPE','pelvis',5)
    for m in('RAG','HAT','ROCK','ROCK2','FLESH','APR','ORE'): s.tex[m]=np.ones((160,160,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); ax=abs(X_); fr=Z<0; sk=M['SKIN']; V=-W; E=s.eye*K; f_=sk&fr&(Y>(s.mouth-.09)*K); cu='3fae96'
        for p,h in(('Legs','3e4248'),('Boots','2c221e'),('1','241c1a'),('2','241c1a')): c=coat(c,M,p,h,k)
        c=worn(c,P,M,k,k2)*1.12; c=flesh(c,P,M,k,k2,'b48468','44261e',veins=.32); arm=sm(.10,.21,X_*V)*sk*(Y>1.0)
        c=c*(1-.6*arm[...,None])+(rgb('8a4a40')*(.6+.6*k)[...,None])*.6*arm[...,None]; c=mix(c,'6a655c',.9*sm(.50,.56,noise3(P,20,91,2)+.16*(arm-.5))*sm(.05,.12,X_*V)*sk*(Y>1.12)) # 皮肉往石头里变的那一圈
        c=mix(c,'2a221e',.55*sm(.50,.64,noise3(P,11,92))*sk); c=sockets(c,P,M,s,'140c0c'); c=scar(c,X_,Y,sk&fr,-W*.02,1.20,-W*.12,1.06,.0045); c=scar(c,X_,Y,f_,-W*.022,E+.055,-W*.056,E-.055,.0030); c=stamp(c,X_,Y,sk&fr,k2,-W*.095,1.235,.070,turn=-10*W)
        fl=M['FLESH']; c=np.where(fl[...,None],rgb('7a1f1c')*(.55+.8*k)[...,None],c); c=mix(c,'c8503a',.6*sm(.60,.72,k2)*fl)
        rk=M['ROCK']|M['ROCK2']; g_=noise3(P,26,93,3); c=np.where(rk[...,None],(rgb('5c564e')+(rgb('a0978a')-rgb('5c564e'))*sm(.30,.70,g_)[...,None])*(.72+.42*np.clip(n[...,1]*.6+.5,0,1))[...,None],c); v_=sm(.022,.006,abs(noise3(P,15,94,2)-.5)); c=np.where(M['ROCK2'][...,None],c*np.array([.62,.60,.60]),c); c=mix(c,cu,.85*v_*rk); c=mix(c,'2c2824',.8*sm(.018,.006,abs(noise3(P,12,95,2)-.46))*rk)
        o_=M['ORE']; c=np.where(o_[...,None],(rgb('1f7a6c')+(rgb('74dcc0')-rgb('1f7a6c'))*k2[...,None])*(.8+.4*k)[...,None],c)
        h=M['HAT']; c=np.where(h[...,None],rgb('8c2f22')*(.70+.45*k)[...,None],c); c=mix(c,'8a7a60',.75*sm(.55,.66,noise3(P,24,96))*h); cr=sm(.0045,.0015,abs(X_-W*.03-.018*np.sin(Y*120)))*h*fr*(Y>(s.eye+.075)*K); c=mix(c,'120c0a',cr)
        ap=M['APR']; c=np.where(ap[...,None],rgb('6a4428')*(.62+.62*k)[...,None],c); c=mix(c,'2a1a12',.7*sm(.55,.70,k2)*ap); c=mix(c,'8a7a62',.5*sm(.70,.45,Y)*ap); c=stamp(c,X_,Y,ap,k2,.03,.72,.105,turn=12); a[ap&(Y<.475+.03*np.sin(X_*60)+.05*(k2-.5))]=0
        tn=M['TNT']; c=np.where(tn[...,None],rgb('b02a1e')*(.8+.35*k)[...,None],c); r=M['RAG']; c=np.where(r[...,None],rgb(RED)*(.68+.55*k)[...,None],c)
        a[M['LAMP']]=.75; return np.dstack([c,a])
    s.bake('raider_miner',{**SIZE,**BODY,'SKIN':500,'CLOTH':400,'HAT':170,'ROCK':150,'ROCK2':120,'FLESH':80,'APR':210,'TNT':24,'ORE':48,'BEARD':8,'ROPE':8,'WOODB':8,'LAMP':12,'RAG':70},paint,fingers=True)
def crane(s,d): # 把脖子抻长：头连着头上的东西整个挪 d，头的关节一起挪；原来的脖子剪断，露出的口子由另做的长脖子盖住
    d=Vector(d)
    for o in s.obs:
        i=o.vertex_groups.get('Head')
        if not i: continue
        W=[sum(g.weight for g in v.groups if g.group==i.index) for v in o.data.vertices]; b=bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table(); on=[w>.5 for w in W]
        for v in b.verts: v.co+=d*on[v.index]
        bmesh.ops.delete(b,geom=[f for f in b.faces if len({on[v.index] for v in f.verts})>1],context='FACES'); b.to_mesh(o.data); b.free()
    s.lift['Head']=d; s.lift['neck_01']=Vector((0,0,.02)); s.eye+=d.z; s.mouth+=d.z
def raider_logger(): # 木料堆的头目：秃鹫一样的伐木疯子。又瘦又高，脖子抻得老长，拿铁箍一圈圈箍着，后颈的骨节顶破了皮，旁边鼓着一个大脖子瘤；头上扣着一只捕兽夹当王冠，夹子里垒着鸟窝，蹲着一只活乌鸦；嘴唇割没了，镶着一口锯齿；光着排骨似的上身，肩上一圈乌鸦毛，腰里倒挂着死乌鸦，后背和肩头扎着烂木刺。手里是长柄链锯，见 ../raiders.py 的 raid_saw
    s=gang('Male',('Legs','Feet'),{'Feet':.085,'Legs':.9}); s.lift={}; s.curl=.85; q=s.side; s.head(gape=24,hollow=1.5,ratio=.22,keep=lambda c:c.z>.93); brow(s,1.25); s.bighead(1.10); s.solid('TOOTH','c8ccd0'); R_=np.random.RandomState(9); E,Mo=s.eye,s.mouth; Z_=lambda x,y,z:Vector((x,y,z))
    for v in s.face.data.vertices: # 鼻子又尖又弯，像鸟嘴
        c=v.co; k_=math.exp(-(c.x/.016)**2-((c.z-(Mo+.040))/.020)**2)*(c.y<-.08); c.y-=.030*k_; c.z-=.014*k_
    thick(s,{'pelvis':.92,'spine_01':.80,'spine_02':.86,'spine_03':.98,'neck_01':.80,'clavicle':1.05,'upperarm':.86,'lowerarm':.96,'hand':1.30,'thigh':.90,'calf':.92,'foot':1.10},lambda X,Yy,Q:(0,.034*math.exp(-((Q-1.10)/.10)**2-(X/.15)**2)*(Yy<.0)+.030*math.exp(-((Q-1.46)/.09)**2-(X/.16)**2)*(Yy>.05),0))
    # 头上扣着一只捕兽夹当王冠：铁圈卡在额头上，尖牙朝天，两头的弹簧支出来像犄角，一截断链子耷拉在脸边。夹子里垒着鸟窝，蹲着一只活乌鸦。
    cy=.012; cr=lambda t,r=1.,h=0.:(.112*r*math.sin(t),cy-.134*r*math.cos(t),E+.062+h+.012*math.cos(t)*-1)
    s.tube('trap',[cr(t) for t in np.linspace(0,T,17)],.0150,'WIRE','Head',4); s.tube('trap2',[cr(t,1.02,.020) for t in np.linspace(0,T,17)],.0070,'STEEL','Head',3)
    for i in range(12): t=(i+.5)*T/12; h=(.120,.080)[i%2]; s.tube(f'tk{i}',[cr(t,1.02,.010),cr(t,1.10,h*.55),cr(t,1.13,h)],[.022,.014,.001],'STEEL','Head',4)
    for g in(-1,1):
        s.tube(f'spr{g}',[(g*.105,cy,E+.062),(g*.165,cy,E+.080),(g*.225,cy-.004,E+.118),(g*.262,cy-.006,E+.168)],[.024,.020,.018,.012],'WIRE','Head',5); s.tube(f'spb{g}',[(g*.150,cy-.028,E+.074),(g*.150,cy+.028,E+.074)],.020,'BRASS','Head',6)
        for i in range(3): x_=.176+.024*i; s.tube(f'co{g}{i}',[(g*(x_-.006),cy-.002,E+.086+.017*i*1.1),(g*(x_+.004),cy-.002,E+.092+.017*i*1.1)],.027,'STEEL','Head',6)
    s.tube('chn',[(q*.262,cy-.006,E+.160-.021*i) for i in range(12)],[.0105 if i%2 else .006 for i in range(12)],'WIRE','Head',4)
    for i in range(18): # 鸟窝：一圈乱树枝
        t=i*2.4; r=.80+.14*R_.rand(); z_=.062+.052*R_.rand(); d=.55+.35*R_.rand(); p0,p1=Z_(*cr(t,r,z_)),Z_(*cr(t+d,r+.10*R_.rand(),z_+.03*(R_.rand()-.3))); u=(p1-p0).normalized(); s.tube(f'nw{i}',[tuple(p0-u*.02),tuple(p1+u*(.02+.035*R_.rand()))],[.0065,.0035],'WOOD','Head',3)
    dome(s,'nest',(0,cy,E+.050),(.106,.126),.070,'NEST',nu=10,nv=2)
    # 乌鸦：侧着身子蹲在窝里，歪头往前看，翅膀半张，尾巴翘在后面。
    c0=Z_(0,.020,E+.185); f=Z_(q*.22,-1,0).normalized(); sd=f.cross(Z_(0,0,1)); K_=lambda a,b_,c_:tuple(c0+f*a+sd*b_+Z_(0,0,c_))
    s.tube('cwb',[K_(-.105,0,-.020),K_(-.060,0,-.012),K_(0,0,.0),K_(.052,0,.036),K_(.078,0,.080)],[.014,.044,.056,.045,.026],'CROW','Head',7); s.tube('cwh',[K_(.060,.004,.076),K_(.088,.008,.104),K_(.122,.012,.106)],[.026,.036,.018],'CROW','Head',7)
    s.tube('cwk',[K_(.116,.012,.106),K_(.150,.016,.102),K_(.186,.020,.080)],[.017,.012,.001],'BONE','Head',5)
    for g in(-1,1): ball(s,f'cwe{g}',K_(.102,.010+g*.031,.114),(.0085,)*3,'CEYE','Head',5,4); s.add(f'cww{g}',s.grid(lambda u,v,g=g:K_(.030-.175*u-.03*v,g*(.048+.085*v*(1-.35*u)),.030+.050*v-.050*u),3,2),'CROW','Head'); s.tube(f'cwl{g}',[K_(.004,g*.022,-.040),K_(.010,g*.026,-.085)],.0065,'BONE','Head',3)
    s.add('cwt',s.grid(lambda u,v:K_(-.085-.115*v,(u-.5)*(.045+.060*v),-.006+.030*v),3,2),'CROW','Head'); s.solid('CEYE','ffb020')
    # 稀稀拉拉几绺油头发，从两边耷拉到肩上。
    for g in(-1,1):
        for i in range(3): a=.75+.50*i; x0,y0=g*.088*math.sin(a+.35),.030+.085*math.cos(math.pi-a*1.35)*-1; L=.07+.10*R_.rand(); s.tube(f'hr{g}{i}',[(x0*.90,y0,E+.040),(x0*1.20,y0*1.05,E-.010),(x0*1.26+g*.006,y0*1.05,E-.010-L*.5),(x0*1.16,y0*1.05-.012,E-.010-L)],[.007,.010,.007,.001],'HAIRS','Head',3)
    for i in range(5): x0=(i-2)*.036; L=.08+.10*R_.rand(); s.tube(f'hb{i}',[(x0*.9,.112-x0*x0*4,E+.030),(x0*1.1,.136-x0*x0*4,E-.020),(x0*1.15,.128-x0*x0*4,E-.03-L*.5),(x0*1.1,.110-x0*x0*4,E-.03-L)],[.010,.014,.010,.001],'HAIRS','Head',3)
    # 嘴边一圈割开的烂肉，上下两排锯齿；鼻子上穿一只链环；一只眼瞪得突出来。
    m_=Mo-.016; s.tube('lip',[(.037*math.sin(t),-.128-.016*max(0,1-abs(math.sin(t))**2),m_+.031*math.cos(t)) for t in np.linspace(0,T,15)],.0085,'GUMS','Head',5)
    for up in(1,-1):
        for i in range(7): t=(i-3)/3.6; p=Z_(.034*t,-.140+.016*t*t,m_+up*(.028-.012*t*t)); s.tube(f'fg{up}{i}',[tuple(p),tuple(p+Z_(0,-.004,-up*(.024 if i%2 else .017)))],[.0068,.0008],'TOOTH','Head',4)
    s.tube('nose',[(.017*math.sin(t),-.152-.010*math.cos(t+math.pi),Mo+.020+.016*math.cos(t)) for t in np.linspace(0,T,11)],.0042,'BRASS','Head',4)
    ball(s,'bug',(W_:=-q*.034,-.128,E+.004),(.024,.023,.023),'BADEYE','Head',10,7); s.tube('buglid',[(W_+.025*math.cos(t),-.137-.003*abs(math.sin(t)),E+.004+.022*math.sin(t)) for t in np.linspace(0,T,11)],.0058,'GUMS','Head',4)
    # 一条舌头耷拉在嘴外头，长得不像话；口水拉成丝。
    s.tube('ton',[(0,-.095,m_-.018),(.002,-.142,m_-.026),(.008*q,-.158,m_-.062),(.014*q,-.150,m_-.112),(.018*q,-.153,m_-.150)],[.014,.017,.019,.016,.004],'TONG','Head',6)
    for i,(x_,L) in enumerate(((-.022,.085),(.026,.120))): s.tube(f'dr{i}',[(x_,-.140,m_-.028),(x_,-.150,m_-.028-L*.5),(x_,-.149,m_-.028-L*.9),(x_,-.149,m_-.028-L)],[.0055,.0026,.0056,.001],'DROOL','Head',4)
    for g in(-1,1): # 腮帮子上铆着链条，一直扯到耳朵后面
        way=[Z_(g*.040,-.124,m_+.002).lerp(Z_(g*.104,.010,m_+.066),t)+Z_(g*.016,-.012,0)*math.sin(math.pi*t) for t in np.linspace(0,1,7)]
        s.tube(f'ck{g}',[tuple(p) for p in way],[.0095 if i%2 else .006 for i in range(7)],'WIRE','Head',4); s.tube(f'cs{g}',[tuple(way[0]+Z_(0,.012,0)),tuple(way[0]-Z_(0,.010,0))],.011,'STEEL','Head',6)
    D=Vector((0,-.120,.310)); crane(s,D); E,Mo=s.eye,s.mouth
    # 脖子：一根细长的管子，先往前探再抬起来，喉结突出，后颈骨节顶着皮。
    P0,P1,P2,P3=Z_(0,.022,1.490),Z_(0,.020,1.660),Z_(0,-.115,1.690),Z_(0,D.y+.014,E-.070); nk=lambda t:P0*(1-t)**3+P1*3*t*(1-t)**2+P2*3*t*t*(1-t)+P3*t**3; nd=lambda t:(nk(min(1,t+.02))-nk(max(0,t-.02))).normalized()
    def on(t,a,r): d=nd(t); f=Z_(0,-1,0); f=(f-d*f.dot(d)).normalized(); x=Z_(1,0,0); return nk(t)+(f*math.cos(a)+x*math.sin(a))*r
    rad=lambda t:.050-.011*math.sin(math.pi*min(1,t*1.05))+.055*max(0,1-t*4.5)**1.6+.010*max(0,t-.85)/.15
    def neck(u,v): a=u*T; g=abs((a+math.pi)%T-math.pi); r=rad(v)*(1+.05*math.cos(a*4))+.016*math.exp(-(g/.38)**2-((v-.60)/.07)**2)+.007*math.exp(-((g-1.05)/.22)**2)*math.sin(math.pi*v); return tuple(on(v,a,r))
    o=s.add('neck',s.grid(neck,14,14),'NECK',None); G_={b:o.vertex_groups.new(name=b) for b in('spine_03','neck_01','Head')}
    def hold(o,ts):
        for i,t in ts: a,b=float(sm(.02,.26,t)),float(sm(.72,.98,t)); G_=[o.vertex_groups.get(b_) or o.vertex_groups.new(name=b_) for b_ in('spine_03','neck_01','Head')]; [g.add([i],w_,'REPLACE') for g,w_ in zip(G_,((1-a),a*(1-b),a*b))]
    hold(o,[(v.index,(v.index%15)/14) for v in o.data.vertices])
    def ring_(n,t,r,w,m,lean=0.): o=s.tube(n,[tuple(on(t+lean*math.cos(a),a,rad(t)+r)) for a in np.linspace(0,T,15)],w,m,None,5); hold(o,[(v.index,t) for v in o.data.vertices])
    for i,(t,w,m) in enumerate(((.20,.0125,'IRON'),(.275,.0110,'BRASS'),(.345,.0125,'IRON'),(.735,.0115,'IRON'),(.80,.0100,'BRASS'))): ring_(f'nr{i}',t,.006,w,m,.012*(-1)**i)
    for i in range(6): a=i*T/6+.5; t=.275; o=s.tube(f'ns{i}',[tuple(on(t,a,rad(t)+.004)),tuple(on(t,a,rad(t)+.060))],[.011,.001],'STEEL',None,5); hold(o,[(v.index,t) for v in o.data.vertices])
    for i in range(8): t=.16+.095*i; r=rad(t); o=s.tube(f'vt{i}',[tuple(on(t-.02,math.pi,r-.010)),tuple(on(t,math.pi,r+.016)),tuple(on(t-.035,math.pi,r+.034+.012*(i%2)))],[.022,.015,.002],'BONE',None,5); hold(o,[(v.index,t) for v in o.data.vertices])
    for i,(t,a,o_,r) in enumerate(((.47,-1.25*q,.018,.042),(.40,-.95*q,.012,.026),(.56,-1.55*q,.012,.024),(.52,-.75*q,.006,.015),(.66,1.3*q,.004,.014),(.44,1.6*q,.004,.017))): o=ball(s,f'gt{i}',tuple(on(t,a,rad(t)+o_)),(r,r,r*1.12),'BOIL',None,9 if r>.03 else 7,6 if r>.03 else 4); hold(o,[(v.index,t) for v in o.data.vertices])
    # 肩上一圈乌鸦毛，前面敞着，后面炸开；
    k_=0
    for row,(n_,z_,L0,ou) in enumerate(((17,1.500,.27,.55),(15,1.530,.22,1.0),(11,1.555,.17,1.7))):
        for i in range(n_):
            a=.62+(T-1.24)*(i+.5*(row%2)*.8)/(n_-1); x,y=math.sin(a),-math.cos(a); b=Z_(x*(.150-.020*row),.015+y*(.115-.012*row),z_-.030*abs(x)**2+.012*(y>0)); L=L0*(.80+.45*R_.rand())*(1.18 if y>.3 else 1.); d=Z_(x*.95,y*.85,-.62+.42*ou*(.5+.5*max(0,y))+.25*R_.rand()-.1).normalized(); side=d.cross(Z_(0,0,1)).normalized(); w=.040*(.8+.4*R_.rand()); up=side.cross(d)
            P_=[b,b+d*L*.40+up*.022,b+d*L*.78+up*.014,b+d*L-Z_(0,0,.030)]; vs=[]; 
            for p,k2_ in zip(P_,(.55,1.,.80,.06)): vs+=[tuple(p-side*w*k2_),tuple(p+up*.008*k2_),tuple(p+side*w*k2_)]
            fs=[(3*j+h,3*j+h+1,3*j+h+4,3*j+h+3) for j in range(3) for h in range(2)]; me=bpy.data.meshes.new('fe'); me.from_pydata(vs,[],fs+[f[::-1] for f in fs] if False else fs); u_=me.uv_layers.new(name='UVMap')
            for l in me.loops: u_.data[l.index].uv=(.02+.96*((l.vertex_index%3)/2),(l.vertex_index//3)/3)
            me.update(); o=s.add(f'fe{k_}',me,'FEAT',None,False); g3=o.vertex_groups.new(name='spine_03'); gc=o.vertex_groups.new(name='clavicle_l' if x*q>0 else 'clavicle_r'); t=.6*float(sm(.35,.9,abs(x))); g3.add(range(12),1-t,'REPLACE'); gc.add(range(12),t,'REPLACE'); k_+=1
    # 链锯链子当背带，交叉勒在排骨上；一只银哨子挂在胸前。
    for g in(-1,1): way=hug(s,[(g*.115,-.10,1.44),(g*.030,-.25,1.30),(-g*.120,-.18,1.06)],.006,7); s.tube(f'sl{g}',way,[.0115 if i%2 else .007 for i in range(len(way))],'WIRE','spine_02',4)
    s.tube('whs',[(-.035,-.135,1.44),(-.012,-.175,1.36),(0,-.180,1.31)],.0035,'RED2','spine_03',3); ball(s,'wh',(0,-.186,1.290),(.022,.016,.022),'STEEL','spine_03',8,5); s.box('wh2',(.022,-.186,1.302),(.020,.009,.009),'STEEL','spine_03',bevel=.1)
    # 扎在肉里的烂木刺：左肩一大把，后背几根，肋下一根。
    a=s.J('upperarm_l'); w=1 if a.x>0 else -1
    for i,(o_,d,l,r,b) in enumerate(((Z_(w*.030,-.020,.030),Z_(w*.75,-.25,.75),.30,.026,'upperarm_l'),(Z_(w*.045,.030,.010),Z_(w*.95,.25,.45),.24,.022,'upperarm_l'),(Z_(w*.020,-.055,.0),Z_(w*.55,-.75,.45),.20,.018,'upperarm_l'),(Z_(w*.055,-.010,-.045),Z_(w*1.,-.15,.10),.17,.017,'upperarm_l'),(Z_(w*.010,.050,.030),Z_(w*.35,.55,.80),.25,.020,'upperarm_l'))):
        d.normalize(); p=a+o_; s.tube(f'sp{i}',[tuple(p),tuple(p+d*l*.5+Z_(0,.006,0)),tuple(p+d*l)],[r,r*.72,.001],'WOOD','clavicle_l',5); s.tube(f'sr{i}',[tuple(p+d*.030),tuple(p+d*.048)],[r*1.55,r*1.05],'BOIL','clavicle_l',6)
    for i,(x_,z_,l) in enumerate(((.085*q,1.34,.24),(-.060*q,1.25,.19),(-.105*q,1.40,.21))): p=Vector(hug(s,[(x_,.40,z_),(x_,.40,z_)],-.012,1)[0]); d=Z_(x_*1.5,.8,.55).normalized(); s.tube(f'bp{i}',[tuple(p),tuple(p+d*l*.5),tuple(p+d*l)],[.022,.016,.001],'WOOD','spine_03',5); s.tube(f'br{i}',[tuple(p+d*.010),tuple(p+d*.026)],[.034,.022],'BOIL','spine_03',6)
    # 右肩扣着一截树墩切片，喷了橙叉，钉着道钉。
    a=s.J('upperarm_r'); w=1 if a.x>0 else -1; N=Z_(w*.72,-.22,.66).normalized(); c=a+N*.075; s.tube('stump',[tuple(c-N*.018),tuple(c+N*.040)],[.124,.118],'WOOD','clavicle_r',11); plate(s,'slice',tuple(c+N*.040),.112,11,tuple(N),'SLICE','clavicle_r',dome=.004)
    u_=N.cross(Z_(0,1,0)).normalized(); v_=N.cross(u_)
    for i in range(5): t=i*T/5+.3; p=c+N*.030+(u_*math.cos(t)+v_*math.sin(t))*.085; d=(N+(u_*math.cos(t)+v_*math.sin(t))*.55).normalized(); s.tube(f'sk{i}',[tuple(p),tuple(p+d*(.12+.03*(i%2)))],[.014,.001],'WIRE','clavicle_r',5)
    # 腰上一圈粗绳，倒挂两只死乌鸦。
    bl=hug(s,[(.4*math.sin(t),.02-.4*math.cos(t),1.000) for t in np.linspace(0,T,15)],.008,1); s.tube('belt',bl,.020,'ROPE','pelvis',5)
    for i,(x_,y_,L) in enumerate(((q*.125,-.115,1.),(-q*.165,-.02,1.05))):
        b=Z_(x_,y_,.985); o_=Z_(x_,y_-.02,0).normalized()*.022; f=lambda z,k=1.:tuple(b+o_*k+Z_(0,0,-z*L)); s.tube(f'cl{i}',[f(0,0),f(.045,.5)],[.004,.006],'BRASS','pelvis',3); s.tube(f'cb{i}',[f(.035,.6),f(.085,1.3),f(.160,1.5),f(.215,1.0)],[.010,.040,.044,.020],'CROW','pelvis',7); s.tube(f'ch{i}',[f(.205,1.),f(.235,1.2),f(.262,1.4)],[.020,.027,.012],'CROW','pelvis',6); s.tube(f'ck_{i}',[f(.248,1.9),f(.290,3.1)],[.011,.001],'BONE','pelvis',4)
        t_=o_.cross(Z_(0,0,1)).normalized()
        for g in(-1,1): wg=lambda u,v,g=g:tuple(Vector(f(.075+.05*u,1.2))+t_*g*(.030+.085*u)+Z_(0,0,-(.20-.05*u)*L*v+.03*u)); s.add(f'cw{i}{g}',s.grid(wg,2,2),'CROW','pelvis')
    # 破格子衬衫系在腰后，撕成一条条；小腿绑着爬树的铁钩。
    skirt(s,'shirt',1.02,.50,(.165,.140),(.235,.225),'PLAID',22,6,flare=.7,cy=.018,ruff=.012); o=s.obs[-1]; b=bmesh.new(); b.from_mesh(o.data); bmesh.ops.delete(b,geom=[f_ for f_ in b.faces if f_.calc_center_median().y<-.055],context='FACES'); b.to_mesh(o.data); b.free()
    for e in('l','r'):
        c=s.J('calf_'+e); f=s.J('foot_'+e); w=1 if c.x>0 else -1; [s.tube(f'gs{e}{i}',[(lambda p:(p.x+.066*math.sin(t),p.y+.010-.074*math.cos(t),p.z))(c.lerp(f,k)) for t in np.linspace(0,T,11)],.010,'BLACK','calf_'+e,4) for i,k in enumerate((.30,.62))]
        p0,p1=c.lerp(f,.22)+Z_(-w*.070,0,0),c.lerp(f,1.02)+Z_(-w*.060,.0,-.02); s.tube('gf'+e,[tuple(p0),tuple(p1),tuple(p1+Z_(-w*.045,-.01,-.055))],[.012,.014,.001],'WIRE','calf_'+e,5)
        p=s.J('calf_'+e); s.tube('kn'+e,[(p.x,p.y-.060,p.z+.02),(p.x,p.y-.080,p.z+.025),(p.x+w*.01,p.y-.180,p.z+.06)],[.040,.030,.001],'WOOD','calf_'+e,6)
    for i,r in enumerate((.20,.34)): g=along(s,'lowerarm_l','hand_l'); s.tube(f'cu{i}',[g(r+.10*t/T,.050*math.cos(t),.050*math.sin(t)) for t in np.linspace(0,T*2,17)],.0085,'WIRE','lowerarm_l',3)
    knot(s,'r','lowerarm_r',.75,.064); bone(s); s.solid('HAIRS','2a2622'); s.solid('ROPE','8a7046'); s.solid('DROOL','b9c25a')
    for m in('RAG','NECK','NEST','BOIL','GUMS','TONG','FEAT','WOOD','SLICE','CROW','PLAID','WIRE','BADEYE'): s.tex[m]=np.ones((160,160,4))
    n=128; vv,uu=np.mgrid[0:n,0:n]/(n-1.)-.5; rr=np.hypot(uu,vv); hk=noise3(np.dstack([uu,vv,uu*0]),7,72)
    aa=np.arctan2(vv,uu); c_=rgb('c8985c')*(.85+.25*hk)[...,None]; c_=mix(c_,'7a4c28',.7*sm(.3,.8,np.sin((rr+.02*np.sin(aa*3))*T/.045))); c_=mix(c_,'3a2416',.9*((abs(np.sin(aa*2.5+1))<.05)&(rr>.12))); c_=mix(c_,'f0641e',.95*((np.minimum(abs(uu-vv),abs(uu+vv))<.055)&(rr<.40)&(hk<.66))); s.tex['SLICE']=np.dstack([c_,np.ones((n,n))])
    fv,fu=np.mgrid[0:96,0:96]/95.; q_=.62+.5*np.abs(np.sin((fv*9+np.abs(fu-.5)*7)*math.pi)); c_=rgb('14171f')*q_[...,None]; c_=mix(c_,'34506a',.45*sm(.35,.15,np.abs(fu-.30))*sm(.9,.3,np.abs(fv-.5)*2)); c_=mix(c_,'5c5c5a',.7*(np.abs(fu-.5)<.035)); s.tex['FEAT']=np.dstack([c_,np.ones((96,96))])
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); fr=Z<0; ax=abs(X_); M['SKIN']=M['SKIN']|M['NECK']; M['EYES']=M['EYES']; sk=M['SKIN']; nk_=M['NECK']; c=np.where(nk_[...,None],rgb('8a6a5a'),c); Ey=E*K; f=sk&~nk_&(Z<D.y*K)&(Y>(Mo-.09)*K)
        for p,h in(('Legs','34363e'),('Boots','2a211c'),('1','2a201c'),('2','2a201c')): c=coat(c,M,p,h,k)
        c=mix(c,'4a1210',.7*sm(.55,.62,noise3(P,11,84))*M['Legs']*(Y>.40)); c=worn(c,P,M,k,k2)*1.10
        c=flesh(c,P,M,k,k2,'b8a68c','51423a',raw='9a3a30',vein='4a4a72',veins=.55,seed=21); c=ribs(c,P,sk&~nk_&(Y<1.30),.96,1.27); c=mix(c,'14100e',.80*sm(.57,.64,noise3(P,9,87))*sk*(Y<1.30)) # 灰白的皮，青筋，糊着一片片松焦油
        bk=sk&(Y<1.32)&(abs(noise3(P,14,88,2)-.52)<.012); c=mix(c,'5a1a14',.85*bk) # 树皮一样的裂口
        c=mix(c,'8a2a22',.60*sm(.58,.70,noise3(P,18,86))*sk); sc=(sk&~nk_)*sm(Ey-.02,Ey+.055,Y); c=mix(c,'6a4a40',.45*sc); so=noise3(P,26,89); c=mix(c,'c8b450',.8*sm(.57,.60,so)*sc); c=mix(c,'7a1a14',.95*sm(.60,.635,so)*sc); rb=sm(.55,.62,noise3(P*np.array([1.,.12,1.]),46,95,1)); c=mix(c,'7a100c',.95*rb*(sk&~nk_)*sm(Ey-.055,Ey+.02,Y+.03*(k-.5))*(Y>Ey-.07)) # 夹子咬出来的血一道道往下淌
        dn=np.stack([P[...,0],P[...,1]],-1); c=sockets(c,P,M,s,'240e12',.036,.014)
        # 脸上三道橙漆，是伐木时画在树上的记号。
        for x0 in(-.040,0.,.040): c=mix(c,'f0641e',.92*((abs(X_-x0*K-.004*np.sin(Y*90))<.0068)&(Y>Ey-.060)&(Y<Ey+.072-.3*abs(x0))&f&((abs(x0)>.01)|(Y>Ey+.010)|True))*sm(.25,.42,k2)); c=mix(c,'f0641e',.8*((abs(X_-x0*K)<.0032)&(Y<Ey-.055)&(Y>Ey-.085-.02*(x0>0))&f))
        d=np.hypot(X_/1.2,Y-(Mo-.018)*K); c=mix(c,'8a1c16',.85*sm(.050,.034,d)*f)
        t=(Y-1.50*K)/((E-.07-1.50)*K); c=mix(c,'7a3a38',.45*nk_*sm(.55,.72,k)); [None for _ in()]; g=abs(((np.arctan2(X_,-(Z+.05))))); c=mix(c,'5a1a1a',.75*nk_*sm(.006,.002,abs(noise3(P,30,90,2)-.5)*.4)); c=mix(c,'4a1410',.7*nk_*np.max([sm(.016,.006,abs(t-x)) for x in(.24,.31,.38,.70,.84)],0)) # 铁箍勒出来的淤血
        c=stamp(c,X_,Y,sk&fr&(Y<1.36),k2,q*.02,1.13,.085,turn=12*q); c=scar(c,X_,Y,sk&fr&(Y<1.36),-q*.10,1.20,-q*.02,.98,.0055,'c23a30'); hd=sk&(ax>.52); c=mix(c,'3a0c0a',.8*hd*sm(.32,.58,k))
        b=M['BOIL']; ny=np.clip(-n[...,2]*.6+abs(n[...,0])*.7,0,1); c=np.where(b[...,None],rgb('a84a40')*(.72+.45*k)[...,None],c); c=mix(c,'5a2448',.7*sm(.030,.010,abs(noise3(P,24,64,2)-.5))*b); c=mix(c,'d8cc6a',.85*sm(.74,.92,ny)*b)
        by=M['BADEYE']; dd=np.hypot(X_-(-q*.033*K),Y-(E+.003)*K); c=np.where(by[...,None],rgb('ece2bc')*(.82+.25*k)[...,None],c); c=mix(c,'b0281e',.8*sm(.030,.010,abs(noise3(P,34,65,2)-.5))*sm(.006,.016,dd)*by); c=mix(c,'0c0606',sm(.0062,.0046,dd)*by*(Z<D.y*K))
        gm=M['GUMS']; c=np.where(gm[...,None],rgb('8a2420')*(.65+.7*k2)[...,None],c); tg=M['TONG']; c=np.where(tg[...,None],rgb('a03a48')*(.65+.6*k2)[...,None],c); c=mix(c,'5a1a34',.7*sm(.030,.010,abs(noise3(P,30,66,2)-.5))*tg)
        w_=M['WOOD']|M['NEST']; gr=.70+.5*noise3(P*np.array([3.,.5,3.]),26,92,2); c=np.where(w_[...,None],rgb('8a6238')*gr[...,None],c); c=mix(c,'2a1a12',.7*sm(.55,.66,k2)*w_)
        cw=M['CROW']; c=np.where(cw[...,None],rgb('20242e')*(.6+.9*noise3(P*np.array([1.,.4,1.]),70,93,1))[...,None],c); c=mix(c,'6a1210',.85*sm(.58,.64,noise3(P,22,94))*cw)
        pl=M['PLAID']; u=np.arctan2(X_,Z)*.20; A=(u/.060)%1<.5; B=(Y/.060)%1<.5; pc=np.where((A&B)[...,None],rgb('b4261e'),np.where((A|B)[...,None],rgb('5a1a18'),rgb('1c1a1c'))); c=np.where(pl[...,None],pc*(.62+.6*k)[...,None],c); c=mix(c,'5a4a34',.55*sm(.80,.50,Y+.1*(k-.5))*pl); a[pl&(Y<.62+.15*np.sin(u*62)+.12*(k2-.5))]=0
        r=M['RAG']; c=np.where(r[...,None],rgb(RED)*(.68+.55*k)[...,None],c); wr=M['WIRE']; c=np.where(wr[...,None],rgb('77706a')*(.6+.7*k)[...,None],c); c=mix(c,'8a3a1a',.8*sm(.50,.62,k2)*wr); return np.dstack([c,a])
    s.bake('raider_logger',{**SIZE,**BODY,'SKIN':540,'CLOTH':360,'NECK':190,'NEST':60,'CEYE':8,'BOIL':90,'GUMS':40,'TONG':40,'FEAT':90,'WOOD':80,'SLICE':100,'CROW':90,'PLAID':170,'WIRE':60,'BADEYE':64,'BONE':8,'HAIRS':8,'ROPE':8,'DROOL':8,'RAG':70},paint,fingers=True)
if __name__=='__main__':
    for n in sys.argv[1:]: globals()[n]()
