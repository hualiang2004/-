# 洗车房巢穴里睡着的三种丧尸：洗车工、滚刷人、擦车工。用法和 people.py 一样，见 crew.sh
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from people import *
from PIL import ImageDraw
RED,BLUE='ac2c1e','22548f' # 滚刷毛条的红蓝，比场地里那两根亮一点，黑屋子里才认得出
def white(s,*ms):
    for m in ms: s.tex[m]=np.ones((128,128,4))
def blob(s,n,L,m,bone): # 一堆泡沫：大大小小的圆球叠在一起
    for i,(x,y,z,r) in enumerate(L): ball(s,f'{n}{i}',(x,y,z),(r,r,r*.92),m,bone,6,4)
def strips(s,n,L,m,bone): # 一把毛条合成一张网格。L 里每条是 (点, 宽, 宽的方向)，两面都有，尾巴收窄
    vs,fs=[],[]
    for pts,w,d in L:
        P=[Vector(p) for p in pts]; d=Vector(d).normalized(); k=len(P); b=len(vs)
        for i,p in enumerate(P): t=(P[min(i+1,k-1)]-P[max(i-1,0)]).normalized(); N=t.cross(d).normalized(); q=w*(.55 if i==0 else 1 if i<k-1 else .72); vs+=[tuple(p-d*q),tuple(p-N*w*.28),tuple(p+d*q),tuple(p+N*w*.28)]
        for i in range(k-1): fs+=[(b+i*4+j,b+i*4+(j+1)%4,b+i*4+4+(j+1)%4,b+i*4+4+j) for j in range(4)]
        fs.append(tuple(range(b+k*4-4,b+k*4)))
    me=bpy.data.meshes.new(n); me.from_pydata(vs,[],fs); me.uv_layers.new(name='UVMap'); u=me.uv_layers[0]
    b=bmesh.new(); b.from_mesh(me); bmesh.ops.recalc_face_normals(b,faces=b.faces); b.to_mesh(me); b.free()
    # 贴图横着是沿毛条从根到梢，竖着是第几条，各条深浅不一样。
    row=[]; [row.extend([(i/(len(q[0])-1),(j+.5+o)/len(L)) for i in range(len(q[0])) for o in(-.4,-.1,.4,.1)]) for j,q in enumerate(L)]
    for l in me.loops: me.uv_layers[0].data[l.index].uv=row[l.vertex_index]
    return s.add(n,me,m,bone,False)
def felt(h,n=48,seed=1): # 毛条的颜色：根上发黑发霉，梢上亮，一条一个深浅
    r=np.random.RandomState(seed); u=np.linspace(0,1,64)[None,:,None]; k=r.uniform(.62,1.18,(n,1,1)); c=rgb(h)*k*(.42+.80*u**.7)*r.uniform(.86,1.1,(n,64,1)); return np.dstack([np.clip(c,0,1),np.ones((n,64))])
def logo(P,cx,cy,w): # 招牌上那辆冒泡的小汽车，正面看
    im=Image.new('L',(256,160),0); d=ImageDraw.Draw(im); d.rounded_rectangle((26,82,230,122),10,fill=255); d.polygon([(66,84),(84,46),(176,46),(200,84)],fill=255); d.rectangle((92,55,126,80),fill=0); d.polygon([(134,55),(170,55),(184,80),(134,80)],fill=0)
    for x in(74,184): d.ellipse((x-23,100,x+23,146),fill=0); d.ellipse((x-17,106,x+17,140),fill=255); d.ellipse((x-7,116,x+7,130),fill=0)
    for x,y,r in((30,40,13),(52,18,9),(206,24,14),(236,50,9),(120,20,11),(12,66,7),(232,10,6)): d.ellipse((x-r,y-r,x+r,y+r),fill=255); d.ellipse((x-r*.45,y-r*.5,x+r*.1,y+r*.05),fill=90)
    a=np.asarray(im)/255.; u=((P[...,0]-cx)/w+.5)*255; v=(.5-(P[...,1]-cy)/(w*.625))*159; ok=(u>=0)&(u<255)&(v>=0)&(v<159); return a[np.clip(v,0,159).astype(int),np.clip(u,0,255).astype(int)]*ok
def suds(c,P,n,on,seed,pink=None): # 泡沫：白里透着一点蓝紫，满是小泡，挨着嘴的地方是血沫
    b=noise3(P,75,seed,1); u=np.clip(.5+.5*n[...,1],0,1); z=rgb('6d8794')+(rgb('e6eef0')-rgb('6d8794'))*u[...,None]; z=mix(z,'c9b2e6',.6*sm(.50,.70,noise3(P,20,seed+1))); z=mix(z,'6f8a9c',.65*sm(.62,.72,b)); c=np.where(on[...,None],z,c)
    return c if pink is None else mix(c,'c8545a',pink*on)
def rot2(c,P,on,k,k2,seed): # 泡烂的皮：一块块掉了皮的红肉，边上发白起皱
    q=noise3(P,9,seed); c=mix(c,'d9d6c4',.7*sm(.565,.60,q)*on); c=mix(c,'9a2f28',.95*sm(.60,.63,q)*on); return mix(c,'4a1012',.7*sm(.655,.70,q)*sm(.3,.6,k2)*on)

def washer(): # 洗车工：地板刷的刷头钉在头皮上当鸡冠头，水管勒进脖子、缠着胳膊，右手跟高压水枪长成一团肉，张着嘴往外淌泡沫。胶皮围裙上印着店里那辆小汽车，脚上黄胶靴，背着洗车液桶
    s=ghoul(colors=('a24a2c','7e3c28','c79a1e'),gape=30,hollow=1.4,big=1.15,fits={'Body':.22,'Feet':.10,'Legs':.75}); E,Mo,q=s.eye,s.mouth,s.side; R_=np.random.RandomState(3); thick(s,{'spine_01':1.12,'spine_02':1.08})
    # 刷头：木板钉在头顶，三排毛，红白蓝。
    p=lambda R,t,x=0.:(x,.020-R*.150*math.cos(t+.35),E+.050+R*.125*math.sin(t+.35)); T_=np.linspace(.30,2.35,8)
    s.tube('deck',[p(1.03,t) for t in T_],[.020]+[.036]*6+[.020],'WOOD','Head',5)
    for j,m in enumerate(('REDS','WHITES','BLUES')): x_=(j-1)*.021; strips(s,'mo'+m,[([p(1.15,t,x_),p(1.45,t+.02*(j-1),x_*1.6),p((1.86 if j==1 else 1.72)+R_.uniform(-.08,.08),t+R_.uniform(-.05,.05),x_*2.4+R_.uniform(-.008,.008))],.017,(0,math.sin(t+.35),math.cos(t+.35))) for t in np.linspace(.32,2.33,11)],m,'Head')
    for i,t in enumerate((.42,1.3,2.2)):
        for w in(-1,1): s.tube(f'nl{i}{w}',[p(1.02,t,w*.030),p(1.19,t,w*.044)],[.006,.009],'STEEL','Head',5)
    # 水管：背后的桶出来，绕脖子两圈，顺着右胳膊缠下去，接到枪上。
    a=s.J('neck_01'); h=[(a.x+(.098-.004*i/22)*math.sin(t),a.y-.016-.092*math.cos(t),a.z+.010+.060*i/22) for i,t in enumerate(np.linspace(-2.6,-2.6+2*T,23))]; s.tube('noose',h,.0185,'HOSE','neck_01',6)
    s.tube('feed',[(-q*.03,.215,1.50),(-q*.03,.215,1.585),(-q*.045,.150,1.625),h[0]],.0185,'HOSE','spine_03',6)
    g=along(s,'upperarm_r','lowerarm_r'); s.tube('ha',[g(.12+.80*i/13,.078*math.cos(i*T/6.2),.078*math.sin(i*T/6.2)) for i in range(14)],.0175,'HOSE','upperarm_r',6)
    s.tube('hc',[h[-1],(-q*.130,-.070,1.565),(-q*.185,-.060,1.530),tuple(Vector(s.J('upperarm_r'))+Vector((0,-.070,-.010)))],.0175,'HOSE','clavicle_r',6)
    g=along(s,'lowerarm_r','hand_r'); s.tube('hb',[g(-.02+.95*i/12,.066*math.cos(i*T/5.4+.6),.066*math.sin(i*T/5.4+.6)) for i in range(13)]+[g(1.30,-.030,-.055),g(1.42,0,-.030)],.0175,'HOSE','lowerarm_r',6)
    # 水枪：肉从手上长过去包住枪身，长枪管，喷头上挂着泡沫。
    s.tube('gun',[g(1.12),g(1.18),g(1.62),g(1.68)],[.034,.048,.040,.026],'YEL','hand_r',7); s.tube('lance',[g(1.60),g(2.75),g(2.78),g(2.98)],[.0145,.0145,.028,.040],'STEEL','hand_r',7); s.tube('mouthp',[g(2.975),g(2.985)],[.032,.030],'BLACK','hand_r',7); s.tube('lgrip',[g(1.95),g(2.18)],.024,'BLACK','hand_r',6)
    s.tube('trig',[g(1.30,0,-.035),g(1.36,0,-.095),g(1.28,0,-.120)],[.014,.013,.010],'BLACK','hand_r',5)
    for i,t in enumerate(np.linspace(0,T,6)[:-1]): c_,s_=math.cos(t),math.sin(t); s.tube(f'grow{i}',[g(.92,.036*c_,.036*s_),g(1.18,.056*c_,.056*s_),g(1.42+.08*(i%2),.050*math.cos(t+.5),.050*math.sin(t+.5)),g(1.66+.13*(i%2),.034*math.cos(t+.9),.034*math.sin(t+.9))],[.018,.021,.016,.003],'MEAT','hand_r',5)
    blob(s,'fg',[(*g(3.05),.040),(*g(3.12,.020,-.040),.030),(*g(3.02,-.030,-.036),.026)],'FOAM','hand_r')
    # 嘴里的泡沫，一路淌到胸口。
    blob(s,'fm',[(0,-.130,Mo-.030,.030),(.032,-.124,Mo-.038,.019),(-.030,-.126,Mo-.050,.022),(.008,-.142,Mo-.064,.023),(-.016,-.146,Mo-.088,.015),(.010,-.150,Mo-.104,.017),(.002,-.152,Mo-.134,.011)],'FOAM','Head'); blob(s,'fc',[(.010,-.186,1.405,.036),(-.040,-.176,1.392,.028),(.052,-.172,1.375,.025),(.0,-.196,1.350,.024),(q*.165,.0,1.535,.048),(q*.205,-.030,1.505,.034),(q*.135,-.055,1.535,.032)],'FOAM','spine_03')
    # 背上的洗车液桶。
    s.tube('jug',[(0,.225,1.125),(0,.225,1.145),(0,.225,1.400),(0,.225,1.445),(-q*.03,.225,1.475)],[.080,.098,.098,.070,.030],'JUG','spine_03',9)
    for i,z_ in enumerate((1.185,1.375)): s.tube(f'js{i}',[(.178*math.sin(t),.030-(.190 if math.cos(t)>0 else .300)*math.cos(t),z_) for t in np.linspace(0,T,15)],.010,'BLACK','spine_03',4)
    # 胶皮围裙，下摆跟着腿走。
    ap=lambda u,v:(lambda t,Q:((.196+.05*max(0,.95-Q))*math.sin(t),-.004-(.186+.030*math.exp(-((Q-1.12)/.14)**2)+.09*max(0,.95-Q))*math.cos(t)-.010*v*math.sin(t*6),Q))((u-.5)*(1.25+1.35*sm(.05,.38,v)),1.385-.90*v); s.add('apron',s.grid(ap,12,8),'APRON',None); o=s.obs[-1]; G5={b:o.vertex_groups.new(name=b) for b in('spine_03','spine_02','spine_01','pelvis','thigh_l','thigh_r')}
    for v in o.data.vertices:
        Q=v.co.z; w={'spine_03':float(sm(1.24,1.36,Q)),'pelvis':float(sm(1.10,.98,Q))}; lg=.65*float(sm(.92,.55,Q)); e=float(sm(-.09,.09,v.co.x*q)); w['thigh_l']=w['pelvis']*lg*e; w['thigh_r']=w['pelvis']*lg*(1-e); w['pelvis']*=1-lg; r=max(0,1-sum(w.values())); w['spine_02']=w['spine_01']=r*.5
        for b,t in w.items(): G5[b].add([v.index],t,'REPLACE')
    for w in(-1,1): s.tube(f'tie{w}',[(w*.112,-.170,1.375),(w*.128,-.120,1.470),(w*.115,.030,1.560),(.0,.110,1.545)],.012,'BLACK','spine_03',4)
    # 胶靴：靴筒高到膝盖下面，左边那只插着刷子。
    for e in 'lr': c=s.J('calf_'+e); f=s.J('foot_'+e); s.tube('boot'+e,[tuple(c.lerp(f,t)+Vector((0,o,0))) for t,o in((.14,.0),(.16,.0),(.55,.012),(.98,.008))],[.070,.084,.076,.064],'BOOT','calf_'+e,9); s.tube('bcuf'+e,[tuple(c.lerp(f,.14)),tuple(c.lerp(f,.22))],.090,'BOOT','calf_'+e,9)
    white(s,'FOAM','APRON','JUG','BOOT','HOSE','MEAT'); s.solid('WOOD','8a6236'); s.solid('BLACK','1b1c1e'); s.solid('YEL','e0a818'); s.tex['REDS']=felt(RED,11,1); s.tex['BLUES']=felt(BLUE,11,2); s.tex['WHITES']=felt('e4e0d2',11,3)
    def paint(c,a,P,n,M,J,k,k2):
        X,Y,Z=P[...,0],P[...,1],P[...,2]; sk=M['SKIN']; fr=Z<0; c=modern(c,P,M,'a24a2c',k); c=worn(c,P,M,k,k2)*1.1; c=rot2(c,P,sk,k,k2,201)
        ne=sk&(abs(Y-(a_z+.045)*K)<.060); c=mix(c,'6a1218',.85*sm(.060,.030,abs(Y-(a_z+.045)*K))*ne) # 勒烂的脖子
        ht=M['Feet']; bt=M['BOOT']|ht; c=np.where(bt[...,None],rgb('e2ad1a')*(.62+.45*k+.25*np.clip(n[...,1],0,1))[...,None],c); c=mix(c,'3a2c1c',.75*sm(.07,.0,Y+.08*(k-.5))*bt); c=mix(c,'5a1210',.8*sm(.60,.66,noise3(P,12,205))*bt)
        ap_=M['APRON']; c=np.where(ap_[...,None],rgb('1f6a68')*(.70+.45*k)[...,None],c); lg_=logo(P,0,1.055*K,.235); c=mix(c,'e8e4d2',.95*lg_*sm(.30,.42,k2)*ap_); e=ap_&((abs(X)>.0)&(Y>1.375*K)|(Y<.515*K)); c=np.where(e[...,None],rgb('c8662c')*(.7+.4*k)[...,None],c)
        c=mix(c,'5a0f12',.92*sm(.58,.63,noise3(P,8,206))*ap_); c=mix(c,'5a0f12',.85*((np.sin(X*88+3*k)>.62)&(Y<.86)&(Y>.50+.25*k))*ap_); c=mix(c,'dff0f4',.75*sm(.030,.0,abs(X+.02*np.sin(Y*40)))*(Y>1.10*K)*ap_*sm(.35,.6,k2)); a[ap_&(Y<.50*K+.05*(k-.5)+.05*np.sin(X*60)*(k2-.3))]=0
        hs=M['HOSE']; c=np.where(hs[...,None],rgb('e0681e')*(.65+.5*k)[...,None],c); c=mix(c,'1c1a1a',.85*sm(.60,.68,k)*hs)
        me_=M['MEAT']; c=np.where(me_[...,None],rgb('a8443c')*(.55+.7*k2)[...,None],c); c=mix(c,'e0b0a0',.6*sm(.60,.68,k)*me_)
        j=M['JUG']; c=np.where(j[...,None],rgb('2f7fc4')*(.65+.45*k)[...,None],c); lb=j&(abs(Y-1.265*K)<.052); c=np.where(lb[...,None],rgb('e8e2cc')*(.75+.3*k)[...,None],c); lg2=logo(P,0,1.265*K,.115); c=mix(c,'c23a22',.95*lg2*lb*(Z>0)); c=mix(c,'3a2a1c',.7*sm(.62,.70,k)*j)
        c=bleed(c,P,M,M['CLOTH'],207,.6); c=suds(c,P,n,M['FOAM'],208,.55*sm(.070,.02,np.hypot(X,Y-(Mo-.030)*K))); return c,a
    a_z=a.z; done(s,'washer',paint,{'APRON':250,'BOOT':90,'JUG':130,'HOSE':60,'FOAM':90,'MEAT':50,'REDS':40,'BLUES':40,'WHITES':40,'WOOD':8,'BLACK':8,'YEL':8,'SKIN':400,'CLOTH':400},dict(skin='a3b0a2',shade='3c4a4a',seed=201,eyes='9fe8ff'))

def scrubber(): # 滚刷人：被卷进滚刷里的胖子。后背、肩膀长满红蓝毛条，一根铁轴横穿肩胛，两条小臂各是一只滚刷，肚皮刷掉了皮，毛条根上缠着发橙光的黑菌
    s=Man('Male',('Legs','Feet')); s.curl=.9; cloth(s,('3f4a52','2c3a44','2a211c')); fit(s,{'Feet':.16,'Legs':.7}); s.head(gape=24,hollow=.8,ratio=.27,keep=lambda c:c.z>.93); s.bighead(1.12); metal(s); E,Mo,q=s.eye,s.mouth,s.side; R_=np.random.RandomState(11)
    thick(s,{'pelvis':1.30,'spine_01':1.42,'spine_02':1.42,'spine_03':1.40,'neck_01':1.5,'clavicle':1.35,'upperarm':1.50,'lowerarm':1.35,'hand':1.35,'thigh':1.30,'calf':1.25,'foot':1.12},lambda X,Y,Q:(0,-.095*math.exp(-((Q-1.10)/.13)**2-(X/.19)**2)*(Y<.02),.035*math.exp(-((Q-1.52)/.06)**2)*(.05<abs(X)<.18)))
    # 背上的毛条：一圈圈从脊背往外支，到头垂下来，红一道蓝一道。
    U=lambda a,b:R_.uniform(a,b)
    for j,(z_,rx,out,L,bone) in enumerate(((1.60,.13,.20,.10,'spine_03'),(1.52,.20,.25,.20,'spine_03'),(1.42,.21,.24,.24,'spine_03'),(1.34,.21,.22,.22,'spine_02'),(1.26,.20,.20,.22,'spine_02'),(1.14,.20,.16,.22,'spine_01'))):
        S_=[]
        for t in np.linspace(-1.62,1.62,11 if j else 8):
            t+=U(-.05,.05); d=Vector((math.sin(t),math.cos(t),0)); b=Vector((rx*.85*d.x,.02+.20*d.y,z_)); o=out*U(.85,1.12); f_=-.05 if j in(2,3) else .055; S_.append(([b,b+d*o*.62+Vector((0,0,f_)),b+d*o+Vector((0,0,f_*2-.10)),b+d*o*1.06+Vector((0,0,f_*2-.08-L*U(.8,1.15)))],.027,(d.y,-d.x,0)))
        strips(s,f'back{j}',S_,'BLUES' if j%2 else 'REDS',bone)
    for m,o_ in(('REDS',0),('BLUES',1)): strips(s,'lie'+m,[([(x_,.19,1.545),(x_*1.08,.305-.5*x_*x_,1.47),(x_*1.12,.335-.8*x_*x_,1.38),(x_*1.14,.325-.8*x_*x_,1.38-U(.10,.17))],.027,(1,0,0)) for x_ in np.linspace(-.20,.20,11)[o_::2]],m,'spine_03') # 趴在驼背上的一排
    # 小臂上的滚刷：毛条朝四面支开，两头有铁盘。
    for e in 'lr':
        A=s.J('lowerarm_'+e); d=s.J('hand_'+e)-A; L=d.length; d.normalize(); f1=Vector((0,1,0)); f1=(f1-d*f1.dot(d)).normalized(); f2=d.cross(f1)
        for j,t in enumerate((.20,.46,.72,.98)):
            S_=[]
            for i in range(9): v=(i+.5*(j%2))/9*T+U(-.1,.1); o=f1*math.cos(v)+f2*math.sin(v); w=f2*math.cos(v)-f1*math.sin(v); b=A+d*L*t; r=(.150,.175,.180,.165)[j]*U(.92,1.08); S_.append(([b+o*.045,b+o*r*.70+w*.02,b+o*r+w*.060],.031,d))
            strips(s,f'fore{e}{j}',S_,'BLUES' if j%2 else 'REDS','lowerarm_'+e)
        for i,t in enumerate((.04,1.12)): s.tube(f'disc{e}{i}',[tuple(A+d*(L*t-.010)),tuple(A+d*(L*t+.010))],.094,'STEEL','lowerarm_'+e,10)
    # 铁轴从肩胛穿出去，两头是轴承座。
    z_=1.485; s.tube('axle',[(-.36,.115,z_+.03),(.36,.115,z_-.03)],.019,'STEEL','spine_03',6)
    for w in(-1,1): s.tube(f'bear{w}',[(w*.315,.115,z_-w*.026),(w*.350,.115,z_-w*.029)],.058,'HAZ','spine_03',8); s.tube(f'nut{w}',[(w*.35,.115,z_-w*.029),(w*.385,.115,z_-w*.031)],.028,'STEEL','spine_03',6)
    # 头上也长了一撮，盖住一只眼。
    for m,x0 in(('REDS',1),('BLUES',-1)):
        S_=[]
        for i,t in enumerate(np.linspace(.35,2.5,8)): x_=x0*(.018+.012*(i%2)); b=Vector((x_,.020-.140*math.cos(t+.2),E+.045+.120*math.sin(t+.2))); d=Vector((x0*.55,-math.cos(t+.2),math.sin(t+.2))).normalized(); S_.append(([b,b+d*.075,b+d*.105+Vector((x0*.035,0,-.035)),b+d*.105+Vector((x0*.055,0,-.115*U(.8,1.3)))],.021,(0,math.sin(t),math.cos(t))))
        strips(s,'top'+m,S_,m,'Head')
    # 黑菌：从背后爬到胸口和肚子，结着发光的疙瘩。
    for i,(pts,bone) in enumerate((([(q*.20,.02,1.56),(q*.17,-.115,1.47),(q*.09,-.195,1.36),(q*.11,-.215,1.24),(q*.05,-.262,1.13)],'spine_03'),([(-q*.21,.03,1.50),(-q*.20,-.095,1.38),(-q*.13,-.185,1.30),(-q*.15,-.200,1.18)],'spine_03'),([(q*.22,.0,1.10),(q*.18,-.150,1.06),(q*.08,-.270,1.02)],'spine_01'),([(-q*.22,.0,1.02),(-q*.17,-.165,1.05),(-q*.10,-.255,1.10),(-q*.03,-.275,1.07)],'spine_01'),([(q*.10,.05,E-.09),(q*.115,-.040,E-.045),(q*.085,-.095,E+.01),(q*.055,-.135,E+.05)],'Head'))):
        s.tube(f'vein{i}',pts,[.030-.024*j/(len(pts)-1) for j in range(len(pts))],'MOLD',bone,5); [ball(s,f'glo{i}{j}',tuple(Vector(p)+Vector((0,-.014,.006))),(.0165,.013,.0165),'GLOW',bone,5,3) for j,p in enumerate(pts[1:]) if (i+j)%2==0]
    s.solid('GLOW','ff7a26'); white(s,'MOLD'); s.tex['REDS']=felt(RED,64,4); s.tex['BLUES']=felt(BLUE,64,5)
    blob(s,'fm',[(0,-.142,Mo-.036,.026),(-.024,-.138,Mo-.060,.022),(.014,-.150,Mo-.078,.020)],'FOAM','Head'); white(s,'FOAM')
    def paint(c,a,P,n,M,J,k,k2):
        X,Y,Z=P[...,0],P[...,1],P[...,2]; sk=M['SKIN']; fr=Z<0; c=worn(c,P,M,k,k2)*1.15
        by=sk&fr&(Y<1.30); d=np.hypot(X*.95,(Y-1.115*K)); g=noise3(P,30,221); c=mix(c,'b0362c',.95*sm(.165,.125,d+.05*(k-.5))*by); c=mix(c,'e07a62',.75*sm(.05,.35,np.sin(d*330+5*k))*sm(.150,.11,d)*by); c=mix(c,'5a0e10',.85*sm(.60,.66,g)*sm(.17,.12,d)*by) # 刷掉皮的肚子，一圈圈的刷痕
        br=M['REDS']|M['BLUES']; c=mix(c,'1c161a',.88*sm(.52,.62,noise3(P,8,226))*br); c=mix(c,'4a0c0e',.8*sm(.60,.66,noise3(P,13,227))*br) # 毛条上糊着黑菌和血
        c=rot2(c,P,sk&(d>.16),k,k2,222); m=M['MOLD']; c=np.where(m[...,None],rgb('241820')*(.6+.9*k2)[...,None],c); c=mix(c,'1a1218',.75*sm(.55,.62,noise3(P,6,223))*sk*sm(-.06,.02,Z)); c=bleed(c,P,M,M['CLOTH'],224,.6); c=suds(c,P,n,M['FOAM'],225,.6*np.ones(X.shape)); return c,a
    done(s,'scrubber',paint,{'REDS':150,'BLUES':150,'MOLD':50,'GLOW':8,'FOAM':40,'CLOTH':330,'SKIN':520},dict(skin='a08c92',shade='43323c',seed=221,eyes='ff8a2a'),('GLOW',))

def wiper(): # 擦车工：又瘦又长，头让一张湿麂皮裹得死死的，铁卡箍勒着脖子，皮子上只撕开一只眼和一张嘴；两只手烂没了，腕骨上插着两把宽刮水板。胸前一排蓝色喷壶，腰上塞满抹布，脖子上挂着香片
    s=Man('Male',('Legs','Feet')); s.curl=.2; cloth(s,('3f5a66','35505c','3a2a20')); fit(s,{'Feet':.16,'Legs':.9}); s.head(gape=34,hollow=1.6,ratio=.40,keep=lambda c:c.z>.93); s.bighead(1.10); metal(s); bone(s); E,Mo,q=s.eye,s.mouth,s.side
    thick(s,{'spine_01':.80,'spine_02':.86,'spine_03':.92,'pelvis':.92,'upperarm':.72,'lowerarm':.74,'thigh':.82,'calf':.80,'neck_01':.95})
    def hood(u,v): # 上半截贴着头，到脖子收紧，再往肩上散开
        t=(u-.5)*T
        if v<.40: w=v/.40*math.pi/2; rx,ry,z=.124*math.sin(w),.150*math.sin(w),E+.045+.125*math.cos(w)
        else: w=(v-.40)/.60; pinch=math.exp(-((w-.62)/.16)**2); rx=.124-.044*pinch+.052*max(0,w-.70)/.30; ry=.150-.062*pinch+.012*max(0,w-.70)/.30; z=E+.045-.310*w
        f=1+.030*math.sin(t*7+v*5)*sm(.12,.45,v)+.022*math.sin(t*3-v*17); return (rx*f*math.sin(t),.014-ry*f*math.cos(t),z)
    s.add('hide',s.grid(hood,24,11),'HIDE',None); o=s.obs[-1]; g=o.vertex_groups.new(name='spine_03'); H=o.vertex_groups.new(name='Head')
    for v in o.data.vertices: t=float(sm(E-.13,E-.21,v.co.z)); H.add([v.index],1-t,'REPLACE'); g.add([v.index],t,'REPLACE')
    s.tube('knot',[(0,.135,E+.075),(.012,.185,E+.090),(.020,.215,E+.060),(.026,.235,E-.020),(.020,.225,E-.110)],[.030,.024,.034,.030,.006],'HIDE2','Head',6)
    s.tube('clamp',[(.090*math.sin(t),.014-.098*math.cos(t),E-.133) for t in np.linspace(0,T,15)],.012,'STEEL','neck_01',4); s.box('screw',(.030,-.092,E-.133),(.026,.014,.017),'STEEL','neck_01')
    # 刮水板：腕骨戳出来接着铁柄，横一条铁槽，前面是黑胶条。
    for e in 'lr':
        g=along(s,'lowerarm_'+e,'hand_'+e); A=s.J('lowerarm_'+e); d=(s.J('hand_'+e)-A).normalized(); at=Vector(g(1.74)); w=Vector((0,1,0)); w=(w-d*w.dot(d)).normalized(); N=d.cross(w)
        s.tube('stem'+e,[g(.98),g(1.10),g(1.66),g(1.74)],[.026,.018,.015,.022],'BONE','hand_'+e,6); s.tube('bolt'+e,[tuple(Vector(g(1.45))-N*.030),tuple(Vector(g(1.45))+N*.030)],.012,'STEEL','hand_'+e,5)
        for i,x_ in enumerate((-1,1)): s.tube(f'arm{e}{i}',[g(1.40),tuple(at+w*x_*.060-d*.020),tuple(at+w*x_*.105)],[.010,.010,.008],'STEEL','hand_'+e,4)
        L=.185
        def slab(n,t0,t1,h0,h1,l,m): vs=[tuple(at+w*a*l+d*t+N*b*h) for t,h in((t0,h0),(t1,h1)) for a,b in((-1,-1),(1,-1),(1,1),(-1,1))]; me=bpy.data.meshes.new(n); me.from_pydata(vs,[],[(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(4,5,6,7),(3,2,1,0)]); u=me.uv_layers.new(name='UVMap'); b_=bmesh.new(); b_.from_mesh(me); bmesh.ops.recalc_face_normals(b_,faces=b_.faces); b_.to_mesh(me); b_.free(); [setattr(u.data[l_.index],'uv',((l_.vertex_index%4 in(1,2))*1.,(l_.vertex_index>3)*1.)) for l_ in me.loops]; s.add(n,me,m,'hand_'+e,False)
        slab('rail'+e,-.022,.030,.018,.018,L,'RAIL'); slab('rub'+e,.028,.098,.009,.002,L*.97,'BLADE')
        for i in range(4): t=(i-1.5)*1.1; s.tube(f'gore{e}{i}',[g(.86,.030*math.cos(t),.030*math.sin(t)),g(1.05,.034*math.cos(t),.034*math.sin(t)),g(1.24+.06*(i%2),.022*math.cos(t),.022*math.sin(t)-.02)],[.014,.013,.002],'MEAT','hand_'+e,4)
    # 胸前斜挎一排喷壶。
    st=[Vector(p) for p in((q*.115,.050,1.520),(q*.100,-.095,1.440),(q*.042,-.142,1.330),(-q*.036,-.136,1.220),(-q*.095,-.090,1.110),(-q*.115,.0,1.045))]; s.tube('sling',st[:4],.015,'BLACK','spine_03',5); s.tube('sling2',st[3:],.015,'BLACK','spine_01',5)
    for i,t in enumerate((1.0,2.0,3.0)):
        c=st[int(t)].lerp(st[int(t)+1],.15)+Vector((0,-.034,-.030)); s.tube(f'bot{i}',[tuple(c+Vector((0,0,z_))) for z_ in(-.062,-.050,.018,.040,.056)],[.026,.034,.034,.016,.014],('JUICE','PINK','JUICE')[i],('spine_03','spine_02','spine_01')[i],7); s.box(f'trg{i}',tuple(c+Vector((0,-.014,.070))),(.013,.034,.013),('RED2','YEL','YEL')[i],('spine_03','spine_02','spine_01')[i],(0,0,0),.12); s.tube(f'trh{i}',[tuple(c+Vector((0,-.030,.062))),tuple(c+Vector((0,-.026,.028)))],.006,('RED2','YEL','YEL')[i],('spine_03','spine_02','spine_01')[i],4)
    # 腰上塞的抹布，一条红一条蓝一条黄；脖子上的松树香片。
    s.tube('belt',[(.152*math.sin(t),.010-.140*math.cos(t),1.000) for t in np.linspace(0,T,15)],.017,'BLACK','pelvis',4); R_=np.random.RandomState(5)
    for i,t in enumerate(np.linspace(0,T,10)[:-1]): d=Vector((math.sin(t),-math.cos(t),0)); b=Vector((.158*d.x,.010+.146*d.y,1.005)); l=R_.uniform(.20,.38); strips(s,f'rag{i}',[([b,b+d*.030+Vector((0,0,-.05)),b+d*.040+Vector((.01,0,-l*.6)),b+d*.030+Vector((-.01,0,-l))],.046,(d.y,-d.x,0))],('BLUES','YELS','REDS')[i%3],'pelvis')
    s.tube('cord',[(q*.050,-.095,E-.170),(q*.085,-.150,1.400),(q*.095,-.165,1.330)],.004,'BLACK','spine_03',3); c=Vector((q*.095,-.172,1.285)); vs=[tuple(c+Vector((x_,y_,z_))) for y_ in(-.006,.006) for x_,z_ in((0,.052),(.022,.022),(.012,.022),(.034,-.012),(.010,-.012),(.010,-.036),(-.010,-.036),(-.010,-.012),(-.034,-.012),(-.012,.022),(-.022,.022))]; me=bpy.data.meshes.new('pine'); n_=11; F=[(0,1,10),(1,2,9,10),(2,3,8,9),(3,4,7,8),(4,5,6,7)]; me.from_pydata(vs,[],F+[tuple(i+n_ for i in f)[::-1] for f in F]+[(i,i+n_,(i+1)%n_+n_,(i+1)%n_) for i in range(n_)]); me.uv_layers.new(name='UVMap'); b_=bmesh.new(); b_.from_mesh(me); bmesh.ops.recalc_face_normals(b_,faces=b_.faces); b_.to_mesh(me); b_.free(); s.add('pine',me,'PINE','spine_03',False)
    blob(s,'fm',[(.006,-.150,Mo-.082,.022),(-.018,-.146,Mo-.098,.018),(.004,-.150,Mo-.120,.014)],'FOAM','Head')
    s.solid('PINE','2f9a3c'); s.solid('BLACK','1b1c1e'); s.solid('YEL','e8b41c'); s.solid('RED2','c8301e'); s.solid('JUICE','1567a0'); s.solid('PINK','9a2a66'); white(s,'HIDE','HIDE2','FOAM','MEAT','BLADE','RAIL'); s.tex['REDS']=felt('c84a34',3,1); s.tex['BLUES']=felt('3a7ab8',3,2); s.tex['YELS']=felt('e0b43a',3,3)
    def paint(c,a,P,n,M,J,k,k2):
        X,Y,Z=P[...,0],P[...,1],P[...,2]; sk=M['SKIN']; fr=Z<0; c=ribs(c,P,sk&fr); c=rot2(c,P,sk,k,k2,231); c=worn(c,P,M,k,k2)*1.1
        h=M['HIDE']|M['HIDE2']; fold=.5+.5*np.sin(np.arctan2(X,-Z)*14+6*k); c=np.where(h[...,None],rgb('b79a68')*(.52+.45*k+.14*fold)[...,None],c); c=mix(c,'7a5a30',.8*sm(.50,.60,noise3(P,8,232))*h); c=mix(c,'3a2416',.75*sm(.018,.004,abs(noise3(P,7,233,2)-.5))*h); f=M['HIDE']&fr
        dm=np.hypot(X/1.05,(Y-(Mo-.030)*K)/1.35)+.022*(k2-.5); c=mix(c,'5a1214',.95*sm(.062,.040,dm)*f); a[f&(dm<.036)]=0 # 撕开的嘴
        ex=X+q*.034*K*1.1; de=np.hypot(ex,Y-E*K)+.012*(k2-.5); c=mix(c,'4a1012',.95*sm(.040,.024,de)*f); a[f&(de<.021)]=0 # 露出来的那只眼
        do=np.hypot(X-q*.034*K*1.1,(Y-E*K)*1.2); c=mix(c,'3a1810',.8*sm(.030,.014,do)*f); c=mix(c,'7a1414',.85*sm(.010,.003,abs(X-q*.034*K*1.1+.004*np.sin(Y*120)))*(Y<E*K)*(Y>(E-.10)*K)*f) # 另一只在皮子底下洇血
        a[M['HIDE']&(Y<(E-.215)*K+.030*np.sin(np.arctan2(X,-Z)*8)+.05*(k-.5))]=0
        me_=M['MEAT']; c=np.where(me_[...,None],rgb('9a342e')*(.55+.7*k2)[...,None],c); c=mix(c,'5a1012',.85*sm(J['hand_L'][1]+.12,J['hand_L'][1]-.02,Y+.10*(k-.5))*sk*(abs(X)>.16)*(Y>.5))
        r=M['RAIL']; c=np.where(r[...,None],rgb('b8c0c4')*(.6+.6*k)[...,None],c); c=mix(c,'8a3c1c',.75*sm(.56,.64,k2)*r); b=M['BLADE']; c=np.where(b[...,None],rgb('24272b')*(.8+.6*k)[...,None],c); c=mix(c,'8a1416',.9*sm(.48,.58,noise3(P,14,234))*b); c=bleed(c,P,M,M['CLOTH'],235,.5); c=suds(c,P,n,M['FOAM'],236,.6*np.ones(X.shape)); a[M['Legs']&(Y<.30+.12*(k-.5)+.05*(k2-.5))]=0
        for m in('JUICE','PINK'): a[M[m]]=.75
        return c,a
    done(s,'wiper',paint,{'HIDE':300,'HIDE2':40,'FOAM':32,'MEAT':32,'BLADE':80,'RAIL':64,'BONE':8,'JUICE':8,'PINK':8,'PINE':8,'BLACK':8,'YEL':8,'RED2':8,'REDS':32,'BLUES':32,'YELS':32,'SKIN':500,'CLOTH':300},dict(skin='93a6b4',shade='333e4a',seed=231,eyes='fff06a'))
if __name__=='__main__':
    for n in sys.argv[1:]: globals()[n]()
