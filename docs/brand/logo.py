import sys
def P(pts): return 'M'+' L'.join(f'{round(x,2)} {round(y,2)}' for x,y in pts)+' Z'
def mark(w=100,h=84,leg=16,dw=18.5,gap=4.2,tail=70,yc=46):
    # bande A : jambe gauche, pli en haut, diagonale vers la droite, passe DESSUS. Bande B : miroir, passe dessous.
    cx=w/2; ytop=0; c0=dw/2; ycross=yc
    s=(cx-c0)/(ycross-ytop)     # pente horizontale par unité de hauteur
    A=[(0,0),(dw,0),(dw+tail*s,tail),(tail*s,tail)]
    y1=leg/s
    legA=[(0,0),(leg,leg/s),(leg,h),(0,h)]
    mir=lambda q:[(w-x,y) for x,y in q]
    # ruban A complet
    ribA=[(0,0),(dw,0),(dw+tail*s,tail),(tail*s,tail),(leg,leg/s),(leg,h),(0,h)]
    # B coupé par A élargi du jeu : deux morceaux
    B=mir(A); g=gap
    # bords gauche / droit de A élargis
    n=(1+s*s)**.5; gx=g*n
    # B haut : partie de B à droite de la ligne droite de A : x = dw+gx + y*s
    # B : bord gauche x = w-dw - y*s ; bord droit x = w - y*s
    yl=lambda off,bx:(bx-off)/(2*s)
    r=dw+gx; l=-gx
    y_l=yl(r,w-dw); y_r=yl(r,w)
    top=[(w-dw,0),(w,0),(w,h),(w-leg,h),(w-leg,leg/s),(w-y_r*s,y_r),(w-dw-y_l*s,y_l)] if y_r>leg/s else None
    y2l=yl(l,w-dw); y2r=yl(l,w)
    bot=[(w-dw-y2l*s,y2l),(w-y2r*s,y2r),(w-tail*s,tail),(w-dw-tail*s,tail)]
    return ribA,top,bot,s
