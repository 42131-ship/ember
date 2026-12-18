extends Node3D
## 五章共用一张城南地图。道具状态由剧情进度重建，读档无需保存场景节点。
const District = preload("res://game/district.gd")
const Art = preload("res://game/street_art.gd")
const Pose = preload("res://game/actor_pose.gd")
const Story = preload("res://game/story_script.gd")
const Evidence = preload("res://game/street_evidence.gd")
const START := Vector3(11.9, .08, 35.6)
const BAY_DOOR := Vector3(-4.03, .08, 39.20)
const BAY_INSIDE := Vector3(-4.03, .08, 37.97)
const INNER_DOOR := Vector3(.50, .08, 34.83)
# oil_station 的地坪一直铺到 z=35，机修间和外门同高；营业室瓷砖从 z=34.91 开始。
const APRON_Y := .13
const TILE_Y := .06
const RAMP_TOP := District.BASE.z - 8.0
const RAMP_LENGTH := 1.0
const RAMP_WIDTH := 2.10
# 导入网格后轮最低点 (z=.1162,y=-.014)，前轮 (-.396,-.0027)。
const BACK_Z := .1162
const FRONT_Z := -.396
const WHEELBASE := BACK_Z - FRONT_Z
const REST_SLOPE := (.014-.0027) / WHEELBASE
const WHEEL_LIFT := .014 - BACK_Z * REST_SLOPE
# 脚托向前伸 .71 m，门外留出 .80 m 供人从车前绕向把手。
const CHAIR_OUTSIDE := Vector3(-4.02, APRON_Y + WHEEL_LIFT, 40.79)
const CHAIR_STOP := Vector3(.65, TILE_Y + WHEEL_LIFT, 32.77)
const GRIP := .82 # 后轮和把手分别伸到 .45 m 和 .52 m，给角色胶囊留出空间。
const CLINIC := Vector3(16.46, .08, -3.68)
const SOLE_Y := .004 # nurse_skin 的 soft/idle 鞋底相对根节点约 3–5 mm。
const NURSE_CLINIC := Vector3(CLINIC.x-.65, .10-SOLE_Y, CLINIC.z-1.54)
const SEATS := [
	Vector3(14.89,.07,33.0), Vector3(15.52,.08,23.47),
	Vector3(12.40,.06,17.71), Vector3(16.1,3.61,17.95),
	Vector3(12.40,3.61,17.71), Vector3(10.2,.07,24.1),
	Vector3(-7.37,.08,25.66), Vector3(16.91,.08,33.0),
	Vector3(23.13,.08,33.0), BAY_DOOR + Vector3(0,0,1.35), BAY_INSIDE,
	Vector3(-4.0,.08,37.24), BAY_INSIDE,
	Vector3(-11.95,.08,9.74), Vector3(-16.6,.08,13.16),
	Vector3(-20.64,.08,13.02), CLINIC, CLINIC,
	Vector3(24.65,.08,18.5), CLINIC,
	BAY_DOOR + Vector3(0,0,1.35), Vector3(.51,.08,36.02),
	District.Refuge.SEAT, BAY_INSIDE, CHAIR_OUTSIDE, CHAIR_STOP, District.Refuge.SEAT
]
var district := District.new()
var evidence := Evidence.new()
var fang: Pose
var guard: Pose
var driver: Pose
var pupil: Pose
var nurse: Pose
var chair: Node3D
var chair_body := StaticBody3D.new()
var chair_probe := PhysicsShapeQueryParameters3D.new()
var bike: Node3D
var delivery: Node3D
var counter_bags: Node3D
var can: Node3D
var half_can: Node3D
var route_note: Node3D
var tires: Node3D
var cabin_gate: Node3D
var cabin_blocker: StaticBody3D
var panel: MeshInstance3D
var steam: GPUParticles3D
var opened := false
var bus := Vector3(-9.58,.08,26.21)

func _ready() -> void:
	district.story_layout = true
	add_child(district)
	prepare_street()
	prepare_buildings()
	prepare_props()
	add_child(evidence)
	evidence.build(self)
	district.setup_navigation()
	district.update_visibility(START, true)

func model(id: String, at: Vector3, yaw := 0.0) -> Node3D:
	var node := Art.instance(id)
	node.position = at
	node.rotation.y = yaw
	add_child(node)
	return node

func person(id: String, at: Vector3, yaw: float) -> Pose:
	var actor := Pose.new()
	actor.position = at
	actor.rotation.y = yaw
	add_child(actor)
	actor.dress(id)
	return actor

func nameplate(words: String, at: Vector3, yaw: float, size := .0024) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.font_size = 42
	label.modulate = Color("#e8dec5")
	label.outline_size = 5
	label.outline_modulate = Color("#171c1a")
	label.rotation.y = yaw
	label.pixel_size = size
	label.position = at
	add_child(label)
	return label

func plain_box(at: Vector3, extent: Vector3, color: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = extent
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = .89
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.material_override = material
	visual.position = at
	add_child(visual)
	return visual

func prepare_street() -> void:
	model("room_shuttle",bus,PI)
	district.collider(bus+Vector3.UP*1.36,Vector3(2.31,2.71,6.20))
	nameplate("  2 7  路",bus+Vector3(.10,2.40,-3.12),PI,.0025)
	panel = plain_box(bus+Vector3(1.15,1.31,.82),Vector3(.08,1.44,1.08),"#3e6261")
	plain_box(Vector3(16.63,.48,21.89),Vector3(1.07,.87,.73),"#494b42")
	plain_box(Vector3(16.66,1.08,21.90),Vector3(.34,.34,.50),"#a5a594")
	nameplate("梧桐里  ·  门卫",Vector3(16.72,1.29,22.34),0)
	bike = model("room_cycle",Vector3(-6.03,.027,26.96),1.29)
	bike.hide()

func prepare_buildings() -> void:
	# 窄斜板接上内门的 9 cm 缝和 7 cm 落差。原角色胶囊的行走面是 0 / .06，
	# 不在过道加台阶碰撞；轮椅、护士贴下面这块可见的板。
	var rise := APRON_Y-TILE_Y
	var top := Vector3(INNER_DOOR.x,(APRON_Y+TILE_Y)*.5,RAMP_TOP-RAMP_LENGTH*.5)
	var ramp := plain_box(top,Vector3(RAMP_WIDTH,.026,Vector2(rise,RAMP_LENGTH).length()),"#706d60")
	ramp.name = "ThresholdRamp"
	ramp.rotation.x = -atan2(rise,RAMP_LENGTH)
	ramp.position -= ramp.basis.y*.013
	# 二〇二的敲门声来自同一块实际门板。楼层沿用既有的楼梯和二层碰撞。
	var flat_door := model("room_latch",Vector3(16.67,3.56,16.64),PI)
	district.collider(flat_door.position+Vector3(-.53,1.19,0),Vector3(1.15,2.38,.12),false)
	model("story_doormat",Vector3(16.14,3.549,17.04))
	model("story_stool",Vector3(16.86,3.548,17.21))
	cabin_gate = model("room_latch",BAY_DOOR+Vector3(-.54,0,0))
	cabin_gate.position.z -= .04
	cabin_blocker = district.collider(BAY_DOOR+Vector3(0,1.22,0),Vector3(1.12,2.42,.16),false)
	for x in [-4.93,-2.97]:
		var extent := Vector3(.88,2.42,.16) if x < -4 else Vector3(1.20,2.42,.16)
		plain_box(Vector3(x,1.22,BAY_DOOR.z),extent,"#545b54")
		district.collider(Vector3(x,1.22,BAY_DOOR.z),extent)
	district.refuge.light(Vector3(-3.29,2.42,36.42),"#a2bdbe",.72,3.61)
	# 门扇保留整块玻璃碰撞，中段不再用实心板盖住门内的苏晚。
	var notice_board := plain_box(CLINIC+Vector3(-.72,1.941,-.914),Vector3(.72,.44,.018),"#c5b491")
	notice_board.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var notice := nameplate("去小学东门\n不能走的留下门牌",notice_board.position+Vector3(0,.01,.016),0,.00169)
	notice.modulate = Color("#242520")
	notice.outline_size = 0
	plain_box(CLINIC+Vector3(-.72,.39,-.97),Vector3(1.02,.75,.095),"#3d5756")
	district.collider(CLINIC+Vector3(-.72,1.34,-.97),Vector3(1.14,2.61,.10))
	plain_box(CLINIC+Vector3(-.72,1.941,-.97),Vector3(1.02,.61,.10),"#77938c")
	for post in [Vector3(23.98,.08,17.55),Vector3(25.31,.08,17.55)]:
		plain_box(post+Vector3.UP*1.08,Vector3(.15,2.17,.20),"#464d47")
	for i in 8:
		plain_box(Vector3(24.01+i*.171,.98,17.54),Vector3(.036,1.67,.034),"#67706a")
	plain_box(Vector3(24.62,1.34,17.55),Vector3(1.49,.048,.088),"#4c524a")
	district.collider(Vector3(24.64,1.1,17.55),Vector3(1.52,2.22,.16))

func prepare_props() -> void:
	fang = person("teacher",Vector3(16.9,.08,33.47),PI*.5)
	guard = person("guard",Vector3(16.45,.08,21.78),-.68)
	driver = person("mechanic",bus+Vector3(1.98,-.033,-.73),-1.34)
	pupil = person("rider",bus+Vector3(2.11,.053,-1.19),-.21)
	nurse = person("nurse",NURSE_CLINIC,PI)
	nurse.fade_near_camera(true)
	# 矮台靠门侧放，留出 z=33 的门心格，第二章能沿街进店。
	var counter := plain_box(Vector3(15.58,.20,33.81),Vector3(.62,.40,.56),"#3b2f25")
	district.collider(counter.position,counter.get_aabb().size)
	counter_bags = model("story_takeaway",counter.position+Vector3(.02,.20,0),1.11)
	# 老城早点门口的手推早餐车、小凳与清晨热气（第一印象的暖点）。
	model("story_breakfast",Vector3(15.28,.08,31.50),PI*.5)
	plain_box(Vector3(15.28,.055,31.52),Vector3(.84,.11,1.56),"#3a2f26")
	district.collider(Vector3(15.28,.91,31.50),Vector3(.74,1.60,1.34))
	model("story_stool",Vector3(14.22,.08,30.94),.55)
	var shop_glow := OmniLight3D.new()
	shop_glow.position = Vector3(14.74,2.05,32.45)
	shop_glow.light_color = Color("#ffb166")
	shop_glow.light_energy = 1.25
	shop_glow.omni_range = 4.6
	shop_glow.omni_attenuation = 1.35
	add_child(shop_glow)
	steam = steam_puff(Vector3(15.33,1.76,31.75))
	bulb_string(Vector3(14.78,2.78,30.85),Vector3(14.78,2.78,35.15),7,.16)
	menu_board(Vector3(14.95,0.0,34.35),-PI*.5+.05)
	delivery = model("story_takeaway",Vector3(16.86,4.011,17.22),.29)
	model("room_bottle",Vector3(-3.55,.117,36.87))
	can = model("room_can",SEATS[15]+Vector3(-.20,.188,-.50),.68)
	half_can = model("room_can",District.Refuge.RADIO+Vector3(-.79,.8595,.85))
	route_note = model("room_papers",CLINIC+Vector3(.17,.016,-.59))
	chair = model("story_wheelchair",CHAIR_OUTSIDE,0)
	chair.add_child(Art.instance("story_patient"))
	# 只挡行人；相机、车身的场景探针和寻路网格都不把轮椅当墙。
	chair.add_child(chair_body)
	chair_body.collision_mask = 0
	district.add_collider(chair_body,Vector3(.77,.70,.68))
	chair_body.get_child(-1).position = Vector3(0,.38,.10)
	district.add_collider(chair_body,Vector3(.56,.52,.48))
	chair_body.get_child(-1).position = Vector3(0,.35,-.46)
	# 前脚托到后把手的包络，只探测场景实体，不参与相机碰撞或全图格网。
	var hull := BoxShape3D.new()
	hull.size = Vector3(.78,1.43,1.24)
	chair_probe.shape = hull
	chair_probe.collision_mask = 1
	tires = Node3D.new()
	tires.position = INNER_DOOR + Vector3(.83,-.0245,.62)
	add_child(tires)
	for i in 3:
		var tread := TorusMesh.new()
		tread.inner_radius = .218
		tread.outer_radius = .329
		tread.rings = 15
		tread.ring_segments = 9
		var material := StandardMaterial3D.new()
		material.albedo_color = Color("#282a27")
		var layer := MeshInstance3D.new()
		layer.mesh = tread
		layer.material_override = material
		layer.position.y = .13+i*.111
		tires.add_child(layer)
	for bowl in district.refuge.food:
		bowl.hide()
	district.refuge.amount = 0.0
	district.refuge.slide()

func apply_step(step: int, chair_at: Vector3, chair_yaw: float) -> void:
	evidence.apply_step(step)
	fang.visible = step <= 8
	if step == 7:
		fang.position = Vector3(18.73,.08,33.84)
	elif step == 8:
		fang.position = Vector3(22.55,0.0,32.53)
	else:
		fang.position = Vector3(16.9,.08,33.47)
	guard.visible = step <= 6 or step == 18
	guard.position = Vector3(24.40,.08,16.60) if step == 18 else Vector3(16.45,.08,21.78)
	pupil.visible = step >= 6 and step < 10
	driver.visible = step >= 6 and step < 10
	if step == 6:
		driver.clips.play("cautious")
		driver.clips.seek(.95,true)
		driver.rotation.y = -.2
		pupil.clips.play("down")
		pupil.clips.seek(.93,true)
	bike.visible = step >= 7
	panel.position.z = bus.z + (.81 if step < 7 else .34)
	counter_bags.visible = step == 0
	delivery.visible = step >= 4 and step <= 6
	can.visible = step <= 15
	route_note.visible = step >= 17
	tires.visible = step < 22
	half_can.visible = step >= 22
	if step == 22:
		chair.position = CHAIR_OUTSIDE
	chair.visible = step >= 23
	chair_body.collision_layer = 4 if chair.visible else 0
	nurse.visible = step in [17,19] or step >= 23
	if step < 23:
		nurse.position = NURSE_CLINIC
		nurse.rotation = Vector3(0,PI,0)
	else:
		set_chair(chair_at, chair_yaw)
		# 交接时苏晚给把手让位，梁野推车。停稳后她回到郑叔身边。
		if step < 26:
			set_nurse(chair_at + Vector3(-.96,0,.53),-1.07)
		else:
			set_nurse(chair_at + Vector3.FORWARD*GRIP,PI)
	gate(step in [10,13,14,15,16,17,18,19,21,24,25])
	district.refuge.amount = 1.0 if step >= 22 else 0.0
	district.refuge.slide()

func gate(value: bool) -> void:
	opened = value
	cabin_gate.position.x = BAY_DOOR.x-.54+ (1.15 if opened else 0)
	cabin_blocker.set_deferred("collision_layer",0 if opened else 1)

func station_floor(at: Vector3) -> float:
	if at.z >= RAMP_TOP: return APRON_Y
	if absf(at.x-INNER_DOOR.x) > RAMP_WIDTH*.5: return TILE_Y
	return lerpf(APRON_Y,TILE_Y,minf(1.0,(RAMP_TOP-at.z)/RAMP_LENGTH))

func chair_fits(at: Vector3, yaw: float) -> bool:
	var facing := Basis(Vector3.UP,yaw)
	chair_probe.transform = Transform3D(facing,at + Vector3.UP*.79 - facing.z*.09)
	return get_world_3d().direct_space_state.intersect_shape(chair_probe,1).is_empty()

func set_chair(at: Vector3, yaw: float) -> void:
	# 两轴各取左右轮，按轮距求侧倾，按轴距求俯仰。倒退和转身沿用同一接触面。
	var facing := Basis(Vector3.UP,yaw)
	var rear := at + facing.z*BACK_Z
	var front := at + facing.z*FRONT_Z
	var rl := station_floor(rear-facing.x*.347)
	var rr := station_floor(rear+facing.x*.347)
	var fl := station_floor(front-facing.x*.26)
	var fr := station_floor(front+facing.x*.26)
	var slope := (rl+rr-fl-fr)*.5/WHEELBASE
	var cross_slope := (rr-rl+fr-fl)/(2.0*(.347+.26))
	at.y = (rl+rr)*.5 - slope*BACK_Z + WHEEL_LIFT
	chair.position = at
	chair.rotation = Vector3(-atan(slope+REST_SLOPE),yaw,atan(cross_slope))

func set_nurse(feet: Vector3, yaw: float) -> void:
	# 过板时分别计算鞋底和车轮的支撑面。
	var high := station_floor(feet+Vector3.BACK*.32)
	var low := station_floor(feet+Vector3.FORWARD*.32)
	feet.y = (high+low+2.0*station_floor(feet))*.25-SOLE_Y
	nurse.position = feet
	nurse.basis = Basis(Vector3.RIGHT,-atan2(high-low,.64))*Basis(Vector3.UP,yaw)

func steam_puff(at: Vector3) -> GPUParticles3D:
	# 蒸笼上方的热气，不投影、不参与碰撞。
	var puff := GPUParticles3D.new()
	puff.position = at
	puff.amount = 16
	puff.lifetime = 3.4
	puff.preprocess = 1.6
	puff.randomness = .65
	puff.visibility_aabb = AABB(Vector3(-1.2,-1.0,-1.2),Vector3(2.4,4.2,2.4))
	var flow := ParticleProcessMaterial.new()
	flow.direction = Vector3(.1,1,.03)
	flow.spread = 14.0
	flow.initial_velocity_min = .16
	flow.initial_velocity_max = .34
	flow.gravity = Vector3(.012,.045,0)
	flow.damping_min = .015
	flow.damping_max = .05
	flow.scale_min = .55
	flow.scale_max = 1.25
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0,0.16,0.6,1.0])
	fade.colors = PackedColorArray([Color(1,1,1,0),Color(1,1,1,.85),Color(1,1,1,.38),Color(1,1,1,0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	flow.color_ramp = ramp
	puff.process_material = flow
	var quad := QuadMesh.new()
	quad.size = Vector2(.52,.52)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_texture = preload("res://assets/street/steam.png")
	material.albedo_color = Color(.96,.91,.84,.34)
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	quad.material = material
	puff.draw_pass_1 = quad
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	return puff

func bulb_string(a: Vector3, b: Vector3, count: int, sag: float) -> void:
	# 店檐下的一串暖灯泡：细线、玻璃泡和一点光晕。
	var wire := StandardMaterial3D.new()
	wire.albedo_color = Color("#211f1b")
	wire.roughness = .9
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("#ffd79a")
	glass.emission_enabled = true
	glass.emission = Color("#ffb45e")
	glass.emission_energy_multiplier = 2.2
	glass.roughness = .3
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = .043
	bulb_mesh.height = .086
	bulb_mesh.radial_segments = 8
	bulb_mesh.rings = 4
	bulb_mesh.material = glass
	var prev := a
	for i in range(1, 9):
		var t := float(i) / 8.0
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0)
		wire_segment(prev, p, wire, .011)
		prev = p
	for i in count:
		var t := (i + .5) / float(count)
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * sag + .07, 0)
		var bulb := MeshInstance3D.new()
		bulb.mesh = bulb_mesh
		bulb.position = p
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bulb)
	for z in [31.9, 34.1]:
		var glow := OmniLight3D.new()
		glow.position = Vector3(14.74, 2.34, z)
		glow.light_color = Color("#ffb45e")
		glow.light_energy = .55
		glow.omni_range = 2.9
		glow.omni_attenuation = 1.6
		add_child(glow)

func wire_segment(p0: Vector3, p1: Vector3, material: Material, radius: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = p0.distance_to(p1)
	mesh.radial_segments = 5
	mesh.rings = 1
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.quaternion = Quaternion(Vector3.UP, (p1 - p0).normalized())
	mi.position = (p0 + p1) * .5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

func menu_board(at: Vector3, yaw: float) -> void:
	# 店门口的立式木菜单，给街角多一层手写招牌的烟火气。
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#2b251f")
	wood.roughness = .93
	var rim := StandardMaterial3D.new()
	rim.albedo_color = Color("#6d5a45")
	rim.roughness = .88
	var board := MeshInstance3D.new()
	var face := BoxMesh.new()
	face.size = Vector3(.64,.88,.045)
	board.mesh = face
	board.material_override = wood
	board.position = at + Vector3(0,.50,0)
	board.rotation.y = yaw
	add_child(board)
	# 实体随牌面转，格点寻路只记它投影到街面的范围。
	district.collider(board.position,face.size,false).rotation.y = yaw
	var bounds := board.transform*board.get_aabb()
	district.solids.append(Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z)).grow(.49))
	for side in [-1,1]:
		var leg := MeshInstance3D.new()
		var foot := BoxMesh.new()
		foot.size = Vector3(.06,.18,.06)
		leg.mesh = foot
		leg.material_override = rim
		leg.position = Vector3(side*.22,-.41,0)
		board.add_child(leg)
	var label := Label3D.new()
	label.text = "老城早点\n豆浆 · 油条\n包子 · 生煎\n八宝粥"
	label.font_size = 44
	label.pixel_size = .0017
	label.modulate = Color("#eadfc7")
	label.outline_size = 0
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector3(0,.03,.036)
	board.add_child(label)
