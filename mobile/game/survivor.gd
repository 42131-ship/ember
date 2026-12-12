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
	add_part(Vector3(0, 1.01, 0), Vector3(0.49, 0.73, 0.29), Color("#646a47"))
	add_part(Vector3(0, 1.52, 0), Vector3(0.30, 0.31, 0.28), Color("#a08265"))
	add_part(Vector3(0, 1.66, 0), Vector3(0.32, 0.12, 0.31), Color("#3b4136"))
	add_part(Vector3(0, 1.1, 0.20), Vector3(0.37, 0.52, 0.23), Color("#604833"))
	add_part(Vector3(-0.12, 0.35, 0), Vector3(0.175, 0.66, 0.19), Color("#383f3e"))
	add_part(Vector3(0.12, 0.35, 0), Vector3(0.175, 0.66, 0.19), Color("#383f3e"))
	add_part(Vector3(0.31, 0.98, 0), Vector3(0.12, 0.50, 0.15), Color("#5b5f42"))
	add_part(Vector3(-0.31, 0.98, 0), Vector3(0.12, 0.50, 0.15), Color("#5b5f42"))

	yaw.position.y = 1.42
	add_child(yaw)
	pitch.position.x = 0.37
	pitch.rotation.x = -0.13
	yaw.add_child(pitch)
	arm.spring_length = 1.88
	arm.collision_mask = 1
	arm.margin = 0.08
	var probe := SphereShape3D.new()
	probe.radius = 0.20
	arm.shape = probe
	pitch.add_child(arm)
	var camera := Camera3D.new()
	camera.fov = 61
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
	yaw.rotation.y -= relative.x * 0.004
	pitch.rotation.x = clampf(pitch.rotation.x - relative.y * 0.004, -0.80, 0.28)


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
	var speed := WALK_SPEED
	var dodging := active and dodge_time > 0.0
	# 闪避期间仍与地图碰撞，玩家与感染者可以错身。
	collision_layer = 0 if dodging else 2
	collision_mask = 1 if dodging else 5
	if dodging:
		direction = dodge_direction
		speed = DODGE_SPEED
	if direction.length_squared() > 0.005:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-direction.x, -direction.z), 0.28)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	velocity.y = -0.15 if is_on_floor() else velocity.y - 16.0 * delta
	move_and_slide()
	dodge_time = maxf(0.0, dodge_time - delta)
	model.rotation.z = lerpf(model.rotation.z, -0.34 if dodging else 0.0, 0.24)
	moving = Vector2(get_real_velocity().x, get_real_velocity().z).length() > 0.35
