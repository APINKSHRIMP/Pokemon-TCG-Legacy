"""Assemble battle sprites from the original front-view kit and hand-pixelled work props.

Run with a destination directory. Kit parts are drawn on their native 80-square grid
and doubled with nearest-neighbour for battle. Nothing reads from the live game.
"""
from pathlib import Path
import json
import sys
from PIL import Image, ImageDraw

KIT = Path(r'D:\PKM TCG LEGACY\Unused Assets\Images\Custom Sprite Maker')
PARTS = json.loads(Path(__file__).with_name('guest_parts.json').read_text())
# Left elbow and grip. Keep the prop silhouette clear of the face and hair.
POSES = [
 (31,36,23,34),(33,34,23,31),(30,35,24,26),(33,33,24,39),(30,34,24,28),
 (35,35,28,41),(31,36,26,31),(34,34,23,34),(31,35,26,42),(32,32,24,27),
 (30,36,25,32),(34,33,26,29),(31,34,24,25),(34,33,34,23),(30,34,22,32),
 (34,34,25,38),(29,35,23,30),(34,34,27,40),(32,35,25,37),(33,32,24,28),
 (31,35,25,39),(35,35,34,45),(30,35,23,31),(35,34,26,39),(31,31,32,21),
 (34,34,29,39),(31,35,25,30),(33,33,24,33),(29,33,24,24),(35,33,25,30),
 (30,35,22,36),(33,34,25,26),(31,35,27,38),(33,32,26,27),(30,34,23,28),
 (33,35,28,29),(30,34,25,40),(34,34,27,37),(30,34,30,25),(34,34,26,41),
 (31,35,26,38),(34,32,24,35),(30,34,23,29),(35,34,25,37),(31,34,26,30),
 (33,29,23,24),(31,36,26,40),(34,31,25,23),(29,33,22,29),(35,35,27,39),
 (31,34,23,31),(32,32,23,29),(29,32,25,23),(34,32,26,31),(30,35,24,36),
 (34,33,24,27),(31,34,24,38),(33,33,23,36),(29,34,23,27),(33,25,27,16),
 (31,35,26,36),(35,34,26,37),(31,34,24,40),(33,32,24,30),(30,34,23,33),
 (34,34,26,38),(30,35,23,35),(33,32,23,28),(31,36,26,43),(34,33,25,33),
 (31,35,25,41),(34,34,29,37),(31,30,32,24),(33,32,24,31),(30,34,24,32),
 (34,33,24,37),(29,34,22,34),(33,31,25,22),(31,35,24,30),(34,34,25,36),
 (30,35,24,31),(34,35,27,38),(31,35,24,39),(34,33,25,31),(30,35,24,39),
 (34,33,30,25),(30,32,30,26),(34,34,27,36),(30,36,28,39),(33,34,26,34)
]

INK='#211d2d'
W='#fff3cd'
S='#b3c7d3'
D='#526078'
R='#db4b45'
O='#ed8841'
G='#579455'
Y='#ffc95b'
B='#367bbb'
ICE='#50bbba'
M='#794b3c'
K=INK
T=ICE


def equipment(canvas, i, x, y):
    """All coordinates are relative to the hand. Handles pass behind the fingers."""
    d=ImageDraw.Draw(canvas)
    def rect(a,b,c,e,col,edge=K):
        d.rectangle((x+a,y+b,x+c,y+e),col,edge)
    def oval(a,b,c,e,col,edge=K):
        d.ellipse((x+a,y+b,x+c,y+e),col,edge)
    def line(a,b,c,e,col,width=1):
        d.line((x+a,y+b,x+c,y+e),col,width)
    def poly(points,col,edge=K):
        d.polygon([(x+u,y+v) for u,v in points],col,edge)
    def shaft(a,b,c,e,col=M):
        line(a,b,c,e,K,4)
        line(a,b,c,e,col,2)
        line(a-1,b,c-1,e,W)
    def handle(a,b,c,e):
        rect(a,b,c,e,D)
        rect(a+2,b+2,c-2,e-1,(0,0,0,0))
    def cross(a,b,col):
        line(a-2,b,a+2,b,col,2)
        line(a,b-2,a,b+2,col,2)
    def glint(a,b):
        line(a-2,b,a+2,b,W)
        line(a,b-2,a,b+2,W)
    def leaf(a,b):
        poly([(a,b),(a-5,b-2),(a-7,b-6),(a-2,b-5)],G)
        line(a-5,b-4,a,b,'#a5dc68')
    def star(a,b,c):
        poly([(a,b-5),(a+2,b-2),(a+5,b-1),(a+3,b+1),(a+3,b+5),(a,b+3),
              (a-4,b+5),(a-3,b+1),(a-5,b-1),(a-2,b-2)],c)
    if i==1:  # watering can
        oval(-2,-9,8,1,None,K)
        oval(0,-7,6,0,None,G)
        poly([(-8,1),(-17,-8),(-16,-4),(-9,7)],T)
        rect(-19,-9,-15,-6,Y)
        rect(-11,-4,1,8,G)
        oval(-11,-6,1,-2,T)
        line(-9,0,-9,6,'#b2db67',2)
        for j in (0,3,6):line(-19+j,-4+j,-20+j,-2+j,'#56aff7')
    elif i==2:
        oval(-9,-14,7,2,'#fff9ed')
        for u,v in [(-1,-6),(-7,-9),(4,-11),(-6,-2),(4,-2)]:
            oval(u-2,v-2,u+2,v+2,K)
            line(-1,-6,u,v,K)
    elif i in (3,74):
        shaft(2,5,-7,-10,S if i==3 else R)
        if i==3:
            poly([(-9,-8),(-13,-12),(-13,-16),(-9,-13),(-6,-15),(-7,-19),(-3,-16),(-3,-11)],S)
            oval(0,3,5,8,D)
            oval(2,5,3,6,W,W)
        else:
            rect(-10,-16,-4,-7,R)
            rect(-15,-17,-4,-14,S)
            rect(-14,-11,-7,-8,S)
            line(-7,-13,-7,-11,Y)
    elif i in (4,8,65,83):
        shaft(-7,24,4,-14,'#b97742')
        if i==4:
            poly([(-8,12),(-4,14),(-5,26),(-11,24)],O)
            line(-10,21,-6,22,W,2)
        elif i==8:
            for k in range(3):oval(-10+k,-6+k,4-k,8-k,None,Y if k%2 else M)
            line(-10,1,-12,14,M,2)
        elif i==65:
            rect(0,-18,8,-14,S)
            rect(5,-21,9,-16,D)
            rect(-10,19,-5,24,D)
        else:
            poly([(-6,-14),(8,-14),(12,-11),(8,-8),(-6,-8)],G)
            line(-3,-11,7,-11,W)
            line(6,-13,8,-11,W)
    elif i in (5,39,86):
        for a in (-12,-3):
            oval(a,-10,a+8,-2,'#72cdda' if i!=86 else D)
            line(a+2,-5,a+5,-8,W)
            if i==86:
                rect(a,-5,a+7,5,D)
                oval(a,1,a+7,8,B)
                line(a+2,3,a+4,3,W)
        line(-5,-7,-2,-7,K,2)
        if i==5:
            shaft(-12,-6,-15,-19,T)
            rect(-17,-21,-14,-17,O)
        if i==39:line(-11,-9,-15,-12,K,2)
    elif i in (6,33,51,61,64,72,89):
        col={6:G,33:B,51:Y,61:W,64:O,72:K,89:T}[i]
        rect(-11,-14,2,3,col)
        rect(-10,-12,0,0,B if i==33 else W,D)
        rect(-7,-15,-3,-12,S)
        if i==33:
            rect(-9,-11,-4,-6,None,W)
            line(-7,-4,-2,-4,W)
        elif i==72:
            rect(-12,-15,3,-11,K)
            for a in (-11,-6,-1):line(a,-12,a+2,-14,W,2)
            line(-9,-6,-2,-6,K,2)
        elif i==89:
            cross(-5,-8,R)
            line(-9,-3,-3,-3,D)
        elif i in (51,64):
            for j in range(3):
                rect(-13+j*2,-12+j*4,-4+j*2,-9+j*4,col)
                line(-11+j*2,-10+j*4,-8+j*2,-10+j*4,K)
        else:
            for b in (-10,-8,-5,-3):line(-9,b,-4,b,D)
            line(-1,-11,-6,-2,R,2)
            if i==61:rect(-9,-11,-2,-8,K)
    elif i in (7,20,82):
        x+=3
        c={7:'#bb6343',20:'#73cbd7',82:'#ecb774'}[i]
        oval(-12,-12,1,1,c)
        rect(-9,-16,-3,-10,c)
        oval(-10,-17,-2,-14,D)
        line(-10,-8,-10,-5,W,2)
        line(-9,-2,-4,-2,M,2)
        if i==20:
            glint(-13,-13)
            glint(2,-9)
        if i==82:line(-10,-7,-2,-7,B,2)
    elif i in (9,32,79,90):
        oval(-6,-8,3,1,None,K)
        oval(-5,-7,2,0,None,Y)
        for j in range(3 if i==9 else 1):
            u=-5+j*4
            shaft(u,0,u-3,10,Y if i!=32 else S)
            rect(u-4,7,u+1,10,Y if i!=32 else S)
        if i in (79,90):
            rect(-13,-4,-6,6,R if i==79 else B)
            line(-10,-1,-10,3,W)
            line(-8,-1,-8,3,W)
    elif i in (10,59):
        for j in (-5,1):oval(j,-1,j+4,4,None,R if i==59 else Y)
        poly([(-3,0),(-10,-15),(2,-2),(5,-14),(4,-1)],S)
        oval(-2,-4,1,-1,Y)
        if i==59:leaf(-9,-12)
    elif i in (11,47,70):
        for u in (-7,-2,4):
            line(0,1,u,-11,G,2)
            leaf(u,-8)
            if i==11:
                oval(u-3,-16,u+3,-10,('#ff8cb6',Y,'#e05459')[(u+7)%3])
                oval(u-1,-14,u+1,-12,W,O)
        if i==70:
            poly([(-8,-6),(5,-6),(3,1),(-6,1)],O)
            rect(-9,-8,6,-5,'#db684b')
        if i==47:
            for a in (-7,-3,1):poly([(a,-8),(a+4,-8),(a+2,6)],O)
    elif i in (12,17,37,84):
        rect(-8,-12,1,2,{12:R,17:Y,37:D,84:G}[i])
        rect(-7,-11,0,-6,T)
        if i==12:
            rect(-10,-14,3,-10,S)
            rect(-9,-16,2,-14,Y)
            glint(-4,-17)
        else:
            line(-6,-8,-2,-9,W)
            for u in (-6,-4,-2):line(u,-4,u,-2,K)
            if i==17:
                line(-6,2,-10,9,R,2)
                line(-10,9,-13,-3,R,2)
                line(-13,-3,-13,-7,S)
                line(-14,-7,-12,-7,R)
            if i==37:shaft(-4,-11,-8,-20,S)
    elif i in (13,29,30,35,49,68,75):
        shaft(-6,-12,4,9,'#a36548')
        if i==13:
            oval(-12,-18,0,-7,D)
            for j in range(0,12,2):line(-11+j,-17,-14+j,-21,K)
        elif i in (29,30):
            rect(-12,-17,0,-10,W if i==29 else S)
            if i==29:
                rect(-12,-18,0,-15,T)
                line(-11,-12,-1,-12,M,2)
            else:
                for j in (-15,-13,-11):line(-11,j,-1,j,D)
        elif i in (35,49):
            poly([(-7,-13),(-20,-9),(-16,0),(-4,-4)],O if i==49 else G)
            if i==49:line(-15,-10,-12,-2,Y,3)
            else:cross(-12,-7,W)
        elif i==68:
            for a,b in ((-14,-15),(0,-16),(-7,-5)):
                line(-6,-12,a,b,S,2)
                oval(a-2,b-2,a+2,b+2,O)
        else:
            d.pieslice((x-18,y-19,x+7,y+3),180,360,B,K)
            line(-6,-19,-6,-8,W)
    elif i in (14,87):
        shaft(1,5,-3,-5,D)
        if i==14:
            oval(-6,-10,0,-4,S)
            line(-5,-6,-2,-8,W)
            line(1,6,4,12,K)
        else:
            poly([(-3,-6),(-16,-12),(-14,0),(-2,-3)],W)
            rect(-17,-12,-14,1,R)
    elif i in (15,18,22,26,38,41,50,62,63,66,67,69,80,88):
        if i in (22,67,69,88):
            handle(-7,0,0,6)
            col={22:M,67:R,69:W,88:Y}[i]
            if i in (69,88):
                oval(-12,3,2,17,col)
                rect(-13,9,-4,13,D)
                line(-11,10,-7,10,ICE)
                if i==88:rect(-15,12,3,14,R)
            else:
                rect(-14,3,5,16,col)
                rect(-14,4,5,10,None,K)
                for u in (-11,1):line(u,4,u,15,Y,2)
                if i==67:
                    rect(-9,6,-1,11,W)
                    line(-8,7,-5,9,M)
        elif i in (26,38,63):
            for j,c in enumerate((R,B,G) if i==26 else (M,O) if i==38 else (B,)):
                b=1-j*5
                rect(-13,b-5,2,b,c)
                rect(-10,b-4,1,b-2,W,M)
                line(-11,b-3,-11,b-2,Y)
        elif i in (50,66,80):
            poly([(-10,-6),(0,-6),(3,1),(-13,1)],D)
            for u in (-10,-5,-1):
                oval(u-3,-10,u+2,-4,K if i==66 else S if i==50 else O)
                line(u-2,-9,u,-9,Y if i==80 else D)
        elif i==15:
            rect(-14,-3,5,0,S)
            d.pieslice((x-12,y-12,x+3,y+4),180,360,S,K)
            oval(-6,-14,-3,-11,Y)
            line(-10,-6,-8,-9,W)
        else:
            c={18:'#bd8152',41:'#b96075',62:G}[i]
            rect(-13,-12,2,1,c)
            line(-6,-11,-6,0,Y,2)
            rect(-4,-8,0,-5,W,M)
            if i==62:leaf(-4,-2)
            if i==41:
                for u in (-10,-6,-2):line(u,-11,u,0,'#f9b6a7')

    elif i==16:
        poly([(-12,-13),(1,-16),(3,-3),(-10,0)],'#87c9df')
        line(-10,-7,-5,-13,W,2)
        line(-7,-5,-1,-12,W)
        oval(-7,-8,-2,-3,D)
    elif i in (19,28,45,58):
        col={19:R,28:D,45:M,58:K}[i]
        oval(-14,-12,2,4,col)
        oval(-10,-8,-2,0,(0,0,0,0),INK)
        if i==19:
            for u,v in [(-12,-10),(-3,-10),(-12,-1),(-3,-1)]:
                line(u,v,u+2,v+1,W,3)
        else:
            oval(-10,-8,-2,0,S)
            if i==28:
                for a in range(-12,-2,3):line(a,-11,a-2,-9,S)
            elif i==45:
                for a,b in [(-6,-15),(-6,7),(-17,-4),(5,-4)]:line(-6,-4,a,b,M,2)
            else:
                line(-12,-5,0,-5,K,2)
                line(-6,-4,-6,2,K,2)
            oval(-8,-6,-4,-2,Y)
    elif i==21:
        rect(-15,-11,3,1,INK)
        for a in range(-13,3,2):
            rect(a,-8,a+1,-1,W,None)
            line(a,-8,a,-1,D)
            if a not in (-9,-3):line(a,-8,a,-5,K)
        line(-13,-10,0,-10,R)
    elif i in (23,31,55,57,81):
        if i==81:
            for k in range(6):
                u=k*2-13
                oval(u,-11-abs(3-abs(3-k)),u+4,-5,'#fcbea7')
                line(u+1,-8,-5,0,'#d37854',2)
            poly([(-11,-6),(0,-6),(-3,1),(-7,1)],'#f4b6a4')
            for u in range(-10,0,3):line(u,-7,-5,0,W)
        elif i==55:
            for j in range(4):
                oval(-11+j,-5-3*j,1-j,0-3*j,Y)
            oval(-7,-5,-4,-2,M)
            for u in (-12,3):
                line(u,-15,u+2,-15,K,2)
                line(u+1,-16,u+1,-18,T)
        elif i==57:
            poly([(-14,-2),(-3,-15),(1,-15),(3,-12),(2,-9),(-6,1),(-11,2)],O)
            rect(-7,-4,0,0,'#ae6a38')
            for u in (-10,-7,-4):line(u,-u-15,u+2,-u-13,W,2)
        else:
            for a,b in ((-11,-7),(-6,-10),(-1,-7)):
                oval(a-3,b-3,a+3,b+3,R if i==23 else G)
                line(a,b-4,a+2,b-5,G)
                line(a-1,b-2,a-2,b-1,W)
            poly([(-15,-6),(3,-6),(0,1),(-12,1)],'#ba8148')
            for u in (-11,-7,-3):line(u,-5,u,-1,Y)
    elif i in (24,76):
        oval(-8,-3,0,6,None,INK)
        rect(-10,2,1,16,D)
        rect(-8,5,-1,13,'#ffcb56',M)
        line(-6,6,-6,11,W,2)
        rect(-11,3,2,5,G if i==24 else R)
        if i==76:
            for u in (-14,3):line(u,5,u-1,2,O)
    elif i==25:
        rect(-10,-6,4,4,D)
        rect(-9,-9,-4,-6,K)
        rect(-8,-8,-5,-7,W,None)
        oval(-7,-5,2,3,K,S)
        oval(-5,-3,0,1,B)
        line(-4,-3,-3,-3,W)
    elif i in (27,60):
        if i==27:
            shaft(0,2,-6,-10,W)
            oval(-12,-18,-1,-7,'#ec658b')
            d.arc((x-10,y-16,x-3,y-9),0,310,W,2)
            line(-8,-12,-5,-12,W)
        else:
            shaft(-3,-5,2,4,W)
            for u,v,j,k in [(-3,-5,-16,1),(-16,1,-13,10),(-13,10,-5,15),(-5,15,-12,22)]:
                line(u,v,j,k,'#dd5a9e',3)
                line(u,v,j,k,'#ffc899')
    elif i==34:
        poly([(-12,-6),(-11,-13),(-8,-8),(-5,-18),(-2,-13),(-1,-7),(4,-11),(2,-2),(-5,1)],'#9560ba')
        line(-5,-15,-5,-6,'#e7b8ff',2)
        glint(-12,-15)
    elif i in (36,52):
        x+=3
        y+=1
        oval(-12,-13,0,-1,Y if i==36 else D)
        oval(-10,-11,-2,-3,W)
        line(-6,-10,-6,-7,K)
        line(-6,-7,-3,-6,R)
        if i==36:
            oval(-8,-16,-4,-12,None,M)
            line(-4,-4,0,0,Y,2)
        else:shaft(-5,-2,-3,10,D)
    elif i==40:
        oval(-6,0,0,7,M)
        poly([(-6,4),(0,4),(2,12),(5,15),(-11,15),(-8,12)],Y)
        line(-8,13,2,13,O,2)
        oval(-5,15,-2,18,M)
    elif i in (42,71):
        shaft(-3,11,3,-11,M if i==42 else Y)
        if i==42:
            poly([(-8,9),(0,10),(-1,19),(-7,21),(-10,16)],D)
            line(-8,11,-8,16,S)
        else:
            oval(-9,9,1,19,None,INK)
            line(-4,10,-4,18,R)
            line(-8,14,0,14,R)
            line(2,-10,6,-10,K,3)
    elif i in (43,77):
        if i==43:
            for u,v in ((-5,-14),(-6,0),(-13,-7),(1,-7),(-11,-12),(0,-12),(-11,-2),(0,-2)):
                rect(u-1,v-1,u+1,v+1,S)
            oval(-12,-13,0,-1,D)
            oval(-9,-10,-3,-4,S)
            oval(-7,-8,-5,-6,K)
        else:
            rect(-10,-14,-1,-6,Y)
            for u in (-9,-5):line(u,-7,u+2,-12,K,2)
            d.arc((x-10,y-8,x,y+3),275,175,D,3)
            line(-7,-14,-7,-23,K,2)
    elif i in (44,46,78):
        shaft(2,6,-4,-15,M)
        c={44:'#8850ac',46:W,78:G}[i]
        poly([(-5,-14),(-18,-10),(-15,-1),(-2,-5)],c)
        if i==46:
            for j in range(3):
                for k in range(4):
                    if (j+k)%2==0:
                        rect(k*3+j-16,j*3-k-10,k*3+j-14,j*3-k-8,K)
        elif i==44:star(-10,-8,Y)
        else:line(-14,-6,-7,-8,W)
    elif i==48:
        shaft(3,4,-10,-12,D)
        glint(-10,-12)
        glint(-17,-8)
        glint(-6,-17)
    elif i in (53,56):
        shaft(-5,-9,3,5,M)
        rect(-12,-14,1,-7,M if i==53 else D)
        rect(-11,-13,-9,-8,Y if i==53 else S)
        line(-8,-13,-1,-13,S)
    elif i in (54,85):
        if i==54:
            d.arc((x-7,y-11,x-2,y-5),180,450,K,2)
            line(-4,-6,-4,-4,K)
            line(-4,-4,-15,2,M,2)
            line(-4,-4,6,2,M,2)
            line(-15,2,6,2,M,2)
        else:
            poly([(-13,-14),(-3,-14),(1,-1),(-10,-1)],W)
            for a in (-10,-7,-4):line(a,-12,a+2,-3,S)
            rect(-11,-7,0,-5,B)
            oval(-16,-14,-11,-1,W,D)
    elif i==73:
        poly([(1,-1),(-9,-4),(-16,-9),(-16,3),(-9,-1),(1,1)],Y)
        oval(-18,-9,-14,3,M)
        oval(-13,-3,-2,4,None,O)
        line(-12,-4,-5,-2,W)
    else:
        raise ValueError(i)



def build(i):
    hair,top,legs,base=[Image.open(KIT/p).convert('RGBA').resize((80,80),Image.Resampling.NEAREST)
                        for p in PARTS[str(i)]]
    skin,shade,outline=[c for n,c in sorted(base.getcolors(6400),reverse=True) if c[3] and sum(c[:3])][:3]
    male=i%2==1
    # Use the kit's torso, legs and hair as separate tiles. The extended
    # throwing arm on the base and shirt is outside the torso mask.
    body=Image.new('RGBA',(80,80))
    for source in (base,legs,top):
        part=source.copy()
        d=ImageDraw.Draw(part)
        if male:
            d.polygon([(0,24),(35,24),(34,29),(35,33),(34,38),(30,39),(0,39)],(0,0,0,0))
        else:
            d.polygon([(0,18),(35,18),(38,24),(39,28),(38,31),(0,31)],(0,0,0,0))
        body.alpha_composite(part)
    # Sample the actual shirt from the kit for each sleeve.
    source=top.crop((31,31,35,36) if male else (32,25,38,29))
    palette=[c for n,c in sorted(source.getcolors(256),reverse=True) if c[3] and sum(c[:3])>60]
    coat=palette[0] if palette else skin
    shadow=tuple(max(0,v-33) for v in coat[:3])
    x,y,u,v=POSES[i-1]
    arm=Image.new('RGBA',(80,80))
    d=ImageDraw.Draw(arm)
    root=(37,28) if male else (42,26)
    for pts,c,dim in (([root,(x,y)],coat,shadow), ([(x,y),(u,v)],coat if len(palette)>1 else skin,shadow if len(palette)>1 else shade)):
        d.line(pts,K,6)
        d.ellipse((x-3,y-3,x+3,y+3),dim,K)
        d.line(pts,dim,4)
        d.line([(a,b-1) for a,b in pts],c,3)
    arm.alpha_composite(body)
    arm.alpha_composite(hair)
    # Free arm anchors: resting on hip, acknowledging a passenger, or
    # steadying the tool across the front of the coat.
    if i%3 or i in (6,25,51,60,63,87):
        shoulder=(49,30) if male else (49,31)
        tilt=i%3
        if i in (2,4,8,12,14,15,19,35,44,46,48,49,51,54,60,64,68,73,78,83,87):
            elbow=(57+tilt,36-tilt)
            wrist=(62+tilt,27-tilt)
        elif i in (6,16,18,21,25,26,31,33,38,41,50,55,57,62,63,66,69,72,80,85,89):
            elbow=(51+tilt,39)
            wrist=(42-tilt,36+tilt)
        else:
            elbow=(57+tilt,36)
            wrist=(49,41-tilt)
        d=ImageDraw.Draw(arm)
        if male:
            d.polygon([(48,34),(48,49),(56,49),(56,32),(51,32)],(0,0,0,0))
        else:
            d.polygon([(51,37),(52,41),(54,49),(57,49),(57,36)],(0,0,0,0))
        for a,b in ((shoulder,elbow),(elbow,wrist)):
            d.line((a,b),K,6)
            d.line((a,b),shadow,4)
            d.line((a[0],a[1]-1,b[0],b[1]-1),coat,2)
        j,k=elbow
        d.ellipse((j-2,k-2,j+2,k+2),shadow)
        d.line((j-1,k-1,j+1,k-1),coat)
        j,k=wrist
        d.rounded_rectangle((j-2,k-2,j+2,k+2),1,shade,outline)
        d.line((j-1,k-1,j+1,k-1),skin,2)
        if k<30:
            d.line((j-2,k-2,j-2,k-5),outline,2)
            d.line((j-2,k-2,j-2,k-4),skin)
    equipment(arm,i,u,v)
    if i==25:
        d=ImageDraw.Draw(arm)
        d.rectangle((u-3,v+3,u+1,v+5),skin,outline)
    else:
        d=ImageDraw.Draw(arm)
        d.rounded_rectangle((u-2,v-1,u+2,v+3),1,shade,outline)
        d.line((u-1,v,u+1,v),skin,2)
        d.point((u,v+2),skin)
    return arm.resize((160,160),Image.Resampling.NEAREST)


if __name__=='__main__':
    out=Path(sys.argv[1])
    out.mkdir(exist_ok=True,parents=True)
    for i in range(1,91):
        im=build(i)
        assert im.getbbox()[0]>0
        im.save(out/('SilverGuest_%02d.webp'%i),lossless=True)
