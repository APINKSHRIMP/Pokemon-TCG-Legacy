"""Carriage and six independently composited daylight layers for the Silver line."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw
from room_kit import PROJECT, sign
from town_kit import ch


W = 1024
H = 64
DARK = '#233344'
BRASS = '#edb366'
CREAM = '#f6e5bd'
INK = '#373446'
STONE = '#ead5b1'
SLATE = '#49526a'


def panel(d, x, y, w, h, fill, outline=None):
    d.rectangle((x, y, x+w-1, y+h-1), fill, outline)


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
    layers['Near'].alpha_composite(parapet(W),(0,36))
    return layers


def parapet(w):
    """The white wall along the line, the way Celeste Harbour's viaduct has it."""
    im=Image.new('RGBA',(w,28))
    d=ImageDraw.Draw(im)
    panel(d,0,14,w,26,'#dfe3e2')
    for y in range(20,40,5):
        panel(d,0,y,w,1,'#b9c2c4')
        for x in range(y%2*8,w,16):
            panel(d,x,y,1,5,'#b9c2c4')
    panel(d,0,10,w,5,'#f8f8f4',DARK)
    panel(d,0,16,w,2,'#8d9aa2')
    for x in range(48,w,128):
        panel(d,x,3,18,37,'#eceeea',DARK)
        panel(d,x+2,20,14,20,'#d2d8d8')
        panel(d,x-2,0,22,7,'#ffffff',DARK)
    return im


def tower(w,h,body,rim):
    """One of the city's blocks from behind the railway: flat roof, rows of blue glass."""
    im=Image.new('RGBA',(w,h))
    d=ImageDraw.Draw(im)
    panel(d,0,5,w,h-5,body,DARK)
    panel(d,2,6,w-4,2,rim)
    panel(d,w//2-9,0,18,7,rim,DARK)
    for y in range(12,h-3,8):
        panel(d,5,y,w-10,5,'#2f4f9a','#27355c')
        for x in range(6,w-7,9):
            panel(d,x,y+1,6,3,'#4f7fd0')
    return im


def stops(layers):
    city=layers['City']
    d=ImageDraw.Draw(city)
    panel(d,0,55,W,9,'#8d949d')
    paints=(('#b7bdc6','#dfe3e8'),('#77839c','#9aa6bd'),('#a78474','#c6a28f'),('#d8dade','#f4f5f4'),('#c9bda6','#e6dcc6'),('#93a7c2','#b9c9de'))
    rng=Random(88)
    for back in (True,False):
        x,i=(-20 if back else 6),(3 if back else 0)
        while x<W-30:
            w=rng.randrange(44,66)
            h=rng.randrange(44,60) if back else rng.randrange(26,46)
            if x+w<W:
                im=tower(w,h,*paints[i%6])
                if back:
                    im=Image.blend(im,Image.composite(Image.new('RGBA',im.size,(150,180,205,255)),Image.new('RGBA',im.size),im.getchannel('A')),0.4)
                city.alpha_composite(im,(max(x,0),60-h))
            x+=w+rng.randrange(4,26 if back else 60)
            i+=1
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
    out={'Shore':lamps('Shore',{rgb('#4c7884'):('#ffd98a',0.8,lambda x,y:x//24)}),
        'City':lamps('City',{rgb('#4f7fd0'):('#ffdc93',0.45,lambda x,y:(x//9,y//8))}),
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


def bridge():
    """The viaduct on its white piers in the sea, for the crossing: Celeste Harbour's parapet, two pixels to one."""
    wide=896
    im=Image.new('RGBA',(wide,72))
    d=ImageDraw.Draw(im)
    for x in range(0,wide,112):
        panel(d,x,24,112,36,'#c9cfcb')
        d.ellipse((x+12,34,x+100,100),'#7d8a94',DARK)
        d.ellipse((x+15,38,x+97,100),(0,0,0,0))
        panel(d,x+15,60,82,12,(0,0,0,0))
        for y in range(34,60,5):
            for u in range(x+y%2*5,x+112,11):
                if im.getpixel((min(u,wide-1),y))[:3]==(201,207,203):
                    d.line((u,y,min(u+8,wide-1),y),'#aab4b4')
        for u in (x,x+98):
            panel(d,u,58,14,12,'#dfe3e0')
            panel(d,u,68,14,3,'#5d6b7c')
    for x in range(0,wide,16):
        for row in range(3):
            im.alpha_composite(ch(37+x//16%7,48+row,38+x//16%7,49+row,False),(x,row*16-10)) if row else im.alpha_composite(ch(37+x//16%7,48,38+x//16%7,49,False).crop((0,10,16,16)),(x,0))
    return im.resize((wide*2,144),Image.NEAREST)


def save_views():
    root=Path(PROJECT)/'Image_Assets/Map_Objects/Train_View'
    root.mkdir(parents=True,exist_ok=True)
    layers=stops(landscape())
    bridge().save(Path(PROJECT)/'Image_Assets/Map_Objects/Train/Bridge.webp',lossless=True)
    for name,im in layers.items():
        im.save(root/(name+'.png'))
    for name,im in lights(layers).items():
        im.save(root/(name+'_Open_Lights.png'))
