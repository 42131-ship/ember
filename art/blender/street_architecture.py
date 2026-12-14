"""油站、骑楼式百货、筒子楼与沿街店面的构件、印刷品和使用痕迹。"""
def painted_sign(m,x,y,z,w,h,index,yaw=0):
    m.box(x,y,z,w+.12,h+.10,.12,"Steel",yaw=yaw)
    nx,nz=math.sin(yaw),math.cos(yaw)
    m.panel(x+nx*.073,y,z+nz*.073,w,h,"Print",sign_uv(index),yaw)
    for s in (-1,1):
        m.tube((x+s*w*.43*math.cos(yaw),y-h*.58,z-s*w*.43*math.sin(yaw)),
               (x+s*w*.43*math.cos(yaw)-nx*.35,y-h*.84,z-s*w*.43*math.sin(yaw)-nz*.35),.032)

def stain(m,x,y,z,w,h,style=0, yaw=0):
    m.panel(x,y,z,w,h,"Stain",region(style%2,style//2,2,2),yaw)

def notices(m,x,y,z,index,w=.48,h=.68):
    m.panel(x,y,z,w,h,"Print",paper_uv(index),lean=m.rng.uniform(-.075,.075))
    for side in (-1,1):
        m.box(x+side*w*.33,y+h*.48,z+.008,.13,.038,.013,"Canvas",tint=.88,roll=side*.17)

def pipe(m,x,z,height):
    m.tube((x,.13,z+.16),(x,.42,z),.074,"Oxide")
    m.tube((x,.42,z),(x,height,z),.069,"Oxide")
    for y in [.7,2.45,4.2,6.1,8.5,11.1]:
        if y>height:break
        m.tube((x,y,z),(x,y+.06,z),.085,"Steel")

def window(m,x,cy,z,w,h,bars=False,closed=False):
    # 深窗洞、带滴水边的窗台和有厚度的窗框；深色窗帘在玻璃后面。
    m.box(x,cy,z,w+.18,h+.18,.16,"Soot",.77)
    m.box(x,cy,z+.084,w-.04,h-.04,.024,"Glass",m.rng.uniform(.68,1.04))
    for side in (-1,1):
        m.box(x+side*(w-.06)/2,cy,z+.12,.062,h,.090,"Steel")
        m.box(x,cy+side*h*.5,z+.12,w,.054,.09,"Steel")
    m.box(x,cy-.045*h,z+.135,.048,h,.075,"Steel")
    m.box(x,cy+h*.23,z+.135,w,.038,.07,"Steel")
    if closed:
        m.box(x,cy+.05,z+.147,w-.12,h-.17,.035,"Shutter",.83)
    elif m.rng.random()<.58:
        for i in range(4):
            m.box(x-w*.27,cy+h*(.31-.105*i),z+.109,w*.36,.045,.023,"Canvas",.87)
    m.box(x,cy-h*.5-.095,z+.085,w+.34,.12,.40,"Cement",.86)
    if bars:
        for dx in range(max(4,int(w/.23))):
            u=(dx+.5)/max(4,int(w/.23))-.5
            m.tube((x+w*u,cy-h*.5,z+.35),(x+w*u,cy+h*.5,z+.35),.019,"Oxide",sides=5)
        for sy in (-.35,.31):
            m.box(x,cy+h*sy,z+.345,w+.10,.041,.043,"Oxide")
        for side in (-1,1):
            m.box(x+side*w*.5,cy,z+.22,.052,h,.31,"Steel")
    stain(m,x,cy-h*.5-.48,z-.004,w*1.06,.82,0)

def ac(m,x,y,z):
    m.box(x,y,z,.90,.57,.40,"Ivory",.8)
    m.tube((x+.12,y,z+.208),(x+.12,y,z+.24),.215,"Soot",sides=20)
    for i in range(-4,5):
        length=math.sqrt(max(.003,.21**2-(i*.044)**2))*2
        m.box(x+.12,y+i*.044,z+.254,length,.016,.016,"Steel",.78)
    for i in range(5):m.box(x-.3,y-.11+i*.052,z+.216,.14,.017,.02,"Steel",.72)
    for side in (-1,1):
        m.box(x+side*.31,y-.34,z-.01,.052,.062,.49,"Oxide")
    m.cable((x-.46,y-.12,z),(x-.62,y-.40,z-.18),.12,.023,"Ivory")

def parapet(m,w,d,height):
    for s in (-1,1):
        m.box(0,height+.12,s*d*.5,w+.35,.29,.20,"Cement",.88)
        m.box(s*w*.5,height+.12,0,.19,.29,d,"Cement",.88)
        m.box(0,height+.30,s*d*.5,w+.5,.073,.30,"Steel",.83)

def balcony(m,x,y,z,w):
    m.box(x,y,z+.39,w,.17,.88,"Cement",.82)
    for v in [-.46,.46]:
        m.tube((x+w*v,y+.12,z+.78),(x+w*v,y+1.12,z+.78),.032,"Oxide")
        m.tube((x+w*v,y+1.12,z+.78),(x+w*v,y+1.12,z-.03),.035,"Steel")
    for k in range(9):
        xx=x+w*(k/8-.5)
        m.tube((xx,y+.10,z+.79),(xx,y+1.10,z+.79),.019,"Oxide",sides=5)
    m.box(x,y+.56,z+.79,w,.047,.043,"Steel")
    m.box(x,y+1.12,z+.79,w+.06,.060,.060,"Steel")

def fit_shop(m,kind):
    h=[0,6.64,12.25,3.50,6.75,4.15][kind];w,d=13.5,11.1
    ext=["","Brick","Stucco","Stucco","Tiles","Cement"][kind]
    m.box(0,.055,0,16.2,.09,14.9,"Cement",.82)
    if kind==1:
        # 卸货口横跨局部 x=2.4 到 5.6，和 Godot 后墙的碰撞缺口对应。
        m.box(-2.175,h*.5,-5.50,9.15,h,.36,ext)
        m.box(6.175,h*.5,-5.50,1.15,h,.36,ext)
        m.box(4,(h+2.55)*.5,-5.50,3.2,h-2.55,.36,ext)
        m.box(4,2.67,-5.77,3.50,.24,.32,"Oxide")
        m.box(4,2.95,-6.06,3.80,.09,1.08,"Iron")
        for post in [2.35,5.65]:
            m.box(post,1.30,-5.68,.13,2.60,.22,"Enamel")
            for stripe in [.48,.90,1.32]:
                m.box(post,stripe,-5.81,.14,.14,.04,"Saffron")
    else:
        m.box(0,h*.5,-5.50,w,h,.36,ext)
    for side in [-1,1]:
        m.box(side*6.75,h*.5,0,.36,h,d,ext)
        m.box(side*6.95,.46,0,.13,.85,d,"Brick" if kind!=4 else "TileGreen",.86)
        m.box(side*4.84,1.19,5.35,3.84,2.38,.29,ext)
        m.box(side*4.84,.34,5.53,3.88,.66,.112,"Brick" if kind!=4 else "TileGreen")
        window(m,side*4.84,1.50,5.51,3.17,1.43,kind in (2,4),kind==5 or (kind==1 and side==-1))
        m.box(side*6.47,1.58,5.59,.39,3.16,.38,"Cement")
        stain(m,side*4.7,.48,5.60,3.15,.90,2)
    m.box(0,2.94,5.35,w,.91,.40,"Cement",.91)
    m.box(0,3.40,5.40,w+.28,.13,.59,"Cement",.83)
    m.box(0,h,-.05,w+.33,.22,d+.36,"Cement",.88)
    if h>4.5:
        m.box(0,3.47,-.12,w,.15,d-.27,"Cement",.77)
        m.box(0,(h+3.43)/2,5.35,w,h-3.43,.37,ext)
        for floor in range(1,4 if kind==2 else 2):
            y=4.85+(floor-1)*2.86
            m.box(0,y-1.31,5.51,w+.15,.15,.25,"Cement",.83)
            for col,x in enumerate([-5.0,-1.71,1.70,5.0]):
                window(m,x,y,5.56,2.13,1.69,(col+floor+kind)%3==0)
                if kind==2 and (col+floor)%3!=0:
                    balcony(m,x,y-.93,5.73,2.63)
                    if (col+floor)%2==1:
                        m.box(x-.56,y-.14,6.53,.72,.63,.045,"Canvas",.74,roll=.065)
                if (floor+col)%3==1:ac(m,x+.68,y-1.00,5.90)
        for side in [-1,1]:
            m.box(side*6.56,(h+2.9)/2,5.62,.24,h-2.9,.30,"Cement",.84)
    parapet(m,w,d,h)
    # 后墙、内侧窗下墙裙和墙边货架；中轴留给角色、摄像机和交互。
    if kind==1:
        m.box(-2.085,.6,-5.29,8.97,1.15,.035,"Brick",.70)
        m.box(6.085,.6,-5.29,.97,1.15,.035,"Brick",.70)
    else:
        m.box(0,.60,-5.29,13.14,1.15,.035,"TileGreen" if kind==4 else "Brick",.70)
    for side in (-1,1):
        m.box(side*6.54,.60,0,.037,1.16,10.65,"TileGreen" if kind==4 else "Cement",.72)
    for x in [-3.4,3.4]:
        m.box(x,3.13,-.4,.062,.09,2.5,"Steel")
        m.box(x,3.07,-.4,.040,.03,1.9,"Ivory",.85)
    for s in [-1,1]:
        pipe(m,s*6.39,5.77,h+.13)
    m.cable((-6.55,3.45,5.79),(6.46,3.55,5.79),.40,.021,"Soot")
    for k in range(4):
        notices(m,-6.16+.32*(k%2),1.16+.41*(k//2),5.72,k+kind if k+kind<8 else 0,.25,.34)
    for x,y,ww in [(-5.1,h-.85,2.8),(2.76,h-1.35,1.5),(6.13,2.47,.9)]:
        stain(m,x,y,5.555,ww,1.6,0)
    for index in range(2):
        x= -2.0+index*4.3
        m.box(x,2.47,5.52,1.97,.26,.27,"Shutter",.72)
        m.tube((x-1.0,2.48,5.49),(x+1.0,2.48,5.49),.17,"Shutter",sides=12)
    if kind==1:
        painted_sign(m,0,3.20,5.90,10.9,1.12,1)
        # 残破雨棚的骨架仍在，左边保留铁皮，右边露出承托角钢。
        for x in [-6,-3,0,3,6]:
            m.tube((x,2.79,5.69),(x,2.60,7.52),.047)
            m.tube((x,2.01,5.69),(x,2.60,7.42),.031,"Oxide")
        for j in range(7):
            x=-5.21+j*1.72
            if j not in (4,5):m.box(x,2.70,6.59,1.69,.073,1.90,"Iron",.9,roll=.013*(j%2))
        m.box(0,2.58,7.49,12.12,.11,.08,"Oxide")
        for side in [-1,1]:
            for z in [-3.7,-1.8,.1]:
                m.box(side*6.17,1.42,z,.10,2.62,.075,"Steel")
            for height in [.30,.91,1.53,2.17]:
                m.box(side*6.13,height,-1.75,.68,.09,4.02,"Oxide",.84)
                for k in range(6):
                    if (k+round(height*10))%3:
                        m.box(side*6.02,height+.20,-3.35+k*.55,.33,.31,.27,"Canvas",m.rng.uniform(.6,1))
        # 后仓这片墙前留给可搜的存粮格。
        m.box(-4.35,2.24,-5.24,2.92,.14,.28,"Steel")
        for k in range(5):
            notices(m,-4.9+k*.34,1.89,-5.21,k,.28,.36)
        for x,z,length,h in [(-1.85,-.87,2.02,1.68),(4.69,2.21,1.80,1.52)]:
            for level in (0.20,.66,1.11,h):
                m.box(x,level,z,.73,.055,length,"Ivory",.81)
                m.box(x-.365,level+.045,z,.027,.086,length,"Oxide",.84)
                for j in range(7):
                    if m.rng.random()<.40 or level==h:continue
                    zz=z-length*.40+j*length*.135
                    if j%3==0:
                        m.tube((x,level+.038,zz),(x,level+.24,zz),.075,"Steel",sides=9)
                    else:
                        m.box(x,level+.186,zz,.22,.29,.16,"Canvas" if j%2 else "Enamel",m.rng.uniform(.70,.97),roll=m.rng.uniform(-.045,.045))
            for zz in [z-length/2,z+length/2]:
                for xx in [x-.32,x+.32]:m.box(xx,h*.52,zz,.045,h,.038,"Steel")
        painted_sign(m,0.9,2.22,-5.19,2.9,.63,1)
        m.box(0,2.77,-5.12,.92,.059,.12,"Pilot")
    elif kind==2:
        painted_sign(m,0,2.96,5.76,4.7,.87,2)
        balcony(m,0,h+.15,4.64,3.2)
        for j in range(9):m.box(-6.10+(j%3)*.33,1.02+(j//3)*.21,5.86,.30,.18,.15,"Enamel",.8)
        m.cable((-6.35,8.95,6.12),(6.22,8.70,6.2),.53,.018)
        for j in range(4):
            m.box(-3.8+j*1.24,8.21+abs(1.5-j)*.14,6.12,.59,.86,.035,"Canvas" if j%2 else "Coat",.91,roll=.04)
        m.box(-2.0,h+.72,-3.4,3.1,1.42,2.2,"Brick")
        m.tube((-1.8,h+1.2,-3.4),(-1.8,h+3.8,-3.4),.042)
        for j in range(4):m.box(-1.8,h+3.1+j*.17,-3.4,1.4-j*.27,.024,.03,"Steel")
    elif kind==3:
        painted_sign(m,-.6,2.91,5.85,8.4,.93,3)
        for j in range(10):
            x=-5.8+j*1.3
            m.box(x,2.54-(j%3)*.028,6.35,1.27,.07,1.78,"Iron",.8+.03*(j%3))
        for x in [-6.35,6.35]:m.tube((x,.18,7.18),(x,2.57,7.18),.042,"Oxide")
        for side in (-1,1):
            m.box(side*5.64,1.1,-4.61,1.01,2.15,.74,"Ivory",.89)
            m.box(side*5.64,1.11,-4.22,.80,1.77,.035,"Glass",.72)
    elif kind==4:
        painted_sign(m,0,3.12,5.89,8.5,.98,4)
        m.box(-5.97,3.83,6.08,.95,1.00,.29,"Enamel")
        m.box(-5.97,3.83,6.239,.63,.17,.036,"Ivory")
        m.box(-5.97,3.83,6.24,.17,.65,.037,"Ivory")
        for xx in [-5.5,-3.65,4.25]:
            m.box(xx,1.14,-4.69,1.5,2.22,.60,"Ivory",.84)
            m.box(xx,1.53,-4.377,1.28,.97,.042,"Glass")
            for j in range(3):m.box(xx,.29+j*.27,-4.371,1.32,.207,.043,"TileGreen",.85)
        for j in range(5):m.box(5.84,1.46,-2.9+j*.19,.07,2.34,.23,"Canvas",.93,yaw=.22*(j%2))
    else:
        painted_sign(m,0,3.10,5.82,8.3,.96,5)
        painted_sign(m,4.95,1.57,5.95,2.21,.58,7)
        for x in [-5.96,5.96]:
            m.tube((x,.08,6.29),(x,4.72,6.29),.09,"Steel")
        for i in range(8):
            x=-5.38+i*1.53
            m.tube((x,4.58,6.29),(x+.75,5.18,6.29),.038,"Oxide")
            m.tube((x+.75,5.18,6.29),(x+1.51,4.58,6.29),.038,"Oxide")
        for level in [4.58,5.18]:m.box(0,level,6.29,12.3,.079,.09,"Steel")
        for x in (-4.1,4.1):
            m.box(x,4.31,6.32,.36,.55,.27,"Soot")
            m.box(x,4.40,6.47,.16,.15,.030,"Pilot")
    # 屋面水箱、排风口和翻起的卷材，轮廓在街口可辨。
    for j in range(2 if kind!=2 else 3):
        x=-4.65+j*2.39
        m.box(x,h+.27,-3.05,.99,.53,.85,"Iron",.83)
        m.box(x,h+.56,-3.05,1.10,.06,.96,"Oxide",.82)
    if kind==2:
        m.tube((3.5,h+.42,-1.9),(3.5,h+2.1,-1.9),.85,"Steel",sides=18)
        for y in [.50,1.29,1.99]:m.tube((3.5,h+y,-1.9),(3.5,h+y+.06,-1.9),.88,"Oxide",sides=18)

def gas_station(m):
    m.box(0,.08,0,18,.10,16,"Cement",.89)
    for x in (-6,6):
        for z in (-4.5,4.5):
            m.box(x,.37,z,.65,.73,.62,"Cement",.75)
            m.box(x,2.71,z,.32,4.98,.39,"Enamel",.86)
            for face in (-1,1):m.box(x+face*.18,2.74,z,.060,4.98,.44,"Steel",.80)
            for side in [-1,1]:
                m.tube((x,4.32,z),(x+side*.90,5.10,z),.068,"Steel")
            pipe(m,x+.24,z+.11,5.04)
    for z in [-5.53,0,5.53]:
        for level in [5.05,5.72]:m.box(0,level,z,15.18,.12,.13,"Steel")
        for j in range(12):
            x=-7.46+j*1.25
            m.tube((x,5.04,z),(x+.63,5.73,z),.033,"Oxide")
            m.tube((x+.63,5.73,z),(x+1.25,5.04,z),.033,"Steel")
    for j in range(9):
        x=-6.65+j*1.65
        m.box(x,5.56,-.4,1.64,.08,10.55,"Iron",.76+(j%3)*.055)
        if j!=8:m.box(x,5.57,5.11,1.64,.09,.91,"Iron",.77)
    for z in (-5.62,5.62):
        m.box(0,5.47,z,15.45,.75,.16,"Enamel",.86)
        m.box(0,5.78,z,15.48,.075,.21,"Ivory",.87)
        m.box(0,5.15,z,15.44,.084,.19,"Oxide")
        for j in range(10):m.box(-7.1+1.55*j,5.48,z+math.copysign(.1,z),.026,.60,.018,"Steel",.63)
    for x in (-7.63,7.63):m.box(x,5.45,0,.19,.71,11.34,"Enamel",.83)
    painted_sign(m,-1.0,5.49,5.76,7.3,.73,0)
    painted_sign(m,0,5.48,-5.76,7.3,.73,0,math.pi)
    for x in [-4.7,-.4,3.6]:
        m.box(x,5.10,1.2,.20,.13,1.57,"Soot")
        m.box(x,5.029,1.2,.112,.035,1.46,"Pilot" if x<0 else "Ivory")
    # 储藏间与可互动门共用门洞；屋顶围栏、布单、旧天线体现改造痕迹。
    cx,cz=5.5,-4.0
    for side in [-1,1]:
        m.box(cx+side*1.47,1.11,cz,1.72,2.22,.18,"Brick")
        m.box(cx+side*2.26,1.11,cz-1.5,.18,2.22,3.15,"Stucco")
    m.box(cx,1.11,cz-3,4.63,2.22,.2,"Stucco")
    m.box(cx,2.32,cz-1.48,4.93,.23,3.52,"Cement")
    window(m,cx-1.50,1.42,cz+.12,1.14,.84,True)
    for j in range(3):m.box(cx-1.5,1.11+j*.19,cz+.49,1.29,.13,.05,"Board",.78,roll=.06*(j-1))
    notices(m,cx+1.25,1.41,cz+.106,4)
    for j in range(5):m.tube((cx-2.24+j*1.12,2.41,cz+.13),(cx-2.24+j*1.12,3.32,cz+.13),.030,"Oxide")
    for y in [2.68,3.28]:m.box(cx,y,cz+.13,4.6,.04,.04,"Steel")
    m.cable((cx-2.23,3.32,cz+.14),(cx+2.23,3.32,cz+.14),.22,.014)
    for j in range(3):m.box(cx-1.51+j*.81,2.88,cz+.15,.46,.57,.035,"Canvas",.72+j*.05,roll=.037)
    # 守夜沙袋，逐层错缝，比单行整齐堆放更可信。
    for row,count in [(0,4),(1,3)]:
        for j in range(count):
            x=cx+.80+j*.46+row*.16
            m.rings([(x,.09+row*.20,cz+.41,.23,.14),(x,.19+row*.20,cz+.41,.265,.18),(x,.30+row*.20,cz+.41,.19,.126)],"Canvas",10,.73+m.rng.random()*.17)
    painted_sign(m,-2.05,1.52,-3.85,1.22,.40,6)
    for j in range(3):notices(m,-2.46+j*.32,1.10,-3.79,j,.29,.39)
    for x in [-3.8,3.8]:
        m.box(x,.10,1.10,1.20,.19,1.09,"Cement")
        m.box(x,.79,1.10,.75,1.25,.57,"Enamel",.90)
        m.box(x,1.62,1.10,.91,.60,.62,"Ivory")
        m.box(x,1.67,1.425,.72,.28,.025,"Glass")
        for j in range(6):m.box(x-.26+j*.103,1.67,1.445,.061,.075,.012,"Ivory",.62)
        m.box(x,1.38,1.425,.67,.045,.025,"Oxide")
        m.cable((x+.41,1.6,1.06),(x+.56,1.31,1.21),1.02,.039,"Soot",11)
        m.box(x+.48,1.27,1.24,.08,.27,.09,"Steel",roll=-.22)
    # 路旁价格牌立面具有可读层次；后背有槽钢与检修口。
    m.box(-7.94,2.63,6.65,.27,5.25,.32,"Steel")
    m.box(-7.94,3.84,6.65,1.55,2.63,.25,"Enamel")
    painted_sign(m,-7.94,4.69,6.80,1.49,.52,0)
    for j in range(3):
        m.box(-7.94,4.12-j*.47,6.795,1.24,.34,.043,"Soot")
        for k in range(4):m.box(-8.41+k*.275,4.12-j*.47,6.824,.16,.065,.019,"Ivory",.83)
    # 旧营业室。保留封窗和雨檐，正面留两米一的门洞，内侧另装可滑动的铁门。
    for x,width,z,depth in [(-1.05,11.2,-13.725,.20),(-6.55,.20,-10.95,5.52),(4.45,.20,-10.95,5.52),(-3.60,6.10,-8.175,.20),(3.05,3.0,-8.175,.20)]:
        m.box(x,1.72,z,width,3.44,depth,"Stucco",.94)
        m.box(x,.38,z,width+.042,.76,depth+.042,"Brick",.90)
    m.box(.50,2.94,-8.175,2.12,1.0,.20,"Stucco",.87)
    m.box(-1.05,.029,-10.95,11.17,.062,5.72,"Tiles",.75)
    m.box(-1.05,3.47,-10.88,11.79,.24,6.22,"Cement",.85)
    m.box(-1.05,3.69,-7.91,11.65,.34,.25,"Cement",.82)
    for x in [-4.82,-1.75,2.62]:
        window(m,x,1.74,-8.02,2.05,1.41,True)
        for j in range(3):
            m.box(x,1.35+j*.33,-7.66,2.25,.16,.058,"Board",.81+j*.04,roll=.08*(-1 if j%2 else 1))
        stain(m,x,2.90,-8.054,2.20,.87,0)
    for x in (-.59,1.59):
        m.box(x,1.24,-8.12,.11,2.42,.36,"Steel",.86)
        m.box(x,1.21,-7.926,.05,2.38,.034,"TileGreen")
    m.box(.50,2.47,-8.22,2.34,.18,.49,"Iron",.87)
    painted_sign(m,-1.40,2.99,-7.81,5.4,.64,6)
    for j in range(5):
        notices(m,3.92-.36*(j%2),1.04+.43*(j//2),-7.98,j,.33,.45)
    m.box(.54,2.56,-7.82,.72,.10,.18,"Soot")
    m.box(.54,2.50,-7.82,.58,.03,.13,"Pilot")
    for x in [-6.43,4.34]:pipe(m,x,-7.89,3.7)
    for x in [-6.15,-3.9,-1.65,.6,2.85,4.28]:
        m.tube((x,3.70,-7.92),(x,4.67,-7.92),.035,"Oxide")
    for y in [3.99,4.56]:m.box(-1.0,y,-7.92,10.6,.039,.042,"Steel")
    m.box(-2.7,4.09,-11.6,2.73,1.12,1.66,"Iron",.82)
    m.tube((2.25,3.64,-11.2),(2.25,4.92,-11.2),.69,"Steel",sides=18)
    m.tube((-5.05,3.58,-10.6),(-5.05,6.27,-10.6),.054,"Steel")
    for j in range(5):m.box(-5.05,5.45+j*.17,-10.6,1.35-.19*j,.029,.036,"Steel")
    m.cable((-5.05,5.88,-10.6),(-6.02,5.27,-4.6),.68,.024)
    for j in range(5):
        m.box(-5.65+j*.47,.64,-7.76,.25,1.25,.068,"Board",.66+.055*j,roll=-.13+.045*j)
    for j in range(3):
        x=3.0+j*.38
        m.rings([(x,.08,-7.45,.17,.17),(x,.38,-7.45,.22,.22),(x,.43,-7.45,.22,.22)],"Oxide",12,.9)
        for k in range(6):
            m.panel(x,.58+k*.035,-7.45,.51,.63,"Foliage",(0,0,1,1),yaw=k*1.13)

def lane_house(m):
    # 封闭的沿街住房。低檐遮住远处空地，卷帘和晾晒与任务建筑的开门入口区分开。
    m.box(0,3.16,0,8.2,6.32,6.3,"Brick",.87)
    m.box(0,1.36,3.18,8.3,2.72,.11,"Stucco",.89)
    for x in (-1.98,1.98):
        m.box(x,1.22,3.26,3.54,2.42,.18,"Soot")
        m.box(x,1.22,3.38,3.28,2.30,.08,"Shutter",.78)
        m.box(x,2.57,3.48,3.68,.24,.44,"Oxide")
        window(m,x,4.47,3.18,1.61,1.49)
    m.box(0,2.96,3.61,8.47,.15,1.08,"Board",.86)
    balcony(m,-1.97,3.63,3.28,2.8)
    m.cable((-3.23,4.62,4.04),(-.72,4.62,4.04),.13)
    m.panel(-2.16,4.20,4.06,.75,.75,"Canvas",(0,0,1,1),lean=.08)
    ac(m,3.24,3.81,3.49)
    pipe(m,-3.87,3.31,6.37)
    notices(m,.11,1.55,3.25,0,.29,.49)
    parapet(m,8.2,6.3,6.32)

def background_block(m):
    # 远景仍有真实窗洞轮廓，使用顶点色将全部表面合并为一个绘制批次。
    m.skyline=True
    m.box(0,6.6,0,12,13.2,8,"Stucco",.85)
    m.box(0,.72,0,12.1,1.44,8.1,"Brick",.70)
    for side in [-1,1]:
        z=side*4.08
        for row in range(4):
            y=2.0+row*2.89
            m.box(0,y-1.2,z,12.12,.19,.28,"Cement",.76)
            for col in range(5):
                x=-4.75+col*2.37
                m.box(x,y,z,1.48,1.73,.19,"Soot",m.rng.uniform(.48,.82))
                m.box(x,y,z+side*.11,1.32,1.54,.04,"Glass",m.rng.uniform(.54,1))
                m.box(x,y,z+side*.15,.055,1.57,.06,"Steel")
                m.box(x,y-.88,z+side*.12,1.75,.13,.35,"Cement")
                if (row+col)%4==0:m.box(x+.45,y-1.02,z+side*.19,.61,.32,.40,"Ivory",.77)
        pipe(m,-5.58,z,13.14)
    parapet(m,12.0,8.0,13.2)
    m.box(2.6,14.13,-1.3,3.3,1.9,2.4,"Brick")
    m.tube((-3,13.3,.2),(-3,16.5,.2),.042,"Steel")
    for j in range(4):m.box(-3,15.7+j*.2,.2,1.52-j*.24,.03,.032,"Steel")

def borough_fittings(m):
    # 排水篦、砖石、纸屑和杂草独立成组，马路近景有可读的尺度。
    for j in range(9):
        x=-1.0+j*.25
        m.box(x,.034,0,.14,.05,.62,"Steel",.58)
    for j in range(15):
        x=m.rng.uniform(-1.5,1.5);z=m.rng.uniform(.35,1.12);s=m.rng.uniform(.09,.21)
        m.box(x,s*.20,z,s*1.55,s*.45,s,"Brick" if j%3 else "Cement",.75,yaw=m.rng.uniform(-2,2),roll=.06)
    for j in range(5):
        x=m.rng.uniform(-1.4,1.4);z=m.rng.uniform(-.5,1.2)
        w=m.rng.uniform(.12,.23);u,v,U,V=paper_uv(j)
        m.face([(x,.044,z),(x,.044,z+w*1.2),(x+w,.054,z+w*1.2),(x+w,.047,z)],"Print",[(u,V),(u,v),(U,v),(U,V)],.66)

def street_wires(m):
    m.tube((0,0,0),(.08,7.75,-.13),.165,"Cement",.10,12)
    for y in [6.47,7.43]:
        m.box(.08,y,0,2.4,.11,.11,"Oxide")
        for j in [-1,0,1]:
            x=.08+j*1.06
            m.tube((x,y+.05,0),(x,y+.32,0),.040,"Steel")
            for k in range(3):
                m.tube((x,y+.12+k*.055,0),(x,y+.145+k*.055,0),.084,"Ivory",sides=8)
            m.cable((x,y+.32,0),(x,y+.32,-21.0),.60+.21*(j+1),.024,"Soot",9)
    m.box(.20,2.8,.16,.45,.64,.29,"Enamel")
    for y in [.39,.62,.85]:m.tube((0,y,0),(0,y+.12,0),.174,"Saffron",sides=12)

def water_tower(m):
    for x in [-1.8,1.8]:
        for z in [-1.8,1.8]:
            m.tube((x*1.43,0,z*1.43),(x,11.6,z),.155,"Oxide",sides=8)
    for sy in [1.3,4.6,7.9]:
        radius=2.52-sy*.05
        for side in [-1,1]:
            m.tube((-radius,sy,side*radius),(radius,sy+3.29,side*(radius-.16)),.061,"Steel")
            m.tube((radius,sy,side*radius),(-radius,sy+3.29,side*(radius-.16)),.062,"Steel")
            m.tube((side*radius,sy,-radius),(side*(radius-.16),sy+3.29,radius),.063,"Steel")
    m.rings([(0,10.8,0,1.1,1.1),(0,12.37,0,3.46,3.46),(0,15.57,0,3.46,3.46),(0,16.55,0,.66,.66)],"Iron",32)
    for y in [12.38,13.98,15.52]:m.tube((0,y,0),(0,y+.09,0),3.51,"Oxide",sides=32)
    m.tube((.68,0,0),(.68,11.7,0),.29,"Steel",sides=12)

def tin_chime(m):
    # 罐身用薄亮边和旧漆带分层，在夜色里也能看清横跨门洞的绳。
    m.cable((-1.58,0,0),(1.58,.05,0),.14,.014,"Canvas",12)
    for i,x in enumerate([-.94,-.49,.05,.50,1.06]):
        y=-.12*(1-(x/1.58)**2)+.025
        drop=.16+.075*(i%3)
        m.tube((x,y,0),(x+.025,y-drop,.03),.009,"Canvas",sides=5)
        for height,r,mat in [(0,.079,"Steel"),(.038,.077,"Oxide"),(.097,.078,"Iron"),(.15,.080,"Steel")]:
            m.tube((x+.025,y-drop-height,.03),(x+.029,y-drop-height-.04,.03),
                   r,mat,sides=12)

builders=[("oil_station",gas_station),("department_store",lambda m:fit_shop(m,1)),
          ("walkup",lambda m:fit_shop(m,2)),("corner_store",lambda m:fit_shop(m,3)),
          ("health_station",lambda m:fit_shop(m,4)),("road_depot",lambda m:fit_shop(m,5)),
          ("housing_block",background_block),("gutter_debris",borough_fittings),
          ("utility_span",street_wires),("water_tower",water_tower),("lane_house",lane_house),("tin_chime",tin_chime)]
for k,(name,builder) in enumerate(builders):
    batch=Batch(311+k);builder(batch);model=batch.object(name)
    export_nodes(name,[model],((k%3)*23,(k//3)*24))
    if k<6:
        far=distant_copy(batch).object(name+"_far")
        export_nodes(name+"_far",[far],((k%3)*23,112+(k//3)*24))
