"""绘制退色店牌、撤离文书和雨水冲开的路面痕迹。"""
from pathlib import Path
import math
import random
import sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

assets=Path(__file__).resolve().parents[2]/"mobile/assets/street"
surfaces=assets/"surfaces"
font_file=sys.argv[1] if len(sys.argv)>1 else "C:/Windows/Fonts/msyhbd.ttc"
rng=random.Random(719)
np_rng=np.random.default_rng(719)
labels=[
    ("老 周 修 车","补胎   /   刹车   /   电动车配件","#4b716e"),
    ("老城早点","豆浆   ·   包子   ·   生煎","#93432d"),
    ("阿珍裁缝","改衣　　缝补　　换拉链","#30505b"),
    ("城南驿站","寄件　　取件　　退换货","#9a612d"),
    ("惠民杂货","日用品　/　烟酒　/　副食","#485b42"),
    ("社区活动室","梧桐里居民委员会","#684038"),
    ("复印打字","文印　　装订　　快照","#2a5251"),
    ("机电维修","水泵　　电机　　检修","#394961"),
    ("配 给 处","按户登记   /   每人限领一份","#744336"),
    ("紧急疏散","油站集合  →  保持安静","#3c5a4e"),
    ("暂停营业","门店物资已移交街道","#79543b"),
    ("药品发放","凭号取药    ·   请勿拥挤","#325857"),
    ("货运通道","二号库   /   当心地滑","#424c40"),
    ("住户通道","上楼请关门","#4d5b56"),
    ("机务值班","城南养护站临时联络点","#354a58"),
    ("寻　人","见到小周请回电台留言","#764329"),
]
sign=Image.new("RGB",(1024,2048))
d=ImageDraw.Draw(sign)
for i,(title,sub,tint) in enumerate(labels):
    x,y=(i%2)*512,(i//2)*256
    d.rectangle((x,y,x+511,y+255),fill=tint)
    d.rectangle((x+14,y+13,x+498,y+242),outline="#cbb88d",width=3)
    for a,b in [(x+23,y+22),(x+488,y+22),(x+23,y+232),(x+488,y+232)]:
        d.ellipse((a-4,b-4,a+4,b+4),fill="#282621")
    for offset,color in [(4,"#2e2c27"),(0,"#f7e7bc")]:
        d.text((x+256+offset,y+96+offset),title,font=ImageFont.truetype(font_file,83 if len(title)<6 else 70),anchor="mm",fill=color)
    d.text((x+256,y+193),sub,font=ImageFont.truetype(font_file,28),anchor="mm",fill="#e0cca4")
a=np.array(sign).astype(float)
grit=np_rng.normal(0,12,(2048,1024,1))
drip=np_rng.normal(0,8,(1,1024,1))
a+=grit+drip
a[np_rng.random((2048,1024))<.024]*=.46
Image.fromarray(np.uint8(a.clip(0,255))).save(surfaces/"neighbourhood.jpg",quality=89)
marks=Image.new("RGBA",(1024,1024))
for kind in range(4):
    tile=Image.new("RGBA",(512,512))
    draw=ImageDraw.Draw(tile)
    def pool(x,y,rx,ry,colour):
        pts=[]
        for i in range(80):
            angle=i*math.tau/80
            scale=rng.uniform(.86,1.06)+.10*math.sin(6*angle)
            pts.append((x+rx*math.cos(angle)*scale,y+ry*math.sin(angle)*scale))
        draw.polygon(pts,fill=colour)
    if kind==0:
        for j in range(36):
            pool(rng.gauss(242,56),rng.gauss(259,48),rng.uniform(17,57),rng.uniform(12,47),(62,16,13,202))
        for j in range(530):
            x,y=rng.uniform(47,465),rng.uniform(42,454)
            rad=rng.uniform(1,6)
            draw.ellipse((x-rad,y-rad,x+rad,y+rad),fill=(81,19,13,rng.randint(90,235)))
    if kind==1:
        for i in range(4):
            x=175+(i%2)*131
            y=65+i*123
            for q in range(7):
                if q==4:continue
                k=(q-3)*12
                draw.line((x-14+k*.14,y+k,x+15+k*.14,y+k-4),fill=(56,35,25,rng.randint(111,188)),width=8)
            for q in range(230):
                v,w=rng.gauss(x,18),rng.gauss(y,27)
                draw.ellipse((v,w,v+1,w+1),fill=(65,30,24,129))
    if kind==2:
        for j in range(84):
            x=rng.gauss(240,68)
            y=rng.uniform(93,207)
            draw.line((x,y,x+6,y+rng.random()*246),fill=(58,17,15,rng.randint(55,200)),width=rng.randrange(1,10))
        for j in range(39):
            pool(rng.gauss(250,57),rng.gauss(160,41),rng.uniform(3,20),rng.uniform(4,23),(77,23,16,184))
    if kind==3:
        for j in range(64):
            pool(rng.gauss(253,49),rng.gauss(257,40),rng.uniform(13,101),rng.uniform(14,84),(27,30,24,131))
        tile=tile.filter(ImageFilter.GaussianBlur(16))
    layer=np.asarray(tile).copy()
    layer[:,:,3]=np.uint8(layer[:,:,3]*np_rng.uniform(.54,1,(512,512)))
    layer[:7,:,3]=0
    layer[-7:,:,3]=0
    layer[:,:7,3]=0
    layer[:,-7:,3]=0
    marks.paste(Image.fromarray(layer),((kind%2)*512,(kind//2)*512))
marks.save(surfaces/"traces.png")
for name,file,settings in [
    ("Traces","traces.png","transparency = 1\ncull_mode = 2\nrender_priority = 2"),
    ("ShopPrint","neighbourhood.jpg","")]:
    mat=f'''[gd_resource type="StandardMaterial3D" format=3]

[ext_resource type="Texture2D" path="res://assets/street/surfaces/{file}" id="1"]

[resource]
albedo_texture = ExtResource("1")
vertex_color_use_as_albedo = true
vertex_color_is_srgb = true
roughness = 0.84
texture_filter = 5
{settings}
'''
    (assets/"finishes"/(name+".tres")).write_text(mat.rstrip()+"\n","utf8")
