# 普通幸存者的配方：老人、包头巾的女人、戴毛线帽的少年。收费站笼子里关的、后来住下的都是他们。用法和 people.py 一样，见 crew.sh
import sys; sys.path.insert(0,__file__.rsplit('/',1)[0])
from raiders import *
FOLK={**SIZE,'CLOTH':560,'FACE':380,**{f'HAIRV{i:02d}':110 for i in range(9)}}
def patch(c,X,Y,on,x0,y0,w,h,col,k): # 一块补丁，四边有针脚
    q=np.maximum(abs(X-x0)/w,abs(Y-y0)/h); p=on&(q<1); c=np.where(p[...,None],rgb(col)*(.72+.45*k)[...,None],c); st=p&(q>.84)&(q<.93)&(np.sin((X+Y)*T/.011)>.1); return np.where(st[...,None],rgb('e8dcc0'),c)
def folk_old(): # 老人：灰白头发、大胡子、鸭舌帽，格子衫外面一件掉色的马甲，肚子有点驼
    s=Man('Male'); metal(s); s.curl=.55; cloth(s,('8a8468','4a4640','4e3826')); fit(s,{'Arms':.16,'Body':.40,'Feet':.26,'Legs':.80}); top=.155*1.15
    s.vface('boy',alive(('8a8680','e4e0d8'),('7a7670','c8c4bc'),('1c1a18','6a7a80'),(.88,.74,.63)),size=1.15,face={'EYE_Joy':.40,'BRW_Joy':.35,'MTH_Fun':.2},trim=lambda c:c.z>top-.066 or c.y<-.075); x,y,z=s.at
    thick(s,{'spine_01':1.10,'spine_02':1.02,'upperarm':.98,'thigh':.98},lambda X,Yy,q:(0,-.018*math.exp(-((q-1.06)/.10)**2-(X/.15)**2)*(Yy<.0),0))
    cz=z+top-.052; r=(.140,.162); s.add('flat',s.grid(lambda u,v:(lambda t,c:(x+r[0]*1.06*max(0,math.cos(v*1.57))**.42*math.sin(t),y-.004-r[1]*1.04*max(0,math.cos(v*1.57))**.42*math.cos(t)-.020*c*(1-v),cz+.124*math.sin(v*1.57)**.8-(.012*max(c,0)+.034*max(-c,0))*(1-v)))(u*T,math.cos(u*T)),22,5),'KNIT','Head')
    s.add('peak',s.grid(lambda u,v:(x+math.sin((u-.5)*2.2)*(r[0]*.95),y-.010-math.cos((u-.5)*2.2)*r[1]*1.0-.058*v*math.cos((u-.5)*2.2)**.8,cz-.004-.020*v-.014*v*(2*u-1)**2),10,2),'KNIT','Head')
    def beard(u,v): a=(u-.5)*2*1.62; f=math.cos(a/1.62*math.pi/2); zt=z+.050-.056*f**.7; zb=z-.030-.085*f**1.1+.008*math.sin(u*T*4.5); R=1+.12*math.sin(math.pi*min(1,v*1.15))**.8-.10*v**3; return (x+.096*R*math.sin(a)*(1-.06*v*f),y+.018-(.098+.030*f*v)*R*math.cos(a)-.020*f,zt+(zb-zt)*v)
    s.add('beard',s.grid(beard,20,6),'BEARD','Head')
    for q in(-1,1): s.tube(f'mous{q}',[(x+q*.002,y-.128,z+.014),(x+q*.026,y-.130,z+.008),(x+q*.050,y-.113,z-.010),(x+q*.058,y-.096,z-.026)],[.011,.015,.012,.003],'MOUS','Head',6)
    for q in(-1,1): s.tube(f'glass{q}',[(x+q*.045+.030*math.cos(t),y-.126+.010*abs(math.cos(t)*q+.3),z+.066+.026*math.sin(t)) for t in np.linspace(0,T,13)],.0032,'BRASS','Head',4)
    s.box('bag',(s.side*.205,.01,.90),(.036,.070,.066),'BAG','pelvis',(0,0,6)); s.tube('bstrap',[(s.side*.185,-.03,.96),(s.side*.045,-.150,1.22),(-s.side*.115,-.060,1.440)],.010,'BAG','spine_02',5); s.solid('BAG','7a5432'); s.solid('BRASS','b8924a')
    for m in('KNIT','BEARD','MOUS'): s.tex[m]=np.ones((160,160,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); B=M['Body']; ax=abs(X_); cl=M['CLOTH']; f=M['FACE']; fa=J['fore_L'][1]; sl=M['Arms']&cl; g=np.repeat(np.clip(lum(c),.24,.62)[...,None],3,-1); el=sl&(Y>fa-.05); sh=(B&(Y>.86))|el
        c=np.where(sh[...,None],plaid(g*1.15,P,sh,'7a94a8','d8d0b8',.060),c); ve=B&(Y>.88)&~((Z<0)&(ax<.030+.30*np.clip(Y-1.12,0,1))); c=np.where(ve[...,None],rgb('6b5038')*(np.clip(lum(c)/.42,.6,1.3)*(.78+.4*k))[...,None],c); ed=ve&(Z<0)&(ax<.036+.30*np.clip(Y-1.12,0,1)); c=np.where(ed[...,None],rgb('4a3422'),c)
        for y0 in(.98,1.06): c=np.where((ve&(Z<0)&(abs(ax-.085)<.034)&(abs(Y-y0)<.0035))[...,None],rgb('4a3422'),c)
        gl=sl&~el; c=np.where(gl[...,None],rgb('8a7a5a')*np.clip(lum(c)/.28,.55,1.3)[...,None],c); L=M['Legs']&cl&(Y<.84); c=np.where(L[...,None],rgb('5c6048')*np.clip(lum(c)/.20,.5,1.5)[...,None]*(.85+.3*k)[...,None],c); c=patch(c,X_,Y,M['Legs']&cl&(Z<0),.085,.50,.045,.050,'8a4a34',k)
        c=worn(c,P,M,k,k2)*1.08; q=M['KNIT']; c=np.where(q[...,None],rgb('6a6a62')*(.70+.5*noise3(P,90,14,1))[...,None],c); c=mix(c,'3e3e3a',.7*sm(.86,.95,np.sin(X_*T/.024))*q)
        bd=M['BEARD']|M['MOUS']; w2=noise3(np.dstack([X_*4,Y*.35,Z*4]),26,8,2); c=np.where(bd[...,None],(rgb('8e8a84')*(1-w2[...,None])+rgb('f0ece4')*w2[...,None])*(.82+.25*np.sin(np.arctan2(X_,-Z-.02)*52+5*k))[...,None],c)
        e=(s.at.z+.062)*K; w=lambda x0,y0,sl_,ln:sm(.0022,.0004,abs(Y-y0-sl_*(ax-x0)))*sm(ln,ln*.4,abs(ax-x0-ln)); c=mix(c,'8a5a44',.62*np.clip(w(.058,e+.004,.35,.010)+w(.058,e-.004,-.25,.010)+w(.050,e-.030,-.35,.012),0,1)*f); return np.dstack([c,a])
    s.bake('folk_old',{**FOLK,'KNIT':150,'BEARD':170,'MOUS':60,'BAG':8},paint,fingers=True)
def folk_woman(): # 女人：黄底白点的头巾、蓝布衬衫、打补丁的长围裙
    s=Man('Female'); metal(s); s.curl=.5; cloth(s,('4a7a86','5a4a3c','5a3d28')); fit(s,{'Arms':.15,'Body':.45,'Feet':.28,'Legs':.60}); top=.155*1.14
    s.vface('shino',alive(('24140e','6a3e26'),('24140e','5a3624'),('1a2014','6a9a5a'),(.92,.79,.70)),size=1.14,face={'BRW_Joy':.35,'MTH_Fun':.35},trim=lambda c:c.y>.02 and c.z>.02 or c.z>top-.045 or c.z<-.055,thin=.22); x,y,z=s.at; cz=z+.075
    s.add('scarf',s.grid(lambda u,v:(lambda a,p:(lambda R:(x+.143*R*math.sin(a)*math.sin(p),y+.010-.156*R*math.cos(a)*math.sin(p),cz+.026+.160*math.cos(p)))(1+.030*math.sin(p)*math.sin(a*7+p*2)*(.35+.65*(math.cos(a)<.3))))((u-.5)*T,.02+(1.25+1.05*(.5-.5*math.cos((u-.5)*T))**.8)*v),30,8),'CLOAK','Head')
    ball(s,'knot',(x,y+.160,cz-.050),(.034,.026,.028),'RAG','Head',8,5)
    for i,o in enumerate((-.035,.035)): ribbon(s,f'kn{i}',[(x+o*.3,y+.150,cz-.040),(x+o*1.2,y+.182,cz-.100),(x+o*1.7,y+.175,cz-.180)],.056,'RAG','Head')
    skirt(s,'apron',1.03,.54,(.156,.140),(.226,.216),'APRON',24,5,ruff=.010); s.box('pin',(-.075,-.150,1.24),(.012,.006,.018),'BRASS','spine_03'); s.solid('BRASS','c8a04a')
    for m in('CLOAK','APRON','RAG'): s.tex[m]=np.ones((200,200,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); B=M['Body']; ax=abs(X_); cl=M['CLOTH']; f=M['FACE']; l=np.clip(lum(c)/.42,.45,1.35)[...,None]; fa=J['fore_L'][1]; sl=M['Arms']&cl
        sh=B&(Y>.86); c=np.where(sh[...,None],rgb('4f8492')*l**.6*(.84+.32*k)[...,None],c); up=sl&(Y>fa+.02); c=np.where(up[...,None],rgb('4f8492')*np.clip(lum(c)/.42,.45,1.12)[...,None],c); cu=sl&(abs(Y-fa-.030)<.014); c=np.where(cu[...,None],rgb('d8d0b8')*(.75+.35*k)[...,None],c); lo=sl&(Y<fa+.016); c=np.where(lo[...,None],rgb('a08a64')*np.clip(lum(c)/.25,.55,1.3)[...,None],c)
        v=B&(Z<-.02)&(ax<.004)&(Y>1.0); c=np.where(v[...,None],rgb('2c4c56'),c); bt=B&(Z<-.02)&(np.hypot(X_,(Y+.01)%.050-.025)<.0065)&(Y>1.0); c=np.where(bt[...,None],rgb('f0e4c0'),c); co=B&(Y>1.225); c=np.where(co[...,None],rgb('d8d0b8')*l**.5,c)
        ap=M['APRON']|B&(abs(Y-.900)<.020); c=np.where(ap[...,None],rgb('a85a3c')*(.76+.40*k)[...,None],c); st=M['APRON']&(abs(np.sin(np.arctan2(X_,-Z)*13))>.965); c=np.where(st[...,None],rgb('d8a070')*(.8+.3*k)[...,None],c); hem=M['APRON']&(abs(Y-.545)<.008); c=np.where(hem[...,None],rgb('e8d4a8'),c)
        fr=M['APRON']&(Z<0); c=patch(c,X_,Y,fr,.080,.70,.048,.045,'4f7a86',k); c=patch(c,X_,Y,fr,-.075,.60,.036,.036,'c8a24a',k); c=worn(c,P,M,k,k2)*1.06; a[M['APRON']&(Y<.522+.02*(k2-.5))]=0
        h=M['CLOAK']|M['RAG']; c=np.where(h[...,None],rgb('e0a832')*(.74+.42*k)[...,None],c); zz_=Z-(s.at.y+.010)*K; R_=np.hypot(X_,zz_); tl=M['RAG']; u_=np.where(tl,X_,np.arctan2(X_,-zz_)*.125*np.clip(R_/.125,.35,1)); v_=np.where(tl,Y,np.arctan2(R_,Y-(cz+.026)*K)*.155); dt=h&(np.hypot((u_+.016*(np.floor(v_/.030)%2))%.032-.016,v_%.030-.015)<.0062); c=np.where(dt[...,None],rgb('f8f0dc'),c)
        e=(s.at.z+.062)*K; c=mix(c,'e0705a',.28*sm(.028,.006,np.hypot(ax-.046,Y-e+.034))*f); c=mix(c,'5a4634',.40*sm(.016,.007,np.hypot((X_+.052)*.6,Y-e+.045)+.02*(k2-.5))*f); return np.dstack([c,a])
    s.bake('folk_woman',{**FOLK,'CLOAK':200,'APRON':200},paint,fingers=True)
def folk_boy(): # 少年：红毛线帽、大一号的军绿外套、长围巾，裤子膝盖上打着补丁
    s=Man('Male'); metal(s); s.curl=.6; cloth(s,('6a7a48','3c4a62','5a3d28')); fit(s,{'Arms':.30,'Body':.44,'Feet':.30,'Legs':.95}); top=.155*1.16
    s.vface('face',alive(('1c1210','5a3a28'),('1c1210','4a3024'),('24160c','a8743c'),(.93,.81,.72)),size=1.16,face={'BRW_Joy':.4,'MTH_Fun':.6},trim=lambda c:c.z>top-.066 or c.y>.03 and c.z>top-.085,thin=.14); x,y,z=s.at
    thick(s,{'spine_01':.94,'spine_02':.96,'upperarm':1.02,'thigh':.92,'calf':.94}); cz=z+top-.060; r=(.140,.160)
    dome(s,'beanie',(x,y+.006,cz),r,.150,'KNIT',nu=20,nv=6); s.add('cuff',s.grid(lambda u,v:(lambda R:(x+r[0]*R*math.sin(u*T),y+.006-r[1]*R*math.cos(u*T),cz-.018+.058*v+.012*math.cos(u*T)))(1.02+.050*math.sin(math.pi*min(1,.15+.80*v))),24,4),'CUFF','Head')
    s.add('scarf',s.grid(lambda u,v:(lambda t,p:((.106+.030*math.cos(p))*math.sin(t),.000-(.110+.030*math.cos(p))*math.cos(t),1.482+.042*math.sin(p)-.030*math.cos(t)))(u*T,v*T),18,8),'CLOAK','spine_03'); ribbon(s,'tail',[(.050,-.128,1.44),(.066,-.172,1.32),(.070,-.176,1.18),(.066,-.172,1.05)],.076,'CLOAK','spine_03')
    s.box('radio',(s.side*-.190,-.02,.94),(.024,.036,.054),'IRON','pelvis',(0,0,8)); s.tube('ant',[(s.side*-.190,-.02,.99),(s.side*-.195,-.02,1.10)],.004,'IRON','pelvis',4)
    for m in('KNIT','CUFF','CLOAK'): s.tex[m]=np.ones((180,180,4))
    def paint(img,P,n,M,J):
        c,a,k,k2,X_,Y,Z=base(img,P,M); B=M['Body']; ax=abs(X_); cl=M['CLOTH']; f=M['FACE']; l=np.clip(lum(c)/.42,.5,1.35)[...,None]; sl=M['Arms']&cl; ja=B&(Y>.86); c=np.where(ja[...,None],rgb('707c4c')*l**.7*(.82+.36*k)[...,None],c); c=np.where(sl[...,None],rgb('707c4c')*np.clip(lum(c)/.28,.5,1.35)[...,None],c)
        zi=ja&(Z<0)&(ax<.006); c=np.where(zi[...,None],rgb('c8b070'),c)
        for y0 in(.985,1.14): q=np.maximum(abs(ax-.082)/.038,abs(Y-y0)/.036); po=ja&(Z<0)&(q<1); c=np.where((po&((q>.90)|(Y>y0+.016)&(Y<y0+.020)))[...,None],rgb('3e4628'),c)
        cu=sl&(Y<J['hand_L'][1]+.090)&(Y>J['hand_L'][1]+.05); c=np.where(cu[...,None],rgb('3e4628')*(.8+.4*k)[...,None],c); c=patch(c,X_,Y,M['Legs']&cl&(Z<0),-.085,.48,.046,.055,'b0683a',k); c=patch(c,X_,Y,sl,J['fore_L'][0],J['fore_L'][1]+.03,.05,.03,'8a5a3a',k); c=worn(c,P,M,k,k2)*1.08
        th=np.arctan2(X_,-Z); rb=.5+.5*np.sin(th*46); cb=.5+.5*np.sin(Y*T/.012+np.sign(np.sin(th*46))); q=M['KNIT']; c=np.where(q[...,None],rgb('b83a2a')*(.55+.32*rb+.20*cb+.15*k)[...,None],c); zz=q&(abs(Y-(cz+.075)*K-.007*np.sign(np.sin(th*18)))<.006); c=np.where(zz[...,None],rgb('f0e4c8'),c); q=M['CUFF']; c=np.where(q[...,None],rgb('e8dcc0')*(.60+.40*rb+.15*k)[...,None],c)
        q=M['CLOAK']; c=np.where(q[...,None],rgb('3a6a84')*(.74+.42*k)[...,None],c); st=q&(((Y*1.0+.02)%.056)<.018)&(Y<1.33); c=np.where(st[...,None],rgb('e8dcc0')*(.8+.3*k)[...,None],c); c=np.where(q[...,None],c*(.88+.16*np.sin(Y*T/.007))[...,None],c)
        e=(s.at.z+.062)*K; g=noise3(P,230,9,1); c=mix(c,'b8623a',.30*sm(.70,.76,g)*sm(.022,.008,abs(Y-e+.026))*sm(.070,.045,ax)*f); return np.dstack([c,a])
    s.bake('folk_boy',{**FOLK,'KNIT':160,'CUFF':120,'CLOAK':170,'IRON':50},paint,fingers=True)
if __name__=='__main__':
    for n in sys.argv[1:]: globals()[n]()
