extends Control

signal looked(relative: Vector2)
signal acted(action: StringName)

const RADIUS := 47.0
const BUTTON_RADIUS := 35.0
const ACTIONS := [&"interact", &"attack", &"dodge"]
const CAPTIONS := ["交互", "挥击", "闪避"]

var motion := Vector2.ZERO
var move_finger := -1
var view_finger := -1
var stick_origin := Vector2.ZERO
var controller_enabled := true
var attack_caption := "挥击"
var attack_finger := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		reset_input()


func reset_input() -> void:
	move_finger = -1
	view_finger = -1
	attack_finger = -1
	motion = Vector2.ZERO
	queue_redraw()


func button_position(index: int) -> Vector2:
	const OFFSETS := [Vector2(65, 126), Vector2(65, 48), Vector2(149, 55)]
	return size - OFFSETS[index]


func _input(event: InputEvent) -> void:
	if not visible or not controller_enabled:
		return
	if event is InputEventScreenTouch:
		if not event.pressed:
			if attack_finger==event.index:
				attack_finger=-1
			if event.index == move_finger:
				move_finger = -1
				motion = Vector2.ZERO
				queue_redraw()
			elif event.index == view_finger:
				view_finger = -1
			return
		if event.position.y < 72 and event.position.x > size.x-146:
			return
		for index in ACTIONS.size():
			if event.position.distance_to(button_position(index)) < BUTTON_RADIUS + 7.0:
				if ACTIONS[index]==&"attack":
					attack_finger=event.index
				acted.emit(ACTIONS[index])
				return
		if event.position.x < size.x * 0.44 and event.position.y > size.y * 0.38:
			if move_finger == -1:
				move_finger = event.index
				stick_origin = event.position
				queue_redraw()
		elif view_finger == -1:
			view_finger = event.index
	elif event is InputEventScreenDrag:
		if event.index == move_finger:
			var offset: Vector2 = (event.position - stick_origin) / RADIUS
			motion = offset.limit_length() if offset.length_squared() > 0.015 else Vector2.ZERO
			queue_redraw()
		elif event.index == view_finger:
			looked.emit(event.relative)


func _draw() -> void:
	var base := stick_origin if move_finger != -1 else Vector2(91, size.y - 90)
	draw_circle(base, RADIUS, Color("#202722ad"), true, -1.0, true)
	draw_arc(base, RADIUS, 0.0, TAU, 48, Color("#dbd4ad72"), 1.5, true)
	draw_circle(base + motion * RADIUS, 19.0, Color("#d7cdaca6"), true, -1.0, true)
	var font := get_theme_default_font()
	for index in ACTIONS.size():
		var center := button_position(index)
		draw_circle(center, BUTTON_RADIUS, Color("#222822cf"), true, -1.0, true)
		draw_arc(center, BUTTON_RADIUS, 0.0, TAU, 36, Color("#ddba748c"), 1.5, true)
		var caption: String = attack_caption if ACTIONS[index]==&"attack" else CAPTIONS[index]
		var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		draw_string(font, center + Vector2(-width * 0.5, 6), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#ece3cd"))
