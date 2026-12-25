"""The lodge, assay office, reader factory and aquarium."""
from PIL import Image, ImageDraw
from random import Random
from room_kit import Room, sea_window, sign, on_top
from room_props import P
from room_parts import match_table, booster, PACK_COLOURS, row_of
import interior_art as art
import goldridge_art as a
from map_goldridge import stops


def shell(place,w,h,parent,wall,wood,edge,rows=3,planks=(48,9)):
    r=Room('Goldridge_'+place,w,h,wall=(22,4),floor=(0,28),wall_rows=rows)
    art.boards(r,wood,*planks)
    art.panel(r,wall,16,edge)
    r.way_out('Goldridge_'+parent)
    for y in (2,r.h-5):
        for x in range(6,r.w-10,18):
            if y>10 and abs(x-r.w//2)<26: continue
            r.ground.paste(edge,(x,y,x+3,y+2))
    return r


def fixture(w,c,edge,panels=4):
    im,d=a.canvas(w,28)
    d.rectangle((0,0,w-1,27),c,a.INK)
    for i in range(panels):
        x=3+i*(w-4)//panels
        d.rectangle((x,13,x+(w-4)//panels-3,24),outline=edge)
    d.rectangle((0,0,w-1,12),edge,a.INK)
    d.line((2,2,w-3,2),'#fff5d8')
    return im


def inn():
    r=shell('Inn',25,19,'Harbour',(87,50,45),(145,88,60),(229,161,75),4)
    d=ImageDraw.Draw(r.ground)
    for x in (22,146,250,331,376):
        a.joist(d,x,7,8,56)
    for x in (64,112,326):
        r.hang(P['bar_shelf'],x,24)
    for x in (185,215,245):
        d.ellipse((x-9,23,x+9,41),'#d99547',a.INK)
        d.ellipse((x-6,26,x+6,38),'#675450',a.INK)
        d.line((x,23,x,14),a.EDGE,3)
    r.hang(sign('THE GOLD PAN',board=(85,48,40,255)),90,9)
    for side in (-1,1):
        for k in range(3):
            u=287+side*(8+6*k)
            d.line((287,39,u,32-k*6,u+side*2,19-k*4),a.CREAM,2)
    r.stand(P['fireplace_lit'],287,82,depth=21)
    art.pool(r,287,87,60,45,strength=128)
    r.light(287,82,1.5,.8)
    r.wall_door(a.steps(34,48),'Goldridge_Inn_Room',358)
    r.hang(sign('BUNKS'),357,7)
    bar=fixture(130,'#673832','#c99054',6)
    r.stand(on_top(bar,(P['bread_basket'],8,10),(P['plate'],46,10),(P['pie'],94,10)),94,122,depth=20)
    for x in (44,86,134):
        r.put(P['bar_stool_red'],x-7,126)
    for x,y in ((96,211),(292,206),(298,268)):
        board=fixture(94,'#603a31','#c59159',3)
        r.stand(on_top(board,(P['plate'],8,12),(P['fruit_plate'],36,12),(P['plate'],67,12)),x,y,depth=22)
        for u in (-30,28):
            r.put(P['stool'],x+u-7,y-42)
            r.put(P['stool'],x+u-7,y+1)
        r.light(x,y-28)
    r.put(P['chair_right'],31,186)
    r.stand(P['sacks'],36,284)
    r.stand(P['boxes'],92,280)
    for x in (34,164,320):
        r.hang(a.lamp(),x,9)
        r.light(x,42,.95,.48)
    stops(r,dict(Innkeeper=(58,94),Food_Seller=(123,94),Table_Player=(66,178),Table_Olly=(124,178),
        Table_Ellie=(66,220),Table_Alexander=(124,220),Bill=(38,197),By_The_Fire=(290,113)),
        [(204,95),(362,122),(184,155),(198,224),(131,248)])
    return r


def bunk():
    r=shell('Inn_Room',16,13,'Inn',(83,65,61),(181,132,84),(224,171,97),4)
    r.hang(sea_window(74,34,panes=3),128,15)
    d=ImageDraw.Draw(r.ground)
    for x,colour in ((40,'green'),(210,'red_green')):
        r.stand(P['bed_'+colour],x,119,depth=46)
        r.put(P['bed_white'],x-16,22)
        for u in (x-17,x+14):
            a.joist(d,u,19,4,98)
        for y in range(52,116,9):
            a.joist(d,x+4,y,14,4)
    r.stand(P['tv'],128,84,depth=18)
    r.signs.append(("TV","There's nothing on.",128,94,36,24))
    r.stand(P['bed_blue'],80,178,depth=45)
    r.stand(P['rods'],34,180,depth=18)
    r.stand(P['stove'],212,176,depth=21)
    r.lay(P['rug_round_grey'],163,156)
    d.line((53,12,128,24,196,11),a.INK)
    for x,c in ((64,'#97c3ba'),(78,'#ebc899'),(158,'#b95c4a'),(176,'#f5eddf')):
        v=23-abs(x-128)//6
        d.rectangle((x,v,x+10,v+13),c,a.INK)
        d.line((x+3,v-2,x+3,v+2),a.EDGE,2)
    r.light(128,72)
    r.light(208,160,.95,.5)
    stops(r,dict(Bed=(80,157),Olly=(65,94),Ellie=(181,94),Alexander=(151,116),Bill=(110,119),Pokemon_Bed=(163,156)),[])
    return r


def lobby():
    r=shell('Silph_Lobby',30,20,'Ridge',(173,209,219),(208,221,226),(34,134,149),4,(32,32))
    d=ImageDraw.Draw(r.ground)
    d.rectangle((18,11,462,54),'#19324a',a.INK)
    rng=Random(95)
    for x in range(24,456,4):
        for y in range(16,50,4):
            if rng.randrange(2):
                d.rectangle((x,y,x+2,y+2),'#92f4da')
    r.hang(sign('SILPH CO',board=(34,74,100,255)),238,24)
    for x in (90,230,367):
        desk=fixture(96,'#8db5c2','#f6fffa',2)
        r.stand(on_top(desk,(P['monitor'],12,14),(P['phone_blue'],66,12)),x,125,depth=20)
        r.light(x,109)
    r.wall_door(P['door_glass'],'Goldridge_Silph_Lab',430)
    r.hang(sign('LAB'),430,10)
    for x in (40,420):
        for y in (184,264):
            d.ellipse((x-18,y-15,x+18,y+9),'#73939c')
            for j in range(8):
                u,v=x+rng.randrange(-16,15),y-rng.randrange(7,34)
                d.ellipse((u-5,v-6,u+5,v+6),rng.choice(('#31857b','#69ad83','#458264')),a.INK)
            d.polygon([(x-13,y-14),(x+13,y-14),(x+9,y+4),(x-9,y+4)],'#fcffff',a.INK)
            d.line((x-11,y-9,x+11,y-9),a.COPPER,3)
            r.solid(x-14,y-14,28,20)
    for x in (99,350):
        r.stand(P['sofa_white'],x,207,depth=13)
        r.stand(P['table_glass'],x,250,depth=14)
    for rad in (66,59):
        d.ellipse((232-rad,226-rad,232+rad,226+rad),outline='#5f9aab',width=2)
    for x in (203,247):
        d.rounded_rectangle((x,185,x+14,241),4,'#4f8294',a.INK)
        d.rectangle((x+3,189,x+9,237),'#adfff5')
        r.solid(x,225,15,16)
    d.rectangle((203,184,261,196),'#2b5f7a',a.INK)
    d.line((212,190,252,190),'#60ffcf',3)
    stops(r,dict(Reception_Desk=(90,98),Registrar=(230,98),Points_Shop=(367,98),Player_Stop=(232,268)),
        [(156,148),(296,154),(144,232),(314,232)])
    return r


def lab():
    r=shell('Silph_Lab',22,16,'Silph_Lobby',(89,117,141),(149,174,190),(100,213,203),4,(32,16))
    d=ImageDraw.Draw(r.ground)
    for x in (79,180,278):
        r.hang(P['board_white'],x,12)
        for u in range(x-18,x+20,8):
            d.line((u,26,u+6,14+u%9),'#22737d',2)
    for x in (62,290):
        d.rounded_rectangle((x-22,59,x+22,117),13,'#3a5068',a.INK)
        d.rounded_rectangle((x-19,63,x+19,110),12,'#79d6df',a.MINT)
        d.line((x-12,91,x+8,67),'#ceffff',3)
        d.ellipse((x-21,102,x+21,119),'#286273',a.INK)
        d.ellipse((x-15,105,x+15,114),'#9ffff1')
        r.solid(x-20,99,40,16)
        r.light(x,94)
    for x in (90,264):
        desk=fixture(94,'#4c6076','#a7d0d5',5)
        r.stand(on_top(desk,(P['monitor'],4,17),(P['books'] if x==90 else P['phone_blue'],54,10)),x,199,depth=22)
        r.put(P['office_yellow'],x-10,201)
    for i in range(17):
        x,y=66+i*19%62,176+i*7%10
        d.rectangle((x,y,x+4,y+3),('#238c70','#e69553','#edecc8')[i%3],a.INK)
    d.rounded_rectangle((130,62,222,104),5,'#bcc9d3',a.INK)
    d.rectangle((136,70,215,89),'#284761')
    d.rectangle((141,73,172,84),'#8ae4c9')
    for x in (180,191,202):
        d.rectangle((x,81,x+8,108),'#fffad5',a.INK)
        d.rectangle((x+2,85,x+6,96),'#cf6954')
    r.solid(130,80,92,22)
    stops(r,dict(Alexander=(109,142),Bill=(135,127),Pod_1=(62,93),Pod_2=(290,93),
        Player_Stop=(176,175),Olly=(147,157),Ellie=(210,157),Giovanni=(248,131)),[])
    return r


def arena():
    r=shell('Arena',40,30,'Ridge',(24,41,66),(37,57,79),(61,197,188),9,(32,32))
    d=ImageDraw.Draw(r.ground)
    d.rectangle((94,6,545,141),'#3dcbb7',a.INK)
    d.rectangle((100,10,539,137),'#111a2c')
    for x in (40,574):
        for i in range(12):
            y=158+24*i
            d.rectangle((x-10,y,x+34,y+22),'#456079',a.INK)
            r.put(P['seat_blue_left' if x==40 else 'seat_blue_right'],x+4,y)
            r.marker(('Left_' if x==40 else 'Right_')+str(i+1),x+10,y+11,'Seats')
    for i in range(16):
        x=108+i*28
        r.put(P['seat_yellow_down'],x-7,154)
        r.marker('Top_'+str(i+1),x,165,'Seats')
    for rad,c in ((111,a.INK),(107,'#56d4c1'),(102,'#305b76'),(93,'#94b5cd'),(90,'#223b5c')):
        d.ellipse((320-rad,304-rad,320+rad,304+rad),c)
    for x in range(242,400,6):
        h=int((80**2-(x-320)**2)**.5)
        d.line((x,304-h,x,304+h),'#2a4767')
    r.stand(match_table((38,171,154),76,42),320,324,depth=25)
    r.put(P['stool_red'],267,298)
    r.put(P['stool_red'],360,298)
    r.stand(P['microphone'],340,252,depth=9)
    for x in (140,500):
        for y in (200,300,400):
            d.ellipse((x-15,y-15,x+15,y+15),outline='#527b8c',width=2)
            r.light(x,y,1.2,.45)
    r.light(320,300,2,.7)
    stops(r,dict(Board=(320,74),Announcer=(320,233),President=(280,244),Table_Left=(274,303),Table_Right=(366,303),
        Stage_Alexander=(288,362),Stage_Bill=(352,362),Waiting_Player=(195,364),Waiting_Olly=(156,364),
        Waiting_Ellie=(158,330),Waiting_Alexander=(193,330),Mum=(460,229),Dad=(496,229),
        Giovanni=(478,371),Silver=(513,371)),[])
    return r


def assay():
    r=shell('Card_Shop',20,14,'Harbour',(90,60,48),(141,105,71),(205,154,79),4)
    d=ImageDraw.Draw(r.ground)
    for x in range(16,300,16):
        for y in range(8,61,9):
            a.joist(d,x,y,16,9)
            d.rectangle((x+6,y+4,x+9,y+5),a.EDGE)
    for x in (50,264):
        a.sash(d,x-19,18,38,32)
        for u in range(x-16,x+18,7):
            d.line((u,14,u,52),a.INK,2)
    r.hang(sign('ASSAY OFFICE'),160,15)
    for x in (64,158,250):
        stall=fixture(80,'#654134','#c98b48',6)
        r.stand(on_top(stall,(row_of([booster(c) for c in PACK_COLOURS[:4]],42),5,10)),x,117,depth=20)
        r.light(x,103)
    d.line((184,100,184,74),a.EDGE,3)
    d.line((170,80,198,78),a.CREAM,2)
    for x in (171,197):
        d.line((x-6,92,x,80,x+6,92),a.INK)
        d.pieslice((x-8,87,x+8,97),0,180,a.EDGE,a.INK)
    d.rectangle((23,151,61,199),'#435063',a.INK)
    d.rectangle((27,156,57,194),outline='#8696a1',width=2)
    d.ellipse((35,164,49,178),a.EDGE,a.INK)
    r.solid(24,176,37,21)
    r.stand(P['bookcase_slim'],282,197,depth=16)
    stops(r,dict(Pack_Seller=(64,90),Deck_Seller=(158,90),Card_Buyer=(250,90),Trainee=(207,144)),
          [(83,145),(127,152),(243,148)])
    return r


ROOMS={'Goldridge_Inn':inn,'Goldridge_Inn_Room':bunk,'Goldridge_Silph_Lobby':lobby,
       'Goldridge_Silph_Lab':lab,'Goldridge_Arena':arena,'Goldridge_Card_Shop':assay}


def mirror():
    """The frame is part of the wall. Game reflection and glass go behind it."""
    from pathlib import Path
    from room_kit import PROJECT
    r=Room('Port_Silver_Mirror_Room',14,12,wall=(22,9),floor=(0,28),wall_rows=6)
    art.boards(r,(117,88,72),42,8)
    art.panel(r,(82,54,69),8,(135,97,63))
    r.way_out('Port_Silver_Hotel_Corridor')
    d=ImageDraw.Draw(r.ground)
    rng=Random(743)
    for u in range(8,217,8):
        for y in range(10,94,10):
            d.polygon([(u,y),(u+3,y+4),(u,y+8),(u-3,y+4)],'#a37265',a.INK)
    for i,c in enumerate((a.INK,'#73513b','#da9948','#f4d183','#945e35','#472f37','#ebb650','#bf7f37',a.INK)):
        d.rectangle((15+i,9+i,208-i,90-i),outline=c)
    for x in range(23,205,9):
        for y in (13,86):
            d.ellipse((x-2,y-2,x+2,y+2),'#f7cb74','#733927')
            d.point((x,y),'#fff2bb')
    for y in range(21,82,9):
        for x in (19,204):
            d.ellipse((x-2,y-2,x+2,y+2),'#edaa4b','#492d31')
    r.ground.paste((0,0,0,0),(24,18,200,82))
    for x in range(22,104,9):
        for _ in range(6):
            u=x+rng.randrange(5)
            v=rng.randrange(98,181)
            for z in (u,223-u):
                d.point((z,v),'#d9b88e')
    cloth,pen=a.canvas(40,44)
    pen.polygon([(1,40),(6,18),(12,14),(12,4),(28,4),(29,15),(35,21),(39,42),(24,39),(13,43)],'#b5a79c',a.INK)
    pen.polygon([(6,21),(13,17),(13,6),(25,6),(22,15),(12,34),(5,39)],'#e0d2b9')
    pen.line((29,18,25,27,27,38),'#897777',3)
    pen.line((14,23,11,39),'#938177',2)
    for x in (42,182):
        r.stand(cloth if x<112 else cloth.transpose(Image.Transpose.FLIP_LEFT_RIGHT),x,137,depth=21)
        for y in (148,164):
            a.joist(d,x-13,y-6,26,15)
            d.line((x-10,y-4,x+9,y+6),'#cd8e5c',2)
        r.solid(x-13,143,26,26)
    d.rectangle((108,4,115,13),'#e5b151',a.INK)
    d.line((110,8,113,8),'#fff4c1',3)
    r.light(112,89,1.1,.48)
    r.marker('Mirror',112,50)
    r.marker('Centre',112,118)
    folder=Path(PROJECT)/'Image_Assets/Map_Objects/Mirror'
    folder.mkdir(parents=True,exist_ok=True)
    cracks,c=a.canvas(176,64)
    for tip in ((-5,8),(28,-6),(88,-2),(160,-4),(182,20),(150,65),(64,67),(1,61)):
        x,y=75,34
        for k in range(1,7):
            u=round(75+(tip[0]-75)*k/6)+rng.randint(-3,3)
            v=round(34+(tip[1]-34)*k/6)+rng.randint(-3,3)
            c.line((x,y,u,v),(255,255,255,211))
            if k in (2,4):
                c.line((u,v,u+rng.randint(-13,11),v+rng.randint(-12,13)),(255,255,255,140))
            x,y=u,v
    cracks.save(folder/'Cracks.png')
    glass,g=a.canvas(176,64)
    g.rectangle((0,0,175,63),(156,205,224,26))
    for x,w in ((24,5),(33,14),(108,4),(159,2)):
        g.polygon([(x,0),(x+w,0),(x+w-38,64),(x-38,64)],(255,255,255,48))
    glass.save(folder/'Glass.png')
    return r


ROOMS['Port_Silver_Mirror_Room']=mirror
