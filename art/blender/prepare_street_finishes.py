"""从本地 Poly Haven 原始贴图缓存生成手游共用表面与街区印刷图集。"""
import argparse
import json
import math
import random
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ASSETS = Path(__file__).resolve().parents[2] / "mobile/assets/street"
SURFACES = {
    "concrete": "cracked_concrete_wall", "plaster": "plastered_wall_02",
    "brick": "worn_brick_wall", "tile": "rectangular_facade_tiles_02",
    "roof": "rusty_corrugated_iron", "metal": "rusty_painted_metal",
    "shutter": "painted_metal_shutter", "wood": "weathered_brown_planks",
    "asphalt": "worn_asphalt", "ground": "concrete_debris",
    "leaves": "leaf_scattered_gravel", "bark": "chinese_cedar_bark", "cloth": "denim_fabric",
}
# 基色贴图按 sRGB 保存，法线和粗糙度保留线性数据。
# 名称、表面、近似实物基色、米/重复、法线强度。
FINISHES = {
    "Cement": ("concrete","#a2a7a2",3.3,.58), "Stucco": ("plaster","#afada1",2.7,.44),
    "Brick": ("brick","#897466",3.0,.78), "Tiles": ("tile","#9ca99d",2.0,.62),
    "TileGreen": ("tile","#577971",2.0,.59), "Steel": ("metal","#545a59",2.1,.55),
    "Oxide": ("metal","#9b674b",1.6,.65), "Iron": ("roof","#626a6a",2.4,.77),
    "Shutter": ("shutter","#737a77",2.6,.89), "Board": ("wood","#867661",1.9,.7),
    "Pitch": ("asphalt","#575a59",3.5,.65), "Yard": ("ground","#7d8078",3.3,.68),
    "Litter": ("leaves","#615f50",2.0,.70), "Bark": ("bark","#575a51",1.0,.62),
    "Canvas": ("cloth","#80725f",1.25,.48), "Coat": ("cloth","#505b57",.75,.40),
    "Denim": ("cloth","#434d54",.8,.45), "Leather": ("metal","#524539",.6,.18),
    "Enamel": ("metal","#57776d",2.4,.42), "Ivory": ("plaster","#c4c2b3",2,.20),
    "Saffron": ("metal","#c38b48",2,.37), "Soot": ("concrete","#444b4a",2.6,.36),
    "Glass": ("glass","#a7b6ba",1.3,0), "Print": ("print","#ffffff",1,0),
    "Foliage": ("foliage","#bac4a5",1,0), "Stain": ("marks","#ffffff",1,0),
    "Pilot": ("","#ffc27c",1,0), "Skin": ("plaster","#a68670",.6,.08),
    "Skyline": ("plaster","#e3e3dd",3.4,0),
}
def save_rgb(array, file, q=89):
    Image.fromarray(np.uint8(np.clip(array,0,255))).save(file,quality=q,optimize=True)

def noise(rng, size, coarse):
    grid = rng.normal(0,1,(coarse,coarse)).astype("float32")
    return cv2.resize(grid,size,interpolation=cv2.INTER_CUBIC)

def surfaces(cache, target):
    for name, asset in SURFACES.items():
        source=Image.open(cache/(asset+"_Diffuse.jpg")).convert("RGB").resize((1024,1024),Image.Resampling.LANCZOS)
        a=np.asarray(source,dtype=np.float32)
        lum=a@np.array([.22,.70,.08],np.float32)
        contrast=(lum-np.percentile(lum,60))/max(18,float(np.std(lum)))
        sat=.32 if name not in ("leaves","brick","roof") else .52
        # 保留真实剥蚀边界；中性基底让不同年代油漆可以复用同一张扫描图。
        out=(189+np.clip(contrast,-4,2)*24)[:,:,None]+(a-lum[:,:,None])*sat
        save_rgb(out,target/(name+".jpg"))
        n=Image.open(cache/(asset+"_nor_gl.jpg")).convert("RGB").resize((512,512),Image.Resampling.LANCZOS)
        n.save(target/(name+"_n.jpg"),quality=91)
        rough=Image.open(cache/(asset+"_Rough.jpg")).convert("L").resize((256,256),Image.Resampling.LANCZOS)
        rough.save(target/(name+"_r.jpg"),quality=84)
    hdr=cv2.imread(str(next(cache.glob("kloppenheim_06_puresky_hdri.*"))),-1)[:,:,::-1]
    tone=np.power(hdr/(hdr+.72),1/2.2)
    save_rgb(tone*255,target/"evening_sky.jpg",95)

def typeface(size, serif=False):
    for family in (["simsun.ttc","NotoSansSC-VF.ttf"] if serif else ["msyhbd.ttc","NotoSansSC-VF.ttf"]):
        path=Path("C:/Windows/Fonts")/family
        if path.is_file():
            return ImageFont.truetype(str(path),size)
    raise RuntimeError("生成招牌需要本机中文字体")

def print_sheet(cache, target):
    board=Image.new("RGB",(2048,2048))
    ink=Image.open(cache/"cracked_concrete_wall_Diffuse.jpg").convert("L")
    rng=np.random.default_rng(818)
    titles=[
        ("城 南 油 站","公 路 服 务    /    城 南 供 销","CHENGNAN  ·  SERVICE STATION","#234d49","#e2d7b6"),
        ("兴 隆 百 货","烟 酒 副 食    ·    日 用 百 货","XING LONG  /  GENERAL STORE","#73382d","#e6d4a5"),
        ("梧  桐  里","南 城 街 道     第 三 单 元","WUTONG RESIDENCES    1986","#344b58","#dddcc8"),
        ("二十四时便利","烟 酒    ·    冷 饮    ·    日 杂","24H  /  NEIGHBOURHOOD STORE","#315a60","#e6dfb9"),
        ("康宁社区卫生站","全 科 门 诊    /    内 科","KANGNING   •   COMMUNITY CLINIC","#426861","#e0dfc9"),
        ("城南公路养护站","前 方 管 制    ·    减 速 通 行","SOUTH DISTRICT ROAD SERVICE","#5a5143","#e6ce9b"),
        ("值 班 电 台","夜间守听    频道 07","DISTRICT RADIO   /   07","#6c4930","#ecddbb"),
        ("停 车 检 查","路段封闭   •   请绕行","ROAD CLOSED   /   80 m","#7b5c32","#ede1ba"),
    ]
    for i,(name,sub,en,bg,fg) in enumerate(titles):
        tile=Image.new("RGB",(1024,256),bg);d=ImageDraw.Draw(tile)
        d.rectangle((7,8,1016,247),outline=fg,width=2)
        d.rectangle((21,18,1002,42),fill=fg)
        d.text((36,18),en,font=typeface(16),fill=bg)
        font=typeface(106,i in (0,1,2,5))
        d.text((511,130),name,anchor="mm",font=font,fill=fg,stroke_width=1)
        d.text((510,217),sub,anchor="mm",font=typeface(24),fill=fg)
        for x in (17,1006):
            for y in (16,239):
                d.ellipse((x-3,y-3,x+3,y+3),fill="#414241")
        a=np.array(tile,dtype="float32");gr=noise(rng,(1024,256),20);fine=rng.random((256,1024))
        grain=np.array(ink.resize((1024,256)),dtype=float)/255
        wear=np.clip((gr-1.15)*.7+(.38-grain)*1.1,0,.8) + (fine>.987)*.5
        edges=np.minimum.reduce(np.broadcast_arrays(np.arange(256)[:,None],255-np.arange(256)[:,None],np.arange(1024)[None,:],1023-np.arange(1024)[None,:]))
        wear=np.clip(wear+np.clip((4-edges+gr*3)*.16,0,.9),0,.95)
        a=(a*(.90+.13*grain[:,:,None])*(1-wear[:,:,None]) + np.array([105,88,68])*wear[:,:,None])
        board.paste(Image.fromarray(np.uint8(a)),((i%2)*1024,(i//2)*256))
    posters=[
        ("寻 人 启 事","失联者：周师傅","最后见面在兴隆百货后门。","如有消息请到油站值班台。"),
        ("停 水 通 知","给梧桐里住户","周三上午检修供水管线。","请互相转告  街道值班室"),
        ("门 诊 时 间","急诊由侧门进入","夜间请敲窗三次。","康宁卫生站   值班护士"),
        ("今日到货","米 面 粮 油","土豆  白糖  粉丝","兴隆副食   凭票领取"),
        ("交 班 记 录","城南交通站","电瓶已换，天线正常。","周桥 /  07:30"),
        ("招 租","二楼单间","有水电  独用灶间","联系一楼修理铺"),
        ("登记点","临 时 配 给","每户一人，持粮本排队。","城南供销合作社"),
        ("巡 线 告 示","道班 03","路基塌陷，车辆绕行。","旧城公路养护段"),
    ]
    for i,lines in enumerate(posters):
        tile=Image.new("RGB",(512,512),("#cec3a7","#b7c2b8","#c4c8bb","#c6b389")[i%4]);d=ImageDraw.Draw(tile)
        d.rectangle((22,22,490,490),outline="#574d43",width=3)
        d.text((256,65),lines[0],font=typeface(59,True),fill="#6f3930",anchor="mm")
        d.line((40,115,472,115),fill="#69594c",width=3)
        for j,text in enumerate(lines[1:]):
            d.text((38,152+j*71),text,font=typeface(28,True),fill="#484940")
        d.ellipse((352,335,449,432),outline="#934f40",width=4)
        d.text((398,384),"值班",anchor="mm",font=typeface(29),fill="#934f40")
        a=np.array(tile,dtype=float); v=noise(rng,(512,512),14);a+=v[:,:,None]*7+rng.normal(0,3,(512,512,1))
        board.paste(Image.fromarray(np.uint8(np.clip(a,0,255))),((i%4)*512,1024+i//4*512))
    board.save(target/"print.jpg",quality=91,optimize=True)

def detail_sheets(target):
    rng=np.random.default_rng(520);r=random.Random(715)
    N=512; yy,xx=np.mgrid[:N,:N]/N
    atlas=Image.new("RGBA",(N*2,N*2))
    for i in range(4):
        l=noise(rng,(N,N),11);fine=noise(rng,(N,N),80)
        columns=cv2.resize(rng.random((1,100)).astype("float32"),(N,N),interpolation=cv2.INTER_CUBIC)
        length=.14+.64*np.maximum(columns-.22,0)+.11*l
        mask=np.clip((length-yy)*7,0,1)*np.clip((1-yy)**1.5,0,1)
        if i==1:mask=np.clip((.65-abs(xx-.5)*1.4-abs(yy-.58)*1.18+l*.20+fine*.09)*4,0,1)
        if i==2:mask=np.clip((yy-.48+.11*l)*3.6,0,1)*np.clip(.68+.33*fine,0,1)
        if i==3:
            tile=Image.new("RGBA",(N,N));d=ImageDraw.Draw(tile)
            for j in range(5):
                x=r.uniform(20,492);y=r.uniform(0,150)
                for k in range(33):
                    end=(x+r.uniform(-15,15),y+r.uniform(3,14));d.line((x,y,*end),fill=(29,29,27,190),width=r.choice([1,2,3]))
                    if k%7==0:d.line((*end,end[0]+r.uniform(8,25),end[1]+r.uniform(2,14)),fill=(39,36,32,160),width=1)
                    x,y=end
            atlas.paste(tile,(N,N));continue
        mask*=np.clip(np.minimum(xx,1-xx)*15,0,1)
        if i==1:mask*=np.clip(np.minimum(yy,1-yy)*12,0,1)
        base=np.empty((N,N,4),np.uint8); tint=[55,48,37] if i==0 else ([95,82,67] if i==1 else [45,50,38])
        for j in range(3):base[:,:,j]=np.uint8(np.clip(tint[j]+l*6+fine*4,0,255))
        base[:,:,3]=np.uint8(np.clip(mask,0,1)*(175 if i==0 else 200));atlas.paste(Image.fromarray(base),((i%2)*N,(i//2)*N))
    atlas.save(target/"marks.png",optimize=True)
    leaf=Image.new("RGBA",(512,512));d=ImageDraw.Draw(leaf)
    for i in range(13):
        bx=r.uniform(100,390);by=r.uniform(200,465);end=(r.uniform(24,483),r.uniform(28,300))
        d.line((256,498,bx,by,*end),fill=(70,60,41,255),width=4)
        for k in range(48):
            t=r.random();x=bx*(1-t)+end[0]*t+r.gauss(0,21);y=by*(1-t)+end[1]*t+r.gauss(0,17)
            a=r.uniform(-2.8,2.8);sz=r.uniform(5,13);dx,dy=math.cos(a)*sz,math.sin(a)*sz
            shade=int(r.uniform(42,107));col=(shade+7,shade+13,round(shade*.65),255)
            d.polygon([(x-dx,y-dy),(x+dy*.42,y-dx*.42),(x+dx,y+dy),(x-dy*.4,y+dx*.4)],fill=col)
    leaf.save(target/"foliage.png",optimize=True)
    n=noise(rng,(512,512),14);streak=cv2.resize(rng.random((3,65)).astype("float32"),(512,512),interpolation=cv2.INTER_CUBIC)
    glass=np.zeros((512,512,3),np.float32)
    for i,c in enumerate([40,54,58]):glass[:,:,i]=c+(1-yy)*29+n*5+streak*11+(np.sin(yy*220)>0)*3
    save_rgb(glass,target/"glass.jpg")

def build_materials(target):
    def texture(file):return 'res://assets/street/surfaces/'+file
    for name,(surface,tint,repeat,strength) in FINISHES.items():
        lines=['[gd_resource type="StandardMaterial3D" format=3]','']
        if surface:
            file=surface+(".png" if surface in ("foliage","marks") else ".jpg")
            lines.append(f'[ext_resource type="Texture2D" path="{texture(file)}" id="1"]')
        if strength:
            for i,typ in enumerate(["n","r"],2):lines.append(f'[ext_resource type="Texture2D" path="{texture(surface+"_"+typ+".jpg")}" id="{i}"]')
        # Godot 的 Color 属性按 sRGB 接收；照片提供中高频细节。
        color=tuple(bytes.fromhex(tint[1:]));lines+=['','[resource]',f'albedo_color = Color({color[0]/255:.4f}, {color[1]/255:.4f}, {color[2]/255:.4f}, 1)','vertex_color_use_as_albedo = true','vertex_color_is_srgb = true','roughness = 0.89']
        if surface:lines+=['albedo_texture = ExtResource("1")','texture_filter = 5']
        if strength:lines+=['normal_enabled = true',f'normal_scale = {strength}','normal_texture = ExtResource("2")','roughness_texture = ExtResource("3")']
        if name=="Glass":lines+=['metallic = 0.35','metallic_specular = 0.7']
        if name in ("Steel","Oxide","Roof","Iron"):lines+=['metallic = 0.24']
        if name=="Stain":lines+=['transparency = 1','cull_mode = 2','render_priority = 1']
        if name=="Foliage":lines+=['transparency = 2','alpha_scissor_threshold = 0.38','cull_mode = 2']
        if name=="Pilot":lines+=['emission_enabled = true','emission = Color(0.96, 0.46, 0.15, 1)','emission_energy_multiplier = 2.0']
        (ASSETS/"finishes"/(name+".tres")).write_text('\n'.join(lines)+'\n',encoding="utf8",newline="\n")
    (ASSETS/"finishes/catalog.json").write_text(json.dumps(FINISHES,ensure_ascii=False,indent=2),encoding="utf8",newline="\n")

if __name__=="__main__":
    parser=argparse.ArgumentParser();parser.add_argument("cache",type=Path);cache=parser.parse_args().cache
    target=ASSETS/"surfaces";target.mkdir(parents=True,exist_ok=True);(ASSETS/"finishes").mkdir(exist_ok=True)
    surfaces(cache,target);print_sheet(cache,target);detail_sheets(target);build_materials(target)
    lines=["# 街区表面来源","","以下扫描材质和天空由 Poly Haven 以 CC0（公共领域贡献）提供。游戏使用经缩放、调色的派生贴图。","","[Poly Haven 许可](https://polyhaven.com/license)",""]
    for n in [*SURFACES.values(),"kloppenheim_06_puresky"]:lines.append(f"- [{n}](https://polyhaven.com/a/{n})")
    lines+=["","店牌、寻人启事、通知、污渍与枝叶图集为本项目制作。"]
    (ASSETS/"SOURCES.md").write_text('\n'.join(lines)+'\n',encoding="utf8",newline="\n")
