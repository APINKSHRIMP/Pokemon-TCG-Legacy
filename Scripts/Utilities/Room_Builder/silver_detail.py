from PIL import Image, ImageDraw
from random import Random
from math import sin

def masonry(i, row):
    rng = Random(i * 81 + row)
    palettes = [
        [(177,158,139),(182,162,146),(168,171,153),(175,156,135),(188,166,143),(163,168,172)],
        [(157,142,136),(204,190,165),(146,167,174),(190,187,172),(145,153,174),(118,130,145)],
        [(130,133,142),(156,156,153),(183,141,114),(183,159,147),(156,128,109),(142,139,154)]]
    base = palettes[row][i]
    w,h = [(16,8),(24,16),(12,6),(16,16),(32,8),(24,12)][(i+row*2)%6]
    im = Image.new('RGBA',(96,96))
    d = ImageDraw.Draw(im)
    def shade(n):
        return tuple(x+n for x in base)
    for y in range(0,96,h):
        for x in range(-w+(y//h%2)*w//2,96,w):
            v = rng.randint(-6,6)
            d.rectangle((x,y,x+w-1,y+h-1),shade(v-17))
            d.rectangle((x+1,y+1,x+w-1,y+h-1),shade(v))
            d.line((x+2,y+1,x+w-2,y+1),shade(v+11))
            for _ in range(w*h//17):
                d.point((x+rng.randrange(w),y+rng.randrange(h)),shade(rng.choice([-10,10])))
    return im

def kerbs(t,cols,rows):
    d = ImageDraw.Draw(t.ground)
    r = Random(2718)
    for a,b in cols:
        for p,q in rows:
            for x in range(a+16,b-16,16):
                for y in (p,q-4):
                    d.line((x,y,x,y+3),'#555b68')
            for x in range(a+52,b-28,139):
                y=q-11
                d.rectangle((x,y,x+16,y+5),'#575969')
                for k in range(1,16,3):
                    d.line((x+k,y+1,x+k,y+4),'#999e9a')
                for k in range(7):
                    u,v=x+r.randrange(-10,24),y-r.randrange(2,12)
                    d.line((u,v,u+2,v-1),r.choice(['#9b7243','#c89749','#81884d']))
            for _ in range(7):
                x,y=r.randrange(a+18,b-48),r.randrange(p+22,q-25)
                for k in range(6):
                    u,v=x+r.randrange(1,5),y+r.randrange(-3,4)
                    d.line((x,y,u,v),'#77767a')
                    x,y=u,v
            for x in range(a+65,b-55,112):
                y=q+12
                if 1970<x<2110: continue
                d.ellipse((x-14,y-2,x+14,y+3),'#484f5e')
                d.ellipse((x-7,y-3,x+18,y+1),'#657583')
                d.line((x+1,y-2,x+10,y-2),'#9eaeb7')
    for x in [811,1467,2571,3227]:
        for y in [700,902,1186,1410]:
            d.ellipse((x,y,x+16,y+11),'#393f50',outline='#848892')
            for j in range(3,10,3):
                d.line((x+3,y+j,x+13,y+j),'#666c71')

def frontage(t,name,x,y,width):
    d=ImageDraw.Draw(t.ground)
    w=width//2
    d.rounded_rectangle((x-w+4,y-12,x+w+7,y+5),5,'#74707a')
    d.rectangle((x-w+3,y-7,x+w-3,y+2),'#555560')
    if name in ['mart','hotel','bakery','restaurant','cafe','gift_shop','food_hall','grocer','flats']:
        for k in [-1,1]:
            u=x+k*(w-6)
            d.ellipse((u-11,y+1,u+10,y+7),'#71676a')
            d.rectangle((u-10,y-4,u+9,y+3),'#765048',outline='#543e42')
            d.line((u-9,y-2,u+8,y-2),'#c38d60')
            for j in range(-8,9,4):
                d.ellipse((u+j-3,y-10,u+j+2,y-4),'#396451')
                d.ellipse((u+j-2,y-11,u+j+1,y-8),'#80a347')
                d.point((u+j,y-9),'#fff0ad' if j%8 else '#f36e72')
        d.rectangle((x-14,y+1,x+14,y+7),'#503e4a')
        d.rectangle((x-13,y+2,x+13,y+6),'#9d4e45',outline='#d9ab74')

def quay(t):
    d=ImageDraw.Draw(t.ground)
    r=Random(725)
    for x in range(398,2270,112):
        y=r.randrange(1775,1890)
        for _ in range(14):
            u,v=x+r.randrange(-21,20),y+r.randrange(-8,9)
            d.ellipse((u,v,u+r.randrange(2,14),v+r.randrange(1,5)),r.choice(['#83858b','#888888','#797d86']))
        for j in range(0,36,4):
            d.line((x+j,1957,x+j+5,1963),'#635e57',2)
    for x in range(1032,2236,16):
        d.line((x,1905,x-2,1926),'#736354',4)
    for y in [1908,1922]:
        d.line((1030,y,2232,y),'#525767',4)
        d.line((1030,y-1,2232,y-1),'#c2c5bc')
    for x in range(370,2280,47):
        for y in [1871,1889]:
            d.line((x,y,x+24,y),'#999999',2)
            d.line((x+7,y+1,x+27,y+1),'#878c92')

def tide(t):
    d=ImageDraw.Draw(t.ground)
    r=Random(710)
    for x in range(2420,3735,4):
        h=int(8+6*sin(x*.055)+6*sin(x*.021)+r.randrange(6))
        for k in range(h):
            d.line((x,1981+k,x+3,1981+k),r.choice(['#595c68','#706d70','#827a77']))
        if h>10:
            d.line((x,1981+h,x+3,1981+h),'#b6dfda')
        if r.randrange(7)==0:
            for j in range(6):
                d.line((x+j,1978,x+j+r.randrange(-5,4),1978-r.randrange(2,9)),r.choice(['#586447','#717949','#455945']))
    for x in [476,676,900,1220,1420,1670,1910]:
        for k in [-1,1]:
            u=x+k*64
            d.ellipse((u-5,1970,u+5,1976),'#323547')
            d.rectangle((u-3,1966,u+3,1973),'#4c4751')
            d.ellipse((u-4,1965,u+4,1969),'#b99054')
            d.line((u,1968,u-k*8,2006,x+k*31,2054),'#463d42',3)
            d.line((u,1968,u-k*8,2006,x+k*31,2054),'#ddb67a')

def overhead(t):
    """Cables above alleys, hotel glass and laundry over the yard."""
    d=ImageDraw.Draw(t.over)
    for x,y,w,kind in [(477,808,106,'laundry'),(625,818,78,'laundry'),(1030,812,94,'glass'),
                       (1248,828,68,'glass'),(1626,824,81,'flags'),(2356,808,69,'glass'),
                       (1764,1316,91,'flags'),(2324,1315,108,'flags'),(2772,1297,52,'lights'),
                       (2921,1308,64,'lights'),(3032,1319,76,'lights')]:
        if kind=='glass':
            d.rectangle((x,y,x+w,y+22),'#455367')
            for u in range(x+2,x+w-8,9):
                d.rectangle((u,y+2,u+6,y+18),'#84adb9')
                d.line((u,y+9,u+6,y+2),'#d9eeed',2)
                d.line((u,y+16,u+6,y+9),'#b5d9e0')
            d.line((x,y+20,x+w,y+20),'#d2ac78')
            continue
        def sag(k):
            return y+round(sin(k/w*3.14159)*10)
        d.line([(x+k,sag(k)) for k in range(w+1)],'#40394c')
        for i,k in enumerate(range(6,w-5,17 if kind=='laundry' else 10)):
            u,v=x+k,sag(k)
            col=['#e05e50','#ffdf9f','#69bbbd','#f6efda','#496ca1'][(i+x)%5]
            if kind=='laundry':
                d.rectangle((u-5,v,u+5,v+14),'#574864')
                d.rectangle((u-4,v+1,u+4,v+13),col)
                d.line((u-2,v+3,u-2,v+12),'#ffffff')
                if i%2:
                    d.rectangle((u-7,v+1,u+7,v+5),col)
                d.line((u-3,v-1,u-3,v+1),'#bf874f')
            elif kind=='flags':
                d.polygon([(u-4,v),(u+4,v),(u,v+9)],col)
            else:
                d.ellipse((u-3,v,u+3,v+7),'#563b48')
                d.ellipse((u-2,v+1,u+2,v+6),'#ffab64')
                d.line((u,v+2,u,v+4),'#fff5aa')
    chalk=ImageDraw.Draw(t.ground)
    for j in range(6):
        u,v=707,714+j*11
        for offset in ([-6,6] if j in [1,3] else [0]):
            chalk.rectangle((u+offset,v,u+offset+11,v+11),outline='#f6dfca')
    chalk.ellipse((719,730,722,732),'#54526a')
