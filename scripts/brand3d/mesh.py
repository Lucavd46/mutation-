"""Maillages 3D originaux de MUTATION, construits par le calcul : monogramme en ruban et sneaker générique (aucune marque).
Usage : python mesh.py ../../apps/mobile/assets/3d   (module bpy, numpy, scipy, pillow)

Format .mu3d, petit-boutiste : 'MU3D', nb sommets u16, nb triangles u16, nb de triangles à peindre d'abord u16
(la semelle : toujours sous la tige, vue d'en haut), puis par sommet i16 x,y,z (32767 = 1),
i8 nx,ny,nz, u8 occlusion, u16 u,v (65535 = 1), puis triangles u16 × 3. La texture est à part, en WebP."""
import math, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.interpolate import PchipInterpolator as Pc

def grid_faces(a,b,close=False):
    F=[]
    for i in range(a-1):
        for j in range(b if close else b-1):
            p,q=i*b+j,i*b+(j+1)%b;r,s=p+b,q+b;F+=[(p,r,q),(q,r,s)]
    return F
def normals(V,F):
    V=np.asarray(V,float);F=np.asarray(F);n=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);N=np.zeros_like(V)
    for k in range(3): np.add.at(N,F[:,k],n)
    return N/np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-9)
class Mesh:
    def __init__(s): s.V=[];s.N=[];s.T=[];s.F=[];s.first=(0,0)
    def add(s,V,F,UV,N=None,out=None):
        """out : point intérieur, pour orienter les faces vers l'extérieur."""
        V=np.asarray(V,float);F=[tuple(f) for f in F]
        A=V[np.array(F)];c=V.mean(0) if out is None else np.asarray(out);n=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0])
        if np.einsum('ij,ij->i',n,A.mean(1)-c).sum()<0: F=[(a,c2,b) for a,b,c2 in F]
        o=len(s.V);s.N+=list(normals(V,F) if N is None else N);s.V+=list(V);s.T+=[tuple(t) for t in UV];s.F+=[tuple(o+i for i in f) for f in F]
    def finish(s):
        V=np.array(s.V);c=(V.max(0)+V.min(0))/2;V=V-c;s.V=V/np.linalg.norm(V,axis=1).max();s.N=np.array(s.N);s.T=np.array(s.T)
        # occlusion ambiante cuite par lancer de rayons
        import bpy; from mathutils.bvhtree import BVHTree;from mathutils import Vector
        B=BVHTree.FromPolygons([tuple(v) for v in s.V],s.F);rng=np.random.default_rng(1);D=rng.normal(size=(72,3));D/=np.linalg.norm(D,axis=1,keepdims=True)
        s.AO=np.ones(len(V))
        for i,(v,n) in enumerate(zip(s.V,s.N)):
            d=D*np.sign(D@n)[:,None];w=d@n;p=Vector(v+n*.006);hit=sum(k for q,k in zip(d,w) if B.ray_cast(p,Vector(q),.7)[0] is not None);s.AO[i]=1-hit/max(w.sum(),1e-9)
        return s
    def save(s,p):
        b=bytearray(b'MU3D'+struct.pack('<HHH',len(s.V),len(s.F),s.first[1]-s.first[0]))
        for v,n,a,t in zip(s.V,s.N,s.AO,s.T): b+=struct.pack('<hhhbbbBHH',*(int(round(x*32767)) for x in v),*(int(round(x*127)) for x in n),int(round(a*255)),*(int(round(min(1,max(0,x))*65535)) for x in t))
        a,z=s.first;b+=np.asarray(s.F[a:z]+s.F[:a]+s.F[z:],'<u2').tobytes();open(p,'wb').write(b);return len(s.V),len(s.F),len(b)

# ---------- Monogramme : le logo, en deux rubans ----------
W,H,LEG,DW,YC,TAIL=108,84,15,19,46,71   # mêmes cotes que docs/brand/gen.py
SL=(W/2-DW/2)/YC
def band(m,mirror,over):
    """Jambe derrière, pli arrondi en haut, diagonale devant ; à la croisée l'une passe sur l'autre."""
    R=3.6;pts=[]
    for y in np.linspace(H,R,14): pts.append((LEG/2,y,0,LEG))
    for a in np.linspace(0,np.pi,11)[1:-1]:
        k=(1-math.cos(a))/2;w=LEG+(DW-LEG)*k;y=R-R*math.sin(a);pts.append((w/2+k*SL*y,y,R-R*math.cos(a),w))
    z0=2*R
    for y in np.linspace(R,TAIL,34):
        g=math.exp(-((y-YC)/12)**2);pts.append((DW/2+y*SL,y,z0+(2.2*g if over else -4.6*g),DW))
    P=np.array(pts);C=P[:,:3];w=P[:,3];T=np.gradient(C,axis=0);T[:,0]=0;T/=np.linalg.norm(T,axis=1,keepdims=True)
    n=np.cross(T,[1,0,0]);n/=np.linalg.norm(n,axis=1,keepdims=True);s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(C,axis=0),axis=1))]
    th=1.5;prof=[(-.5,0),(-.488,.7),(-.45,.98),(-.4,.86),(-.36,.92),(-.18,1.02),(0,1.06),(.18,1.02),(.36,.92),(.4,.86),(.45,.98),(.488,.7),(.5,0),(.488,-.7),(.44,-.95),(0,-1),(-.44,-.95),(-.488,-.7),(-.5,0)]
    k=len(prof);V=[];U=[]
    for i in range(len(P)):
        for j,(a,b) in enumerate(prof):
            V.append(C[i]+np.array([1,0,0])*a*w[i]+n[i]*b*th);U.append(((.5 if mirror else 0)+(a+.5)*.48+.01,s[i]/s[-1]))
    V=np.array(V);N=None
    if mirror: V[:,0]=W-V[:,0]
    V[:,1]*=-1;F=grid_faces(len(P),k);A=V[np.array(F)];vol=np.einsum('ij,ij->i',A[:,0],np.cross(A[:,1],A[:,2])).sum()
    if vol<0: F=[(a,c,b) for a,b,c in F]
    N=normals(V,F);e=N[::k]+N[k-1::k];e/=np.linalg.norm(e,axis=1,keepdims=True);N[::k]=e;N[k-1::k]=e
    o=len(m.V);m.V+=list(V);m.N+=list(N);m.T+=U;m.F+=[tuple(o+i for i in f) for f in F]
    for r in (0,len(P)-1):
        ring=V[r*k:(r+1)*k-1];c=ring.mean(0);VV=np.vstack([ring,c]);q=len(ring);f=[(i,(i+1)%q,q) for i in range(q)]
        if normals(VV,f)[-1][1]>0: f=[(b,a,d) for a,b,d in f]
        o=len(m.V);m.V+=list(VV);m.N+=[np.array([0,-1.,0])]*(q+1);m.T+=[(.75 if mirror else .25,.5)]*(q+1);m.F+=[tuple(o+i for i in x) for x in f]
def monogram():
    m=Mesh();band(m,False,True);band(m,True,False);return m.finish()
def twill(size,rgb,step=6,amp=16,seed=0):
    """Armure sergée : diagonales fines, comme un ruban de coton."""
    w,h=size;y,x=np.mgrid[0:h,0:w];d=((x+y)%step)/step;t=np.sin(d*math.pi)*amp-amp/2+np.random.default_rng(seed).normal(0,2.2,(h,w))
    return Image.fromarray(np.clip(np.array(rgb)[None,None]+t[...,None],0,255).astype('uint8'))
def monogram_texture():
    im=Image.new('RGB',(512,1024));im.paste(twill((256,1024),(74,76,82),6,20),(0,0));im.paste(twill((256,1024),(216,209,196),6,20,1),(256,0));d=ImageDraw.Draw(im)
    for x0,c in ((0,(150,152,158)),(256,(150,142,128))):
        for u in (.075,.925):
            x=x0+int(256*u*.96)+3
            for y in range(4,1024,15): d.line((x,y,x,y+8),fill=c,width=2)
    return im

# ---------- Sneaker générique ----------
L=28.
half=Pc([0,.25,1,2.5,6,11,16,20,23,25.6,27.2,27.85,28],[.0,1.35,2.35,3.05,3.3,3.25,4.0,4.7,4.6,3.7,2.35,1.1,0])
mid=Pc([0,8,14,20,28],[0,.15,.1,-.35,-.9])
top=Pc([0,.5,1,2.5,5,7.5,9.4,11,13,16,19,22,25,27,28],[12.1,11.9,11.2,10.1,8.9,9.0,10.2,9.9,8.9,7.4,6.5,6.0,5.5,5.0,4.75])
spring=lambda x:1.5*max(0,(x-18.5)/9.5)**2+.45*max(0,(3.5-x)/3.5)**2
base=lambda x:spring(x)+Pc([0,6,14,22,28],[3.7,3.4,2.8,2.55,2.9])(x)
def spaced(n):
    s=np.linspace(0,1,n);return L*(.5-.5*np.cos(math.pi*(.06+.94*s if False else s)))
def section(x,q,open_):
    """Point de la tige à l'abscisse x ; q de 0 (semelle, extérieur) à 1 (semelle, intérieur)."""
    w=float(half(x))*.985;b=float(base(x))-.35;t=float(top(x));h=t-b;s=1 if q<.5 else -1;p=min(q,1-q)*2   # p : 0 semelle, 1 axe
    a=p*math.pi/2;ny=2.35+7*max(0,1-x/2.2);zc=w*abs(math.cos(a))**(2/2.5);yc=b+h*abs(math.sin(a))**(2/ny)
    # talon et cheville : la tige se resserre vers le haut
    zc*=1-.16*min(1,max(0,(12-x)/6))*((yc-b)/h)**1.5
    if open_<=0: return x,yc,s*zc
    r=.72
    if p<r:
        k=p/r;yo=b+h*k**.92;zo=w*(1+.05*math.sin(k*math.pi)-.30*k**2.2)
    elif p<.8:
        k=(p-r)/(.8-r);zr=w*.70;yo=t+.30*math.sin(k*math.pi);zo=zr-.62*k*min(1,zr/1.2)
    else:
        k=(p-.8)/.2;zr=max(0,w*.70-.62*min(1,w*.7/1.2));yo=t-min(5.2,h*.75)*min(1,k*2.2)**.8;zo=zr*(1-max(0,(k-.45)/.55))
    return x,yc+(yo-yc)*open_,s*(zc+(zo-zc)*open_)
def sneaker():
    m=Mesh();xs=np.unique(np.r_[spaced(62),np.linspace(9,11.4,7)]);qs=np.r_[np.linspace(0,.36,15),np.linspace(.36,.40,5)[1:],np.linspace(.4,.5,7)[1:]];qs=np.r_[qs,1-qs[-2::-1]]
    V=[];U=[]
    for x in xs:
        o=1 if 1.25<x<9.9 else 0 if x>11 or x<.45 else (11-x)/1.1 if x>9 else (x-.45)/.8
        o=o*o*(3-2*o)
        for q in qs:
            X,Y,Z=section(x,q,o);lean=.55*math.sin(min(1,max(0,(Y-3.5)/6.5))*math.pi)*max(0,1-x/3.5);V.append((X-lean+.25*max(0,1-x/3)*max(0,(Y-8)/2.6),Y,Z+float(mid(x))));V[-1]=(V[-1][0],max(V[-1][1],float(base(x))+.12),V[-1][2]);U.append((.002+.996*x/L,.002+.546*q))
    F=grid_faces(len(xs),len(qs));V=np.array(V);N=normals(V,F)
    if N[len(qs)*30+3][2]<0: F=[(a,c,b) for a,b,c in F];N=-N
    o=len(m.V);m.V+=list(V);m.N+=list(N);m.T+=U;m.F+=F;sole=len(m.F)
    # semelle : anneaux empilés autour du contour
    xo=spaced(46);ring=[(x,1) for x in xo]+[(x,-1) for x in xo[-2:0:-1]];n=len(ring)
    lay=[(-.75,0,.0),(-.1,0,.04),(.12,.25,.12),(.14,.95,.24),(.02,1.02,.27),(.2,1.12,.30),(.42,1.7,.45),(.40,2.6,.68),(.18,3.35,.86),(-.12,3.5,.93),(-.6,3.3,1)]
    V=[];U=[]
    P=np.array([(x,float(half(x))*s+float(mid(x))) for x,s in ring]);D=np.roll(P,-1,0)-np.roll(P,1,0);nn=np.c_[D[:,1],-D[:,0]];nn/=np.linalg.norm(nn,axis=1,keepdims=True)
    if nn[n//4][1]<0: nn=-nn
    for off,y,v in lay:
        for i in list(range(n))+[0]:
            x=P[i][0];hh=float(base(x))-spring(x);Y=spring(x)+(y if y<=1.12 else 1.12+(y-1.12)*(hh-1.12)/2.23);V.append((P[i][0]+nn[i][0]*off,Y,P[i][1]+nn[i][1]*off));U.append((i/n if len(V)%(n+1) else 1,.56+.13*v))
    k=n+1;F=grid_faces(len(lay),k);V=np.array(V);N=normals(V,F)
    if N[3*k+10][2]*(1 if P[10][1]>0 else -1)<0: F=[(a,c,b) for a,b,c in F];N=-N
    o=len(m.V);m.V+=list(V);m.N+=list(N);m.T+=U;m.F+=[tuple(o+i for i in f) for f in F]
    # dessous
    V=[(P[i][0]+nn[i][0]*-.75,spring(P[i][0]),P[i][1]+nn[i][1]*-.75) for i in range(n)];c=[(x,spring(x),float(mid(x))) for x in xo]
    idx=lambda i:i;VV=V+c;F=[]
    for i in range(len(xo)-1): F+=[(i,i+1,n+i),(i+1,n+i+1,n+i)];a=(n-i)%n;b=n-i-1;F+=[(a,n+i,b),(b,n+i,n+i+1)]
    m.add(VV,F,[(.02+.96*v[0]/L*.3,.72+.1*(v[2]+5)/10) for v in VV],np.tile([0,-1.,0],(len(VV),1)),out=(14,5,0));m.first=(sole,len(m.F))
    # languette
    V=[];U=[];a,b=13,9
    for i in range(a):
        t=i/(a-1);x=13.2-5.9*t;y=float(top(13.2))-.1+(12.6-float(top(13.2)))*t**1.15+.0;w=1.75+.55*t
        for j in range(b):
            s=j/(b-1)*2-1;V.append((x+.55*s*s*(.4+t),y-.75*s*s,w*s+float(mid(x))));U.append((.40+.2*(j/(b-1)),.98-.26*t))
    front=np.array(V);N=normals(front,grid_faces(a,b));N=N if N[len(N)//2][1]>0 else -N;back=front-N*.55
    m.add(np.vstack([front]),grid_faces(a,b),U,out=(9,4,0));m.add(back,grid_faces(a,b),[(.33,.9)]*len(U),out=(14,14,0))
    # tranche de la languette
    e=[i*b for i in range(a)]+[(a-1)*b+j for j in range(1,b)]+[i*b+b-1 for i in range(a-2,-1,-1)];E=np.vstack([np.stack([front[i],back[i]]) for i in e]);m.add(E,grid_faces(len(e),2),[(.33,.9)]*len(E),out=(10.5,10,0))
    def tube(C,r,k=7,flat=.6):
        C=np.array(C);T=np.gradient(C,axis=0);T/=np.linalg.norm(T,axis=1,keepdims=True);up=np.array([.25,1,0]);S=np.cross(T,up);S/=np.linalg.norm(S,axis=1,keepdims=True);Q=np.cross(S,T);V=[];U=[]
        for i,(c,s,q) in enumerate(zip(C,S,Q)):
            for j in range(k+1): a=2*math.pi*j/k;V.append(c+s*r*math.cos(a)+q*r*flat*math.sin(a));U.append((.64+.1*j/k,.74+.2*(i%2)))
        F=grid_faces(len(C),k+1);V=np.array(V);N=normals(V,F);cen=np.repeat(C,k+1,0)
        if np.einsum('ij,ij->i',N,V-cen).sum()<0: F=[(a,c,b) for a,b,c in F];N=-N
        o=len(m.V);m.V+=list(V);m.N+=list(N);m.T+=U;m.F+=[tuple(o+i for i in f) for f in F]
    def surf(x,z):   # hauteur de la tige fermée
        qs=np.linspace(.2,.5,60);P=np.array([section(x,q,0) for q in qs]);return np.interp(abs(z),P[::-1,2],P[::-1,1])
    rows=np.linspace(17.1,11.2,6);zz=1.75
    for i,x in enumerate(rows):
        nx=rows[min(i+1,5)]
        for s in (1,-1):
            if i==5: break
            C=[(x+(nx-x)*t,surf(max(11.05,x+(nx-x)*t),s*zz*(1-2*t))+.16+(.26 if s>0 else .08)*math.sin(t*math.pi),s*zz*(1-2*t)+float(mid(x))) for t in np.linspace(0,1,11)];tube(C,.34)
    tube([(17.1,surf(17.1,z)+.14,z+float(mid(17.1))) for z in np.linspace(-zz,zz,9)],.34)
    k0=(10.9,surf(11.1,0)+.75,float(mid(11)))
    for s in (1,-1):   # nœud : deux boucles et deux brins
        tube([(k0[0]+1.5*math.sin(a)*.9+.25*math.sin(a/2),k0[1]+.55*math.sin(a/2)-1.15*math.sin(a/2)**4,k0[2]+s*3.0*math.sin(a/2)**1.3) for a in np.linspace(0,2*math.pi,19)],.3)
        tube([(k0[0]+1.9*t,k0[1]+.35*math.sin(t*math.pi)-2.3*t*t,k0[2]+s*(.5+2.1*t)) for t in np.linspace(0,1,9)],.3)
    tube([(k0[0]+.35*math.cos(a),k0[1]+.1,k0[2]+.75*math.sin(a)) for a in np.linspace(-1.5,1.5,5)],.52,8,.8)
    return m.finish()
ECRU,SUEDE,DARK,MID,GUM,LINING=(236,229,214),(92,108,94),(58,60,62),(244,240,230),(196,152,104),(176,166,150)
def sneaker_texture():
    n=1536;R=np.random.default_rng(3);im=Image.new('RGB',(n,n),ECRU);H=int(n*.55);d=ImageDraw.Draw(im)
    # toile
    y,x=np.mgrid[0:H,0:n];w=(np.sin(x*math.pi/3)*np.sin(y*math.pi/3))*7+R.normal(0,2,(H,n));im.paste(Image.fromarray(np.clip(np.array(ECRU)[None,None]+w[...,None],0,255).astype('uint8')),(0,0))
    suede=lambda c,s:Image.fromarray(np.clip(np.array(c)[None,None]+np.asarray(Image.fromarray((R.normal(128,60,(H,n))).clip(0,255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.6)),float)[...,None]*s-128*s,0,255).astype('uint8'))
    def curve(pts,k=60):
        p=np.array(pts);t=np.linspace(0,1,len(p));f=Pc(t,p);return [tuple(v) for v in f(np.linspace(0,1,k))]
    X=lambda v:v/L*n;Y=lambda q:q*H
    def panel(poly,col,s=.35,stitch=True,edge=True):
        for flip in (0,1):
            q=[(X(a),Y(b if not flip else 1-b)) for a,b in poly];M=Image.new('L',(n,H));ImageDraw.Draw(M).polygon(q,fill=255)
            sh=M.filter(ImageFilter.GaussianBlur(5));dk=Image.new('RGB',(n,H),(70,62,50));cur=im.crop((0,0,n,H));cur=Image.composite(dk,cur,sh.point(lambda v:int(v*.30))) if edge else cur
            cur.paste(suede(col,s),(0,0),M);im.paste(cur,(0,0))
            if stitch:
                inner=np.asarray(M.filter(ImageFilter.GaussianBlur(9)),float);ln=((inner>176)&(inner<196)&(np.asarray(M)>0));yy,xx=np.mgrid[0:H,0:n];ln&=((xx+yy)%13<8);c=tuple(min(255,v+66) for v in col);im.paste(c,(0,0),Image.fromarray((ln*200).astype('uint8')))
    # garde-boue et bout, contrefort, passants de lacets : des formes simples, aucun signe distinctif de marque
    panel([(28,0),(28,.5)]+curve([(24.7,.5),(24.2,.36),(22.4,.22),(19.5,.135),(16,.09),(13.5,.05),(12.5,0)]),SUEDE)
    panel([(0,0),(0,.36)]+curve([(1.2,.37),(3.2,.30),(4.6,.20),(6.6,.10),(8.4,0)]),SUEDE)
    panel(curve([(9.0,.365),(9.6,.30),(12.4,.29),(16,.31),(18.6,.36),(19.4,.43)])+curve([(18.2,.445),(17.2,.43),(13,.425),(10.4,.42),(9.4,.40)]),SUEDE)
    panel([(0,.17),(0,.5),(.75,.5),(.75,.375),(1.6,.375),(2.1,.31),(1.5,.25),(.8,.17)],DARK)
    d=ImageDraw.Draw(im)
    # couture de quartier
    for f in (0,1):
        c=curve([(9.6,.29),(10.6,.17),(12.8,.06)],80)
        for i in range(0,78,3): d.line([(X(a),Y(b if not f else 1-b)) for a,b in c[i:i+2]],fill=(170,160,140),width=3)
        for x in np.linspace(17.1,11.2,6):
            b=.392 if not f else 1-.392;d.ellipse((X(x)-9,Y(b)-9,X(x)+9,Y(b)+9),fill=(66,62,56),outline=(190,182,166),width=3)
        for a in np.linspace(20.6,23,5):   # perforations du bout
            for b in (.42,.46): bb=b if not f else 1-b;d.ellipse((X(a)-4,Y(bb)-4,X(a)+4,Y(bb)+4),fill=(150,140,122))
    # doublure et bord d'ouverture
    d.rectangle((X(.5),Y(.372),X(9.7),Y(.628)),fill=LINING);d.rectangle((X(.5),Y(.41),X(9.7),Y(.59)),fill=(150,140,124))
    # semelle
    T=lambda v:int(n*(.56+.13*v));d.rectangle((0,T(0),n,T(.27)),fill=GUM);d.rectangle((0,T(.27),n,T(1)+8),fill=MID);d.rectangle((0,T(.255),n,T(.29)),fill=(150,118,84))
    for x in range(0,n,14): d.line((x,T(.10),x,T(.24)),fill=(172,130,86),width=4)
    for i in range(0,n,16): d.line((i,T(.80),i+8,T(.80)),fill=(196,188,172),width=3)
    # dessous, languette, lacets
    d.rectangle((0,int(n*.71),int(n*.31),int(n*.83)),fill=GUM)
    for a in range(0,int(n*.31),16):
        d.line([(a,int(n*.71)),(a+20,int(n*.77)),(a,int(n*.83))],fill=(168,128,84),width=5)
    d.rectangle((int(n*.31),int(n*.85),int(n*.38),int(n*.99)),fill=LINING);t=np.asarray(im.crop((0,40,int(n*.24),40+int(n*.29))));im.paste(ECRU,(int(n*.385),int(n*.705),int(n*.62),n))
    d.rectangle((int(n*.40),int(n*.71),int(n*.60),int(n*.755)),fill=SUEDE)
    d.rectangle((int(n*.62),int(n*.71),int(n*.76),int(n*.97)),fill=(247,243,234))
    for a in range(int(n*.62),int(n*.76),9): d.line((a,int(n*.71),a+60,int(n*.97)),fill=(226,219,204),width=2)
    return im.resize((1024,1024),Image.LANCZOS)
MODELS={'monogramme':(monogram,monogram_texture),'sneaker':(sneaker,sneaker_texture)}
if __name__=='__main__':
    for k,(g,t) in MODELS.items():
        if len(sys.argv)>2 and k not in sys.argv[2:]: continue
        t().save(f'{sys.argv[1]}/{k}.webp',quality=86,method=6);print(k,*g().save(f'{sys.argv[1]}/{k}.mu3d'))
