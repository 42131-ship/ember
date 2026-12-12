extends Node3D

const Survivor = preload("res://game/survivor.gd")
const Infected = preload("res://game/infected.gd")
const TouchControls = preload("res://game/touch_controls.gd")
const DOOR_ASSET = preload("res://assets/service_door.glb")
const HOME := Vector3(0, 0, 5.1)
const DOOR := Vector3(0, 0, -3)
const SUPPLIES := Vector3(1.8, 0, -7.35)
const DAY_SECONDS := 300.0
const MAP_MASK := 1

var survivor: Survivor
var touch: TouchControls
var enemies: Array[Infected] = []
var door_hinge: Node3D
var door_animation: AnimationPlayer
var locker: MeshInstance3D
var locker_light: MeshInstance3D
var sun: DirectionalLight3D
var environment: Environment
var goal_text: Label
var readout: Label
var status: Label
var result_text: Label
var hp := 100
var supplies := 0
var searched := false
var door_open := false
var ended := false
var elapsed := 0.0
var attack_wait := 0.0
var step_wait := 0.0
var status_wait := 0.0
var pending_actions: Array[StringName] = []


func _ready() -> void:
	build_level()
	survivor = Survivor.new()
	survivor.position = HOME
	add_child(survivor)
	spawn_enemy(Vector3(3.6, 0.05, -0.35))
	spawn_enemy(Vector3(-3.0, 0.05, -7.45))
	build_hud()
	update_hud()


func build_level() -> void:
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#777464")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d7d8cb")
	environment.ambient_light_energy = 0.62
	environment.fog_enabled = true
	environment.fog_light_color = Color("#777464")
	environment.fog_density = 0.022
	var sky := WorldEnvironment.new()
	sky.environment = environment
	add_child(sky)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54, -24, 0)
	sun.light_color = Color("#f4d9a4")
	sun.light_energy = 0.93
	add_child(sun)

	box(Vector3(0, -0.23, -1), Vector3(24.0, 0.46, 26.0), Color("#51584b"), true)
	box(Vector3(0, 0.013, 1.8), Vector3(2.3, 0.022, 8.3), Color("#777263"))
	box(HOME + Vector3(0, 0.027, 0), Vector3(3.9, 0.045, 2.7), Color("#83876a"))
	box(HOME + Vector3(0, 0.054, 1.30), Vector3(3.9, 0.022, 0.14), Color("#d9b76e"))
	box(HOME + Vector3(0, 0.054, -1.30), Vector3(3.9, 0.022, 0.14), Color("#d9b76e"))
	for x in [-11.8, 11.8]:
		box(Vector3(x, 1.0, -1), Vector3(0.36, 2.0, 26.0), Color("#424941"), true)
	for z in [-13.8, 11.8]:
		box(Vector3(0, 1.0, z), Vector3(24, 2.0, 0.36), Color("#424941"), true)
	var wall := Color("#77796a")
	box(Vector3(-2.56, 1.22, DOOR.z), Vector3(3.9, 2.44, 0.32), wall, true)
	box(Vector3(2.56, 1.22, DOOR.z), Vector3(3.9, 2.44, 0.32), wall, true)
	box(DOOR + Vector3(0, 2.34, 0), Vector3(1.22, 0.22, 0.32), wall, true)
	box(Vector3(0, 1.22, -10.6), Vector3(9.0, 2.44, 0.32), wall, true)
	for x in [-4.5, 4.5]:
		box(Vector3(x, 1.22, -6.8), Vector3(0.32, 2.44, 7.6), wall, true)
	box(Vector3(0, 0.020, -6.9), Vector3(8.72, 0.032, 7.4), Color("#646559"))
	box(Vector3(-2.5, 0.46, 3.0), Vector3(1.4, 0.92, 1.05), Color("#636652"), true)
	box(Vector3(3.4, 0.61, 4.1), Vector3(1.5, 1.22, 0.98), Color("#746349"), true)
	box(Vector3(-2.6, 0.45, -6.05), Vector3(1.35, 0.9, 1.05), Color("#61594b"), true)
	box(Vector3(2.9, 0.43, -9.45), Vector3(1.55, 0.86, 0.85), Color("#666a56"), true)

	var model := DOOR_ASSET.instantiate() as Node3D
	model.position = DOOR
	add_child(model)
	door_hinge = model.find_child("DoorHinge", true, false) as Node3D
	door_animation = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var leaf := AnimatableBody3D.new()
	leaf.collision_layer = MAP_MASK
	leaf.collision_mask = 0
	leaf.sync_to_physics = false
	leaf.position = Vector3(0.47, 1.066, 0)
	door_hinge.add_child(leaf)
	add_box_collider(leaf, Vector3(0.94, 2.06, 0.08))
	locker = box(SUPPLIES + Vector3(0, 0.42, 0), Vector3(1.05, 0.84, 0.64), Color("#666d4e"), true)
	locker_light = box(SUPPLIES + Vector3(0, 0.65, 0.327), Vector3(0.81, 0.085, 0.025), Color("#e5bc63"))


func add_box_collider(body: CollisionObject3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


func box(center: Vector3, size: Vector3, color: Color, solid: bool = false) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	visual.mesh = mesh
	visual.material_override = material
	visual.position = center
	add_child(visual)
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = MAP_MASK
		body.collision_mask = 0
		visual.add_child(body)
		add_box_collider(body, size)
	return visual


func spawn_enemy(at: Vector3) -> void:
	var enemy := Infected.new()
	enemy.position = at
	enemy.target = survivor
	enemy.hit_player = on_bite
	enemies.append(enemy)
	add_child(enemy)


func build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var hud := Control.new()
	canvas.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#1c241ee0")
	skin.border_color = Color("#b29f65a6")
	skin.border_width_left = 3
	skin.content_margin_left = 16
	skin.content_margin_right = 18
	skin.content_margin_top = 10
	skin.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", skin)
	panel.position = Vector2(22, 21)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var heading := label("余烬  /  郊区补给点", 20, Color("#e9d8a9"))
	goal_text = label("", 17)
	readout = label("", 15, Color("#c3c9ae"))
	for item in [heading, goal_text, readout]:
		stack.add_child(item)
	status = label("", 17)
	hud.add_child(status)
	status.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	status.grow_horizontal = Control.GROW_DIRECTION_BOTH
	status.position += Vector2(-220, -96)
	status.custom_minimum_size.x = 440
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_text = label("", 27, Color("#f0d491"))
	hud.add_child(result_text)
	result_text.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_text.grow_horizontal = Control.GROW_DIRECTION_BOTH
	result_text.grow_vertical = Control.GROW_DIRECTION_BOTH
	result_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var dot := label("·", 24)
	hud.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.position += Vector2(-4, -14)
	touch = TouchControls.new()
	hud.add_child(touch)
	touch.looked.connect(survivor.look)
	touch.acted.connect(queue_action)


func label(caption: String, font_size: int, tint := Color("#eee9d7")) -> Label:
	var result := Label.new()
	result.text = caption
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.add_theme_font_size_override("font_size", font_size)
	result.add_theme_color_override("font_color", tint)
	result.add_theme_color_override("font_outline_color", Color("#172019"))
	result.add_theme_constant_override("outline_size", 6)
	return result


func queue_action(action: StringName) -> void:
	if action not in pending_actions:
		pending_actions.append(action)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E:
				queue_action(&"interact")
			KEY_SPACE:
				queue_action(&"dodge")
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_F2:
				touch.visible = not touch.visible
				touch.reset_input()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			queue_action(&"attack")
		elif not ended:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not ended:
		survivor.look(event.relative)


func _physics_process(delta: float) -> void:
	if ended:
		if &"interact" in pending_actions:
			get_tree().reload_current_scene()
		pending_actions.clear()
		return
	survivor.mobile_motion = touch.motion
	for action in pending_actions:
		match action:
			&"interact":
				interact()
			&"attack":
				swing()
			&"dodge":
				if survivor.dodge():
					noise(survivor.global_position, 4.1)
		if ended:
			break
	pending_actions.clear()
	if ended:
		return
	elapsed += delta
	attack_wait = maxf(0.0, attack_wait - delta)
	step_wait -= delta
	status_wait = maxf(0.0, status_wait - delta)
	if survivor.moving and step_wait <= 0.0:
		step_wait = 0.39
		noise(survivor.global_position, 3.2)
	var night := smoothstep(0.48, 0.94, elapsed / DAY_SECONDS)
	sun.light_energy = lerpf(0.93, 0.19, night)
	environment.ambient_light_energy = lerpf(0.62, 0.39, night)
	environment.background_color = Color("#777464").lerp(Color("#303d51"), night)
	environment.fog_light_color = environment.background_color
	if elapsed >= DAY_SECONDS:
		finish(false, "夜路断了，来不及返回据点。")
	update_hud()


func near(at: Vector3, reach: float) -> bool:
	return survivor.global_position.distance_squared_to(at) < reach * reach


func interact() -> void:
	if near(DOOR, 1.58):
		if door_animation.is_playing():
			return
		door_open = not door_open
		if door_open:
			door_animation.play(&"DoorSwing")
		else:
			door_animation.play_backwards(&"DoorSwing")
		noise(DOOR, 6.2)
		return
	if near(SUPPLIES, 1.8):
		if searched:
			notice("这里已经搜过。")
			return
		searched = true
		supplies = 2
		locker_light.hide()
		noise(SUPPLIES, 9.5)
		notice("找到绷带和饮水。柜门声会引来感染者。")
		return
	if near(HOME, 1.9) and supplies > 0:
		finish(true, "撤回据点 · 带回 %d 件补给" % supplies)


func swing() -> void:
	if attack_wait > 0.0:
		return
	attack_wait = 0.57
	noise(survivor.global_position, 6.0)
	var origin := survivor.global_position
	var direction := survivor.forward()
	for index in range(enemies.size() - 1, -1, -1):
		var enemy := enemies[index]
		var offset := enemy.global_position - origin
		if offset.length_squared() > 2.0 or direction.dot(offset.normalized()) < 0.28:
			continue
		if not enemy.visible_from(origin + Vector3.UP, enemy.global_position + Vector3.UP):
			continue
		enemy.health -= 1
		if enemy.health == 0:
			enemies.remove_at(index)
			enemy.queue_free()
			notice("感染者倒下。")
		else:
			notice("命中。")
		return
	notice("挥空了。")


func noise(at: Vector3, noise_range: float) -> void:
	for enemy in enemies:
		enemy.hear(at, noise_range * (1.30 if elapsed > DAY_SECONDS * 0.72 else 1.0))


func on_bite() -> void:
	if ended or survivor.dodge_time > 0.0:
		return
	hp = maxi(0, hp - 18)
	if hp == 0:
		finish(false, "未能回到据点。")
	else:
		notice("被咬伤了，拉开距离。")


func notice(message: String) -> void:
	status.text = message
	status_wait = 2.5


func update_hud() -> void:
	goal_text.text = "带补给返回黄色据点，交互结算" if searched else "穿过院子，搜刮建筑里的补给柜"
	var phase := "夜晚" if elapsed > DAY_SECONDS * 0.72 else ("黄昏" if elapsed > DAY_SECONDS * 0.46 else "白昼")
	readout.text = "生命 %d   ·   补给 %d   ·   %s  %d 秒" % [hp, supplies, phase, ceili(DAY_SECONDS - elapsed)]
	if status_wait > 0.0 or ended:
		return
	if near(DOOR, 1.58):
		status.text = "交互  ·  关闭铁门" if door_open else "交互  ·  打开铁门"
	elif near(SUPPLIES, 1.8):
		status.text = "已经搜过" if searched else "交互  ·  搜刮补给柜"
	elif near(HOME, 1.9) and searched:
		status.text = "交互  ·  结算"
	elif elapsed < 8.0 and not touch.visible:
		status.text = "WASD 移动  ·  单击捕获鼠标 / 挥击  ·  E 交互  ·  空格闪避"
	else:
		status.text = ""


func finish(success: bool, message: String) -> void:
	ended = true
	survivor.active = false
	for enemy in enemies:
		enemy.active = false
	touch.reset_input()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	result_text.text = ("撤离成功" if success else "本次出门结束") + "\n" + message
	status.text = "按 E 或轻触「交互」再试一次"
	update_hud()
