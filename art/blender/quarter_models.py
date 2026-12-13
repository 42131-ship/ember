"""城南街坊的开放铺面、随身物、室内陈设和撤离痕迹。继承 street_mesh 的米制坐标。"""
assets=[]

def make(name, builder):
    m=Batch(1000+len(assets))
    builder(m)
    obj=m.object(name)
    export_nodes(name,[obj],(len(assets)%6*12,len(assets)//6*11))
    assets.append(name)

def trace(m,x,y,z,w,d,kind,turn=0):
    u,v,U,V=region(kind%2,kind//2,2,2)
    c,s=math.cos(turn),math.sin(turn)
    vs=[(x+a*w*c+b*d*s,y,z+b*d*c-a*w*s) for a,b in [(-.5,.5),(.5,.5),(.5,-.5),(-.5,-.5)]]
    m.face(vs,"Traces",[(u,v),(U,v),(U,V),(u,V)])

def label(m,x,y,z,width,height,n):
    m.box(x,y,z,width+.07,height+.07,.07,"Steel")
    m.panel(x,y,z+.04,width,height,"ShopPrint",sign_uv(n))

def shop(m,n):
    # 轴向前后双入口，二楼保留住户生活痕迹。
    m.box(0,4.62,0,8.2,3.48,6.3,["Brick","Stucco","Cement","Tiles"][n%4],.81)
    m.box(0,.035,0,8.28,.07,6.52,"Cement")
    m.box(0,2.85,0,8.27,.14,6.58,"Soot")
    for s in (-1,1):
        m.box(4*s,1.45,0,.21,2.9,6.28,"Stucco",.83)
        m.box(s*2.67,1.36,-3.04,2.87,2.72,.22,"Brick")
        m.box(s*2.68,.47,3.04,2.78,.91,.23,"TileGreen" if n%2 else "Enamel")
        m.box(s*2.68,1.63,3.04,2.75,1.38,.07,"Glass",.74)
        for x in (1.28,2.63,4.0):
            m.box(s*x,1.37,3.10,.072,2.73,.14,"Steel")
        m.box(s*2.64,2.33,3.13,2.76,.13,.25,"Oxide")
        m.box(s*2.68,.93,3.14,2.84,.072,.31,"Board")
        x=s*2.05
        m.box(x,4.72,3.18,2.27,1.52,.11,"Soot")
        m.box(x,4.72,3.24,2.05,1.38,.095,"Glass",.78)
        for k in range(8):
            m.box(x-.9+.255*k,4.72,3.34,.028,1.48,.05,"Steel")
        for y in [3.97,4.3,5.44]:
            m.box(x,y,3.35,2.32,.047,.09,"Iron")
        m.tube((s*3.84,.15,3.35),(s*3.84,6.54,3.35),.052,"Oxide")
    m.box(0,2.63,-3.04,8.15,.41,.25,"Cement")
    m.box(0,2.52,3.08,8.22,.44,.26,"Shutter")
    m.box(0,2.83,3.62,8.5,.09,1.62,"Iron",.83)
    for i in range(8):
        m.box(-3.60+i*1.03,2.74,4.38,1.02,.20,.075,"Canvas" if i%2 else "Oxide",.89)
    label(m,0,3.36,3.38,6.42,1.05,n)
    label(m,2.64,1.53,3.24,1.17,.59,8+(n%8))
    for i in range(3):
        m.panel(-2.14-i*.41,1.47+(i%2)*.15,3.22,.31,.40,"Print",paper_uv(i+1),lean=i*.08)
    m.box(0,6.43,0,8.59,.18,6.84,"Cement",.74)
    m.cable((-3.85,5.88,3.61),(3.96,5.94,3.68),.68,.018)
    for i in range(3):
        m.box(-2.04+i*.79,4.95+abs(1-i)*.10,3.66,.51,.72,.026,["Coat","Ivory","Denim"][i],.86,roll=.07)
    m.box(2.91,4.05,3.57,1.01,.72,.57,"Ivory",.72)
    for i in range(8):m.box(2.93,3.8+i*.063,3.86,.87,.021,.045,"Soot")
    m.panel(-1.47,1.1,3.30,.45,1.52,"Traces",region(0,1,2,2))
    # 后场依店铺用途放置不同的设施。
    if n in (0,7):
        for j in range(3):
            for i in range(16):
                a=i*math.tau/16
                b=(i+1)*math.tau/16
                m.tube((-3.47+.34*math.cos(a),.20+j*.21,-1.38+.34*math.sin(a)),
                       (-3.47+.34*math.cos(b),.20+j*.21,-1.38+.34*math.sin(b)),.112,"Soot",sides=6)
        for i in range(6):
            m.tube((-3.62,.15,1.25+i*.13),(-3.35,1.71+i*.09,1.36+i*.13),.047,"Oxide")
    elif n in (1,4):
        for y in [.27,.45,.63,.81,.99]:
            m.tube((-3.46,y,-.16),(-3.46,y+.17,-.16),.39,"Board",sides=14)
            m.tube((-3.46,y,-.16),(-3.46,y+.03,-.16),.4,"Steel",sides=14)
        m.box(-3.35,2.13,-.17,1.17,.37,1.3,"Steel")
    elif n==2:
        for j in range(11):
            m.tube((-3.54,.08,-1.7+j*.32),(-3.58,1.38+(j%3)*.12,-1.7+j*.32),.153,["Coat","Denim","Canvas"][j%3],sides=10)
    elif n in (3,6):
        for k in range(3):
            for j in range(5-k):
                m.box(-3.57,.26+k*.41,-1.7+j*.58,.69,.38,.52,"Board",.66+.10*j,yaw=j*.044)
                m.box(-3.57,.454+k*.41,-1.7+j*.58,.70,.012,.071,"Ivory",.88)
    else:
        for i in range(3):
            m.box(-3.5,.49,-1.64+i, .66,.1,.78,"Board")
            m.box(-3.75,.91,-1.64+i,.09,.91,.79,"Board")
            for s in (-1,1):
                m.box(-3.35,.25,-1.64+i+s*.32,.053,.48,.065,"Steel")

def cylinder(m,x,y,z,r,h,tint):
    m.tube((x,y,z),(x,y+h,z),r,tint,sides=12)
    for top in [y+.005,y+h]:
        m.tube((x,top,z),(x,top+.007,z),r+.004,"Steel",sides=12)

def fixture(m,kind):
    # 统一以正 Z 面向搜寻者。各件陈设和可取的小物独立导出。
    if kind in ("drawer","medcart","counter"):
        wide=1.34 if kind=="counter" else .99
        finish={"drawer":"Board","medcart":"TileGreen","counter":"Enamel"}[kind]
        for x in [-wide*.43,wide*.43]:
            for z in [-.23,.23]:
                m.box(x,.45,z,.061,.82,.065,"Steel")
                if kind=="medcart":
                    m.tube((x-.04,.11,z),(x+.04,.11,z),.086,"Soot",sides=10)
        m.box(0,.89,0,wide,.072,.68,"Ivory",.82)
        for j in range(3):
            z=.11 if j==2 else 0
            m.box(0,.26+j*.22,z,wide*.94,.194,.57,finish,.83+.035*j)
            m.box(0,.27+j*.22,.30+z,.2,.032,.05,"Steel")
        if kind=="counter":
            m.box(-.31,1.045,.01,.48,.22,.30,"Soot")
            m.box(-.31,1.20,-.06,.33,.18,.072,"Enamel")
            m.box(-.31,1.2,-.02,.29,.13,.01,"Glass")
            for i in range(4):m.box(.29,.935+i*.007,.10,.34,.008,.26,"Ivory",.89,yaw=.12*i)
        if kind=="medcart":
            for j in range(3):cylinder(m,-.31+j*.17,.93,-.06,.048,.121+(j%2)*.09,"Enamel" if j==1 else "Ivory")
            m.box(0,.46,.294,.17,.04,.02,"Oxide")
            m.box(0,.46,.295,.04,.16,.02,"Oxide")
    elif kind in ("locker","cooler"):
        m.box(0,1.02,0,.95,1.97,.53,"Enamel" if kind=="locker" else "Ivory",.78)
        m.box(0,1.05,.28,.85,1.81,.04,"Soot",.73)
        for j in range(5):
            m.box(0,.21+j*.36,.36,.81,.026,.26,"Steel")
        for j in range(5):
            m.box(-.38,1.79-j*.064,.438,.142,.025,.018,"Steel")
        m.box(-.44,.99,.48,.089,1.83,.56,"Iron",yaw=-.47)
        if kind=="cooler":
            m.box(0,1.86,.36,.78,.11,.12,"Pilot",.8)
        else:
            m.box(.19,1.61,.43,.26,.18,.01,"Ivory")
    elif kind=="hooks":
        for s in [-1,1]:m.box(.49*s,.87,-.06,.042,1.71,.043,"Steel")
        m.box(0,1.73,-.06,1.08,.045,.049,"Iron")
        for i,tint in enumerate(["Coat","Canvas","Denim"]):
            x=-.29+i*.28
            m.tube((x,1.54,0),(x,1.74,-.07),.019,"Steel")
            m.rings([(x,.54,.03,.125,.081),(x,.63,.022,.16,.086),(x+.01,1.34,.03,.13,.13),(x,1.51,0,.141,.14),(x,1.57,0,.068,.056)],tint,11,.9)
    elif kind in ("shelf","fallen"):
        for s in [-1,1]:
            for z in [-.26,.26]:m.box(.75*s,.96,z,.043,1.79,.053,"Steel")
        for j in range(5):
            h=.13+j*.426
            m.box(0,h,0,1.58,.048,.58,"Ivory",.72)
            m.box(0,h,.296,1.61,.078,.024,"Oxide")
            for i in range(7):
                if m.rng.random()<.62:continue
                m.box(.20*i-.62,h+.13,-.14,.145,.206,.16,["Saffron","Enamel","Board"][i%3],.83,roll=(i-2)*.05)
        if kind=="fallen":
            m.verts=[(v[0],v[2]-.64,v[1]+.38) for v in m.verts]
    elif kind=="papers":
        for j in range(4):
            m.box(.01*j,.01*j+.008,0,.29,.008,.213,"Ivory",yaw=.07*j)
        m.box(.09,.041,.043,.072,.006,.05,"Oxide")
        for j in range(4):m.box(-.037,.043,-.071+j*.029,.142,.004,.005,"Steel")
    elif kind=="basket":
        for s in [-1,1]:
            m.box(.393*s,.128,0,.023,.24,.55,"Enamel")
            for j in range(4):m.box(0,.04+j*.061,.26*s,.82,.039,.027,"Enamel")
        m.box(0,.019,0,.81,.031,.49,"Soot")
        m.box(.18,.137,.268,.14,.086,.012,"Ivory")
    elif kind=="valise":
        m.rings([(0,.05,0,.39,.24),(0,.14,0,.42,.255),(0,.28,0,.394,.236),(0,.36,0,.334,.205)],"Leather",12)
        for x in (-.24,.24):
            m.box(x,.226,0,.057,.282,.416,"Canvas")
            m.box(x,.21,.221,.074,.061,.03,"Steel")
        m.cable((-.11,.32,0),(.11,.32,0),-.122,.025,"Soot")
    elif kind=="can":
        cylinder(m,0,.01,0,.087,.163,"Saffron")
        m.tube((0,.046,0),(0,.136,0),.089,"Oxide",sides=14)
        m.box(0,.112,.088,.073,.057,.007,"Ivory")
    elif kind=="bottle":
        m.rings([(0,.013,0,.06,.06),(0,.214,0,.066,.066),(0,.26,0,.028,.028),(0,.29,0,.028,.028)],"Glass",12)
        cylinder(m,0,.083,0,.067,.093,"Enamel")
        cylinder(m,0,.282,0,.031,.036,"Saffron")
    elif kind=="bed":
        m.box(0,.54,0,1.05,.19,2.12,"Canvas")
        m.box(0,.71,-.71,.83,.16,.43,"Ivory",.77,yaw=-.09)
        for s in [-1,1]:
            for x in [-.46,.46]:
                m.box(x,.48,s*1.03,.061,.97,.066,"Steel")
            m.box(0,.97,s*1.03,.96,.06,.05,"Steel")
        m.box(.09,.69,.26,1.07,.12,1.16,"Coat",.83,yaw=.07)
    elif kind=="curtain":
        for i in range(16):
            m.box(-1.33+i*.178,1.78,.048*(i%2),.207,2.08+.13*math.sin(i),.057,"TileGreen",.78+(i%2)*.13,yaw=.19*(-1)**i)
        m.box(0,2.87,0,2.91,.061,.068,"Steel")
        m.panel(.11,1.16,.14,1.52,1.3,"Traces",region(0,1,2,2))
    elif kind=="stairs":
        for i in range(13):
            m.box(0,.16+i*.245,1.57-i*.26,1.65,.19,.29,"Cement")
        for x in [-.85,.85]:
            m.tube((x,1.02,1.74),(x,4.13,-1.59),.053,"Steel")
            for j in range(5):
                m.box(x,.61+j*.72,1.56-j*.78,.039,.91,.047,"Steel")
    elif kind=="body":
        # 姿态以侧卧、屈膝和伸手表现逃离时的最后动作。
        trace(m,-.1,.011,-.29,1.55,1.61,0)
        def limb(a,b,r,mat,r2):
            m.tube(a,b,r,mat,r2,11,.83)
        limb((.02,.19,.13),(-.09,.235,-.55),.175,"Coat",.234)
        limb((-.09,.21,-.52),(-.12,.19,-.74),.089,"Skin",.077)
        m.rings([(-.145,.064,-.822,.09,.086),(-.137,.154,-.818,.137,.139),(-.128,.255,-.816,.128,.128),(-.145,.32,-.82,.065,.095)],"Skin",14,.71)
        m.rings([(-.186,.19,-.839,.12,.147),(-.17,.265,-.84,.119,.135),(-.177,.331,-.848,.069,.084)],"Leather",15,.43)
        for side in [-1,1]:
            knee=(.25*side-.114,.14,.51+side*.07)
            foot=(.146*side+.089,.086,.872+side*.108)
            limb((.104*side,.166,.047),knee,.126,"Denim",.092)
            limb(knee,foot,.091,"Denim",.071)
            limb(foot,(foot[0]+.154,.069,foot[2]+.05),.082,"Leather",.064)
            elbow=(-.09+side*.41,.129,-.38+side*.16)
            wrist=(side*.57,.082,-.43+side*.39)
            limb((-.08+side*.17,.211,-.51),elbow,.106,"Coat",.078)
            limb(elbow,wrist,.08,"Canvas",.052)
            limb(wrist,(wrist[0]+side*.092,.076,wrist[2]-.068),.055,"Skin",.032)
        for i in range(6):
            m.box(-.144+i*.035,.418,-.46+.039*math.sin(i),.039,.014,.091,"Oxide",.72,yaw=i*.34)
        m.box(.075,.365,-.1,.145,.027,.171,"Leather",yaw=.18)
    elif kind=="debris":
        for j in range(11):
            x,z=m.rng.uniform(-1.35,1.35),m.rng.uniform(-.8,.8)
            m.box(x,.021+j*.0012,z,.13+m.rng.random()*.18,.009,.21+m.rng.random()*.14,"Ivory" if j%3 else "Board",.6+m.rng.random()*.32,yaw=m.rng.random()*5)
        for j in range(4):
            x,z=m.rng.uniform(-1.21,1.24),m.rng.uniform(-.7,.7)
            m.tube((x,.077,z),(x+.187,.077,z+.12),.068,["Enamel","Oxide","Steel","Saffron"][j],sides=8)
    elif kind=="rubbish":
        for j in range(3):
            x,z=.5*j-.49,m.rng.uniform(-.21,.21)
            m.rings([(x,.016,z,.26,.22),(x,.237,z,.31,.265),(x+.05,.406,z,.203,.196),(x+.12,.511,z,.053,.036),(x+.12,.58,z,.094,.094)],"Soot" if j!=1 else "Canvas",9,.66+j*.08)
        m.box(-.19,.163,.386,.69,.28,.49,"Board",.73,yaw=.34,roll=.13)
    elif kind=="cycle":
        for x in [-.59,.57]:
            for i in range(18):
                def rim(q):
                    a=q*math.tau/18
                    return (x+.305*math.cos(a),.133,.305*math.sin(a))
                m.tube(rim(i),rim(i+1),.036,"Soot",sides=6)
                if i%2==0:m.tube((x,.131,0),rim(i),.009,"Steel",sides=4)
        for x1,z1,x2,z2 in [(-.59,0,-.18,-.59),(-.59,0,0,.04),(-.18,-.59,0,.04),(-.14,-.47,.38,-.53),(0,.04,.38,-.53),(.31,-.69,.57,0)]:
            m.tube((x1,.189,z1),(x2,.19,z2),.038,"Enamel")
        m.box(-.22,.20,-.64,.28,.13,.067,"Leather")
        m.box(.36,.208,-.65,.074,.42,.051,"Steel")
    elif kind=="divider":
        m.box(0,1.56,0,1,3.1,.16,"Stucco",.77)
        m.box(0,.61,0,1.005,1.20,.192,"TileGreen",.82)
        m.box(0,1.26,0,1.01,.05,.211,"Board")
    elif kind=="glasschips":
        for j in range(28):
            x,z=m.rng.uniform(-.95,.95),m.rng.uniform(-.56,.56)
            m.face([(x,.021,z),(x+.11,.022,z+.055),(x+.18,.02,z-.06)],"Glass" if j%2 else "Ivory",shade=.8)
    elif kind.startswith("trace"):
        trace(m,0,.009,0,2.15,2.1,int(kind[-1]))

def aftermath(m,kind):
    # 纸票、价签、弯曲的顶灯线槽和卷帘内侧。按房间选择主题，避免换皮重复。
    if kind in ("grocer","till"):
        for s in (-1,1):
            for k in range(5):
                z=4.54-k*1.53
                m.box(s*3.15,3.19,z,.15,.06,1.57,"Iron",.71)
                if k%2==0:
                    m.box(s*3.15,3.127,z,.28,.07,1.15,"Steel")
                    m.box(s*3.15,3.079,z,.112,.025,1.0,"Ivory" if k else "Pilot",.91)
            for j in range(5):
                x=s*(1.34+.78*j)
                m.panel(x,2.34+.04*(j%2),-1.815,.51,.42,"Print",paper_uv(j),lean=.035*j)
                m.tube((x,2.52,-1.845),(x,3.26,-1.845),.009,"Steel",sides=4)
            m.cable((s*.63,2.96,-1.18),(s*4.91,3.1,-1.18),.43,.016,"Soot")
            for j in range(6):
                x=1.42+j*.55
                m.box(s*x,.13,4.72,.49,.015,.048,"Saffron",.66)
        for side in (-1,1):
            for k in range(3):
                m.panel(6.49*side,1.43+k*.21,.17+k*1.3,1.25,1.44,"Print",paper_uv((3+k)%8),yaw=-side*math.pi*.5)
        m.box(.20,2.58,-1.0,2.31,.08,.18,"Steel",.78)
        label(m,.20,2.29,-.99,1.72,.47,15 if kind=="till" else 9)
        # 边角散落的包装无法再食用，分布在货架与柜台下方。
        for j in range(29):
            x=m.rng.choice([-1,1])*m.rng.uniform(.43,2.83)
            z=m.rng.uniform(.15,4.91)
            a=m.rng.random()*math.tau
            if j%4==0:
                end=(x+.21*math.cos(a),.186,z+.21*math.sin(a))
                m.tube((x,.186,z),end,.068,["Steel","Enamel","Saffron"][j%3],sides=11)
                m.tube(end,(end[0]+.012*math.cos(a),.186,end[2]+.012*math.sin(a)),.066,"Steel",sides=11)
            elif j%3:
                m.box(x,.144,z,.22,.049,.127,["Oxide","Ivory","Board","TileGreen"][j%4],.94,yaw=a)
                m.box(x,.175,z,.112,.006,.075,"Ivory",.81,yaw=a)
            else:
                m.box(x,.12,z,.23,.012,.30,"Ivory",.86,yaw=a)
        trace(m,.76,.121,1.84,2.33,2.2,0,.18)
        trace(m,.53,.121,3.24,1.17,2.36,1,-.41)
        m.panel(-4.4,1.17,-1.79,1.93,2.08,"Traces",region(0,1,2,2))
        m.panel(2.89,1.49,-1.78,2.46,1.53,"Stain",region(1,1,2,2))
    elif kind=="pharmacy":
        for x in (-4.97,-3.58,3.79,5.51):
            m.box(x,2.2,-1.77,1.28,.81,.092,"Steel")
            for j in range(3):
                m.panel(x+(j-1)*.387,2.2,-1.71,.351,.69,"Print",paper_uv(j+4))
        for x in [-1.34,1.36]:
            m.box(x,3.13,1.66,.051,.054,6.18,"Steel")
        for x in [-5.46,-4.31,-3.16]:
            m.box(x,.51,4.11,1.11,.127,.55,"TileGreen")
            m.box(x,.91,4.35,1.06,.73,.08,"Enamel")
            for k in (-1,1):
                m.tube((x+.42*k,.138,4.02),(x+.42*k,.56,4.22),.034,"Steel")
        m.tube((4.48,.15,.16),(4.48,2.39,.16),.027,"Steel")
        m.box(4.48,2.36,.16,.41,.03,.038,"Steel")
        m.box(4.36,2.14,.16,.18,.31,.072,"Ivory",.84)
        m.box(4.36,2.16,.204,.107,.044,.01,"Enamel")
        m.cable((4.36,2.03,.16),(5.4,.72,.21),.46,.011,"Ivory")
        trace(m,4.46,.121,.66,2.17,2.04,0)
        for j in range(13):
            x,z=m.rng.uniform(-2.05,1.87),m.rng.uniform(-1.24,3.5)
            m.tube((x,.15,z),(x+.09,.15,z+.078),.029,"Ivory" if j%2 else "Glass",sides=8)
    elif kind=="lodging":
        for side in (-1,1):
            x=side*6.44
            for z in [-2.36,1.43]:
                m.box(x,1.57,z,.071,1.62,2.82,"Soot")
                m.box(x-.06*side,1.59,z,.065,1.44,2.66,"Glass",.85)
                for k in range(6):m.box(x-.12*side,1.57,z-1.17+.454*k,.048,1.59,.037,"Iron")
                m.box(x-.13*side,1.66,z,.083,.036,2.69,"Steel")
                m.box(x-.22*side,.77,z,.39,.10,2.92,"Board")
            m.box(side*5.95,.57,3.91,.74,.96,1.57,"Board",.82)
            m.box(side*5.95,1.07,3.91,.83,.058,1.66,"Canvas")
            for j in range(13):
                m.box(side*5.92+j*.001,1.119+j*.035,3.92,.42,.032,.26,"Ivory" if j%3 else "Oxide",.96,yaw=j*.17)
            for j in range(3):
                m.panel(side*2.63+j*.61,1.78,-5.231,.50,.73,"Print",paper_uv(2+j),lean=.06*j)
            for k in range(3):
                m.box(side*3.32, .89+k*.046,-.35,.81,.064,.6,"Coat" if k%2 else "Canvas",.81,yaw=k*.1)
        m.cable((-6.33,2.72,.51),(6.48,2.72,.51),.28,.009,"Steel")
        for i in range(3):
            m.box(-1.25+i*.8,2.06,.49,.65,.79,.021,["Canvas","Denim","Ivory"][i],.82,roll=.1*(i-1))
        for i in range(7):
            m.box(-2.27+.195*i,.053,.55-.75*math.sin(i),.121,.11,.29,"Leather" if i%2 else "Coat",.8,yaw=i*1.8)
        trace(m,1.73,.018,-1.69,2.41,2.46,0,-.5)
    elif kind=="bench":
        m.box(0,.82,0,2.17,.081,.71,"Board")
        for x in (-.87,.87):
            for z in (-.29,.29):m.box(x,.42,z,.071,.81,.074,"Steel")
        m.box(.33,1.62,-.28,1.37,.89,.14,"Soot")
        m.box(.33,1.62,-.19,1.27,.76,.04,"Glass")
        for x in (.23,.42):
            m.box(x,1.05,-.13,.048,.37,.04,"Iron")
        for i in range(5):
            m.box(-.57,.88+i*.035,.02,.41,.032,.27,"Ivory",yaw=i*.09)
        m.box(.45,.89,.17,.72,.064,.26,"Soot")
        for i in range(5):m.box(.44,.928,.075+i*.043,.64,.01,.022,"Steel")
    elif kind=="sink":
        m.box(0,.52,0,2.14,.87,.62,"Enamel")
        m.box(0,1.0,0,2.27,.12,.72,"Ivory")
        for x in [-.65,.0,.65]:
            m.box(x,.54,.32,.608,.734,.029,"TileGreen")
            m.box(x,.8,.374,.18,.032,.056,"Steel")
        m.box(.46,1.073,0,.78,.04,.56,"Steel")
        m.box(.46,1.093,0,.71,.03,.51,"Soot")
        m.tube((.46,1.09,-.29),(.46,1.39,-.29),.023,"Steel")
        m.tube((.46,1.39,-.29),(.46,1.39,-.06),.023,"Steel")
        for j in range(5):
            cylinder(m,-.58,1.065+j*.061,.045,.194,.068,"Ivory" if j%2 else "Enamel")
    elif kind=="lantern":
        for side in (-1,1):
            m.tube((side*.34,0,0),(side*.34,.43,0),.018,"Steel")
        m.box(0,-.05,0,.93,.12,.31,"Steel")
        m.box(0,-.127,0,.83,.039,.23,"Pilot")
    elif kind=="traffic":
        # 遗弃的电动车、骑行雨披、空保温箱和散落的餐票。
        for z in (-.64,.65):
            for i in range(20):
                a,b=i*math.tau/20,(i+1)*math.tau/20
                m.tube((0,.263+.227*math.cos(a),z+.227*math.sin(a)),(0,.263+.227*math.cos(b),z+.227*math.sin(b)),.047,"Soot",sides=6)
            m.tube((-.079,.264,z),(.079,.264,z),.159,"Steel",sides=12)
        m.box(0,.364,.05,.44,.17,1.14,"Enamel")
        m.box(0,.52,.37,.47,.34,.53,"TileGreen")
        m.box(0,.746,.34,.51,.19,.68,"Leather")
        m.tube((0,.28,-.65),(0,1.1,-.53),.065,"Steel")
        m.box(0,.72,-.53,.42,.66,.18,"Enamel",.91)
        m.tube((-.46,1.15,-.52),(.46,1.15,-.52),.034,"Soot")
        m.tube((0,.873,-.615),(0,.88,-.699),.105,"Ivory",sides=14)
        m.box(0,.95,.819,.66,.46,.52,"Saffron")
        m.box(0,1.19,.819,.69,.043,.53,"Ivory")
        m.box(0,1.017,1.096,.51,.145,.02,"Enamel")
        for j in range(5):
            m.box(-.3-.16*j,.036,.6*math.cos(j),.174,.014,.219,"Ivory",yaw=j)
    elif kind=="dispersal":
        for j in range(23):
            x,z=m.rng.uniform(-2.6,2.6),m.rng.uniform(-1.41,1.38)
            a=m.rng.random()*math.tau
            m.box(x,.023,.74*z,.212,.014,.29,"Ivory" if j%2 else "Canvas",.82,yaw=a)
            m.box(x,.033,.74*z,.112,.009,.05,"Enamel" if j%2 else "Oxide",.81,yaw=a)
        for j in range(7):
            x,z=m.rng.uniform(-2,1.91),m.rng.uniform(-1.09,.58)
            m.tube((x,.091,z),(x+.103,.091,z+.177),.085,"Steel" if j%2 else "Oxide",sides=9)
        m.box(.85,.091,.37,.397,.17,.326,"Leather",yaw=.51)
        m.tube((1.01,.186,.27),(1.17,.19,.32),.022,"Canvas",sides=6)
        trace(m,-.31,.012,.13,3.35,2.43,3,.17)
        trace(m,.14,.013,.62,1.55,2.4,1,-.49)
    elif kind=="waiting":
        for x in [-2.26,2.26]:
            m.box(x,1.3,0,.149,2.56,.154,"Steel")
        m.box(0,2.65,0,5.22,.143,1.72,"Iron")
        m.box(0,1.53,-.034,4.36,1.66,.11,"Steel")
        for j in range(5):
            m.panel(-1.75+j*.87,1.53,.026,.82,1.54,"Print",paper_uv(j))
        label(m,0,2.38,.69,2.43,.39,9)
        m.box(-.58,.559,.38,3.47,.107,.43,"Board")
        for x in [-1.9,.81]:
            m.box(x,.33,.38,.077,.53,.079,"Steel")
    elif kind=="fallen_post":
        m.tube((-.14,.082,-.15),(.76,.082,.037),.068,"Steel")
        m.box(.524,.139,.008,.89,.046,.466,"Oxide",.91,yaw=-.23)
        m.box(.525,.166,.004,.662,.019,.146,"Ivory",.89,yaw=-.23)
        trace(m,0,.013,0,1.97,1.73,0,.26)

for item in ("grocer","till","pharmacy","lodging","bench","sink","lantern","traffic","dispersal","waiting","fallen_post"):
    make("room_"+item,lambda m:aftermath(m,item))

for i in range(8):
    make("courtyard_"+str(i),lambda m:shop(m,i))
for name in ("drawer","medcart","counter","locker","cooler","hooks","shelf","fallen","papers","basket",
             "valise","can","bottle","bed","curtain","stairs","body","debris","rubbish","cycle","divider","glasschips","trace0","trace1","trace3"):
    make("room_"+name,lambda m:fixture(m,name))
for i in range(8,16):
    make("placard_"+str(i),lambda m:label(m,0,0,0,1.48,.62,i))
def street_side(m):
    # 道路一侧的配电表、破雨棚、公告和沿墙锈管。局部正 Z 是墙外。
    for s in (-1,1):
        m.tube((3.75*s,.07,.09),(3.75*s,3.37,.09),.069,"Oxide",sides=8)
        for y in [.45,2.17,3.21]:
            m.box(3.75*s,y,.073,.19,.05,.18,"Steel")
        m.cable((-.49,3.16,.14),(s*3.74,3.17,.11),.43,.015,"Soot",8)
        for j in range(3):
            x=s*(1.33+.69*j)
            m.box(x,2.19,.078,.58,.67,.147,"Soot")
            m.box(x,2.19,.153,.51,.60,.019,"Glass",.69)
            for k in [-1,0,1]:
                m.box(x+.15*k,2.19,.179,.019,.63,.03,"Iron")
            m.box(x,1.81,.127,.69,.075,.238,"Cement")
        # 旧窗沿外侧几段开裂的防雨布。
        for i in range(9):
            a=s*(.99+.231*i)
            b=a+s*.227
            mat="Canvas" if i%2==0 else "Oxide"
            z=.68 if i!=2 else .45
            y=2.64-.05*math.sin(3*i)
            p=[(a,2.83,.028),(b,2.83,.028),(b,y,z),(a,y,z)]
            m.face(p,mat,shade=.78)
            m.face(p[::-1],mat,shade=.62)
            m.box((a+b)/2,y-.064,z,.23,.124,.012,mat,.72,roll=.1)
    m.box(-.097,1.16,.088,1.16,1.52,.18,"Enamel",.82)
    for j in range(3):
        for i in range(2):
            x=-.36+.51*i
            y=.76+j*.43
            m.box(x,y,.212,.45,.375,.14,"Steel")
            m.box(x,y+.072,.291,.31,.133,.017,"Soot")
            m.box(x,y-.09,.286,.18,.057,.022,"Ivory",.72)
    for j in range(5):
        x=-.42+.156*j
        m.tube((x,1.89,.13),(x,3.09,.13),.022,"Iron")
        m.cable((x,3.09,.13),(3.75,3.37,.09),.38+.06*j,.015,"Soot",7)
    for i in range(7):
        m.panel(-2.45+m.rng.uniform(-.7,.96),m.rng.uniform(.88,1.45),.066+.008*i,.36,.5,
                "Print",paper_uv(i),lean=m.rng.uniform(-.3,.36),tint=.81)
    m.box(1.93,1.24,.065,1.82,.91,.11,"Steel",.66)
    m.panel(1.93,1.24,.127,1.74,.83,"ShopPrint",sign_uv(12),lean=-.027)
    m.panel(-2.17,.89,.168,.87,1.51,"Traces",region(0,1,2,2))
    m.box(2.14,.29,.32,.94,.56,.54,"Ivory",.79)
    for j in range(6):
        m.box(2.27,.16+j*.062,.603,.52,.023,.027,"Soot")
    m.cable((2.14,.18,.53),(3.75,.25,.07),.12,.018,"Oxide")

def shuttle(m):
    # 停在撤离路上的社区接驳车，门口剩下半扇车门与散落的登记单。
    m.box(0,.56,0,2.09,.54,5.82,"Soot",.8)
    m.box(0,1.01,0,2.29,.74,6.18,"TileGreen",.78)
    m.box(0,1.32,0,2.30,.17,6.20,"Ivory",.8)
    m.box(0,1.946,0,2.22,1.12,6.1,"Glass",.52)
    m.box(0,2.57,0,2.33,.21,6.28,"Ivory",.79)
    m.box(-.19,2.742,-.23,1.51,.22,2.6,"Steel",.8)
    for side in [-1,1]:
        for z in [-1.87,1.95]:
            m.tube((side*.878,.453,z),(side*1.17,.453,z),.454,"Soot",sides=14)
            m.tube((side*1.17,.453,z),(side*1.19,.453,z),.268,"Steel",sides=12)
            m.tube((side*1.19,.453,z),(side*1.21,.453,z),.091,"Oxide",sides=10)
        for i in range(7):
            m.box(1.12*side,1.93,-3.02+i*1.006,.084,1.08,.069,"Ivory",.69)
        m.box(1.12*side,1.738,-.022,.086,.042,6.11,"Steel")
        m.box(1.155*side,.817,.01,.035,.078,6.12,"Oxide")
        m.panel(1.182*side,1.03,.12,1.33,.31,"ShopPrint",sign_uv(9),yaw=side*math.pi*.5)
        for j in range(4):
            m.panel(1.19*side,1.96+.063*j,-2.63+.81*j,.29,.38,"Print",paper_uv(j),yaw=side*math.pi*.5,lean=.07*j)
        m.panel(1.192*side,1.17,1.04,.63,1.83,"Traces",region(0,1,2,2),yaw=side*math.pi*.5)
        m.box(0,.681,side*3.126,2.35,.23,.13,"Soot",.71)
        m.box(0,.729,side*3.206,.49,.16,.029,"Saffron",.75)
        for x in [-.83,.83]:
            m.box(x,.931,side*3.114,.43,.18,.077,"Oxide" if side<0 else "Ivory")
    m.panel(0,2.364,3.067,1.24,.204,"ShopPrint",sign_uv(9))
    m.tube((-.75,1.41,3.071),(.28,1.93,3.071),.017,"Soot")
    for j in range(8):
        x=1.35+m.rng.random()*.72
        z=2.56-m.rng.random()*2
        m.box(x,.092+.002*j,z,.198,.011,.263,"Ivory",.85,yaw=j*.74)
    trace(m,1.38,.082,.56,1.27,2.68,1,.36)
    m.box(-.62,2.809,2.27,.48,.34,.82,"Board",.66,yaw=.14)
    m.box(.25,2.907,2.21,.63,.57,.88,"Leather",.82,yaw=-.08)
    for i in range(2):
        m.cable((-1.165,2.55,1.85+.6*i),(1.165,2.55,1.85+.56*i),-.76,.019,"Canvas",8)

make("room_utility_wall",street_side)
make("room_shuttle",shuttle)

finish_blend()
print("EMBER_MODELS_READY",len(assets),"quarter")
