extends "res://game/infected.gd"

signal struck(amount: int, strain: int)
signal sounded(source: Vector3, kind: String)
const ActorPose = preload("res://game/actor_pose.gd")
var kind := 0
var tag := ""
var district
var figure := ActorPose.new()
var anchor := Vector3.ZERO
var next_step := Vector3.ZERO
var route_wait := 0.0
var windup := 0.0
var stagger := 0.0
var noise_wait := 0.0
var night := false
var pace := 0.0

func _ready() -> void:
	super._ready()
	for child in get_children():
		if child is MeshInstance3D:
			child.queue_free()
	var names := ["walker","screamer","bloater"]
	add_child(figure)
	figure.dress(load("res://assets/district/" + str(names[kind]) + ".glb"))
	health = [6,4,10][kind]
	anchor = position
	next_step = position
	noise_wait = 2.0 + float(abs(hash(tag)) % 8) * .3

func hurt(amount: int) -> bool:
	health -= amount
	stagger = .37 if kind != 2 else .18
	windup = 0
	hear(target.global_position,100)
	if health <= 0:
		active = false
		collision_layer = 0
		return true
	return false

func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(target):
		return
	attack_wait -= delta
	noise_wait -= delta
	sense_wait -= delta
	route_wait -= delta
	alert = maxf(0.0,alert-delta)
	stagger = maxf(0.0,stagger-delta)
	var gap := target.global_position - global_position
	var distance := gap.length()
	var sees := false
	if sense_wait <= 0.0:
		sense_wait = .25
		var front := -transform.basis.z
		if distance < (9.0 if night else 12.0) and (distance < 3.0 or front.dot(gap.normalized()) > -.12):
			sees = visible_from(global_position + Vector3.UP,target.global_position + Vector3.UP)
			if sees:
				hear(target.global_position,20)
	if windup > 0:
		windup -= delta
		if windup <= 0 and distance < 1.7 and visible_from(position+Vector3.UP,target.position+Vector3.UP):
			struck.emit([13,9,20][kind],[7,5,11][kind])
	velocity.x = 0
	velocity.z = 0
	if stagger <= 0 and windup <= 0:
		if distance < 1.43 and attack_wait <= 0 and visible_from(position+Vector3.UP,target.position+Vector3.UP):
			windup = .52 if kind != 2 else .8
			attack_wait = windup + 1.5
			sounded.emit(position,"windup")
		else:
			var goal := last_known if alert > 0.0 else anchor
			if route_wait <= 0:
				route_wait = .34
				if sees or visible_from(position+Vector3.UP,goal+Vector3.UP):
					next_step = goal
				else:
					next_step = district.route(position,goal)
			var step := next_step-position
			step.y = 0
			if step.length() > .24:
				step = step.normalized()
				var speed: float = [1.78,2.25,1.28][kind] * (1.22 if night else 1.0)
				velocity.x = step.x * speed
				velocity.z = step.z * speed
				rotation.y = lerp_angle(rotation.y,atan2(-step.x,-step.z),.17)
				pace += delta * speed * 4.0
	velocity.y = -.18 if is_on_floor() else velocity.y - 16*delta
	move_and_slide()
	figure.advance(Vector2(get_real_velocity().x,get_real_velocity().z).length()*delta,delta)
	figure.rotation.z = -.20 if stagger > 0 else sin(pace)*.055
	figure.rotation.x = -.27 if windup > 0 else .045
	if noise_wait <= 0 and distance < 17:
		noise_wait = (3.7 if kind==1 else 1.9) + fmod(pace,.75)
		sounded.emit(position,"scream" if kind == 1 and alert>0 else "drag")
