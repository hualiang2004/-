# 毒雾沼泽的人和防具：采药人白芷，主角戴的防毒面罩。用法和 people.py 一样，见 crew.sh
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from folk import *
def bare(sex='Male'): # 只要骨架，不要衣服
    s=Man(sex)
    for o in s.obs: bpy.data.objects.remove(o,do_unlink=True)
    s.obs=[]; return s
def drum(s,n,a,b,r,m,bone,k=12): # 一只圆罐子，两头收一圈边
    a,b=Vector(a),Vector(b); f=lambda t:tuple(a.lerp(b,t)); s.tube(n,[f(0),f(.06),f(.14),f(.20),f(.80),f(.86),f(.94),f(1)],[r*.80,r*1.06,r*1.06,r*.96,r*.96,r*1.06,r*1.06,r*.80],m,bone,k)
def gear_gas_mask(): # 防毒面罩：胸前挂着的那只戴到了脸上。橡胶脸是 Poly Haven 的 old_gas_mask，只留前半边
    s=bare(); SX,SY,SZ=1.16,1.12,1.10; at=Vector((0,-.024,1.655-.015*SZ)); old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{SRC}/mask/old_gas_mask.gltf'); o=[q for q in bpy.data.objects if q not in old and q.type=='MESH'][0]; me=o.data.copy(); me.transform(o.matrix_world); bpy.data.objects.remove(o,do_unlink=True)
    b=bmesh.new(); b.from_mesh(me); bmesh.ops.remove_doubles(b,verts=b.verts[:],dist=.0002)
    # 眼窗和软管另做，只留最大的一块橡胶，再把后脑勺剪掉。
    left=set(b.faces); lumps=[]
    while left:
        q=[left.pop()]; got=list(q)
        while q:
            for e in q.pop().edges:
                for f in e.link_faces:
                    if f in left: left.remove(f); q.append(f); got.append(f)
        lumps.append(got)
    big=set(max(lumps,key=lambda l:len(l) if min(f.calc_center_median().z for f in l)>-.3 else 0)); print('橡胶',len(big),'共',[len(l) for l in lumps][:12])
    bmesh.ops.delete(b,geom=[f for f in b.faces if f not in big or (lambda c:c.y>.012+.10*max(0,-.03-c.z) or c.z>.088 or c.z<-.128)(f.calc_center_median())],context='FACES')
    for v in b.verts: v.co=Vector((v.co.x*SX,v.co.y*SY,v.co.z*SZ))+at
    b.to_mesh(me); b.free(); o=s.add('rubber',me,'RUB','Head'); s.thin(o,min(1,760/max(1,len(me.polygons)*1.0)))
    for q in(-1,1):
        n=Vector((q*.46,-.88,.05)).normalized(); c=Vector((q*.053,-.124,1.660)); A=Vector((0,0,1)).cross(n).normalized(); B=n.cross(A); el=lambda t,k,d:tuple(c+A*math.cos(t)*.041*k+B*math.sin(t)*.046*k+n*d)
        s.add(f'cup{q}',s.grid(lambda u,v:el(-u*T,1.03+.06*v,.006-.050*v),14,1),'IRON','Head')
        s.tube(f'rim{q}',[el(t,1.0,.004) for t in np.linspace(0,T,19)],.0075,'BRASS','Head',6); s.add(f'lens{q}',s.grid(lambda u,v:el(u*T,1-v,.004+.010*math.sin(v*1.57)),16,3),'LENS','Head')
        for t in(.8,2.35,3.9,5.5): p=Vector(el(t,1.0,.010)); s.tube(f'bolt{q}{t}',[tuple(p),tuple(p+n*.005)],.0040,'STEEL','Head',5)
        a=Vector((q*.050,-.128,1.572)); d=Vector((q*.72,-.62,-.26)).normalized(); s.tube(f'neck{q}',[tuple(a-d*.014),tuple(a+d*.012)],.025,'STEEL','Head',10); drum(s,f'can{q}',a+d*.010,a+d*.072,.034,'CAN','Head'); s.tube(f'grill{q}',[tuple(a+d*.070),tuple(a+d*.076)],[.025,.022],'IRON','Head',10)
        for i,(z0,x1,y1,z1) in enumerate(((1.735,.128,.030,1.775),(1.660,.142,.050,1.690),(1.590,.112,.075,1.590))): # 三根带子绕到后脑勺
            s.tube(f'st{q}{i}',[(q*.112,-.045,z0),(q*x1,y1-.030,(z0+z1)/2),(q*x1*.96,y1+.045,z1),(q*.06,.158,1.665+.02*(1-i)),(0,.166,1.665+.02*(1-i))],.0065,'LEA','Head',5); s.box(f'bk{q}{i}',(q*.114,-.048,z0+.001),(.003,.008,.010),'BRASS','Head',(0,0,q*-20),.2)
    s.tube('valve',[(0,-.140,1.585),(0,-.166,1.578),(0,-.170,1.577),(0,-.180,1.575)],[.026,.026,.020,.017],'STEEL','Head',12)
    s.solid('LEA','3a2a20'); s.solid('BRASS','b8924a'); metal(s)
    for m in('RUB','CAN','LENS'): s.tex[m]=np.ones((256,256,4))
    s.tex['LENS']=np.ones((64,64,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X,Y,Z=base(img,P,M); ax=abs(X); q=M['RUB']; c=np.where(q[...,None],rgb('3c4148')*(.66+.62*k)[...,None],c); c=mix(c,'6b6f72',.5*sm(.62,.72,k2)*q); sn=q&(Y<1.62*K); fold=q&(abs(np.sin((Y-.6*ax)*T/.030))<.10)&(ax>.055)&(Y<1.70*K); c=np.where(fold[...,None],c*.62,c)
        # 嘴边画一圈鲨鱼牙，和他背包、焊工面罩上的一样
        yt=(1.612-.020*(ax/.06)**2)*K; h=.017*(1-abs((ax/.0125)%1*2-1)); up=q&(ax<.058)&(Y<yt)&(Y>yt-h)&(Z<0); lo=q&(ax<.050)&(Y<yt-.022+h*.8)&(Y>yt-.026)&(Z<0); jaw=q&(ax<.063)&(Y<yt+.004)&(Y>yt-.030)&(Z<0); c=np.where(jaw[...,None],rgb('7a241c')*(.7+.5*k)[...,None],c); c=np.where((up|lo)[...,None],rgb('e6dcc0')*(.8+.3*k)[...,None],c)
        w=M['CAN']; st=np.sin((X*np.sign(X)+Y*1.0+Z*.35)*T/.036)>.25; c=np.where(w[...,None],np.where(st[...,None],rgb('2a2826'),rgb('d8982a'))*(.72+.5*k)[...,None],c); c=mix(c,'7a3f1e',.85*sm(.56,.64,k2)*w)
        l=M['LENS']; g=np.clip(.5+(Y-1.660*K)/.07,0,1); c=np.where(l[...,None],rgb('a85a10')*(1-g)[...,None]+rgb('ffcf4a')*g[...,None],c); c=np.where((l&(abs((ax-.045)-(Y-1.66*K)*.8+.010)<.004))[...,None],rgb('fff2c4'),c); return np.dstack([c,a])
    s.bake('gear_gas_mask',{'RUB':210,'CAN':110,'LENS':64,'STEEL':40,'IRON':32,'LEA':8,'BRASS':8},paint,S=512,fingers=True)
def baizhi(): # 白芷：从前的船医，现在采药。旧医生袍、听诊器、一背篓草药和荧光菌，挽着头发，别一枝白花
    s=Man('Female'); metal(s); s.curl=.5; cloth(s,('5a7a6a','4a4a44','4a5238')); fit(s,{'Arms':.13,'Body':.33,'Feet':.22,'Legs':.40}); top=.155*1.13
    s.vface('shibu',alive(('1c1a1e','4a4246'),('1c1a1e','3e363a'),('1a2820','7aa890'),(.94,.84,.76)),size=1.13,face={'EYE_Joy':.22,'MTH_Fun':.45,'BRW_Joy':.2},trim=lambda c:c.y>.0 and c.z<-.020 or c.z<-.050,thin=.09); x,y,z=s.at
    # 低低挽一个髻，插根木簪，耳边一枝白芷花。
    ball(s,'bun',(x,y+.150,z+.030),(.056,.046,.052),'BUN','Head',10,5); s.tube('pin',[(x-.085,y+.150,z+.075),(x+.085,y+.158,z-.005)],[.0055,.004],'WOOD','Head',5)
    fx=Vector((x+s.side*.118,y-.052,z+.098))
    for i in range(7): r=0 if i==0 else .017+.010*(i%2); t=i*T/6; ball(s,f'fl{i}',tuple(fx+Vector((s.side*.010,math.cos(t)*r,math.sin(t)*r))),(.0085,.0095,.0095),'PETAL','Head',5,2)
    for q in(-1,1): ribbon(s,f'lf{q}',[tuple(fx),tuple(fx+Vector((s.side*.008,q*.022,-.026))),tuple(fx+Vector((0,q*.030,-.056)))],.020,'LEAF','Head',(0,1,0))
    # 医生袍下摆，前面敞开。
    skirt(s,'coat',1.06,.50,(.158,.142),(.236,.226),'COAT',22,5,ruff=.010); o=s.obs[-1]; g=bmesh.new(); g.from_mesh(o.data); bmesh.ops.delete(g,geom=[f for f in g.faces if (lambda c:c.y<0 and abs(c.x)<.060+.05*(1.06-c.z))(f.calc_center_median())],context='FACES'); g.to_mesh(o.data); g.free()
    s.tube('neckl',[(-.060,.010,1.462),(-.086,-.088,1.415),(-.070,-.166,1.30),(-.030,-.190,1.215),(0,-.192,1.200),(.030,-.190,1.215),(.070,-.166,1.30),(.086,-.088,1.415),(.060,.010,1.462)],.0075,'BLACK','spine_03',6); s.tube('steth',[(0,-.190,1.202),(.004,-.180,1.135)],.006,'BLACK','spine_03',6); s.tube('stetb',[(.004,-.168,1.120),(.004,-.188,1.120)],.019,'STEEL','spine_03',12)
    # 腰上一排药瓶，旁边挂药箱布包。
    s.tube('belt',[(.150*math.sin(t),.004-.138*math.cos(t),1.050) for t in np.linspace(0,T,17)],.012,'BAG','spine_01',5)
    for i,(t,m) in enumerate(((-.95,'GRN'),(-.70,'AMB'),(-.45,'GRN'),(.62,'BLU'),(.88,'AMB'))): p=(.160*math.sin(t),.004-.152*math.cos(t)); s.tube(f'vial{i}',[(*p,1.000),(*p,1.055),(*p,1.063)],[.0125,.0125,.006],m,'spine_01',7); s.tube(f'cork{i}',[(*p,1.062),(*p,1.076)],.0075,'WOOD','spine_01',6)
    s.box('kit',(s.side*.205,.012,.905),(.040,.078,.066),'KIT','pelvis',(0,0,5),.12); s.tube('kstrap',[(s.side*.180,-.02,.97),(s.side*.060,-.172,1.20),(-s.side*.112,-.075,1.445),(-s.side*.04,.110,1.34),(s.side*.150,.090,1.02)],.009,'BAG','spine_02',5)
    # 背篓：上大下小，装着草药、菌子和一卷纱布。
    C=(0,.205,1.13); R=lambda v:(.084+.034*v,.066+.026*v)
    s.add('bask',s.grid(lambda u,v:(C[0]+R(v)[0]*math.sin(u*T),C[1]+R(v)[1]*math.cos(u*T),C[2]+.255*v),20,6),'WICK','spine_03'); s.add('bot',s.grid(lambda u,v:(C[0]+R(0)[0]*(1-v)*math.sin(u*T),C[1]+R(0)[1]*(1-v)*math.cos(u*T),C[2]),10,1),'WOOD','spine_03'); s.tube('brim',[(C[0]+R(1)[0]*math.sin(t),C[1]+R(1)[1]*math.cos(t),C[2]+.255) for t in np.linspace(0,T,17)],.010,'WOOD','spine_03',4)
    s.add('soil',s.grid(lambda u,v:(C[0]+R(.9)[0]*(1-v)*math.sin(u*T),C[1]+R(.9)[1]*(1-v)*math.cos(u*T),C[2]+.225+.020*v),12,2),'LEAF','spine_03')
    for i in range(13): t=i*2.4; r=.030+.045*((i*.37)%1); h=.10+.09*((i*.61)%1); b0=Vector((C[0]+r*math.sin(t),C[1]+r*.7*math.cos(t),C[2]+.22)); o_=Vector((math.sin(t),.7*math.cos(t),0)); ribbon(s,f'h{i}',[tuple(b0),tuple(b0+Vector((0,0,h*.6))+o_*.018),tuple(b0+Vector((0,0,h))+o_*.060)],.030,'LEAF' if i%3 else 'HERB','spine_03',(math.cos(t),-math.sin(t),0))
    for i,(dx,dy,h,r) in enumerate(((.058,.020,.105,.034),(.020,.045,.070,.024),(-.070,.010,.080,.026))): b0=(C[0]+dx,C[1]+dy,C[2]+.22); s.tube(f'ms{i}',[b0,(b0[0]+.004,b0[1],b0[2]+h)],[.009,.007],'PETAL','spine_03',6); dome(s,f'mc{i}',(b0[0]+.004,b0[1],b0[2]+h-.006),(r,r),r*.85,'GLOW',nu=8,nv=3)
    s.tube('roll',[(-.045,.255,1.40),(.020,.262,1.41)],.021,'PETAL','spine_03',9)
    for q in(-1,1): s.tube(f'bst{q}',[(q*.080,.135,1.18),(q*.142,.010,1.14),(q*.122,-.128,1.24),(q*.108,-.122,1.36),(q*.100,-.010,1.462),(q*.078,.125,1.38)],.010,'BAG','spine_03',5)
    s.solid('BAG','6b4a2e'); s.solid('WOOD','a87a48'); s.solid('PETAL','f4f2e6'); s.solid('LEAF','6a8a42'); s.solid('HERB','8f7ab8'); s.solid('GRN','6fae5a'); s.solid('AMB','d89030'); s.solid('BLU','4a9ab0'); s.solid('GLOW','7ff0d0'); s.solid('BLACK','26282a'); s.solid('BRASS','c8a04a')
    for m in('COAT','WICK','KIT','BUN'): s.tex[m]=np.ones((200,200,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); B=M['Body']; ax=abs(X_); cl=M['CLOTH']; f=M['FACE']; l=np.clip(lum(c)/.42,.45,1.35)[...,None]; fa=J['fore_L'][1]; sl=M['Arms']&cl; W='d9d6c2'
        op=(Z<0)&(ax<.034+.22*np.clip(Y-1.10,0,1)); ro=B&(Y>.86)&~op; c=np.where(ro[...,None],rgb(W)*np.clip(l,.75,1.2)**.35*(.86+.24*k)[...,None],c); sh=B&(Y>.86)&op; c=np.where(sh[...,None],rgb('3f6e68')*l**.6*(.82+.36*k)[...,None],c); ed=ro&(Z<0)&(ax<.040+.22*np.clip(Y-1.10,0,1)); c=np.where(ed[...,None],rgb('8f8b76'),c)
        up=sl&(Y>fa+.004); c=np.where(up[...,None],rgb(W)*np.clip(lum(c)/.42,.5,1.12)[...,None],c); cu=sl&(abs(Y-fa-.012)<.017); c=np.where(cu[...,None],rgb('efecd8')*(.78+.3*k)[...,None],c); lo=sl&(Y<fa-.006); c=np.where(lo[...,None],rgb('3f6e68')*np.clip(lum(c)/.25,.55,1.3)[...,None],c)
        bt=sh&(np.hypot(X_,(Y+.01)%.052-.026)<.006); c=np.where(bt[...,None],rgb('d8c890'),c)
        L=M['Legs']&cl&(Y<.84); c=np.where(L[...,None],rgb('4a4c48')*np.clip(lum(c)/.20,.5,1.5)[...,None]*(.85+.3*k)[...,None],c); fe=M['Feet']&cl; c=np.where(fe[...,None],rgb('5c6a3c')*np.clip(lum(c)/.22,.55,1.5)[...,None],c); c=np.where((fe&(abs(Y-.335)<.012))[...,None],rgb('c8a23a'),c)
        q=M['COAT']; c=np.where(q[...,None],rgb(W)*(.70+.34*k)[...,None],c); c=np.where((q&(Y<.462))[...,None],rgb('8f8b76')*(.8+.3*k)[...,None],c); c=patch(c,X_,Y,q&(Z<0),-.135,.66,.034,.036,'7f9a86',k); c=worn(c,P,M,k,k2)*1.06
        hem=(q|fe|L)*sm(.72,.40,Y); c=mix(c,'5f6a38',.75*hem*sm(.34,.54,k+.30*sm(.66,.42,Y))) # 沼泽水泡过的下摆，发绿
        a[q&(Y<.440+.030*(k2-.5))]=0
        # 左胸口袋上绣个绿十字
        px,py=X_-np.sign(s.side)*-.078,Y-1.135; po=ro&(Z<0)&(np.maximum(abs(px)/.032,abs(py)/.034)<1); c=np.where((po&(np.maximum(abs(px)/.032,abs(py)/.034)>.90))[...,None],rgb('8f8b76'),c); cr=po&((abs(px)<.0055)&(abs(py)<.018)|(abs(py)<.0055)&(abs(px)<.018)); c=np.where(cr[...,None],rgb('2f8a5a'),c)
        q=M['KIT']; c=np.where(q[...,None],rgb('4a7a5c')*(.75+.4*k)[...,None],c); ky,kz=Y-.905*K,Z-.012*K; cr=q&((abs(ky)<.009)&(abs(kz)<.030)|(abs(kz)<.009)&(abs(ky)<.030)); c=np.where(cr[...,None],rgb('f0ecdc'),c)
        q=M['WICK']; th=np.arctan2(X_,Z-.205*K); w1=np.sin(th*9)*np.sign(np.sin(Y*T/.050)); c=np.where(q[...,None],rgb('b98a4e')*(.72+.30*np.sign(w1)*abs(w1)**.5+.2*k)[...,None],c); c=np.where((q&(abs(np.sin(Y*T/.050))<.22))[...,None],c*.62,c)
        q=M['BUN']; c=np.where(q[...,None],rgb('38323a')*(.70+.55*(.5+.5*np.sin((Y*1.3+X_*.8+Z)*T/.012))*k*1.6)[...,None],c)
        e=(s.at.z+.062)*K; c=mix(c,'c8705a',.22*sm(.028,.006,np.hypot(ax-.046,Y-e+.034))*f); c=mix(c,'5a4a40',.45*sm(.0024,.0010,np.hypot(X_-.034,Y-e+.030))*f); ln=lambda x0,y0,s_,w:sm(.0018,.0004,abs(Y-y0-s_*(ax-x0)))*sm(w,w*.4,abs(ax-x0-w)); c=mix(c,'9a6a54',.40*ln(.026,e-.030,-.45,.007)*f); return np.dstack([c,a])
    s.bake('baizhi',{**FOLK,'COAT':230,'WICK':150,'KIT':60,'BUN':70},paint,fingers=True)
DROP_MM=.470 # 菌母坐在泥里：整个人往下沉这么多，两条腿不要了
def shroom(s,n,at,up,h,r,cap,bone,stem='STEM',flat=.62,nu=9): # 一朵小蘑菇：杆和伞，朝 up 长
    at,N=Vector(at),Vector(up).normalized(); A=(Vector((0,0,1)) if abs(N.z)<.9 else Vector((1,0,0))).cross(N).normalized(); B=N.cross(A); top=at+N*h; s.tube(n+'s',[tuple(at-N*.02),tuple(at+N*h*.5),tuple(top)],[r*.34,r*.24,r*.20],stem,bone,5)
    P=((.02,-.10),(1.0,-.16),(1.04,.06),(.72,.48),(.01,.70)); return s.add(n+'c',s.grid(lambda u,v:(lambda q,t:tuple(top+(A*math.cos(-t)+B*math.sin(-t))*r*q[0]+N*r*flat*1.4*q[1]))(P[round(v*4)],u*T),nu,4),cap,bone)
def shelf(s,n,at,out,r,bone,m='SHELF',th=.30): # 长在身上的一片片硬菌，半圆的，上面有圈纹
    at,O=Vector(at),Vector(out).normalized(); S=Vector((0,0,1)).cross(O).normalized(); U=O.cross(S)
    P=((0,.10),(.55,.16),(1.0,.0),(.92,-.12),(0,-.30)); return s.add(n,s.grid(lambda u,v:(lambda q,a:tuple(at+(O*math.cos(a)*1.0+S*math.sin(a)*1.15)*r*q[0]+U*r*q[1]*th*3))(P[round(v*4)],-(u-.5)*math.pi*1.15),9,4),m,bone)
def blend(o,ws): # 每个顶点按位置算跟着哪几根骨头
    o.vertex_groups.clear(); G_={}
    for v in o.data.vertices:
        for b,w in ws(v.co).items():
            if w>0: (G_.get(b) or G_.setdefault(b,o.vertex_groups.new(name=b))).add([v.index],float(w),'REPLACE')
def mire_mother(): # 菌母：半截身子长在泥里的女人。大菌伞像一顶宽檐帽，长发里垂着菌丝，酒红的长裙烂成一层层菌褶盖在泥堆上，肚子撑破了裙子，里头一窝发光的孢子，肋骨像手指一样把它搂着；右胳膊化成一根长鞭似的菌须，裙摆底下还有没消化完的人
    s=Man('Female',('Body',),'Peasant'); metal(s); s.curl=.25; q=s.side; fit(s,{'Body':.30})
    rw=s.J('hand_r'); el=s.J('lowerarm_r'); rd=(rw-el).normalized(); W=1 if rw.x>0 else -1
    s.head(gape=21,hollow=1.05,ratio=.40,keep=lambda c:abs(c.x)>.140 and c.z>1.10 and not(c.x*W>0 and (c-rw).dot(rd)>-.02)); s.hair('Long','0c1210','3a4a38',.32,(0,-.004,-.002),1.07)
    # 泥里两张脸：先把头复制两份，等身子改完再摆过去。
    eaten=[]; holes_=[]
    for i in range(2):
        me=s.face.data.copy(); b=bmesh.new(); b.from_mesh(me); bmesh.ops.delete(b,geom=[f for f in b.faces if (lambda c:c.y>.03 or c.z<s.eye-.17 or abs(c.x)>.105)(f.calc_center_median())],context='FACES'); [b.verts.layers.deform.remove(l) for l in list(b.verts.layers.deform)]; b.to_mesh(me); b.free(); eaten.append(me)
    e0=s.eye
    thick(s,{'spine_01':.90,'spine_02':.94,'upperarm_l':.86,'lowerarm_l':.86,'hand_l':1.15,'upperarm_r':1.0,'lowerarm_r':1.35})
    for v in s.face.data.vertices: # 眼窝陷下去，颧骨和眉骨突出来
        c=v.co; f=c.y<-.03
        for w in(-1,1): c.y+=.005*math.exp(-((c.x-w*.031)/.017)**2-((c.z-s.eye)/.013)**2)*f
        c.x*=1-.07*math.exp(-((c.z-s.mouth+.045)/.03)**2)*f
    s.bighead(1.16); eye,mo=s.eye,s.mouth
    claws(s,'l',long=.130,r=.0115); s.solid('BONE','d8caa0'); s.solid('TOOTH','cfc08a'); s.solid('GUM','4a0d1c')
    # 胀破裙子的肚子，里头一窝孢子；底下的肋骨翻出来搂着它
    by=Vector((0,-.118,1.108)); s.loose.append(('sac','waist',tuple(by))); o=ball(s,'sac',tuple(by),(.158,.150,.168),'SAC',None,18,11); blend(o,lambda c:{'sac':1})
    for i in range(16):
        a_=i*2.4; v_=.12+.80*((i*.618)%1); d=Vector((math.cos(a_)*math.sin(v_*math.pi)*.158,-abs(math.sin(a_))*math.sin(v_*math.pi)*.150,-.168*math.cos(v_*math.pi))); r_=.020+.022*((i*.37)%1); o=ball(s,f'egg{i}',tuple(by+d*.93),(r_,)*3,'EGG',None,7,4); blend(o,lambda c:{'sac':1})
    for i in range(4):
        z=1.235-.070*i; w_=(1.0,1.14,1.14,1.0)[i]
        for g in(-1,1): s.tube(f'rib{i}{g}',[(g*.118,.040,z+.030),(g*.176*w_,-.055,z+.016),(g*.176*w_,-.170,z-.002),(g*.110*w_,-.268,z-.018),(g*(.048+.012*(i%2)),-.300,z-.034)],[.012,.0155,.014,.010,.002],'BONE','spine_02' if z>1.13 else 'spine_01',6)
    # 脖子上一串牙，底下吊着一只小骷髅
    ne=lambda t_:(.088*math.sin(t_),.006-.118*max(0,math.cos(t_))-.05*min(0,math.cos(t_)),1.440-.062*max(0,math.cos(t_))**1.5)
    s.tube('neckl',[ne(t_) for t_ in np.linspace(-2.2,2.2,17)],.0045,'VINE','spine_03',4)
    for i,t_ in enumerate(np.linspace(-1.35,1.35,13)):
        if i!=6: a_=Vector(ne(t_)); spike(s,f'nt{i}',a_,a_+Vector((0,-.010,-.034)),.0085,'BONE','spine_03',4)
    c_=Vector(ne(0))+Vector((0,-.012,-.026)); ball(s,'nsk',tuple(c_),(.024,.022,.025),'SKULL','spine_03',8,6); [ball(s,f'nse{g}',tuple(c_+Vector((g*.0095,-.0190,.001))),(.0062,.0062,.0070),'INK','spine_03',5,3) for g in(-1,1)]
    # 长发从两肩披到腰，发梢结着孢子
    for i in range(12):
        g=-1 if i%2 else 1; k_=i//2; x0=.072+.012*k_; y0=.035-.028*k_; L=.40+.10*((i*.37)%1)-.03*k_; P=[Vector((g*x0,y0,eye+.02)),Vector((g*(x0+.030),y0-.004,eye-.10)),Vector((g*(x0+.048+.010*k_),y0-.030-.016*k_,eye-.24)),Vector((g*(x0+.040+.012*k_),y0-.050-.022*k_,eye-.24-L*.42)),Vector((g*(x0+.052+.008*k_),y0-.055-.020*k_,eye-.24-L*.75))]
        o=s.tube(f'lock{i}',[tuple(p) for p in P],[.018,.022,.019,.013,.002],'LOCK',None,6); blend(o,lambda c:(lambda a_:{'Head':a_,'spine_03':1-a_})(float(sm(eye-.22,eye-.08,c.z)))); ball(s,f'tip{i}',tuple(P[-1]),(.0105,.0105,.015),'EGG','spine_03',5,4)
    # 菌伞：往下耷拉的大帽子，歪着扣在头上，底下是发光的菌褶。三种破损各做一份。
    C=Vector((0,.045,eye+.098)); R=(.375,.350); tilt=Matrix.Rotation(math.radians(8*W),4,'Y')@Matrix.Rotation(math.radians(-15),4,'X')
    PR=((0,.215),(.17,.200),(.33,.128),(.60,.098),(.84,.050),(1.0,-.030),(.965,-.046)); PG=((.965,-.046),(.72,.022),(.40,.040),(.16,.010))
    rim=lambda t:1+.075*math.sin(3*t+.6)+.050*math.sin(7*t)+.035*math.sin(12*t+1)
    def capp(t,p,drop=0): t=(t+math.pi)%T-math.pi; k=p[0]; w=rim(t)*k; return tuple(C+tilt@Vector((R[0]*w*math.sin(t),-R[1]*w*math.cos(t),p[1]-.085*k**3*(.5+.5*math.sin(5*t+1))*(1-.65*math.exp(-(t/.7)**4))-drop)))
    def capmesh(n,holes,cut=None):
        for nm,PP,m in(('top',PR,'CAP'),('gill',PG,'GILL')):
            nv=len(PP)-1; me=s.grid(lambda u,v:capp(-u*T,PP[round(v*nv)]) if nm=='top' else capp(-u*T,PP[round(v*nv)]),32,nv); o=s.add(f'{nm}{n}',me,m,'Head'); b=bmesh.new(); b.from_mesh(me)
            def gone(f): c=tilt.inverted()@(f.calc_center_median()-C); t=math.atan2(c.x,-c.y); r=math.hypot(c.x/R[0],c.y/R[1]); return any(abs((t-a+math.pi)%T-math.pi)<w*(.35+.65*sm(d-.05,1.0,r)) and r>d+.05*math.sin(t*23) for a,w,d in holes)
            bmesh.ops.delete(b,geom=[f for f in b.faces if gone(f)],context='FACES'); b.to_mesh(me); b.free()
    HOLES={0:[(W*-.95,.10,.80)],1:[(W*-.95,.10,.80),(W*.75,.50,.34),(3.5,.35,.6)],2:[(W*-1.0,.62,.42),(W*.75,.85,.26),(3.4,.9,.40)]}
    for n in(0,1,2): capmesh(n,HOLES[n])
    for n in(0,1,2): # 伞面上的疣
        rs=np.random.RandomState(4)
        for i in range(26):
            t=(.5,2.6,-2.0)[i%3]+rs.normal()*.30; f=np.clip((.55,.62,.50)[i%3]+rs.normal()*.13,.1,.93); r_=rs.uniform(.008,.034)
            if any(abs((t-a+math.pi)%T-math.pi)<w+.12 and f>d-.12 for a,w,d in HOLES[n]): continue
            j=max(k for k in range(5) if PR[k][0]<=f); a_,b_=PR[j],PR[j+1]; h=(f-a_[0])/(b_[0]-a_[0]); p=capp(t,(f,a_[1]+(b_[1]-a_[1])*h)); ball(s,f'wart{n}_{i}',p,(r_,r_,r_*.62),'WART','Head',5,3)
    for n in(0,1): # 伞边垂下来的菌丝，正脸前面留空
        rs=np.random.RandomState(9)
        for i in range(17):
            t=-math.pi+(i+.5)/17*T; L=rs.uniform(.13,.33)
            if abs(t)<.62: L*=.35
            if any(abs((t-a+math.pi)%T-math.pi)<w+.05 for a,w,d in HOLES[n]): continue
            p=Vector(capp(t,(.93,-.030))); s.tube(f'hang{n}_{i}',[tuple(p),tuple(p+Vector((.006*math.sin(i*2),0,-L*.55))),tuple(p+Vector((.014*math.sin(i*2),.0,-L)))],[.0070,.0045,.0030],'VINE','Head',4); ball(s,f'drip{n}_{i}',tuple(p+Vector((.014*math.sin(i*2),0,-L-.008))),(.0115,.0115,.017),'EGG','Head',4,3)
    # 肩膀和后背：一层层硬菌、一丛小蘑菇
    a=s.J('upperarm_l'); X=1 if a.x>0 else -1
    for i,(dx,dy,dz,o_,r) in enumerate((( .030,-.045,.090,(X*.75,-.55,.12),.115),(.055,.030,.075,(X,.10,.05),.130),(.052,-.020,-.010,(X,-.35,-.02),.098),(-.030,.070,.110,(X*.5,.80,.10),.120))): shelf(s,f'she{i}',(a.x+X*dx*.6,a.y+dy*.8,a.z+dz*.7),o_,r*.72,'clavicle_l')
    for i in range(9): t=i*2.4; rr=.020+.055*((i*.37)%1); b0=(W*(.150+rr*math.cos(t)*1.1),.030+rr*math.sin(t),1.440-.10*abs(rr*math.cos(t))); shroom(s,f'sm{i}',b0,(W*.35+math.cos(t)*.45,math.sin(t)*.5,1),.05+.07*((i*.61)%1),.022+.020*((i*.47)%1),'CAPS' if i%3 else 'EGG','spine_03')
    for i in range(8): t=i*2.4; b0=(.095*math.sin(t*1.7),.108+.010*(i%3),1.10+.022*i); shroom(s,f'bk{i}',b0,(.5*math.sin(t*1.7),1,.55),.05+.05*((i*.61)%1),.028+.026*((i*.47)%1),'CAPS' if i%4 else 'EGG','spine_03' if b0[2]>1.26 else 'spine_02',nu=8)
    # 身子底下的泥堆：上头跟着胯动，下头不动。
    s.loose.append(('mound','',(0,.03,.543))); g0=.543
    MP=((1.085,.150),(1.030,.178),(.950,.250),(.850,.345),(.740,.470),(.640,.610),(.560,.760),(.525,.800)); lump=lambda t,z:1+.085*math.sin(5*t+z*9)+.060*math.sin(9*t-z*14+1)+.035*math.sin(17*t+z*31)
    def hill(t,j): z,r=MP[j]; k=1+(lump(t,z)-1)*min(1,(1.085-z)/.16); return (r*k*math.sin(t),.030-r*k*.94*math.cos(t),z+.020*math.sin(6*t+z*17)*(z>.60)*(z<1.0))
    o=s.add('hill',s.grid(lambda u,v:hill(-u*T,round(v*7)),44,7),'MUD',None); up=lambda z:float(sm(.80,1.06,z)); blend(o,lambda c:{'mound':1-up(c.z),'spine_01':up(c.z)*.5,'pelvis':up(c.z)*.5})
    def skin(t,z): # 泥堆表面上的点
        j=max(k for k in range(len(MP)) if MP[k][0]>=z); j=min(j,len(MP)-2); h=(MP[j][0]-z)/(MP[j][0]-MP[j+1][0]); return Vector(hill(t,j)).lerp(Vector(hill(t,j+1)),h)
    rs=np.random.RandomState(21)
    for i in range(13): # 粗根从腰上盘下来，伸到泥外面去
        t=i/13*T+rs.uniform(-.15,.15); tw=rs.uniform(-.5,.5); P=[skin(t,.86)]
        for z,k in((.80,.30),(.72,.55),(.65,.80),(.585,1.0)): p=skin(t+tw*k,z); P.append(p+Vector((p.x,p.y-.03,0)).normalized()*.016)
        d=Vector((P[-1].x,P[-1].y-.03,0)).normalized(); e=P[-1]; P+=[e+d*.10+Vector((0,0,-.015)),e+d*.21+Vector((d.y*.07*(1 if i%2 else -1),-d.x*.07*(1 if i%2 else -1),-.050))]; r=rs.uniform(.024,.040)
        o=s.tube(f'root{i}',[tuple(p) for p in P],[r*.55,r*.85,r,r*1.05,r,r*.75,r*.12],'ROOT',None,7); blend(o,lambda c:{'mound':1-up(c.z),'spine_01':up(c.z)*.5,'pelvis':up(c.z)*.5})
    # 烂裙子：三层荷叶边，像一层层菌褶盖在泥堆上，前面开着衩
    rs=np.random.RandomState(21)
    def tier(n,z0,z1,r0,r1,am,lob,ph,slit=0.):
        def f(u,v):
            t_=-math.pi+slit+(2*math.pi-2*slit)*u+math.pi; w_=(r0+(r1-r0)*v**.80)*(1+am*1.5*v*math.sin(lob*t_+ph)); return (w_*math.sin(t_),.025-w_*.94*math.cos(t_),z0+(z1-z0)*v**1.35+.030*v*v*math.sin(lob*t_+ph+1))
        o=s.add(n,s.grid(f,60,4),'GOWN',None); blend(o,lambda c:{'mound':1-up(c.z),'spine_01':up(c.z)*.5,'pelvis':up(c.z)*.5})
    tier('tierc',.890,.660,.330,.720,.060,13,2.,.16); tier('tierb',.980,.800,.215,.560,.060,11,1.,.10); tier('tiera',1.065,.930,.140,.400,.055,9,0.)
    for i in range(26): # 泥堆上的蘑菇
        t=rs.uniform(-math.pi,math.pi); z=rs.uniform(.575,.675); p=skin(t,z)
        if abs(t)<.7 or abs(t)<1.2 and i%3==0: continue
        n_=Vector((p.x,p.y-.03,.55*math.hypot(p.x,p.y))); r=rs.uniform(.022,.060); shroom(s,f'mu{i}',p,n_+Vector((0,0,.2)),r*rs.uniform(1.1,2.0),r,'CAPS' if i%3 else 'EGG','mound',nu=8)
    for i,(t,z) in enumerate(((-1.5,.66),(-1.38,.60),(1.62,.64),(2.55,.66),(2.7,.60))): p=skin(t,z); shelf(s,f'ms{i}',p,(p.x,p.y-.03,.10),.125-.012*(i%3),'mound')
    # 没消化完的人：两张脸、三只伸出来的手，还有白骨
    for i,(t,z,k,ro,ti) in enumerate(((.50,.625,1.12,-16,18),(-.62,.620,1.08,20,10))):
        me=eaten[i]; p=skin(t,z); o=s.add(f'eat{i}',me,'SKIN','mound'); s.name(o,'DEAD'); hp=[(min((v.co for v in me.vertices),key=lambda c:math.hypot(c.x-x_,c.z-z_)+.3*max(0,c.y+.05)).copy(),r_) for x_,z_,r_ in((-.032,e0,.025),(.032,e0,.025),(0,s.mouth-.012,.030))]; s.thin(o,.34); X_m=(Matrix.Translation(p+Vector((p.x,p.y-.03,0)).normalized()*.045)@Matrix.Rotation(t,4,'Z')@Matrix.Rotation(math.radians(-ti-34),4,'X')@Matrix.Rotation(math.radians(ro),4,'Y')@Matrix.Scale(k,4)@Matrix.Translation(-Vector((0,-.02,e0-.03)))); me.transform(X_m); holes_+=[(X_m@h,r_*k) for h,r_ in hp]
    s.tex['DEAD']=s.tex['SKIN'].copy()
    for i,(t,z,d) in enumerate(((.02,.665,(.06,-.80,.62)),(-1.12,.620,(-.75,-.50,.55)),(1.05,.610,(.80,-.62,.42)))):
        p=skin(t,z); D=Vector(d).normalized(); S=D.cross(Vector((0,0,1))).normalized(); U=S.cross(D); w=p+D*.150; s.tube(f'arm{i}',[tuple(p-D*.04),tuple(p+D*.03),tuple(p+D*.10),tuple(w),tuple(w+D*.045),tuple(w+D*.070)],[.036,.035,.028,.021,.031,.026],'GREY','mound',7)
        for j in range(4): b0=w+D*.060+S*(.018*(j-1.5)); c0=S*(.012*(j-1.5)); s.tube(f'fin{i}{j}',[tuple(b0),tuple(b0+D*.036+c0+U*.012),tuple(b0+D*.056+c0*1.6-U*.006),tuple(b0+D*.062+c0*1.8-U*.030)],[.0095,.0088,.0072,.0045],'GREY','mound',5)
        b0=w+D*.022+S*.028; s.tube(f'th{i}',[tuple(b0),tuple(b0+D*.030+S*.026),tuple(b0+D*.052+S*.030-U*.012)],[.0100,.0085,.0045],'GREY','mound',5)
    for i,(t,z) in enumerate(((-.22,.615),(1.75,.63),(-2.0,.64),(.86,.585))): # 骷髅头
        p=skin(t,z); N=Vector((p.x,p.y-.03,.02)).normalized(); r=.066; ball(s,f'sk{i}',tuple(p+N*.018+Vector((0,0,.015))),(r*.94,r,r*.95),'SKULL','mound',10,7); s.box(f'skj{i}',tuple(p+N*.050+Vector((0,0,-.040))),(r*.48,r*.36,r*.34),'BONE','mound',(0,0,math.degrees(math.atan2(N.x,-N.y))),.2); S=N.cross(Vector((0,0,1))).normalized()
        for g in(-1,1): ball(s,f'ske{i}{g}',tuple(p+N*(.018+r*.86)+S*g*r*.40+Vector((0,0,.012))),(r*.24,r*.24,r*.27),'INK','mound',6,4)
        ball(s,f'skn{i}',tuple(p+N*(.018+r*.98)+Vector((0,0,-.014))),(r*.10,r*.10,r*.16),'INK','mound',5,3)
    # 右胳膊化成的菌须：小臂上缠满根，手腕往外是六节长鞭，尖上一根骨钩。
    SEG=.170; pt=lambda f:rw+rd*(f*SEG)
    bpy.context.view_layer.objects.active=s.rig; s.rig.select_set(True); bpy.ops.object.mode_set(mode='EDIT') # 菌须接在小臂骨头上，摆站姿时才会一起放下来
    for i in range(7): e_=s.rig.data.edit_bones.new(f'whip{i}'); I_=s.rig.matrix_world.inverted(); e_.head=I_@pt(i); e_.tail=I_@pt(i+.8); e_.parent=s.rig.data.edit_bones['lowerarm_r']
    bpy.ops.object.mode_set(mode='OBJECT'); sh=s.J('upperarm_r'); down=Euler((0,math.radians(-DROP),0)).to_matrix()
    for i in range(7): s.loose.append((f'whip{i}','',tuple(sh+down@(pt(i)-sh))))
    n=24; o=s.tube('whip',[tuple(el.lerp(rw,.30)),tuple(el.lerp(rw,.70))]+[tuple(pt(6.0*i/n)) for i in range(n+1)],[.036,.050]+[(.060-.043*(i/n)**.8)*(1.10 if i%2 else .90) for i in range(n+1)],'WHIP',None,9)
    def ww(c):
        f=(c-rw).dot(rd)/SEG
        if f<0: k=float(sm(-.9,.0,f)); return {'lowerarm_r':1-k,'whip0':k}
        j=min(int(f),5); k=float(sm(.15,.85,f-j)); return {f'whip{j}':1-k,f'whip{j+1}':k}
    blend(o,ww); sd=rd.cross(Vector((0,1,0))).normalized(); fr_=rd.cross(sd)
    for i in range(3): # 几根细须绕着主须长
        o=s.tube(f'wv{i}',[tuple((pt(-1.6+6.6*j/22))+(sd*math.cos(j*.75+i*2.1)+fr_*math.sin(j*.75+i*2.1))*(.063-.042*(j/22)**.8)) for j in range(23)],[.004]+[.0115-.0060*j/22 for j in range(1,22)]+[.002],'ROOT',None,5); blend(o,ww)
    for i in range(13): # 倒刺和发光的脓包
        f=.3+5.2*i/12; r=(.060-.043*(f/6)**.8); t=i*2.4; d=sd*math.cos(t)+fr_*math.sin(t); p=pt(f)+d*r*.9
        o=spike(s,f'th_{i}',p,p+d*(.075-.030*i/12)+rd*.030,.015,'BONE',None,5) if i%3 else ball(s,f'pus{i}',tuple(p),(.030-.010*i/12,)*3,'EGG',None,7,5); blend(o,ww)
    o=s.tube('hook',[tuple(pt(5.85)),tuple(pt(6.15)),tuple(pt(6.5)+fr_*.035),tuple(pt(6.72)+fr_*.100)],[.020,.030,.020,.002],'BONE',None,6); blend(o,lambda c:{'whip6':1})
    for m in('MUD','ROOT','WHIP','CAP','GILL','SHELF','SAC','EGG','SKULL','GREY','CAPS','GOWN','LOCK'): s.tex[m]=np.ones((160,160,4))
    s.tex['GOWN'][...,:3]=np.linspace(1,0,160)[:,None,None] # 灰度记着离裙腰多远
    s.solid('STEM','cfc6a4'); s.solid('WART','c9b56a'); s.solid('VINE','8a7c62'); s.solid('INK','120a10')
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); GV=img[...,:1].copy(); ax=abs(X_); fr=Z<0; g=noise3(P,30,81,2); up_=np.clip(n[...,1],0,1)
        c=flesh(c,P,M,k,k2,'aab292','46404e',raw='7a4058',vein='5a3a68',veins=.50); sk=M['SKIN']
        wr=sk&(X_*W>.17*K); c=mix(c,'2c1c2c',.85*sm(J['fore_L'][1]-.02,J['hand_L'][1]-.01,Y)*wr)
        # 酒红的裙子，肚子那儿撑破了，边上发黑
        B=M['CLOTH']; l=np.clip(lum(c)/.42,.45,1.3); c=np.where(B[...,None],rgb('7c2038')*(l*(.78+.36*k))[...,None],c); lace=B&(Y>1.215)&(np.sin(np.arctan2(X_,-Z)*40)*np.sin(Y*330)>.1); c=mix(c,'4c1428',.45*lace); d=np.hypot(X_/.150,(Y-by.z*K)/.158); tear=B&fr&(d+.16*(k2-.5)<1.); c=mix(c,'1c0810',.9*sm(1.40,1.0,d+.2*(k2-.5))*B*fr); a[tear]=0; c=mix(c,'3a2a22',.55*sm(.60,.72,noise3(P,11,83))*B)
        q=M['GOWN']; tv=GV[...,0]; th=np.arctan2(X_,-(Z-.025*K)); pl=.5+.5*np.sin(th*44+2*k); c=np.where(q[...,None],(rgb('8e2440')*(1-tv)[...,None]+rgb('4c1c3a')*tv[...,None])*(.42+.50*pl+.30*k)[...,None],c); c=mix(c,'2a1a18',.45*sm(.52,.68,noise3(P,9,84))*q); c=mix(c,'e0a868',.8*sm(.80,.83,tv)*sm(.93,.90,tv)*q); c=mix(c,'2c0e20',.9*sm(.92,.95,tv)*q); a[q&(tv>.90+.10*np.sin(th*31)+.12*(k2-.5))&(tv>.80)]=0; a[q&(tv<.80)&(k>.725)]=0
        q=M['LOCK']; c=np.where(q[...,None],rgb('2c3a2e')*(.55+.9*(.5+.5*np.sin((Y*2+X_*3)*T/.030))*k)[...,None],c)
        e=M['EYES']; c=np.where(e[...,None],rgb('fff06a'),c); a[e]=.75
        dd=np.min([np.hypot((X_-w*.031*K*s.big)/1.2,Y-eye*K) for w in(-1,1)],0)/s.big; c=mix(c,'140810',.97*sm(.026,.012,dd)*sk*fr); lid=sk&fr&(np.min([abs(Y-(eye+.020)*K-.10*(ax-.031*K*s.big)) for _ in(0,)],0)<.0026)&(ax>.010)&(ax<.062); c=mix(c,'1a1016',.0*lid); run=sk&fr&(abs(ax-.034*K*s.big-.002*np.sin(Y*120))<.0042)&(Y<eye*K)&(Y>(mo-.035)*K); c=mix(c,'1a0c18',.85*run); br=sk&fr&(abs(Y-(eye+.037)*K+.30*abs(ax-.036))<.0030)&(ax>.012)&(ax<.060); c=mix(c,'1a1416',.9*br); dm=np.hypot(X_/1.2,Y-(mo-.030)*K); c=mix(c,'4a0c20',.90*sm(.034,.022,np.hypot(X_/1.12,(Y-(mo-.020)*K)/1.12))*sk*fr)
        q=M['CAP']; th=np.arctan2(X_-C.x*K,-(Z-C.y*K)); r_=np.hypot(X_,Z-C.y*K)/(R[0]*K); st=.5+.5*np.sin(th*31+6*k); cc=(rgb('8e2f2a')*(1-sm(.45,1.0,r_+.25*(k-.5)))[...,None]+rgb('4e2444')*sm(.45,1.0,r_+.25*(k-.5))[...,None])*(.72+.30*k+.22*st*sm(.4,.9,r_))[...,None]; c=np.where(q[...,None],cc,c); c=mix(c,'e8b060',.55*sm(.62,.70,g)*q*sm(.95,.5,r_)); c=mix(c,'1a0e18',.9*sm(.80,1.02,r_+.30*(k-.5))*q); c=mix(c,'c8a86a',.75*sm(.020,.006,abs(noise3(P,9,95,2)-.5))*q*sm(1.,.6,r_))
        q=M['GILL']; gl=np.sin(th*46); c=np.where(q[...,None],rgb('e8c890')*(.42+.40*np.clip(gl,-.4,1))[...,None],c); hot=q&(gl<-.45)&(r_<.93); c=np.where(hot[...,None],rgb('c8ff4a'),c); a[hot]=.75
        q=M['SHELF']; ring=.5+.5*np.sin(np.hypot(n[...,0],n[...,2])*0+Y*0+(ax*.9+abs(Z)*.9)*T/.030+3*k); c=np.where(q[...,None],(rgb('d88a3a')*(ring)[...,None]+rgb('7a3a26')*(1-ring)[...,None])*(.65+.5*np.clip(n[...,1]*.8+.4,0,1))[...,None],c); c=mix(c,'f0dcb0',.8*sm(-.2,-.6,n[...,1])*q)
        q=M['CAPS']; c=np.where(q[...,None],(rgb('8a5a78')*(1-k)[...,None]+rgb('4e3658')*k[...,None])*(.62+.62*np.clip(n[...,1]*.7+.4,0,1))[...,None],c); c=mix(c,'d8c08a',.8*sm(.60,.70,noise3(P,50,85,1))*q)
        q=M['SAC']; vn=abs(noise3(P,16,86,2)-.5); c=np.where(q[...,None],rgb('d4ff52')*(.70+.35*k)[...,None],c); c=mix(c,'6a4a1c',.95*sm(.034,.014,vn)*q); sd_=1-abs(n[...,2]); tp=np.clip(sm(.45,.95,sd_)+sm(.02,.10,Y-by.z*K),0,1); c=mix(c,'8a4a5a',.85*tp*q); a[q&(vn>.022)&(tp<.30)]=.75
        q=M['EGG']; c=np.where(q[...,None],rgb('d8f04a')*(1-.35*sm(.2,-.6,n[...,1]))[...,None],c); c=mix(c,'fbffc0',sm(.45,.80,n[...,1])*q); a[q]=.75
        q=M['MUD']; c=np.where(q[...,None],(rgb('4a3a2a')*(1-k)[...,None]+rgb('6e5a3a')*k[...,None])*(.55+.62*np.clip(n[...,1]*.9+.35,0,1))[...,None],c); c=mix(c,'5e7034',.8*sm(.50,.62,noise3(P,8,87)+.18*(n[...,1]-.4))*q); c=mix(c,'2a1e16',.6*sm(.060,.0,abs(noise3(P,12,88,2)-.5))*q); wet=q&(abs(noise3(P,7,89,2)-.5)<.010)&(Y>.56*K); c=mix(c,'a8c83a',.8*sm(.034,.006,abs(noise3(P,7,89,2)-.5))*(Y>.56*K)*q)
        q=M['ROOT']; c=np.where(q[...,None],rgb('7a6248')*(.55+.35*k+.40*np.clip(n[...,1]*.8+.3,0,1))[...,None],c); c=mix(c,'8a9a4a',.5*sm(.58,.70,g)*q)
        q=M['WHIP']; c=np.where(q[...,None],(rgb('8a5a5a')*(1-k)[...,None]+rgb('5a3a52')*k[...,None])*(.70+.5*g)[...,None],c); c=mix(c,'2a1626',.8*sm(.030,.010,abs(noise3(P,14,90,2)-.5))*q)
        q=M['DEAD']; l=lum(c)[...,None]; dc=rgb('54604e')+(rgb('a8ae90')-rgb('54604e'))*np.clip(l*2.0-.1,0,1.2); c=np.where(q[...,None],dc*(.75+.4*k)[...,None],c); c=mix(c,'4a3a28',.75*sm(.50,.66,noise3(P,14,91))*q)
        for h,r_ in holes_: c=mix(c,'120a0c',sm(1.2,.85,np.linalg.norm(P-G(h),axis=-1)/(r_*K))*q)
        q=M['GREY']; c=np.where(q[...,None],rgb('8e967a')*(.60+.55*k)[...,None],c); c=mix(c,'4a3a28',.7*sm(.52,.66,noise3(P,18,92))*q)
        q=M['SKULL']; c=np.where(q[...,None],rgb('dccfa8')*(.70+.40*k)[...,None],c); c=mix(c,'6a5a34',.6*sm(.55,.68,noise3(P,20,93))*q)
        return np.dstack([c,a])
    def lumps(n,m):
        for h in('top','gill','wart','hang','drip'):
            if n.startswith(h): return 'cap_'+n[len(h)]
        return 'whip' if n.startswith(('whip','wv','th_','pus','hook')) else 'shelf' if n.startswith('she') else 'all'
    s.bake('mire_mother',{'SKIN':440,'CLOTH':230,'GOWN':250,'HAIR':110,'LOCK':60,'EYES':8,'GUM':16,'TOOTH':8,'MUD':250,'CAP':280,'GILL':220,'WHIP':150,'ROOT':110,'SAC':150,'EGG':40,'SHELF':90,'CAPS':60,'DEAD':150,'GREY':70,'SKULL':56,'BONE':8,'STEM':8,'WART':8,'VINE':8,'INK':8},paint,fingers=True,parts=lumps)
    f=f'{WORK}/crew/mire_mother.json'; d=json.load(open(f)) # 整个人往下沉
    for p in d['p']: p[1]=round(p[1]-DROP_MM,5)
    for b in d['bones']: b[3]-=DROP_MM
    json.dump(d,open(f,'w'))
if __name__=='__main__':
    for n in sys.argv[1:]: globals()[n]()
