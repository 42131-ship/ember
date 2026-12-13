extends SceneTree

const Slice = preload("res://game/slice.gd")
const MAIN = preload("res://main.tscn")

var level: Slice
var failures: Array[String] = []
var dodged := false


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	root.size=Vector2i(1152,648)
	level = MAIN.instantiate() as Slice
	root.add_child(level)
	await frames(5)
	check(level.door_animation.has_animation(&"DoorSwing"), "导入 Blender 的门轴动画")
	check(door_blocks_ray(), "关门状态有碰撞")

	level.touch.show()
	test_multitouch()
	check(await walk_to(Vector3(0.0, 0.0, -1.92)), "从据点走到门前")
	tap_interact()
	await frames(45)
	check(level.door_open and level.door_hinge.rotation.y > 1.3, "触屏打开铁门并播放门轴动画")
	check(not door_blocks_ray(), "门扇的碰撞体随门转开")
	check(await walk_to(Vector3(0, 0, -4.35)), "穿过打开的铁门")
	check(await walk_to(Vector3(1.8, 0, -6.22)), "抵达补给柜")
	tap_interact()
	await frames(3)
	check(level.searched and level.supplies == 2, "触屏搜刮获得两件补给")
	var alerted := false
	for enemy in level.enemies:
		alerted = alerted or enemy.alert > 0.0
	check(alerted, "搜刮噪音引起感染者警觉")
	tap_interact()
	await frames(3)
	check(level.supplies == 2, "重复搜刮不掉落")

	check(await walk_to(Vector3(0.0, 0.0, -4.3), true), "走回门内")
	check(await walk_to(Vector3(0.0, 0.0, -1.7), true), "离开建筑")
	check(await walk_to(Vector3(0.0, 0.0, 4.7), true), "带补给走回据点")
	check(dodged, "触屏闪避帮助玩家穿过拦路的感染者")
	if not level.ended:
		tap_interact()
		await frames(3)
	check(level.ended and level.result_text.text.begins_with("撤离成功"), "返回据点完成结算")

	if failures.is_empty():
		print("EMBER_SMOKE_OK")
		quit()
	else:
		printerr("EMBER_SMOKE_FAILED: " + ", ".join(failures))
		quit(1)


func test_multitouch() -> void:
	var origin := Vector2(100, level.touch.size.y - 95)
	var camera_start := Vector2(level.touch.size.x - 230, 210)
	send_touch(1, origin, true)
	send_touch(2, camera_start, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = origin + Vector2(23, -30)
	level.touch._input(drag)
	drag.index = 2
	drag.position = camera_start + Vector2(27, 2)
	drag.relative = Vector2(27, 2)
	level.touch._input(drag)
	check(level.touch.motion.length_squared() > 0.4 and level.survivor.yaw.rotation.y < -0.09,
		"两根手指可分别移动与转动镜头")
	send_touch(1, origin, false)
	send_touch(2, camera_start, false)
	check(level.touch.motion == Vector2.ZERO, "摇杆抬手后停止输入")
	level.survivor.yaw.rotation.y = 0.0


func send_touch(index: int, at: Vector2, pressed: bool) -> void:
	var input := InputEventScreenTouch.new()
	input.index = index
	input.position = at
	input.pressed = pressed
	level.touch._input(input)


func tap_interact() -> void:
	var center := level.touch.button_position(0)
	send_touch(3, center, true)
	send_touch(3, center, false)


func door_blocks_ray() -> bool:
	var ray := PhysicsRayQueryParameters3D.create(Vector3(0, 1, -2.5), Vector3(0, 1, -3.5), 1)
	return not level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func frames(count: int) -> void:
	for tick in count:
		await physics_frame


func walk_to(destination: Vector3, evade := false) -> bool:
	for tick in 240:
		if level.ended:
			break
		var difference := destination - level.survivor.global_position
		var direction := Vector2(difference.x, difference.z)
		if direction.length_squared() < 0.055:
			level.touch.motion = Vector2.ZERO
			return true
		level.touch.motion = direction.normalized()
		if evade and level.survivor.dodge_cooldown <= 0.0 and direction.length_squared() > 1.15:
			for enemy in level.enemies:
				var to_enemy := enemy.global_position - level.survivor.global_position
				if to_enemy.length_squared() < 1.10 and Vector2(to_enemy.x, to_enemy.z).dot(direction) > 0.0:
					var button := level.touch.button_position(2)
					send_touch(4, button, true)
					send_touch(4, button, false)
					dodged = true
					break
		await physics_frame
	level.touch.motion = Vector2.ZERO
	print("路径未完成 · 目标 ", destination, " · 位置 ", level.survivor.global_position,
		" · 生命 ", level.hp)
	for enemy in level.enemies:
		print("感染者位置 ", enemy.global_position, " · 警觉 ", enemy.alert)
	return false


func check(condition: bool, description: String) -> void:
	if condition:
		print("通过 · " + description)
	else:
		failures.append(description)
		printerr("失败 · " + description)
