"""Hand-drawn interior finishes in game pixels. Preserve the room kit's walkable floor."""
from random import Random
from PIL import Image, ImageDraw

def tone(rgb,n):
    return tuple(max(0,min(255,c+n)) for c in rgb)

def boards(r,base,w,h,stagger=True):
    rng=Random(r.w)
    patch=Image.new("RGBA",(r.w-32,r.h-7-r.wall))
    d=ImageDraw.Draw(patch)
    for y in range(0,patch.height,h):
        for x in range(-w+(y//h%2)*(w//2 if stagger else 0),patch.width,w):
            c=tone(base,rng.randint(-6,6))
            d.rectangle((x,y,x+w-1,y+h-1),tone(c,-21))
            d.rectangle((x+1,y+1,x+w-1,y+h-1),c)
            d.line((x+1,y+1,x+w-2,y+1),tone(c,12))
            if w>h:
                for _ in range(w//6):
                    a,b=x+rng.randrange(w-5),y+rng.randrange(2,h)
                    d.line((a,b,a+4,b),tone(c,rng.choice([-6,6])))
    for i in range(7):
        d.line((0,i,patch.width,i),fill=tone(base,-27+3*i))
    r.put(patch,16,r.wall)

def sides(r,base,edge):
    d=ImageDraw.Draw(r.ground)
    for x,step in ((0,1),(r.w-1,-1)):
        for i in range(16):
            u=x+i*step
            d.line((u,5,u,r.h-7),tone(base,-26 if i<12 else -46))
        for i in (3,12,15):
            u=x+i*step
            d.line((u,5,u,r.h-7),tone(edge,13 if i==12 else -36))
        d.line((x+4*step,6,x+15*step,r.wall-1),tone(edge,-29),2)
        for y in range(r.wall+22,r.h-9,32):
            d.line((x+4*step,y,x+11*step,y+4),tone(base,-47))


def panel(r,base,step,edge):
    sides(r,base,edge)
    d=ImageDraw.Draw(r.ground)
    for x in range(12,r.w-12):
        n=x%step
        d.line((x,6,x,r.wall-2),tone(base,-24 if n==0 else 13 if n==1 else 0))
    for y,c in [(6,-18),(7,14),(r.wall-6,23),(r.wall-5,-7),(r.wall-1,-30)]:
        d.line((12,y,r.w-13,y),tone(edge,c))

def pool(r,x,y,rx,ry,col=(255,205,109),strength=48):
    im=Image.new('RGBA',(2*rx+1,2*ry+1))
    d=ImageDraw.Draw(im)
    for i in range(20,0,-1):
        u,v=rx*i//20,ry*i//20
        d.ellipse((rx-u,ry-v,rx+u,ry+v),col+(int(strength*(1-i/21)**2),))
    r.put(im,x-rx,y-ry)

def silver_cards(r):
    boards(r,(104,75,63),48,8)
    panel(r,(31,55,66),12,(145,100,61))
    d=ImageDraw.Draw(r.ground)
    for x in (20,127,241,354):
        d.rectangle((x,12,x+10,34),'#e3bd72')
        d.rectangle((x+1,13,x+9,33),'#183144')
        d.ellipse((x+1,17,x+9,25),'#e45b40')
        d.rectangle((x+1,21,x+9,21),'#11172a')
        d.ellipse((x+4,20,x+6,22),'#f0ecca')
    for x in (80,192,304):
        d.rectangle((x-43,111,x+42,119),'#442d30')
        d.line((x-40,113,x+40,113),'#d79653')
        d.line((x-40,117,x+40,117),'#be8e59')
    for x in (24,329):
        for y in (123,188):
            d.rectangle((x-4,y-2,x+36,y+47),'#472e2a')
            d.rectangle((x-2,y,x+34,y+45),'#c19352')
            d.rectangle((x,y+2,x+32,y+43),'#273648')

def collectibles(r):
    for i,x in enumerate((80,192,304)):
        d=ImageDraw.Draw(r.ground)
        d.rectangle((x-41,94,x+40,105),'#242436')
        d.rectangle((x-39,95,x+38,103),'#4a787e')
        for k in range([7,5,3][i]):
            u=x-34+k*10
            d.rectangle((u,96,u+5,102),'#ffe5a0')
            d.rectangle((u+1,97,u+4,100),['#bb5440','#65528b','#43989a'][(i+k)%3])
        for u in range(x-37,x+31,18):
            d.line((u,103,u+7,95),'#a8dbd4')
        d.line((x-40,94,x+39,94),'#ebfafa')
        pool(r,x,94,49,28,strength=77)
    for x,y,c in [(199,166,'#c85a41'),(182,175,'#556fb0'),(203,175,'#559760')]:
        d.rectangle((x,y,x+4,y+6),'#ffd978')
        d.rectangle((x+1,y+1,x+3,y+3),c)
    for x in [42,342]:
        for y in [123,189]:
            d.rectangle((x-21,y-2,x+20,y),'#eac26b')
            pool(r,x,y+11,32,34,strength=80)

def kitchen(r):
    boards(r,(158,121,90),9,36)
    panel(r,(43,90,99),8,(180,131,73))
    d=ImageDraw.Draw(r.ground)
    for y in range(10,108,8):
        for x in range(16,148,8):
            d.rectangle((x,y,x+7,y+7),'#64848a')
            d.rectangle((x,y,x+6,y+6),'#cee2dc' if (x+y)%16==2 else '#99c4c8')
    for x,y in [(66,170),(66,236),(140,206),(272,246),(362,236)]:
        d.ellipse((x-30,y-16,x+30,y+2),'#77554a')
        if x==66:
            d.rounded_rectangle((18,y-42,46,y-3),4,'#522939')
            for j in range(y-40,y-6,6):
                d.rounded_rectangle((20,j,43,j+5),2,'#a83e48',outline='#762c37')
    d.rectangle((16,106,150,110),'#695143')
    d.rectangle((16,107,150,108),'#b88f54')

def supper(r):
    d=ImageDraw.Draw(r.ground)
    for x,y in [(75,141),(75,207),(148,178),(280,216),(355,206),(340,122)]:
        d.ellipse((x-3,y-1,x+3,y+2),'#995339')
        d.rectangle((x-1,y-7,x+1,y),'#fff3cd')
        d.ellipse((x-1,y-11,x+1,y-8),'#ffad40')
        pool(r,x,y-8,30,23,strength=96)
    for x in [62,79,95]:
        d.rectangle((x-5,37,x+5,41),'#384957')
        d.line((x-6,36,x+6,36),'#cddbe5')
        for i in range(3):
            d.line((x+i,33-i*4,x-2+i,30-i*4,x+i,27-i*4),'#f5f0dc')
    d=ImageDraw.Draw(r.over)
    for x in [102,116,130]:
        d.rectangle((x-6,81,x+6,89),'#b2dbed',outline='#495f70')
        d.ellipse((x-4,83,x+3,87),'#4f919f')
        d.point((x-2,84),'white')
        d.polygon([(x+3,85),(x+5,83),(x+5,87)],'#d77359')
    pool(r,338,50,69,46,(130,209,241),78)

def canopy(d,x,y,w,col):
    d.rectangle((x-1,y-1,x+w,y+13),'#462e36')
    for u in range(x,x+w,8):
        c=col if (u-x)%16 else (247,223,176)
        d.rectangle((u,y,u+7,y+9),c)
        d.rounded_rectangle((u,y+7,u+7,y+15),3,tone(c,-38))
        d.line((u,y+6,u+7,y+6),tone(c,8))

def market(r):
    boards(r,(117,129,133),24,16)
    panel(r,(120,68,54),6,(69,58,48))
    d=ImageDraw.Draw(r.ground)
    for x in (20,82,153,262,329,390):
        d.rectangle((x,6,x+5,47),'#35434a')
        d.line((x+1,7,x+1,45),'#99aaa0')
    for x in (46,106,310,370):
        d.line((x,6,x,21),'#382620')
        d.ellipse((x-6,22,x+6,32),'#ffe48a')
        d.polygon([(x-10,25),(x,16),(x+10,25)],'#273a42')
        pool(r,x,30,29,24,strength=126)
    for x,y in [(119,156),(252,218),(148,112),(280,182),(88,225),(262,127)]:
        for k in range(7):
            u=x+k*5%19
            d.line((u,y+k*2,u+17-k*2,y+k*2),'#a1b2b9' if k%3 else '#637887')
    for x,y,w,c in [(18,101,96,(168,53,48)),(18,159,96,(182,114,41)),(288,101,112,(47,118,78)),(288,159,112,(204,81,43)),(288,212,112,(47,100,161)),(144,39,128,(52,100,94))]:
        canopy(ImageDraw.Draw(r.over),x,y,w,c)
        d.rectangle((x,y+16,x+w,y+44),'#514638')
        for u in (x,x+w-2):
            d.rectangle((u,y+14,u+2,y+45),'#6b492f')
        pool(r,x+w//2,y+41,w//2,37,strength=74)

def keepsakes(r):
    boards(r,(169,113,78),13,48)
    panel(r,(198,135,140),14,(104,65,57))
    d=ImageDraw.Draw(r.ground)
    for x in range(18,339,14):
        for y in (13,29):
            d.line((x,y,x+2,y+7),'#777947')
            d.ellipse((x-2,y-2,x+2,y+2),'#a94758')
            d.point((x,y),'#ffe79e')
            d.line((x+2,y+4,x+4,y+2),'#57634a')
    for x in [86,263]:
        d.rounded_rectangle((x-45,84,x+45,112),4,'#633e3b')
        for k in range(x-38,x+38,12):
            d.polygon([(k,106),(k+5,111),(k+10,106)],'#eed5a0')
    for x in (22,277):
        d.rectangle((x,124,x+51,228),'#73463c')
    for x in (111,220):
        for y in range(132,200,6):
            d.line((x,y,x+19,y),'#e0bf89')
    pool(r,177,51,64,53,(255,223,170),90)
    d=ImageDraw.Draw(r.over)
    for x in (277,290):
        d.line((x,124,x-6,170),'#56392b',4)
        d.line((x,124,x-6,170),'#d39549',2)
    for i in range(6):
        d.line((277-i,129+7*i,290-i,129+7*i),'#f2bb79',2)

def quay_lobby(r):
    boards(r,(200,179,151),24,24,False)
    panel(r,(105,64,55),12,(211,161,88))
    d=ImageDraw.Draw(r.ground)
    for x in range(16,465,24):
        for y in range(48,306,24):
            d.polygon([(x-3,y),(x,y-3),(x+3,y),(x,y+3)],'#826553')
    for x in [23,327,456]:
        d.rectangle((x,53,x+3,303),'#886349')
        d.line((x+1,53,x+1,303),'#f3d99f')
    for y in (56,147,303):
        d.line((25,y,457,y),'#8c7058',2)
    d.rectangle((403,10,462,48),'#674634')
    d.rectangle((406,13,459,46),'#a67556')
    d.rounded_rectangle((413,17,452,46),6,'#332632')
    d.rectangle((401,10,464,14),'#e1bd83')
    for x,h in [(418,9),(424,14),(431,21),(438,13),(446,11)]:
        d.polygon([(x-4,43),(x,43-h),(x+4,43)],'#ec6434')
        d.polygon([(x-2,43),(x,43-h//2),(x+2,43)],'#ffd170')
    pool(r,432,45,46,51,strength=123)
    for x in (159,322):
        d.rectangle((x-7,69,x+7,74),'#825c45')
        for y in range(47,70):
            width=5 if 51<y<65 else 8
            d.line((x-width,y,x+width,y),'#987758')
            d.line((x-width+2,y,x+width-4,y),'#e8cd9a')
            d.point((x-2,y),'#fff1c8')
    for x in range(341,453,12):
        d.polygon([(x,155),(x+5,150),(x+10,155),(x+5,160)],'#42756b')
    d=ImageDraw.Draw(r.over)
    for x in (185,295):
        d.line((x,6,x,28),'#513737',2)
        for k in range(-2,3):
            u=x+k*5
            y=39-abs(k)*3
            d.line((x,38,u,y),'#b47a38',3)
            d.line((u,y,u,y-5),'#fff0c7',2)
            d.ellipse((u-1,y-9,u+1,y-6),'#ffe16a')
        d.ellipse((x-2,38,x+2,44),'#ffc968')
        pool(r,x,31,28,29,strength=93)

def concourse(r):
    sides(r,(150,84,68),(44,64,74))
    boards(r,(144,150,150),32,16)
    d=ImageDraw.Draw(r.ground)
    for y in range(6,62,6):
        for x in range(12,476,12):
            u=x+y%12
            d.rectangle((u,y,u+10,y+4),['#995f50','#915444','#ad7054'][x//12%3])
    for x in [17,80,142,215,259,331,480]:
        d.rectangle((x-3,6,x+3,63),'#243941')
        d.line((x-1,6,x-1,62),'#739293')
        for y in range(9,63,12):
            d.point((x+1,y),'#d0b689')
        for k in (-1,1):
            if 14<x+18*k<482:
                d.line((x,25,x+18*k,7),'#324b4d',3)
    d.rectangle((14,6,482,10),'#263d43')
    for x in [184,294]:
        for u in [x-22,x+22]:
            for y in range(113,190,9):
                d.line((u,y,u,y+6),'#f0c147',2)
        for y in (129,158,184):
            d.line((x-6,y+4,x,y,x+6,y+4),'#d5d4bb',2)
    for y in range(118,240,16):
        d.rectangle((114,y,118,y+12),'#cec299')
    for x in [42,116,237,376]:
        pool(r,x,74,36,64,(255,228,176),76)
    canopy(ImageDraw.Draw(r.over),388,119,80,(40,84,94))
    for x,y in [(146,217),(158,208),(343,196)]:
        d.ellipse((x-6,y,x+6,y+3),'#727679')
        d.ellipse((x-5,y-5,x+3,y+1),'#536371')
        d.ellipse((x,y-9,x+4,y-5),'#344853')
        d.line((x-3,y-3,x,y-2),'#a7bdd1')
        d.point((x+3,y-8),'#fcad44')
        d.point((x+5,y-6),'#da8050')

def landing(r):
    panel(r,(92,58,59),10,(200,145,77))
    boards(r,(153,117,89),32,8)
    d=ImageDraw.Draw(r.ground)
    for x in [70,106,149,194,236,280,324,379]:
        d.rectangle((x-3,10,x+3,42),'#623736',outline='#ba8e5a')
        d.ellipse((x-3,17,x+3,27),'#ffdb83')
        d.line((x,18,x,24),'#fffdeb')
        pool(r,x,29,19,30,strength=100)
    for x in range(32,385,16):
        for y in [66,105]:
            d.rectangle((x,y,x+10,y+1),'#ebc489')
    for x in (128,216,304):
        d.rectangle((x-20,48,x+20,65),'#744843')
        d.line((x-18,64,x+18,64),'#edcb8d')
    for x in (89,172,260):
        d.rectangle((x-18,9,x+18,37),'#573c33',outline='#ebc486')

def curtains(r,base):
    d=ImageDraw.Draw(r.ground)
    d.line((77,8,147,8),'#56352f',2)
    for u in [80,134]:
        for i in range(10):
            d.line((u+i,9,u+i,43-(i%3)),tone(base,(i%4)*11))
        d.line((u,28,u+9,28),'#ecbc69',2)

def travel(r):
    boards(r,(194,165,130),40,8)
    panel(r,(129,173,182),14,(101,72,57))
    curtains(r,(32,74,113))
    pool(r,112,56,58,57,(255,247,182),104)
    d=ImageDraw.Draw(r.ground)
    d.rectangle((148,90,174,96),'#be9367',outline='#432e32')
    d.line((156,93,166,93),'#946846')
    d.rectangle((148,97,174,110),'#432e32')
    d.rectangle((149,98,173,108),'#835149')
    for x,c in [(150,'#ebe5cd'),(158,'#ac4441'),(165,'#4d6f87')]:
        d.rectangle((x,99,x+6,106),c)
        d.line((x+1,100,x+4,100),'#ffffdc')
    d.rectangle((136,112,146,118),'#fff3c2')
    d.line((137,113,141,116,145,113),'#b78c69')
    pool(r,149,64,30,34,strength=68)

def twins(r):
    boards(r,(133,113,86),10,36)
    panel(r,(171,200,166),7,(94,69,51))
    curtains(r,(117,65,63))
    d=ImageDraw.Draw(r.ground)
    d.rounded_rectangle((18,96,76,155),6,'#59716c',outline='#e7d299')
    for x,y in [(58,113),(68,116)]:
        d.ellipse((x-7,y-3,x+7,y+2),'#7da3ad')
        d.rectangle((x-3,y-13,x+3,y-2),'#243a38')
        d.ellipse((x-4,y-5,x+2,y),'#344e47')
        d.line((x-2,y-12,x+2,y-12),'#ae9c4a')
        d.line((x-5,y,x+3,y),'#233535')
    d.rounded_rectangle((148,100,195,151),6,'#ba7079',outline='#ffdc9e')
    for x in [156,172]:
        d.ellipse((x-4,112,x+4,118),'#f7d196')
        for k in [-4,0,4]:
            d.ellipse((x+k-1,108,x+k+1,110),'#f7d196')
    d.rectangle((167,10,200,38),'#754636',outline='#ffdb8d')
    d.rectangle((170,13,197,35),'#814859')
    coin=Image.open('Image_Assets/Card_Image_Library/base2/Large/base2-51.webp').convert('RGBA').crop((123,120,465,400))
    r.put(coin.resize((26,21),Image.Resampling.LANCZOS),171,14)

def study(r):
    boards(r,(90,91,108),16,16,False)
    panel(r,(66,78,106),16,(108,130,154))
    curtains(r,(45,47,69))
    d=ImageDraw.Draw(r.ground)
    d.line((204,49,204,92,191,92,191,86,180,86,180,104),'#24212c',2)
    d.rectangle((201,44,206,51),'#e2d4cc')
    d.rectangle((200,60,207,70),'#323240')
    d.point((204,61),'#80f597')
    for x,y in [(56,132),(62,126),(71,136)]:
        d.rectangle((x,y,x+12,y+9),'#ded9c8')
        for k in (2,4,6):
            d.line((x+2,y+k,x+8,y+k),'#8294a8')
    pool(r,182,112,40,38,(80,206,255),100)


def laptop(r):
    d=ImageDraw.Draw(r.over)
    d.rectangle((169,94,188,106),'#292531')
    d.rectangle((171,96,186,104),'#499cbd')
    for y in [97,100,102]:
        d.line((173,y,181+y%4,y),'#bcefea')
    d.rectangle((169,107,188,113),'#9495a6',outline='#292531')
    for x in range(171,187,3):
        d.line((x,108,x,110),'#464358')
    for x,y in [(191,109),(187,121)]:
        d.ellipse((x+4,y,x+8,y+4),outline='#ebe2d2')
        d.rectangle((x,y,x+5,y+6),'#ddd4bb')
        d.ellipse((x,y-1,x+5,y+2),'#532d25',outline='#ffefd9')

def residents(r):
    boards(r,(151,149,126),18,18,False)
    panel(r,(135,156,122),24,(94,80,67))
    d=ImageDraw.Draw(r.ground)
    for y in range(48,162,10):
        for x in range(244,393,10):
            d.rectangle((x,y,x+8,y+8),'#a1c1c1' if x%20==4 else '#bfdbd2')
    d.rectangle((261,15,375,19),'#514949')
    for x,c in [(268,'#f2d684'),(283,'#6094b1'),(341,'#e8ecec')]:
        d.rectangle((x,6,x+9,15),c,outline='#4b534b')
        d.rectangle((x+3,4,x+7,6),'#935b48')
    for j in range(3):
        d.rectangle((305,12-3*j,327,15-3*j),['#f2ddc6','#68978a','#f6e6bb'][j])
    for x,y in [(46,120)]:
        for u in (x,x+24):
            d.ellipse((u-8,y-8,u+8,y+8),outline='#373442',width=2)
            d.line((u-4,y+4,u+4,y-4),'#c9c6b9')
        d.line((x,y,x+7,y-12,x+15,y,x,y,x+20,y-11,x+24,y),'#a84831',2)
        d.line((x+16,y-13,x+22,y-13),'#313345',2)
        d.line((x+3,y-13,x+10,y-13),'#453536',2)
    d=ImageDraw.Draw(r.over)
    for i in range(2):
        d.line((191,34+i*11,224,46-i*11),'#e7ac35',3)
    for x in (316,337,371):
        d.line((x,76,x+8,76),'#d8e4dc')
    pool(r,321,64,76,50,(177,238,255),106)


def stairs(r):
    d=ImageDraw.Draw(r.ground)
    d.rectangle((25,6,78,54),'#41434b')
    for j in range(8):
        x,y=40-j,10+5*j
        d.rectangle((x,y,103-x,y+4),tone((132,124,106),j*6),outline='#574e4b')
        d.line((x+1,y,102-x,y),'#eadfc2')
    for x,k in ((29,1),(74,-1)):
        d.line((x,52,x+8*k,8),'#5e453b',4)
        d.line((x,49,x+8*k,7),'#e0b16f',2)


def runner(r):
    d=ImageDraw.Draw(r.ground)
    d.rectangle((54,72,362,101),'#753946')
    for x in range(62,360,16):
        d.polygon([(x-7,86),(x,78),(x+7,86),(x,94)],'#a05457',outline='#c48665')
    for y in (74,98):
        d.line((56,y,360,y),'#cd9572')


def island_room(r):
    style=r.name.split('_')[2]
    wood,wall,trim={
        'Card':((172,132,90),(132,98,72),(58,116,116)),
        'Gift':((208,157,112),(53,158,161),(224,102,67)),
        'Bait':((99,102,93),(69,96,102),(144,108,62)),
        'Lodge':((224,200,162),(158,200,202),(240,242,212))
    }[style]
    boards(r,wood,42,9)
    panel(r,wall,10,trim)
    d=ImageDraw.Draw(r.ground)
    if style=='Bait':
        for x in (64,160):
            for j in range(-8,13,5):
                d.line((x+j,10,x+j+10,42),'#b5ac83')
                d.line((x+j+10,10,x+j,42),'#b5ac83')
        for x in (60,140):
            for k in range(4):
                d.line((x+k*6,137,x+k*6+3,136),'#74989e')
    elif style=='Card':
        for x in (70,154):
            d.line((x,7,x,52),'#e8b581',3)
            for j,c in enumerate(('#f6e2bd','#e89378','#ffe6ba','#efac8b')):
                d.pieslice((x-4,12+j*10,x+4,20+j*10),0,180,c,'#724a3e')
        for x in (58,166):
            d.arc((x-9,112,x+9,130),10,320,'#f4deb4',2)
    elif style=='Gift':
        for x in range(17,206,12):
            d.polygon([(x,5),(x+11,5),(x+5,13)],'#fff2bb' if (x//12)%2 else '#fd8669')
        for j,c in enumerate(('#da6650','#fff3cd','#348794')):
            d.line((18,150+j*3,206,150+j*3),c,2)
    else:
        for x in (77,142):
            d.rectangle((x,7,x+6,48),'#f7f0cf')
            d.line((x+2,8,x+2,47),'#d1d5b7')
            d.rectangle((x,32,x+6,34),'#61a6a2')
        for x in (93,111,129):
            d.polygon([(x,48),(x+12,48),(x-8,77),(x-18,77)],'#f5deb2')
