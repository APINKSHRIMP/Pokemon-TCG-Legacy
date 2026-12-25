"""The glass conservatory, its six exhibits and the underwater causeway."""
from PIL import Image, ImageDraw, ImageChops
from random import Random
from room_kit import Room, sign, on_top
from town_kit import Town, windows
from room_props import P
from map_goldridge import lift, stops, light, fence
from rooms_goldridge import fixture, shell
from map_silver_city import pond
import goldridge_art as a
import goldridge_town as g

IVORY='#f8f5d9'
BRONZE='#8a805e'
DEEP='#203957'


def dome(d,x,y,r):
    for i,c in ((0,DEEP),(5,IVORY),(9,'#366b80'),(14,'#64b6bb'),(22,'#91dbd6')):
        d.pieslice((x-r+i,y-r+i,x+r-i,y+r-i),180,360,c)
    for u in range(26,r-3,27):
        for n,c in ((2,DEEP),(0,IVORY)):
            d.arc((x-u+n,y-r+7,x+u+n,y+r-7),180,360,c,3)
    for n,c in ((0,DEEP),(-2,IVORY)):
        d.arc((x-r+8,y-r+35+n,x+r-8,y+r+4+n),196,344,c,3)
    d.line((x,y-r-26,x,y),IVORY,4)
    d.ellipse((x-6,y-r-30,x+6,y-r-18),a.EDGE,DEEP)
    d.rectangle((x-r,y-6,x+r,y+6),IVORY,DEEP)
    d.line((x-r,y+2,x+r,y+2),BRONZE,2)


def palace():
    im,d=a.canvas(560,420)
    for x,r,y in ((280,160,196),(96,94,264),(464,94,264)):
        dome(d,x,y,r)
        d.rectangle((x-r,y+7,x+r,419),'#346879',DEEP)
        for u in range(x-r+7,x+r-28,32):
            d.rounded_rectangle((u,y+17,u+26,408),12,IVORY,DEEP)
            d.rounded_rectangle((u+3,y+22,u+23,402),10,'#8ad1da',DEEP)
            for v in range(y+46,402,32):
                d.line((u+2,v,u+24,v),IVORY,3)
                d.line((u+6,v-5,u+19,v-19),'#d7f3eb',2)
            d.line((u+13,y+20,u+13,401),IVORY,2)
        for u in (x-r,x+r-11):
            d.rectangle((u,y+4,u+11,418),IVORY,BRONZE)
            d.line((u+4,y+5,u+4,418),'#c4c9ae',3)
    for y in (318,392,411):
        d.rectangle((0,y,559,y+8),IVORY,DEEP)
        d.line((0,y+5,559,y+5),BRONZE,2)
    for x in (186,356):
        d.rectangle((x,238,x+17,416),IVORY,BRONZE)
        for y in (240,311,393):
            d.rectangle((x-4,y,x+21,y+10),IVORY,DEEP)
    d.polygon([(177,266),(280,211),(383,266)],IVORY,DEEP)
    d.polygon([(200,259),(280,220),(360,259)],'#387882',BRONZE)
    d.ellipse((260,222,300,262),IVORY,DEEP)
    for k in range(-3,4):
        d.line((280,254,280+5*k,231+abs(k)*3),a.COPPER,3)
    d.rounded_rectangle((214,288,346,430),52,IVORY,DEEP,3)
    d.rounded_rectangle((226,299,334,438),42,DEEP,BRONZE,3)
    for u in (244,260,280,300):
        a.sash(d,u,380,16,32)
    im.alpha_composite(a.steps(102,8),(229,412))
    return im


def cliff():
    t=Town('Goldridge_Cliff',125,75,210)
    t.spawn=(1000,886)
    t.fill('deep',0,0,t.w,t.h)
    d=ImageDraw.Draw(t.ground)
    rock=g.calm(a.crag(320,144,212))
    for l,r,h in ((224,1824,1050),(138,1904,882),(54,1960,684),(410,1570,1114)):
        t.pave(rock,l,0,r,h)
    mask=Image.new('L',t.ground.size)
    m=ImageDraw.Draw(mask)
    m.rounded_rectangle((248,506,1776,940),80,255)
    m.rounded_rectangle((454,778,1484,1000),58,255)
    stone=a.cobbles(42).convert('L').point(lambda v:round(v*.83)).convert('RGBA')
    from PIL import ImageOps
    stone=ImageOps.colorize(stone.convert('L'),'#244961','#c2d0c6').convert('RGBA')
    t.pave(stone,0,0,2000,1200,mask)
    t.block(ImageChops.invert(mask),8)
    r=t.rng
    for x in range(86,1920,22):
        if 1314<x<1520: continue
        for i in range(r.randint(1,4)):
            y=r.choice((110,212,342,455))+r.randint(-34,48)
            t.build(a.pine(i),x,y,solid=False)
    for x in range(100,1870,64):
        if 1300<x<1520: continue
        for u in range(x,x+32,6):
            y=r.choice((140,300,410))
            for v in range(y,y+r.randint(16,80),6):
                d.ellipse((u,v,u+7,v+8),r.choice(('#316b56','#64a867','#529b5d')),a.INK)
    for x in range(1360,1486,3):
        y=r.randrange(0,35)
        d.line((x,y-35,x-12,596),r.choice(('#64bdcc','#8ce4e4','#4789ab','#c8f2ea')),5)
        for i in range(4):
            v=r.randrange(540)
            d.line((x-v//48,v,x-v//48,v+30),IVORY)
    pond(t,1422,612,132,75)
    for k in range(96):
        x,y=r.randrange(1334,1498),r.randrange(555,616)
        d.arc((x,y,x+24,y+9),160,354,'#dcffff',2)
    for x,y,w,h in ((544,668,110,58),(1520,808,96,46),(637,854,78,45)):
        pond(t,x,y,w,h)
        fence(t,x-w,x+w,y+h+18)
        t.solid(x-w,y+h+10,w*2,10)
        for u in (x-w,x+w):
            t.build(a.yucca(u),u,y+h+25,depth=8)
    lift(t,356,650)
    im=palace()
    t.build(im,1000,716,depth=112,glow=windows(im,t.rng,.8,.1))
    t.sign('GOLDRIDGE AQUARIUM',1000,631,(32,90,94,255),over=False)
    t.door('Goldridge_Aquarium',1000,710,'below',(48,14))
    for x in (767,880,1120,1233):
        t.light(x,653,1.9,.55)
    for x in range(894,1106,12):
        for y in range(720,972,16):
            if abs(x-1000)<24 or (x+y)%5==0:
                d.line((x,y,x+8,y),'#a8c6c0',2)
    for x in (752,868,1132,1248):
        light(t,x,754)
        t.set('bench',x,794,depth=10)
    for x in (812,1188):
        t.set('stall_blue',x,752,depth=21)
    van,v=a.canvas(94,65)
    v.rounded_rectangle((1,10,92,57),7,'#ffedc9',DEEP)
    v.rectangle((5,19,60,44),'#63bac8',DEEP)
    v.rectangle((69,17,89,37),'#5685a8',DEEP)
    for x in range(6,62,8):
        v.rectangle((x,15,x+7,26),'#ea8684' if x%16==6 else IVORY)
    for x in (16,74):
        v.ellipse((x-8,47,x+8,63),DEEP)
        v.ellipse((x-4,51,x+4,59),BRONZE)
    for x,c in ((22,'#d48e72'),(34,'#e888ad'),(46,IVORY)):
        v.ellipse((x-6,0,x+6,12),c,DEEP)
    t.build(van,1660,708,depth=23)
    t.sign('ICES',1660,675,over=True)
    fence(t,510,1430,988)
    g.garden(t,572,768,988,4)
    g.garden(t,1232,1370,988,9)
    g.beds(t,796,900,984,3)
    g.beds(t,1092,1200,984,6)
    g.garden(t,470,560,800,2)
    g.garden(t,1690,1770,934,5)
    g.cafe(t,1636,1770,784,1)
    for x in (926,1074):
        for y in (806,880,950):
            t.set('banner_fish',x,y,depth=8)
            t.light(x,y-18)
    for x,y in ((324,866),(405,894),(717,932),(1300,945),(1630,922),(1728,840),(1616,590)):
        t.build(a.pine(x%5),x,y,depth=10)
        t.build(a.yucca(y),x+28,y+6,depth=7)
    for x in (550,790,1210,1390):
        light(t,x,965)
    stops(t,dict(Cable_Arrival=(356,734),Cable_Operator=(410,684),Ticket_Seller=(822,770),Ice_Cream=(1660,728)),
        [(390,795),(624,560),(692,756),(808,875),(1036,825),(1234,864),(1340,728),(1604,624),(1660,826)])
    return t


def tank(d,x,y,w,h):
    d.rectangle((x-w//2-7,y-h//2-7,x+w//2+6,y+h//2+6),'#21314b',IVORY)
    for j in range(h):
        c=(18+int(40*(1-j/h)),84+int(116*(1-j/h)),137+int(81*(1-j/h)))
        d.line((x-w//2,y-h//2+j,x+w//2-1,y-h//2+j),c)
    for u in (x-w//2-4,x+w//2+3):
        for v in range(y-h//2,y+h//2,12):
            d.point((u,v),a.EDGE)


def aquarium():
    r=shell('Aquarium',40,30,'Cliff',(28,52,75),(30,61,88),(93,204,199),7,(24,24))
    d=ImageDraw.Draw(r.ground)
    r.wall_door(P['door_glass'],'Goldridge_Aquarium_Tunnel',320)
    r.hang(sign('TUNNEL'),320,55)
    for i,(x,y) in enumerate(((94,55),(234,55),(406,55),(546,55),(104,268),(536,268)),1):
        tank(d,x,y,122,80)
        r.marker('Tank_'+str(i),x,y)
        r.light(x,y+40,1.5,.4)
        if i>4:
            r.solid(x-68,y-45,136,89)
        d.rectangle((x-22,y+43,x+22,y+51),DEEP,BRONZE)
        for u in range(x-17,x+14,8):
            d.line((u,y+47,u+4,y+47),IVORY)
    for x in (66,575):
        r.stand(P['bookcase_slim'],x,358,depth=14)
    for x in (236,405):
        for y in (186,365):
            d.ellipse((x-6,y-6,x+6,y+6),DEEP,'#75ddcb',2)
    for x in (102,536):
        desk=fixture(124,'#1b5268','#85c4c2',6)
        r.stand(on_top(desk,(P['monitor'],66,14),(P['vase_small_blue'] if x>300 else P['bait_blue'],18,10)),x,407,depth=20)
    for x in (220,420):
        r.stand(P['bench_museum'],x,324,depth=12)
    for radius in (60,68,90):
        d.arc((320-radius,248-radius,320+radius,248+radius),10,343,'#428d9b',2)
    for x in (202,438):
        r.light(x,222)
    stops(r,dict(Rod_Desk=(102,380),Gift_Seller=(536,380),Keeper=(354,140),Olly=(254,170),Ellie=(280,170)),
        [(60,146),(176,152),(462,148),(568,155),(212,238),(430,236),(266,374),(365,380),(186,391)])
    return r


def tunnel():
    r=Room('Goldridge_Aquarium_Tunnel',50,15,wall=(22,4),floor=(0,28),wall_rows=5)
    d=ImageDraw.Draw(r.ground)
    d.rectangle((0,0,799,239),DEEP)
    tank(d,400,41,770,68)
    tank(d,400,199,770,64)
    for y in range(83,161,6):
        d.line((9,y,790,y),'#47758b',4)
    for x in range(16,790,64):
        d.arc((x-13,3,x+13,236),92,267,'#93c3cc',4)
        d.line((x,84,x,158),'#25465f',2)
    for y in (82,159):
        d.line((9,y,790,y),a.MINT,3)
    r.solid(0,0,800,80)
    r.solid(0,164,800,76)
    r.door('Goldridge_Aquarium',400,155,'above',(48,12))
    r.spawn=(400,116)
    d.polygon([(388,141),(412,141),(400,151)],IVORY)
    for i,x in enumerate((244,302,500,558)):
        r.stand(P['bench_museum'],x,106,depth=10)
        r.marker('Bench_'+('Player','Olly','Ellie','Alexander')[i],x,110)
        r.light(x,112)
    stops(r,dict(Tank_1=(400,41),Tank_2=(400,199)),[(92,106),(174,106),(644,106),(722,106)])
    return r


MAPS={'Goldridge_Cliff':cliff,'Goldridge_Aquarium':aquarium,'Goldridge_Aquarium_Tunnel':tunnel}
