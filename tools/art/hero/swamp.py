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
if __name__=='__main__':
    for n in sys.argv[1:]: globals()[n]()
