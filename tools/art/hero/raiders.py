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
def raider_blade(): # 砍刀手：光着膀子的壮汉，剃光两边只留一条黑发辫，脸上按着红手印，张嘴一口铁牙；左肩摞着三块路牌，车链缠到拳头
    s=gang('Male',('Legs','Feet','Belt'),{'Belt':.16,'Feet':.085,'Legs':.9}); s.curl=.7; q=s.side; s.head(gape=15,hollow=.55,ratio=.40,keep=lambda c:c.z>.93); brow(s); s.bighead(1.10); s.solid('TOOTH','c8ccd0'); z=s.eye-.062
    thick(s,{'pelvis':1.10,'spine_01':1.20,'spine_02':1.26,'spine_03':1.28,'neck_01':1.42,'clavicle':1.25,'upperarm':1.52,'lowerarm':1.42,'hand':1.20,'thigh':1.18,'calf':1.12},lambda X,Yy,Q:(0,0,.030*math.exp(-((Q-1.53)/.05)**2)*(.05<abs(X)<.16)))
    # 中间一条头发往后扎成一根粗辫子。
    for i,t in enumerate(np.linspace(.35,2.2,9)): p=lambda R:(0,.020-R*.150*math.cos(t+.35),s.eye+.050+R*.125*math.sin(t+.35)); s.tube(f'mo{i}',[p(.74),p(1.12),p(1.34-.02*abs(i-3))],[.030,.026,.004],'BLACK','Head',5)
    br=[(0,.150,s.eye+.060),(0,.205,s.eye+.020),(.012,.215,s.eye-.060),(-.008,.205,s.eye-.140),(.010,.195,s.eye-.220),(0,.190,s.eye-.290)]; s.tube('braid',br,[.030,.034,.026,.030,.022,.004],'BLACK','Head',7); s.tube('tie',[br[2],tuple(Vector(br[2]).lerp(Vector(br[3]),.35))],.035,'RAG','Head',7); s.tube('tie2',[br[4],tuple(Vector(br[4]).lerp(Vector(br[5]),.3))],.028,'RAG','Head',7)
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
    s.tex['RAG']=np.ones((128,128,4))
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
        c=mix(c,'6a4a34',.45*sm(.55,.68,k)*sk*(Y<1.15)); r=M['RAG']; c=np.where(r[...,None],rgb(RED)*(.68+.55*k)[...,None],c); c=mix(c,'5a1210',.5*sm(.55,.70,k2)*r); return np.dstack([c,a])
    s.bake('raider_blade',{**SIZE,**BODY,'CLOTH':420,'STOP':180,'WARN':120,'LIMIT':96},paint,fingers=True)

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
def raider_shield(): # 盾牌手：正常人，壮实。矿工帽压得低低的，红布蒙着嘴，护目镜推在眼前；胸口和肩膀绑着割开的轮胎，小腿是铁皮护胫。盾是另做的，见 ../raiders.py 的 raid_door
    s=gang('Male',('Arms','Body','Legs','Feet'),{'Bracer':.10,'Arms':.13,'Belt':.16,'Body':.34,'Feet':.085,'Legs':.8}); s.curl=.95; q=s.side; s.head(gape=0,hollow=.4,ratio=.34); brow(s,.8); s.bighead(1.10)
    thick(s,{'pelvis':1.16,'spine_01':1.22,'spine_02':1.24,'spine_03':1.26,'neck_01':1.30,'clavicle':1.20,'upperarm':1.36,'lowerarm':1.32,'hand':1.18,'thigh':1.20,'calf':1.14})
    s.at=Vector((0,0,s.eye-.062)); hardhat(s,"HAT"); wrap(s,.030,-.095,R=(.106,.142))
    # 护目镜：两片圆镜片，皮带绕到脑后。
    for w in(-1,1):
        c=Vector((w*.038,-.138,s.eye+.004)); s.tube(f'gog{w}',[tuple(c+Vector((0,.022,0))),tuple(c),tuple(c+Vector((w*.003,-.012,0)))],[.032,.034,.030],'BLACK','Head',10); s.tube(f'len{w}',[tuple(c+Vector((w*.002,-.008,0))),tuple(c+Vector((w*.003,-.016,0)))],[.027,.022],'LENS','Head',10)
    s.tube('gb',[(.012,-.146,s.eye+.006),(-.012,-.146,s.eye+.006)],.008,'STEEL','Head',5); s.tube('gs',[(.128*math.sin(t),.012-.140*math.cos(t),s.eye+.006) for t in np.linspace(.45,T-.45,15)],.011,'BLACK','Head',4); s.solid('LENS','e88a2a')
    # 胸口三圈割开的轮胎，一圈压一圈；两边肩膀各扣半只小轮胎。
    for i,(zz,rx,ry) in enumerate(((1.395,.222,.176),(1.285,.212,.172),(1.175,.200,.166))): s.tube(f'tire{i}',[(rx*math.sin(t),.022-ry*math.cos(t),zz+.012*math.cos(t)) for t in np.linspace(0,T,25)],[.056]*25,'TIRE','spine_03' if i==0 else 'spine_02' if i==1 else 'spine_01',8)
    for e in('l','r'):
        a=s.J('upperarm_'+e); w=1 if a.x>0 else -1
        for j,(R0,rr,off) in enumerate(((.125,.050,.030),(.112,.044,.110))): s.tube(f'sh{e}{j}',[(a.x+w*(off+.02*math.cos(t)),a.y-R0*math.cos(t),a.z-.030*j+R0*.92*math.sin(t)) for t in np.linspace(-.45,math.pi+.45,13)],[rr*.55]+[rr]*11+[rr*.55],'TIRE','upperarm_'+e if j else 'clavicle_'+e,7)
        c=s.J('calf_'+e); f=s.J('foot_'+e); s.add('shin'+e,s.grid(lambda u,v,c=c,f=f:((lambda p,t:(p.x+.078*math.sin(t),p.y-.012-.092*math.cos(t),p.z))(c.lerp(f,-.10+.86*v),(u-.5)*2.3)),6,4),'SHIN','calf_'+e); s.tube('ss'+e,[(c.x+.086*math.sin(t),c.y-.006-.088*math.cos(t),c.z-.13) for t in np.linspace(0,T,11)],.010,'BLACK','calf_'+e,4)
    # 安全带斜勒着轮胎，腰上别一把扳手和一卷绳子。
    s.tube('belt1',hug(s,[(q*.130,-.10,1.500),(q*.020,-.222,1.300),(-q*.130,-.170,1.110)],.006),.015,'BELT','spine_03',4); s.box('bk',(q*.012,-.236,1.290),(.026,.010,.020),'STEEL','spine_03',(0,40*q,0),.12)
    s.tube('coil',[(-q*(.205+.012*math.sin(t*3)),-.02+.075*math.cos(t),.965+.075*math.sin(t)) for t in np.linspace(0,T*3,31)],.012,'ROPE','pelvis',4); s.tube('wr',[(q*.215,.03,.80),(q*.220,.02,1.06)],.012,'STEEL','pelvis',6); s.box('wrh',(q*.220,.02,1.085),(.016,.040,.028),'STEEL','pelvis')
    knot(s,'r','upperarm_r',.74,.092); ribbon(s,'sash',[(-q*.060,-.165,1.00),(-q*.070,-.190,.88),(-q*.060,-.175,.76)],.070,'RAG','pelvis'); s.solid('BELT','8a8d90'); s.solid('ROPE','b89a62')
    for m in('RAG','MASK','HAT','TIRE','SHIN'): s.tex[m]=np.ones((160,160,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); fr=Z<0; ax=abs(X_)
        for p,h in(('Body','4a5058'),('Arms','5a6068'),('Legs','5c4a34'),('Feet','2e2420'),('Bracer','4a3626'),('1','2a201c'),('2','2a201c')): c=coat(c,M,p,h,k)
        c=worn(c,P,M,k,k2)*1.10; c=flesh(c,P,M,k,k2,'b88866','42281e',veins=.12); c=mix(c,'2a221e',.5*sm(.50,.66,noise3(P,12,81))*M['SKIN']) # 一脸煤灰
        c=sockets(c,P,M,s,'1c1412'); c=scar(c,X_,Y,M['SKIN']&fr,q*.052,(s.eye+.045)*K,q*.060,(s.eye-.050)*K,.0028)
        h=M['HAT']; c=np.where(h[...,None],rgb('d8a024')*(.72+.42*k)[...,None],c); c=mix(c,'7a5a34',.75*sm(.55,.66,noise3(P,24,82))*h); c=mix(c,'3a2c22',.6*sm(.70,.78,k2)*h); c=stamp(c,X_,Y,h&(Z>.0),k2,0,(s.eye+.13)*K,.060,turn=10)
        t=M['TIRE']; u=np.arctan2(X_,-Z); tr=(np.sin(u*34+np.where((Y*42)%1>.5,1.6,0))>.35)|(((Y*21)%1)<.10); c=np.where(t[...,None],np.where(tr[...,None],rgb('17181a'),rgb('3a3b3e'))*(.8+.45*k)[...,None],c); c=mix(c,'6a5a44',.55*sm(.55,.70,k2)*t)
        sh=M['SHIN']; c=np.where(sh[...,None],rgb('7a7e80')*(.60+.6*k)[...,None],c); c=mix(c,'7a3a1a',.85*sm(.50,.62,noise3(P,18,83))*sh); hz=sh&(((X_+Y)/.050)%1<.42)&(k<.60); c=np.where(hz[...,None],rgb('d8a024')*(.7+.4*k2)[...,None],c)
        for m in('RAG','MASK'): r=M[m]; c=np.where(r[...,None],rgb(RED)*(.66+.55*k)[...,None],c); c=mix(c,'5a1210',.5*sm(.55,.70,k2)*r)
        ms=M['MASK']; yy=(s.mouth-.022)*K; tee=ms&fr&(abs(Y-yy-.10*X_**2/.05)<.017)&(ax<.056); st=(abs(((X_/.0145)%1)-.5)>.12)&(abs(Y-yy)>.0018); c=np.where((tee&st)[...,None],rgb('e8e0cc')*(.8+.25*k2)[...,None],c) # 布上拿白漆画了一嘴牙
        a[M['LAMP']]=.75; return np.dstack([c,a])
    s.bake('raider_shield',{**SIZE,**BODY,'SKIN':300,'CLOTH':470,'HAT':190,'TIRE':210,'SHIN':130,'LENS':16,'LAMP':12,'BELT':8,'ROPE':8,'RAG':70,'MASK':170},paint,fingers=True)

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
if __name__=='__main__':
    for n in sys.argv[1:]: globals()[n]()
