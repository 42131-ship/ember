"""街景植被及越肩镜头里最近的人物。肢体枢轴与原步态逻辑一致。"""
def foliage(m,kind):
    rng=m.rng
    small=kind=="thicket"
    H=1.5 if small else (6.7 if kind=="poplar" else 5.7)
    trunk=[(0,0,0),(.08,H*.33,.05),(-.09,H*.58,.13),(.12,H*.82,-.04),(.08,H,0)]
    for i in range(4):
        m.tube(trunk[i],trunk[i+1],(.19-i*.039)*H/6,"Bark",(.15-i*.04)*H/6,9)
    for i in range(20 if not small else 12):
        angle=i*2.399+rng.uniform(-.3,.3);f=(i+.5)/20
        base=Vector((.04,H*(.24+.66*f),.045))
        axis=Vector((math.cos(angle),0,math.sin(angle)))
        reach=H*(.26-.12*f)*rng.uniform(.77,1.35)
        elbow=base+axis*reach*.60+Vector((0,H*.085,0))
        end=base+axis*reach+Vector((0,H*(.15+.09*rng.random()),0))
        m.tube(base,elbow,.061*(H/6)*(1-.55*f),"Bark",.038*H/6,7)
        m.tube(elbow,end,.039*H/6,"Bark",.013*H/6,6)
        for j in range(3):
            a=angle+(-1 if j%2 else 1)*rng.uniform(.45,1.35)
            side=Vector((math.cos(a),0,math.sin(a)))*reach*rng.uniform(.25,.47)
            start=elbow.lerp(end,j/3);tip=start+side+Vector((0,.23*H/5,0))
            m.tube(start,tip,.021*H/6,"Bark",.007*H/6,5)
            if kind=="dead_tree":continue
            for k in range(2):
                c=tip+Vector((rng.uniform(-.18,.18),.23*H/5,rng.uniform(-.18,.18)))
                m.panel(c.x,c.y,c.z,(1.32 if small else 1.65)*H/5,(1.35 if small else 1.8)*H/5,
                        "Foliage",(0,0,1,1),yaw=a+k*1.53,lean=rng.uniform(-.27,.27),tint=rng.uniform(.66,.94))
for i,name in enumerate(["poplar","dead_tree","thicket"]):
    m=Batch(991+i);foliage(m,name)
    export_nodes(name,[m.object(name)],(i*7,78))

def travel_kit(t, name, coat):
    # 耐磨夹克的前襟、下垂兜帽和肘肩接缝占据越肩画面最大的投影面积。
    hood = [(0,1.18,.118,.06,.049),(0,1.245,.122,.151,.087),
            (.008,1.331,.116,.181,.105),(0,1.405,.080,.166,.096),
            (0,1.462,.026,.115,.083)]
    t.rings(hood,coat,21,.88)
    for sign in (-1,1):
        t.tube((sign*.09,1.456,.06),(sign*.165,1.36,.139),.013,"Canvas",.019,8,.82)
        t.tube((sign*.165,1.36,.139),(sign*.068,1.236,.174),.019,coat,.009,8,.73)
        t.tube((sign*.185,1.327,-.076),(sign*.104,1.28,-.139),.008,"Canvas",.006,7,.84)
        t.box(sign*.129,1.155,-.126,.109,.116,.022,coat,.79,roll=sign*.12)
        t.box(sign*.129,1.211,-.137,.121,.033,.021,"Canvas",.76,roll=sign*.12)
        t.tube((sign*.182,.944,-.069),(sign*.116,.872,-.114),.009,"Leather",sides=6)
    t.tube((.014,.824,-.118),(.009,1.32,-.15),.009,"Steel",.006,6,.71)
    # 有缠带的旧毯、提手、侧挂小包和职业用品，留出头肩轮廓。
    t.tube((-.175,.97,.229),(.16,.95,.237),.072,"Leather",.059,13,.89)
    for x in [-.103,.079]:
        t.tube((x,.972,.232),(x+.024,.970,.232),.075,"Canvas",.074,14,.72)
    t.cable((-.064,1.321,.202),(.064,1.321,.202),-.035,.009,"Leather",7)
    if name=="rider":
        t.rings([(.16,.953,.20,.048,.042),(.161,.98,.205,.057,.052),
                 (.168,1.119,.195,.052,.049),(.168,1.137,.192,.041,.040)],"Canvas",14,.84)
        t.box(.01,1.136,.318,.092,.029,.009,"Saffron",.66,roll=.09)
    elif name=="nurse":
        t.box(.02,1.04,.315,.163,.104,.039,"Ivory",.84)
        t.box(.02,1.04,.338,.069,.022,.005,"Oxide")
        t.box(.02,1.04,.338,.022,.065,.006,"Oxide")
    elif name=="mechanic":
        for j in range(3):
            t.tube((.131+j*.016,.88,.16),(.151+j*.02,1.081+j*.017,.17),.009,"Steel",sides=6)
    elif name=="teacher":
        t.box(-.08,1.066,.295,.126,.18,.026,"Board",.82,roll=-.12)
    elif name=="guard":
        t.box(-.168,1.28,-.122,.065,.103,.035,"Soot")
        t.tube((-.182,1.31,-.117),(-.188,1.422,-.102),.005,"Soot",sides=6)

def hair(t,name):
    # 发际随面部抬高，后脑垂向衣领；交叠发束沿头骨旋转。
    rng=random.Random(219+len(name))
    rows=[]
    steps=32
    for ring in range(8):
        f=ring/7
        row=[]
        for i in range(steps):
            a=math.tau*i/steps
            edge=1.52+.14*(.5-.5*math.sin(a))+.009*math.sin(5*a)
            ang=(1-f)*(1.82+.26*math.sin(a))+f*.12
            row.append((.126*math.cos(a)*math.sin(ang)-.014*f,
                        edge+(1.779-edge)*math.sin(f*math.pi*.5),
                        .014+.123*math.sin(a)*math.sin(ang)))
        rows.append(row)
    for r in range(7):
        for i in range(steps):
            j=(i+1)%steps
            t.face([rows[r][j],rows[r][i],rows[r+1][i],rows[r+1][j]],"Leather",shade=.44+.07*math.sin(i*1.8),smooth=True)
    t.face(list(reversed(rows[-1])),"Leather",shade=.49)
    for j in range(38):
        a0=math.tau*j/38
        trail=[]
        for k in range(7):
            f=k/6
            a=a0+.42*(1-f)+.10*math.sin(3*a0)
            phi=.27+f*(1.62+.39*math.sin(a))
            trail.append(Vector((.13*math.sin(phi)*math.cos(a)-.012*(1-f),
                                 1.644+.138*math.cos(phi),
                                 .015+.125*math.sin(phi)*math.sin(a))))
        for k in range(6):
            t.tube(trail[k],trail[k+1],.0065*(1-.08*k),"Leather",.005*(1-k*.09),5,
                   .65 if j%4 else .80)
    for i in range(steps):
        j=(i+1)%steps
        a=math.tau*i/steps
        tip=Vector(rows[0][j])+Vector((.009*math.cos(a),-rng.uniform(.018,.042),.009*math.sin(a)))
        t.face([rows[2][j],rows[2][i],tip],"Leather",shade=rng.uniform(.35,.56),smooth=True)
    if name=="nurse":
        t.rings([(0,1.495,.127,.044,.046),(0,1.55,.139,.072,.062),(0,1.605,.124,.065,.049)],"Leather",17,.42)

head_mesh=json.loads((Path(BLEND_FILE).parent/"head_form.json").read_text("utf8"))

def courier_cut(t):
    # 头盔压平的短发。贴合头顶的底层先封住发缝，外层发束分开额角和后颈。
    rng=random.Random(839)
    def point(a,f,spread):
        rise=max(0,-math.sin(a))
        low=1.563+.128*rise**1.38+.058*abs(math.cos(a))+.008*math.sin(9*a)
        phi=(1-f)*(.51*math.pi+.33*math.sin(a))+.061
        return Vector((-.011*f+(.113+spread)*math.cos(a)*math.sin(phi),
                       low+(1.784-low)*math.sin(f*math.pi*.5),
                       .005+(.129+spread)*math.sin(a)*math.sin(phi)))
    steps=52
    for i in range(steps):
        a=math.tau*i/steps
        b=a+math.tau/steps
        for j in range(9):
            v=j/9
            w=(j+1)/9
            t.face([point(b,v,0),point(a,v,0),point(a,w,0),point(b,w,0)],"WetHair",shade=.8,smooth=True)
    t.face([point(math.tau*i/steps,1,0) for i in reversed(range(steps))],"WetHair",shade=.85)
    # 梳向随头骨变，前额留短绺，发尖向外翘。
    for i in range(101):
        a=i*2.399963
        start=rng.uniform(.39,1.06)
        end=rng.uniform(-.139,.25)
        c=rng.uniform(.025,.17)
        curl=rng.uniform(-.04,.035)
        edges=[]
        for j in range(7):
            u=j/6
            v=start+(end-start)*u
            k=a-.87*(1-u)+.21*math.cos(a*5)*u+curl*math.sin(4*u)
            offset=.003+.007*math.sin(4*u)+(.020+.013*math.sin(a*9))*u**6
            w=max(.002,c*(1-u**2))
            edges.append([point(k-w,v,offset),point(k,v+.006,offset+.005),point(k+w,v,offset)])
        tint=rng.uniform(.7,1)
        for low,high in zip(edges[1:],edges):
            for j in [0,1]:
                t.face([low[j+1],low[j],high[j],high[j+1]],"WetHair",shade=tint*(.84 if j else 1),smooth=True)

def sculpt_head(t,index):
    # 来自 MakeHuman CC0 的头颈裁片。沿头骨调整五官比例与面部染色。
    width=[.137,.128,.143,.146,.133,.136,.125,.155][index]
    depth=[.126,.119,.129,.124,.124,.124,.122,.135][index]
    def point(x,y,z):
        return (x*width,1.752+(y-8.4913)*.117,(.54-z)*depth)
    coords=[point(x,y,z) for x,y,z in head_mesh["vertices"]]
    for face_id,face in enumerate(head_mesh["faces"]):
        face=list(reversed(face))
        shades=[]
        for i in face:
            x,y,z=head_mesh["vertices"][i]
            lip=math.exp(-((y-6.54)/.097)**2-(x/.32)**4)*max(0,min(1,(z-1.1)*3))
            orbit=math.exp(-((y-7.29)/.14)**2-((abs(x)-.31)/.23)**2)*max(0,min(1,(z-1)*3))
            k=(.98-.099*orbit)*(.80 if index>=5 else 1)
            if index==0 and z>.6:
                stubble=max(0,min(1,(6.69-y)*2.7))*(1-math.exp(-(x/.21)**4-(y-6.54)**2/.018))
                k*=1-stubble*(.092+.065*math.sin(174*x+133*y))
            shades.append((k*(1-.08*lip),k*(1-.31*lip),k*(1-.26*lip)))
        if index<5:
            mat=["Courier","Medic","Mature","Mature","Mature"][index]
            uv=[((u*2048-1232)/816,(v*2048-256)/1472) for u,v in reversed(head_mesh["uv"][face_id])]
            t.face([coords[i] for i in face],mat,uv,shade=shades,smooth=True)
        else:
            t.face([coords[i] for i in face],"Skin",shade=shades,smooth=True)
    for side in (-1,1):
        x,y,z=point(side*.309,7.284,1.24)
        t.rings([(x,y-.013,z,.004,.005),(x,y-.008,z,.012,.012),
                 (x,y,z,.016,.016),(x,y+.008,z,.013,.013),(x,y+.013,z,.004,.005)],"Ivory",12,.74)
        t.tube((x,y,z-.014),(x,y,z-.016),.0074,"Leather",sides=12,tint=.64)
        t.tube((x,y,z-.016),(x,y,z-.017),.0038,"Soot",sides=10)
        t.tube(point(side*.13,7.52,1.49),point(side*.32,7.58,1.48),.0036,"Leather",.004,7,.66)
        t.tube(point(side*.32,7.58,1.48),point(side*.51,7.55,1.38),.004,"Leather",.001,7,.66)
    if index==4:
        for side in [-1,1]:
            x,y,z=point(side*.31,7.28,1.53)
            t.box(x,y+.019,z,.067,.003,.005,"Steel",.72)
            t.box(x,y-.017,z,.067,.003,.005,"Steel",.72)
            for edge in [-1,1]:
                t.box(x+edge*.033,y,z,.003,.038,.005,"Steel",.72)
        t.box(0,1.614,-.126,.025,.003,.006,"Steel",.72)

def oilskin(m,rows,mat,n,start=0):
    # 斜向收褶沿着躯干的受力方向，肘部和腰侧保留不匀的湿痕。
    loops=[]
    for j,(x,y,z,w,d,tint,fold) in enumerate(rows):
        row=[]
        for i in range(n):
            a=math.tau*i/n
            h=.006*math.sin(a*3+start+y*5)+.009*math.sin(a*2+y*9)
            t=(1+.026*math.sin(5*a+y*13))*(1+.017*math.cos(9*a-7*y))
            u=.7*math.cos(a*4+y*16)+.3*math.cos(a*8+y*37)
            r=t+u*fold
            p=(x+r*w*math.cos(a),y+h,z+d*r*math.sin(a))
            light=tint*(.96+.055*math.sin(3*a+7*y)+.04*u)
            row.append((p,light))
        loops.append(row)
    for lo,hi in zip(loops,loops[1:]):
        for i in range(n):
            k=(i+1)%n
            patch=[lo[k],lo[i],hi[i],hi[k]]
            m.face([q[0] for q in patch],mat,shade=[q[1] for q in patch],smooth=True)
    m.face([p for p,k in loops[0]],mat,shade=.61)
    m.face([p for p,k in reversed(loops[-1])],mat,shade=.81)

def rider_jacket(t):
    oilskin(t,[(0,.77,.012,.189,.139,.68,.05),(0,.792,.018,.213,.152,.9,.03),
               (0,.806,.018,.204,.146,.72,.034),(0,.825,.018,.212,.151,.96,.074),
               (.007,.89,.015,.216,.149,.93,.078),(.002,.916,.014,.198,.14,.72,.04),
               (.002,.935,.012,.207,.148,.96,.087),(-.005,.969,.015,.214,.15,.95,.056),
               (0,1.05,.014,.219,.158,.91,.04),(0,1.18,.0,.239,.159,.91,.035),
               (0,1.28,0,.248,.165,1,.045),(0,1.372,.002,.271,.142,.96,.051),
               (0,1.415,0,.223,.127,.91,.029),(0,1.437,0,.148,.102,.76,.038)],"Transit",26)
    # 旧兜帽外翻，肩胛与布包之间露出多层下垂布边。
    for j in range(3):
        strip=[]
        for i in range(25):
            a=math.pi*i/24
            k=math.sin(a)
            x=(.17+.012*j)*math.cos(a)
            h=1.483-j*.022-(.046+.01*j)*k+.01*math.cos(a*3)
            z=-.004+(.178+.036*j)*k
            strip.append([(x*.87,h+.001,z-.019),(x,h+.024+.01*k,z),
                          (x*1.01,h+.018,z+.014),(x,h-.004,z+.018),(x*.97,h-.029,z-.015)])
        for last,nxt in zip(strip,strip[1:]):
            for i,tint in enumerate([.65,1,.85,.59]):
                t.face([last[i],nxt[i],nxt[i+1],last[i+1]],"Transit",shade=tint,smooth=True)
    for side in [-1,1]:
        # 织带顺着肩膀向前压入夹克，旧铜扣和磨白滚边保留不同粗糙度。
        path=[(.15,1.11,-.17),(.17,1.275,-.146),(.165,1.396,-.098),
              (.153,1.443,-.019),(.17,1.42,.088),(.17,1.365,.17),(.147,1.22,.234)]
        for a,b in zip(path,path[1:]):
            x,y,z=a
            u,v,w=b
            t.tube((side*x,y,z),(side*u,v,w),.022,"Leather",sides=8,tint=.84)
            t.tube((side*(x+.02),y+.003,z),(side*(u+.02),v+.003,w),.0045,"Selvedge",sides=5,tint=.75)
        t.box(side*.168,1.267,-.169,.065,.045,.012,"Steel",.77,roll=side*.055)
        t.box(side*.168,1.267,-.176,.051,.023,.012,"Leather",.73,roll=side*.055)
    # 背囊翻盖靠一侧挂有电台呼号牌和远行扣。
    t.box(.018,1.195,.332,.101,.051,.008,"Canvas",.81,roll=-.068)
    for j in range(3):
        t.box(.011,1.18+j*.012,.338,.069 if j<2 else .047,.004,.004,"Selvedge",.98,roll=-.065)
    for j in range(10):
        x=.137+.018*math.cos(j*math.tau/10)
        y=1.112+.028*math.sin(j*math.tau/10)
        u=.137+.018*math.cos((j+1)*math.tau/10)
        v=1.112+.028*math.sin((j+1)*math.tau/10)
        t.tube((x,y,.322),(u,v,.322),.004,"Steel",sides=5,tint=.97)
    t.tube((.146,1.112,.321),(.158,.987,.30),.006,"Saffron",.004,6,.91)

def rider_sleeve(a,x,side):
    at=lambda s: x+side*s
    rows=[(.07,1.04,.012,.074,.076,.62,.023),(.07,1.07,.02,.081,.083,.86,.034),
          (.071,1.102,.023,.091,.086,.94,.063),(.069,1.118,.018,.083,.079,.7,.05),
          (.071,1.135,.019,.085,.097,.97,.071),(.066,1.152,.027,.08,.088,.76,.041),
          (.062,1.168,.024,.093,.102,.87,.067),(.053,1.203,.019,.092,.103,.91,.055),
          (.04,1.226,.017,.086,.091,.83,.044),(.034,1.238,.012,.093,.103,.99,.058),
          (.017,1.306,.007,.095,.106,.97,.043),(.001,1.353,.005,.096,.105,.95,.044),
          (-.022,1.397,.002,.093,.097,.97,.023),(-.047,1.431,.002,.069,.081,.88,.036),
          (-.056,1.446,-.001,.041,.043,.7,.031)]
    oilskin(a,[(at(d),*row) for d,*row in rows],"Transit",18,start=side)
    for j in range(12):
        edge=.026+j*.012
        a.tube((at(.124-.37*edge),1.193+edge,.018),(at(.122-.37*edge),1.199+edge,.02),.0019,"Selvedge",sides=4,tint=.77)
    # 反光带局部磨损，织唛只保留在右臂背面。
    if side>0:
        a.box(at(.073),1.301,.095,.091,.066,.014,"Coat",.86,yaw=.48,roll=.05)
        a.box(at(.076),1.305,.103,.066,.038,.009,"Saffron",.83,yaw=.48,roll=.05)
        for j in [-1,0,1]:
            a.box(at(.08+j*.013),1.306,.109-j*.007,.006,.027,.004,"Denim",.77,roll=.28)

def actor(name,index):
    rng=random.Random(index+33);undead=index>=5; bulky=name=="bloater"
    scale=1.16 if bulky else 1.0
    coat=["Transit","Canvas","Coat","Denim","Leather","Canvas","Coat","Leather"][index]
    tone=[1.0,1.0,.96,.92,1.0,.98,.91,.93][index]
    root=bpy.data.objects.new(name,None);bpy.context.collection.objects.link(root)
    objs=[root]
    def attach(batch,key,at):
        obj=batch.object(name+"_"+key)
        pivot=bpy.data.objects.new(key,None);bpy.context.collection.objects.link(pivot)
        pivot.parent=root;pivot.location=xyz(at)
        obj.parent=pivot;obj.location=tuple(-v for v in xyz(at));objs.extend([pivot,obj])
        return pivot
    t=Batch(index+333)
    # 髋、下摆、腋窝、肩线、领口由相连截面构成，褶皱直接进入近景轮廓。
    if name=="rider":
        rider_jacket(t)
    else:
        t.rings([(0,.77,.018,.17*scale,.12),(0,.86,.018,.205*scale,.145),
                 (0,.94,.013,.194*scale,.138),(0,1.04,.012,.22*scale,.151),
                 (0,1.24,.0,.242*scale,.154),(0,1.37,.0,.262*scale,.126),
                 (0,1.43,0,.17*scale,.105),(0,1.45,.0,.091,.090)],coat,22,tone)
    t.rings([(0,.78,.017,.188*scale,.124),(0,.815,.017,.205*scale,.14)],"Leather",18,.82)
    t.rings([(0,1.39,0,.089,.081),(0,1.51,-.007,.078,.075)],"Skin",16,.78)
    t.rings([(0,1.40,.016,.140,.116),(0,1.475,.012,.107,.10)],coat,20,.76)
    sculpt_head(t,index)
    if name in ("guard","mechanic") or undead:
        hair(t,name)
    if name in ("guard","mechanic"):
        t.rings([(0,1.665,.002,.129,.13),(0,1.695,.0,.135,.14),
                 (0,1.745,.003,.111,.12),(0,1.773,.01,.062,.074)],"Canvas" if name=="rider" else "Coat",22,.87)
        t.box(0,1.684,-.113,.209,.016,.125,"Leather",.75)
    # 立体背囊、压缩带、卷毯与扣环，从越肩镜头能读出使用历史。
    if not undead:
        travel_kit(t,name,coat)
        if name=="rider":
            courier_cut(t)
            cards=json.loads((Path(BLEND_FILE).parent/"courier_hair.json").read_text("utf8"))
            points=[(.105*x-.02*(y-7.5),1.765+(y-8.4913)*.096,(.54-z)*.121) for x,y,z in cards["vertices"]]
            for face in cards["faces"]:
                ids=list(reversed(face))
                t.face([points[i] for i in ids],"CourierHair",[(cards["uv"][i][0],1-cards["uv"][i][1]) for i in ids],smooth=True)
        elif name not in ("guard","mechanic"):
            hair(t,name)
        canvas="Satchel" if name=="rider" else "Canvas"
        t.rings([(0,.905,.137,.117,.062),(0,.955,.176,.159,.092),(0,1.12,.19,.171,.104),
                 (0,1.27,.165,.162,.093),(0,1.34,.149,.118,.076)],canvas,16,.94)
        # 软包前袋与翻盖沿弧面收边，背视图能读出鼓胀与下坠。
        t.rings([(.017,.936,.253,.098,.033),(.012,.97,.259,.128,.053),
                 (.01,1.074,.256,.143,.067),(.003,1.153,.253,.137,.059),
                 (-.007,1.17,.25,.116,.044)],canvas,19,1)
        t.rings([(-.012,1.139,.266,.12,.041),(-.01,1.162,.255,.149,.070),
                 (0,1.206,.235,.148,.088),(.005,1.25,.211,.137,.083)],coat,19,.84)
        for sign in (-1,1):
            t.tube((sign*.126,1.14,.281),(sign*.122,.99,.285),.006,"Board",.004,6,.73)
        if name=="rider":
            # 斜挎折叠地图、磨白包边、雨布和水壶形成三个不同的明度层次。
            t.box(-.13,1.138,.314,.092,.136,.018,"Selvedge",.96,roll=.24)
            t.box(-.121,1.139,.325,.07,.114,.004,"Ivory",.97,roll=.13)
            for j in range(5):
                t.box(-.12,1.12+j*.011,.329,.049,.002,.003,"Denim",.86,roll=.14)
            for side in [-1,1]:
                t.tube((.128*side,1.147,.282),(.119*side,.969,.288),.005,"Selvedge",.004,6,.93)
                t.tube((.118*side,.97,.289),(side*.021,.953,.304),.004,"Selvedge",.004,6,.83)
                for j in range(6):
                    t.box(side*.097,1.076-j*.014,.328,.014,.004,.002,"Selvedge",.89)
            for j in range(3):
                t.cable((-.146,1.416-j*.017,.142),(.132,1.42-j*.016,.142),.039,.007,"Transit" if j<2 else "Selvedge",13)
            for j in range(5):
                t.box(.01,1.138,.333-j*.0001,.089,.006,.005,"Saffron",.95,roll=.13)
            t.tube((-.17,.947,.174),(-.18,1.096,.191),.047,"Enamel",.049,14,.87)
            t.tube((-.18,1.096,.191),(-.181,1.118,.195),.034,"Steel",sides=10)
            t.rings([(.108,.831,.168,.058,.05),(.10,.875,.184,.105,.064),
                     (.086,.922,.178,.113,.065),(.071,.944,.169,.099,.056)],"Denim",15,.89)
        t.tube((-.189,1.315,.147),(.189,1.315,.147),.071,"Coat",sides=14)
        for side in (-1,1):
            x=side*.105
            t.tube((x,1.32,.25),(x,.94,.264),.014,"Leather",sides=7)
            t.box(x,1.108,.295,.041,.039,.012,"Steel")
            t.tube((side*.14,1.414,.1),(side*.162,1.28,-.13),.026,"Leather",sides=7)
            t.tube((side*.162,1.28,-.13),(side*.14,.96,-.14),.025,"Leather",sides=7)
        t.box(.16,.89,-.065,.10,.12,.081,"Canvas",.76)
        # 背囊织带贴着软包弧面走，避免越肩视角下只剩一块方形色块。
        for side in (-1,1):
            x=side*.098
            t.box(x,1.078,.307,.031,.244,.012,"Coat",.84,roll=side*.028)
            t.box(x,1.185,.31,.049,.041,.014,"Steel",1.0)
        t.tube((-.175,.98,.19),(-.19,1.19,.20),.042,"Enamel",sides=12)
        t.tube((-.19,1.19,.20),(-.19,1.22,.20),.038,"Steel",sides=12)
        t.box(.162,1.17,.201,.060,.132,.036,"Oxide",.93,roll=.20)
    else:
        # 撤离中遗落的工装细节和失衡的衣摆。
        for j in range(9):
            t.box(rng.uniform(-.14,.14),rng.uniform(.94,1.27),-.146,.021+rng.random()*.027,.09,.014,"Stained",.68,roll=rng.uniform(-.5,.5))
        for j in range(17):
            a=math.tau*j/17
            t.face([(.189*scale*math.cos(a),.885,.018+.148*math.sin(a)),(.19*scale*math.cos(a+.36),.885,.018+.148*math.sin(a+.36)),(.21*scale*math.cos(a+.18),rng.uniform(.676,.821),.018+.163*math.sin(a+.18))],coat,shade=.87)
        if name=="walker":
            t.tube((-.136,1.389,-.115),(.029,1.193,-.163),.009,"Canvas",sides=6)
            t.box(.03,1.14,-.161,.078,.104,.011,"Ivory",.87,roll=.24)
            t.box(.03,1.154,-.169,.051,.028,.008,"Oxide",.7,roll=.24)
        elif name=="screamer":
            t.rings([(0,1.3,.08,.192,.115),(0,1.39,.04,.19,.104),(0,1.47,0,.123,.122)],"Canvas",18,.78)
            t.box(-.126,1.269,-.14,.115,.064,.02,"Saffron",.84,roll=.21)
        else:
            for h in (1.09,1.133):
                t.rings([(0,h,.01,.268,.159),(0,h+.027,.01,.269,.16)],"Selvedge",18,.72)
    attach(t,"Torso",(0,0,0))
    for sign,letter in [(-1,"L"),(1,"R")]:
        hip=sign*.112*scale;l=Batch(91+index)
        l.rings([(hip,.11,.013,.075,.079),(hip,.22,.018,.080,.074),(hip,.29,.029,.087,.079),
                 (hip,.40,.010,.076,.088),(hip,.47,-.005,.085,.099),(hip,.55,.001,.090,.099),
                 (hip,.69,.012,.105,.114),(hip,.83,.015,.114,.112)],"Denim",16,.75 if undead else .92)
        l.box(hip+sign*.084,.634,.004,.035,.139,.13,"Denim",.77)
        l.rings([(hip,.018,-.046,.084,.138),(hip,.048,-.047,.091,.145),(hip,.086,-.04,.09,.14),
                 (hip,.136,.0,.081,.091),(hip,.217,.018,.078,.072)],"Leather",18,.67)
        l.rings([(hip,.011,-.047,.087,.141),(hip,.038,-.047,.092,.147)],"Soot",18,.71)
        attach(l,"Leg"+letter,(hip,.79,.014))
        a=Batch(211+index);x=sign*.247*scale
        elbow=(x+sign*.073,1.082,.022)
        if name=="rider":
            rider_sleeve(a,x,sign)
        else:
            a.rings([(elbow[0],1.055,.016,.071,.073),(elbow[0],1.096,.022,.077,.079),
                     (x+sign*.063,1.145,.023,.079,.081),(x+sign*.027,1.272,.011,.084,.095),
                     (x,1.37,0,.086,.091),(x-sign*.031,1.408,.006,.056,.062)],coat,17,tone*.96)
        if not undead:
            a.rings([(x+sign*.048,1.186,.014,.084,.094),(x+sign*.045,1.195,.017,.086,.097),(x+sign*.042,1.201,.018,.084,.094)],coat,16,.84)
            if name=="rider":
                a.rings([(x+sign*.018,1.284,.01,.088,.101),(x+sign*.014,1.3,.009,.091,.102)],"Selvedge",17,.69)
                a.rings([(x+sign*.020,1.27,.01,.089,.102),(x+sign*.018,1.28,.01,.09,.102)],"Coat",17,.86)
        shoulder=attach(a,"Arm"+letter,(x,1.351,.006))
        fore=Batch(417+index)
        fore.rings([(x+sign*.058,.843,-.083,.062,.062),(x+sign*.063,.908,-.057,.067,.074),
                    (x+sign*.075,1.032,.002,.079,.075),(elbow[0],1.094,.022,.074,.076)],coat,17,tone*.96)
        fore.rings([(x+sign*.057,.827,-.089,.064,.061),(x+sign*.06,.868,-.08,.067,.062)],"Canvas",14,.91)
        fore.rings([(x+sign*.048,.730,-.118,.035,.039),(x+sign*.057,.77,-.117,.045,.050),
                    (x+sign*.061,.824,-.096,.05,.060),(x+sign*.057,.857,-.084,.040,.043)],"Skin",15,.65 if undead else .84)
        fore.tube((x+sign*.044,.792,-.145),(x+sign*.015,.756,-.149),.017,"Skin",.011,9)
        for j in range(4):
            finger=(x+sign*(.039+.012*j),.751,-.149+j*.019)
            curl=(x+sign*(.026+.009*j),.713+.003*abs(j-1),-.149+j*.019)
            fore.tube(finger,curl,.013,"Skin",.011,7,.84)
            fore.tube(curl,(curl[0]-sign*.018,curl[1]-.002,curl[2]),.011,"Skin",.009,7,.84)
        for y,z,r in [(1.055,.016,.081),(1.082,.022,.078)]:
            fore.rings([(elbow[0],y-.014,z,r*.96,r*.89),(elbow[0],y,z+.003,r,r*.99),
                        (elbow[0],y+.01,z,r*.94,r*.9)],coat,15,.85)
        lower=attach(fore,"Fore"+letter,elbow)
        lower.parent=shoulder
        lower.location=Vector(xyz(elbow))-shoulder.location
    export_nodes(name,objs,((index%4)*2,88+(index//4)*3))

for i,n in enumerate(["rider","nurse","mechanic","guard","teacher","walker","screamer","bloater"]):actor(n,i)
finish_blend()
print("EMBER_MODELS_READY",len(builders)+3+8,"street")
