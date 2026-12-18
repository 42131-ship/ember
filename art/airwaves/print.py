"""Build the City South title art from the project's own panorama. Python, numpy, Pillow.

No system fonts, downloaded art or rendered menu text. Coordinates on the skyline are
in pixels of the original 1600x900 plate; the near rig is a separate parallax layer.
"""
from pathlib import Path
from io import BytesIO
import re, base64, hashlib, random, math, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT/'mobile/assets/airwaves'
OUT.mkdir(parents=True, exist_ok=True)
r = random.Random(20160638)
rng = np.random.default_rng(202)


def grain(w, h, scale):
    small = rng.normal(size=(max(2, h // scale), max(2, w // scale))).astype('f')
    return np.asarray(Image.fromarray(small).resize((w, h), Image.Resampling.BICUBIC))


def byte(a):
    return np.clip(a, 0, 255).astype('uint8')


def plate():
    html = (ROOT/'docs/历史/余烬_早期概念设计.html').read_text(encoding='utf-8')
    raw = base64.b64decode(re.search(r'<img[^>]+src="data:image/jpe?g;base64,([^"]+)"', html)[1])
    assert hashlib.sha256(raw).hexdigest() == '24a10301eeedd0d894c3056805ae05ab8def2f35dd68c187dd283a1d6ab95511'
    old = Image.open(BytesIO(raw)).convert('RGB')
    w, h = old.size
    y, x = np.mgrid[:h, :w].astype('f')
    pic = np.asarray(old, dtype='f')
    # Clear the bottom trim, keep the original grey-blue air and the tower already at 1094.
    warm = np.maximum(0, (pic[:, :, 0]-pic[:, :, 2])/105)
    glow = np.exp(-((x-1125)/340)**2 - ((y-169)/148)**2)
    dust = grain(w,h,85)*.14 + grain(w,h,31)*.09 + grain(w,h,7)*.04
    smoke = np.zeros_like(x)
    for cx, base, width, lean in [(764,369,25,139),(1296,342,18,105),(1510,286,13,109)]:
        a = np.clip((base-y)/320, 0, 1)
        off = x - cx - lean*a**1.37 - dust*140*a - np.sin(a*30)*8
        smoke += np.exp(-(off/(width+a*146))**2) * np.clip(a*17,0,1)*(1-a)*(.77+dust)
    pic = (pic - 56)*1.13 + [53,57,59]
    pic += (warm*.48+glow)[:, :, None]*[37,-8,-28]
    pic += (np.clip(warm-.7,0,1) * (y>330))[:, :, None]*[37,3,-19]
    pic += (grain(w,h,1)*1.45)[:, :, None]
    pic = pic*(1-smoke[:, :, None]*.78)+smoke[:, :, None]*[14,18,23]
    ink = np.clip((805-x)/680,0,1)
    ink = .92*ink**2*(3-2*ink)
    bottom = np.clip((y-570)/331,0,1)**2
    keep = (1-ink)*(1-.93*bottom)*(1-.43*np.clip((x-1410)/188,0,1))
    pic = pic*keep[:,:,None]+(1-keep[:,:,None])*[9,18,23]
    bg = Image.fromarray(byte(pic))
    # Backlit aerial service cage on the existing distant tower.
    d = ImageDraw.Draw(bg, 'RGBA')
    d.line((1094,121,1094,67),fill=(41,44,45,227),width=2)
    for yi in (88,98,107):
        d.line((1089,yi,1100,yi-1),fill=(56,51,48,231),width=2)
    for i in range(38):
        a, b = r.choice([(765,367),(1297,340),(1510,286)])
        x0, y0 = r.gauss(a,14),r.gauss(b,4)
        d.line((x0,y0,x0+1,y0-r.uniform(2,9)),(255,r.randint(80,170),48,r.randint(42,190)),r.randint(1,3))
    bg.save(OUT/'blackout.jpg',quality=96,subsampling=0,optimize=True)


def rigging():
    # Damaged roof relay at camera right: unequal trusses, empty porcelain insulators,
    # a severed feed line, coax loop, ladder, birds. The city remains visible through it.
    s = 3
    im = Image.new('RGBA',(1000*s,900*s))
    d = ImageDraw.Draw(im)
    tar, steel, rim = '#091317','#172328','#744b35'
    def line(x1,y1,x2,y2,w=1,c=tar):
        d.line(((x1-600)*s,y1*s,(x2-600)*s,y2*s),c,max(1,round(w*s)))
    def sag(a,b,drop,w=1.6,c=tar):
        x,y = a
        for t in np.linspace(0,1,65)[1:]:
            u = a[0]*(1-t)+b[0]*t
            v = a[1]*(1-t)+b[1]*t+4*t*(1-t)*drop
            line(x,y,u,v,w,c)
            x,y = u,v
    sag((720,-28),(1435,121),103,1.3,steel)
    sag((737,-39),(1435,128),108,2.6)
    sag((610,-41),(1446,169),87,1)
    sag((1453,202),(1650,92),41,3)
    sag((1466,297),(1645,278),41,2)
    for x,y,l in [(1415,145,112),(1419,178,151),(1434,304,74)]:
        sag((x,y),(x-13,y+l),-17,2)
        line(x-13,y+l,x-16,y+l-5,1.6)
    for y,half in [(127,39),(177,62),(298,53)]:
        for i in range(-half,half,17):
            if -17<i<20: continue
            x=1448+i
            line(x,y,x,y-14,2.5)
            for j in (5,8,11): line(x-3,y-j,x+3,y-j,2)
        line(1448-half,y,1448+half,y,6)
        line(1448-half+4,y+1,1448,y+24,3)
        line(1448,y+24,1448+half-2,y+1,3)
        line(1448-half,y-3,1448+half,y-3,1,rim)
    line(1448,56,1448,508,4)
    line(1448,56,1442,12,2)
    def width(y): return 8 + max(0,y-92)**1.45*.005
    y=88
    for h in (35,41,47,57,68,74,87,108,128,145,165):
        z=y+h
        for sign in (-1,1):
            x = 1448 + sign * width(y)
            end = 1448+sign*width(z)
            line(x,y,end,z,5+y*.009)
            line(x-2,y,end-2,z,1,rim if sign==-1 and y<337 else steel)
            line(x,y,1448*2-end,z,1.5+y*.007)
            line(x,y,1448*2-x,y,2.5+y*.008)
        y=z
    for y in range(247,871,14): line(1448,y,1468,y,2.7)
    line(1468,245,1468,912,3.5)
    sag((1449,243),(1382,510),78,4)
    sag((1382,510),(1435,622),48,4)
    sag((1448,299),(1605,704),223,6)
    for x,y in [(951,104),(968,92),(976,116),(1007,105),(979,97),(1196,216),(1209,212)]:
        line(x-5,y-2,x,y,1.2,steel)
        line(x,y,x+4,y-4,1.4,steel)
    im.resize((1000,900),Image.Resampling.LANCZOS).save(OUT/'relay.png',optimize=True)


def lettering():
    # Optical, not font-derived: each stroke is a cubic path with varying brush pressure.
    s=2
    w,h=1280,564
    a=Image.new('L',(w*s,h*s))
    def draw(mask,points,widths):
        d=ImageDraw.Draw(mask)
        pts=np.array(points)
        for k in range(57):
            shift=r.uniform(-.51,.51)
            start,end = r.uniform(-.03,.043), r.uniform(.94,1.034)
            line=[]
            for t in np.linspace(start,end,40):
                q=1-t
                center=np.array((q**3,3*q*q*t,3*q*t*t,t**3)) @ pts
                tang=np.array((-q*q,q*q-2*q*t,2*q*t-t*t,t*t)) @ pts
                n=np.array([-tang[1],tang[0]])/max(.01,np.linalg.norm(tang))
                span=np.interp(t,[0,.34,.77,1],widths)
                x,y = center+n*(shift*span+r.gauss(0,.72))
                line.append(((x+(260-y)*.064)*s,y*s))
            d.line(line,255 if k<45 else r.randint(165,255),r.randint(3,9)*s)
    # 余：人字头的撇和捺分别切进中宫；钩与两点留白。
    strokes=[([(329,38),(272,134),(170,208),(35,261)], [71,65,42,1]),
             ([(304,78),(424,172),(485,180),(599,206)],[22,52,65,8]),
             ([(212,226),(277,221),(353,207),(427,198)],[21,39,34,17]),
             ([(109,327),(218,304),(408,281),(529,276)],[34,50,41,11]),
             ([(320,223),(326,290),(333,487),(314,504)],[40,51,65,47]),
             ([(322,507),(294,513),(257,487),(220,455)],[61,45,26,1]),
             ([(211,355),(174,406),(125,442),(74,469)],[50,54,38,1]),
             ([(406,344),(445,355),(501,388),(532,443)],[9,37,55,27]),
             # 烬：火 + 尽；两处短横错开，右捺长出，底部两点逐级放大。
             ([(623,175),(637,201),(654,248),(624,282)],[7,33,43,20]),
             ([(808,151),(790,189),(762,221),(714,256)],[46,40,31,2]),
             ([(709,64),(720,229),(713,366),(563,491)],[52,53,51,1]),
             ([(697,311),(723,334),(766,362),(775,400)],[17,34,48,9]),
             ([(832,109),(933,93),(1039,78),(1125,69)],[19,49,43,50]),
             ([(1112,65),(1113,102),(1097,169),(1081,211)],[54,58,50,36]),
             ([(870,216),(914,215),(1006,196),(1093,182)],[29,36,42,31]),
             ([(865,105),(868,254),(854,343),(760,470)],[44,59,46,3]),
             ([(977,205),(1045,304),(1126,339),(1254,366)],[27,53,73,2]),
             ([(940,305),(966,319),(990,330),(1012,360)],[17,47,48,14]),
             ([(885,424),(942,435),(1019,459),(1068,503)],[10,50,63,17])]
    for path,widths in strokes: draw(a,path,widths)
    blaze=Image.new('L',a.size)
    draw(blaze,[(589,526),(778,482),(1007,452),(1235,418)],[5,18,10,1])
    for i in range(82):
        x,y=r.randrange(520,1250),r.randrange(375,555)
        if abs(y-535+(x-560)*.16)<r.randrange(7,55):
            ImageDraw.Draw(blaze).ellipse((s*x,s*y,s*x+r.randrange(3,22),s*y+r.randrange(3,9)),255)
    grit = grain(w,h,2)*.74+grain(w,h,6)*.6+grain(w,h,20)*.35
    erase=Image.new('L',(w,h))
    for i in range(1380):
        x,y=r.randrange(w),r.randrange(h)
        length=r.expovariate(.088)
        ImageDraw.Draw(erase).line((x,y,x+length,y-length*r.uniform(.05,.35)),r.randint(40,247),r.randint(1,3))
    alpha=np.asarray(a.resize((w,h),Image.Resampling.LANCZOS),float)
    holes=np.clip(1.925-grit,0,1)*(1-np.asarray(erase)/255)
    orange=np.array(blaze.resize((w,h),Image.Resampling.LANCZOS))/255
    shade=grain(w,h,3)*6+grain(w,h,82)*4
    pigment=np.array([238,228,204])+shade[:,:,None]
    pigment += (np.array([251,106,42])-pigment)*orange[:,:,None]
    logo=Image.fromarray(byte(np.dstack((pigment,np.maximum(alpha,orange*255)*holes))))
    logo.save(Path(__file__).with_name('brush.png'), optimize=True)
    logo.resize((768,338),Image.Resampling.LANCZOS).save(OUT/'title.png',optimize=True)


def cutout(kind):
    tape = kind=='tape'
    w,h = (568,103) if tape else (840,142)
    y,x=np.mgrid[:h,:w]
    pale=kind!='metal'
    base=[203,175,129] if tape else [235,200,147] if pale else [35,44,45]
    fleck=grain(w,h,1)*6+grain(w,h,7)*4+grain(w,h,67)*5
    fleck+=rng.normal(size=(h,1))*1.8
    edge=np.minimum(np.minimum(x,w-x),np.minimum(y,h-y))
    ox=np.clip((grain(w,h,14)+grain(w,h,5)*.4)*.62-edge/19+.35,0,1)
    pic=np.array(base)+fleck[:,:,None]
    pic+=(np.array([119,60,33])-pic)*ox[:,:,None]*.85
    col=Image.fromarray(byte(pic))
    d=ImageDraw.Draw(col,'RGBA')
    for i in range(400):
        xx,yy=r.randrange(w),r.randrange(h)
        d.line((xx,yy,xx+r.expovariate(.061),yy+r.gauss(0,1.4)),(225,215,185,r.randrange(8,44)),r.randrange(1,3))
    if not tape:
        d.line((1,5,w-4,5),(242,222,191,95),2)
        d.line((2,h-6,w-2,h-6),(9,16,19,178),3)
        for xx,yy in [(w-29,27),(w-29,h-27)]:
            d.ellipse((xx-8,yy-6,xx+8,yy+9),(225,207,173,100))
            d.ellipse((xx-8,yy-8,xx+8,yy+7),(12,18,18,192))
            d.ellipse((xx-5,yy-5,xx+4,yy+3),(107,97,83,255))
            d.line((xx-4,yy+2,xx+3,yy-3),(12,18,19,232),2)
        for j in range(3):
            u=16+13*j
            d.polygon([(u,80),(u+12,57),(u+21,57),(u+9,80)],(130,43,24,219) if pale else (241,121,57,208))
    cut=grain(w,h,7)+rng.normal(size=(h,w))*.46
    alpha=byte(255*(edge-2.1-cut))
    if tape:
        alpha=byte(255*(np.minimum(edge-2,np.minimum(x,w-x)-14)-4*cut))
    col.putalpha(Image.fromarray(alpha))
    col.resize((w//2,h//2),Image.Resampling.LANCZOS).save(OUT/(kind+'.png'),optimize=True)


def carrier():
    # Narrow-band static, wind in a suspended wire and an intermittent contact tone.
    rate=16000
    t=np.arange(rate*16)/rate
    fade=np.clip(np.minimum(t,16-t)/.36,0,1)
    noise=rng.normal(size=len(t))
    def low(n): return np.convolve(noise,np.ones(n)/n,'same')
    def tone(f): return np.sin(2*math.pi*f*t)
    def bump(a,b): return np.exp(-((t-a)/b)**2)
    squelch=bump(1.4,.28)+bump(2.14,.12)+bump(9.32,.5)+bump(12.6,.17)
    air=(low(94)-low(290))*(.47+.16*tone(.18))+.027*tone(89.0)+.019*tone(90.25)
    air+=(low(5)-low(24))*(.025+.19*squelch)+.075*(tone(721)*bump(1.52,.11)+tone(538)*bump(2.12,.083))
    with wave.open(str(OUT/'carrier.wav'),'wb') as out:
        out.setparams((1,2,rate,0,'NONE','NONE'))
        out.writeframes((np.clip(air*fade,-.86,.86)*32767).astype('<i2').tobytes())


if __name__=='__main__':
    plate()
    rigging()
    lettering()
    for material in ['tape','metal','paper']: cutout(material)
    carrier()
    print('AIRWAVES_PRINT_OK',OUT)
