import os; SRC,WORK=os.environ['HERO_SRC'],os.environ['HERO_WORK'] # 素材放哪、做到一半的东西放哪，见 build.sh
import bpy,math,sys,json
from mathutils import Matrix,Vector,Euler
import numpy as np
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC+'/outfit/Male_Ranger.gltf'); rig=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
def rm(o): bpy.data.objects.remove(o,do_unlink=True)
for o in list(bpy.data.objects):
    if 'Icosphere' in o.name or 'Hood' in o.name or 'Pauldron' in o.name: rm(o)
cloth=[o for o in bpy.data.objects if o.type=='MESH']
def mat(n,img,alpha=False,normal=None,rough=.8,color=None,metal=0.):
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; p=t.nodes['Principled BSDF']; p.inputs['Roughness'].default_value=rough; p.inputs['Metallic'].default_value=metal
    if color: p.inputs['Base Color'].default_value=(*color,1)
    if img:
        i=t.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(WORK+f'/t/{img}.png'); t.links.new(i.outputs[0],p.inputs['Base Color'])
        if alpha: t.links.new(i.outputs[1],p.inputs['Alpha']); m.surface_render_method='BLENDED'
    if normal:
        i=t.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(WORK+f'/t/{normal}.png'); i.image.colorspace_settings.name='Non-Color'; k=t.nodes.new('ShaderNodeNormalMap'); t.links.new(i.outputs[0],k.inputs['Color']); t.links.new(k.outputs[0],p.inputs['Normal'])
    m.use_backface_culling=not alpha; return m
C=mat('CLOTH','cloth',normal='Normal'); H=mat('HAND','hand')
for o in cloth:
    for i,m in enumerate(o.data.materials): o.data.materials[i]=H if 'Regular' in m.name else C
before=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=SRC+'/face.glb'); new=[o for o in bpy.data.objects if o not in before]
vr=[o for o in new if o.type=='ARMATURE'][0]; parts=[o for o in new if o.type=='MESH' and 'Ico' not in o.name]
M={'FaceBrow':('brow',1),'FaceMouth':('mouth',0),'EyeIris':('iris',1),'EyeHighlight':('shine',1),'EyeWhite':('white',0),'Face_00':('face',0),'FaceEyelash':('lash',1),'FaceEyeline':('line',1),'EyeExtra':('extra',1),'Body':('body',0),'HairBack':('hairb',0),'HAIR_01':('hair1',0),'HAIR_02':('hair2',0)}
mk={}
S=1.17; hj=vr.matrix_world@vr.data.bones['J_Bip_C_Head'].head_local; tj=rig.matrix_world@rig.data.bones['Head'].head_local
X=Matrix.Translation(tj+Vector((0,-.004,.0)))@Matrix.Scale(S,4)@Matrix.Rotation(math.pi,4,'Z')@Matrix.Translation(-hj)
EX=dict(BRW_Angry=.45,EYE_Angry=.20,MTH_Up=.55,MTH_Fun=.22,MTH_Close=.0)
heads=[]
for o in parts:
    nm=o.name; me=o.data
    if me.shape_keys:
        base=np.empty(len(me.vertices)*3,'f'); me.shape_keys.key_blocks[0].data.foreach_get('co',base); out=base.copy()
        for k in me.shape_keys.key_blocks:
            for e,w in EX.items():
                if k.name.endswith('Fcl_'+e): q=np.empty_like(base); k.data.foreach_get('co',q); out+=(q-base)*w
        o.shape_key_clear(); me.vertices.foreach_set('co',out)
    keep=[]; 
    for i,m in enumerate(me.materials):
        hit=[v for k,v in M.items() if k in m.name]; keep.append(bool(hit))
        if hit:
            n,al=hit[0]
            if n not in mk: mk[n]=mat(n.upper(),n,bool(al))
            me.materials[i]=mk[n]
    W=o.matrix_world.copy(); o.parent=None; o.modifiers.clear(); o.matrix_world=Matrix(); me.transform(X@W); o.vertex_groups.clear()
    import bmesh; b=bmesh.new(); b.from_mesh(me); bad=[f for f in b.faces if not keep[f.material_index] or (nm.startswith('Body') and 'HAIRB' not in me.materials[f.material_index].name and (f.calc_center_median().z<1.50 or abs(f.calc_center_median().x)>.10))]
    bmesh.ops.delete(b,geom=bad,context='FACES'); b.to_mesh(me); b.free()
    vg=o.vertex_groups.new(name='Head'); ng=o.vertex_groups.new(name='neck_01')
    for v in me.vertices:
        t=min(1,max(0,(v.co.z-1.54)/.06)) if nm.startswith('Body') else 1; vg.add([v.index],t,'REPLACE'); ng.add([v.index],1-t,'REPLACE')
    heads.append(o)
    if nm.startswith('Hair'):
        d=o.modifiers.new('d','DECIMATE'); d.ratio=.22
rm(vr)
for o in cloth:
    r={'Boots':.21,'Arms':.33,'Belt':.24,'Bracer':.24,'Body':.62,'Legs':.75}
    for k,v in r.items():
        if k in o.name: d=o.modifiers.new('d','DECIMATE'); d.ratio=v; o.modifiers.move(len(o.modifiers)-1,0); break
# ---- 围巾、风镜 ----
def obj(n,me,m,bone):
    o=bpy.data.objects.new(n,me); bpy.context.scene.collection.objects.link(o); me.materials.append(m); g=o.vertex_groups.new(name=bone); g.add(range(len(me.vertices)),1,'REPLACE'); heads.append(o)
    for p in me.polygons: p.use_smooth=True
    return o
def grid(fn,nu,nv,*_):
    vs=[fn(i/nu,k/nv) for i in range(nu+1) for k in range(nv+1)]; w=nv+1; fs=[(i*w+k,(i+1)*w+k,(i+1)*w+k+1,i*w+k+1) for i in range(nu) for k in range(nv)]
    me=bpy.data.meshes.new('g'); me.from_pydata(vs,[],fs); u=me.uv_layers.new(name='UVMap')
    for l in me.loops: u.data[l.index].uv=(l.vertex_index//w/nu,l.vertex_index%w/nv)
    me.update(); return me
RED=mat('SCARF','scarf',rough=.9); T=2*math.pi
def scarf(R,z,r,tilt,ph):
    def f(u,v):
        a=(u+.5)*T; b=(v+.5)*T; fold=1+.20*math.sin(3*b+2*math.sin(a+ph)+2*a)+.10*math.sin(5*b-3*a+ph); q=r*fold
        return ((R+q*math.cos(b))*math.sin(a),.035-(R*1.02+q*math.cos(b))*math.cos(a)-.004, z+q*1.15*math.sin(b)-tilt*(.5+.5*math.cos(a))**2+.006*math.sin(2*a+ph))
    return f
obj('scarf1',grid(scarf(.088,1.545,.031,.030,0),30,10),RED,'neck_01'); obj('scarf2',grid(scarf(.100,1.518,.030,.058,2),30,10),RED,'spine_03')
def tail(ln,ph,w0,dx,dy):
    def f(u,v):
        q=v-.5; w=w0*(.60+.55*math.sin(u*2.2))*(1-.35*u**6*(v>.5)*(int(v*8)%2)); k=.022*math.sin(7*u+ph)*u; return (.075+ln*dx*u+k,.125+ln*dy*u-.4*k+.016*math.sin(9*q+ph+6*u)*u, 1.535-ln*.50*u*u+.03*math.sin(6*u+ph)*u+q*w)
    return grid(f,18,8)
RD=mat('SCARF2','tail',rough=.9); RD.use_backface_culling=False
obj('tail1',tail(.36,.6,.095,.78,.66),RD,'spine_03'); obj('tail2',tail(.27,2.6,.08,.60,.85),RD,'spine_03')
# 风镜架在额头上
hz=tj.z; zc=hz+.196; cy=tj.y+.022
STR=mat('STRAP',None,color=(.035,.03,.03),rough=.8); FR=mat('FRAME',None,color=(.55,.42,.20),rough=.35,metal=.6); LE=mat('LENS',None,color=(1.0,.42,.03),rough=.12)
rx,ry=.143,.153
def strap(u,v):
    a=u*T; b=v*T; q=.0045*math.cos(b); y=cy-((ry if math.cos(a)>0 else ry-.034)+q)*math.cos(a); return ((rx+q)*math.sin(a),y,zc+.017*max(-1,min(1,1.4*math.sin(b)))-.062*(.5-.5*math.cos(a)))
obj('strap',grid(strap,24,5),STR,'Head')
def ringat(sx,prof,m,n):
    a=.345*sx; c=Vector((math.sin(a)*(rx+.010),cy-math.cos(a)*(ry+.012),zc+.002)); d=Vector((math.sin(a)*.9,-math.cos(a),.30)).normalized(); s=Vector((0,0,1)).cross(d).normalized(); t=d.cross(s)
    def f(u,v): i=v*(len(prof)-1); k=min(int(i),len(prof)-2); w=i-k; r=prof[k][0]*(1-w)+prof[k+1][0]*w; h=prof[k][1]*(1-w)+prof[k+1][1]*w; return tuple(c+(s*math.cos(u*T)*1.12+t*math.sin(u*T))*r+d*h)
    obj(n,grid(f,16,len(prof)-1),m,'Head')
for s in(-1,1):
    ringat(s,[(.030,-.024),(.037,-.012),(.039,.006),(.036,.013),(.030,.013),(.028,.005)],FR,f'fr{s}'); ringat(s,[(.030,.005),(.022,.009),(.010,.011),(.0005,.012)],LE,f'le{s}')
bpy.ops.mesh.primitive_uv_sphere_add(segments=10,ring_count=6,radius=.012,location=(0,cy-ry-.018,zc+.002)); b=bpy.context.object; b.scale=(1.6,.8,.7); bpy.ops.object.transform_apply(); b.data.materials.append(FR); b.vertex_groups.new(name='Head').add(range(len(b.data.vertices)),1,'REPLACE'); heads.append(b)
# ---- 废土家当 ----
from mathutils.bvhtree import BVHTree
vv=[];ff=[]
for o in cloth:
    if 'Body' in o.name or 'Legs' in o.name:
        k=len(vv); vv+=[o.matrix_world@v.co for v in o.data.vertices]; ff+=[[i+k for i in p.vertices] for p in o.data.polygons]
BV=BVHTree.FromPolygons(vv,ff)
def hit(x,z,back=False):
    p=BV.ray_cast(Vector((x,1 if back else -1,z)),Vector((0,-1 if back else 1,0)))[0]; return p
CAN=mat('CANVAS','canvas',rough=.95); LEA=mat('LEATHER','leather',rough=.75); RUB=mat('RUBBER','rubber',rough=.85); TIN=mat('TIN','tin',rough=.6); ROL=mat('ROLL','roll',rough=.95); YEL=mat('YELLOW','hazard',rough=.7); STEEL=mat('STEEL','steel',rough=.45,metal=.35)
def rbox(n,c,sz,m,bone,rot=(0,0,0),bev=.012,puff=0):
    bpy.ops.mesh.primitive_cube_add(size=1); o=bpy.context.object; o.name=n; o.data.transform(Matrix.LocRotScale(None,None,sz)); 
    b=o.modifiers.new('b','BEVEL'); b.width=bev; b.segments=1 if max(sz)<.11 else 2
    if puff: q=o.modifiers.new('s','SUBSURF'); q.levels=q.render_levels=1
    dg=bpy.context.evaluated_depsgraph_get(); me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); rm(o); me.transform(Matrix.Translation(c)@Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()); return obj(n,me,m,bone)
def tube(n,pts,r,m,bone,seg=12,flat=1.0,vrep=1):
    pts=[Vector(p) for p in pts]
    def at(u): i=min(int(u*(len(pts)-1)),len(pts)-2); return pts[i].lerp(pts[i+1],u*(len(pts)-1)-i)
    def f(u,v):
        i=min(int(round(u*(len(pts)-1))),len(pts)-1); d=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); a=d.orthogonal().normalized() if abs(d.z)<.9 else Vector((1,0,0)); b=d.cross(a); return tuple(at(u)+(a*math.cos(v*T)+b*math.sin(v*T))*r)
    return obj(n,grid(f,len(pts)-1,seg),m,bone)
def cyl(n,a,b,r,m,bone,seg=12,lip=.0):
    a,b=Vector(a),Vector(b); d=(b-a).normalized(); s=d.orthogonal().normalized(); t=d.cross(s); L=(b-a).length
    prof=[(0.001,0),(r*.80,0),(r*.97,.006),(r,.02),(r,L-.02),(r*.97,L-.006),(r*.80,L),(0.001,L)]
    def f(u,v): q=prof[min(int(round(v*7)),7)]; return tuple(a+d*q[1]+(s*math.cos(u*T)+t*math.sin(u*T))*q[0])
    return obj(n,grid(f,seg,7),m,bone)
def ribbon(n,pts,w,m,bone,side=(1,0,0),off=.010,th=.006): # 贴身的带子
    side=Vector(side); P=[Vector(p) for p in pts]
    def f(u,v):
        i=min(int(round(u*(len(P)-1))),len(P)-1); d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized(); nn=d.cross(side).normalized(); sd=nn.cross(d).normalized()
        if (P[i]-Vector((0,.03,P[i].z))).dot(nn)<0: nn=-nn
        q=[(-.5,-1),(-.5,1),(-.42,1.5),(.42,1.5),(.5,1),(.5,-1)][min(int(round(v*5)),5)]; return tuple(P[i]+sd*q[0]*w+nn*(off+q[1]*th*.5))
    return obj(n,grid(f,len(P)-1,5),m,bone)
# 轮胎护肩：两层胎皮，盖在左肩外侧
def tyre(x0,x1,R,tilt,n):
    def f(u,v):
        a=(u-.5)*math.radians(230)+math.radians(4); w=math.sin(v*math.pi); prof=[(0,-.016),(0,.0),(.10,.013),(.30,.018),(.5,.019),(.7,.018),(.9,.013),(1,.0),(1,-.016)][min(int(round(v*8)),8)]
        blk=.007 if (int(u*12+(.5 if v>.5 else 0))%2==0 and .15<prof[0]<.85 and abs(prof[0]-.5)>.05) else 0; r=R+prof[1]+blk; x=x0+(x1-x0)*prof[0]; return (x,.062+r*math.sin(a),1.452+r*math.cos(a)*1.02+tilt*(x-x0))
    return obj(n,grid(f,36,8),RUB,'upperarm_l')
tyre(.175,.285,.088,-.10,'tyre1'); tyre(.275,.350,.074,-.14,'tyre2')
for a in(-62,0,62): q=math.radians(a); rbox(f'bolt{a}',Vector((.230,.062+.114*math.sin(q),1.446+.116*math.cos(q))),(.026,.020,.014),STEEL,'upperarm_l',rot=(-a,0,0),bev=.004)
ribbon('tstrap',[hit(x,1.452-.55*(.17-x)) for x in(.165,.13,.09,.05,.01,-.03,-.07,-.11,-.14)],.030,LEA,'spine_03',side=(0,0,1),off=.012)
# 背包、铺盖卷、油桶
for sx in(-1,1):
    front=[hit(sx*(.105+.010*math.sin(i)),1.50-.043*i) for i in range(6)]; ribbon(f'pst{sx}',[Vector((sx*.10,.13,1.52)),Vector((sx*.10,.08,1.553)),Vector((sx*.10,.03,1.550))]+front,.036,LEA,'spine_03')
rbox('pack',(0,.262,1.325),(.27,.150,.33),CAN,'spine_03',bev=.045); rbox('flap',(0,.268,1.455),(.285,.168,.085),CAN,'spine_03',rot=(-6,0,0),bev=.035); rbox('pocket',(0,.350,1.262),(.225,.055,.175),CAN,'spine_03',bev=.022)
for sx in(-1,1): rbox(f'pb{sx}',(sx*.075,.352,1.425),(.024,.018,.12),LEA,'spine_03',bev=.005); rbox(f'pk{sx}',(sx*.075,.362,1.395),(.036,.012,.028),STEEL,'spine_03',bev=.004)
cyl('roll',(-.215,.255,1.553),(.215,.255,1.553),.062,ROL,'spine_03')
for sx in(-1,1): cyl(f'rs{sx}',(sx*.115-.014,.255,1.553),(sx*.115+.014,.255,1.553),.0665,LEA,'spine_03')
rbox('can',(-.185,.265,1.300),(.085,.150,.20),TIN,'spine_03',bev=.016); cyl('cap',(-.185,.215,1.39),(-.185,.215,1.425),.018,STEEL,'spine_03',10); rbox('grip',(-.185,.290,1.415),(.018,.075,.016),TIN,'spine_03',bev=.006)
# 腰包、扳手
rbox('pouch1',(.168,-.028,1.035),(.070,.085,.095),LEA,'pelvis',rot=(0,-8,28),bev=.014); rbox('pf1',(.172,-.034,1.066),(.078,.094,.040),LEA,'pelvis',rot=(0,-8,28),bev=.012)
rbox('pouch2',(-.176,.040,1.030),(.050,.110,.105),LEA,'pelvis',rot=(0,8,0),bev=.014)
wr=lambda n,c,s,rot=(0,8,0): rbox(n,c,s,STEEL,'pelvis',rot=rot,bev=.005)
wr('w1',(-.200,.040,1.04),(.012,.022,.22)); wr('w2',(-.214,.024,1.150),(.014,.020,.055),(24,8,0)); wr('w3',(-.214,.060,1.150),(.014,.020,.055),(-24,8,0))
# ---- 朋克：尖刺、铁皮、铁链、牛头、面具 ----
RST=mat('RUST','rust',rough=.8); BON=mat('BONE','bone',rough=.8); RAG=mat('RAG','rag',rough=.95); RAG.use_backface_culling=False; PLT=mat('PLATE','plate',rough=.7); TEE=mat('TEETH','teeth',rough=.8); FLG=mat('FLAG','flag',rough=.95); FLG.use_backface_culling=False
def cone(n,p,d,r,l,m,bone,bend=(0,0,0),seg=6,nu=1):
    p=Vector(p); d=Vector(d).normalized(); a=d.orthogonal().normalized(); b=d.cross(a); bend=Vector(bend)
    def f(u,v): k=(1-u)*r+.0006; return tuple(p+d*l*u+bend*u*u+(a*math.cos(v*T)+b*math.sin(v*T))*k)
    return obj(n,grid(f,nu,seg),m,bone)
c0=Vector((0,.062,1.452))
for k,(x,a) in enumerate(((.205,-50),(.205,0),(.205,48),(.255,-26),(.255,24),(.312,-40),(.312,8),(.312,52))):
    a=math.radians(a); d=Vector((.25,math.sin(a),math.cos(a))); R=.105 if x<.29 else .088; cone(f'sp{k}',c0+Vector((x,math.sin(a)*R,math.cos(a)*R-.12*(x-.18))),d,.017,.070 if x<.29 else .052,STEEL,'upperarm_l'); cone(f'sb{k}',c0+Vector((x,math.sin(a)*R,math.cos(a)*R-.12*(x-.18))),d,.024,.008,RST,'upperarm_l')
# 右肩：锈铁皮叠片
def sheet(x0,x1,R,span,n,m):
    def f(u,v):
        a=(u-.5)*math.radians(span)+math.radians(6); e=.004*math.sin(9*u*6.28)*(v>.9); r=R+.010*v+(-.012 if False else 0); return (x0+(x1-x0)*v+e,.062+r*math.sin(a),1.452+r*math.cos(a)-.18*abs(x0+(x1-x0)*v-x0))
    o=obj(n,grid(f,14,3),m,'upperarm_r'); d=o.modifiers.new('t','SOLIDIFY'); d.thickness=.007; return o
sheet(-.165,-.250,.100,200,'sh1',PLT); sheet(-.225,-.300,.088,180,'sh2',RST); sheet(-.280,-.345,.077,165,'sh3',PLT)
for k in range(5):
    a=math.radians(-72+36*k+6); cone(f'rv{k}',(-.185,.062+.104*math.sin(a),1.450+.104*math.cos(a)),(0,math.sin(a),math.cos(a)),.0085,.010,STEEL,'upperarm_r',seg=6)
# 小臂铁皮加刺
for sx,b in((1,'lowerarm_l'),(-1,'lowerarm_r')):
    def f(u,v): a=(u-.5)*math.radians(140); r=.062-.010*v; return (sx*(.475+.155*v),.066+r*math.sin(a)*1.0,1.452+r*math.cos(a))
    o=obj(f'vam{sx}',grid(f,8,3),RST if sx>0 else STEEL,b); o.modifiers.new('t','SOLIDIFY').thickness=.006
    for k in range(3): x=.500+.048*k; cone(f'vs{sx}{k}',(sx*x,.066,1.452+.060-.003*k),(sx*.3,0,1),.011,.036,STEEL,b)
# 膝盖：铁皮加刺
for sx,b in((-1,'calf_r'),(1,'calf_l')):
    y=-.066; rbox(f'kn{sx}',(sx*.086,y,.555),(.112,.026,.120),PLT if sx<0 else RST,b,bev=.012)
    if sx<0:
        for k in range(3): cone(f'ks{k}',(sx*.086+(k-1)*.030,y-.012,.560+.018*(k==1)),(0,-1,.15),.013,.045,STEEL,b)
for a0 in(-1,1):
    for b0 in(-1,1): cone(f'kr{a0}{b0}',(.086+a0*.040,-.078,.555+b0*.044),(0,-1,0),.008,.008,STEEL,'calf_l',seg=6)
# 腰带牛头扣，和车头那只一样
def skull(c,s,bone):
    c=Vector(c)
    def f(u,v):
        z=1-2*u; w=(.62-.30*u+.18*math.exp(-((u-.22)/.16)**2))*math.sin(min(1,u*6+.02)*math.pi/2)*math.sin(min(1,(1-u)*7+.02)*math.pi/2); a=v*T; return tuple(c+Vector((w*math.cos(a)*.62,-abs(math.sin(a))*w*.55*(1 if math.sin(a)>0 else .1),z*1.0))*s)
    obj('skull',grid(f,9,10),BON,bone)
    for sx in(-1,1):
        cone(f'horn{sx}',c+Vector((sx*.30,-.10,.62))*s,(sx,-.1,.05),.15*s,1.35*s,BON,bone,bend=Vector((sx*-.05,-.10,.95))*s,nu=6); bpy.ops.mesh.primitive_uv_sphere_add(segments=6,ring_count=4,radius=.135*s,location=c+Vector((sx*.21,-.27,.42))*s); e=bpy.context.object; me=e.data.copy(); me.transform(e.matrix_world.copy() if False else Matrix.Translation(e.location)); rm(e); obj(f'eye{sx}',me,STR,bone)
p=hit(0,1.115); skull(p+Vector((0,-.022,-.010)),.060,'spine_01')
# 铁链
def chain(n,A,B,sag,k,bone,out):
    A,B,out=Vector(A),Vector(B),Vector(out)
    P=[A.lerp(B,i/k)+Vector((0,0,-sag*4*(i/k)*(1-i/k)))+out*(4*(i/k)*(1-i/k)) for i in range(k+1)]
    vs=[];fs=[]
    for i in range(k):
        c=(P[i]+P[i+1])/2; d=(P[i+1]-P[i]); L=d.length*.72; d.normalize(); a=d.cross(Vector((0,1,0))).normalized(); b=d.cross(a); a=a if i%2 else b; b=d.cross(a); o0=len(vs)
        for u in range(6):
            q=u/6*T; cc=c+d*math.cos(q)*L+a*math.sin(q)*L*.62; rd=(d*math.cos(q)+a*math.sin(q)).normalized()
            for v in range(3): w=v/3*T; vs.append(tuple(cc+(rd*math.cos(w)+b*math.sin(w))*.0034))
        for u in range(6):
            for v in range(3): fs.append((o0+u*3+v,o0+((u+1)%6)*3+v,o0+((u+1)%6)*3+(v+1)%3,o0+u*3+(v+1)%3))
    me=bpy.data.meshes.new(n); me.from_pydata(vs,[],fs); me.uv_layers.new(name='UVMap'); me.update(); obj(n,me,STEEL,bone)
chain('ch1',hit(.055,1.085)+Vector((0,-.02,0)),(.165,-.045,1.075),.085,13,'pelvis',(0,-.03,0)); chain('ch2',hit(.045,1.085)+Vector((0,-.02,0)),(.170,-.02,1.07),.135,17,'pelvis',(0,-.035,0))
# 防毒面具挂在胸前
g=hit(0,1.37)+Vector((0,-.040,.0)); 
def mk_(u,v): a=v*T; w=math.sin(u*math.pi); return (g.x+.056*w*math.cos(a)*(1.05-.25*(math.sin(a)<0)),g.y-.050*math.cos(u*math.pi)*-1*-1,g.z+.052*w*math.sin(a))
obj('mask',grid(mk_,6,12),RUB,'spine_03')
for sx in(-1,1):
    a=g+Vector((sx*.030,-.022,-.014)); d=Vector((sx*.75,-.75,-.35)).normalized(); cyl(f'fl{sx}',a,a+d*.055,.027,PLT,'spine_03',10); cyl(f'fm{sx}',a+d*.050,a+d*.062,.021,STEEL,'spine_03',12)
cyl('valve',g+Vector((0,-.030,-.004)),g+Vector((0,-.060,-.006)),.016,STEEL,'spine_03',12)
for sx in(-1,1): tube(f'ms{sx}',[g+Vector((sx*.045,.0,.02)),g+Vector((sx*.060,.005,.075)),Vector((sx*.075,-.06,1.52))],.005,LEA,'spine_03',6)
# 破布围腰
def rag(x0,x1,ln,ph,yf):
    def f(u,v):
        x=x0+(x1-x0)*u; tear=.75+.25*math.sin(37*u+ph)*math.sin(13*u+ph); d=v*ln*tear; y=yf(x); return (x*(1+.18*v),y+(.03*v+.010*math.sin(16*u+ph)*v)*(1 if y>.03 else -1),1.035-d)
    return grid(f,14,5)
back=lambda x:.045+.125*math.sqrt(max(0,1-(x/.20)**2))
obj('rag1',rag(-.185,.03,.40,1.,back),RAG,'pelvis'); obj('rag2',rag(-.02,.185,.31,3.,back),RAG,'pelvis')
# 背包：鲨鱼牙、排气管、破旗、滚边刺
obj('teeth',grid(lambda u,v:(.104-.208*u,.386-.003*(2*u-1)**2,1.342-.165*v),6,4),TEE,'spine_03')
for k,(x,h) in enumerate(((.165,.40),(.205,.31))):
    tube(f'ex{k}',[(x,.300,1.15),(x,.305,1.18),(x,.300,1.15+h*.6),(x,.300,1.15+h),(x+.012,.325,1.15+h+.045),(x+.03,.365,1.15+h+.075)],.0195,RST if k else STEEL,'spine_03',10)
    for z in(1.20,1.36): cyl(f'eb{k}{z}',(x,.300,z),(x,.300,z+.022),.0245,LEA,'spine_03',10)
tube('pole',[(-.150,.330,1.20),(-.158,.334,1.55),(-.170,.340,1.98)],.0065,STEEL,'spine_03',6)
obj('flag',grid(lambda u,v:(-.168-.012*v*0-.020*math.sin(5*u)*u,.340+.235*u*(1-.16*(int(v*8)%2)*(u>.95)),1.965-.150*v*(1-.25*u)-.05*u*u+.012*math.sin(7*u+2*v)),12,8),FLG,'spine_03')
for k in range(5): cone(f'rsp{k}',(-.16+.08*k,.262,1.612),(0,.15,1),.013,.042,STEEL,'spine_03')
for o in heads: m=o.modifiers.new('a','ARMATURE'); m.object=rig

# ---- 接到游戏的骨架上 ----
def turn(b,x=0,y=0,z=0):
    p=rig.pose.bones[b]; B=rig.data.bones[b].matrix_local.to_3x3(); p.rotation_mode='QUATERNION'; p.rotation_quaternion=(B.inverted()@Euler((math.radians(x),math.radians(y),math.radians(z))).to_matrix()@B).to_quaternion()
K=.865; DROP=math.degrees(math.atan2(.7880,.6157))
for s_,q_ in(('l',1),('r',-1)):
    turn(f'upperarm_{s_}',0,DROP*q_,0)
    for i,f in enumerate(['index','middle','ring','pinky']):
        for k,a in((1,38+4*i),(2,52),(3,30)): turn(f'{f}_0{k}_{s_}',0,a*q_,0)
    turn(f'thumb_01_{s_}',0,14*q_,-14*q_); turn(f'thumb_02_{s_}',0,10*q_,-26*q_)
bpy.context.view_layer.update()
G=lambda v:np.array([-v[0],v[2],v[1]])*K
jo=lambda b:G(rig.matrix_world@rig.pose.bones[b].head)
BN=[['hips','','pelvis'],['spine','waist','spine_02'],['chest','spine','spine_03'],['head','neck','Head']]; FIN=(('thumb','thumb'),('index','index'),('grip','middle'))
for sd,e in(('_L','l'),('_R','r')):
    BN+=[['arm'+sd,'clav'+sd,'upperarm_'+e],['fore'+sd,'arm'+sd,'lowerarm_'+e],['hand'+sd,'fore'+sd,'hand_'+e],['leg'+sd,'hips','thigh_'+e],['shin'+sd,'leg'+sd,'calf_'+e],['foot'+sd,'shin'+sd,'foot_'+e]]
BN+=[['waist','hips','spine_01'],['neck','chest','neck_01']]
for sd,e in(('_L','l'),('_R','r')): BN+=[['clav'+sd,'chest','clavicle_'+e]]
for sd,e in(('_L','l'),('_R','r')): BN+=[['toe'+sd,'foot'+sd,'ball_'+e]]
for sd,e in(('_L','l'),('_R','r')):
    for a,b in FIN: BN+=[[f'{a}{k}{sd}',f'{a}{k-1}{sd}' if k>1 else 'hand'+sd,f'{b}_0{k}_{e}'] for k in(1,2,3)]
bones=[[a,b,*map(float,jo(c))] for a,b,c in BN]
def bent(c): # 摆成游戏的站姿时，这块骨头比张开胳膊的站姿转了多少
    q=((rig.pose.bones[c].matrix.to_3x3())@(rig.data.bones[c].matrix_local.to_3x3().inverted())).to_quaternion(); return [-q.x,q.z,q.y,q.w]
json.dump(dict(names=[b[:2] for b in BN],src=[b[2] for b in BN],bent=[bent(b[2]) for b in BN],scale=K),open(WORK+'/t/bind.json','w'))
hd=np.array(bones[3][2:]); ch=np.array(bones[2][2:])
hc=hd+np.array([0,.20,0])*K
for n,u,p in(('hair_F','head',hc+[0,.03,-.10]),('hair_B','head',hc+[0,.0,.11]),('hair_L','head',hc+[-.12,.02,0]),('hair_R','head',hc+[.12,.02,0]),('pack','chest',G((0,.17,1.50))),('tail','chest',G((.075,.125,1.535)))): bones.append([n,u,*map(float,p)])
IX={b[0]:i for i,b in enumerate(bones)}
MAPB={'root':'hips'}; MAPB.update({c:a for a,_,c in BN})
for sd,e in(('_L','l'),('_R','r')):
    MAPB['ball_leaf_'+e]='toe'+sd
    for f in('ring','pinky'):
        for k in(1,2,3): MAPB[f'{f}_0{k}_{e}']=f'grip{k}{sd}'
    for f,g in(('ring','grip'),('pinky','grip'),('middle','grip'),('index','index'),('thumb','thumb')): MAPB[f'{f}_04_leaf_{e}']=g+'3'+sd
def group(n):
    for pre,g in(('Male_Ranger_Arms_Bracer','fore'),('Male_Ranger_Arms','shirt'),('Male_Ranger_Body_Belt','belt'),('Male_Ranger_Body','vest'),('Male_Ranger_Legs','pants'),('Male_Ranger_Feet','boot'),('Hair','hair'),('Face','head'),('scarf','scarf'),('tail','tail'),('strap','goggles'),('fr','goggles'),('le','goggles'),('Sphere','goggles'),
        ('tyre','tire'),('sp','tire'),('sb','tire'),('bolt','tire'),('tstrap','tire'),('sh','sheet'),('rv','sheet'),('valve','mask'),('va','fore'),('vs','fore'),('kn','knee'),('ks','knee'),('kr','knee'),('skull','belt'),('horn','belt'),('eye','belt'),('ch','belt'),('pouch','belt'),('pf','belt'),('w','belt'),
        ('mask','mask'),('fl0','mask'),('fl1','mask'),('fl-','mask'),('fm','mask'),('ms','mask'),('rag','rag')):
        if n.startswith(pre): return g
    return 'pack'
CELL=json.load(open(WORK+'/t/atlas.json')); dg=bpy.context.evaluated_depsgraph_get()
P,N_,U,B_,W_,I=[],[],[],[],[],[]; parts={}; seen={}; cnt={}
for o in cloth+heads:
    base=o.name.split('.')[0]; ev=o.evaluated_get(dg); me=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=dg); me.calc_loop_triangles(); names=[g.name for g in o.vertex_groups]; uv=me.uv_layers.active or me.uv_layers[0]; cn=me.corner_normals; pg=group(base)
    vw=[]
    for v in me.vertices:
        d={}
        for g in v.groups:
            k=MAPB.get(names[g.group]); 
            if k and g.weight>0: d[k]=d.get(k,0)+g.weight
        p=G(v.co)
        if pg=='hair' or base=='Body':
            low=min(1,max(0,(hc[1]+.02-p[1])/.13)) if pg=='hair' else 0
            if low>0: # 发梢跟着四片头发甩
                x,z=p[0],p[2]-hc[2]; a={'hair_F':max(0,-z),'hair_B':max(0,z),'hair_L':max(0,-x),'hair_R':max(0,x)}; t=sum(q*q for q in a.values())+1e-9; d={'head':1-.8*low,**{k:.8*low*q*q/t for k,q in a.items()}}
        if pg=='pack' and not base.startswith('pst'): d={'pack':1}
        if pg=='tail': t=min(1,np.linalg.norm(p-np.array(bones[IX['tail']][2:]))/.10); d={'chest':1-t,'tail':t}
        if pg=='rag':
            t=min(1,max(0,(1.0*K-p[1])/.22)); s=min(1,max(0,.5-p[0]/.16)); d={'hips':1-.6*t,'leg_L':.6*t*s,'leg_R':.6*t*(1-s)}
        q=sorted(d.items(),key=lambda a:-a[1])[:4] or [('hips',1)]; t=sum(a for _,a in q); vw.append(([IX[a] for a,_ in q]+[0]*(4-len(q)),[a/t for _,a in q]+[0]*(4-len(q))))
    for t in me.loop_triangles:
        m=o.data.materials[t.material_index].name.split('.')[0]; x0,y0,w,h=CELL[m]; g='hand' if m=='HAND' else ('hair' if m=='HAIRB' else ('head' if m=='BODY' else pg))
        if g in('fore','shirt') and all(bones[vw[v][0][0]][0][:4] in('hand','thum','inde','grip') for v in t.vertices): g='hand' # 手套不跟护臂一起换下
        if g=='hair' and max(G(me.vertices[v].co)[1] for v in t.vertices)<1.57: g='locks' # 头盔底下露出来的头发
        uu=[tuple(uv.data[l].uv) for l in t.loops]; ou,ov=math.floor(min(a[0] for a in uu)+1e-4),math.floor(min(a[1] for a in uu)+1e-4); tri=[]
        for l,vi,a in zip(t.loops,t.vertices,uu):
            u=min(1,max(0,a[0]-ou)); v=min(1,max(0,a[1]-ov)); uvq=(round(x0+u*w,5),round(y0+(1-v)*h,5)); n=cn[l].vector; key=(o.name,vi,uvq,round(n.x,2),round(n.y,2),round(n.z,2))
            if key not in seen:
                seen[key]=len(P); P.append([round(float(c),5) for c in G(me.vertices[vi].co)]); nn=G(n)/K; N_.append([round(float(c),4) for c in nn]); U.append(uvq); B_.append(vw[vi][0]); W_.append([round(float(c),4) for c in vw[vi][1]])
            tri.append(seen[key])
        tri=[tri[0],tri[2],tri[1]]; I+=tri; parts.setdefault(g,[]).extend(tri); cnt[base]=cnt.get(base,0)+1
print('TRIS',len(I)//3,'VERTS',len(P),{k:len(v)//3 for k,v in parts.items()}); print(sorted(cnt.items(),key=lambda a:-a[1])[:26]); print('HIGH',max(p[1] for p in P),[(b[0],[round(c,3) for c in b[2:]]) for b in bones])
os_=WORK+'/bake/'; import os; os.makedirs(os_,exist_ok=True)
for n in('hero','zombie_hero'): json.dump(dict(p=P,n=N_,t=[[1,0,0,1]]*len(P),uv=U,b=B_,w=W_,i=I,parts=parts,bones=bones),open(os_+n+'.json','w'))
