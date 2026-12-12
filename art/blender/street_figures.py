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

def sculpt_head(t,index):
    # 来自 MakeHuman CC0 的头颈裁片。沿头骨调整五官比例与面部染色。
    width=[.137,.128,.143,.146,.133,.136,.125,.155][index]
    depth=[.126,.119,.129,.124,.124,.124,.122,.135][index]
    def point(x,y,z):
        return (x*width,1.752+(y-8.4913)*.117,(.54-z)*depth)
    coords=[point(x,y,z) for x,y,z in head_mesh["vertices"]]
    for face in head_mesh["faces"]:
        face=list(reversed(face))
        shades=[]
        for i in face:
            x,y,z=head_mesh["vertices"][i]
            lip=math.exp(-((y-6.54)/.097)**2-(x/.32)**4)*max(0,min(1,(z-1.1)*3))
            orbit=math.exp(-((y-7.29)/.14)**2-((abs(x)-.31)/.23)**2)*max(0,min(1,(z-1)*3))
            k=(.95-.075*orbit)*(.80 if index>=5 else 1)
            shades.append((k*(1-.08*lip),k*(1-.31*lip),k*(1-.26*lip)))
        t.face([coords[i] for i in face],"Skin",shade=shades,smooth=True)
    for side in (-1,1):
        x,y,z=point(side*.309,7.284,1.24)
        t.rings([(x,y-.013,z,.004,.005),(x,y-.008,z,.012,.012),
                 (x,y,z,.016,.016),(x,y+.008,z,.013,.013),(x,y+.013,z,.004,.005)],"Ivory",12,.74)
        t.tube((x,y,z-.014),(x,y,z-.016),.0074,"Leather",sides=12,tint=.64)
        t.tube((x,y,z-.016),(x,y,z-.017),.0038,"Soot",sides=10)
        t.tube(point(side*.13,7.57,1.49),point(side*.32,7.61,1.48),.0048,"Leather",.006,7,.60)
        t.tube(point(side*.32,7.61,1.48),point(side*.51,7.55,1.38),.006,"Leather",.002,7,.60)
    if index==4:
        for side in [-1,1]:
            x,y,z=point(side*.31,7.28,1.53)
            t.box(x,y+.019,z,.067,.003,.005,"Steel",.72)
            t.box(x,y-.017,z,.067,.003,.005,"Steel",.72)
            for edge in [-1,1]:
                t.box(x+edge*.033,y,z,.003,.038,.005,"Steel",.72)
        t.box(0,1.614,-.126,.025,.003,.006,"Steel",.72)

def actor(name,index):
    rng=random.Random(index+33);undead=index>=5; bulky=name=="bloater"
    scale=1.16 if bulky else 1.0
    coat=["Coat","Canvas","Coat","Denim","Leather","Canvas","Coat","Leather"][index]
    tone=[1.0,1.0,.90,.78,.93,.69,.62,.75][index]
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
        if name not in ("guard","mechanic"):
            hair(t,name)
        t.rings([(0,.905,.137,.117,.062),(0,.955,.176,.159,.092),(0,1.12,.19,.171,.104),
                 (0,1.27,.165,.162,.093),(0,1.34,.149,.118,.076)],"Canvas",16,.87)
        t.box(0,1.065,.284,.241,.194,.045,"Coat",.83)
        t.box(0,1.192,.277,.281,.086,.053,"Canvas",.93,roll=.035)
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
        for j in range(4):
            t.box(rng.uniform(-.14,.14),rng.uniform(.94,1.27),-.146,.043,.09,.014,"Oxide",.58,roll=rng.uniform(-.5,.5))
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
        a.rings([(elbow[0],1.055,.016,.071,.073),(elbow[0],1.096,.022,.077,.079),
                 (x+sign*.063,1.145,.023,.079,.081),(x+sign*.027,1.272,.011,.084,.095),
                 (x,1.37,0,.086,.091),(x-sign*.031,1.408,.006,.056,.062)],coat,17,tone*.96)
        shoulder=attach(a,"Arm"+letter,(x,1.351,.006))
        fore=Batch(417+index)
        fore.rings([(x+sign*.058,.843,-.083,.062,.062),(x+sign*.063,.908,-.057,.067,.074),
                    (x+sign*.075,1.032,.002,.079,.075),(elbow[0],1.094,.022,.074,.076)],coat,17,tone*.96)
        fore.rings([(x+sign*.057,.827,-.089,.064,.061),(x+sign*.06,.868,-.08,.067,.062)],"Canvas",14,.91)
        fore.rings([(x+sign*.048,.730,-.118,.035,.039),(x+sign*.057,.77,-.117,.045,.050),
                    (x+sign*.061,.824,-.096,.05,.060),(x+sign*.057,.857,-.084,.040,.043)],"Skin",15,.65 if undead else .84)
        fore.tube((x+sign*.044,.792,-.145),(x+sign*.015,.756,-.149),.017,"Skin",.011,9)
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
