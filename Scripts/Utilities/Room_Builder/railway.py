"""Carriage and six independently composited daylight layers for the Silver line."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw
from room_kit import PROJECT, sign


W = 1024
H = 64
DARK = '#233344'
BRASS = '#edb366'
CREAM = '#f6e5bd'
INK = '#373446'
STONE = '#ead5b1'
SLATE = '#49526a'
FLOOR = 32
ROOFS = [('#444a65', '#626d87', '#8592a3'), ('#71454a', '#a65b4b', '#d17d58'),
         ('#344957', '#436778', '#65929a')]


def panel(d, x, y, w, h, fill, outline=None):
    d.rectangle((x, y, x+w-1, y+h-1), fill, outline)


def pane(d, x, y, curtain, balcony=False):
    panel(d, x-10, y-2, 20, 23, '#865c57')
    panel(d, x-9, y-2, 18, 22, STONE, INK)
    panel(d, x-7, y, 14, 18, '#567287')
    panel(d, x-6, y+2, 12, 15, '#a4cedd')
    for side in (-1, 1):
        edge = x-6 if side == -1 else x+5
        d.polygon([(edge,y+1),(edge-side*3,y+1),(edge,y+13)], curtain)
    d.line((x-4,y+14,x+3,y+7), '#d5f1ef')
    panel(d,x-1,y,2,18,'#f6e3bf')
    panel(d,x-7,y+5,14,2,'#f6e3bf')
    panel(d,x-10,y+19,20,2,'#fff0cd')
    if balcony:
        for i in range(-12,13,4):
            panel(d,x+i,y+13,2,9,INK)
        for j in (12,21):
            panel(d,x-13,y+j,28,3,INK)
            panel(d,x-13,y+j,28,1,'#9295a2')


def door(d, x, bottom, public=False):
    y = bottom-28
    panel(d,x-12,y-2,24,30,STONE,INK)
    panel(d,x-9,y,18,28,'#38576a' if not public else '#25293b',INK)
    if not public:
        for dx in (-6,1):
            panel(d,x+dx,y+3,5,10,'#accddb','#263850')
            panel(d,x+dx,y+16,5,9,'#54778a','#263850')
        panel(d,x-6,y+14,3,2,'#ffd16d')
        panel(d,x+12,y+7,4,8,SLATE,INK)
        d.point((x+13,y+9),'#ff8d61')
    else:
        for dx in (-8,5):
            panel(d,x+dx,y+1,3,26,'#90b9c6')
        panel(d,x-8,y+25,16,3,'#8b827a')
    panel(d,x-12,y-3,24,2,'#fff1ce')


def residence(w, floors, style, public=False):
    h = floors*FLOOR+36
    im = Image.new('RGBA',(w,h))
    d = ImageDraw.Draw(im)
    dark, tile, light = ROOFS[style%3]
    panel(d,0,5,w,31,dark,INK)
    for y in range(7,33,5):
        panel(d,1,y,w-2,4,tile)
        panel(d,1,y,w-2,1,light)
        for x in range(3+y%2*5,w-1,10):
            panel(d,x,y,1,4,dark)
    panel(d,0,5,w,2,light)
    panel(d,9,0,11,16,'#b67254',INK)
    panel(d,7,0,15,5,STONE,INK)
    panel(d,11,1,7,2,INK)
    if style%5 == 1:
        d.line((w-16,17,w-16,4),INK,2)
        d.pieslice((w-24,1,w-9,14),15,195,'#d6dbdb',INK)
        d.line((w-16,10,w-11,3),SLATE,2)
    panel(d,0,35,w,h-35,'#ae6955',INK)
    for y in range(36,h-1,4):
        for x in range(-4 if y%8 else 0,w,9):
            panel(d,x,y,8,3,('#ca8766','#d99670','#ce8965')[(x+y)%3 if y%8 else (x+y//4)%3])
    for i in range(floors):
        y = h-(i+1)*FLOOR
        panel(d,0,y,w,4,'#91594c')
        panel(d,0,y,w,2,STONE)
        for k in range(-(w//48),w//48+1):
            x = w//2+k*24
            if not k and not i:
                door(d,x,h,public)
            else:
                pane(d,x,y+7,('#e57561','#f2bc68','#62978f')[(style+k+i)%3],
                     i>0 and not k and (w>90 or style%2==0))
    if floors>=7:
        panel(d,w-31,14,21,12,'#939b9d',INK)
        for y in range(17,25,3):
            panel(d,w-28,y,15,1,SLATE)
        if style%3==0:
            panel(d,w-10,0,2,24,INK)
            panel(d,w-11,0,4,3,'#ff8050')
    for x in (0,w-4):
        panel(d,x,33,4,h-33,SLATE,INK)
        panel(d,x+1,35,1,h-37,'#a1b0b3')
        for y in range(50,h,32):
            panel(d,x,y,4,2,INK)
    panel(d,0,32,w,5,SLATE,INK)
    panel(d,0,33,w,1,'#b8c6c7')
    return im


def carriage(r):
    d = ImageDraw.Draw(r.ground)
    panel(d,0,0,r.w,r.h,DARK)
    panel(d,3,3,410,154,'#466571')
    for y in (1,155):
        panel(d,5,y,406,3,'#243949')
        panel(d,6,y+1,404,1,'#9a7353')
        for u in range(12,407,20):
            panel(d,u,y,2,2,BRASS)
    panel(d,16,62,384,92,'#445969')
    for y in range(62,154,4):
        for x in range(17+(y%8),400,8):
            panel(d,x,y,3,1,'#546e7a')
    for y in (68,90,150):
        panel(d,16,y,384,2,'#27394c')
        panel(d,16,y,384,1,BRASS)
    panel(d,6,4,404,58,'#be8254',DARK)
    for x in range(8,408,8):
        panel(d,x,5,2,55,'#9a6146')
        panel(d,x+2,5,1,55,'#d99d68')
    for y in (17,56):
        panel(d,6,y,404,5,DARK)
        panel(d,6,y+1,404,2,BRASS)
    for x in range(28,329,60):
        d.rounded_rectangle((x+1,20,x+59,56),4,CREAM,DARK,2)
        d.rounded_rectangle((x+4,22,x+56,54),3,DARK)
        d.rounded_rectangle((x+6,24,x+54,52),2,(0,0,0,0))
        if x!=28:
            panel(d,x-3,29,7,14,DARK)
            panel(d,x-2,30,5,11,BRASS)
            panel(d,x-1,31,3,9,'#fffbd6')
    for x in (5,387):
        panel(d,x,8,24,55,'#325568',DARK)
        panel(d,x+2,10,20,51,'#62858c',CREAM)
        panel(d,x+5,15,14,22,'#305366',DARK)
        panel(d,x+6,16,12,14,'#95c5cf')
        d.line((x+6,26,x+16,16),'#d8f1e7',2)
        panel(d,x+4,41,7,2,BRASS)
        panel(d,x+4,46,16,12,'#406376',DARK)
    for x in (4,401):
        for y in (65,108):
            panel(d,x,y,11,41,'#294452',DARK)
            panel(d,x+2,y+2,7,36,'#567784')
    for x in (38,158,338):
        panel(d,x,6,40,6,DARK)
        panel(d,x+2,7,36,3,'#ffedb8')
    for x in (76,208,340):
        for side in (-28,28):
            for y in (112,136):
                u=x+side
                panel(d,u-8,y-11,17,20,'#233344',DARK)
                panel(d,u-7,y-10,15,15,'#427696','#182c46')
                panel(d,u-6,y-9,13,3,'#86bec8')
                panel(d,u-6,y+2,13,2,'#315879')
                back=u-10 if side<0 else u+4
                panel(d,back,y-17,7,25,'#264869',DARK)
                panel(d,back+1,y-16,5,18,'#5688a7')
                panel(d,back+1,y-16,5,6,CREAM)
                panel(d,back+1,y+3,5,2,BRASS)


def tree(d,x,y,k=1):
    panel(d,x-1,y-9,3,9,'#6d5042')
    for dx,dy,s in ((0,-10,7),(-4,-9,4),(4,-9,4),(0,-15,5)):
        u,v=x+dx,y+dy
        d.ellipse((u-s,v-s,u+s,v+s),'#285a52')
        d.ellipse((u-s+1,v-s+1,u+s-1,v+s-3),('#549352','#417e54')[k%2])
        d.arc((u-s+2,v-s+1,u+s-2,v+s-4),190,295,'#a4cb63',2)


def landscape():
    layers = {n:Image.new('RGBA',(W,H)) for n in ('Sky','Sea','Shore','Near','City','Station')}
    rng = Random(705)
    d=ImageDraw.Draw(layers['Sky'])
    for y in range(64):
        k=min(10,y//3)
        panel(d,0,y,W,1,(79+12*k,162+7*k,218+2*k))
    for x in range(40,990,81):
        y=rng.randrange(10,25)
        for i in range(7):
            u=x+rng.randrange(-22,22)
            d.ellipse((u-11,y-rng.randrange(4,11),u+10,y+2),'#fffcf0')
        panel(d,x-25,y,52,3,'#d5edf3')
    d=ImageDraw.Draw(layers['Sea'])
    panel(d,0,29,W,35,'#4399ba')
    for j,c in enumerate(('#8bd5da','#64becd','#55adc9','#4c9fc0')):
        panel(d,0,29+j*4,W,4,c)
    for x in (85,356,490,770,920):
        for i in range(4):
            u=x+rng.randrange(-30,30)
            d.polygon([(u-29,29),(u-9,24),(u,19+i),(u+26,29)],'#649899')
        panel(d,x-30,29,60,1,'#f5e7bc')
    for i in range(200):
        panel(d,rng.randrange(2,1010),rng.randrange(30,63),rng.randrange(2,12),1,rng.choice(['#90d8db','#d4eee4']))
    for x,y in ((185,36),(607,39),(833,34)):
        d.polygon([(x-6,y),(x+6,y),(x+3,y+3),(x-4,y+3)],DARK)
        d.polygon([(x,y-12),(x,y-1),(x-6,y-1)],'#fff6dd')
        d.polygon([(x+2,y-9),(x+2,y-1),(x+6,y-1)],'#e35d44')
    d=ImageDraw.Draw(layers['Shore'])
    panel(d,0,49,W,15,'#8ab856')
    for x in (100,300,554,810):
        d.ellipse((x-90,39,x+90,62),'#619856')
        for y in range(45,63,4):
            panel(d,x-54,y,112,2,'#d4c064' if x!=300 else '#b0c95d')
    for x in (90,117,340,528,852,880):
        panel(d,x,35,20,14,CREAM,DARK)
        d.polygon([(x-3,37),(x+4,29),(x+17,29),(x+23,37)],'#b85242',DARK)
        panel(d,x+3,40,4,5,'#4c7884')
        panel(d,x+12,40,5,9,'#734642')
    for x in (32,60,157,202,290,379,396,515,565,588,731,766,789,916,937,958):
        tree(d,x,49+rng.randrange(5),x)
    d=ImageDraw.Draw(layers['Near'])
    for y in (47,55):
        panel(d,0,y,W,3,'#564551')
        panel(d,0,y,W,1,'#ddbb83')
    for x in range(16,W,32):
        panel(d,x,44,5,20,'#a46c42',DARK)
    for x in range(66,W,256):
        panel(d,x,0,6,64,'#495262',DARK)
        panel(d,x+1,0,1,64,'#abbaad')
        panel(d,x-9,8,24,3,DARK)
        for y in (33,40,47):
            panel(d,x+1,y,4,3,'#ffc95c')
    for x in (38,56,139,152,171,332,414,432,449,671,690,709,848,975):
        tree(d,x,69,x)
    return layers


def stops(layers):
    city=layers['City']
    d=ImageDraw.Draw(city)
    panel(d,0,55,W,9,'#768285')
    for i,x in enumerate((45,125,205,600,680,760)):
        city.alpha_composite(residence(80,3,i//2), (x,-14))
    for x in (15,34,286,587,862,970):
        tree(d,x,62,x)
    for x in (365,908):
        panel(d,x+6,2,36,10,'#5f677b',DARK)
        panel(d,x,9,48,50,'#2a3548',DARK)
        for u in range(x+3,x+44,7):
            for y in range(12,58,6):
                panel(d,u,y,5,4,'#637d91')
        panel(d,x+18,24,13,16,DARK)
        d.line((x+21,26,x+21,37,x+27,37,x+27,31,x+21,31),'#ec4d43',2)
    for x in range(305,558,44):
        panel(d,x,28,44,36,'#948885',DARK)
        d.ellipse((x+4,36,x+39,76),'#4b4650','#d2bba1',3)
        panel(d,x+7,55,30,9,'#4b4650')
        panel(d,x,28,44,5,'#75626a',DARK)
        panel(d,x,29,44,1,CREAM)
    station=layers['Station']
    d=ImageDraw.Draw(station)
    panel(d,0,39,W,25,'#b1a89c')
    for y in (40,47,54,61):
        panel(d,0,y,W,1,'#867f7d')
        for x in range(y%2*14,W,28):
            panel(d,x,y,1,7,'#90877e')
    panel(d,0,55,W,3,'#ffd678')
    for x in range(30,W,196):
        panel(d,x,25,4,19,'#405765',DARK)
        panel(d,x-4,23,12,10,'#fff2b3',DARK)
        panel(d,x-6,22,16,3,DARK)
        for u in (x+17,x+52):
            panel(d,u,34,3,12,DARK)
        for y in (31,35,40):
            panel(d,x+14,y,44,3,'#aa6045',DARK)
            panel(d,x+15,y,42,1,'#f9b66d')
    # the train stops at the middle one, with a window post between its two words (STATION_MIDDLE in Train_View.gd)
    for x,name in ((105,'PORT SILVER'),(470,'PORT     SILVER'),(866,'PORT SILVER')):
        board=sign(name,board=(32,85,105,255))
        for u in (x+4,x+board.width-7):
            panel(d,u,25,3,15,DARK)
        station.alpha_composite(board,(x,24))
    for i,x in enumerate((92,188,219,300,352,366,576,675,785,798,957)):
        y=50+i%3
        for u in (-4,1):
            panel(d,x+u,y-9,3,9,DARK)
        panel(d,x-5,y-17,10,11,('#b94c4f','#41749b','#548661','#d49744')[i%4],DARK)
        panel(d,x-4,y-24,9,9,('#e4a478','#ad6741','#f9c191')[i%3],DARK)
        panel(d,x-5,y-25,10,5,('#68443d',DARK,'#ad6f43')[i%3])
        panel(d,x+2,y-20,1,2,DARK)
        if i%2:
            panel(d,x-10,y-9,7,8,'#995f3f',DARK)
    return layers


def lights(layers):
    """What glows after dark in the layers that have lamps or windows: a picture of the same size, see-through elsewhere."""
    def rgb(c):
        return tuple(int(c[i:i+2],16) for i in (1,3,5))
    def lamps(name,colours):
        im=layers[name]
        out=Image.new('RGBA',im.size)
        on={}
        rng=Random(41)
        for y in range(H):
            for x in range(W):
                hit=colours.get(im.getpixel((x,y))[:3])
                if hit is None:
                    continue
                colour,share,cell=hit
                key=(colour,cell(x,y))
                if key not in on:
                    on[key]=rng.random()<share
                if on[key]:
                    out.putpixel((x,y),rgb(colour)+(255,))
        return out
    one=lambda x,y:0
    flat=lambda x,y:((x-45)//80,(x-45)%80//27,(y+14)//32)
    office=lambda x,y:((x-908 if x>800 else x-365)//7,(y-12)//6,x>800)
    out={'Shore':lamps('Shore',{rgb('#4c7884'):('#ffd98a',0.8,lambda x,y:x//24)}),
        'City':lamps('City',{rgb('#a4cedd'):('#ffdc93',0.7,flat),rgb('#637d91'):('#f6dc9c',0.45,office),rgb('#ec4d43'):('#ff6a5a',1,one)}),
        'Station':lamps('Station',{rgb('#fff2b3'):('#fff2b3',1,one),rgb('#fff6d6'):('#fff6d6',1,one)})}
    halo=Image.new('RGBA',(W,H))
    for x in range(32,W,196):
        for v in range(H):
            for u in range(max(0,x-20),min(W,x+20)):
                far=((u-x)**2+(v-28)**2)**0.5
                if far<20:
                    halo.putpixel((u,v),(255,214,130,round(92*(1-far/20)**1.5)))
    halo.alpha_composite(out['Station'])
    out['Station']=halo
    return out


def save_views():
    root=Path(PROJECT)/'Image_Assets/Map_Objects/Train_View'
    root.mkdir(parents=True,exist_ok=True)
    layers=stops(landscape())
    for name,im in layers.items():
        im.save(root/(name+'.png'))
    for name,im in lights(layers).items():
        im.save(root/(name+'_Open_Lights.png'))
