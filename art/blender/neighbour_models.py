"""三班里的街坊道具。模型采用米制，在导出原点就位。"""
made=[]

def build(name, fn):
    batch=Batch(320+len(made))
    fn(batch)
    ob=batch.object(name)
    export_nodes(name,[ob],(len(made)%3*3.8,len(made)//3*3.5))
    made.append(name)

def wheel(m,x,z,r):
    m.tube((x-.069,r,z),(x+.069,r,z),.052,"Steel")
    for i in range(20):
        a=math.tau*i/20
        b=math.tau*(i+1)/20
        def edge(t,R):return (x,r+R*math.sin(t),z+R*math.cos(t))
        m.tube(edge(a,r-.037),edge(b,r-.037),.04,"Soot",sides=6)
        m.tube(edge(a,r-.072),edge(b,r-.072),.014,"Steel",sides=5)
        if i%2==0:m.tube((x-.024,r,z),edge(a,r-.07),.006,"Iron",sides=4)

def trike(m):
    # 青绿旧漆货斗、跳色的补板与被麻绳拴住的坐垫。
    for side in [-1,1]:
        wheel(m,.51*side,.39,.326)
        m.box(.51*side,.686,.40,.17,.036,.612,"TileGreen",.69)
        m.box(.42*side,.739,.41,.042,.271,1.12,"TileGreen",.86)
        for z in [-.14,.405,.955]:
            m.box(.445*side,.723,z,.031,.344,.037,"Steel")
        m.tube((side*.394,.885,-.14),(side*.394,.885,.975),.025,"TileGreen")
        m.box(side*.28,.698,1.003,.162,.072,.017,"Saffron",.85)
        m.tube((side*.33,.47,-.11),(.0,.39,-.80),.037,"Enamel")
        m.tube((.063*side,.32,-.912),(.052*side,.755,-.83),.025,"Enamel")
    m.box(0,.551,.39,.87,.06,1.17,"TileGreen")
    m.tube((-.5,.33,.39),(.5,.33,.39),.043,"Steel")
    for i in range(7):
        m.box(-.327+i*.109,.594,.403,.103,.036,1.063,"Board",.79+i*.03)
    for z in (-.132,.966):
        m.box(0,.73,z,.846,.311,.049,"Enamel",.89)
        m.box(0,.871,z,.898,.03,.069,"Steel")
    m.box(.038,.719,1.002,.23,.091,.019,"Ivory",.7)
    wheel(m,0,-.91,.33)
    m.tube((0,.412,-.32),(0,.86,-.34),.045,"Steel")
    m.box(0,.877,-.32,.33,.1,.235,"Leather")
    m.box(.067,.928,-.32,.043,.006,.246,"Canvas")
    m.tube((0,.448,-.31),(0,.751,-.824),.039,"TileGreen")
    m.tube((0,.713,-.824),(0,1.154,-.758),.033,"Steel")
    m.tube((-.363,1.154,-.758),(.363,1.154,-.758),.022,"Iron")
    for i in (-1,1):
        m.tube((.351*i,1.154,-.758),(.351*i,1.12,-.61),.025,"Soot")
    for i in range(3):
        m.box(-.104,.65+i*.101,.633,.482,.113,.483,"Canvas",.7+i*.131,yaw=i*.08)
    for x in [-.235,.062]:
        m.cable((x,.591,.305),(x,.956,.371),.012,.011,"Saffron")
        m.tube((x,.956,.371),(x,.955,.89),.011,"Saffron")

def sheet(m):
    # 弯曲网格保留布料的下坠，红布配两道褪色旧边。
    m.tube((-1.35,.15,0),(1.35,.15,0),.023,"Steel")
    for x in [-.91,-.12,.93]:
        m.box(x,.144,.04,.064,.17,.048,"Board",roll=x*.12)
    def pos(i,j):
        x=i/24
        y=j/16
        return ((x-.5)*(1.97+.055*math.cos(y*5)),.15-1.53*y-.109*math.cos((x-.5)*math.pi)+.058*math.sin(x*9)*y,
                .05+.084*math.cos(x*29+y*.89)+.13*y*y)
    for i in range(24):
        for j in range(16):
            corners=[pos(i,j+1),pos(i+1,j+1),pos(i+1,j),pos(i,j)]
            border=j in (12,14) or i in (1,22)
            color=(1,.76,.52) if border else (.87+.127*math.sin(i*.9),.106,.081)
            for vs in (corners,list(reversed(corners))):
                m.face(vs,"Selvedge",shade=[color]*4)

def stand(m):
    for x in [-.63,.63]:
        for z in [-.247,.247]:
            m.box(x,.411,z,.058,.822,.058,"Board")
        m.box(x,.27,0,.07,.04,.534,"Board")
    for z in [-.212,0,.212]:m.box(0,.824,z,1.49,.062,.204,"Board",.91)
    m.box(0,.703,.304,1.372,.198,.031,"TileGreen")
    for j in range(3):
        m.box(.187+j*.109,.69,.334,.101,.156,.011,"Ivory",.87,roll=.13*j)
    m.rings([(-.367,.854,0,.192,.192),(-.367,.873,0,.239,.239),(-.367,1.185,0,.263,.263),
             (-.367,1.212,0,.281,.281),(-.367,1.249,0,.218,.218),(-.367,1.286,0,.057,.057)],"Iron",22)
    for s in [-1,1]:
        m.box(-.367+s*.288,1.135,0,.115,.037,.067,"Soot")
    m.box(-.367,1.287,0,.143,.048,.052,"Soot")
    for i in range(2):
        z=-.133+i*.255
        for j in range(3+i):
            y=.856+j*.032
            m.rings([(.422,y,z,.06,.06),(.422,y+.083,z,.113,.113)],"Ivory")
            m.rings([(.422,y+.08,z,.114,.114),(.422,y+.093,z,.114,.114)],"TileGreen")
    m.box(.091,1.201,-.163,.115,.684,.049,"Board",.92,roll=-.166)
    m.panel(.127,1.319,-.115,.31,.393,"Print",paper_uv(1),lean=.097)

def shelter(m):
    for i in range(4):
        m.box(0,.076+i*.071,.11,.86,.09,.58,["Denim","Coat","Canvas","Satchel"][i],.98,yaw=.07*i)
    m.tube((-.384,.467,.067),(.386,.467,.067),.169,"Canvas",sides=15)
    for x in [-.29,.126]:
        m.tube((x,.467,.067),(x+.031,.467,.067),.173,"Leather",sides=15)
    m.rings([(.592,.02,0,.116,.116),(.592,.28,0,.124,.124),(.592,.36,0,.059,.059),(.592,.407,0,.057,.057)],"Enamel")
    m.box(.596,.42,0,.102,.033,.109,"Soot")

def post(m):
    for x in [-.27,.27]:
        m.box(x,.669,0,.047,1.338,.069,"Board")
        m.box(x,.041,0,.112,.082,.51,"Steel")
    m.box(0,1.044,0,.69,.582,.061,"Board",.75)
    m.box(0,1.049,.037,.621,.517,.021,"Enamel")
    m.panel(-.083,1.051,.059,.274,.361,"Print",paper_uv(1),lean=-.062)
    m.panel(.161,1.107,.061,.161,.226,"Print",paper_uv(3),lean=.18)
    m.box(0,1.372,0,.783,.057,.222,"TileGreen")

def bag(m):
    m.box(.029,.243,0,.591,.452,.284,"Satchel",.85,roll=-.05)
    m.box(0,.271,.144,.434,.221,.045,"Leather")
    for x in [-.204,.184]:
        m.box(x,.243,.162,.049,.473,.031,"Soot")
    m.cable((-.14,.46,0),(.14,.46,0),-.17,.022,"Leather")
    m.box(-.05,.281,.175,.141,.063,.015,"Ivory",roll=.086)

def pushcart(m):
    # 互助车是带折叠布篷的手推摊，不占修车铺唯一的脚踏三轮。
    for s in [-1,1]:
        wheel(m,.487*s,.09,.271)
        m.tube((.40*s,.36,-.41),(.40*s,1.12,-.91),.035,"Steel",sides=6)
        m.tube((.417*s,.38,.59),(.417*s,.042,.59),.032,"Iron",sides=6)
        m.tube((.421*s,.63,.39),(.421*s,1.981,.39),.024,"Steel",sides=6)
        m.tube((.421*s,1.58,.39),(.421*s,1.91,-.25),.014,"Steel",sides=6)
        m.box(.421*s,.607,.073,.046,.394,1.16,"Saffron",.74)
        m.box(.438*s,.68,.072,.023,.053,1.144,"Ivory",.86)
        for z in (-.48,.021,.62):
            m.box(.455*s,.61,z,.045,.43,.035,"Steel")
        m.box(.438*s,.834,0,.05,.045,1.31,"Iron")
    m.tube((-.5,.261,.09),(.5,.261,.09),.045,"Steel")
    m.tube((-.407,1.12,-.91),(.407,1.12,-.91),.037,"Leather")
    m.box(.0,.45,.076,.868,.12,1.14,"Board")
    for z in [-.49,.629]:
        m.box(0,.627,z,.86,.376,.046,"Saffron",.79)
        m.box(0,.711,z*1.043,.86,.048,.018,"Ivory")
    # 红白相间的旧雨篷，水从两头滴下，拉开的篷脚压着铁夹。
    for i in range(9):
        x=(i-4)*.138
        col="Enamel" if i%2 else "Ivory"
        for z in [-1,1]:
            inner=.097
            outer=.097+z*.704
            panel=[(x-.070,2.065,inner),(x+.070,2.065,inner),(x+.070,1.947,outer),(x-.070,1.947,outer)]
            for vertices in (panel,list(reversed(panel))):
                m.face(vertices,col,shade=.94)
            h=.16+.012*math.cos(i*2.8)
            m.box(x,1.865,.097+z*.694,.14,h,.031,col,.84)
    m.box(-.039,.832,.009,.71,.042,1.014,"Board")
    for i in range(3):
        m.panel(-.204+i*.17,.687,.659,.14,.255,"Print",paper_uv(i),lean=.1*i)
        m.box(-.312,.89+i*.046,-.146,.13,.046,.47,"Canvas",.74,yaw=i*.1)
    m.rings([(.2,.85,.368,.095,.095),(.2,1.168,.368,.102,.102),(.2,1.197,.368,.074,.074)],"TileGreen",12)
    m.box(.2,1.2,.368,.134,.064,.134,"Steel")

for name,fn in [("cart",trike),("quilt",sheet),("congee",stand),("bedroll",shelter),("board",post),("satchel",bag),("mutual",pushcart)]:
    build("city_"+name,fn)
finish_blend()
print("EMBER_MODELS_READY",len(made),"neighbours")
