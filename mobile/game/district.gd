extends Node3D

const BASE := Vector3(0, 0, 43)
const NAMES := ["加油站", "超市", "公寓", "便利店", "诊所", "路障"]
const CENTERS := [BASE, Vector3(-31,0,8), Vector3(31,0,4), Vector3(-32,0,-39), Vector3(31,0,-42), Vector3(0,0,-78)]
const SIGNS := ["城南油站", "兴隆百货", "梧桐里", "二十四时", "康宁诊所", "旧城道班"]
const COLORS := ["#376258", "#a05c42", "#747d68", "#497b78", "#667f75", "#826b4a"]
const CACHE_NAMES := ["交接柜", "寄存箱", "封存件", "抽屉", "储物柜", "货架"]
const CRATES := ["food_crate", "med_case", "tool_chest", "supply_box", "radio_case"]
const SCENES := "res://assets/district/"
var points: Array[Dictionary] = []
var solids: Array[Rect2] = []
var navigation := AStarGrid2D.new()
var materials: Dictionary = {}
var prefabs: Dictionary = {}
var sun: DirectionalLight3D
var sky: Environment
var atmosphere := ProceduralSkyMaterial.new()
var door_animation: AnimationPlayer
var door_open := false
var door_location := BASE + Vector3(5.5,0,-4.0)
var spot_lights: Array[OmniLight3D] = []

func _ready() -> void:
	sky = Environment.new()
	sky.background_mode = Environment.BG_SKY
	sky.sky = Sky.new()
	sky.sky.sky_material = atmosphere
	atmosphere.sky_curve = .23
	atmosphere.sun_angle_max = 8.5
	atmosphere.sun_curve = .08
	atmosphere.ground_bottom_color = Color("#35423e")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("#d6e3d9")
	sky.ambient_light_energy = 0.68
	sky.fog_enabled = true
	sky.fog_density = 0.006
	sky.fog_sky_affect = .22
	var world := WorldEnvironment.new()
	world.environment = sky
	add_child(world)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-37,0)
	sun.light_color = Color("#f2e2cb")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 32
	add_child(sun)
	set_time(0)
	box(Vector3(0,-0.28,-17), Vector3(108,0.56,164),"#676b5b",true, false)
	box(Vector3(0,0.008,-16),Vector3(12,.014,158),"#424b4b")
	for z in range(-90,62,8):
		box(Vector3(0,.022,z), Vector3(.14,.018,3.0),"#c2ac76")
	for z in [12.0,-35.0]:
		box(Vector3(0,.014,z),Vector3(91,.022,8),"#485151")
		for x in range(-41,47,7):
			if absi(x) > 7:
				box(Vector3(x,.032,z),Vector3(2.7,.012,.12),"#aa9d79")
	for x in [-52.0,52.0]:
		box(Vector3(x,1,-17),Vector3(.45,2,163),"#616e68",true)
	for z in [-98.0,64.0]:
		box(Vector3(0,1,z),Vector3(104,2,.45),"#616e68",true)
	for i in CENTERS.size():
		if i == 0:
			build_base()
		else:
			build_site(i)
	for i in range(10):
		var z := 53.0 - i * 15.0
		var side := -1.0 if i % 2 == 0 else 1.0
		prop("lamp",Vector3(side * 7.4,0,z))
		prop("bollard",Vector3(-side * 6.5,0,z))
	for i in range(14):
		var x := -48.0 if i % 2 == 0 else 47.5
		var z := -84.0 + floori(i / 2.0) * 20
		var h := 5.0 + (i * 7) % 9
		box(Vector3(x,h*.5,z),Vector3(5,h,9),"#65716c",true)
		for row in range(1,ceili(h / 2.7)):
			box(Vector3(x-signf(x)*2.52,row*2.7,z),Vector3(.04,.9,6.7),"#394f52")
	dress_streets()
	setup_navigation()

func dress_streets() -> void:
	for i in 24:
		var z := 56.0 - i*6.1
		var side := -1.0 if i%2==0 else 1.0
		var tree := prop("dead_tree" if i%5==0 else "poplar",Vector3(side*(11.6+(i%3)*1.3),0,z))
		tree.rotation.y = i*1.76
		tree.scale = Vector3.ONE*(.71+.13*(i%4))
		var tuft := prop("grass",Vector3(side*8.6,0,z+1.9))
		tuft.rotation.y=i
	for i in range(1,6):
		var c: Vector3=CENTERS[i]
		prop("scrub",c+Vector3(-7.4,0,4))
		prop("pallet",c+Vector3(5.5,0,3.3))
		prop("parcel_stack",c+Vector3(5.5,.17,3.3))
		prop("ac_unit",c+Vector3(5.1,2.22,5.64))
		prop("waymark",c+Vector3(-7.4,0,10.5))
		if i==1 or i==3:
			prop("cart",c+Vector3(3.9,0,7.2)).rotation.y=.6
		if i==4:
			prop("hydrant",c+Vector3(3.9,0,7.2))
		for stripe in range(4):
			box(c+Vector3(-5+stripe*3,.037,9.7),Vector3(.08,.012,3.3),"#a39d82")
	for z in [-35.0,12.0,35.0]:
		for stripe in range(6):
			box(Vector3(-4.9+stripe*1.9,.042,z),Vector3(.88,.012,2.3),"#a6a48e")
	prop("waymark",BASE+Vector3(8.0,0,7.0))
	prop("hydrant",BASE+Vector3(-7.2,0,6.8))
	prop("pallet",BASE+Vector3(-7.4,0,-5.3))

func set_time(fraction: float) -> void:
	var night := smoothstep(.52,.82,fraction)
	var dawn := 1.0 - smoothstep(.0,.10,fraction)
	var horizon := Color("#c4d1c8").lerp(Color("#bfae99"),dawn*.57).lerp(Color("#344c60"),night)
	atmosphere.sky_top_color = Color("#648b9b").lerp(Color("#182b43"),night)
	atmosphere.sky_horizon_color = horizon
	atmosphere.ground_horizon_color = horizon
	sky.fog_light_color = horizon
	sky.ambient_light_energy = lerpf(.54,.32,night)
	sun.light_energy = lerpf(.77,.17,night)
	sun.rotation_degrees.x = lerpf(-49,-20,night)
	for light in spot_lights:
		light.visible = night > .35

func build_base() -> void:
	box(BASE+Vector3(0,.035,0),Vector3(18,.065,16),"#858779")
	for x in [-6.0,6.0]:
		for z in [-4.5,4.5]:
			box(BASE+Vector3(x,2.65,z),Vector3(.36,5.3,.36),"#57766a",true)
	box(BASE+Vector3(0,5.36,0),Vector3(15,.48,11.3),"#2f524a")
	box(BASE+Vector3(0,5.50,0),Vector3(15.1,.085,11.4),"#d6b274")
	sign_text("城 南 油 站",BASE+Vector3(0,5.34,5.67),.035)
	sign_text("城 南 油 站",BASE+Vector3(0,5.34,-5.67),.035,PI)
	for x in [-3.8,3.8]:
		prop("fuel_pump",BASE+Vector3(x,0,1.1))
		collider(BASE+Vector3(x,.85,1.1),Vector3(.84,1.7,.68))
	prop("generator",BASE+Vector3(-2.1,0,-3.7))
	prop("antenna",BASE+Vector3(-2.9,0,-3.75))
	prop("van",BASE+Vector3(-8.9,0,2.6))
	collider(BASE+Vector3(-8.9,.75,2.6),Vector3(1.9,1.5,3.7))
	prop("bench",BASE+Vector3(2.3,0,3.9))
	point("home","值班电台",BASE+Vector3(-2.0,0,-3.0),0)
	sign_text("值班电台",BASE+Vector3(-2,1.48,-3.41),.015)
	point("base","据点物资",BASE+Vector3(2.3,0,3.3),0)
	var door = preload("res://assets/service_door.glb").instantiate()
	add_child(door)
	door.position = door_location
	door_animation = door.find_child("AnimationPlayer",true,false)
	var hinge: Node3D = door.find_child("DoorHinge",true,false)
	var leaf := AnimatableBody3D.new()
	leaf.sync_to_physics = false
	hinge.add_child(leaf)
	leaf.position = Vector3(.47,1.066,0)
	add_collider(leaf,Vector3(.94,2.06,.08))
	for offset in [-1.47,1.47]:
		box(door_location+Vector3(offset,1.11,0),Vector3(1.72,2.22,.2),"#65796c",true)
	for x in [-2.26,2.26]:
		box(door_location+Vector3(x,1.11,-1.5),Vector3(.18,2.22,3.15),"#65796c",true)
	box(door_location+Vector3(0,1.11,-3),Vector3(4.63,2.22,.2),"#65796c",true)
	prop("med_case",door_location+Vector3(.65,0,-2.1))
	point("door","储藏间门",door_location,0)
	point("cache","应急药箱",door_location+Vector3(.65,0,-2.1),0,"加油站/0",1)
	beacon(BASE+Vector3(0,3.9,0))

func build_site(i: int) -> void:
	var c: Vector3 = CENTERS[i]
	var color: String = COLORS[i]
	var w := 13.5
	var height := 5.9 if i == 2 else 3.45
	box(c+Vector3(0,.03,0),Vector3(17,.05,16),"#858578")
	box(c+Vector3(0,height*.5,-5.5),Vector3(w,height,.38),color,true)
	for side in [-1.0,1.0]:
		box(c+Vector3(side*w*.5,height*.5,0),Vector3(.38,height,11),color,true)
		box(c+Vector3(side*4.85,1.0,5.35),Vector3(3.85,2,.28),color,true)
		box(c+Vector3(side*4.85,1.16,5.51),Vector3(3.20,1.25,.04),"#374e50")
		for bar in [-.77,.77]:
			box(c+Vector3(side*4.85+bar,1.16,5.56),Vector3(.07,1.28,.06),"#a5a591")
	box(c+Vector3(0,2.92,5.35),Vector3(w,.85,.40),color,true)
	sign_text(str(SIGNS[i]),c+Vector3(0,2.93,5.59),.033)
	box(c+Vector3(0,height,-.2),Vector3(w+.46,.22,11.65),"#57615b")
	if i==2:
		for x in [-4.65,-1.55,1.55,4.65]:
			box(c+Vector3(x,4.45,5.34),Vector3(2.25,1.16,.20),"#354e51")
	var awning := "clinic_awning" if i==4 else ("apartment_awning" if i==2 else "market_awning")
	prop(awning,c+Vector3(0,0,6.3))
	prop("bench",c+Vector3(5,0,7.3))
	prop("shelf",c+Vector3(-4.7,0,-4.2))
	prop("drum",c+Vector3(6,0,7.6))
	if i==5:
		prop("barrier",c+Vector3(3.4,0,8.2))
		prop("van",c+Vector3(-8.5,0,4.7))
	var offsets := [Vector3(-3,0,1),Vector3(3,0,.5),Vector3(0,0,-3.4),
		Vector3(-4.5,0,-2.5),Vector3(4.6,0,-2.8),Vector3(4.5,0,7.3)]
	for k in offsets.size():
		var category := (i + k - 1) % 5
		var p: Vector3 = c + offsets[k]
		var crate := prop(str(CRATES[category]),p)
		collider(p+Vector3(0,.33,0),Vector3(.84,.66,.58))
		var id := str(NAMES[i]) + "/" + str(k)
		point("cache",str(CACHE_NAMES[k]),p,i,id,category)
		points[-1]["model"] = crate
	point("event","街区动静",c+Vector3(-4.8,0,8),i,"event/" + str(i))
	prop("radio_case",c+Vector3(-4.8,0,8))
	point("dispatch","巡查呼叫",c+Vector3(2.8,0,8.8),i,"signal/" + str(i))
	prop("antenna",c+Vector3(2.8,0,8.8))
	beacon(c+Vector3(0,2.2,4.3))

func beacon(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("#ffcf89")
	light.omni_range = 7.0
	light.light_energy = 0.7
	light.visible = false
	add_child(light)
	spot_lights.append(light)

func sign_text(caption: String, at: Vector3, scale_px: float, yaw := 0.0) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 42
	label.pixel_size = scale_px * .50
	label.modulate = Color("#f5dfad")
	label.outline_size = 3
	label.position = at
	label.rotation.y = yaw
	label.double_sided = false
	add_child(label)

func prop(id: String, at: Vector3) -> Node3D:
	if not prefabs.has(id):
		prefabs[id] = load(SCENES + id + ".glb")
	var model: Node3D = prefabs[id].instantiate()
	model.position = at
	add_child(model)
	return model

func point(kind: String, title: String, at: Vector3, place: int, id := "", category := 0) -> void:
	points.append({"kind":kind,"title":title,"pos":at,"place":place,"id":id,"category":category})

func box(at: Vector3, extent: Vector3, tint: String, solid := false, obstacle := true) -> void:
	if not materials.has(tint):
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(tint)
		materials[tint] = material
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = extent
	visual.mesh = mesh
	visual.material_override = materials[tint]
	visual.position = at
	add_child(visual)
	if solid:
		collider(at,extent,obstacle)

func add_collider(body: CollisionObject3D, extent: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = extent
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)

func collider(at: Vector3, extent: Vector3, obstacle := true) -> void:
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)
	add_collider(body,extent)
	if obstacle and at.y - extent.y*.5 < 1.6:
		# 同时计入胶囊半径和半格宽度，保证夹在两列格点间的薄墙也能阻路。
		solids.append(Rect2(Vector2(at.x-extent.x*.5,at.z-extent.z*.5),Vector2(extent.x,extent.z)).grow(.76))

func setup_navigation() -> void:
	navigation.region = Rect2i(-53,-99,107,165)
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	navigation.update()
	for rect in solids:
		for x in range(ceili(rect.position.x),floori(rect.end.x)+1):
			for z in range(ceili(rect.position.y),floori(rect.end.y)+1):
				if navigation.region.has_point(Vector2i(x,z)):
					navigation.set_point_solid(Vector2i(x,z))

func route(from: Vector3, to: Vector3) -> Vector3:
	var a := walkable_cell(from)
	var b := walkable_cell(to)
	if not navigation.region.has_point(a) or not navigation.region.has_point(b) or a==b:
		return to
	var path := navigation.get_id_path(a,b,true)
	if path.size() > 1:
		return Vector3(path[1].x,0,path[1].y)
	return to

func walkable_cell(world: Vector3) -> Vector2i:
	var center := Vector2i(roundi(world.x),roundi(world.z))
	if navigation.region.has_point(center) and not navigation.is_point_solid(center):
		return center
	var best := center
	var score := INF
	for dx in range(-2,3):
		for dz in range(-2,3):
			var candidate := center+Vector2i(dx,dz)
			if not navigation.region.has_point(candidate) or navigation.is_point_solid(candidate):
				continue
			var distance := Vector2(candidate).distance_squared_to(Vector2(world.x,world.z))
			if distance<score:
				var ray := PhysicsRayQueryParameters3D.create(world+Vector3.UP,Vector3(candidate.x,1,candidate.y),1)
				if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					best=candidate
					score=distance
	return best
