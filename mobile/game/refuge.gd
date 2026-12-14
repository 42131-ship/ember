extends Node3D
## 城南油站的营业室。几何、遮蔽、门槛和交班区域使用同一组坐标。
const Art=preload("res://game/street_art.gd")
const ROOM:=Rect2(-6.45,29.375,10.8,5.35)
const RADIO:=Vector3(-3.41,.07,31.30)
const SEAT:=Vector3(-2.39,.07,31.38)
const SPAWN:=Vector3(.41,.08,32.16)
const ENTRY:=Vector3(.50,.06,34.83)
const OUTSIDE:=Vector3(.50,.06,36.88)
const AMBUSH:=Vector3(8.67,.12,36.31)
const HOME:="城南避难室"
const WATCH:="营业室电台"
const WINDOW:=Vector3(-1.45,1.69,34.57)
var panels:Array[Node3D]=[]
var food:Array[Node3D]=[]
var blocker:StaticBody3D
var amount:=0.0
var opened:=false
var inside_last:=false
var latch_time:=0.0
var distant_sound:=0.0
var reminder:=0.0
var lamp:OmniLight3D
var second:OmniLight3D
var bulb:MeshInstance3D
var threshold:StaticBody3D

static func contains(at:Vector3) -> bool:
	return at.y<2.91 and ROOM.has_point(Vector2(at.x,at.z))

static func near_gate(at:Vector3) -> bool:
	return absf(at.x-ENTRY.x)<1.67 and absf(at.z-ENTRY.z)<1.33

func light(where:Vector3,color:String,energy:float,reach:float) -> OmniLight3D:
	var work:=OmniLight3D.new()
	work.position=where
	work.light_color=Color(color)
	work.light_energy=energy
	work.omni_range=reach
	work.omni_attenuation=1.27
	work.distance_fade_enabled=true
	work.distance_fade_begin=11
	work.distance_fade_length=6
	add_child(work)
	return work

func signpost(what:String,where:Vector3,yaw:float,warm:=false) -> void:
	var label:=Label3D.new()
	label.position=where
	label.rotation.y=yaw
	label.font_size=46
	label.outline_size=6
	label.pixel_size=.00198
	label.modulate=Color("#ecd3a1" if warm else "#d4dab8")
	label.outline_modulate=Color("#211812")
	label.text=what
	label.visibility_range_end=11
	label.double_sided=false
	add_child(label)

func build(d) -> void:
	# 保留原楼的外轮廓和板窗，墙厚留在室内一侧。门中央的两格放行寻路。
	for wall in [[-1.05,29.275,11.20,.2],[-6.55,32.05,.20,5.52],[4.45,32.05,.20,5.52],[-3.60,34.825,6.1,.20],[3.05,34.825,3,.20]]:
		d.collider(Vector3(wall[0],1.72,wall[1]),Vector3(wall[2],3.44,wall[3]))
	d.collider(Vector3(.50,2.94,34.825),Vector3(2.12,1,.20),false)
	d.collider(Vector3(-1.05,3.47,32.12),Vector3(11.79,.24,6.22),false)
	d.collider(Vector3(-1.05,.029,32.05),Vector3(11.17,.062,5.72),false)
	for furniture in [[-3.95,31.19,1.02,2.26,1.09],[-1.876,30.051,2.11,.88,.93],[3.56,31.80,1.20,4.64,2.17],[-5.03,34.14,2.08,.85,.69],[-5.41,30.28,1.42,.86,2.34],[1.16,29.89,1.87,.6,.76]]:
		var height:float=furniture[4]
		d.collider(Vector3(furniture[0],height*.5,furniture[1]),Vector3(furniture[2],height,furniture[3]))
	d.quarter.indoors.append(ROOM)
	d.architecture("room_dorm",d.BASE)
	d.architecture("room_receiver",d.BASE)
	for side in [-1,1]:
		var door:=Art.instance("room_latch")
		door.position=ENTRY
		door.rotation.y=PI if side<0 else 0.0
		add_child(door)
		panels.append(door)
	# 门板遮挡视线、相机和声音。门卫会为熟人推开，感染者始终挡在外面的门槛。
	blocker=d.collider(ENTRY+Vector3.UP*1.23,Vector3(2.12,2.46,.13),false)
	threshold=d.collider(ENTRY+Vector3(0,1.14,.12),Vector3(2.16,2.28,.24),false)
	threshold.collision_layer=8
	threshold.collision_mask=0
	for i in 5:
		var rice:=Art.instance("room_rice")
		rice.position=Vector3(-2.661+i*.389,1.069,30.177-(i%2)*.169)
		add_child(rice)
		rice.visible=i<4
		food.append(rice)
	lamp=light(Vector3(-3.48,1.55,30.63),"#ffba6a",2.8,4.04)
	second=light(Vector3(2.51,2.21,32.86),"#92b9cb",1.28,4.15)
	light(Vector3(-1.34,1.81,30.46),"#ffd694",.64,2.34)
	bulb=MeshInstance3D.new()
	var shape:=SphereMesh.new()
	shape.radius=.047
	shape.height=.094
	shape.radial_segments=10
	shape.rings=5
	bulb.mesh=shape
	var glow:=StandardMaterial3D.new()
	glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color=Color("#ffe6aa")
	bulb.material_override=glow
	bulb.position=Vector3(-3.787,1.48,30.678)
	add_child(bulb)
	signpost("值班簿",Vector3(-2.7,2.406,29.54),0,true)
	signpost("把门带上",Vector3(.50,2.716,34.68),PI,true)
	signpost("收银处",Vector3(-3.431,.731,30.49),PI/2,true)
	d.architecture("room_lost_cart",AMBUSH).rotation.y=.78


func meal(state) -> void:
	# 根据交存、取用和分餐后的实际公粮摆碗。客人优先，五只碗代表最初五个人。
	var diners:int=state.living()
	var extra:=0
	if state.events.has("city"):
		var d:Dictionary=state.events.city
		diners-=d.breaks.size()
		extra=int(d.sheltered)+2*int(d.couple=="home")
	var count:=clampi(int(state.stock[0])-extra,0,diners)
	for k in food.size():food[k].visible=k<count

func reset(g) -> void:
	# 快速、标准仍使用旧台；街坊的接听、仓储和交班共用室内一处电台。
	for p in g.district.points:
		if p.kind=="home":
			p.pos=RADIO if g.city.active() else g.district.BASE+Vector3(-2,0,-3)
			p.title=WATCH if g.city.active() else "值班电台"
	inside_last=contains(g.survivor.position)
	opened=near_gate(g.survivor.position)
	amount=1.0 if opened else 0.0
	latch_time=0.0
	distant_sound=0.0
	reminder=0.0
	slide()
	meal(g.state)

func slide() -> void:
	var shift:=1.04*smoothstep(0,1,amount)
	panels[0].position.x=ENTRY.x-shift
	panels[1].position.x=ENTRY.x+shift
	blocker.collision_layer=1 if amount<.78 else 0

func update(g,delta:float) -> void:
	var actor=g.survivor
	var p:Vector3=actor.position
	var inside:=contains(p)
	actor.sheltered=inside
	if inside!=inside_last:
		inside_last=inside
		g.refresh_weather()
		if inside:meal(g.state)
		if g.city.active() and not inside and not g.city.First.stage(g).is_empty() and g.state.home_owned:
			g.city.story.d.departed=true
	var occupied:=near_gate(p)
	if absf(p.z-ENTRY.z)<5.4 and g.buddy.visible and not g.recon.busy() and near_gate(g.buddy.position):
		occupied=occupied or absf(g.buddy.position.z-ENTRY.z)<.48
	latch_time=.39 if occupied else maxf(0,latch_time-delta)
	var want:=latch_time>0
	if want!=opened:
		opened=want
		if p.distance_squared_to(ENTRY)<36:
			g.audio.play_at("door" if want else "latch",ENTRY,.52 if want else .85)
	var previous:=amount
	amount=move_toward(amount,1.0 if opened else 0.0,delta*(4.3 if opened else 3.2))
	if amount!=previous:slide()
	if not g.city.active():return
	var d:Dictionary=g.city.story.d
	if not d.get("departed",false) and g.city.First.stage(g) in ["walk","call"] and inside:
		reminder+=delta
		if reminder>6.5:
			reminder=0.0
			g.audio.play_at("knock",ENTRY,.72)
			g.notice("门口　往有敲门声的地方走。右边滑动能转头。" if g.ui.touch_mode else "门口　听声音。转身找门。",3.5)
	if inside:
		distant_sound+=delta
		if g.city.First.stage(g)=="radio":
			lamp.light_energy=2.87+.12*sin(distant_sound*4)
			if distant_sound>8.5:
				g.audio.play_at("knock",RADIO,.79)
				distant_sound=0
		else:
			lamp.light_energy=2.7
	elif not d.get("street_sound",false) and d.get("departed",false) and p.distance_squared_to(ENTRY)>6.25 and p.distance_squared_to(ENTRY)<40:
		d.street_sound=true
		g.audio.play_at("tin_roll",AMBUSH,.91)
		if int(d.crisis)==0:g.notice("雨声里，有只空罐滚过了路口。",3.6)
		else:g.notice("东边响了一声。像是空罐子碰到了车轮。",3.6)
