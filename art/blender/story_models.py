"""剧情首日道具。标尺为米，使用城南街区共享材质。"""
def takeaway(model):
	for z in [-.129,.129]:
		model.rings([(0,.012,z,.092,.092),(0,.158,z,.122,.122),(0,.178,z,.124,.124)],"Ivory",16,.91)
		model.rings([(0,.179,z,.131,.131),(0,.196,z,.131,.131)],"Canvas",16,1.05)
	model.box(0,.106,0,.284,.187,.54,"Ivory",.76)
	for side in [-1,1]:
		model.cable((side*.136,.192,-.25),(side*.106,.346,0),-.074,.019,"Ivory")
		model.cable((side*.106,.346,0),(side*.137,.192,.25),-.074,.019,"Ivory")
	model.box(.022,.201,.127,.159,.006,.125,"Canvas",.76,yaw=.13)

def stool(model):
	for x in [-.16,.16]:
		for z in [-.14,.14]:
			model.box(x,.21,z,.046,.42,.048,"Board",.72,roll=.06 if x>0 else -.06)
	model.box(0,.436,0,.45,.067,.397,"Board",.78)
	model.box(0,.473,.111,.214,.005,.077,"Canvas",.84,yaw=.06)
	for x in [-.17,.17]:
		model.box(x,.235,0,.035,.045,.28,"Board",.73)

def wheelchair(model):
	for side in [-1,1]:
		x=side*.347
		center=.11
		for j in range(20):
			a=math.tau*j/20
			b=math.tau*(j+1)/20
			def rim(t,r):return (x,.327+r*math.sin(t),center+r*math.cos(t))
			model.tube(rim(a,.302),rim(b,.302),.042,"Soot",sides=6)
			model.tube(rim(a,.273),rim(b,.273),.015,"Steel",sides=5)
			if j%2==0:model.tube((x,.327,center),rim(a,.269),.008,"Steel")
		model.tube((x,.316,.11),(side*.26,.312,.11),.065,"Iron")
		model.tube((side*.265,.21,-.388),(side*.265,.505,.26),.027,"Steel")
		model.tube((side*.26,.49,.299),(side*.26,1.124,.348),.025,"Steel")
		model.tube((side*.26,1.124,.348),(side*.26,1.13,.518),.034,"Soot")
		model.tube((side*.261,.641,-.219),(side*.261,.761,.31),.025,"Steel")
		model.box(side*.263,.758,.074,.069,.053,.53,"Soot")
		model.tube((side*.25,.51,-.279),(side*.248,.142,-.588),.022,"Steel")
		model.box(side*.17,.143,-.601,.179,.044,.194,"Soot")
		for www in [-.021,.021]:
			model.tube((side*.26+www,.091,-.397),(side*.26+www,.091,-.396),.095,"Soot",sides=12)
	model.box(0,.512,.023,.497,.073,.538,"Canvas",.69)
	model.box(0,.789,.309,.493,.526,.065,"Canvas",.69)
	model.box(.123,.666,.354,.126,.14,.049,"Enamel",.81)

def doormat(model):
	model.box(0,.013,0,.77,.027,.481,"Soot",.78)
	for i in range(15):
		model.box(0,.03,-.217+i*.031,.731,.012,.017,"Canvas",.57+model.rng.random()*.24)

def patient(model):
	# 郑叔坐姿，靠背和脚托挡住重心。保留鞋套和棉外套的形状。
	for side in [-1,1]:
		x=side*.123
		model.tube((x,.567,.18),(x,.524,-.323),.112,"Denim",.104,12)
		model.tube((x,.528,-.309),(x,.236,-.528),.096,"Denim",.072,12)
		model.box(x,.207,-.6,.149,.107,.221,"TileGreen" if side>0 else "Soot",.71)
	model.rings([(0,.541,.14,.193,.121),(0,.785,.137,.22,.111),(0,1.026,.142,.248,.118),(0,1.114,.149,.123,.09)],"Coat",18,.93)
	model.tube((0,1.095,.148),(0,1.24,.127),.069,"Skin",sides=14)
	model.rings([(0,1.174,.10,.064,.075),(0,1.226,.103,.110,.093),(0,1.342,.118,.121,.112),(0,1.423,.134,.081,.076),(0,1.457,.148,.036,.037)],"Skin",18,.88)
	model.rings([(0,1.348,.146,.118,.101),(0,1.409,.139,.099,.094),(0,1.461,.149,.06,.061),(0,1.475,.15,.014,.02)],"Soot",16,.68)
	for side in [-1,1]:
		model.tube((side*.212,1.018,.145),(side*.247,.775,.015),.087,"Coat",.072,10)
		model.tube((side*.247,.776,.017),(side*.216,.708,-.246),.066,"Coat",.052,10)
		model.tube((side*.217,.708,-.241),(side*.204,.677,-.327),.045,"Skin",.035,11)
		model.box(side*.049,1.316,.008,.031,.012,.015,"Soot",.78)
	model.tube((0,1.308,.031),(0,1.272,-.014),.031,"Skin",.026,10)

def breakfast_cart(model):
	# 老城早点门口的手推早餐车：木柜、轮、五层蒸笼、保温桶、红灯笼和青菜筐。
	model.box(0,.44,0,1.08,.78,.60,"Board",.80)
	model.box(0,.845,0,1.16,.048,.68,"Board",.86)
	model.box(0,.11,0,1.10,.14,.62,"Soot",.74)
	for s in (-1,1):
		model.tube((s*.50,.27,.10),(s*.50,.27,.101),.24,"Soot",sides=18)
		model.tube((s*.50,.27,.105),(s*.50,.27,.106),.12,"Steel",sides=14)
		model.box(s*.49,.16,-.26,.055,.32,.06,"Steel",.8)
		model.tube((s*.47,.88,-.30),(s*.47,1.02,-.34),.028,"Steel")
	model.tube((-.47,1.02,-.34),(.47,1.02,-.34),.028,"Steel",sides=7)
	model.tube((-.47,1.02,-.34),(-.47,1.02,-.30),.028,"Steel")
	model.tube((.47,1.02,-.34),(.47,1.02,-.30),.028,"Steel")
	# 蒸笼塔：竹圈交替深浅，顶上一块布。
	for j in range(5):
		y=.87+j*.128
		model.rings([(-.25,y,.05,.268,.268),(-.25,y+.122,.05,.278,.278)],"Board" if j%2==0 else "Canvas",18,.80+.05*(j%2))
	model.rings([(-.25,1.51,.05,.292,.292),(-.25,1.55,.05,.27,.27),(-.25,1.60,.05,.17,.17),(-.25,1.63,.05,.07,.07)],"Canvas",18,.84)
	model.box(-.10,1.54,.02,.34,.025,.40,"Canvas",.88,yaw=.22,roll=.04)
	# 保温桶、一摞白碗。
	model.rings([(.26,.87,.04,.155,.155),(.26,1.10,.04,.165,.165)],"Steel",16,.86)
	model.rings([(.26,1.10,.04,.17,.17),(.26,1.13,.04,.08,.08),(.26,1.145,.04,.03,.03)],"Steel",16,.92)
	model.cable((.12,1.08,.04),(.40,1.08,.04),-.075,.02,"Steel")
	for j in range(3):
		model.rings([(.36,.86+j*.035,-.20,.085,.085),(.36,.885+j*.035,-.20,.085,.085)],"Ivory",14,.9)
	# 竹竿上挂一盏红灯笼，给清晨一点暖色。
	model.tube((.52,1.02,.26),(.66,1.55,.26),.022,"Steel")
	model.cable((.66,1.55,.26),(.66,1.44,.26),.0,.008,"Soot")
	model.rings([(.66,1.44,.26,.05,.05),(.66,1.40,.26,.105,.105),(.66,1.30,.26,.115,.115),(.66,1.26,.26,.06,.06)],"Saffron",16,.95)
	model.tube((.66,1.26,.26),(.66,1.19,.26),.012,"Soot")
	# 地上的青菜筐。
	model.box(.80,.14,.12,.44,.30,.36,"Board",.78,yaw=.12)
	for i in range(4):
		model.rings([(.68+i*.08,.30+.02*(i%2),.06+i*.03,.085,.085),(.68+i*.08,.36+.02*(i%2),.06+i*.03,.075,.075)],"Foliage",10,.82+.05*i)
	model.box(.80,.30,.12,.46,.03,.38,"Board",.66,yaw=.12)

for index,(name,make) in enumerate([("story_takeaway",takeaway),("story_stool",stool),("story_wheelchair",wheelchair),("story_doormat",doormat),("story_patient",patient),("story_breakfast",breakfast_cart)]):
	mesh=Batch(741+index)
	make(mesh)
	export_nodes(name,[mesh.object(name)],(index*2.5,0))
finish_blend()
print("EMBER_MODELS_READY",6,"story")
