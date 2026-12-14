extends RefCounted

const Table = preload("res://game/supply_table.gd")
const State = preload("res://game/campaign_state.gd")
const SHOP_LOTS := [Vector2(-18,35),Vector2(19,33),Vector2(18,5),Vector2(19,43),
	Vector2(-19,45),Vector2(17,-20),Vector2(14,-35),Vector2(-14,-34)]
const CORPSES := {"S3":Vector3(-8.15,0,10.6),"S24":Vector3(23.2,0,23.0),
	"S25":Vector3(5.25,0,-5),"S26":Vector3(-8.6,0,-23.6)}
const FRAGMENTS := [
	"最后一张小票，背面写着「后面有绳，别碰」。",
	"钥匙牌上是梧桐里二楼，钥匙不见了。",
	"口袋里一张取餐号。有人把背面的「两份」改成了「一份」。",
	"第 47 号。纸条上写着「药先给孩子」。",
	"交班本上最后一行写着「末班车改去油站」。",
	"一张湿透的车票，攥得很紧。",
	"掉漆的校牌。照片的位置早已被剪空。",
	"塑封的送货单上写着「雨大，放门口」。",
	"一只没电的寻呼机，贴着「妈」字。",
	"留在这里的只有半张寻人启事。"
]
const UPPER := 3.55
const FLOOR_PORTAL := Vector3(-4.6,0,2.7)
const FIXTURES := {
	"F1":"basket","F2":"shelf","F3":"locker","D1":"basket","D2":"cooler","D3":"cooler",
	"M1":"drawer","M2":"medcart","M3":"locker","C1":"hooks","C2":"locker","C3":"shelf",
	"T1":"counter","T2":"shelf","T3":"locker","P1":"drawer","P2":"drawer","P3":"locker",
	"O1":"shelf","O2":"shelf","O3":"locker","L1":"hooks","L2":"locker","L3":"locker",
	"G2":"valise","G3":"valise","A1":"drawer","A2":"drawer","A3":"locker",
	"K1":"drawer","K2":"shelf","K3":"drawer","J1":"basket","J2":"shelf","J3":"locker","B1":"body"
}
var d
var indoors: Array[Rect2] = []
var scatter := []
var cabinets := []
var glass: Array[Vector3] = []
var drips: Array[Vector3] = []
var variants := []
var upper_floor: StaticBody3D

func build(district) -> void:
	d=district
	for index in range(1,6):
		var c: Vector3=d.CENTERS[index]
		indoors.append(Rect2(c.x-6.8,c.z-5.5,13.6,11.05))
		dress_site(index,c)
	build_station()
	for i in SHOP_LOTS.size():
		shop(i)
	for id in CORPSES:
		room(id,0,CORPSES[id],[Vector2.ZERO])
		decor("trace1",CORPSES[id]+Vector3(.64,0,1.5),.37)
	# 两辆停驶的接驳车之间保留一条连续的步行线。
	for pos in [Vector3(-2.89,.018,5.87),Vector3(2.84,.018,-16.4)]:
		decor("shuttle",pos,0 if pos.x<0 else PI)
		d.collider(pos+Vector3.UP*1.37,Vector3(2.33,2.73,6.24))
	# 被急刹和弃车打断的道路中保留一条步行线，避开站台口和交互半径。
	for i in 21:
		var z:=47.8-4.18*i
		var side:=1 if i%2 else -1
		var at:=Vector3(side*(1.07+1.78*absf(sin(i*1.62))),.062,z)
		if z<=28.4:
			decor("dispersal",at,.74*i)
			if i%3==0:
				decor("fallen_post",at+Vector3(side*.77,0,-.6),1.28*i)
	for spot in [Vector3(4.51,.08,29),Vector3(-4.52,.08,20.4),Vector3(5.21,.08,13.22),Vector3(-5.05,.08,-1.96),Vector3(4.3,.08,-12.7),Vector3(-4.49,.08,-21.57),Vector3(9.83,.08,25.06),Vector3(-12.12,.08,28.72)]:
		decor("traffic",spot,sin(spot.z)*.3)
		d.collider(spot+Vector3.UP*.625,Vector3(.64,1.25,1.90))
	decor("waiting",Vector3(7.31,.03,-5.15),-PI*.5)
	d.collider(Vector3(7.2,1.23,-5.15),Vector3(.43,2.45,4.68))
	for i in 24:
		var side := -1 if i%2 else 1
		var z := 55.0-i*4.29
		var at := Vector3(side*(5.25+(i%3)*.52),.077,z)
		decor("debris",at,i*1.16)
		if i%3==0:
			decor("rubbish",at+Vector3(side*1.46,0,.32),i*.62)
		if i%4==1:
			decor("cycle",at-Vector3(side*1.58,0,.7),i*1.44)
		if i%5==1:
			memorial(at+Vector3(side*1.21,0,-2),i*1.16,5+floori(i/5.0),0)
		decor("trace3",at+Vector3(0,0,.2),i*.43)
	for x in [-27.7,27.7]:
		for i in 6:
			var at := Vector3(x,0,43.5-i*15.7)
			d.architecture("housing_block",at+Vector3(signf(x)*19,0,0)).scale=Vector3(1.4,1.45+i%3*.3,1.6)
			d.architecture("utility_span",at)
			decor("rubbish",at+Vector3(0,0,1))
			decor("debris",at+Vector3(0,.02,2))
	for i in 6:
		var c: Vector3=d.CENTERS[i]
		var v: Node3D=d.architecture("room_debris",c+Vector3(0,.123,.9))
		variants.append([v,c])

func memorial(at:Vector3,yaw:float,index:int,place:int) -> void:
	if d.story_layout:return
	decor("body",at,yaw)
	d.point("memory","遇难者 · 衣袋",at,place,"memory/%d"%index)
	d.points[-1]["low"]=true
	d.points[-1]["fragment"]=FRAGMENTS[index]

func decor(id: String, pos: Vector3, yaw:=0.0) -> Node3D:
	var model: Node3D=d.architecture("room_"+id,pos)
	if d.story_layout and id in ["trace0","trace1","trace3","glasschips","fallen_post","dispersal"]:
		d.detail_nodes.erase(model)
		model.queue_free()
		return model
	model.rotation.y=yaw
	d.static_props.append(model)
	return model

func sign_at(pos: Vector3, n: int, yaw:=0.0) -> void:
	var model: Node3D=d.architecture("placard_"+str(n),pos)
	model.rotation.y=yaw
	d.static_props.append(model)

func wall(center: Vector3, length: float, vertical:=false) -> void:
	var unit := decor("divider",center,PI*.5 if vertical else 0.0)
	unit.scale.x=length
	d.collider(center+Vector3.UP*1.53,Vector3(.17,3.06,length) if vertical else Vector3(length,3.06,.17))

func shop(index: int) -> void:
	var v: Vector2=SHOP_LOTS[index]
	var c := Vector3(v.x,0,v.y)
	var yaw := PI*.5 if v.x<0 else -PI*.5
	var orientation := Basis(Vector3.UP,yaw)
	var shop_model: Node3D=d.architecture("courtyard_"+str(index),c)
	shop_model.rotation.y=yaw
	d.static_props.append(shop_model)
	indoors.append(Rect2(v-Vector2(3.13,4.12),Vector2(6.26,8.24)))
	for side in [-1,1]:
		d.collider(c+Vector3(0,1.43,side*4.0),Vector3(6.25,2.86,.22))
		for end in [-1,1]:
			d.collider(c+Vector3(3.04*end,1.4,side*2.67),Vector3(.23,2.8,2.85))
	d.collider(c+Vector3.UP*3.01,Vector3(6.3,.38,8.2))
	var id := "S%d"%(16+index)
	var offsets := [Vector2(-2.05,-1.85),Vector2(2.62,-1.84),Vector2(2.62,1.28)]
	if index==3:
		offsets.append(Vector2(-2.10,1.77))
	room(id,0,c,offsets,yaw)
	decor("debris",c+Vector3(0,.09,.4),index*.81)
	decor("trace1",c+orientation*Vector3(0,.088,1.4),yaw)
	decor("trace3",c+Vector3(1,.09,1))
	decor("lantern",c+Vector3(.25,2.37,-.34),yaw)
	if index in [1,4]:
		var counter:=c+orientation*Vector3(-.24,.085,-2.52)
		decor("sink",counter,yaw)
		d.collider(counter+Vector3.UP*.48,Vector3(.64,.97,2.12))
	elif index in [0,5,6,7]:
		var counter:=c+orientation*Vector3(-.17,.085,-2.4)
		decor("bench",counter,yaw)
		d.collider(counter+Vector3.UP*.84,Vector3(.64,1.68,2.12))
	if index%2==0:
		decor("cycle",c+orientation*Vector3(2.17,.05,3.94),yaw+.5)
	else:
		decor("rubbish",c+orientation*Vector3(-2.2,.04,3.95),yaw)
	d.loading_sign(c+orientation*Vector3(0,2.39,-3.24),str(Table.ROOMS[id].site),yaw+PI)

func build_station() -> void:
	var c: Vector3=d.BASE
	indoors.append(Rect2(c.x-7.6,c.z-5.55,15.2,11.1))
	indoors.append(Rect2(c.x+3.18,c.z-7.0,4.64,3.0))
	room("S8",0,c,[Vector2(4.12,-6.46),Vector2(5.56,-6.47),Vector2(7.05,-6.44)])
	# 机修间借用原油站的后墙，向西侧开口。
	var bay := c+Vector3(-5,0,-5.9)
	d.box(bay+Vector3(0,2.87,0),Vector3(5.6,.18,4.3),"#616e68",true)
	if d.story_layout:
		wall(bay+Vector3(2.66,0,-.61),2.98,true)
	else:
		wall(bay+Vector3(2.66,0,0),4.2,true)
	wall(bay+Vector3(-1.55,0,2.1),2.12)
	indoors.append(Rect2(bay.x-2.8,bay.z-2.1,5.6,4.2))
	sign_at(bay+Vector3(-1.58,1.84,2.23),14)
	room("S9",0,bay,[Vector2(-1.83,-1.41),Vector2(-.12,-1.42),Vector2(1.7,-1.42)])
	decor("trace1",bay+Vector3(0,.14,.25),.55)

func dress_site(index: int, c: Vector3) -> void:
	decor("debris",c+Vector3(-1.8,.12,3.31),.4)
	decor("trace1",c+Vector3(-.23,.119,3.82),-.12)
	decor("trace1",c+Vector3(.15,.12,1.14),.34)
	decor("trace0",c+Vector3(-1.64,.126,1.46),.83)
	decor("rubbish",c+Vector3(-4.6,.115,6.35),-.37)
	decor("trace3",c+Vector3(-4,.113,3.2))
	decor("cycle",c+Vector3(4.7,.148,6.72),-.6)
	var side:=1 if c.x<0 else -1
	if index!=5:
		decor("utility_wall",c+Vector3(side*6.95,0,0),side*PI*.5)
	var still:=c+Vector3(-4.4,.118,3.18)
	if index==2:
		still=c+Vector3(1.48,.119,2.80)
	if index==4:
		still=c+Vector3(.18,.115,1.29)
	memorial(still,.65*index,index-1,index)
	decor("debris",c+Vector3(-3.22,.123,-2.48),1.73)
	if index!=2:
		wall(c+Vector3(-4.57,0,-1.94),3.99)
		wall(c+Vector3(4.51,0,-1.94),4.13)
		if not d.story_layout:
			sign_at(c+Vector3(-3.92,1.97,-1.8),[0,12,13,10,11,14][index])
		d.collider(c+Vector3(0,3.4,0),Vector3(13.4,.14,10.9))
	if index in [1,3]:
		decor("grocer" if index==1 else "till",c)
		var over := c+Vector3(-2.5,.13,2.28)
		decor("fallen",over,.32)
		d.collider(over+Vector3.UP*.39,Vector3(1.65,.79,1.37))
		var broken := c+Vector3(.76,.134,4.37)
		glass.append(broken)
		decor("glasschips",broken,.27)
		drips.append(c+Vector3(-2.05,1.82,1.51))
		decor("trace3",c+Vector3(-2.05,.133,1.51))
	match index:
		1:
			room("S1",1,c,[Vector2(-5.16,.06),Vector2(5.68,-.89),Vector2(2.8,-.77),Vector2(-5.53,1.63)])
			room("S2",1,c,[Vector2(-4.77,-4.61),Vector2(-.55,-4.72),Vector2(1.45,-4.62)])
			record(1,0,c+Vector3(-.25,0,.4),"收银台 · 配给单副联")
			record(1,2,c+Vector3(-2.28,0,-4.52),"移交台 · 水箱封条")
			sign_at(c+Vector3(-.25,1.54,.08),8)
			decor("shelf",c+Vector3(1.91,.12,1.96),PI*.5)
			d.collider(c+Vector3(1.91,.92,1.96),Vector3(.63,1.84,1.55))
		2:
			flat(c)
		3:
			room("S4",3,c,[Vector2(-5.4,.39),Vector2(4.97,2.28),Vector2(5.9,-.73),Vector2(-5.68,-.94)])
			room("S5",3,c,[Vector2(-3.64,-4.63),Vector2(-1.35,-4.68),Vector2(3.29,-4.62)])
			record(3,1,c+Vector3(1.08,0,-3.92),"店主台 · 接收机芯")
			for x in [3.37,-3.99]:
				var pos := c+Vector3(x,.12,-.06)
				decor("shelf",pos,PI*.5)
				d.collider(pos+Vector3.UP*.9,Vector3(.62,1.83,1.63))
			decor("curtain",c+Vector3(-4.48,.11,-1.74))
		4:
			decor("pharmacy",c)
			d.collider(c+Vector3(-4.35,.56,4.11),Vector3(3.43,1.09,.56))
			room("S6",4,c,[Vector2(-4.96,-.96),Vector2(3.72,1.14),Vector2(5.56,3.47)])
			room("S7",4,c,[Vector2(2.95,-4.62),Vector2(-5.41,-4.55),Vector2(5.46,-4.61)])
			record(4,0,c+Vector3(-2.31,0,.22),"分诊簿 · 急救箱钥匙")
			record(4,2,c+Vector3(-2.06,0,-4.51),"交接车 · 冷链标签")
			decor("curtain",c+Vector3(3.94,.1,-1.72))
			decor("curtain",c+Vector3(-4.56,.1,1.02),.32)
			decor("bed",c+Vector3(5.34,.1,.13))
			d.collider(c+Vector3(5.34,.56,.13),Vector3(1.05,1,2.08))
		5:
			decor("bench",c+Vector3(-5.74,.117,3.47),PI*.5)
			d.collider(c+Vector3(-5.74,.86,3.47),Vector3(.72,1.72,2.05))
			decor("lantern",c+Vector3(0,2.89,2.7))
			room("S13",5,c,[Vector2(-5.41,1.82),Vector2(4.87,2.33),Vector2(5.46,-.84),Vector2(-4.67,-.94)])
			room("S14",5,c,[Vector2(-5.13,-4.32),Vector2(-3.4,-4.58),Vector2(-1.49,-4.55)])
			room("S15",5,c,[Vector2(1.46,-4.51),Vector2(3.39,-4.53),Vector2(5.17,-4.5)])
			wall(c+Vector3(0,0,-4.29),2.26,true)
			record(5,1,c+Vector3(-2.37,0,.38),"检修台 · 线圈")
			record(5,2,c+Vector3(2.41,0,.34),"交接簿 · 通行呼号")
	# 纸证另有一条近场补查途径，旧档不会反复触发。
	sign_at(c+Vector3(4.16 if index==5 else 5.46,1.48,5.56),9)
	for shift in State.RECORDS.size():
		if State.RECORDS[shift].has(d.NAMES[index]):
			var board_at := c+Vector3(4.16 if index==5 else 5.46,0,5.61)
			var id := "%s/%d"%[d.NAMES[index],shift]
			d.point("copy","值班栏 · 核对"+str(State.NOTES[shift][State.RECORDS[shift].find(d.NAMES[index])]),board_at,index,id+"/copy")
			d.points[-1]["shift"]=shift
			d.points[-1]["original"]=id


func flat(c: Vector3) -> void:
	wall(c+Vector3(3.67,0,-1.23),5.8)
	wall(c+Vector3(-4.32,0,-1.23),4.41)
	sign_at(c+Vector3(-3.42,1.97,-1.12),13)
	decor("sink",c+Vector3(2.14,.126,-4.71))
	d.collider(c+Vector3(2.14,.58,-4.71),Vector3(2.20,1.16,.74))
	decor("lodging",c+Vector3.UP*UPPER)
	decor("lantern",c+Vector3(0,UPPER+2.47,-1.82))
	for side in [-1,1]:
		d.collider(c+Vector3(5.95*side,UPPER+.67,3.91),Vector3(.81,1.34,1.61),false)
	room("S10",2,c,[Vector2(-4.98,-4.49),Vector2(-2.44,-4.48),Vector2(4.56,-4.41)])
	room("S12",2,c,[Vector2(5.05,-.33),Vector2(5.55,2.51),Vector2(3.11,2.49)])
	record(2,1,c+Vector3(1.83,0,.15),"门卫台 · 值守名册")
	record(2,2,c+Vector3(.14,0,-4.52),"报修簿 · 楼顶频率表")
	decor("stairs",c+Vector3(-4.6,.05,.22))
	d.collider(c+Vector3(-4.6,1.01,.25),Vector3(1.76,2.02,3.04))
	upper_floor=d.collider(c+Vector3.UP*(UPPER-.085),Vector3(13.4,.17,10.6),false)
	d.box(c+Vector3.UP*(UPPER-.042),Vector3(13.47,.08,10.6),"#858779")
	d.collider(c+Vector3(0,5.13,5.24),Vector3(13.5,3.16,.24),false)
	d.box(c+Vector3(0,6.51,0),Vector3(13.39,.14,10.74),"#616e68",true,false)
	d.point("stairs","上楼 · 合租间",c+FLOOR_PORTAL,2,"stairs/up")
	d.point("stairs","下楼 · 门卫室",c+FLOOR_PORTAL+Vector3.UP*UPPER,2,"stairs/down")
	sign_at(c+FLOOR_PORTAL+Vector3(0,1.73,-.53),13)
	sign_at(c+FLOOR_PORTAL+Vector3(0,UPPER+1.73,-.53),9)
	room("S11",2,c+Vector3.UP*UPPER,[Vector2(-4.57,-4.54),Vector2(-1.35,-4.47),Vector2(2.38,-4.41),Vector2(5.06,-4.47)])
	for x in [-3.39,3.57]:
		decor("bed",c+Vector3(x,UPPER,-.27))
		d.collider(c+Vector3(x,UPPER+.48,-.27),Vector3(1.07,.96,2.09),false)
		decor("curtain",c+Vector3(x,UPPER,1.21))
	decor("debris",c+Vector3(.3,UPPER+.02,.81))
	decor("trace1",c+Vector3(-1.1,UPPER+.02,2.67),-1.1)

func record(place: int, shift: int, pos: Vector3, title: String) -> void:
	var id := "%s/%d"%[d.NAMES[place],shift]
	decor("counter",pos+Vector3.UP*.10)
	d.collider(pos+Vector3(0,.51,0),Vector3(1.30,.98,.64))
	d.point("record",title,pos+Vector3(0,0,.42),place,id)
	d.points[-1]["shift"]=shift
	d.points[-1]["model"]=d.architecture("room_papers",pos+Vector3(.28,1.08,.16))

func room(key: String, place: int, c: Vector3, offsets: Array, yaw:=0.0) -> void:
	var entries: Array=Table.ROOMS[key].points
	assert(entries.size()==offsets.size())
	var basis := Basis(Vector3.UP,yaw)
	for i in entries.size():
		var spec: Dictionary=entries[i]
		var rule: Dictionary=Table.GROUPS[spec.group]
		var fixture: String=FIXTURES[spec.group]
		var offset: Vector2=offsets[i]
		var at := c+basis*Vector3(offset.x,0,offset.y)
		var raised := .02 if c.y>1 or fixture=="body" else .124
		var model: Node3D=d.architecture("room_"+fixture,at+Vector3.UP*raised)
		var facing:=yaw+PI if yaw!=0 and offset.y>0 else yaw
		var front:=Basis(Vector3.UP,facing)
		model.rotation.y=facing
		var title := str(rule.title)
		if fixture=="body":
			if d.story_layout:model.hide()
			model.rotation.y=sin(at.x)*1.7
			title="遇难者 · 衣袋"
		var depth := .52
		if fixture in ["shelf","hooks","locker","cooler","counter","medcart","drawer"]:
			var size := Vector3(1.47 if fixture=="shelf" else .93,1.78 if fixture in ["shelf","hooks","locker","cooler"] else .89,.53)
			if yaw!=0:
				size=Vector3(size.z,size.y,size.x)
			d.collider(at+Vector3.UP*size.y*.5,size,c.y<1)
		else:
			depth=.08
		d.point("cache",title,at+front*Vector3(0,0,depth),place,spec.id)
		var p: Dictionary=d.points[-1]
		p["room"]=key
		p["group"]=spec.group
		p["fixture"]=model
		p["facing"]=facing
		p["low"]=fixture in ["valise","basket","body"]
		var hint := "papers"
		var y := .94
		if fixture=="shelf":
			y=.164
		if fixture in ["locker","cooler","hooks"]:
			y=.59
		if p.low:
			y=.15
		if spec.group.begins_with("F"):
			hint="can"
		elif spec.group.begins_with("D") or spec.group.begins_with("O"):
			hint="bottle"
		var obj: Node3D=d.architecture("room_"+hint,at+Vector3.UP*(raised+y)+front*Vector3(.08,0,.23))
		if fixture=="hooks":
			obj.position.y=raised+at.y+.045
		obj.rotation.y=facing+.26
		p["model"]=obj
		p["hint_at"]=obj.position
		if d.story_layout:obj.hide()
		cabinets.append(p)
	var trail := c+basis*Vector3(offsets[0].x,.132,offsets[0].y+.77)
	var trash: Node3D=d.architecture("room_debris",trail)
	trash.rotation.y=yaw+.56
	scatter.append([key,trash])

func arrange(s) -> void:
	var supply: Dictionary=s.events.supplies_v2
	for p in cabinets:
		var exists := supply.has(p.id)
		p.fixture.visible=exists
		var rng := RandomNumberGenerator.new()
		rng.seed=hash("%s/placement/%d"%[p.id,s.seed_value])
		p.fixture.rotation.y=p.facing + rng.randf_range(-.055,.055) if p.group!="B1" else rng.randf_range(-PI,PI)
		p.model.position=p.hint_at+Vector3(rng.randf_range(-.126,.126),0,0)
		p["disabled"]=not exists
	for pair in scatter:
		pair[1].visible=supply[pair[0]]
	for pair in variants:
		var seed_offset: int=abs(hash("%s/%d"%[str(pair[1]),s.seed_value]))
		pair[0].position=pair[1]+Vector3(-2.4+seed_offset%5,.136,.9+seed_offset%3)
		pair[0].rotation.y=float(seed_offset%24)*.26

func inside(at: Vector3) -> bool:
	var p := Vector2(at.x,at.z)
	for area in indoors:
		if area.has_point(p):
			return true
	return false
