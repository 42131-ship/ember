extends CharacterBody3D

const WALK_SPEED := 3.3
const DODGE_SPEED := 7.0

var yaw := Node3D.new()
var pitch := Node3D.new()
var arm := SpringArm3D.new()
var model := Node3D.new()
var dodge_time := 0.0
var dodge_cooldown := 0.0
var dodge_direction := Vector3.ZERO
var mobile_motion := Vector2.ZERO
var active := true
var moving := false
var camera := Camera3D.new()
var focusing := false
var focus_weight := 0.0
var close_view := false
var shoulder_side := 1
var sensitivity := 1.0
var focus_sensitivity := .65
var follow_wait := 0.0
var corner_side:=0
var probe := SphereShape3D.new()
var real_model := false
var crouching := false
var tired := false
var sheltered:=false
var street_pace:=false
var urgent:=false
var effort:=0.0


func _ready() -> void:
	collision_layer = 2
	collision_mask = 5
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.68
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.84
	add_child(collider)

	add_child(model)
	if not real_model:
		# 保留早期独立练习场的简易模型。街区会在接班时挂载完整人物。
		add_part(Vector3(0, 1.01, 0), Vector3(.49,.73,.29), Color("#646a47"))
		add_part(Vector3(0, 1.52, 0), Vector3(.30,.31,.28), Color("#a08265"))
		for side in [-1,1]:
			add_part(Vector3(side*.12,.35,0),Vector3(.175,.66,.19),Color("#383f3e"))

	yaw.position.y = 1.51
	add_child(yaw)
	pitch.position.x = .85
	pitch.rotation.x = -.115
	yaw.add_child(pitch)
	arm.spring_length = 2.15
	arm.collision_mask = 1
	arm.margin = 0.08
	probe.radius = .174
	arm.shape = probe
	pitch.add_child(arm)
	camera.fov = 64
	camera.near = 0.08
	camera.current = true
	arm.add_child(camera)


func add_part(center: Vector3, extent: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = extent
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	part.mesh = mesh
	part.material_override = material
	part.position = center
	model.add_child(part)


func look(relative: Vector2) -> void:
	var short_side:=maxf(1.0,minf(get_viewport().get_visible_rect().size.x,get_viewport().get_visible_rect().size.y))
	var scale:=2.38/short_side*lerpf(sensitivity,focus_sensitivity,focus_weight)
	yaw.rotation.y=wrapf(yaw.rotation.y-relative.x*scale,-PI,PI)
	pitch.rotation.x=clampf(pitch.rotation.x-relative.y*scale*.83,-.89,.44)

func cast_distance(origin:Vector3, offset:Vector3) -> float:
	if offset.length_squared()<.0001:
		return 0.0
	var query:=PhysicsShapeQueryParameters3D.new()
	query.transform=Transform3D(Basis.IDENTITY,origin)
	query.shape=probe
	query.collision_mask=1
	query.motion=offset
	var fractions:=get_world_3d().direct_space_state.cast_motion(query)
	return maxf(0,offset.length()*fractions[0]-(.04 if fractions[0]<1.0 else 0.0))

func update_camera(delta:float) -> void:
	focus_weight=move_toward(focus_weight,1.0 if focusing and active else 0.0,delta/.22)
	var blend:=smoothstep(0,1,focus_weight)
	camera.fov=lerpf(61.0 if close_view else 64.0,58.0,blend)
	var desired:=lerpf(1.95 if close_view else 2.15,1.65,blend)
	var ratio:=clampf(get_viewport().get_visible_rect().size.aspect(),1.33,2.14)
	var offset:=minf(.98,tan(deg_to_rad(camera.fov*.5))*ratio*desired*.36)
	yaw.position.y=lerpf(yaw.position.y,(1.24 if crouching else 1.51)+.055*blend,1-exp(-delta*12))
	var anchor:=yaw.global_position
	var side:=yaw.global_basis.x
	var back:=pitch.global_basis.z
	# 贴墙又遇到突出的墙角时，先检查两侧是否有足够的摄影视距。
	# 保留玩家选定的肩位，常用侧重新畅通时再回正。
	if corner_side!=0:
		var native_bias:=shoulder_side*cast_distance(anchor,side*offset*shoulder_side)
		var native_depth:=cast_distance(anchor+side*native_bias,back*desired)
		if native_depth>desired*.88 or corner_side==shoulder_side:
			corner_side=0
	var use_side:=corner_side if corner_side!=0 else shoulder_side
	var bias:=move_toward(pitch.position.x,use_side*offset,delta*6.4)
	var available:=cast_distance(anchor,side*bias)
	bias=signf(bias)*available
	var depth:=cast_distance(anchor+side*bias,back*desired)
	if depth<desired-.08 and absf(bias)>.14:
		# 门框先让肩。后方确实有墙时才缩短视距。
		var narrow:=bias*.23
		var other:=cast_distance(anchor+side*narrow,back*desired)
		if other>depth+.15:
			bias=move_toward(bias,narrow,delta*8)
			depth=cast_distance(anchor+side*bias,back*desired)
	if depth<.54 and corner_side==0:
		var spare:=-shoulder_side*cast_distance(anchor,side*(-shoulder_side*offset))
		var spare_depth:=cast_distance(anchor+side*spare,back*desired)
		if spare_depth>1.11 and absf(spare)>.33:
			corner_side=-shoulder_side
			bias=spare
			depth=spare_depth
			follow_wait=0
	pitch.position.x=bias
	if depth<arm.spring_length:
		arm.spring_length=depth
		follow_wait=.12 if depth<desired-.05 else 0.0
	elif follow_wait>0:
		follow_wait-=delta
	else:
		arm.spring_length=lerpf(arm.spring_length,depth,1-exp(-delta*13))

func forward() -> Vector3:
	return -yaw.transform.basis.z


func dodge() -> bool:
	if not active or dodge_cooldown > 0.0:
		return false
	var axes := movement_input()
	dodge_direction = (yaw.transform.basis * Vector3(axes.x, 0, axes.y)).normalized()
	if dodge_direction == Vector3.ZERO:
		dodge_direction = forward()
	dodge_time = 0.22
	dodge_cooldown = 0.9
	return true


func movement_input() -> Vector2:
	var keyboard := Vector2(
		float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
	)
	return (keyboard + mobile_motion).limit_length() if active else Vector2.ZERO


func _physics_process(delta: float) -> void:
	var axes := movement_input()
	var direction := yaw.transform.basis * Vector3(axes.x, 0, axes.y)
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	var speed := WALK_SPEED*(.90 if tired else 1.0)
	crouching=(Input.is_physical_key_pressed(KEY_SHIFT) or focusing) and active and axes.length_squared()>.005
	# 轻推在屋内走小步。街面推到底仍可跑开，遭遇追逐时提速更早。
	var pressure:=axes.length()
	if street_pace:
		var push:=smoothstep(.62 if urgent else .84,1.0,pressure)
		if sheltered:push=0.0
		effort=move_toward(effort,push,delta*(5.0 if urgent else 3.55))
		var slow:=1.46 if sheltered else 2.02
		speed=lerpf(slow,speed,effort)
		if pressure<.01:effort=0.0
	if crouching:
		speed=1.24 if sheltered else 1.54
	var dodging := active and dodge_time > 0.0
	# 闪避期间仍与地图碰撞，玩家与感染者可以错身。
	collision_layer = 0 if dodging else 2
	collision_mask = 1 if dodging else 5
	if dodging:
		direction = dodge_direction
		speed = DODGE_SPEED
	if direction.length_squared() > 0.005:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-direction.x, -direction.z), 1.0-exp(-delta*(10.0 if sheltered else 15.0)))
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = -0.15 if is_on_floor() else velocity.y - 16.0 * delta
	move_and_slide()
	dodge_time = maxf(0.0, dodge_time - delta)
	model.rotation.z = lerpf(model.rotation.z, -0.34 if dodging else 0.0, 0.24)
	moving = Vector2(get_real_velocity().x, get_real_velocity().z).length() > 0.35
	update_camera(delta)
