"""零散的场景物件。用法：python props.py <输出目录>"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from sculpt import *
bpy.ops.wm.read_factory_settings(use_empty=True)
OUT=sys.argv[1]+'/'; PI=math.pi
MET='metal:a9a59c'; DARK='rubber:26272b'
def save(name,f,**k): m=Model(name); f(m); m.export(OUT+name+'.glb',**k)
def barrel(m):
    m.cyl(.29,.88,(0,0,.44),'paint:tint',n=16,bev=.02,sub=.4)
    for z in(.03,.3,.58,.86): m.cyl(.304,.035,(0,0,z),'paint:tint',n=16,bev=.012)
    m.cyl(.05,.03,(.13,.1,.90),MET,n=8,bev=.006); m.cyl(.27,.01,(0,0,.885),DARK,n=16,bev=0)
def rail(m):
    pts=[(-.02,.48),(-.07,.53),(-.02,.62),(-.07,.71),(-.02,.76),(.02,.76),(-.03,.71),(.02,.62),(-.03,.53),(.02,.48)]
    bm=bmesh.new(); a=[bm.verts.new((-2,y,z)) for y,z in pts]; b=[bm.verts.new((2,y,z)) for y,z in pts]
    for i in range(10): bm.faces.new((a[i],b[i],b[(i+1)%10],a[(i+1)%10]))
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); cut(bm,1.0); m.add(bm,MET,False)
    for x in(-1.6,0,1.6): m.box((.1,.12,.8),(x,.09,.4),'metal:5a6068',bev=.01)
def pole(m):
    m.cyl(.15,7.6,(0,0,3.8),'woodv:8a5a34',r2=.11,n=10,bev=.01,sub=2)
    for z,l in((6.9,2.4),(6.2,1.8)):
        m.box((l,.10,.13),(0,-.12,z),'wood:8a5a34',bev=.015)
        for x in(-l*.45,-l*.25,l*.25,l*.45): m.cyl(.045,.15,(x,-.12,z+.13),'glass:5a8a80',n=6,bev=.015)
    for s in(-1,1): m.tube([(s*.1,-.1,6.2),(s*.75,-.13,6.85)],[.02]*2,MET,n=4)
    m.cyl(.2,.6,(.30,-.05,5.5),MET,n=12,bev=.03)
def tire(m):
    m.tube([(.24*math.cos(t),.24*math.sin(t),.11) for t in [i*PI/9 for i in range(19)]],[.105]*19,'rubber:232224',n=8)
    for i in range(18): a=i*PI/9; m.box((.03,.06,.18),(.335*math.cos(a),.335*math.sin(a),.11),'rubber:232224',rot=(0,0,a),bev=0)
def toilet(m):
    W='paint:e9e6da'
    m.cyl(.13,.26,(0,.02,.13),W,r2=.11,n=14,bev=.03); m.blob([((0,.06,.30),(.15,.16,.10),(0,-.08,.33),(.17,.20,.09))],W,vox=.022,tris=420)
    m.tube([(.155*math.cos(t),-.06+.21*math.sin(t),.425) for t in [i*PI/9 for i in range(19)]],[.032]*19,'paint:d9d2bd',n=6,flat=1.3); m.cyl(.13,.02,(0,-.07,.41),'glass:2e5560',n=14,bev=0)
    m.box((.42,.18,.38),(0,.24,.63),W,bev=.045,seg=2); m.box((.46,.22,.06),(0,.24,.85),W,bev=.025); m.box((.36,.05,.42),(0,.12,.62),'paint:d9d2bd',rot=(-.12,0,0),bev=.02,seg=2); m.cyl(.03,.02,(0,.22,.885),MET,n=8,bev=.005)
def pack(m):
    A='cloth:tint'; B='cloth:8b4f2c'
    m.box((.40,.24,.46),(0,0,.27),A,bev=.09,seg=2,sub=.3); m.box((.42,.27,.14),(0,-.005,.49),B,bev=.05,seg=2,sub=.3); m.box((.27,.08,.20),(0,-.15,.18),B,bev=.035)
    for x in(-.12,.12): m.box((.04,.02,.32),(x,-.135,.36),'cloth:4b3324',bev=.005); m.box((.06,.03,.05),(x,-.145,.40),'metal:b9a565',bev=.006)
    m.cyl(.085,.50,(0,.0,.635),'cloth:4f7a5a',rot=(0,PI/2,0),n=12,bev=.025); [m.cyl(.092,.035,(x,0,.635),'cloth:4b3324',rot=(0,PI/2,0),n=12,bev=.005) for x in(-.14,.14)]
def hydrant(m):
    P='paint:tint'; m.cyl(.19,.06,(0,0,.03),P,bev=.01); m.cyl(.125,.55,(0,0,.32),P,bev=.02); m.cyl(.16,.05,(0,0,.58),P,bev=.012); m.ball(.13,(0,0,.60),P,sc=(1,1,.9)); m.cyl(.035,.06,(0,0,.74),MET,n=6,bev=0)
    for s in(-1,1): m.cyl(.065,.12,(s*.16,0,.44),P,rot=(0,PI/2,0),n=10,bev=.012); m.cyl(.045,.05,(s*.235,0,.44),MET,rot=(0,PI/2,0),n=6,bev=.005)
    m.cyl(.085,.12,(0,-.15,.40),P,rot=(PI/2,0,0),n=12,bev=.012); m.cyl(.055,.05,(0,-.225,.40),MET,rot=(PI/2,0,0),n=6,bev=.005)
def tub(m):
    W='paint:e9e6da'; pts=[(.80,.38),(.80,.38)]
    def ring(rx,ry,z,n=20,p=.55): return [(rx*math.copysign(abs(math.cos(t))**p,math.cos(t)),ry*math.copysign(abs(math.sin(t))**p,math.sin(t)),z) for t in [2*PI*i/n for i in range(n)]]
    bm=bmesh.new(); R=[[bm.verts.new(q) for q in ring(*a)] for a in((.60,.24,.06),(.72,.32,.22),(.76,.36,.50),(.80,.40,.54),(.80,.40,.58),(.74,.34,.58),(.70,.31,.52),(.62,.26,.24),(.5,.18,.18))]
    for a,b in zip(R,R[1:]):
        for i in range(20): bm.faces.new((a[i],a[(i+1)%20],b[(i+1)%20],b[i]))
    bm.faces.new(R[-1]); bm.faces.new(R[0][::-1]); bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,W)
    bm=bmesh.new(); bm.faces.new([bm.verts.new(q) for q in ring(.69,.30,.44)]); m.add(bm,'glass:4c8ca0',False)
    for x in(-.5,.5):
        for y in(-.2,.2): m.ball(.055,(x,y,.04),'metal:b9a565',n=1)
    m.tube([(-.70,.34,.5),(-.70,.34,1.6),(-.60,.25,1.72),(-.45,.12,1.70)],[.022]*4,MET,n=6); m.cyl(.09,.05,(-.42,.10,1.67),MET,r2=.04,n=10,bev=.01); m.ball(.05,(.3,.05,.47),'paint:f0c22c',n=1)
def rock(seed):
    def f(m):
        rnd=random.Random(seed); bm=bmesh.new(); bmesh.ops.create_icosphere(bm,subdivisions=3,radius=1); off=V((seed*3.1,seed*1.7,0))
        for v in bm.verts:
            d=v.co.normalized(); v.co=d*(1+.35*noise.noise(d*1.1+off)); 
        for _ in range(9):
            n=V((rnd.gauss(0,1),rnd.gauss(0,1),rnd.gauss(0,.8))).normalized(); lim=rnd.uniform(.62,.86)
            for v in bm.verts:
                k=v.co.dot(n)
                if k>lim: v.co-=n*(k-lim)*.92
        for v in bm.verts: v.co=V((v.co.x*.5,v.co.y*.5,max(-.12,v.co.z*.42)+.12))
        me=bpy.data.meshes.new('t'); bm.to_mesh(me); bm.free(); o=bpy.data.objects.new('t',me); bpy.context.collection.objects.link(o); d=o.modifiers.new('d','DECIMATE'); d.ratio=.24
        dg=bpy.context.evaluated_depsgraph_get(); bm=bmesh.new(); bm.from_object(o,dg); bpy.data.objects.remove(o); m.add(bm,'stone:tint',False)
    return f
def stump(m):
    m.cyl(.26,.34,(0,0,.17),'woodv:6b4a30',r2=.22,n=12,bev=.01); m.cyl(.20,.02,(0,0,.345),'wood:c79a62',n=12,bev=0)
    for i in range(5): a=i*1.26; m.tube([(.18*math.cos(a),.18*math.sin(a),.12),(.36*math.cos(a),.36*math.sin(a),.03),(.48*math.cos(a+.2),.48*math.sin(a+.2),.0)],[.08,.05,.01],'woodv:6b4a30',n=5)
for n,f in dict(barrel=barrel,rail=rail,pole=pole,tire=tire,toilet=toilet,backpack=pack,hydrant=hydrant,bathtub=tub,rock_a=rock(1),rock_b=rock(2),rock_c=rock(5),stump=stump).items(): save(n,f)
