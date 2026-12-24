"""Built-in fixtures, spectator seating and finishes in native pixels."""
from PIL import Image, ImageDraw
from room_kit import sign, on_top
from room_parts import counter
from interior_art import boards, panel, tone

INK = '#1b2034'
ICE = '#82e5ee'
RED = '#f77072'


def waiting(n, colour):
    """Seen from behind, looking up the room at the service windows."""
    im=Image.new('RGBA',(n*16,21))
    d=ImageDraw.Draw(im)
    for x in range(0,im.width,16):
        for u in (x+2,x+12):
            d.rectangle((u,6,u+1,20),INK)
        d.rounded_rectangle((x+1,0,x+14,11),2,tone(colour,20),INK)
        d.rounded_rectangle((x,6,x+15,16),2,colour,INK)
        d.line((x+2,7,x+13,7),tone(colour,45))
        d.line((x+2,14,x+13,14),tone(colour,-24))
        for u in (x+2,x+13):
            d.point((u,12),'#d2b27d')
    return im


def hall(r):
    boards(r,(189,178,154),24,24,False)
    panel(r,(106,114,108),21,(66,82,82))
    d=ImageDraw.Draw(r.ground)
    for y in range(7,47,7):
        for x in range(17+y%2*9,399,18):
            d.rectangle((x,y,x+16,y+5),'#b9b49e')
    for x in (22,100,179,237,315,394):
        d.rectangle((x-6,8,x+6,53),'#cfbc94',INK)
        for j in (-4,0,4):
            d.line((x+j,12,x+j,47),'#f2deb0',2)
        for y in (7,46,51):
            d.rectangle((x-9,y,x+9,y+4),'#e3ce9f','#594b46')
    for x in (140,276):
        d.rectangle((x-31,10,x+31,47),'#2b434b',INK)
        for u in (x-28,x+12):
            d.rectangle((u,12,u+16,44),'#75a4ac')
            d.line((u,30,u+15,15),'#abd5ce',2)
        for j in (0,1):
            y=141+24*j
            for u in range(x-24,x+24,8):
                d.rectangle((u,y,u+4,y+2),'#75604b')
    for x in (108,173,242,309):
        d.line((x,126,x,163),'#803649',3)
        for y in (126,163):
            d.ellipse((x-4,y-2,x+4,y+2),INK)
            d.line((x,y,x,y-13),'#ac7744',3)
            d.ellipse((x-3,y-17,x+3,y-11),'#f5cd75',INK)


def arena(r,large):
    boards(r,(43,49,68),32,32,False)
    panel(r,(33,40,61),16,(77,105,142))
    d=ImageDraw.Draw(r.ground)
    for x in (19,r.w-23):
        d.rectangle((x,49,x+3,r.h-10),'#264963')
        d.line((x+1,49,x+1,r.h-10),ICE)
    for x in ([148,492] if large else [95]):
        d.rectangle((x-68,7,x+68,45),INK,'#65748c')
        for y in range(10,44,2):
            d.line((x-65,y,x+65,y),'#244263')
        for side,c in [(-1,RED),(1,ICE)]:
            for i in range(3):
                u=x+side*(42+i*8)
                d.line((u,15,u-side*6,25,u,35),c,3)
        r.hang(sign('NEO CUP' if large else 'QUALIFIERS',board=(20,34,59,255)),x,18)
    if not large:
        for x in (268,312):
            d.line((x,55,x,205),ICE,2)
        for y in range(120,212,23):
            d.line((282,y,290,y-6,298,y),ICE,2)
        return
    for x in (25,591):
        for y in range(68,408,34):
            d.rectangle((x,y,x+23,y+33),'#545973',INK)
            d.line((x+1,y+1,x+22,y+1),'#9399ad')
            d.line((x+2,y+30,x+21,y+30),RED)
    d.rectangle((55,48,585,76),'#575d75',INK)
    d.line((55,75,585,75),ICE)
    for x in (226,414):
        d.line((x,94,x,407),'#245678',4)
        d.line((x,94,x,407),ICE)
    for rad,c in ((72,ICE),(66,'#587994'),(51,RED)):
        d.ellipse((320-rad,246-rad,320+rad,246+rad),outline=c,width=2)


def court(r,x,y,colour):
    d=ImageDraw.Draw(r.ground)
    d.rounded_rectangle((x-58,y-37,x+58,y+57),9,INK,colour,2)
    d.rounded_rectangle((x-53,y-32,x+53,y+52),6,'#333b55','#676f87')
    for u in (x-52,x+50):
        d.line((u,y-18,u,y+42),ICE,2)


def desk(r, width, material, *stock):
    """Resurface the fixture before placing the merchandise and till."""
    finishes = {
        'Port_Silver_Town_Hall': ('#887865','#b9a981','#4a605c'),
        'Port_Silver_Card_Mart': ('#426879','#76a09c','#d69648'),
        'Port_Silver_Food_Hall': ('#82959b','#cde2dc','#437674'),
        'Port_Silver_Restaurant': ('#785045','#b07654','#563435'),
        'Neo_Tournament_Reception': ('#32394e','#555e79','#78e8e4'),
        'Southern_Island_Bait_Hut': ('#5b766b','#859b82','#4c5a4d'),
        'Southern_Island_Gift_Hut': ('#ca624d','#ef9763','#4da099'),
        'Southern_Island_Card_Hut': ('#996e45','#c59e69','#67402f')
    }
    base=counter(width,material)
    if r.name in finishes:
        edge,top,trim=finishes[r.name]
        d=ImageDraw.Draw(base)
        d.rectangle((1,1,width-2,14),top,edge)
        d.line((2,2,width-3,2),'#f4e2c3')
        d.rectangle((1,14,width-2,17),trim,INK)
        if material=='tile':
            for x in range(9,width-2,9):
                d.line((x,1,x,13),edge)
        elif material=='wood':
            for y in range(5,14,4):
                d.line((2,y,width-3,y),edge)
    return on_top(base,*stock)
