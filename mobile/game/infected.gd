extends CharacterBody3D

const HOME_LINE := -3.0
const DOOR_X := 0.0

var simple_mesh:=true
var target: CharacterBody3D
var hit_player: Callable
var active := true
var health := 2
var alert := 0.0
var last_known := Vector3.ZERO
var attack_wait := 0.0
var sense_wait := 0.0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 7
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.26
	capsule.height = 1.58
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	collider.position.y = 0.79
	add_child(collider)
	if not simple_mesh:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.45, 1.20, 0.37)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("#78584c")
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.material_override = material
	body.position.y = 0.63
	add_child(body)
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.29, 0.30, 0.30)
	var head := MeshInstance3D.new()
	head.mesh = head_mesh
	head.position.y = 1.37
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("#9c9774")
	head.material_override = skin
	add_child(head)


func hear(source: Vector3, noise_range: float) -> void:
	if global_position.distance_squared_to(source) <= noise_range * noise_range:
		last_known = source
		alert = 6.5


func visible_from(origin: Vector3, destination: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(origin, destination, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _physics_process(delta: float) -> void:
	if not active or target == null or health <= 0:
		return
	alert = maxf(0.0, alert - delta)
	sense_wait -= delta
	attack_wait -= delta
	var difference := target.global_position - global_position
	var eye := global_position + Vector3.UP * 1.25
	var target_eye := target.global_position + Vector3.UP * 1.25
	var near := difference.length_squared()
	if sense_wait <= 0.0:
		sense_wait = 0.18
		if near < 28.0 and visible_from(eye, target_eye):
			hear(target.global_position, 6.0)
	var direction := Vector3.ZERO
	if alert > 0.0:
		var goal := last_known
		# 进出建筑时先走门口，避免追逐路径切过正面墙体。
		if (global_position.z - HOME_LINE) * (goal.z - HOME_LINE) < 0.0:
			goal = Vector3(DOOR_X, 0.0, HOME_LINE + signf(goal.z - HOME_LINE) * 0.43)
		direction = goal - global_position
		direction.y = 0.0
		if direction.length_squared() > 0.05:
			direction = direction.normalized()
			rotation.y = lerp_angle(rotation.y, atan2(-direction.x, -direction.z), 0.22)
		else:
			direction = Vector3.ZERO
	if near < 1.35 and attack_wait <= 0.0 and visible_from(eye, target_eye):
		attack_wait = 1.1
		hit_player.call()
	velocity.x = direction.x * 2.05
	velocity.z = direction.z * 2.05
	velocity.y = -0.12 if is_on_floor() else velocity.y - 16.0 * delta
	move_and_slide()
