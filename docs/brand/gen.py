"""Symbole, mot-symbole et icône Android. Usage : python gen.py InterDisplay-SemiBold.woff2 (fonttools, brotli)."""
import os,sys
R0=os.path.abspath(os.path.join(os.path.dirname(__file__),'../..'))
from logo import mark,P
from fontTools.ttLib import TTFont
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.recordingPen import DecomposingRecordingPen
K=dict(w=108,h=84,leg=15,dw=19,gap=5,yc=46,tail=71)
A,T,B,s=mark(**K)
polys=[A,T,B]
M=''.join(P(q) for q in polys)
f=TTFont(sys.argv[1]);gs=f.getGlyphSet();cm=f.getBestCmap();U=f['head'].unitsPerEm;cap=f['OS/2'].sCapHeight
k=84/cap; x=108+.028*U*k; ops=[]
for ch in 'utation':
    g=cm[ord(ch)];p=DecomposingRecordingPen(gs);gs[g].draw(TransformPen(p,(k,0,0,-k,x,84)))
    ops+=p.value; x+=(gs[g].width-.022*U)*k
W=x-.02*U*k
def expand(ops):
    out=[]
    for op,a in ops:
        if op=='qCurveTo':
            a=list(a)
            if a[-1] is None: raise SystemExit('closed q')
            for i in range(len(a)-2):
                m=((a[i][0]+a[i+1][0])/2,(a[i][1]+a[i+1][1])/2); out.append(('Q',[a[i],m]))
            out.append(('Q',a[-2:]))
        elif op=='curveTo': out.append(('C',list(a)))
        elif op=='moveTo': out.append(('M',list(a)))
        elif op=='lineTo': out.append(('L',list(a)))
        else: out.append(('Z',[]))
    return out
E=expand(ops)
word=''.join(c+' '.join(f'{x:.2f} {y:.2f}' for x,y in a) for c,a in E)
O=R0+'/docs/brand';os.makedirs(O,exist_ok=True)
def svg(n,vb,body,bg=None): 
    x,y,w,h=vb;open(f'{O}/{n}.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x} {y} {w:.2f} {h}" role="img" aria-label="Mutation">'+(f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{bg}"/>' if bg else '')+body+'</svg>\n')
for n,c in(('noir','#181818'),('blanc','#F5F5F3')):
    svg(f'symbole-{n}',(0,0,108,84),f'<path fill="{c}" d="{M}"/>')
    svg(f'mot-symbole-{n}',(0,-3,W,89),f'<path fill="{c}" d="{M}{word}"/>')
svg('icone-24',(0,0,24,24),f'<path fill="currentColor" transform="translate(1.500 3.832) scale({21/108:.5f})" d="{M}"/>')
# Dart
d="// Généré par docs/brand/gen.py : ne pas modifier à la main.\nimport 'dart:ui';\n\nconst markSize = Size(108, 84);\nconst wordSize = Size(%.2f, 86);\n\nPath markPath() => Path()\n"%W
for q in polys: d+="  ..addPolygon(const ["+', '.join(f'Offset({a:.2f}, {b:.2f})' for a,b in q)+"], true)\n"
d=d.rstrip()+";\n\n/// « utation », à la suite du symbole.\nPath wordPath() => Path()\n"
names={'M':'moveTo','L':'lineTo','Q':'quadraticBezierTo','C':'cubicTo'}
for c,a in E: d+='  ..close()\n' if c=='Z' else f"  ..{names[c]}({', '.join(f'{v:.2f}' for p in a for v in p)})\n"
open(R0+'/apps/mobile/lib/widgets/brand_paths.g.dart','w').write(d.rstrip()+';\n')
# Android
R=R0+'/apps/mobile/android/app/src/main/res'
for x in('mipmap-anydpi-v26','drawable','drawable-night','values','values-night'): os.makedirs(f'{R}/{x}',exist_ok=True)
sc=50/108
def vec(col,size,s,name,folder='drawable'):
    tx=(size-108*s)/2;ty=(size-84*s)/2
    open(f'{R}/{folder}/{name}.xml','w').write(f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android" android:width="{size}dp" android:height="{size}dp" android:viewportWidth="{size}" android:viewportHeight="{size}">
    <group android:translateX="{tx:.3f}" android:translateY="{ty:.3f}" android:scaleX="{s:.5f}" android:scaleY="{s:.5f}">
        <path android:fillColor="{col}" android:pathData="{M}"/>
    </group>
</vector>
''')
vec('#FF181818',108,sc,'ic_mark_foreground'); vec('#FF181818',96,.78,'ic_launch_mark'); vec('#FFF5F5F3',96,.78,'ic_launch_mark','drawable-night')
open(f'{R}/mipmap-anydpi-v26/ic_launcher.xml','w').write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/launch_background"/>
    <foreground android:drawable="@drawable/ic_mark_foreground"/>
    <monochrome android:drawable="@drawable/ic_mark_foreground"/>
</adaptive-icon>
''')
svg('icone-application',(0,0,108,108),f'<path fill="#181818" transform="translate({(108-50)/2} {(108-84*sc)/2}) scale({sc})" d="{M}"/>','#F7F7F5')
