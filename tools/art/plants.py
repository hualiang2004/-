"""芦苇和草捆。用法：python plants.py <输出目录>，再由 tools/bake_models.gd 转成游戏用的。
材质种类 sway 是会随风摆的叶片。"""
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from sculpt import *
OUT=sys.argv[1]+'/'; PI=math.pi
def blade(m,a,r,h,lean,w,tone):
    """一片从地里长出来、越往上越弯的长叶。"""
    d=V((math.cos(a),math.sin(a),0)); s=V((-d.y,d.x,0)); bm=bmesh.new(); rows=[]
    for t,k in ((0,.7),(.35,1),(.7,.75),(1,0)):
        p=d*(r+lean*t*t)+V((0,0,h*(t-.18*lean*t*t)))
        rows.append([bm.verts.new(p+s*w*k*j) for j in ((-1,1) if k else (0,))])
    for x,y in zip(rows,rows[1:]): bm.faces.new((x[0],x[1],*y[::-1]))
    m.add(bm,'sway:'+tone)
def reeds(m):
    random.seed(4); u=random.uniform
    for i in range(46): blade(m,u(0,2*PI),u(.02,.34),u(1.0,1.9),u(.15,.65),u(.016,.028),random.choice(['7d8f3c','99a24a','b8a95a','6a8038']))
    for i in range(9):
        a=u(0,2*PI); r=u(.03,.26); h=u(1.55,2.15); l=u(.05,.22); x,y=math.cos(a),math.sin(a)
        p=lambda t:(x*(r+l*t*t),y*(r+l*t*t),h*t)
        m.tube([p(0),p(.5),p(.84)],[.010,.009,.008],'sway:a39a55',n=3)
        m.tube([p(.82),p(.835),p(.95),p(.965)],[.012,.030,.028,.010],'sway:6e4326',n=6)
        m.tube([p(.96),p(1.04)],[.006,.002],'sway:c4b070',n=3)
def bale(m):
    R=.72; L=1.25; random.seed(6)
    bm=bmesh.new(); n=22; xs=[-L/2,-L/2+.05,-.32,-.29,0,.29,.32,L/2-.05,L/2]; rows=[]
    for x in xs:
        q=R*(.93 if abs(x)>L/2-.01 else .965 if abs(abs(x)-.305)<.02 else 1)
        rows.append([bm.verts.new((x,math.cos(2*PI*k/n)*q*(1+.018*math.sin(k*5.1+x*3)),R+math.sin(2*PI*k/n)*q*(1+.018*math.sin(k*3.7)))) for k in range(n)])
    for a,b in zip(rows,rows[1:]):
        for k in range(n): bm.faces.new((a[k],a[(k+1)%n],b[(k+1)%n],b[k]))
    for row,x in ((rows[0],-1),(rows[-1],1)):
        bm.faces.new(row)
    for v in bm.verts: v.co.z=max(v.co.z,.05)*1.0-.05
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]); m.add(bm,'woodv:a98a5e')
    for x in (-.305,.305): m.tube([(x,math.cos(2*PI*k/16)*(R-.005),R-.05+math.sin(2*PI*k/16)*(R-.005)) for k in range(17)],[.014]*17,'cloth:8a5a34',n=3)
    for x in (-1,1): # 端面上一圈圈卷起来的草
        spiral=[(k*.62,.05+.60*k/36) for k in range(37)]
        m.tube([(x*(L/2+.004),math.cos(a)*r*x,R-.05+math.sin(a)*r) for a,r in spiral],[.020]*37,'plain:7a6040',n=3,flat=.5)
    for i in range(26):
        a=random.uniform(-.2,PI+.2); x=random.uniform(-.55,.55); p=V((x,math.cos(a)*R*.97,R-.05+math.sin(a)*R*.97)); d=V((random.uniform(-.6,.6),math.cos(a+random.uniform(-.8,.8)),math.sin(a))).normalized()
        m.tube([p,p+d*random.uniform(.08,.18)],[.009,.003],'plain:c0a274',n=3)
    for i in range(14):
        a=random.uniform(0,2*PI); r=random.uniform(.75,1.0); m.tube([(math.cos(a)*r,math.sin(a)*r*.9,.012),(math.cos(a+.25)*r*1.1,math.sin(a+.25)*r,.012)],[.012,.004],'plain:a3865a',n=3)
for name,make in dict(reeds=reeds,hay_bale=bale).items():
    if len(sys.argv)>2 and name not in sys.argv[2:]: continue
    m=Model(name); make(m)
    if name=='hay_bale': # 滚轴朝前后，草纹才会绕着圈走
        for o in m.parts: o.data.transform(Matrix.Rotation(PI/2,4,'Z'))
    m.export(OUT+name+'.glb')
