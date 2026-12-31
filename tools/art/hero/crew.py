# 做丧尸和队友的家什：和主角同一副骨架、同一套衣服，配方在 people.py，用法见 crew.sh
import os,sys,json,math,numpy as np; SRC,WORK=os.environ['HERO_SRC'],os.environ['HERO_WORK']
import bpy,bmesh; from mathutils import Matrix,Vector,Euler; from PIL import Image
K=.865; DROP=math.degrees(math.atan2(.7880,.6157)); T=2*math.pi
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1)); rgb=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)]); G=lambda v:np.array([-v[0],v[2],v[1]])*K
def tex(f,size=None):
    i=Image.open(f).convert('RGBA'); i=i.resize((size,size),Image.LANCZOS) if size else i; return np.asarray(i)/255.
def noise3(p,s,seed=0,o=3):
    from scipy.ndimage import map_coordinates; rs=np.random.RandomState(seed); z=0; t=0
    for k in range(o): g=rs.rand(24,24,24); z=z+map_coordinates(g,(np.asarray(p)*s*2**k+seed*1.7).reshape(-1,3).T,order=1,mode='grid-wrap').reshape(p.shape[:-1])/2**k; t+=1/2**k
    return z/t
class Man:
    def __init__(s,sex,keep=('Arms','Body','Feet','Legs'),outfit='Peasant'):
        bpy.ops.wm.read_factory_settings(use_empty=True); s.sex=sex; s.tex={}; s.obs=[]; s.loose=[]
        s.rig=None; s.cloth=s.load(f'{SRC}/outfit/{sex}_{outfit}.gltf',lambda n:any(k in n for k in keep))
        s.tex['CLOTH']=tex(f'{SRC}/outfit/T_{outfit}_BaseColor.png',1024); orm=tex(f'{SRC}/outfit/T_{outfit}_ORM.png',1024); nm=tex(f'{SRC}/outfit/T_{outfit}_Normal.png',1024)*2-1
        s.relief=(.35+.65*orm[...,:1])*(1+.38*nm[...,1:2]-.10*(1-nm[...,2:3])); s.tex['HAND']=tex(f'{SRC}/outfit/T_Regular_{sex}_Dark_BaseColor.png',1024)
        for o in s.cloth: s.name(o,lambda n:'HAND' if 'Regular' in n else 'CLOTH')
    def load(s,f,want):
        old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); new=[o for o in bpy.data.objects if o not in old]; r=[o for o in new if o.type=='ARMATURE']; out=[]
        if s.rig is None: s.rig=r[0]
        for o in new:
            if o.type=='MESH' and 'Ico' not in o.name and want(o.name):
                M=o.matrix_world.copy(); o.parent=None; o.modifiers.clear(); o.matrix_world=Matrix(); o.data.transform(M)
                if o.data.shape_keys: o.shape_key_clear()
                a=o.modifiers.new('a','ARMATURE'); a.object=s.rig; s.obs.append(o); out.append(o)
        for o in new:
            if o not in out and o is not s.rig: bpy.data.objects.remove(o,do_unlink=True)
        return out
    def name(s,o,f):
        for i,m in enumerate(o.data.materials):
            n=f(m.name.split('.')[0]) if callable(f) else f; o.data.materials[i]=bpy.data.materials.get(n) or bpy.data.materials.new(n)
    def thin(s,o,r): d=o.modifiers.new('d','DECIMATE'); d.ratio=r; o.modifiers.move(len(o.modifiers)-1,0)
    def add(s,n,me,m,bone,smooth=True):
        o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o); me.materials.clear(); me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m)); 
        if bone: g=o.vertex_groups.new(name=bone); g.add(range(len(me.vertices)),1,'REPLACE')
        for p in me.polygons: p.use_smooth=smooth
        a=o.modifiers.new('a','ARMATURE'); a.object=s.rig; s.obs.append(o); return o
    def grid(s,fn,nu,nv):
        vs=[fn(i/nu,k/nv) for i in range(nu+1) for k in range(nv+1)]; w=nv+1; fs=[(i*w+k,(i+1)*w+k,(i+1)*w+k+1,i*w+k+1) for i in range(nu) for k in range(nv)]; me=bpy.data.meshes.new('g'); me.from_pydata(vs,[],fs); u=me.uv_layers.new(name='UVMap')
        for l in me.loops: u.data[l.index].uv=(l.vertex_index//w/nu,l.vertex_index%w/nv)
        me.update(); return me
    # ---- 头：同系列素体的，丧尸把下巴掰开、脸颊挖下去 ----
    def head(s,gape=17,hollow=1.,ratio=.5,cut=None,below=lambda c:False,keep=None):
        male=s.sex=='Male'; f=f'{SRC}/base/Superhero_{s.sex}_FullBody.gltf'; got=s.load(f,lambda n:not n.startswith('Eyebrow')); body=max(got,key=lambda o:len(o.data.vertices)); eyes=min(got,key=lambda o:len(o.data.vertices)); s.name(body,'SKIN'); s.name(eyes,'EYES'); s.thin(eyes,.30)
        s.tex['SKIN']=tex(f'{SRC}/base/T_Superhero_Male_Dark.png' if male else f'{SRC}/base/T_Superhero_Female_Dark_BaseColor.png',1024); s.tex['EYES']=tex(f'{SRC}/base/T_Eye_Brown.png',256)
        s.eye=1.699 if male else 1.656; s.mouth=zm=(1.636 if male else 1.5955); cut=cut or (1.525 if male else 1.49)
        b=bmesh.new(); b.from_mesh(body.data); bmesh.ops.delete(b,geom=[f for f in b.faces if (lambda c:not keep(c) if keep and c.z<cut+.09 and not(c.z>cut and abs(c.x)<.08) else (c.z<cut or c.z<cut+.075 and abs(c.x)>.082 or c.z<cut+.05 and c.y>.115) and not below(c) or gape and c.y<-.07 and (c.x/.025)**2+((c.z-zm)/.0050)**2<1)(f.calc_center_median())],context='FACES'); b.to_mesh(body.data); b.free()
        me=body.data; v=np.array([x.co for x in me.vertices]); chin=zm-.045
        for sx in(-1,1):
            for x,z,r,d in((.047,zm+.030,.020,.0085),(.062,s.eye+.022,.022,.005)): w=np.exp(-((v[:,0]-sx*x)**2+(v[:,2]-z)**2)/r**2)*(v[:,1]<.0)*hollow*d; v[:,0]-=sx*w*.8; v[:,1]+=w
        if gape:
            y0,z0=.0,zm+.022; w=sm(zm+.0025,zm-.0025,v[:,2])*sm(.01,-.035,v[:,1])*sm(chin-.045,chin-.005,v[:,2]); a=np.radians(gape)*w; y,z=v[:,1]-y0,v[:,2]-z0; v[:,1],v[:,2]=y0+y*np.cos(a)-z*np.sin(a)*1.0,z0+y*np.sin(a)+z*np.cos(a)
        me.vertices.foreach_set('co',v.astype('f').ravel()); me.update(); s.thin(body,ratio); s.face=body
        if gape:
            drop=.088*math.tan(math.radians(gape)); yf=v[(abs(v[:,0])<.01)&(abs(v[:,2]-zm-.004)<.004)][:,1].min()
            s.add('gum',s.grid(lambda u,q:(.027*math.cos(math.pi*u)*math.cos(q*1.5),yf+.012+.045*math.sin(q*1.5)+.010*abs(math.cos(math.pi*u))**2,zm-drop*.40+(drop*.70)*math.cos(q*1.5)*(1 if False else math.sin(math.pi*u)*0+0)+(drop*.75)*math.sin(math.pi*2*u)*0),2,2),'GUM','Head') if False else None
            def cav(u,q): a=u*T; r=1-q; return (.027*r*math.cos(a),yf+.006+.018*abs(math.cos(a))**2*r+.040*q, zm-drop*.44+(drop*.62)*r*math.sin(a))
            s.add('gum',s.grid(cav,10,2),'GUM','Head'); vs,fs=[],[]
            def tooth(x,y,z,w,h):
                n=len(vs); vs.extend([(x-w,y,z),(x+w,y,z),(x,y+.005,z),(x+w*.2,y-.001,z+h)]); fs.extend([(n,n+1,n+3),(n+1,n+2,n+3),(n+2,n,n+3)])
            for i in range(8): t=(i+.5)/8*2-1; tooth(.022*t,yf+.004+.016*t*t,zm+.003,.0027,-.0100*(1+.35*(i in(1,6))))
            for i in range(7): t=(i+.5)/7*2-1; tooth(.020*t,yf+.010+.016*t*t,zm-drop*.86,.0026,.0080)
            m2=bpy.data.meshes.new('t'); m2.from_pydata(vs,[],fs); m2.update(); s.add('teeth',m2,'TOOTH','Head',False)
        s.solid('GUM','2c0a0c'); s.solid('TOOTH','a39a78')
    # ---- 头：VRoid 官方样例的脸和头发，活人用 ----
    def vface(s,file,look,size=1.17,face={},trim=None,thin=.22):
        KIND=(('FaceBrow','BROW'),('FaceMouth','MOUTH'),('EyeIris','IRIS'),('EyeHighlight','SHINE'),('EyeWhite','WHITE'),('Face_00','FACE'),('FaceEyelash','LASH'),('FaceEyeline','LINE'),('EyeExtra','EXTRA'),('Body_00','BODY'),('HairBack','HAIRB'),('HAIR','HAIRV'))
        old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{SRC}/{file}.glb'); new=[o for o in bpy.data.objects if o not in old]; vr=[o for o in new if o.type=='ARMATURE'][0]; hj=vr.matrix_world@vr.data.bones['J_Bip_C_Head'].head_local; tj=s.rig.matrix_world@s.rig.data.bones['Head'].head_local
        X=Matrix.Translation(tj+Vector((0,-.004,0)))@Matrix.Scale(size,4)@Matrix.Rotation(math.pi,4,'Z')@Matrix.Translation(-hj); s.big=size
        def image(m):
            for l in m.node_tree.links:
                if l.from_node.type=='TEX_IMAGE' and l.from_node.image and 'olor' in l.to_socket.name: i=l.from_node.image; break
            else: i=next(n.image for n in m.node_tree.nodes if n.type=='TEX_IMAGE')
            a=np.empty(i.size[0]*i.size[1]*4,'f'); i.pixels.foreach_get(a); a=a.reshape(i.size[1],i.size[0],4)[::-1].astype(float); return a
        for o in new:
            if o.type!='MESH' or 'Ico' in o.name: continue
            me=o.data; W=o.matrix_world.copy()
            if me.shape_keys:
                ks=me.shape_keys.key_blocks; base=np.empty(len(me.vertices)*3,'f'); ks[0].data.foreach_get('co',base); out=base.copy()
                for k in ks:
                    for e,w in face.items():
                        if k.name.endswith('Fcl_'+e): q=np.empty_like(base); k.data.foreach_get('co',q); out+=(q-base)*w
                o.shape_key_clear(); me.vertices.foreach_set('co',out)
            keep=[]
            for i,m in enumerate(me.materials):
                k=next((v for q,v in KIND if q in m.name),None); keep.append(k)
                if k:
                    n=k
                    if k=='HAIRV': n='HAIRV'+''.join(c for c in m.name.split('HAIR')[-1] if c.isdigit())[:2]
                    if n not in s.tex: s.tex[n]=look(k,image(m))
                    keep[-1]=n; me.materials[i]=bpy.data.materials.get(n) or bpy.data.materials.new(n)
            o.parent=None; o.modifiers.clear(); o.matrix_world=Matrix(); me.transform(X@W); o.vertex_groups.clear(); hz=tj.z; body=o.name.startswith('Body'); b=bmesh.new(); b.from_mesh(me)
            def bad(f):
                k=keep[f.material_index]; c=f.calc_center_median()
                return not k or body and not k.startswith('HAIR') and (c.z<hz-.10 or abs(c.x)>.10) or trim and k.startswith('HAIR') and trim(c-tj)
            bmesh.ops.delete(b,geom=[f for f in b.faces if bad(f)],context='FACES'); b.to_mesh(me); b.free()
            if not len(me.polygons): bpy.data.objects.remove(o,do_unlink=True); continue
            g,ng=o.vertex_groups.new(name='Head'),o.vertex_groups.new(name='neck_01')
            for v in me.vertices: t=min(1,max(0,(v.co.z-hz+.06)/.06)) if body else 1; g.add([v.index],t,'REPLACE'); ng.add([v.index],1-t,'REPLACE')
            a=o.modifiers.new('a','ARMATURE'); a.object=s.rig; s.obs.append(o)
            if o.name.startswith('Hair'): s.thin(o,thin)
        bpy.data.objects.remove(vr,do_unlink=True); s.at=tj
    def solid(s,n,h): s.tex[n]=np.dstack([np.full((8,8),c) for c in rgb(h)]+[np.ones((8,8))])
    def hair(s,which,dark,light,ratio=.5,at=(0,0,0),size=1.0,name='HAIR'):
        got=s.load(f'{SRC}/hair/Hair_{which}.gltf',lambda n:True); x=tex(f'{SRC}/hair/T_Hair_1_BaseColor.png',512); l=x[...,:3].mean(-1); l=(l-l.min())/(np.ptp(l)+1e-6); x=x.copy(); x[...,:3]=rgb(dark)+(rgb(light)-rgb(dark))*l[...,None]; s.tex[name]=x
        for o in got:
            s.name(o,name); s.thin(o,ratio); c=Vector((0,.0,s.eye+.03)); o.data.transform(Matrix.Translation(c+Vector(at))@Matrix.Scale(size,4)@Matrix.Translation(-c))
        return got
    def bighead(s,k): # 头照主角的比例放大一点，脖子渐渐过渡
        z0=s.eye-.12; c=Vector((0,.03,z0-.03))
        for o in s.obs:
            h=o.vertex_groups.get('Head')
            if not h: continue
            for v in o.data.vertices:
                w=next((g.weight for g in v.groups if g.group==h.index),0)
                if w>0: v.co=c+(v.co-c)*(1+(k-1)*w)
        q=lambda z:(c.z+(z-c.z)*k); s.eye,s.mouth=q(s.eye),q(s.mouth); s.big=k
    def box(s,n,c,h,m,bone,turn=(0,0,0),bevel=.18): # 倒了角的方块
        b=bmesh.new(); bmesh.ops.create_cube(b,size=2); bmesh.ops.bevel(b,geom=b.edges[:],offset=bevel*2,segments=1,affect='EDGES'); me=bpy.data.meshes.new(n); b.to_mesh(me); b.free(); me.transform(Matrix.Translation(Vector(c))@Euler([math.radians(a) for a in turn]).to_matrix().to_4x4()@Matrix.Diagonal((*h,1))); u=me.uv_layers.new(name='UVMap')
        for l in me.loops: p=me.vertices[l.vertex_index].co; u.data[l.index].uv=((p.x-c[0])/h[0]*.45+.5,(p.z-c[2])/h[2]*.45+.5)
        return s.add(n,me,m,bone,False)
    def tube(s,n,pts,r,m,bone,k=6):
        P=[Vector(p) for p in pts]; vs,fs=[],[]
        for i,p in enumerate(P):
            t=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); a=t.cross(Vector((0,0,1)) if abs(t.z)<.9 else Vector((1,0,0))).normalized(); b=t.cross(a); R=r[i] if isinstance(r,(list,tuple)) else r; vs+=[p+(a*math.cos(j*T/k)+b*math.sin(j*T/k))*R for j in range(k)]
        for i in range(len(P)-1): fs+=[(i*k+j,i*k+(j+1)%k,(i+1)*k+(j+1)%k,(i+1)*k+j) for j in range(k)]
        fs+=[tuple(range(k))[::-1],tuple(range(len(vs)-k,len(vs)))]; me=bpy.data.meshes.new(n); me.from_pydata(vs,[],fs); u=me.uv_layers.new(name='UVMap')
        for l in me.loops: u.data[l.index].uv=((l.vertex_index%k)/k,(l.vertex_index//k)/max(1,len(P)-1))
        me.update(); return s.add(n,me,m,bone)
    # ---- 摆成游戏的站姿，合成一张网格和一张贴图 ----
    def bake(s,name,sizes,paint,S=1024,fingers=False,parts=None):
        rig=s.rig
        def turn(b,x=0,y=0,z=0): p=rig.pose.bones[b]; B=rig.data.bones[b].matrix_local.to_3x3(); p.rotation_mode='QUATERNION'; p.rotation_quaternion=(B.inverted()@Euler((math.radians(x),math.radians(y),math.radians(z))).to_matrix()@B).to_quaternion()
        for e,q in(('l',1),('r',-1)):
            turn(f'upperarm_{e}',0,DROP*q,0); c=s.curl
            for i,f in enumerate(['index','middle','ring','pinky']):
                for k,a in((1,38+4*i),(2,52),(3,30)): turn(f'{f}_0{k}_{e}',0,a*q*c,0)
            turn(f'thumb_01_{e}',0,14*q*c,-14*q*c); turn(f'thumb_02_{e}',0,10*q*c,-26*q*c)
        bpy.context.view_layer.update(); jo=lambda b:G(rig.matrix_world@rig.pose.bones[b].head+s.lift.get(b,Vector()))
        BN=[['hips','','pelvis'],['spine','waist','spine_02'],['chest','spine','spine_03'],['head','neck','Head']]; SD=(('_L','l'),('_R','r')); FIN=(('thumb','thumb'),('index','index'),('grip','middle'))
        for d,e in SD: BN+=[['arm'+d,'clav'+d,'upperarm_'+e],['fore'+d,'arm'+d,'lowerarm_'+e],['hand'+d,'fore'+d,'hand_'+e],['leg'+d,'hips','thigh_'+e],['shin'+d,'leg'+d,'calf_'+e],['foot'+d,'shin'+d,'foot_'+e]]
        BN+=[['waist','hips','spine_01'],['neck','chest','neck_01']]+[['clav'+d,'chest','clavicle_'+e] for d,e in SD]
        if fingers: BN+=[['toe'+d,'foot'+d,'ball_'+e] for d,e in SD]+[[f'{a}{k}{d}',f'{a}{k-1}{d}' if k>1 else 'hand'+d,f'{b}_0{k}_{e}'] for d,e in SD for a,b in FIN for k in(1,2,3)]
        bones=[[a,b,*map(float,jo(c))] for a,b,c in BN]+[[n,u,*map(float,G(p))] for n,u,p in s.loose]; IX={b[0]:i for i,b in enumerate(bones)}; MB={'root':'hips'}; MB.update({c:a for a,_,c in BN}); MB.update({n:n for n,_,_ in s.loose})
        for d,e in SD:
            for b in('ball_'+e,'ball_leaf_'+e): MB[b]='toe'+d if fingers else 'foot'+d
            for f,g in(('thumb','thumb'),('index','index'),('middle','grip'),('ring','grip'),('pinky','grip')):
                for k in(1,2,3): MB[f'{f}_0{k}_{e}']=f'{g}{k}{d}' if fingers else 'hand'+d
                MB[f'{f}_04_leaf_{e}']=f'{g}3{d}' if fingers else 'hand'+d
        dg=bpy.context.evaluated_depsgraph_get(); V=[]; box={}
        for o in s.obs:
            me=bpy.data.meshes.new_from_object(o.evaluated_get(dg),preserve_all_data_layers=True,depsgraph=dg); me.calc_loop_triangles(); uv=me.uv_layers[0] if len(me.uv_layers) else None; V.append((o,me,uv))
            for t in me.loop_triangles:
                m=me.materials[t.material_index].name
                if uv and m not in s.wrap: q=np.array([uv.data[l].uv for l in t.loops]); a,b=box.get(m,(np.ones(2)*9,-np.ones(2)*9)); box[m]=(np.minimum(a,q.min(0)),np.maximum(b,q.max(0)))
        # 每种贴图只留用到的那一块
        cell,free={},[(0,0,S,S)]; img=np.zeros((S,S,4)); img[...,3]=1; use=[m for m in s.tex if any(m in [x.name for x in me.materials] for _,me,_ in V)]
        for m in sorted(use,key=lambda m:-sizes.get(m,16)):
            w=sizes.get(m,16); a,b=box.get(m,(np.zeros(2),np.ones(2))); a,b=np.clip(a,0,1),np.clip(b,0,1); b=np.maximum(b,a+1e-3); x=s.tex[m]; H,W=x.shape[:2]; h=max(8,int(round(w*(b[1]-a[1])*H/((b[0]-a[0])*W)))) if m in box and W>8 else w; h=min(h,440) if m.startswith('HAIRV') else h; g=4
            c=[f for f in free if f[2]>=w+2*g and f[3]>=h+2*g]; assert c,('放不下',m,w,h); f=min(c,key=lambda f:min(f[2]-w,f[3]-h)); free.remove(f); X,Y,FW,FH=f; w2,h2=w+2*g,h+2*g; free+= [(X+w2,Y,FW-w2,h2),(X,Y+h2,FW,FH-h2)] if FW-w2<FH-h2 else [(X+w2,Y,FW-w2,FH),(X,Y+h2,w2,FH-h2)]
            crop=Image.fromarray((np.clip(x,0,1)*255).astype('u1')).crop((int(a[0]*W),int((1-b[1])*H),max(int(b[0]*W),int(a[0]*W)+1),max(int((1-a[1])*H),int((1-b[1])*H)+1))); r=np.asarray(crop.resize((w,h),Image.LANCZOS))/255.; img[Y:Y+h2,X:X+w2]=np.pad(r,((g,g),(g,g),(0,0)),'edge'); cell[m]=((X+g+.5)/S,(Y+g+.5)/S,(w-1)/S,(h-1)/S,a,b,(X,Y,w2,h2))
        P,N,U,B,W_,I=[],[],[],[],[],[]; seen={}; lumps={}; pos=np.zeros((S,S,3)); nor=np.zeros((S,S,3)); hit=np.zeros((S,S),bool); own=np.full((S,S),-1)
        for oi,(o,me,uv) in enumerate(V):
            names=[g.name for g in o.vertex_groups]; cn=me.corner_normals; vw=[]
            for v in me.vertices:
                d={}
                for g in v.groups:
                    k=MB.get(names[g.group])
                    if k and g.weight>0: d[k]=d.get(k,0)+g.weight
                q=sorted(d.items(),key=lambda a:-a[1])[:4] or [('hips',1)]; t=sum(a for _,a in q); vw.append(([IX[a] for a,_ in q]+[0]*(4-len(q)),[a/t for _,a in q]+[0]*(4-len(q))))
            co=[G(v.co) for v in me.vertices]; lump=(parts or (lambda n,m:'all'))
            for t in me.loop_triangles:
                m=me.materials[t.material_index].name; x0,y0,w,h,a,b,_=cell[m]; tri=[]; px=[]
                for l,vi in zip(t.loops,t.vertices):
                    u=np.array(uv.data[l].uv) if uv else np.array([.5,.5]); u=np.clip((u-a)/(b-a),0,1); uu=(round(x0+u[0]*w,5),round(y0+(1-u[1])*h,5)); n=cn[l].vector; key=(o.name,vi,uu,round(n.x,1),round(n.y,1),round(n.z,1)); px.append((uu[0]*S-.5,uu[1]*S-.5,co[vi],G(n)/K))
                    if key not in seen: seen[key]=len(P); P.append([round(float(c),5) for c in co[vi]]); N.append([round(float(c),4) for c in G(n)/K]); U.append(uu); B.append(vw[vi][0]); W_.append([round(float(c),4) for c in vw[vi][1]])
                    tri.append(seen[key])
                I+=[tri[0],tri[2],tri[1]]; lumps.setdefault(lump(o.name,m),[]).extend([tri[0],tri[2],tri[1]])
                q=np.array([(p[0],p[1]) for p in px]); lo=np.floor(q.min(0)-.6).astype(int); hi=np.ceil(q.max(0)+.6).astype(int)+1; lo=np.clip(lo,0,S-1); hi=np.clip(hi,1,S); d=(q[1,0]-q[0,0])*(q[2,1]-q[0,1])-(q[2,0]-q[0,0])*(q[1,1]-q[0,1])
                if abs(d)<1e-9: continue
                yy,xx=np.mgrid[lo[1]:hi[1],lo[0]:hi[0]]; b1=((xx-q[0,0])*(q[2,1]-q[0,1])-(q[2,0]-q[0,0])*(yy-q[0,1]))/d; b2=((q[1,0]-q[0,0])*(yy-q[0,1])-(xx-q[0,0])*(q[1,1]-q[0,1]))/d; b0=1-b1-b2; ok=(b0>-.08)&(b1>-.08)&(b2>-.08)
                Y,X=yy[ok],xx[ok]; pos[Y,X]=b0[ok,None]*px[0][2]+b1[ok,None]*px[1][2]+b2[ok,None]*px[2][2]; nor[Y,X]=b0[ok,None]*px[0][3]+b1[ok,None]*px[1][3]+b2[ok,None]*px[2][3]; hit[Y,X]=True; own[Y,X]=oi
        mask={m:np.zeros((S,S),bool) for m in cell}
        for m,c in cell.items(): X,Y,w,h=c[6]; mask[m][Y:Y+h,X:X+w]=True
        for oi,(o,_,_) in enumerate(V): q=o.name.split('.')[0]; mask['v'+q if q in('Body','Face') else q.split('_')[-1]]=own==oi
        J={b[0]:np.array(b[2:]) for b in bones}; img=paint(img,pos,nor,{m:mask[m] for m in mask},J)
        from scipy.ndimage import distance_transform_edt as D
        ix=D(~hit,return_distances=False,return_indices=True); img=img[ix[0],ix[1]]
        os.makedirs(WORK+'/crew',exist_ok=True); Image.fromarray((np.clip(img,0,1)*255).round().astype('u1')).save(f'{WORK}/crew/{name}.png'); json.dump(dict(p=P,n=N,t=[[1,0,0,1]]*len(P),uv=U,b=B,w=W_,i=I,parts=lumps,bones=bones),open(f'{WORK}/crew/{name}.json','w'))
        print(name,'面',len(I)//3,'高',round(max(p[1] for p in P),3),{m:c[6][2:] for m,c in cell.items()})
    curl=.35; wrap=(); big=1.; lift={} # lift：哪根骨头的关节挪多远
mix=lambda c,h,m:c*(1-m[...,None])+(rgb(h) if isinstance(h,str) else h)*m[...,None]
lum=lambda c:c@np.array([.3,.59,.11])
def rot(s,c,P,n,M,J,skin='8fa588',shade='4c5a4c',blood=.5,seed=1,eyes='f2e27a',eyebig=1.):
    # 皮肤发青、眼窝发黑、嘴边和身上带血
    sk=sum(M.get(k,0) for k in('SKIN','HAND'))>0; l=lum(c)[...,None]; k=noise3(P,14,seed); k2=noise3(P,40,seed+1); y=(s.eye*K,s.mouth*K)
    base=rgb(shade)+(rgb(skin)-rgb(shade))*np.clip(l*1.75-.10,0,1.25); base=base*(1-.30*sm(.52,.72,k)[...,None]); base=mix(base,'5d3b4a',.45*sm(.60,.74,k2)); c=np.where(sk[...,None],base,c)
    fr=(P[...,2]<-.03)&(sk>0); d=np.min([np.hypot((P[...,0]-q*.031*K*s.big)/1.15,P[...,1]-y[0]+.002) for q in(-1,1)],0); c=mix(c,'1d1518',.92*sm(.030,.010,d/s.big)*fr); c=mix(c,'6a2a2e',.35*sm(.045,.024,d)*sm(.012,.024,d)*fr)
    dm=np.hypot(P[...,0]/1.25,P[...,1]-y[1]+.014); run=(abs(P[...,0]+.004*np.sin(P[...,1]*160))<.024*(1-.35*sm(y[1],y[1]-.07,P[...,1])))*(P[...,1]<y[1])*(P[...,1]>y[1]-.085); c=mix(c,'4a0d0f',np.clip(.95*sm(.038,.022,dm+.012*(k2-.5))+.85*run*sm(.35,.6,k),0,1)*fr)
    if 'EYES' in M: e=M['EYES']; q=lum(c); c=np.where(e[...,None],np.where((q<.42)[...,None],rgb('2a1a08'),rgb(eyes)),c)
    return c
def bleed(c,P,M,on,seed,amount=.5,col='4b1012'):
    k=noise3(P,9,seed+20)+.35*(noise3(P,45,seed+21)-.5); t=.80-.22*amount; return mix(c,col,.88*sm(t,t+.035,k)*on)
def load_part(s,outfit,want,m,ratio): # 从另一套衣服上借一件
    got=s.load(f'{SRC}/outfit/{s.sex}_{outfit}.gltf',lambda n:want in n); s.tex[m]=tex(f'{SRC}/outfit/T_{outfit}_BaseColor.png',1024)
    for o in got: s.name(o,m); s.thin(o,ratio)
    return got
def thick(s,k,push=None): # 按骨头把身子撑粗：k 是骨头名到倍数，push 再按位置往外顶
    B=s.rig.data.bones
    for o in s.obs:
        nm={g.index:g.name for g in o.vertex_groups}
        for v in o.data.vertices:
            p=v.co.copy(); d=Vector()
            for g in v.groups:
                b=nm[g.group]; f=k.get(b,k.get(b[:-2]))
                if f and b in B: h=B[b].head_local; t=(B[b].tail_local-h).normalized(); q=p-h; d+=(q-t*q.dot(t))*(f-1)*g.weight
            v.co=p+d
            if push: v.co+=Vector(push(*v.co))
def skirt(s,n,z0,z1,r0,r1,m,nu=20,nv=5,flare=1.,cy=.03,ruff=.012): # 裙摆：上头跟着胯，往下渐渐跟着腿
    side=1 if s.rig.data.bones['thigh_l'].head_local.x>0 else -1
    fn=lambda u,v:(lambda R,c,q:((R[0]+ruff*v*math.sin(u*T*7))*math.sin(u*T),cy-(R[1]+ruff*v*math.sin(u*T*7+1))*math.cos(u*T),z0+(z1-z0)*v+ruff*1.6*v**4*math.sin(u*T*5)))((r0[0]+(r1[0]-r0[0])*v**flare,r0[1]+(r1[1]-r0[1])*v**flare),0,0)
    o=s.add(n,s.grid(fn,nu,nv),m,None); g={b:o.vertex_groups.new(name=b) for b in('pelvis','thigh_l','thigh_r')}
    for v in o.data.vertices:
        t=.80*min(1,max(0,(z0-v.co.z)/(z0-z1)))**.8; a=float(sm(-.09,.09,v.co.x*side)); g['pelvis'].add([v.index],1-t,'REPLACE'); g['thigh_l'].add([v.index],t*a,'REPLACE'); g['thigh_r'].add([v.index],t*(1-a),'REPLACE')
    return o
def ball(s,n,c,r,m,bone,nu=10,nv=6): return s.add(n,s.grid(lambda u,v:(c[0]+r[0]*math.cos(u*T)*math.sin(v*math.pi),c[1]+r[1]*math.sin(u*T)*math.sin(v*math.pi),c[2]-r[2]*math.cos(v*math.pi)),nu,nv),m,bone)
