extends Node3D

const FORECAST := ["低云","阵雨","浓雾"]
var rain := 0.0
var haze := 0.0
var inside := false
var drops := GPUParticles3D.new()
var dust:=GPUParticles3D.new()
var drip_sources: Array[GPUParticles3D]=[]
var gap := 0.0
var weather_id := 0
var effects_on := true
var gust_wait := 6.0

func _ready() -> void:
	add_child(drops)
	drops.amount=1100
	drops.lifetime=.83
	drops.local_coords=false
	drops.visibility_aabb=AABB(Vector3(-11,-13,-11),Vector3(22,16,22))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents=Vector3(7,.24,7)
	mat.direction=Vector3(.13,-1,.034)
	mat.gravity=Vector3(0,-7.8,0)
	mat.initial_velocity_min=10.0
	mat.initial_velocity_max=14.0
	mat.spread=2.0
	drops.process_material=mat
	drops.draw_pass_1=streak(Color(.67,.79,.83,.29),.018,.30)
	drops.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	drops.emitting=false
	# 暗处手电前的浮尘，跟随室内区域，省电档停用。
	add_child(dust)
	dust.amount=106
	dust.lifetime=4.7
	dust.local_coords=false
	dust.visibility_aabb=AABB(Vector3(-6,-2,-6),Vector3(12,5,12))
	var motes:=ParticleProcessMaterial.new()
	motes.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motes.emission_box_extents=Vector3(3.1,1.2,3.1)
	motes.gravity=Vector3(.003,-.015,0)
	motes.initial_velocity_min=.025
	motes.initial_velocity_max=.121
	motes.direction=Vector3(.77,-.3,.49)
	motes.spread=58
	motes.scale_min=.29
	motes.scale_max=1
	dust.process_material=motes
	dust.draw_pass_1=streak(Color(.73,.83,.84,.34),.012,.011)
	dust.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dust.emitting=false

func streak(tint: Color, width: float, height: float) -> Mesh:
	var drop := QuadMesh.new()
	drop.size=Vector2(width,height)
	var material:=StandardMaterial3D.new()
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=tint
	material.billboard_mode=BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material=material
	return drop

func add_drip(at: Vector3) -> void:
	var emitter := GPUParticles3D.new()
	emitter.amount=2
	emitter.lifetime=.68
	emitter.position=at
	emitter.visibility_aabb=AABB(Vector3(-.2,-2,-.2),Vector3(.4,2.1,.4))
	var flow:=ParticleProcessMaterial.new()
	flow.gravity=Vector3(0,-8,0)
	emitter.process_material=flow
	emitter.draw_pass_1=streak(Color(.53,.22,.14,.8),.03,.093)
	emitter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(emitter)
	drip_sources.append(emitter)

var rainy_city:=false

func update_weather(seed_value: int, watch: int, fraction: float, viewer: Vector3, covered: bool) -> void:
	var slot := posmod(hash("%d/sky/%d"%[seed_value,watch]),3)
	var t := clampf(fraction,0,.999)*3.0
	var i := floori(t)
	var p := smoothstep(.72,1.0,t-i) if i<2 else 0.0
	var a := (slot+i)%3
	var b := (a+1)%3
	weather_id=b if p>.5 else a
	rain=lerpf(float(a==1),float(b==1),p)
	haze=lerpf(float(a==2),float(b==2),p)
	if rainy_city:
		rain=maxf(.69,rain)
		weather_id=1
	inside=covered
	dust.position=viewer+Vector3(0,1.63,0)
	dust.visible=effects_on and inside
	dust.emitting=dust.visible
	drops.position=viewer+Vector3(0,8,0)
	drops.visible=effects_on and not inside and rain>.025
	drops.emitting=drops.visible
	drops.amount_ratio=maxf(.01,rain)
	for emitter in drip_sources:
		emitter.emitting=effects_on and viewer.distance_squared_to(emitter.position)<128

func title() -> String:
	return FORECAST[weather_id]

func strength(source: Vector3, listener: Vector3, radius: float, district) -> float:
	var distance := source.distance_to(listener)
	if distance>radius or absf(source.y-listener.y)>2.3:
		return 0
	var outside: bool = not district.quarter.inside(source) or not district.quarter.inside(listener)
	var reach := radius*(1.0-rain*.35 if outside and radius<18 else 1.0)
	if reach<distance:
		return 0.0
	# 先查直达声。阻挡时，短距离沿可通行格绕门传播，厚墙保留少量闷响。
	if district.clear_line(source,listener):
		return reach
	var muffled := reach*.24
	if radius<3.5:
		return muffled
	var a: Vector2i=district.walkable_cell(source)
	var b: Vector2i=district.walkable_cell(listener)
	if district.navigation.region.has_point(a) and district.navigation.region.has_point(b):
		var route: PackedVector2Array=district.navigation.get_point_path(a,b)
		if not route.is_empty():
			var length:=0.0
			for j in range(1,route.size()):
				length+=route[j].distance_to(route[j-1])
			var loss:=maxf(0,length-distance)+1.6
			if not district.door_open and Geometry2D.segment_intersects_segment(Vector2(source.x,source.z),Vector2(listener.x,listener.z),Vector2(4.8,39),Vector2(6.2,39))!=null:
				loss+=6.5
			return maxf(muffled,reach-loss)
	return muffled
