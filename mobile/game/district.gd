extends Node3D

const Art = preload("res://game/street_art.gd")
const Refuge = preload("res://game/refuge.gd")
var refuge:=Refuge.new()
const FACADES := ["oil_station","department_store","walkup","corner_store","health_station","road_depot"]
const BASE := Vector3(0, 0, 43)
const NAMES := ["加油站", "超市", "公寓", "便利店", "诊所", "路障"]
const CENTERS := [BASE, Vector3(-16,0,17), Vector3(17,0,15), Vector3(-17,0,-8), Vector3(16,0,-10), Vector3(0,0,-33)]
const Quarter = preload("res://game/quarter.gd")
var quarter := Quarter.new()
var story_layout := false
var weather := preload("res://game/weather.gd").new()
const SCENES := "res://assets/district/"
var points: Array[Dictionary] = []
var solids: Array[Rect2] = []
const LOADING_DOOR := Vector3(4,0,-5.5)
var market_chime: Node3D
var navigation := AStarGrid2D.new()
var materials: Dictionary = {}
var prefabs: Dictionary = {}
var sun: DirectionalLight3D
var sky: Environment
var atmosphere := ShaderMaterial.new()
var wet_surface := ShaderMaterial.new()
var grade_material := ShaderMaterial.new()
var grade_layer: CanvasLayer
var door_animation: AnimationPlayer
var door_open := false
var door_location := BASE + Vector3(5.5,0,-4.0)
var spot_lights: Array[OmniLight3D] = []
var room_lights: Array[OmniLight3D] = []
var static_props: Array[Node3D] = []
var box_meshes: Dictionary = {}
var detail_nodes: Array[Node3D]=[]
var batch_nodes: Array[Node3D]=[]
var last_viewer:=Vector3.INF
var economy:=false

func _ready() -> void:
	sky = Environment.new()
	sky.background_mode = Environment.BG_SKY
	sky.sky = Sky.new()
	sky.sky.sky_material = atmosphere
	atmosphere.shader=preload("res://assets/street/evening.gdshader")
	atmosphere.set_shader_parameter("cloud_panorama",preload("res://assets/street/surfaces/evening_sky.jpg"))
	wet_surface.shader=preload("res://assets/street/puddle.gdshader")
	wet_surface.set_shader_parameter("pavement",preload("res://assets/street/surfaces/asphalt.jpg"))
	wet_surface.set_shader_parameter("water_sky",preload("res://assets/street/surfaces/evening_sky.jpg"))
	sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_sky_contribution=0.0
	sky.ambient_light_color=Color("#aabac9")
	sky.fog_enabled=true
	sky.fog_density=.009
	sky.adjustment_enabled=true
	sky.adjustment_contrast=1.12
	sky.adjustment_saturation=.84
	sky.fog_sky_affect=.12
	sky.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	sky.tonemap_exposure=1.04
	var world := WorldEnvironment.new()
	world.environment = sky
	add_child(world)
	# 概念图的冷暖对撞：覆盖在 3D 之后、UI（默认 layer 1）之前。
	grade_material.shader=preload("res://assets/street/grade.gdshader")
	grade_layer=CanvasLayer.new()
	grade_layer.layer=0
	add_child(grade_layer)
	var grade:=ColorRect.new()
	grade.material=grade_material
	grade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	grade_layer.add_child(grade)
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-37,0)
	sun.light_color = Color("#f2e2cb")
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 23
	add_child(sun)
	set_time(0)
	box(Vector3(0,-0.28,5), Vector3(85,0.56,117),"#676b5b",true, false)
	box(Vector3(0,0.008,5),Vector3(9,.014,113),"#424b4b")
	for z in range(-47,60,8):
		box(Vector3(0,.022,z), Vector3(.14,.018,3.0),"#c2ac76")
	for z in [27.0,1.5,-23.5]:
		box(Vector3(0,.014,z),Vector3(72,.022,5.6),"#485151")
		for side in [-1,1]:
			for segment in [-1,1]:
				box(Vector3(segment*20.4,.048,z+side*3.5),Vector3(30.4,.08,1.4),"#858779")
		for x in range(-34,35,7):
			if absi(x) > 7:
				box(Vector3(x,.032,z),Vector3(2.7,.012,.12),"#aa9d79")
	for x in [-40.0,40.0]:
		box(Vector3(x,1,5),Vector3(.45,2,110),"#616e68",true)
	for z in [-50.0,60.0]:
		box(Vector3(0,1,z),Vector3(80,2,.45),"#616e68",true)
	for i in CENTERS.size():
		if i == 0:
			build_base()
		else:
			build_site(i)
	for i in range(8):
		var z := 53.0 - i * 13.0
		var side := -1.0 if i % 2 == 0 else 1.0
		prop("lamp",Vector3(side * 7.4,0,z))
		prop("bollard",Vector3(-side * 6.5,0,z))
	# 两排居民楼移到街坊内部。后巷连通交叉街，前排的封闭店屋框出目的地。
	for i in 14:
		var side := -1 if i%2==0 else 1
		var at := Vector3(side*34,0,52-floori(i/2.0)*15.7)
		var scale_y := .68+.13*(i%4)
		var block := architecture("housing_block",at)
		block.rotation.y = -side*PI*.5
		block.scale = Vector3(1.03,scale_y,.84)
		collider(at+Vector3.UP*6.6*scale_y,Vector3(6.72,13.2*scale_y,12.36))
	quarter.build(self)
	add_child(weather)
	for source in quarter.drips:
		weather.add_drip(source)
	for spot in [Vector2(-16,5.4),Vector2(-16,-19),Vector2(-8,-44),Vector2(6,-44)]:
		var at := Vector3(spot.x,0,spot.y)
		var house := architecture("lane_house",at)
		house.rotation.y = PI*.5 if spot.x<0 else -PI*.5
		collider(at+Vector3.UP*3.16,Vector3(6.4,6.32,8.24))
	for spot in [Vector2(-10.1,31.75),Vector2(5.6,8),Vector2(-5.8,-14),Vector2(6,-25)]:
		var at := Vector3(spot.x,0,spot.y)
		prop("van",at)
		collider(at+Vector3.UP*.77,Vector3(1.95,1.54,3.75))
	for i in range(17):
		var x := -87.0+float(i%9)*21.0
		var z := -62.0 if i<9 else 71.0
		var block := architecture("housing_block",Vector3(x,0,z))
		block.scale=Vector3(1.38,1.06+float((i*7)%6)*.17,1.24)
		block.rotation.y=PI if i>=9 else .08*(i%3-1)
	architecture("water_tower",Vector3(-28,0,-45))
	architecture("water_tower",Vector3(36,0,78)).scale=Vector3(.73,.92,.73)
	for i in range(5):
		architecture("utility_span",Vector3(-7.45,0,53.0-i*21.0))
		collider(Vector3(-7.45,3.75,53.0-i*21.0),Vector3(.30,7.5,.30))
	dress_streets()
	batch_static_props()
	setup_navigation()
	update_visibility(BASE,true)

func dress_streets() -> void:
	for i in 24:
		var z := 56.0 - i*4.2
		var side := -1.0 if i%2==0 else 1.0
		if 27.9<z and z<35.4:continue
		var tree := architecture("dead_tree" if i%5==0 else "poplar",Vector3(side*(7.3+(i%3)*.42),0,z))
		tree.rotation.y = i*1.76
		tree.scale = Vector3.ONE*(.71+.13*(i%4))
		if i%3==0:
			architecture("gutter_debris",Vector3(side*6.15,0,z))
		var tuft := prop("grass",Vector3(side*8.6,0,z+1.9))
		tuft.rotation.y=i
	for i in range(1,6):
		var c: Vector3=CENTERS[i]
		architecture("thicket",c+Vector3(-7.4,0,4))
		architecture("gutter_debris",c+Vector3(4.7,0,8.7))
		prop("waymark",c+Vector3(-7.4,0,10.5))
		if i==1 or i==3:
			prop("cart",c+Vector3(3.9,0,7.2)).rotation.y=.6
		if i==4:
			prop("hydrant",c+Vector3(3.9,0,7.2))
		for stripe in range(4):
			box(c+Vector3(-5+stripe*3,.037,9.7),Vector3(.08,.012,3.3),"#a39d82")
	for z in [-23.5,1.5,27.0]:
		for stripe in range(6):
			box(Vector3(-4.9+stripe*1.9,.042,z),Vector3(.88,.012,2.3),"#a6a48e")
	for i in range(11):
		var pool := MeshInstance3D.new()
		var sheet := PlaneMesh.new()
		sheet.size=Vector2(1.3+(i%4)*.8,2.8+(i%3)*1.3)
		pool.mesh=sheet
		pool.material_override=wet_surface
		pool.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.position=Vector3((-1.0 if i%2==0 else 1.0)*(2.5+i%3),.037,54.0-i*9.6)
		pool.rotation.y=i*.69
		add_child(pool)
	prop("waymark",BASE+Vector3(8.0,.13,7.0))
	prop("hydrant",BASE+Vector3(-7.2,.13,6.8))
	prop("pallet",BASE+Vector3(-7.4,.13,-5.3))

func set_time(fraction: float) -> void:
	var night := smoothstep(.52,.82,fraction)
	var dawn := 1.0 - smoothstep(.0,.10,fraction)
	var dusk := maxf(dawn,smoothstep(.44,.65,fraction)*(1.0-night))
	atmosphere.set_shader_parameter("night",night)
	atmosphere.set_shader_parameter("amber",dusk)
	grade_material.set_shader_parameter("warmth",clampf(dusk,0.0,1.0))
	grade_material.set_shader_parameter("night",night)
	sky.ambient_light_color=Color("#a8bccd").lerp(Color("#b9a489"),dusk*.62).lerp(Color("#33465c"),night)
	sky.fog_light_color=Color("#8fa3b2").lerp(Color("#d09b70"),dusk*.68).lerp(Color("#2f3f52"),night)
	var rain := weather.rain
	var haze := weather.haze
	var indoors:=weather.inside
	sky.fog_density=(lerpf(.0072,.0125,night)+haze*.012+rain*.004)*(.62 if indoors else 1.0)
	if indoors:
		sky.fog_light_color=sky.fog_light_color.lerp(Color("#2a5455"),.67)
		sky.fog_density+=.011
	atmosphere.set_shader_parameter("rain",rain)
	atmosphere.set_shader_parameter("haze",haze)
	wet_surface.set_shader_parameter("rain",rain)
	wet_surface.set_shader_parameter("night",night)
	sky.fog_sky_affect=.36+haze*.45
	sky.ambient_light_energy=lerpf(.62,.25,night)-rain*.055
	if indoors:
		sky.ambient_light_energy*=.72
	sun.light_color=Color("#f7e7cd").lerp(Color("#ffb066"),dusk*.85).lerp(Color("#9fb9d4"),night)
	sun.light_energy=lerpf(.74,.13,night)*(1.0-rain*.44-haze*.16)
	if indoors:
		sun.light_energy*=.66
	sun.rotation_degrees=Vector3(lerpf(-37,-14,maxf(dusk,night)),-42,0)
	sun.shadow_enabled=not economy and night<.98
	for light in spot_lights:
		light.visible = night > .35

func apply_outage(story) -> void:
	var blackout:bool=story.active() and story.d.crisis==2
	for worklight in room_lights:
		worklight.visible=not blackout or not story.Relief.dark(story,worklight.get_meta("district"))
	for i in range(1,spot_lights.size()):
		if blackout and story.Relief.dark(story,i):spot_lights[i].hide()

func build_base() -> void:
	box(BASE+Vector3(0,.035,0),Vector3(18,.065,16),"#858779")
	architecture("oil_station",BASE)
	add_child(refuge)
	refuge.build(self)
	# 木板比营业室外墙凸出 0.44 米，需要同时拦住玩家和镜头。
	for board_x in [-4.82,-1.75,2.62]:
		collider(BASE+Vector3(board_x,1.71,-7.83),Vector3(2.26,1.51,.47),false)
	for x in [-6.0,6.0]:
		for z in [-4.5,4.5]:
			collider(BASE+Vector3(x,2.65,z),Vector3(.36,5.3,.36))
	for x in [-3.8,3.8]:
		collider(BASE+Vector3(x,.85,1.1),Vector3(.84,1.7,.68))
	loading_sign(BASE+Vector3(-4.8,2.53,-7.84),"←  百货出口",0)
	prop("generator",BASE+Vector3(-2.1,.13,-3.7))
	prop("antenna",BASE+Vector3(-2.9,.13,-3.75))
	prop("van",BASE+Vector3(-8.9,.055,2.6))
	collider(BASE+Vector3(-8.9,.75,2.6),Vector3(1.9,1.5,3.7))
	prop("bench",BASE+Vector3(2.3,.13,3.9))
	point("home","值班电台",BASE+Vector3(-2.0,0,-3.0),0)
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
		collider(door_location+Vector3(offset,1.11,0),Vector3(1.72,2.22,.2))
	for x in [-2.26,2.26]:
		collider(door_location+Vector3(x,1.11,-1.5),Vector3(.18,2.22,3.15))
	collider(door_location+Vector3(0,1.11,-3),Vector3(4.63,2.22,.2))
	point("door","储藏间门",door_location,0)
	beacon(BASE+Vector3(0,3.9,0))

func build_site(i: int) -> void:
	var c: Vector3 = CENTERS[i]
	architecture(FACADES[i],c)
	var height: float=[0,6.64,12.25,3.5,6.75,4.15][i]
	if i==1:
		collider(c+Vector3(-2.175,height*.5,-5.5),Vector3(9.15,height,.32))
		collider(c+Vector3(6.175,height*.5,-5.5),Vector3(1.15,height,.32))
		collider(c+Vector3(4,(height+2.55)*.5,-5.5),Vector3(3.2,height-2.55,.32))
		market_chime = architecture("tin_chime",c+LOADING_DOOR+Vector3.UP*1.54)
		point("chime","卸货门的铁罐绳",c+LOADING_DOOR,1)
		loading_sign(c+Vector3(6.50,1.78,5.83),"卸货  →",0)
		loading_sign(c+Vector3(6.99,1.81,-2.4),"卸货口  →",PI*.5)
		loading_sign(c+Vector3(4,2.32,-5.89),"卸  货",PI)
	else:
		collider(c+Vector3(0,height*.5,-5.5),Vector3(13.5,height,.32))
	for side in [-1.0,1.0]:
		collider(c+Vector3(side*6.75,height*.5,0),Vector3(.32,height,11))
		collider(c+Vector3(side*4.85,1.0,5.35),Vector3(3.85,2,.28))
	collider(c+Vector3(0,2.92,5.35),Vector3(13.5,.85,.40))
	if i==1:
		collider(c+Vector3(-1.85,.84,-.87),Vector3(.73,1.68,2.02))
		collider(c+Vector3(4.69,.76,2.21),Vector3(.73,1.52,1.80))
	for x in [-3.4,3.4]:
		if i in [1,3,4] or (i==2 and x<0):
			var worklight:=OmniLight3D.new()
			worklight.position=c+Vector3(x,2.68,-3.5)
			worklight.light_color=Color("#e9b990") if i==1 else Color("#afc4cb")
			worklight.light_energy=1.16
			if i==3:
				worklight.position=c+Vector3(x*.78,2.43,1.39)
				worklight.light_energy=.85 if x>0 else .47
				worklight.light_color=Color("#91c2b5") if x>0 else Color("#bd7852")
			if i==2:
				worklight.position=c+Vector3(.7,5.64,-1.99)
				worklight.light_energy=1.25
				worklight.light_color=Color("#efc08e")
			worklight.omni_range=5.7
			worklight.distance_fade_enabled=true
			worklight.distance_fade_begin=23.0
			worklight.distance_fade_length=9.0
			worklight.set_meta("district",i)
			room_lights.append(worklight)
			add_child(worklight)
	prop("bench",c+Vector3(5,0,7.3))
	prop("drum",c+Vector3(6,0,7.6))
	if i==5:
		prop("barrier",c+Vector3(3.4,0,8.2))
		prop("van",c+Vector3(-8.5,0,4.7))
	point("event","街区动静",c+Vector3(-4.8,0,8),i,"event/" + str(i))
	prop("radio_case",c+Vector3(-4.8,0,8))
	point("dispatch","巡查呼叫",c+Vector3(2.8,0,8.8),i,"signal/" + str(i))
	prop("antenna",c+Vector3(2.8,0,8.8))
	beacon(c+Vector3(0,2.2,4.3))

func loading_sign(at: Vector3, wording: String, yaw: float) -> void:
	var signboard := MeshInstance3D.new()
	var plate := BoxMesh.new()
	plate.size = Vector3(1.48,.44,.05)
	plate.material = Art.finish("Enamel")
	signboard.mesh = plate
	signboard.position = at
	signboard.rotation.y = yaw
	add_child(signboard)
	var label := Label3D.new()
	label.text = wording
	label.font_size = 45
	label.pixel_size = .0048
	label.outline_size = 3
	label.modulate = Color("#f4db9e")
	label.position.z = .032
	signboard.add_child(label)

func beacon(at: Vector3) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color("#ffcf89")
	light.omni_range = 7.0
	light.light_energy = 0.7
	light.visible = false
	add_child(light)
	spot_lights.append(light)

func architecture(id: String, at: Vector3) -> Node3D:
	var model:=Art.instance(id)
	model.position=at
	add_child(model)
	if id.begins_with("room_") or id.begins_with("placard_"):
		model.set_meta("range",19.0)
		detail_nodes.append(model)
		for node:MeshInstance3D in mesh_nodes(model):
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if id.begins_with("courtyard_"):
		model.set_meta("range",49.0)
	if id in FACADES:
		var far:=Art.instance(id+"_far")
		far.position=at
		add_child(far)
		for node: MeshInstance3D in mesh_nodes(model):
			node.visibility_range_end=31.0
		for node: MeshInstance3D in mesh_nodes(far):
			node.visibility_range_begin=30.95
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if id in ["lane_house","housing_block","poplar","dead_tree","thicket","utility_span","gutter_debris"]:
		if id in ["thicket","gutter_debris","poplar","dead_tree"]:
			model.set_meta("range",42.0)
		static_props.append(model)
	return model

func prop(id: String, at: Vector3) -> Node3D:
	if not prefabs.has(id):
		prefabs[id] = load(SCENES + id + ".glb")
	var model: Node3D = prefabs[id].instantiate()
	Art.bind_surfaces(model,true)
	model.position = at
	add_child(model)
	if id in ["lamp","bollard","grass","pallet","parcel_stack","waymark","cart","hydrant","bench","shelf","drum"]:
		model.set_meta("range",36.0)
		static_props.append(model)
	return model

func batch_static_props() -> void:
	# 装饰物最终的位置和旋转都已确定。交互容器继续使用原节点。
	var groups := {}
	var ranges:={}
	var merge:={}
	for model in static_props:
		var range_m:float=model.get_meta("range",0.0)
		if range_m==19.0:
			detail_nodes.erase(model)
		for part: MeshInstance3D in mesh_nodes(model):
			var mesh:=part.mesh
			if not mesh:
				continue
			var transform_local:=global_transform.affine_inverse()*part.global_transform
			var cell_size:=19.0 if range_m>0 else 60.0
			var key:=Vector2i(floori((transform_local.origin.x+6.0)/cell_size),floori((transform_local.origin.z+6.0)/cell_size))
			if range_m==19.0 and mesh is ArrayMesh:
				# 同街口的碎纸、招牌和室内陈设按材质合并。静态顶点不再为每件道具提交一遍。
				if not merge.has(key):
					merge[key]={}
				for i in mesh.get_surface_count():
					var material:=mesh.surface_get_material(i)
					if not material:
						continue
					if not merge[key].has(material):
						var tool:=SurfaceTool.new()
						tool.begin(Mesh.PRIMITIVE_TRIANGLES)
						tool.set_material(material)
						merge[key][material]=tool
					merge[key][material].append_from(mesh,i,transform_local)
				continue
			ranges[mesh]=range_m
			if not groups.has(mesh):
				groups[mesh]={}
			if not groups[mesh].has(key):
				groups[mesh][key]=[]
			groups[mesh][key].append(transform_local)
		remove_child(model)
		model.queue_free()
	static_props.clear()
	for key:Vector2i in merge:
		var shape:=ArrayMesh.new()
		for material in merge[key]:
			merge[key][material].commit(shape)
		var combined:=MeshInstance3D.new()
		combined.mesh=shape
		combined.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		track_batch(combined,key,20.0)
		add_child(combined)
	for mesh: Mesh in groups:
		for key in groups[mesh]:
			var transforms: Array=groups[mesh][key]
			var batch:=MultiMesh.new()
			batch.transform_format=MultiMesh.TRANSFORM_3D
			batch.mesh=mesh
			batch.instance_count=transforms.size()
			for i in transforms.size():
				batch.set_instance_transform(i,transforms[i])
			var draw:=MultiMeshInstance3D.new()
			draw.multimesh=batch
			if mesh is BoxMesh or ranges[mesh]>0:
				draw.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if ranges[mesh]>0:
				track_batch(draw,key,ranges[mesh])
			add_child(draw)

func track_batch(node:Node3D, key:Vector2i, limit:float) -> void:
	node.set_meta("rect",Rect2(Vector2(key)*19.0-Vector2(6,6),Vector2(19,19)))
	node.set_meta("limit",limit)
	batch_nodes.append(node)

func update_visibility(at:Vector3,force:=false) -> void:
	if not force and last_viewer.distance_squared_to(at)<2.25:
		return
	last_viewer=at
	var viewer:=Vector2(at.x,at.z)
	for model in detail_nodes:
		# 交互状态由游戏层决定，距离只影响网格，不改动物品是否已经被拿走。
		var nearby:=at.distance_squared_to(model.position)<(110.0 if economy else 256.0)
		if nearby!=bool(model.get_meta("shown",true)):
			model.set_meta("shown",nearby)
			for part in mesh_nodes(model):
				if part!=model:
					part.visible=nearby
	for model in batch_nodes:
		var area:Rect2=model.get_meta("rect")
		var limit:float=model.get_meta("limit")
		if economy and limit<40:
			limit*=.67
		model.visible=area.grow(limit).has_point(viewer)


func mesh_nodes(model: Node3D) -> Array:
	var parts:=model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		parts.append(model)
	return parts

func point(kind: String, title: String, at: Vector3, place: int, id := "", category := 0) -> void:
	points.append({"kind":kind,"title":title,"pos":at,"place":place,"id":id,"category":category})

func box(at: Vector3, extent: Vector3, tint: String, solid := false, obstacle := true) -> void:
	if not materials.has(tint):
		var finish_id: String = {"#676b5b":"Yard","#424b4b":"Pitch","#485151":"Pitch","#616e68":"Brick","#858779":"Cement"}.get(tint,"Ivory")
		var material := Art.finish(finish_id,3.2).duplicate() as StandardMaterial3D
		if finish_id=="Ivory":
			material.albedo_color=Color(tint).darkened(.18)
		materials[tint]=material
	if not box_meshes.has(tint):
		var mesh:=BoxMesh.new()
		mesh.size=Vector3.ONE
		mesh.material=materials[tint]
		box_meshes[tint]=mesh
	var visual := MeshInstance3D.new()
	visual.mesh = box_meshes[tint]
	visual.scale = extent
	visual.position = at
	add_child(visual)
	static_props.append(visual)
	if solid:
		collider(at,extent,obstacle)

func add_collider(body: CollisionObject3D, extent: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = extent
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)

func collider(at: Vector3, extent: Vector3, obstacle := true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)
	add_collider(body,extent)
	if obstacle and at.y - extent.y*.5 < 1.6:
		# 同时计入胶囊半径和半格宽度，保证夹在两列格点间的薄墙也能阻路。
		solids.append(Rect2(Vector2(at.x-extent.x*.5,at.z-extent.z*.5),Vector2(extent.x,extent.z)).grow(.49))
	return body

func setup_navigation() -> void:
	navigation.region = Rect2i(-39,-49,79,109)
	navigation.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	navigation.update()
	for rect in solids:
		for x in range(ceili(rect.position.x),floori(rect.end.x)+1):
			for z in range(ceili(rect.position.y),floori(rect.end.y)+1):
				if navigation.region.has_point(Vector2i(x,z)):
					navigation.set_point_solid(Vector2i(x,z))

func clear_line(from: Vector3, to: Vector3, height:=1.17) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from+Vector3.UP*height,to+Vector3.UP*height,1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func route(from: Vector3, to: Vector3) -> Vector3:
	if to.y>2.8:
		to=CENTERS[2]+Quarter.FLOOR_PORTAL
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
