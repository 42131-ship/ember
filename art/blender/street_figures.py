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
    t=Batch(index+333)
    # 髋、下摆、腋窝、肩线、领口由相连截面构成，褶皱直接进入近景轮廓。
    t.rings([(0,.77,.018,.17*scale,.12),(0,.86,.018,.205*scale,.145),
             (0,.94,.013,.194*scale,.138),(0,1.04,.012,.22*scale,.151),
             (0,1.24,.0,.242*scale,.154),(0,1.37,.0,.262*scale,.126),
             (0,1.43,0,.17*scale,.105),(0,1.45,.0,.091,.090)],coat,22,tone)
    t.rings([(0,.78,.017,.188*scale,.124),(0,.815,.017,.205*scale,.14)],"Leather",18,.82)
    t.rings([(0,1.39,0,.089,.081),(0,1.51,-.007,.078,.075)],"Skin",16,.78)
    t.rings([(0,1.40,.016,.140,.116),(0,1.475,.012,.107,.10)],coat,20,.76)
    head=.025 if undead else 0
    t.rings([(head,1.47,-.03,.067,.079),(head,1.504,-.033,.091,.10),(head,1.57,-.023,.109,.111),
             (head,1.624,-.013,.116,.114),(head,1.69,-.003,.113,.109),(head,1.735,.002,.087,.090),
             (head,1.755,.004,.044,.052)],"Skin",22,.72 if undead else .94)
    t.rings([(head,1.595,-.125,.023,.012),(head,1.62,-.136,.024,.024),(head,1.65,-.113,.012,.012)],"Skin",10,.84)
    for side in (-1,1):
        t.rings([(head+side*.113,1.575,.002,.014,.019),(head+side*.115,1.611,0,.019,.024),
                 (head+side*.111,1.635,.004,.015,.014)],"Skin",10,.83)
        t.box(head+side*.046,1.643,-.12,.046,.011,.014,"Soot",.70,roll=side*.05)
        t.box(head+side*.048,1.629,-.12,.031,.007,.012,"Leather",.59)
    t.rings([(head,1.663,.016,.116,.105),(head,1.71,.015,.117,.112),
             (head,1.745,.01,.086,.088),(head,1.762,.01,.042,.051)],"Leather",19,.52)
    if name in ("rider","guard","mechanic"):
        t.rings([(0,1.665,.002,.129,.13),(0,1.695,.0,.135,.14),
                 (0,1.745,.003,.111,.12),(0,1.773,.01,.062,.074)],"Canvas" if name=="rider" else "Coat",22,.87)
        t.box(0,1.684,-.113,.209,.016,.125,"Leather",.75)
    # 立体背囊、压缩带、卷毯与扣环，从越肩镜头能读出使用历史。
    if not undead:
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
        a.rings([(x+sign*.058,.843,-.083,.062,.062),(x+sign*.063,.908,-.057,.067,.074),
                 (x+sign*.075,1.032,.002,.079,.075),(x+sign*.073,1.095,.021,.069,.071),
                 (x+sign*.063,1.145,.023,.079,.081),(x+sign*.027,1.272,.011,.084,.095),
                 (x,1.37,0,.086,.091),(x-sign*.031,1.408,.006,.056,.062)],coat,17,tone*.96)
        a.rings([(x+sign*.057,.827,-.089,.064,.061),(x+sign*.06,.868,-.08,.067,.062)],"Coat",14,.71)
        a.rings([(x+sign*.048,.730,-.118,.035,.039),(x+sign*.057,.77,-.117,.045,.050),
                 (x+sign*.061,.824,-.096,.05,.060),(x+sign*.057,.857,-.084,.040,.043)],"Skin",15,.65 if undead else .84)
        attach(a,"Arm"+letter,(x,1.351,.006))
    export_nodes(name,objs,((index%4)*2,88+(index//4)*3))

for i,n in enumerate(["rider","nurse","mechanic","guard","teacher","walker","screamer","bloater"]):actor(n,i)
finish_blend()
print("EMBER_MODELS_READY",len(builders)+3+8,"street")
