"""雕模型用的小工具，跑在 Blender 的 Python 模块里（pip install bpy）。

材质名写成“种类:颜色”，例如 cloth:46688a；颜色写 tint 表示用游戏里给的漆色，
种类写 glow 表示自发光。种类和 Shapes.Kind 对应，转换见 tools/bake_models.gd。
正面朝 -Y，导出成 glb 以后由 bake_models.gd 转成游戏用的网格。
"""
import bpy,bmesh,math,random
from mathutils import Vector as V,Matrix,Euler,noise
from mathutils.bvhtree import BVHTree
MATS={}
def mat(n):
    m=bpy.data.materials.get(n) or bpy.data.materials.new(n); return m
class Model:
    """一个模型 = 多个零件，按材质名分槽，最后合并并写入顶点色(AO, 边缘, 随机)。"""
    def __init__(s,name): s.name=name; s.parts=[]
    def add(s,bm,m,smooth=True,M=None):
        if M is not None: bm.transform(M)
        me=bpy.data.meshes.new('p'); bm.to_mesh(me); bm.free()
        if smooth: me.polygons.foreach_set('use_smooth',[True]*len(me.polygons))
        me.materials.append(mat(m)); o=bpy.data.objects.new('p',me); bpy.context.collection.objects.link(o)
        s.parts.append(o); return o
    def box(s,size,loc,m,rot=(0,0,0),bev=.03,seg=1,taper=None,sub=.9):
        bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
        for v in bm.verts:
            v.co=V((v.co.x*size[0],v.co.y*size[1],v.co.z*size[2]))
            if taper and v.co.z>0: v.co.x*=taper[0]; v.co.y=v.co.y*taper[1]+(taper[2] if len(taper)>2 else 0)
        if bev>0: 
            b=min(bev,min(size)*.45)
            bmesh.ops.bevel(bm,geom=bm.edges[:],offset=b,segments=seg,profile=.6,affect='EDGES')
        cut(bm,sub)
        return s.add(bm,m,bev>0,Matrix.Translation(V(loc))@Euler(rot).to_matrix().to_4x4())
    def cyl(s,r,h,loc,m,rot=(0,0,0),r2=None,n=14,bev=.015,sub=.9):
        n=min(n,16)
        bm=bmesh.new(); bmesh.ops.create_cone(bm,cap_ends=True,segments=n,radius1=r,radius2=r if r2 is None else r2,depth=h)
        if bev>0:
            es=[e for e in bm.edges if len(e.link_faces)==2 and any(len(f.verts)>4 for f in e.link_faces)]
            bmesh.ops.bevel(bm,geom=es,offset=min(bev,h*.4),segments=1,profile=.6,affect='EDGES')
        cut(bm,sub)
        return s.add(bm,m,True,Matrix.Translation(V(loc))@Euler(rot).to_matrix().to_4x4())
    def ball(s,r,loc,m,sc=(1,1,1),rot=(0,0,0),n=2):
        bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=n,radius=r)
        return s.add(bm,m,True,Matrix.Translation(V(loc))@Euler(rot).to_matrix().to_4x4()@Matrix.Diagonal(V((*sc,1))))
    def tube(s,pts,radii,m,n=6,flat=1.0):
        bm=bmesh.new(); prev=None; up=V((0,0,1)); rings=[]
        P=[V(p) for p in pts]
        for i,p in enumerate(P):
            d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized()
            a=d.cross(up); a=a.normalized() if a.length>.01 else V((1,0,0)); b=a.cross(d).normalized()
            rings.append([bm.verts.new(p+a*math.cos(t)*radii[i]+b*math.sin(t)*radii[i]*flat) for t in [2*math.pi*k/n for k in range(n)]])
        for r0,r1 in zip(rings,rings[1:]):
            for k in range(n): bm.faces.new((r0[k],r0[(k+1)%n],r1[(k+1)%n],r1[k]))
        bm.faces.new(rings[0][::-1]); bm.faces.new(rings[-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
        return s.add(bm,m)
    def blob(s,shapes,m,vox=.018,smooth=5,tris=400):
        """shapes: [(p0,r0,p1,r1)] 锥形胶囊并集，再体素重建成一个光滑整体。"""
        me=bpy.data.meshes.new('b'); bm=bmesh.new()
        for p0,r0,p1,r1 in shapes:
            t=bmesh.new()
            for p,r in ((p0,r0),(p1,r1)):
                q=bmesh.ops.create_icosphere(t,subdivisions=3,radius=1)['verts']
                rr=r if isinstance(r,(tuple,list)) else (r,r,r)
                for v in q: v.co=V((v.co.x*rr[0],v.co.y*rr[1],v.co.z*rr[2]))+V(p)
            h=bmesh.ops.convex_hull(t,input=t.verts[:])
            bmesh.ops.delete(t,geom=[g for g in set(h['geom_interior'])|set(h['geom_unused']) if isinstance(g,bmesh.types.BMVert)],context='VERTS')
            mm=bpy.data.meshes.new('t'); t.to_mesh(mm); t.free(); bm.from_mesh(mm)
        bm.to_mesh(me); bm.free(); o=bpy.data.objects.new('b',me); bpy.context.collection.objects.link(o)
        r=o.modifiers.new('r','REMESH'); r.mode='VOXEL'; r.voxel_size=vox
        k=o.modifiers.new('s','SMOOTH'); k.iterations=smooth; k.factor=.5
        dg=bpy.context.evaluated_depsgraph_get(); dg.update(); full=sum(len(p.vertices)-2 for p in o.evaluated_get(dg).data.polygons)
        d=o.modifiers.new('d','DECIMATE'); d.ratio=min(1,tris/max(full,1))
        dg=bpy.context.evaluated_depsgraph_get(); ev=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); bpy.data.objects.remove(o)
        ev.materials.clear(); ev.materials.append(mat(m)); ev.polygons.foreach_set('use_smooth',[True]*len(ev.polygons))
        q=bpy.data.objects.new('p',ev); bpy.context.collection.objects.link(q); s.parts.append(q); return q
    def export(s,path,rays=40,dist=.9,ground=True,low=0,cull=False,weigh=False):
        random.seed(1)
        bm=bmesh.new(); mats=[]; isl=[]
        for o in s.parts:
            me=o.data; n=me.materials[0].name
            if n not in mats: mats.append(n)
            c=len(bm.faces); cv=len(bm.verts); me.transform(o.matrix_world); bm.from_mesh(me); bm.faces.ensure_lookup_table(); bm.verts.ensure_lookup_table()
            for f in bm.faces[c:]: f.material_index=mats.index(n)
            r=random.random(); isl+= [r]*(len(bm.verts)-cv)
        bm.normal_update(); bvh=BVHTree.FromBMesh(bm); L=bm.loops.layers.float_color.new('Col')
        dirs=[]
        for i in range(rays):
            z=1-(i+.5)/rays; a=i*2.399963; q=math.sqrt(1-z*z); dirs.append(V((q*math.cos(a),q*math.sin(a),z)))
        if cull: # 四面八方都被别的零件或地面挡死的面，玩家看不到，删掉
            def shut(f):
                c=f.calc_center_median(); q=V((0,0,1)).rotation_difference(f.normal)
                for p in [c]+[c.lerp(e,k) for k in(.9,.65,.4,.2) for e in [v.co for v in f.verts]+[(a.co+b.co)/2 for a,b in zip(f.verts,[*f.verts][1:]+[f.verts[0]])]]:
                    o=p+f.normal*.003
                    for d in dirs:
                        w=q@d; end=o+w*20
                        if (not ground or end.z>0) and bvh.ray_cast(o,w,20)[0] is None: return False
                return True
            gone=[f for f in bm.faces if shut(f)]; bmesh.ops.delete(bm,geom=gone,context='FACES_ONLY')
            bm.verts.index_update(); bm.verts.ensure_lookup_table(); keep=[v for v in bm.verts if v.link_faces]; isl=[isl[v.index] for v in keep]
            bmesh.ops.delete(bm,geom=[e for e in bm.edges if not e.link_faces],context='EDGES'); bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS'); bm.verts.index_update(); bm.faces.ensure_lookup_table()
        val=[]
        for v in bm.verts:
            n=v.normal; q=V((0,0,1)).rotation_difference(n); hit=0; o=v.co+n*.004
            for d in dirs:
                w=q@d; h=bvh.ray_cast(o,w,dist)
                if h[0] is not None: hit+=1-h[3]/dist*.7
                elif ground and w.z<0 and o.z+w.z*dist<0: hit+=.6
            ao=1-hit/rays
            cv=0; k=0
            for e in v.link_edges:
                u=(e.other_vert(v).co-v.co)
                if u.length>1e-6: cv+=-n.dot(u.normalized()); k+=1
            val.append((max(low,ao),max(0,min(1,(cv/max(k,1))*3.2)),isl[v.index]))
        for f in bm.faces:
            for l in f.loops: a=val[l.vert.index]; l[L]=(a[0],a[1],a[2],1)
        me=bpy.data.meshes.new(s.name); bm.to_mesh(me); bm.free()
        for n in mats: me.materials.append(mat(n))
        for o in s.parts: bpy.data.objects.remove(o)
        ob=bpy.data.objects.new(s.name,me); bpy.context.collection.objects.link(ob)
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active=ob
        if weigh: q=ob.modifiers.new('w','WEIGHTED_NORMAL'); q.keep_sharp=True; q.weight=80 # 大面保持平，只有倒角是圆的
        me.color_attributes.active_color_index=0; me.color_attributes.render_color_index=0
        tri=sum(len(p.vertices)-2 for p in me.polygons)
        bpy.ops.export_scene.gltf(filepath=path,use_selection=True,export_vertex_color='ACTIVE',export_all_vertex_colors=False,export_apply=True,export_animations=False)
        print('MODEL',s.name,tri,'tris',mats); bpy.data.objects.remove(ob)
def cut(bm,mx):
    if not mx: return
    for _ in range(5):
        es=[e for e in bm.edges if e.calc_length()>mx]
        if not es: break
        bmesh.ops.subdivide_edges(bm,edges=es,cuts=1,use_grid_fill=True)
    bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
