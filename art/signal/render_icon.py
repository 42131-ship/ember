"""Original key art: the last transmission from Chengnan. Python, Pillow and NumPy only.

Draw in 1024 px poster coordinates. An extra 256 px on every side is real scenery,
not padding: Android moves the two 108 dp layers behind its 72 dp mask.
"""
import argparse
from pathlib import Path
import random

import numpy as np
from PIL import Image, ImageColor, ImageDraw, ImageFilter, ImageFont

ART = Path(__file__).resolve().parent
ASSETS = ART.parents[1] / 'mobile/assets/signal'
SIZE, BLEED, SS = 1536, 256, 2
LANCZOS = Image.Resampling.LANCZOS
WINDOW = (BLEED, BLEED, BLEED + 1024, BLEED + 1024)
STEEL, COAL, RUST = '#0b1c24', '#08161e', '#67322b'
AXIS = np.arange(SIZE, dtype='f') - BLEED
Y, X = AXIS[:, None], AXIS[None, :]


def rgb(color):
    return np.array(ImageColor.getrgb(color), dtype='f')


def resize(im, side):
    return im.resize((side, side), LANCZOS)


def saturate(x):
    return np.clip(x, 0., 1.)


def mix(a, b, weight):
    return a + (b - a) * saturate(weight)[..., None]


def noise(seed, width, height):
    field = np.random.default_rng(seed).standard_normal((height, width), dtype='f')
    return np.asarray(Image.fromarray(field).resize((SIZE, SIZE), Image.Resampling.BICUBIC))


def sky():
    # The cloud bank and the thin fingers of ash crossing the disc use different scales.
    bank = noise(1, 8, 13) + .55 * noise(2, 21, 36) + .25 * noise(3, 58, 94)
    bank += .12 * noise(4, 125, 216) + .055 * noise(5, 334, 487)
    ash = noise(6, 11, 78) + .47 * noise(7, 24, 170) + .24 * noise(8, 61, 310)
    radius = np.hypot(X - 517, Y - 483)
    flame = np.exp(-np.square((radius - 350) / 153))
    copper = mix(rgb('#ad3421'), rgb('#ff7930'), (Y + 12) / 608)
    soot = mix(rgb('#0b222e'), rgb('#4e3031'), (Y + 120) / 590)
    light = (677 - radius) / 270 + (Y - 360) / 820 + .21 * bank
    base = mix(soot, copper, light)
    base = mix(base, rgb('#ffa043'), .59 * flame + .044 * ash)
    # Hot ivory core. The ragged, eroded limb reads as a circle even in a 48 px crop.
    edge = 355 - radius + .8 * bank + .34 * ash + .4 * noise(10, 500, 720)
    sun = mix(rgb('#ffaf42'), rgb('#fff1bc'), (Y - 120) / 282)
    sun = mix(sun, rgb('#ff7626'), (Y - 485) / 302)
    sun = mix(sun, rgb('#ff9626'), .28 - edge / 125)
    base = mix(base, sun, edge + .5)
    wisps = saturate(.6 * ash + .36 * bank + .10 * noise(11, 110, 620) - .45)
    wisps *= saturate((np.abs(X - 508) - 96) / 238 + (Y - 620) / 480)
    base = mix(base, rgb('#db4c24'), wisps * .56)
    # Two walls of smoke, blown to the left above the skyline.
    plumes = (np.abs(X - 532 + (Y - 430) * .16) - 411) / 135 + .31 * bank
    plumes += .12 * ash + .14 - .42 * np.cos((Y - 337) / 111)
    smoke = (-57 - Y + .19 * (X - 530) + 57 * bank + 21 * ash) / 80
    base = mix(base, soot, .87 * saturate(plumes + np.maximum(0, smoke)))
    base = mix(base, rgb('#0c202a'), .80 * saturate((radius - 471 + 14*bank) / 233))
    return Image.fromarray(np.clip(base, 0, 255).astype('uint8')).convert('RGBA')


class Ink:
    """Poster-space drawing; only the ruined steelwork shares the tower's list."""
    def __init__(self, lean=False):
        self.paper = Image.new('RGBA', (SIZE * SS, SIZE * SS))
        self.draw = ImageDraw.Draw(self.paper)
        self.tilt = .069 if lean else 0

    def point(self, x, y):
        return (round((x + BLEED - self.tilt * (y - 512)) * SS),
                round((y + BLEED + self.tilt * (x - 512)) * SS))

    def poly(self, color, *points):
        self.draw.polygon([self.point(*p) for p in points], fill=color)

    def box(self, color, x, y, w, h):
        self.poly(color, (x, y), (x+w, y), (x+w, y+h), (x, y+h))

    def line(self, color, width, *points):
        self.draw.line([self.point(*p) for p in points], fill=color,
                       width=round(SS * width), joint='curve')

    def cable(self, color, width, start, bend, end):
        def pos(t):
            return tuple((1-t)**2*a + 2*t*(1-t)*b + t*t*c for a, b, c in zip(start, bend, end))
        self.line(color, width, *(pos(i / 64) for i in range(65)))

    def image(self):
        return resize(self.paper, SIZE)


def skyline(seed, floor, ink, face, low, high):
    rng = random.Random(seed)
    s = Ink()
    x = -BLEED - 20
    while x < SIZE - BLEED:
        width = rng.randint(low, high)
        roof = floor - rng.uniform(.35, 1.8) * width - max(0, abs(x - 510)-193) * .32
        # Ruptured roof slabs, elevator houses, rebar; no repeated window grids.
        s.box(ink, x, roof, width+1, 1310-roof)
        s.box(face, x+width*.75, roof+6, width*.25, 124)
        for i in range(5):
            span = rng.uniform(.04, .36) * width
            a = x + rng.random() * (width-span)
            b = roof - rng.uniform(2, .31*width)
            s.box(ink, a, b, span, roof-b+2)
            if i == 1:
                s.line(ink, max(1, width*.033), (a, b), (a+3, b-rng.uniform(.12, .63)*width))
        x += width
    return s.image()


def city():
    back = sky()
    back.alpha_composite(skyline(20, 749, '#ba4828', '#e06629', 16, 48))
    back.alpha_composite(skyline(19, 811, '#70312a', '#8d3b27', 35, 78))
    s = Ink()
    # A broken residential block frames the left; a narrow, tilting stairwell the right.
    wall, plane = '#1d252b', '#3e2829'
    s.poly(wall, (-270, 333), (49, 417), (48, 437), (93, 443), (101, 483),
           (150, 501), (149, 533), (129, 549), (142, 577), (164, 586), (179, 727),
           (252, 719), (253, 862), (-270, 922))
    s.poly(plane, (97, 487), (150, 501), (149, 533), (129, 549), (142, 577),
           (164, 586), (179, 727), (136, 795))
    for i in range(4):
        y = 566 + 41*i
        s.line('#68332a', 3, (105+i*4, y), (148+i*5, y-2))
        s.box(wall, 125+3*i, y+10, 16, 21)
    s.line(wall, 7, (67, 508), (64, 401), (49, 378))
    s.line(wall, 4, (90, 470), (88, 414), (106, 390))
    s.line(wall, 3, (68, 415), (154, 448))
    s.poly(wall, (1288, 389), (1005, 449), (1009, 491), (941, 517), (944, 544),
           (916, 550), (923, 580), (897, 590), (914, 652), (881, 682), (807, 693),
           (832, 828), (1288, 905))
    s.poly(plane, (941, 517), (944, 544), (916, 550), (923, 580), (897, 590),
           (914, 652), (881, 682), (897, 747), (974, 777))
    for i in range(3):
        s.box('#121f27', 926+i*7, 581+i*43, 15, 25)
    s.line(wall, 6, (964, 550), (941, 476), (939, 498))
    s.line(wall, 4, (955, 503), (900, 467))
    # Distant live fires are very small; the beacon remains the brightest point of steel.
    for x, y, length in [(128,619,10), (158,703,4), (944,631,11), (936,610,6), (817,705,9)]:
        s.box('#fa6325', x, y, length, 6)
        s.box('#ffb142', x, y, length/2, 3)
    back.alpha_composite(s.image())
    return back


def structure(mono=False):
    s = Ink(lean=True)
    # Asymmetric VHF whip, repaired once below the obstruction light.
    s.poly(STEEL, (499, 85), (525, 85), (532, 230), (491, 230))
    s.box(STEEL, 490, 118, 44, 11)
    s.box(STEEL, 488, 196, 48, 15)
    s.poly(COAL, (489, 211), (536, 211), (555, 394), (466, 394))
    s.box(STEEL, 475, 239, 74, 13)
    s.box(STEEL, 444, 274, 112, 18)
    s.line(STEEL, 12, (447, 284), (484, 335))
    s.poly(COAL, (405, 206), (438, 199), (453, 314), (422, 321))
    if not mono:
        s.line(RUST, 5, (407, 207), (424, 317))
        s.line(RUST, 5, (493, 223), (480, 339))
        s.box('#ee3921', 497, 67, 30, 32)
        s.box('#fff3b0', 501, 71, 22, 21)
        s.box(COAL, 496, 96, 32, 7)
        s.cable(STEEL, 5, (437, 293), (432, 393), (506, 330))
    else:
        s.box(STEEL, 495, 69, 34, 32)

    # Deep parabolic receiving dish in profile. The slung feed is a real cut-out.
    s.line(COAL, 29, (544, 373), (601, 291))
    s.line(COAL, 18, (623, 314), (613, 374))
    s.line(STEEL, 14 if mono else 7, (565, 216), (682, 205), (697, 326))
    s.line(COAL, 22 if mono else 14, (608, 282), (680, 208))
    s.poly(STEEL, (657, 210), (685, 181), (707, 202), (679, 231))
    s.poly(COAL, (562, 199), (579, 210), (651, 270), (704, 316), (707, 328),
           (690, 336), (658, 340), (626, 334), (599, 320), (576, 294), (564, 267),
           (558, 235))
    if not mono:
        s.poly(RUST, (563, 206), (599, 246), (692, 321), (654, 297), (592, 245))
        s.line('#87412b', 3, (565, 204), (645, 266), (703, 319))
        s.box(STEEL, 524, 307, 32, 48)
        s.line(STEEL, 7, (457, 372), (455, 334), (563, 334), (569, 373))

    # Two open X bays hold hot sky, even after the far truss disappears at 48 px.
    s.poly(STEEL, (439, 392), (482, 393), (375, 804), (310, 805))
    s.poly(STEEL, (542, 393), (585, 392), (714, 805), (649, 804))
    if not mono:
        s.poly(RUST, (440, 411), (450, 411), (327, 799), (316, 800))
        s.poly(RUST, (549, 422), (554, 413), (662, 779), (645, 782))
        for x, end in [(445, 334), (578, 689)]:
            s.line(COAL, 9, (x, 416), (end, 793))
    for a, b, c, d, w in [(457, 416, 407, 565, 26), (410, 575, 343, 790, 35)]:
        s.line(COAL, w+4*mono, (a, b), (1024-c, d))
        s.line(COAL, w+4*mono, (1024-a, b), (c, d))
    s.poly(COAL, (379, 552), (645, 552), (649, 583), (376, 583))
    s.line(STEEL, 22, (360, 393), (431, 459))
    s.line(STEEL, 22, (666, 393), (592, 459))
    s.box(COAL, 334, 364, 356, 40)
    s.box(STEEL, 403, 402, 205, 21)
    if not mono:
        s.line(STEEL, 7, (620, 369), (620, 336), (691, 336), (685, 366))
        s.line(STEEL, 6, (356, 372), (352, 338), (491, 338))
        for i in (391, 423, 652):
            s.box(COAL, i, 337, 6, 30)
        s.box('#67322b', 335, 365, 145, 6)
        s.box('#8a4027', 389, 553, 69, 5)
        s.box('#1c2a2d', 482, 382, 177, 9)
        s.box('#8e3e26', 653, 366, 37, 5)

    # A ripped cloth tied to the railing blows towards the dead part of town.
    s.poly('#ac2117', (386, 340), (356, 327), (306, 309), (263, 310), (220, 327),
           (173, 318), (192, 341), (225, 356), (158, 362), (203, 381), (256, 381),
           (312, 364), (357, 374), (383, 359))
    if not mono:
        s.poly('#f1451b', (384, 342), (303, 311), (266, 312), (218, 332),
               (177, 320), (206, 342), (264, 344), (310, 326), (358, 358))
        s.poly('#741e1a', (262, 352), (317, 335), (382, 354), (313, 355), (256, 381), (216, 377))
        s.poly('#f1421a', (376, 359), (340, 375), (309, 400), (276, 407), (311, 390), (333, 367))
        s.box('#d33018', 377, 340, 13, 28)
    else:
        s.poly(STEEL, (275, 776), (458, 770), (580, 792), (756, 777), (724, 822),
               (356, 822), (277, 811))
    return s.image()


def land():
    s = Ink(lean=True)
    # The bridle is snapped on the right: three loose strands and a separate free end.
    s.cable(STEEL, 10, (-260, 212), (136, 607), (342, 384))
    s.cable(STEEL, 5, (-240, 318), (50, 509), (367, 379))
    s.cable(COAL, 11, (684, 383), (717, 549), (828, 557))
    s.line(COAL, 4, (817, 556), (833, 561), (849, 554))
    s.line(STEEL, 4, (821, 555), (835, 549), (844, 543))
    s.cable(COAL, 8, (686, 395), (680, 511), (742, 557))
    s.line(COAL, 4, (741, 557), (740, 563), (747, 571))
    s.cable(STEEL, 9, (1265, 91), (969, 473), (894, 488))
    s.line(STEEL, 4, (899, 485), (875, 489), (865, 497))
    s.cable(COAL, 6, (333, 389), (285, 538), (326, 605))
    s.line(COAL, 3, (324, 598), (323, 612), (331, 620))
    s.cable(STEEL, 4, (415, 210), (383, 253), (397, 315))
    s = s.image()
    s.alpha_composite(structure())
    # Foreground rubble belongs to the same moving plane as the steel, including the feet.
    r = Ink()
    r.poly(STEEL, (-344, 566), (42, 641), (91, 642), (114, 703), (155, 720),
           (177, 751), (246, 744), (273, 779), (348, 762), (441, 781), (512, 768),
           (587, 792), (670, 777), (715, 794), (779, 744), (823, 749), (872, 677),
           (914, 696), (954, 654), (1100, 610), (1290, 555), (1290, 1300), (-344, 1300))
    r.poly(COAL, (-290, 750), (38, 686), (192, 802), (341, 796), (465, 818),
           (600, 807), (701, 833), (824, 776), (960, 720), (1320, 703), (1320, 1320), (-290, 1320))
    r.line(COAL, 17, (109, 747), (193, 673), (252, 674))
    r.line(COAL, 10, (120, 777), (199, 690), (245, 699))
    r.line(COAL, 19, (779, 781), (839, 647), (831, 637))
    r.line(COAL, 6, (790, 776), (865, 662))
    rng = random.Random(43)
    for i in range(68):
        x = rng.randint(-100, 1140)
        y = 811 + rng.randint(-27, 58) - .43 * max(0, abs(x-507) - 194)
        span = rng.randint(13, 87)
        r.poly(rng.choice([COAL, '#14232a', STEEL]), (x-span, y+8), (x+7, y-24), (x+span, y+14), (x, y+43))
    rubble = r.image()
    # A smouldering seam casts a low, mottled bounce onto the broken concrete.
    fissure = np.exp(-np.square((X-193)/121) - np.square((Y-826)/65))
    fissure += .69 * np.exp(-np.square((X-799)/129) - np.square((Y-802)/74))
    glow = fissure * saturate(.55 + .23*noise(26, 48, 90) + .14*noise(27, 166, 270))
    debris = np.array(rubble)
    debris[..., :3] = np.clip(debris[..., :3] + rgb('#ad2903') * glow[..., None], 0, 255)
    s.alpha_composite(Image.fromarray(debris))
    return s


def embers():
    # Wind carries hot flakes across the foot of the tower. A few nearby flakes are
    # deliberately large so this remains a burning city, not a postcard, at 48 px.
    rng = random.Random(33)
    glow = Ink()
    sparks = Ink()
    large = [(103, 742, 48), (205, 814, 33), (236, 674, 16), (282, 877, 55),
             (375, 831, 20), (448, 936, 26), (538, 861, 32), (654, 895, 18),
             (766, 804, 52), (851, 730, 24), (923, 854, 62), (953, 535, 19)]
    small = [(rng.uniform(-80, 1110), min(1180, rng.gauss(897, 114)),
              2 + 15 * rng.random()**3) for _ in range(146)]
    small += [(rng.choice([rng.uniform(-55, 155), rng.uniform(863, 1065)]),
               rng.uniform(96, 746), rng.uniform(2, 12)) for _ in range(38)]
    for x, y, length in small + large:
        dx = length * rng.uniform(-1.1, -.25)
        width = length * rng.uniform(.14, .4)
        color = rng.choice(['#fc5722', '#c53a16', '#ff8122', '#f44e18'])
        glow.line('#ff380f', width * 1.7, (x, y), (x+dx, y-length))
        sparks.poly(color, (x, y), (x+dx*.5-width, y-length*.4), (x+dx, y-length),
                    (x+dx*.33+width*.3, y-length*.5))
        if length >= 16:
            sparks.line('#ffcc55', max(2, width*.36), (x+dx*.4, y-length*.39),
                        (x+dx, y-length))
    glow.box('#ff3115', 518, 58, 47, 49)
    bloom = Image.new('RGBA', (SIZE, SIZE), '#ff470e')
    bloom.putalpha(glow.image().getchannel('A').filter(ImageFilter.GaussianBlur(14)))
    # Re-strike the hot lamp over the halo: never tint the core the same red as the sky.
    lamp = Ink(lean=True)
    lamp.box('#fff0a4', 501, 71, 22, 21)
    bloom.alpha_composite(lamp.image())
    bloom.alpha_composite(sparks.image())
    return bloom


def grain(im, seed):
    """Warm lithographic grain and coal flecks, applied before making any variants."""
    pixels = np.array(im)
    paper = noise(seed, SIZE, SIZE)
    dark = pixels[..., 0] < 70
    change = (2.3 + ~dark * 2.2) * (paper + .7 * noise(seed+1, 387, 429))
    change -= (paper > 2.28) * (~dark) * 22
    pixels[..., :3] = np.clip(pixels[..., :3] + change[..., None], 0, 255)
    return Image.fromarray(pixels)


def mask(kind):
    # 108 dp layers at 4 px/dp; the visible 72 dp window is 288 x 288.
    p = (np.arange(288 * 3, dtype='f') + .5) / (144*3) - 1
    x, y = p[None, :], p[:, None]
    if kind == 'squircle':
        inside = x**4 + y**4 <= 1
    else:
        radius = {'round': .42, 'circle': 1, 'drop': np.where((x>0) & (y>0), .26, 1)}[kind]
        inside = (np.maximum(0, abs(x) + radius-1)**2 +
                  np.maximum(0, abs(y) + radius-1)**2 <= radius**2)
    return resize(Image.fromarray(inside.astype('uint8') * 255), 288)


MASKS = {name: mask(name) for name in ['circle', 'round', 'squircle', 'drop']}


def masked(im, stencil, side):
    visible = im.crop((72, 72, 360, 360)).convert('RGBA')
    visible.putalpha(stencil)
    return resize(visible, side)


def proof(store, bg, fg, mono):
    board = Image.new('RGB', (1248, 640), '#101e25')
    draw = ImageDraw.Draw(board)
    draw.rectangle((608, 0, 1248, 640), fill='#1a2c34')
    draw.rectangle((608, 449, 1248, 640), fill='#f2dfc0')
    font = ImageFont.load_default(size=15)
    for x, y, title, color in [(48, 28, '512    /    STORE', '#ffb164'),
                               (648, 28, 'ANDROID    /    72 dp', '#ffb164'),
                               (648, 265, 'MONOCHROME', '#e4d6bd'),
                               (624, 482, '48 px', STEEL), (624, 554, '32 px', STEEL)]:
        draw.text((x, y), title, font=font, fill=color)
    board.paste(store, (48, 64))
    full = Image.alpha_composite(bg.convert('RGBA'), fg)
    theme = Image.new('RGB', bg.size, '#deb780')
    theme.paste('#482714', (0, 0, 432, 432), mono.getchannel('A'))
    for i, stencil in enumerate(MASKS.values()):
        for im, side, y in [(full, 128, 126), (theme, 96, 362), (full, 48, 493), (full, 32, 565)]:
            sample = masked(im, stencil, side)
            board.paste(sample, (704+149*i-side//2, y-side//2), sample)
    return board


def render():
    bg = grain(city(), 46)
    fg = land()
    fg.alpha_composite(embers())
    fg = grain(fg, 51)
    master = Image.alpha_composite(bg, fg).crop(WINDOW).convert('RGB')
    store = resize(master, 512)
    layer = resize(fg, 432)
    backdrop = resize(bg.convert('RGB'), 432)
    mono = Image.new('RGBA', (432, 432), 'white')
    mono.putalpha(resize(structure(True).getchannel('A'), 432))
    return {
        ART / 'signal_1024.png': master,
        ART / 'taptap_512.png': store,
        ART / 'icon_proof.png': proof(store, backdrop, layer, mono),
        ASSETS / 'app_256.png': resize(master, 256),
        ASSETS / 'main_192.png': resize(master, 192),
        ASSETS / 'adaptive_background_432.png': backdrop,
        ASSETS / 'adaptive_foreground_432.png': layer,
        ASSETS / 'adaptive_monochrome_432.png': mono,
    }


def verify_safe_disc(layer):
    y, x = np.nonzero(np.asarray(layer))
    # Use the outermost pixel corner, not the centre, even for a faint AA sample.
    radius = np.hypot(abs(x-215.5) + .5, abs(y-215.5) + .5).max()
    assert radius <= 132, 'Tower extends beyond the 66 dp safe disc.'
    for kind, stencil in MASKS.items():
        assert np.asarray(stencil)[y-72, x-72].min() == 255, kind
    print('Safe disc:', layer.getbbox(), f'radius {radius:.2f}/132 px')


def verify_connected(layer, side):
    # Isolated glints and cables were removed from the themed icon. At a 50% alpha
    # threshold, even the dish feed should still join the tower via an 8-neighbour path.
    tiny = resize(layer.crop((72, 72, 360, 360)), side)
    remaining = set(zip(*np.nonzero(np.asarray(tiny) > 128)))
    stack = [remaining.pop()]
    while stack:
        y, x = stack.pop()
        for i in range(y-1, y+2):
            for j in range(x-1, x+2):
                if (i, j) in remaining:
                    remaining.remove((i, j))
                    stack.append((i, j))
    assert not remaining, f'Floating monochrome detail at {side} px'


def protanopia_luminance(tile):
    # Machado et al., full protanopia matrix, in linear sRGB.
    c = np.asarray(tile.convert('RGB'), dtype='f') / 255
    linear = np.where(c <= .04045, c/12.92, ((c+.055)/1.055)**2.4)
    matrix = np.array([[.152286, 1.052583, -.204868], [.114503, .786281, .099216],
                       [-.003882, -.048116, 1.051998]])
    return saturate(linear @ matrix.T) @ np.array([.2126, .7152, .0722])


def verify(files):
    for path, src in files.items():
        with Image.open(path) as image:
            assert image.format == 'PNG' and image.size == src.size and image.mode == src.mode, path
            assert image.tobytes() == src.tobytes(), f'Stale pixels: {path}'
        print(path.name, src.size, src.mode, path.stat().st_size, 'bytes')
    assert files[ART / 'taptap_512.png'].mode == files[ART / 'signal_1024.png'].mode == 'RGB'
    mono = files[ASSETS / 'adaptive_monochrome_432.png']
    fg = files[ASSETS / 'adaptive_foreground_432.png']
    bg = files[ASSETS / 'adaptive_background_432.png']
    assert bg.mode == 'RGB' and fg.getchannel('A').getextrema() == (0, 255)
    assert mono.convert('RGB').getextrema() == ((255, 255),) * 3
    verify_safe_disc(mono.getchannel('A'))
    # Test the full-colour tower without its sacrificial cables, rubble and sparks.
    main = resize(structure().getchannel('A'), 432)
    verify_safe_disc(main)
    full = Image.alpha_composite(bg.convert('RGBA'), fg)
    expected = resize(files[ART / 'signal_1024.png'], 288)
    actual = full.crop((72, 72, 360, 360)).convert('RGB')
    error = np.mean(np.abs(np.array(expected, dtype='f') - np.asarray(actual)))
    assert error < 2, 'Visible field of the adaptive icon differs from the store image.'
    print(f'Adaptive vs. store mean channel error: {error:.3f}/255')
    for side in (32, 48):
        verify_connected(mono.getchannel('A'), side)
        # Compare the steel only with its immediate surroundings. The perimeter of the
        # icon includes unrelated dark corners and foreground buildings, not sky.
        shape = resize(main.crop((72, 72, 360, 360)), side)
        body = np.asarray(shape)
        nearby = np.asarray(shape.filter(ImageFilter.MaxFilter(1+2*(side//16)))) > 100
        for kind, stencil in MASKS.items():
            tile = masked(full, stencil, side)
            values = np.asarray(tile.convert('L'))
            steel = body > 220
            sky = (body < 15) & nearby & (np.asarray(tile.getchannel('A')) > 250)
            dark = np.median(values[steel])
            light = np.median(values[sky])
            assert light - dark > 95 and np.count_nonzero(steel) >= .06 * side**2, kind
            luma = protanopia_luminance(tile)
            contrast = (np.median(luma[sky])+.05) / (np.median(luma[steel])+.05)
            assert contrast >= 3, kind
            print(kind, f'{side}px silhouette {dark:.0f} / nearby {light:.0f}; protanopia {contrast:.2f}:1')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--check', action='store_true', help='Re-render in memory; compare all pixels without writing.')
    args = parser.parse_args()
    images = render()
    if not args.check:
        ASSETS.mkdir(parents=True, exist_ok=True)
        for location, image in images.items():
            image.save(location, compress_level=9)
    verify(images)
