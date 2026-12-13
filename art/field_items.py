"""绘制行囊图鉴。坐标以 144 × 112 的单格为准。"""
from pathlib import Path
from PIL import Image, ImageDraw
from math import cos, sin, pi

z=4
art=Image.new("RGBA",(720*z,224*z))
for index in range(10):
    tile=Image.new("RGBA",(144*z,112*z))
    d=ImageDraw.Draw(tile)
    ink="#171d1b"
    brass="#d2ab70"
    white="#d9d4bd"
    def points(pts):return [tuple(round(v*z) for v in p) for p in pts]
    def shape(p,color):d.polygon(points(p),fill=color,outline=ink,width=2*z)
    def line(p,color=ink,width=2):d.line(points(p),fill=color,width=round(z*width))
    def rect(x,y,w,h,c,r=3,edge=ink):d.rounded_rectangle(points([(x,y),(x+w,y+h)]),r*z,fill=c,outline=edge,width=2*z)
    def oval(x,y,a,b,c,edge=ink):d.ellipse(points([(x-a,y-b),(x+a,y+b)]),fill=c,outline=edge,width=2*z)
    oval(71,95,47,6,"#131a1877",None)
    if index==0:
        rect(25,28,92,59,"#947560",10)
        rect(42,16,57,19,"#ae816c")
        rect(26,25,90,52,"#94a898",8)
        rect(30,29,82,44,"#648379",6,white)
        rect(61,29,20,43,white,1,None)
        rect(50,41,42,18,white,1,None)
        line([(38,36),(38,66)],brass)
        line([(104,36),(104,66)],brass)
    if index==1:
        rect(39,25,65,67,"#927659",10)
        oval(71,84,32,10,"#beae92")
        rect(39,25,65,59,"#a7583b",1,None)
        oval(71,26,33,10,white)
        oval(71,25,24,6,"#827867")
        oval(74,24,10,3,white)
        for y in [38,41,75,79]:line([(41,y),(67,y+3),(101,y)],brass,1)
        oval(72,60,19,13,"#d0bb7f")
        shape([(59,60),(71,53),(81,59),(88,55),(86,66),(80,62),(71,67)],"#566d62")
    if index==2:
        shape([(59,25),(84,25),(96,42),(97,85),(88,95),(54,95),(46,85),(47,42)],"#8fbbb7")
        rect(57,12,30,16,"#67796c")
        rect(46,47,51,30,"#43768a")
        shape([(70,50),(77,63),(74,71),(65,69),(64,62)],white)
        for y in [36,41,82,87]:line([(53,y),(90,y)],"#597676")
        line([(63,31),(54,45),(54,78)],white)
    if index==3:
        shape([(49,21),(62,14),(83,14),(100,23),(123,70),(103,85),(94,63),(97,94),(45,94),(47,62),(33,84),(15,70)],"#71887c")
        shape([(49,21),(56,13),(83,13),(93,22),(71,51)],"#43594c")
        line([(55,16),(72,42),(86,16)],white)
        line([(72,44),(72,94)],brass,3)
        for x in (49,77):rect(x,56,18,22,"#4b6453",2)
    if index==4:
        rect(53,35,35,59,"#8b8070",8)
        rect(46,21,49,23,"#c1b796",5)
        oval(70,24,26,14,"#dfd5a8")
        oval(70,24,17,10,"#878a7b")
        oval(70,25,8,6,"#faeaba")
        for x in range(58,88,7):line([(x,51),(x,83)],"#524937",3)
        rect(64,47,13,15,"#b6734c")
    if index==5:
        shape([(71+(44 if i%4 in [1,2] else 34)*cos(i*pi/16),55+(44 if i%4 in [1,2] else 34)*sin(i*pi/16)) for i in range(32)],"#c09066")
        oval(71,55,27,27,"#745a4f")
        oval(71,55,20,20,"#bcb490")
        oval(71,55,12,12,"#1d2522")
    if index==6:
        rect(39,14,48,23,"#8a8064",5)
        rect(46,20,34,11,"#2f3930",2)
        rect(84,17,21,18,"#a4a58a")
        rect(32,31,79,62,"#a6593f",8)
        for u in [1,-1]:line([(43,61-u*20),(99,61+u*20)],"#d7946e",5)
        rect(58,50,27,21,brass)
    if index==7:
        rect(28,19,90,73,white,1)
        rect(32,23,82,64,None,1,"#ae835d")
        for y in (34,44,55,63,71):line([(43,y),(81 if y>50 else 98,y)],"#7f7361",2)
        oval(92,69,13,13,None,"#a74b34")
    if index==8:
        oval(69,73,41,20,"#c88b40")
        oval(53,43,22,24,"#ecbd63")
        shape([(40,43),(17,48),(32,58),(44,54)],"#b6684b")
        oval(48,38,4,4,ink)
        shape([(57,66),(84,61),(113,44),(103,74),(78,85),(59,82)],"#ddac60")
    if index==9:
        rect(31,28,82,59,"#a78c62",8)
        rect(32,19,80,41,"#706f59",7)
        line([(36,54),(72,64),(108,54)],brass)
        oval(72,60,6,6,brass)
    art.alpha_composite(tile.rotate([8,-9,-13,4,-27,6,8,14,-8,10][index],Image.Resampling.BICUBIC),(index%5*144*z,index//5*112*z))
art.resize((720,224),Image.Resampling.LANCZOS).save(Path(__file__).resolve().parents[1]/"mobile/assets/street/field_items.png")
