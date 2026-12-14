extends Node3D
## 五章共用一张城南地图。道具状态由剧情进度重建，读档无需保存场景节点。
const District = preload("res://game/district.gd")
const Art = preload("res://game/street_art.gd")
const Pose = preload("res://game/actor_pose.gd")
const Story = preload("res://game/story_script.gd")
const START := Vector3(11.9, .08, 35.6)
const BAY_DOOR := Vector3(-4.03, .08, 39.20)
const BAY_INSIDE := Vector3(-4.03, .08, 37.97)
const INNER_DOOR := Vector3(.50, .08, 34.83)
const CHAIR_OUTSIDE := Vector3(-4.02, .08, 40.50)
const CHAIR_STOP := Vector3(.65, .08, 32.77)
const CLINIC := Vector3(16.46, .08, -3.68)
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
var fang: Pose
var guard: Pose
var driver: Pose
var pupil: Pose
var nurse: Pose
var chair: Node3D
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
var opened := false
var bus := Vector3(-9.58,.08,26.21)

func _ready() -> void:
	district.story_layout = true
	add_child(district)
	prepare_street()
	prepare_buildings()
	prepare_props()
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
	bike = model("room_cycle",Vector3(-6.03,.105,26.96),1.29)
	bike.rotation.z = -1.06
	bike.hide()

func prepare_buildings() -> void:
	# 二〇二的敲门声来自同一块实际门板。楼层沿用既有的楼梯和二层碰撞。
	var flat_door := model("room_latch",Vector3(16.67,3.56,16.64),PI)
	district.collider(flat_door.position+Vector3(-.53,1.19,0),Vector3(1.15,2.38,.12),false)
	nameplate("202",Vector3(16.18,5.39,16.73),0)
	model("story_doormat",Vector3(16.14,3.59,17.04))
	model("story_stool",Vector3(16.86,3.60,17.21))
	cabin_gate = model("room_latch",BAY_DOOR+Vector3(-.54,0,0))
	cabin_gate.position.z -= .04
	cabin_blocker = district.collider(BAY_DOOR+Vector3(0,1.22,0),Vector3(1.12,2.42,.16),false)
	for x in [-4.93,-2.97]:
		var extent := Vector3(.88,2.42,.16) if x < -4 else Vector3(1.20,2.42,.16)
		plain_box(Vector3(x,1.22,BAY_DOOR.z),extent,"#545b54")
		district.collider(Vector3(x,1.22,BAY_DOOR.z),extent)
	district.refuge.light(Vector3(-3.29,2.42,36.42),"#a2bdbe",.72,3.61)
	var notice_board := plain_box(CLINIC+Vector3(.18,1.18,-.60),Vector3(.55,.44,.018),"#baaa7d")
	nameplate("去小学东门\n不能走的留下门牌",notice_board.position+Vector3(0,.04,.019),0,.00156)
	var door_panel := plain_box(CLINIC+Vector3(-.72,.83,-.97),Vector3(1.02,1.59,.095),"#3d5756")
	district.collider(door_panel.position+Vector3.UP*.51,Vector3(1.14,2.61,.10))
	plain_box(door_panel.position+Vector3(0,1.01,0),Vector3(1.02,.51,.08),"#77938c")
	for post in [Vector3(23.98,.08,17.55),Vector3(25.31,.08,17.55)]:
		plain_box(post+Vector3.UP*1.08,Vector3(.15,2.17,.20),"#464d47")
	for i in 8:
		plain_box(Vector3(24.01+i*.171,.98,17.54),Vector3(.036,1.67,.034),"#67706a")
	plain_box(Vector3(24.62,1.34,17.55),Vector3(1.49,.048,.088),"#4c524a")
	district.collider(Vector3(24.64,1.1,17.55),Vector3(1.52,2.22,.16))

func prepare_props() -> void:
	fang = person("teacher",Vector3(16.9,.08,33.47),PI*.5)
	guard = person("guard",Vector3(16.45,.08,21.78),-.68)
	driver = person("mechanic",bus+Vector3(1.98,0,-.73),-1.34)
	pupil = person("rider",bus+Vector3(2.11,0,-1.19),-.21)
	nurse = person("nurse",CLINIC+Vector3(-.65,0,-1.54),PI)
	counter_bags = model("story_takeaway",Vector3(15.60,.92,33.12),1.11)
	delivery = model("story_takeaway",Vector3(16.86,4.074,17.22),.29)
	model("room_bottle",Vector3(-3.55,.15,36.87))
	can = model("room_can",SEATS[15]+Vector3(-.20,.22,-.25),.68)
	half_can = model("room_can",District.Refuge.RADIO+Vector3(-.30,.89,.63))
	route_note = model("room_papers",CLINIC+Vector3(.17,.24,-.59))
	chair = model("story_wheelchair",CHAIR_OUTSIDE,0)
	chair.add_child(Art.instance("story_patient"))
	tires = Node3D.new()
	tires.position = INNER_DOOR + Vector3(.83,-.015,.62)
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
		layer.position.y = .13+i*.147
		tires.add_child(layer)
	for bowl in district.refuge.food:
		bowl.hide()
	district.refuge.amount = 0.0
	district.refuge.slide()

func apply_step(step: int, chair_at: Vector3, chair_yaw: float) -> void:
	fang.visible = step <= 8
	if step == 7:
		fang.position = Vector3(18.73,.08,33.84)
	elif step == 8:
		fang.position = Vector3(22.55,.08,32.53)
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
	nurse.visible = step in [17,19] or step >= 23
	if step < 23:
		nurse.position = CLINIC+Vector3(-.65,0,-1.54)
	else:
		set_chair(chair_at, chair_yaw)
	gate(step in [10,13,14,15,16,17,18,19,21,24,25])
	district.refuge.amount = 1.0 if step >= 22 else 0.0
	district.refuge.slide()

func gate(value: bool) -> void:
	opened = value
	cabin_gate.position.x = BAY_DOOR.x-.54+ (1.15 if opened else 0)
	cabin_blocker.set_deferred("collision_layer",0 if opened else 1)

func set_chair(at: Vector3, yaw: float) -> void:
	chair.position = at
	chair.rotation.y = yaw
	nurse.position = at + Vector3(0,0,.68).rotated(Vector3.UP,yaw)
	nurse.rotation.y = yaw
