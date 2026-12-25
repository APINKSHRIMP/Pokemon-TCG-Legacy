"""Five stepped streets, the aquarium ledge and the summit."""
from pathlib import Path
from random import Random
from PIL import Image, ImageDraw
from room_kit import PROJECT, sign
from town_kit import Town, windows
import goldridge_art as a
import goldridge_town as g

# Left, right, back, front, stairs down to the next street.
LEVELS = [(624,2624,256,496,(1152,2192)),(400,2784,656,896,(816,1680,2464)),
          (272,2928,1056,1296,(1312,2240)),(160,2832,1456,1664,(672,1728,2576)),
          (352,2736,1824,2056,())]

# The houses of each street: (middle, foot, what stands there). See goldridge_town.house.
STREETS = [
    [(690,332,'workshop_green'),(1122,326,'hut'),(1240,330,'workshop_blue'),(1412,334,'rust3'),(1498,338,'cream4+'),
     (1584,334,'timber_house'),(1672,336,'slate3'),(1786,332,'crimson_house'),(1880,336,'sage4'),
     (2262,332,'honey3'),(2350,336,'cream4'),(2438,334,'stone_cottage'),(2536,336,'rust4')],
    [(470,736,'sage4'),(556,740,'cream5'),(642,736,'orange_shop'),(730,738,'slate4+'),(818,738,'honey5'),(906,732,'crimson_house'),(1000,738,'rose3'),
     (1270,742,'bakery'),(1358,746,'cream4'),(1444,748,'rust5'),(1530,748,'sage3+'),(1622,744,'timber_house'),
     (1898,738,'honey4'),(1984,736,'rose5'),(2072,738,'anchor_house'),
     (2320,744,'cream3+'),(2406,746,'slate5'),(2494,742,'purple_house'),(2582,744,'honey4'),(2668,744,'rust3+')],
    [(334,1118,'stone_cottage'),(424,1120,'rust4'),(510,1120,'cream5'),(596,1120,'honey3+'),(684,1118,'farmhouse'),
     (1290,1120,'timber_house'),(1376,1122,'rose4'),(1464,1118,'grocer'),(1552,1122,'slate4'),(1638,1122,'honey3'),
     (2116,1100,'sage3'),(2202,1102,'rust4'),(2290,1100,'crimson_house'),(2394,1104,'cream3+'),
     (2560,1130,'slate4'),(2646,1130,'honey5'),(2732,1128,'cottage_orange'),(2824,1130,'sage4')],
    [(1420,1518,'cream4+'),(1506,1520,'rust5'),(1592,1516,'timber_house'),(1678,1518,'honey4'),(1764,1518,'slate3+'),
     (1858,1530,'anchor_house'),(1948,1534,'rose4'),(2034,1534,'cream5'),(2122,1530,'bakery'),
     (2360,1536,'sage4'),(2446,1538,'honey3+'),(2534,1534,'crimson_house'),(2622,1536,'cream4'),(2712,1534,'workshop_green')],
    [(410,1894,'workshop_blue'),(496,1896,'cream4'),(582,1896,'honey5'),
     (1150,1894,'olive_house'),(1236,1896,'rust3+'),(1322,1896,'slate4'),(1410,1894,'stone_cottage'),
     (2096,1894,'purple_house'),(2184,1896,'cream3+'),(2272,1896,'honey4'),(2358,1896,'sage5'),(2446,1894,'orange_shop'),(2660,1896,'rust4')]]
# What lines the seaward side of each street, between the stairs.
FRONTS = [
    [('yard',660,900),('garden',930,1060),('garden',1250,1400),('cafe',1420,1560),('beds',1580,1770),('garden',1800,1980),('market',2290,2420),('garden',2440,2570)],
    [('garden',440,560),('wash',576,690),('plot',900,1080),('garden',1100,1250),('beds',1262,1380),('garden',1540,1600),('cafe',1846,1960),
     ('garden',1980,2160),('wash',2176,2290),('plot',2300,2390),('garden',2550,2720)],
    [('plot',310,470),('wash',490,600),('garden',620,800),('beds',820,950),('cafe',990,1200),('garden',1400,1560),('yard',1580,1730),('garden',1750,1900),
     ('beds',1930,2060),('garden',2070,2160),('market',2320,2530),('garden',2560,2720),('wash',2740,2860)],
    [('garden',210,370),('beds',440,600),('garden',750,900),('wash',920,1010),('garden',1080,1240),('plot',1260,1440),('market',1540,1660),
     ('garden',1810,1990),('cafe',2100,2220),('garden',2240,2400),('yard',2420,2520),('garden',2650,2780)],
    [('garden',400,590),('wash',690,800),('beds',820,940),('cafe',1010,1140),('garden',1170,1380),('garden',2380,2560),('beds',2580,2700)]]


def stops(t,points,spots):
    for name,pos in points.items():
        t.marker(name,*pos)
    for i,pos in enumerate(spots,1):
        t.marker('Spot_%d'%i,*pos)


def light(t,x,y):
    t.build(a.lamp(),x,y,depth=8,inset=1)
    t.light(x+5,y-24,1.6,.65)


def fence(t,l,r,y):
    d=ImageDraw.Draw(t.ground)
    for v in (y-14,y-5):
        d.rectangle((l,v,r,v+3),a.INK)
        d.line((l,v,r,v),a.EDGE)
    for x in range(l,r,24):
        a.joist(d,x,y-18,6,20)


def lift(t,x,y):
    d=ImageDraw.Draw(t.over)
    for u in (x-34,x+34):
        d.line((u,y-98,u+184,0),a.INK,4)
        d.line((u,y-98,u+184,0),'#909490')
    t.over.alpha_composite(a.gondola(),(x+43,y-218))
    im=a.cable_house()
    t.build(im,x,y,depth=60,glow=windows(im,t.rng))
    t.sign('CABLE CAR',x,y-66,(37,67,69,255))
    for u in (x-108,x+108):
        light(t,u,y+14)


def board(t,text,x,y,colour):
    """A shop's name in letters twice the usual size."""
    im=sign(text,colour)
    im=im.resize((im.width*2,im.height*2),Image.NEAREST)
    t.over.alpha_composite(im,(x-im.width//2,y))


def inn(t,x,y):
    """The Gold Pan: cream walls, red roofs and a pan as big as a door."""
    for i,floors in ((-1,4),(1,4),(0,5)):
        im=g.painted(1,floors,'cream')
        if i: g.shop_front(im,g.AWNINGS[0],3+i)
        t.build(im,x+84*i,y,depth=72,glow=windows(im,t.rng,.8,.1))
    d=ImageDraw.Draw(t.over)
    d.ellipse((x-24,y-150,x+24,y-102),'#a8682c',a.INK)
    d.ellipse((x-20,y-147,x+20,y-107),'#f0b83e',a.INK)
    d.ellipse((x-13,y-140,x+13,y-114),'#ffe07a','#c07a2b')
    d.arc((x-17,y-144,x+17,y-110),200,260,'#fff6d8',2)
    board(t,'THE GOLD PAN',x,y-74,(132,44,38,255))
    for u in (x-112,x+112):
        t.build(g.barrel(),u,y+12,depth=8)
    for u in (x-57,x+57):
        light(t,u,y+6)
    t.door('Goldridge_Inn',x,y-6,'below')


def assay_office(t,x,y):
    """The card shop: mint walls, gold awnings, two giant cards beside the name."""
    for i,floors in ((-1,3),(1,3),(0,4)):
        im=g.painted(0,floors,'mint')
        if i: g.shop_front(im,g.AWNINGS[2],8+i)
        t.build(im,x+84*i,y,depth=72,glow=windows(im,t.rng,.8,.1))
    d=ImageDraw.Draw(t.over)
    for u,c in ((x-84,'#4c86b0'),(x+84,'#c5483c')):
        d.rounded_rectangle((u-15,y-104,u+15,y-62),3,'#f0c850',a.INK)
        d.rectangle((u-11,y-98,u+11,y-83),c,a.INK)
        d.ellipse((u-6,y-96,u+6,y-85),a.CREAM,a.INK)
        for v in (y-78,y-73,y-68):
            d.line((u-10,v,u+10,v),'#8a5540')
    board(t,'ASSAY OFFICE',x,y-74,(46,92,92,255))
    for u in (x-57,x+57):
        light(t,u,y+6)
    t.door('Goldridge_Card_Shop',x,y-6,'below')


def harbour():
    t=Town('Goldridge_Harbour',200,150,73)
    t.spawn=(1568,1952)
    t.fill('deep',0,0,t.w,t.h)
    d=ImageDraw.Draw(t.ground)
    outcrops(t)
    rock=g.calm(a.crag(384,192,4))
    cobble=a.cobbles()
    # Carve out the connected walking surface before adding furniture.
    mask=Image.new('L',(t.w,t.h),255)
    m=ImageDraw.Draw(mask)
    for i,(l,r,b,f,stairs) in enumerate(LEVELS):
        top=b-160 if i else 0
        t.pave(rock,l,top,r,f)
        g.shade_rock(t,l,r,top,b)
        t.pave(cobble,l,b,r,f)
        m.rectangle((l+12,b+4,r-12,f-9),0)
        for edge in (l,r-12):
            d.rectangle((edge,b,edge+11,f),a.INK)
            for v in range(b,f,16):
                d.rectangle((edge+1,v,edge+10,v+14),'#d3af81')
        start=l
        for u in (*stairs,r+48):
            fence(t,start,u-48,f-4)
            start=u+48
        for u in (l+30,r-30):
            light(t,u,f-26)
        if i:
            for u in LEVELS[i-1][-1]:
                t.ground.alpha_composite(a.steps(96,176),(u-48,top-8))
                m.rectangle((u-40,top-24,u+40,b+20),0)
                for x in (u-62,u+62):
                    light(t,x,top-12)
        for edge in (l,r):
            for k in range(6):
                x=edge+(1 if edge==l else -1)*t.rng.randrange(6,155)
                t.build(a.pine(k),x,t.rng.randrange(top+80,b+16),solid=False)
    detail(t)
    # The pier has an open landward end and a fishing apron.
    for y in range(2032,2320,8):
        a.joist(d,1424,y,288,9)
    for x in (1430,1700):
        for y in range(2064,2310,48):
            d.ellipse((x-6,y-5,x+6,y+6),'#996a4b',a.INK)
    m.rectangle((1440,2024,1696,2303),0)
    t.block(mask,8)
    t.fishing.extend([('Fish_Down',1568,2296,248,48),('Fish_Down_2',2100,2034,520,44)])
    train=Path(PROJECT)/'Image_Assets/Map_Objects/Train'
    ship=Image.open(train/'Sea_Gallop.webp').convert('RGBA')
    t.boat(ship,1856,2270)
    t.extra['Boats/Moored'][2].alpha_composite(Image.open(train/'Sea_Gallop_Open_Lights.webp').convert('RGBA'),(1856-ship.width//2,2270-ship.height))
    # Abandoned workings above town.
    t.build(a.arch(154,142),984,342,depth=52)
    t.door('Goldridge_Mine',984,338,'below')
    t.sign('OLD MINE',984,264)
    t.ground.alpha_composite(a.track(660),(672,368))
    for x in (738,778,818,1220):
        t.build(a.ore_cart(x!=818),x,387,depth=10)
    for x in (892,1076):
        light(t,x,358)
    for x,base,what in STREETS[0]: g.house(t,x,base,what)
    lift(t,2100,340)
    # Upper street and seaward balcony.
    for x,base,what in STREETS[1]: g.house(t,x,base,what)
    # Nugget Street.
    for x,base,what in STREETS[2]: g.house(t,x,base,what)
    inn(t,1104,1136)
    assay_office(t,1944,1140)
    t.set('table_grey',2168,1154,depth=14)
    for x in (2144,2194):
        t.set('crate',x,1154,depth=10)
    # Train emerging from a rock cutting, with a brass exit gate.
    train_im=Image.open(train/'Train.webp').convert('RGBA')
    t.ground.alpha_composite(a.track(1060),(200,1486))
    t.build(train_im,742,1508,depth=55)
    t.build(a.arch(156,148),242,1516,depth=70)
    t.solid(180,1456,1100,54)
    for x in (676,764):
        a.joist(d,x,1514,10,42)
    t.sign('PORT SILVER',724,1490)
    t.door('Port_Silver_Station',724,1520,'below',(54,16))
    for x in (346,542,890,1166):
        light(t,x,1550)
    for x,base,what in STREETS[3]: g.house(t,x,base,what)
    # Fish market, sail lofts, promenade.
    for x,base,what in STREETS[4]: g.house(t,x,base,what)
    for i,x in enumerate((868,960,1052,1820,1912,2004)):
        t.set(('stall_blue','stall_red','stall_pink')[i%3],x,1918,depth=26)
        t.set('crate',x+34,1922,depth=10)
    for x in (780,1160,1416,1720,2108,2260):
        light(t,x,2008)
    for k,(level,plan) in enumerate(zip(LEVELS,FRONTS)): g.front(t,level[3],plan)
    g.waterfall(t,1744,1806,896,1070)
    g.basin(t,1732,1818,1056,1108)
    # Weathered patches, wildflowers and ore tubs at the terrace ends.
    for l,r,b,f,stairs in LEVELS:
        for x in (l+68,r-76):
            t.build(a.ore_cart(False),x,b+85,depth=9)
            for u in (-9,2,9):
                t.build(a.yucca(x+u),x+u,b+71,solid=False)
    stops(t,dict(Train_Arrival=(724,1580),Boat_Arrival=(1568,2192),Boat_Captain=(1664,2200),
        Welcome=(1568,1960),Cable_Arrival=(2100,406),Cable_Operator=(2160,366),
        Rocket_Stall=(2168,1154),Rocket_1=(2150,1126),Rocket_2=(2190,1126),
        Shop_Queue_1=(1976,1170),Shop_Queue_2=(2004,1180),Shop_Queue_3=(2028,1198),Shop_Queue_4=(2054,1218),
        View_Player=(1440,864),View_Olly=(1408,864),View_Ellie=(1472,864),View_Alexander=(1504,864),
        Fishing_Olly=(1496,2280)),[(848,412),(1320,384),(1760,408),(2336,364),
        (620,806),(1040,788),(1584,820),(2130,786),(2610,808),
        (480,1210),(938,1178),(1514,1200),(1770,1168),(2360,1214),(2640,1192),
        (410,1576),(1040,1556),(1510,1598),(2050,1594),(2470,1552),
        (650,1970),(988,1958),(1824,1960),(2432,1968)])
    return t


MAPS={'Goldridge_Harbour':harbour}


def outcrops(t):
    """Broken scree below each sea wall, dark pines rooted on the ledges."""
    rng=Random(109)
    for i,(l,r,b,f,_) in enumerate(LEVELS):
        for x,side in ((l,-1),(r,1)):
            for k in range(12):
                y=b-140+k*31
                w=rng.randint(3,10)*16
                u=x-w if side<0 else x
                t.pave(g.calm(a.crag(128,96,k%3)),u,y,u+w,y+64)
                if k%3:
                    t.build(a.pine(k%5),u+w//2,y+34,solid=False)
    for x in range(680,2580,40):
        y=rng.randrange(16,136)
        t.build(a.pine(rng.randrange(6)),x,y,solid=False)


def detail(t):
    d=ImageDraw.Draw(t.ground)
    rng=Random(77)
    # Old white quartz seams and drainage vines break up the rock bands.
    for _,(l,r,b,f,stairs) in enumerate(LEVELS):
        for x in range(l+40,r-40,126):
            if any(abs(x-u)<106 for u in stairs): continue
            for _ in range(rng.randint(2,6)):
                u=x+rng.randrange(-21,22)
                v=f+rng.randint(15,58)
                if f>2000: continue
                d.line((u,f,u+4,v),'#3e5c41',2)
                for y in range(f+5,v,5):
                    j=rng.choice((-4,4))
                    d.ellipse((u+j,y,u+j+5,y+3),rng.choice(('#627a40','#73934f','#96a452')))
        for _ in range(55):
            x,y=rng.randrange(l+20,r-40),rng.randrange(b+8,f-16)
            for j in range(6):
                u,v=x+rng.randrange(19),y+rng.randrange(9)
                d.line((u,v,u+3,v-1),rng.choice(('#7e6b65','#dcb87e','#916c4a')))
    # Covered ore bridge across a cleft on the upper street.
    g.waterfall(t,1744,1806,496,660)
    for y in range(505,656,14):
        d.line((1712,y,1733,y+10,1736,y+14),'#61536a',8)
        d.line((1819,y,1792,y+6,1788,y+14),'#695667',9)
    for x in range(1700,1830,10):
        a.joist(d,x,656,11,235)
    for y in (658,884):
        a.joist(d,1694,y,148,8)
    for x in (1704,1828):
        light(t,x,884)
    # Slate paths to the pier and a brass compass set into the square.
    for rad,c in ((80,a.INK),(76,a.EDGE),(72,'#66565c'),(67,a.COPPER),(58,'#5c9285')):
        d.ellipse((1568-rad,1940-rad,1568+rad,1940+rad),c)
    for dx,dy in ((0,1),(1,0),(0,-1),(-1,0)):
        tip=(1568+dx*71,1940+dy*71)
        for side,c in ((1,a.CREAM),(-1,'#c68a42')):
            d.polygon([(1568,1940),tip,(1568+14*(dx+dy*side),1940+14*(dy-dx*side))],c,a.INK)
    d.ellipse((1559,1931,1577,1949),a.EDGE,a.INK)
    for x,y in ((1320,1898),(2120,1898),(1580,380),(2578,1534),(857,1154)):
        t.build(a.pine(4),x+32,y-10,depth=12)
        t.build(a.yucca(x),x+10,y,depth=6)
    # The fish arcade is built into the cliff under three skylights.
    for x in (860,1812):
        for u in range(x-40,x+224,88):
            d.rectangle((u,1778,u+87,1878),'#523443',a.INK)
            for v in range(u+8,u+84,20):
                a.sash(d,v,1808,14,44)
            a.gable(d,u+44,1740,44,60,0)
            a.joist(d,u,1800,6,86)
    for x in (772,1120,1724,2076):
        t.set('crates_brown',x,1908,depth=12)
    # Lifeboats lying off the beach.
    from town_kit import prop
    for x,y,name in ((420,2210,'yacht_blue'),(692,2172,'yacht_left'),(2456,2226,'yacht_up')):
        t.boat(prop(name),x,y)


def cloudbank(width=1024,height=256,seed=17):
    im,d=a.canvas(width,height)
    r=Random(seed)
    for y in range(40,height+80,60):
        for x in range(0,width,64):
            v=y+r.randrange(-26,26)
            w=r.randrange(42,100)
            for shift in (-width,0,width):
                u=x+shift
                for dy,c in ((25,'#91a8ca'),(14,'#c2d7e9'),(0,'#f7fafa')):
                    d.ellipse((u-w,v-w//2+dy,u+w,v+w//2+dy),c)
                d.arc((u-w+4,v-w//2+8,u+w-4,v+w//2+3),8,138,'#e1eaf5',5)
    return im


def glasshouse(arena=False):
    w,h=(420,300) if arena else (260,460)
    im,d=a.canvas(w,h)
    if arena:
        for i,c in ((0,a.INK),(4,'#7196b0'),(12,'#f2ffff'),(22,'#427383'),(26,'#7ec7cc')):
            d.ellipse((i,i,w-1-i,340-i),c)
        for x in range(45,210,35):
            d.arc((x,24,w-x,306),180,360,'#d8ecec',4)
        d.rectangle((0,159,419,299),'#f8faf8',a.INK)
        for x in range(8,416,27):
            d.rectangle((x,163,x+22,294),'#5c7894',a.INK)
            d.rectangle((x+1,168,x+20,258),'#91c6d9')
            d.line((x+2,195,x+19,173),'#ddf8fb',3)
        d.rectangle((0,192,419,200),'#148490',a.INK)
        d.rectangle((133,143,287,298),'#dae8eb',a.INK)
        d.ellipse((172,153,248,229),'#246578',a.INK)
        for u in range(185,238,8):
            d.rectangle((u,175,u+u%5+2,207),'#c9fbf0')
    else:
        d.rectangle((9,30,250,459),'#dce5e4',a.INK)
        d.rectangle((30,12,225,30),'#879eab',a.INK)
        for x in (44,69,145,169,193):
            d.rectangle((x,7,x+19,23),'#e8f5f7',a.INK)
            d.ellipse((x+2,8,x+16,21),'#7897a3',a.INK)
        for y in range(38,447,30):
            for x in range(16,236,22):
                d.rectangle((x,y,x+20,y+23),'#56849f',a.INK)
                d.rectangle((x+1,y+2,x+18,y+20),'#a5d1e1')
                d.line((x+1,y+14,x+14,y+1),'#d5edee',2)
            d.line((10,y+25,247,y+25),'#ffffff',3)
        for x in (0,80,162,244):
            d.rectangle((x,30,x+15,459),'#edf2eb','#49596d')
            d.line((x+12,33,x+12,455),'#a4bbc7',3)
        d.rectangle((0,338,259,348),'#168593',a.INK)
        d.rectangle((77,0,182,96),'#f7ffff',a.INK)
        d.polygon([(102,24),(160,24),(149,37),(120,37),(155,65),(146,78),(98,78),(110,64),(134,64),(99,36)],'#148895')
    x=w//2
    d.rectangle((x-56,h-56,x+56,h-1),'#38546b',a.INK)
    for u in (x-20,x):
        a.sash(d,u,h-29,19,26)
    d.rectangle((x-63,h-60,x+63,h-54),'#14959b',a.INK)
    return im


def ridge():
    t=Town('Goldridge_Ridge',150,100,195)
    t.spawn=(1184,1024)
    t.ground.paste('#97bada',(0,0,t.w,t.h))
    for y in range(-88,t.h,235):
        strip=cloudbank(1024,256,y)
        for x in range(0,t.w,1024):
            t.ground.alpha_composite(strip,(x,y))
    mask=Image.new('L',(t.w,t.h))
    m=ImageDraw.Draw(mask)
    outline=[(160,784),(256,416),(592,340),(840,418),(1160,360),(1490,498),(1890,352),(2180,568),(2250,914),(2098,1190),(1790,1234),(1580,1380),(1210,1302),(864,1380),(456,1296),(346,1050)]
    m.polygon(outline,255)
    from PIL import ImageFilter,ImageChops
    wall=t.pattern(a.crag(256,160,22),t.w,t.h)
    t.ground.paste(wall,(0,0),ImageChops.offset(mask,0,108))
    t.ground.paste('#c6d5be',(0,0,t.w,t.h),mask)
    d=ImageDraw.Draw(t.ground)
    d.line(outline+[outline[0]],'#f5faf4',14)
    t.block(ImageChops.invert(mask.filter(ImageFilter.MinFilter(21))),8)
    r=t.rng
    for _ in range(1800):
        x,y=r.randrange(t.w),r.randrange(t.h)
        if mask.getpixel((x,y)):
            for i in range(3):
                u=x+i*3
                d.line((u,y,u+3,y-4),r.choice(('#91b396','#e9f2d9','#a3b79d')))
    for x,y in ((504,490),(386,850),(790,1150),(1770,1060),(1480,606),(991,566),(1590,1270),(1990,530)):
        for i in range(22):
            u,v=x+r.randrange(-94,94),y+r.randrange(-40,40)
            d.ellipse((u-28,v-12,u+28,v+12),'#f5f8ff')
    stone=a.cobbles().convert('L').point(lambda z:min(247,z+57)).convert('RGBA')
    plaza=Image.new('L',mask.size)
    p=ImageDraw.Draw(plaza)
    p.rounded_rectangle((530,732,1790,1036),88,255)
    p.ellipse((928,591,1456,1120),255)
    for path in ([(366,765),(558,942),(934,940),(1160,1166),(1160,1274)],
                 [(1772,894),(1960,894),(2050,774),(2050,652)],[(1590,939),(1732,1146),(1884,1146)]):
        p.line(path,255,74,joint='curve')
    t.pave(stone,0,0,t.w,t.h,plaza)
    d.arc((940,602,1444,1108),0,360,'#458f96',7)
    for x,y,is_arena in ((714,820,False),(1664,818,True)):
        im=glasshouse(is_arena)
        t.build(im,x,y,depth=86,glow=windows(im,t.rng,.48,.04))
        t.sign('ARENA' if is_arena else 'SILPH CO',x,y-50,(28,82,99,255),over=False)
        t.door('Goldridge_Arena' if is_arena else 'Goldridge_Silph_Lobby',x,y-6,'below')
        for dx in (-80,80):
            light(t,x+dx,y+36)
    lift(t,374,736)
    for x,y,n in ((318,590,6),(512,1052,9),(800,1250,4),(1536,1190,6),(1940,995,5),(1070,515,4),(1860,595,4)):
        for i in range(n):
            u=x+r.randint(-40,54)
            v=y+r.randint(-45,38)
            t.build(a.pine(i),u,v,depth=10)
    for x,y in ((614,1024),(918,1080),(1366,1052),(1570,1018),(1898,842),(1906,680)):
        d.rounded_rectangle((x-54,y-24,x+54,y+24),16,'#758b9a',a.INK)
        d.rounded_rectangle((x-50,y-20,x+50,y+18),12,'#769879')
        for dx in (-36,0,36):
            t.build(a.yucca(x+dx),x+dx,y+6,depth=9)
    for x in (1010,1372):
        for y in (716,838,998):
            t.set('banner_b',x,y,depth=8)
            t.light(x,y-18)
    for y in range(694,804,8):
        a.joist(d,1080,y,224,9)
    d.rectangle((1078,682,1304,708),'#25455b',a.INK)
    t.sign('E-CARD LAUNCH',1192,687,over=False)
    t.solid(1078,683,226,24)
    t.ground.alpha_composite(a.steps(92,24),(1146,804))
    for x in (1100,1284):
        light(t,x,808)
    for x in (1098,1290):
        for y in (916,964):
            t.set('bench',x,y,depth=9)
    fence(t,910,1376,1292)
    for x in (1024,1312):
        a.joist(d,x,1246,6,32)
        d.line((x-9,1244,x+14,1236),a.INK,10)
        d.line((x-9,1242,x+14,1234),a.EDGE,4)
        t.solid(x-4,1262,12,12)
    t.set('table_grey',1800,1152,depth=12)
    t.build(a.cottage(2),696,1180,depth=52)
    t.sign('WEATHER',696,1138,over=False)
    d.line((742,1170,742,1060),a.INK,3)
    d.polygon([(742,1062),(783,1072),(780,1080),(742,1076)],'#da6238',a.INK)
    for x,y,h in ((1954,714,70),(2024,640,89),(2092,706,60),(2132,796,48)):
        ob,pen=a.canvas(42,h)
        pen.polygon([(2,h-1),(8,7),(30,0),(40,h-1)],'#74828a',a.INK)
        pen.polygon([(9,7),(30,1),(26,h-2),(4,h-2)],'#a8b6b3')
        pen.line((15,27,25,22,20,38,12,32),'#546575',2)
        t.build(ob,x,y,depth=18)
    stops(t,dict(Cable_Arrival=(390,810),Cable_Operator=(440,766),Lookout_Player=(1152,1254),
        Lookout_Olly=(1116,1254),Lookout_Ellie=(1188,1254),Lookout_Alexander=(1224,1254),
        Giovanni=(1758,1140),Silver=(1842,1140),Card_Table=(1800,1140)),
        [(326,894),(486,790),(620,911),(760,962),(924,880),(1062,754),(1190,886),(1326,844),
         (1470,936),(1600,875),(1750,976),(1910,872),(2060,762),(1950,1110),(1420,1152),
         (1020,1186),(740,1214),(606,1100)])
    return t


MAPS['Goldridge_Ridge']=ridge


def mine():
    from PIL import ImageChops, ImageFilter
    t=Town('Goldridge_Mine',75,50,125)
    t.spawn=(220,716)
    t.ground.paste('#221e33',(0,0,t.w,t.h))
    mask=Image.new('L',(t.w,t.h))
    m=ImageDraw.Draw(mask)
    for box in ((100,480,500,708),(332,118,660,382),(715,352,1104,650),(811,96,1126,521)):
        m.rounded_rectangle(box,70,255)
    for path in ([(220,785),(220,552),(442,552),(442,278)],[(562,226),(770,226),(770,508),(942,508)],
                 [(440,610),(828,610)],[(230,518),(230,311),(368,311)]):
        m.line(path,255,98,joint='curve')
    rim=mask.filter(ImageFilter.MaxFilter(29))
    for off in (72,48,24,0):
        t.ground.paste(t.pattern(a.crag(256,128,28),1200,800),(0,0),ImageChops.offset(rim,0,-off))
    floor=a.cobbles(45).convert('L').point(lambda z:round(z*.45)).convert('RGBA')
    t.pave(floor,0,0,1200,800,mask)
    t.block(ImageChops.invert(mask),8)
    d=ImageDraw.Draw(t.ground)
    for _ in range(760):
        x,y=t.rng.randrange(1200),t.rng.randrange(800)
        if not mask.getpixel((x,y)): continue
        for j in range(4):
            u=x+t.rng.randint(-7,7)
            v=y+t.rng.randint(-6,6)
            d.ellipse((u,v,u+t.rng.randint(2,5),v+2),t.rng.choice(('#65565b','#3b394a','#594947')))
    for x,y in ((140,646),(476,343),(625,159),(969,551),(1080,381)):
        t.set('crates_brown',x,y,depth=12)
        t.set('crate_tall',x+20,y+9,depth=10)
    for x,y,w in ((207,580,250),(420,606,418),(560,224,208)):
        t.ground.alpha_composite(a.track(w),(x,y-11))
    for x,y,h in ((220,581,188),(445,232,348),(762,224,297)):
        t.ground.alpha_composite(a.track(h).transpose(Image.Transpose.ROTATE_90),(x-11,y))
    for x,y in ((220,698),(230,438),(440,454),(770,352),(957,351)):
        for u in (x-45,x+45):
            a.joist(d,u-5,y-60,11,64)
            t.solid(u-5,y-5,11,9)
        a.joist(ImageDraw.Draw(t.over),x-57,y-66,114,12)
        light(t,x-37,y+4)
    for x,y in ((306,591),(352,591),(606,618),(654,618),(704,618),(664,236)):
        t.build(a.ore_cart(x%3!=0),x,y,depth=10)
    for x,y in ((146,534),(576,310),(498,188),(840,480),(1040,543)):
        light(t,x,y)
        for u in (-34,30):
            t.set('crate',x+u,y+4,depth=10)
    for x,y in ((484,125),(516,132),(553,128),(385,166),(836,380),(274,508),(976,610)):
        for _ in range(8):
            u=x+t.rng.randint(-20,20)
            h=t.rng.randint(16,49)
            d.polygon([(u-7,y),(u-8,y-h+12),(u,y-h),(u+6,y-h+8),(u+7,y)],'#3993ad',a.INK)
            d.polygon([(u-6,y-2),(u-6,y-h+11),(u,y-h+3),(u+2,y-2)],'#9ff7eb')
            d.line((u,y-h+4,u+4,y-h+10),'#ffffff',2)
        t.light(x,y,1.25,.54)
    from map_silver_city import pond
    pond(t,968,203,132,89)
    t.fishing.append(('Fish_Up',960,298,164,24))
    for x in (919,986):
        d.ellipse((x-14,292,x+14,301),outline='#a3def1')
    d.line((1090,412,974,445,932,486,910,548,849,580,841,643),'#385464',43,joint='curve')
    d.line((1090,412,974,445,932,486,910,548,849,580,841,643),'#579ab2',32,joint='curve')
    for v in range(0,175,8):
        x=1090-v
        y=412+v//3
        d.line((x,y,x+6,y+1),'#91cfce',2)
    for v in range(511,552,7):
        a.joist(d,880,v,92,8)
    for x,y in ((1010,436),(947,465),(892,558),(856,588)):
        t.solid(x-22,y-13,44,27)
        d.ellipse((x-8,y-4,x+8,y+4),'#f4b843',a.INK)
    t.solid(0,786,1200,14)
    t.door('Goldridge_Harbour',220,772,'above',(96,18))
    stops(t,dict(Old_Miner=(366,523),Pan_Player=(855,490),Pan_Olly=(888,490),Pan_Ellie=(821,490),
        Crystal_Wall=(517,165),Lake_Shore=(968,316)),[(210,602),(302,652),(232,364),(402,258),(601,203),
        (742,260),(851,420),(1010,490),(774,578)])
    return t


MAPS['Goldridge_Mine']=mine
