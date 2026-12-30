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

def raider_blade(): # 砍刀手：瘦，左肩摞着三块路牌，车链从小臂缠到拳头，红布蒙脸，头发竖着
    s=gang('Male',('Arms','Body','Legs','Feet'),{'Bracer':.07,'Arms':.13,'Belt':.16,'Body':.42,'Feet':.085,'Legs':.9}); s.curl=.7; q=s.side
    s.vface('boy',alive(('6a5a34','e8d9a0'),('3a2c18','7a6236'),('2a1408','d08a2c'),(.84,.70,.60)),size=1.15,face={'BRW_Angry':.9,'EYE_Angry':.6},trim=lambda c:c.z<.02 and c.y>-.02 or abs(c.x)>.105,thin=.15); x,y,z=s.at
    thick(s,{'spine_01':.90,'spine_02':.92,'thigh':.92,'calf':.94,'upperarm':.94,'lowerarm':.96}); wrap(s)
    # 头发往后竖一排，绑着红布条。
    s.tube('band',[(x+.121*math.sin(t),y+.012-.143*math.cos(t),z+.118-.012*math.cos(t)) for t in np.linspace(0,T,15)],.013,'RAG','Head',5)
    for i,o in enumerate((-.03,.03)): ribbon(s,f'bt{i}',[(x+o*.4,y+.155,z+.120),(x+o*1.4,y+.205,z+.070-.02*i),(x+o*2.2,y+.215,z-.035-.03*i)],.036,'RAG','Head')
    sh=s.J('upperarm_l'); d=s.J('lowerarm_l')-sh; d.normalize(); X=q*1.
    draw=lambda f:(lambda d,F:f(d,F)); s.tex['STOP']=board(192,192,lambda d,F:(d.rectangle((0,0,192,192),fill='#e8e4d8'),d.regular_polygon((96,96,86),8,22.5,fill='#c02018'),d.text((96,98),'STOP',fill='#f0ece0',anchor='mm',font=F(58))),31)
    s.tex['WARN']=board(128,128,lambda d,F:(d.rectangle((0,0,128,128),fill='#e8b01c'),d.regular_polygon((64,64,56),4,0,outline='#1a1a1a',width=5),d.polygon([(64,30),(88,58),(72,58),(72,96),(56,96),(56,58),(40,58)],fill='#1a1a1a')),33)
    s.tex['LIMIT']=board(128,128,lambda d,F:(d.rectangle((0,0,128,128),fill='#e6e2d6'),d.ellipse((6,6,122,122),outline='#c02018',width=15),d.text((64,65),'60',fill='#1a1a1a',anchor='mm',font=F(52))),35)
    b='clavicle_l'; plate(s,'stop',(sh.x+X*.088,sh.y+.005,sh.z+.085),.212,8,(X*.62,-.34,.70),'STOP',b,dome=.040)
    plate(s,'warn',(sh.x+X*.135,sh.y-.010,sh.z-.060),.150,4,(X*.93,-.30,.20),'WARN',b,spin=0,dome=.022); plate(s,'limit',(sh.x+X*.030,sh.y+.125,sh.z+.020),.120,12,(X*.55,.80,.25),'LIMIT',b,dome=.022)
    for i,(oy,h) in enumerate(((-.10,.10),(0,.13),(.10,.10))): spike(s,f'sk{i}',(sh.x+X*.075,sh.y+oy,sh.z+.185),(sh.x+X*(.115),sh.y+oy*1.3,sh.z+.185+h),.017,'STEEL',b)
    s.tube('strapA',[(sh.x*.8,-.115,1.42),(0,-.158,1.30),(-X*.14,-.090,1.13)],.013,'BLACK','spine_03',5)
    # 车链：小臂缠四圈，拳头上再绕一道，垂下一截。
    g=along(s,'lowerarm_r','hand_r'); n=46; s.tube('link',[g(.18+.86*i/n,.052*math.cos(i*T/10.5),.052*math.sin(i*T/10.5)) for i in range(n+1)],[.0125 if i%2 else .0075 for i in range(n+1)],'CHAIN','lowerarm_r',4)
    g=along(s,'lowerarm_r','hand_r'); s.tube('fist',[g(1.26,.050*math.cos(t),.004+.034*math.sin(t)) for t in np.linspace(0,T,13)],[.012 if i%2 else .008 for i in range(13)],'CHAIN','hand_r',4); s.tube('drop',[g(1.24+.075*i,.052+.004*math.sin(i),.004) for i in range(9)],[.012 if i%2 else .007 for i in range(9)],'CHAIN','hand_r',4)
    knot(s,'r','upperarm_r',.50,.066); ribbon(s,'sash0',[(-X*.10,-.150,.985),(-X*.115,-.175,.86),(-X*.105,-.165,.70)],.075,'RAG','pelvis'); ribbon(s,'sash1',[(-X*.145,-.120,.985),(-X*.170,-.140,.88),(-X*.165,-.130,.78)],.060,'RAG','pelvis')
    for e,h in(('l','IRON'),): pads(s,h,e)
    for m in('RAG','MASK'): s.tex[m]=np.ones((128,128,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); f=M['FACE']; ax=abs(X_); B=M['Body']; fr=Z<0
        for p,h in(('Body','6e7468'),('Arms','a89a7c'),('Legs','4e4a3c'),('Boots','3c2c22'),('Bracer','4a3626'),('1','2e2420'),('2','2e2420')): c=coat(c,M,p,h,k)
        wr=M['Arms']&M['CLOTH']; c=mix(c,'5c503c',.6*sm(.70,.95,np.sin((ax*.6+Y)*T/.030))*wr)
        rib=B&(ax<.075)&(Y>.86)&fr; c=np.where(rib[...,None],rgb('2c2a2a')*np.clip(lum(c)/.36,.6,1.3)[...,None],c); c=stamp(c,X_,Y,B&fr,k2,.045*s.side,1.175,.088,turn=14*s.side); c=stamp(c,X_,Y,M['Legs']&fr,k2,.080*s.side,.60,.062,turn=-20)
        c=worn(c,P,M,k,k2)*1.12; hd=M['HAND']; c=np.where(hd[...,None],c*np.array([1.15,1.18,1.20]),c); c=mix(c,'6a4a34',.35*sm(.55,.68,k)*hd)
        r=M['RAG']|M['MASK']; c=np.where(r[...,None],rgb(RED)*(.68+.55*k)[...,None],c); c=mix(c,'5a1210',.5*sm(.55,.70,k2)*r)
        ms=M['MASK']&fr; yy=(z+.004)*K; w=.013; tz=ms&(ax<.070)&(abs(Y-yy)<.020); th=tz&(abs((X_/w)%1-.5)<.40)&(abs(abs(Y-yy)-.010)<.0085); c=np.where(th[...,None],rgb('ece4d0')*(.8+.25*k)[...,None],c); c=np.where((tz&~th)[...,None],rgb('1c1214'),c)
        ey=(z+.062)*K; c=mix(c,'201a1c',.80*sm(.016,.010,abs(Y-ey-.004+.05*ax))*(ax<.088)*(ax>.012)*f*fr) # 眼睛一圈抹黑
        for m,h in(('STOP',.0),('WARN',0),('LIMIT',0)): a[M[m]&(k2<.60)&(k<.56)&fr]=a[M[m]&(k2<.60)&(k<.56)&fr]
        return np.dstack([c,a])
    s.bake('raider_blade',{**SIZE,'STOP':180,'WARN':120,'LIMIT':96},paint,fingers=True)

def raider_bow(): # 弩手：尖兜帽、碎布斗篷、琥珀色风镜，背一筒红尾巴的箭
    s=gang('Female',('Arms','Body','Legs','Feet','Hood'),{'Bracer':.07,'Arms':.13,'Belt':.16,'Body':.40,'Feet':.085,'Legs':.9,'Hood':.40}); s.curl=.6; q=s.side
    s.vface('shino',alive(('1a1414','4a3630'),('1a1414','3a2a26'),('2a1408','d08a2c'),(.90,.77,.68)),size=1.13,face={'BRW_Angry':.6},trim=lambda c:c.z>.185 or c.y>-.030 and c.z>.02 or c.z<-.05,thin=.20); x,y,z=s.at
    for o in s.obs:
        if 'Hood' in o.name: c0=Vector((0,.01,z+.02)); o.data.transform(Matrix.Translation(c0+Vector((0,-.012,.000)))@Matrix.Diagonal((1.13,1.17,1.10,1))@Matrix.Translation(-c0))
    wrap(s,top=.036,low=-.075,R=(.097,.128)); ey=z+.070
    s.tube('strap',[(x+.122*math.sin(t),y+.010-.140*math.cos(t),ey+.004) for t in np.linspace(-1.5,1.5,9)],.011,'BLACK','Head',4)
    for e in(-1,1): N=Vector((e*.30,-1,0)).normalized(); c=Vector((x+e*.045,y-.128,ey)); s.tube(f'gog{e}',[c,c+N*.008,c+N*.030,c+N*.034],[.040,.045,.042,.034],'IRON','Head',10); s.tube(f'lens{e}',[c+N*.026,c+N*.0355],.033,'LENS','Head',10)
    s.tex['LENS']=np.dstack([np.full((8,8),v) for v in(1.,.66,.14)]+[np.ones((8,8))])
    # 肩上一圈披肩，后背一片斗篷，下摆撕成条。
    Zs=1.475; mantle=lambda u,v:(lambda t:((.105+.150*v**.8)*math.sin(t),.012-(.095+.085*v)*math.cos(t),Zs+.035-.185*v**1.25-.022*math.cos(t*2)*v))(u*T); o=s.add('mantle',s.grid(mantle,24,4),'CLOAK','spine_03'); gl,gr,g3=o.vertex_groups.new(name='clavicle_l'),o.vertex_groups.new(name='clavicle_r'),o.vertex_groups['spine_03']
    for v in o.data.vertices: t=.55*float(sm(.07,.20,abs(v.co.x))); g3.add([v.index],1-t,'REPLACE'); (gl if v.co.x*q>0 else gr).add([v.index],t,'REPLACE')
    cape=lambda u,v:(lambda t:((.150+.095*v)*math.sin(t)+.010*math.sin(t*7)*v,.030+(.130+.120*v+.012*math.sin(t*6+1)*v)*math.cos(t),1.43-(.93-.05*math.cos(t*5))*v))((u-.5)*2*1.42); o=s.add('cape',s.grid(cape,18,8),'CLOAK',None); G_={b:o.vertex_groups.new(name=b) for b in('spine_03','spine_01','pelvis','thigh_l','thigh_r')}
    for v in o.data.vertices:
        h=v.co.z; a=float(sm(1.36,1.12,h)); b=float(sm(1.12,.92,h)); t=.55*float(sm(.92,.50,h)); l=float(sm(-.10,.10,v.co.x*q)); W={'spine_03':1-a,'spine_01':a*(1-b),'pelvis':b*(1-t),'thigh_l':b*t*l,'thigh_r':b*t*(1-l)}
        for n_,w in W.items(): G_[n_].add([v.index],w,'REPLACE')
    # 箭筒斜背在右肩，箭尾高出兜帽旁边。
    A=lambda t,r=0,u=0:(-q*(-.13+.27*t)+r,.225+u-.02*t,1.02+.50*t); s.tube('quiver',[A(0),A(.03),A(.93),A(.97)],[.040,.052,.060,.064],'QUIV','spine_03',9)
    for i,(r,u,l) in enumerate(((0,0,1.36),(.030,.012,1.30),(-.028,.010,1.33),(.012,-.030,1.27),(-.014,.034,1.40))):
        s.tube(f'bolt{i}',[A(.9,r,u),A(l,r,u)],.0055,'WOODB','spine_03',4); p=Vector(A(l-.13,r,u)); w=Vector(A(l,r,u)); 
        for j,o_ in enumerate(((.022,0,0),(0,.022,0))): O=Vector(o_); me=bpy.data.meshes.new('f'); me.from_pydata([tuple(p-O*.3),tuple(p+O*.3),tuple(w+O),tuple(w-O)],[],[(0,1,2,3)]); me.uv_layers.new(name='UVMap'); me.update(); s.add(f'fl{i}{j}',me,'RED2','spine_03',False)
    s.tube('qs',[(-q*.125,-.02,1.475),(-q*.040,-.140,1.33),(q*.115,-.085,1.12)],.012,'BLACK','spine_03',5); s.solid('WOODB','a88858'); knot(s,'l','upperarm_l',.62,.056)
    for i,xx in enumerate((-.085,.0,.075)): s.box(f'pk{i}',(xx,-.138+abs(xx)*.25,1.005),(.030,.020,.034),'QUIV','pelvis',(0,0,xx*220),.12)
    ribbon(s,'sash',[(q*.120,-.125,1.00),(q*.140,-.150,.88),(q*.135,-.135,.74)],.060,'RAG','pelvis')
    for m in('RAG','MASK','CLOAK','QUIV'): s.tex[m]=np.ones((160,160,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); ax=abs(X_); fr=Z<0
        for p,h in(('Body','4a4238'),('Arms','5c5648'),('Legs','3a3a40'),('Feet','33261e'),('Bracer','5a4028'),('1','2a201c'),('2','2a201c')): c=coat(c,M,p,h,k)
        cl=M['CLOAK']; hd=M['Hood']&M['CLOTH']; w=cl|hd; th=np.arctan2(X_,Z); g=np.where(hd,np.clip(lum(c)/.42,.4,1.3),.80+.22*np.sin(th*13+Y*7)); p1=noise3(P,7,41,2); c=np.where(w[...,None],(rgb('6e7044')+(rgb('4c5634')-rgb('6e7044'))*sm(.47,.53,p1)[...,None])*(g*(.80+.36*k))[...,None],c); c=mix(c,'8e7a4c',.85*sm(.57,.60,noise3(P,8,43,2))*w); st=w&(abs(noise3(P,8,43,2)-.572)<.010)&(np.sin((X_+Y)*T/.012)>0); c=np.where(st[...,None],rgb('d8c8a0'),c)
        c=stamp(c,X_,Y,cl&(Z>.05),k2,0,.93,.150,turn=8); he=hd&(Z<-.02)&(lum(c)>0); rim=cl&(abs(Y-1.255)<.010); c=np.where(rim[...,None],rgb(RED)*(.75+.4*k)[...,None],c)
        c=worn(c,P,M,k,k2)*1.12; c=mix(c,'5a4a34',.6*sm(.72,.42,Y+.10*(k-.5))*cl); rag=cl&(Y<.60+.10*np.sin(th*17)+.16*(k-.5)); a[rag&(Y<.62)]=0; a[cl&(Y>1.0)&(Y<1.17+.03*np.sin(th*21)+.05*(k2-.5))&(ax>.215)]=0
        r=M['RAG']|M['MASK']; c=np.where(r[...,None],rgb(RED)*(.68+.55*k)[...,None],c); c=mix(c,'5a1210',.5*sm(.55,.70,k2)*r); fo=M['MASK']&(np.sin((Y+.35*ax)*T/.018)>.75); c=mix(c,'6a1512',.6*fo)
        qv=M['QUIV']; c=np.where(qv[...,None],rgb('6a4426')*(.62+.65*k)[...,None],c); bd=qv&(np.sin(Y*T/.10)>.92); c=np.where(bd[...,None],rgb('b8a060')*(.7+.4*k)[...,None],c)
        h_=M['HAND']; c=np.where(h_[...,None],c*np.array([1.15,1.18,1.20]),c); L=M['LENS']; gl=.5+.5*sm(-.01,.02,(Y-ey*K)+.4*(ax-.04)); c=np.where(L[...,None],rgb('ffa828')*(.75+.35*gl)[...,None],c); a[L]=.75
        return np.dstack([c,a])
    s.bake('raider_bow',{**SIZE,'CLOTH':500,'CLOAK':330,'QUIV':90,'LENS':24,'WOODB':8,'IRON':48},paint,fingers=True)

def raider_boss(): # 头目：收费员大檐帽钉着车标，毛领长皮衣，胸前一串车钥匙和哨子，小胡子，墨镜
    s=gang('Male',('Arms','Body','Legs','Feet'),{'Bracer':.07,'Arms':.13,'Belt':.14,'Body':.40,'Feet':.085,'Legs':.8}); s.curl=.65; q=s.side; top=.155*1.13
    s.vface('boy',alive(('1c1a1c','5c5654'),('1c1a1c','4a4442'),('1c1208','6a5a4c'),(.84,.66,.55)),size=1.13,face={'BRW_Angry':.7,'MTH_Down':.5,'EYE_Joy':.10},trim=lambda c:c.z>top-.062 or c.y<-.07 or c.z<-.02,thin=.15); x,y,z=s.at
    thick(s,{'spine_01':1.24,'spine_02':1.24,'spine_03':1.22,'pelvis':1.16,'upperarm':1.36,'lowerarm':1.30,'hand':1.16,'thigh':1.16,'calf':1.14,'neck_01':1.25,'foot':1.08},lambda X,Yy,Q:(0,-.026*math.exp(-((Q-1.10)/.12)**2-(X/.18)**2)*(Yy<.0),0))
    # 大檐帽：帽圈、撑开的帽顶、漆皮帽檐，正中一只长翅膀的车标。
    cz=z+top-.040; r=(.138,.158); R=lambda n_,z0,z1,k0,k1,m,nv=1,lean=0.:s.add(n_,s.grid(lambda u,v:(x+r[0]*(k0+(k1-k0)*v)*math.sin(u*T),y+.006-r[1]*(k0+(k1-k0)*v)*math.cos(u*T),cz+z0+(z1-z0)*v+lean*v*math.cos(u*T)),22,nv),m,'Head')
    R('capband',-.012,.050,1.0,1.03,'CAPB',1); R('capside',.050,.092,1.03,1.36,'CAPT',2,.026); R('captop',.092,.104,1.36,.02,'CAPT',3,.012); R('piping',.088,.100,1.365,1.365,'RED2',1,.026)
    s.add('peak',s.grid(lambda u,v:(lambda a:(x+(r[0]*1.0+.012*v)*math.sin(a),y+.006-(r[1]*1.0+.076*v*math.cos(a)**.7)*math.cos(a),cz-.004-.024*v*math.cos(a)**.6))((u-.5)*2*1.25),14,3),'BLACK','Head')
    e=Vector((x,y-.176,cz+.070)); plate(s,'badge',e,.034,10,(0,-1,.25),'BRASS','Head',dome=.014)
    for w in(-1,1):
        for j in range(3): spike(s,f'wing{w}{j}',tuple(e+Vector((w*.022,.004,.010-.012*j))),tuple(e+Vector((w*(.115-.022*j),.030-.006*j,.030-.022*j))),.011,'BRASS','Head',4)
    # 墨镜和两撇翘胡子。
    ey=z+.062
    for w in(-1,1): N=Vector((w*.28,-1,-.05)).normalized(); c=Vector((x+w*.043,y-.128,ey-.004)); plate(s,f'sh{w}',c,.041,8,N,'SHADE','Head',dome=.006); s.tube(f'arm{w}',[c+Vector((w*.034,.006,.016)),(x+w*.112,y-.03,ey+.014)],.0045,'BRASS','Head',4)
    s.tube('bridge',[(x-.016,y-.136,ey+.010),(x+.016,y-.136,ey+.010)],.005,'BRASS','Head',4); v_=np.linspace(0,1,32)[:,None]*np.ones((1,32)); s.tex['SHADE']=np.dstack([rgb('e08a3a')*(1-v_[...,None])+rgb('141218')*v_[...,None],np.ones((32,32))])
    for w in(-1,1): s.tube(f'mous{w}',[(x+w*.002,y-.130,z+.016),(x+w*.026,y-.134,z+.010),(x+w*.052,y-.118,z+.004),(x+w*.074,y-.100,z+.020)],[.012,.016,.011,.002],'MOUS','Head',6)
    ball(s,'goatee',(x,y-.112,z-.052),(.020,.018,.030),'MOUS','Head',8,5)
    # 皮大衣：下摆到小腿，前面敞开；毛领一圈。
    def tail(u,v): a=.42+u*(T-.84); f=1+.02*math.sin(a*9)*v; return ((.188+.085*v)*f*math.sin(a),.020-(.172+.080*v)*f*math.cos(a),1.02-.64*v+.02*math.sin(a*4)*v)
    o=s.add('coat',s.grid(tail,26,7),'COAT',None); H={b:o.vertex_groups.new(name=b) for b in('pelvis','thigh_l','thigh_r')}
    for v in o.data.vertices: t=.72*float(sm(1.0,.45,v.co.z)); l=float(sm(-.09,.09,v.co.x*q)); H['pelvis'].add([v.index],1-t,'REPLACE'); H['thigh_l'].add([v.index],t*l,'REPLACE'); H['thigh_r'].add([v.index],t*(1-l),'REPLACE')
    for i,t in enumerate(np.linspace(.35,T-.35,15)): c=(.142*math.sin(t),.020-.125*math.cos(t),1.500+.020*math.cos(t+math.pi)); ball(s,f'fur{i}',c,(.052,.048,.042),'FUR','spine_03',6,4)
    # 右肩扣一只轮毂盖，左臂红袖章。
    a=s.J('upperarm_r'); w=1 if a.x>0 else -1; plate(s,'hub',(a.x+w*.055,a.y-.01,a.z+.085),.140,14,(w*.66,-.25,.70),'HUB','clavicle_r',dome=.050); plate(s,'nut',(a.x+w*.090,a.y-.022,a.z+.122),.040,6,(w*.66,-.25,.70),'BRASS','clavicle_r',dome=.016)
    knot(s,'l','upperarm_l',.52,.094)
    # 胸前：粗链子挂一串车钥匙，另挂一只银哨子；肩上别着手电。
    ne=lambda t:(.150*math.sin(t),-.040-.165*max(0,math.cos(t))**.8,1.445-.150*max(0,math.cos(t))**1.2); s.tube('neck',[ne(t) for t in np.linspace(-1.45,1.45,23)],[.011 if i%2 else .006 for i in range(23)],'CHAIN','spine_03',4)
    for i,t in enumerate(np.linspace(-.62,.62,6)): c=Vector(ne(t))+Vector((0,-.012,-.010)); m=('RED2','BLACK','BRASS','BLACK','BLUE','BLACK')[i]; s.box(f'fob{i}',tuple(c+Vector((0,0,-.020))),(.015,.008,.022),m,'spine_03',(0,(i-2.5)*7,0),.14); s.box(f'key{i}',tuple(c+Vector(((i-2.5)*-.003,0,-.062))),(.0055,.003,.026),'STEEL','spine_03',(0,(i-2.5)*7,0),.05)
    s.tube('whs',[(-.055,-.175,1.36),(-.030,-.200,1.27),(-.012,-.205,1.205)],.004,'RED2','spine_03',4); ball(s,'wh',(-.008,-.214,1.182),(.026,.018,.026),'STEEL','spine_03',8,5); s.box('wh2',(.020,-.214,1.196),(.026,.010,.010),'STEEL','spine_03',bevel=.1)
    s.tube('torch',[(q*.120,-.110,1.455),(q*.120,-.170,1.452),(q*.120,-.185,1.451)],[.018,.018,.027],'BLACK','spine_03',8); s.tube('beam',[(q*.120,-.183,1.451),(q*.120,-.189,1.451)],.022,'LAMP','spine_03',8); s.solid('LAMP','ffe9a8')
    for i,xx in enumerate((-.05,.05)): s.box(f'buck{i}',(xx*0,-.222+.0*i,1.010-.0*i),(.040,.010,.030),'BRASS','pelvis',bevel=.12) if i==0 else None
    n=128; vv,uu=np.mgrid[0:n,0:n]/(n-1.)-.5; rr=np.hypot(uu,vv); aa=np.arctan2(vv,uu); hc=np.repeat((.62+.25*np.cos(aa*8)*(rr>.17)*(rr<.38)+.12*(rr>.40))[...,None],3,-1)*np.array([.92,.96,1.]); hk=noise3(np.dstack([uu,vv,uu*0]),7,71); s.tex['HUB']=np.dstack([mix(hc,'7a3a1a',.8*sm(.58,.68,hk)),np.ones((n,n))])
    for m in('RAG','CAPB','CAPT','MOUS','COAT','FUR'): s.tex[m]=np.ones((160,160,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); ax=abs(X_); fr=Z<0; f=M['FACE']; B=M['Body']
        for p,h in(('Body','4a3024'),('Arms','4a3024'),('Legs','35343a'),('Boots','241c1a'),('Bracer','2c2220'),('1','1e1a1a'),('2','1e1a1a')): c=coat(c,M,p,h,k)
        th=np.arctan2(X_,-Z); ct=M['COAT']; fold=.80+.24*np.sin(th*15+Y*4); c=np.where(ct[...,None],rgb('4a3024')*(fold*(.80+.4*k))[...,None],c); lea=ct|((B|M['Arms'])&M['CLOTH']); c=mix(c,'8a6040',.55*sm(.62,.72,k2)*lea); c=mix(c,'9a7450',.5*sm(.395,.360,Y)*ct)
        sh=B&fr&(ax<.052)&(Y>.90); c=np.where(sh[...,None],rgb('8fa0ac')*np.clip(lum(c)/.20,.6,1.3)[...,None],c); tie=sh&(ax<.018+.02*sm(1.25,1.0,Y))&(Y>.98); c=np.where(tie[...,None],rgb('1e2430')*(.8+.4*k)[...,None],c); lp=B&fr&(abs(ax-.056)<.006)&(Y>.90); c=np.where(lp[...,None],rgb('241814'),c)
        rs=(ct&(abs(Y-.505)<.022))|(M['Arms']&M['CLOTH']&(abs(Y-J['fore_L'][1]-.012)<.014)); c=np.where(rs[...,None],rgb('d8dc60')*(.75+.4*k)[...,None],c); rm=(ct&(abs(Y-.505)<.009)); c=np.where(rm[...,None],rgb('e8e8e0'),c); a[rm&(k2<.62)]=.75
        c=stamp(c,X_,Y,ct&(Z>.05),k2,.03,.74,.115,turn=-12); c=stamp(c,X_,Y,B&(Z>.02),k2,0,1.17,.10,turn=10)
        c=worn(c,P,M,k,k2)*1.12; c=mix(c,'6a5238',.55*sm(.52,.34,Y+.08*(k-.5))*ct); a[ct&(Y<.345+.03*np.sin(th*19)+.05*(k2-.5))]=0
        fu=M['FUR']; c=np.where(fu[...,None],(rgb('6a5844')*(1-k2[...,None])+rgb('d0c0a0')*k2[...,None])*(.60+.5*noise3(P,120,9,1))[...,None]*1.15,c)
        cb=M['CAPB']; c=np.where(cb[...,None],rgb('1e2028')*(.8+.4*k)[...,None],c); chk=cb&((np.floor(th/.13)+np.floor(Y/.0135))%2>0); c=np.where(chk[...,None],rgb('d8d8d0')*(.75+.3*k)[...,None],c); tp=M['CAPT']; c=np.where(tp[...,None],rgb('2c3a56')*(.72+.5*k)[...,None],c); c=mix(c,'a89a80',.5*sm(.64,.70,k2)*tp)
        ms=M['MOUS']; c=np.where(ms[...,None],(rgb('241c1c')+(rgb('7a706a')-rgb('241c1c'))*noise3(np.dstack([X_*5,Y,Z*4]),30,8,2)[...,None]),c)
        r=M['RAG']; c=np.where(r[...,None],rgb(RED)*(.70+.5*k)[...,None],c); L=M['LAMP']; a[L]=.75; h_=M['HAND']; c=np.where(h_[...,None],c*np.array([1.12,1.14,1.16]),c); gv=h_&(Y<J['hand_L'][1]+.045); c=np.where(gv[...,None],rgb('2a2222')*(.7+.6*k)[...,None],c)
        E=ey*K; sc=sm(.0030,.0008,abs((X_+.058)+.30*(Y-E+.03)))*sm(.050,.040,abs(Y-E+.030)); c=mix(c,'e0a088',.9*sc*f); c=mix(c,'8a5a48',.30*sm(.52,.64,k2)*f*(Y<E-.030)); return np.dstack([c,a])
    s.bake('raider_boss',{**SIZE,'CLOTH':480,'COAT':260,'FUR':90,'CAPB':130,'CAPT':120,'MOUS':60,'SHADE':32,'HUB':110,'LAMP':8,'BLUE':24,'RAG':70},paint,fingers=True)
if __name__=='__main__':
    for n in sys.argv[1:]: globals()[n]()
