extends Control

signal looked(relative: Vector2)
signal acted(action: StringName)

const RADIUS := 47.0
const BUTTON_RADIUS := 35.0
const ACTIONS := [&"interact", &"attack", &"dodge", &"focus", &"shoulder", &"map"]
const CAPTIONS := ["交互", "挥击", "闪避", "聚焦", "换肩", "地图"]

var motion := Vector2.ZERO
var move_finger := -1
var view_finger := -1
var stick_origin := Vector2.ZERO
var controller_enabled := true
var attack_caption := "挥击"
var attack_finger := -1
var interact_ready := false
var interact_caption := "交互"
var fingers := {}
var pocket_count:=0
var simple:=false:
	set(value):
		if simple==value:return
		simple=value
		queue_redraw()
var lesson:=""
var arrow:=Vector2.ZERO

func teaching(what:String,direction:=Vector2.ZERO) -> void:
	if lesson==what and arrow.is_equal_approx(direction):return
	lesson=what
	arrow=direction
	queue_redraw()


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
	fingers.clear()
	motion = Vector2.ZERO
	queue_redraw()


func button_position(index: int) -> Vector2:
	if index==5:
		return Vector2(size.x-189,43)
	const OFFSETS := [Vector2(65, 142), Vector2(65, 54), Vector2(155, 58), Vector2(150,146),Vector2(63,228)]
	return size - OFFSETS[index]


func _input(event: InputEvent) -> void:
	if not visible or not controller_enabled:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		event = make_input_local(event)
	if event is InputEventScreenTouch:
		if not event.pressed:
			var action = fingers.find_key(event.index)
			if action!=null:
				fingers.erase(action)
				queue_redraw()
			if attack_finger==event.index:
				attack_finger=-1
			if event.index == move_finger:
				move_finger = -1
				motion = Vector2.ZERO
				queue_redraw()
			elif event.index == view_finger:
				view_finger = -1
			return
		if pocket_count>0 and Rect2(26,size.y-295,143,56*pocket_count).has_point(event.position):
			return
		if event.position.y < 72 and event.position.x > size.x-146:
			return
		for index in ACTIONS.size():
			if simple and (index!=0 or not interact_ready):continue
			if event.position.distance_to(button_position(index)) < BUTTON_RADIUS + 7.0:
				if fingers.has(index):
					return
				fingers[index] = event.index
				queue_redraw()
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
		elif event.index == view_finger or event.index==fingers.get(3,-1):
			looked.emit(event.relative)


func glyph(index: int, p: Vector2, tint: Color) -> void:
	var path: PackedVector2Array
	match index:
		0:
			# 箱盖、搭扣和箱身共用一条轮廓。
			path = PackedVector2Array([Vector2(-11,-5),Vector2(11,-5),Vector2(11,8),Vector2(-11,8),Vector2(-11,-5)])
			draw_line(p+Vector2(-12,-1),p+Vector2(12,-1),tint,2,true)
			draw_line(p+Vector2(0,-2),p+Vector2(0,3),tint,3,true)
		1:
			if attack_caption=="射击":
				draw_arc(p,7,0,TAU,28,tint,1.6,true)
				for dir in [Vector2.UP,Vector2.DOWN,Vector2.LEFT,Vector2.RIGHT]:
					draw_line(p+dir*5,p+dir*12,tint,2,true)
				return
			path = PackedVector2Array([Vector2(-9,10),Vector2(-11,8),Vector2(6,-10),Vector2(10,-10),Vector2(10,-6),Vector2(-9,10)])
		2:
			path = PackedVector2Array([Vector2(-9,7),Vector2(-1,-3),Vector2(-8,-7)])
			draw_polyline(PackedVector2Array([p+Vector2(0,8),p+Vector2(9,-2),p+Vector2(2,-7)]),tint,2,true)
		3:
			for x in [-1,1]:
				for y in [-1,1]:
					draw_line(p+Vector2(x*11,y*10),p+Vector2(x*5,y*10),tint,2,true)
					draw_line(p+Vector2(x*11,y*10),p+Vector2(x*11,y*4),tint,2,true)
			draw_circle(p,2.4,tint)
			return
		4:
			path=PackedVector2Array([Vector2(-6,-6),Vector2(-12,0),Vector2(-6,6),Vector2(-12,0),Vector2(12,0),Vector2(6,-6),Vector2(12,0),Vector2(6,6)])
		5:
			path=PackedVector2Array([Vector2(-12,-8),Vector2(-4,-11),Vector2(4,-7),Vector2(12,-10),Vector2(12,8),Vector2(4,11),Vector2(-4,7),Vector2(-12,10),Vector2(-12,-8)])
			for sign_x in [-1,1]:
				draw_line(p+Vector2(sign_x*4,-8),p+Vector2(sign_x*4,7),tint,1.4)
	for n in path.size():
		path[n] += p
	draw_polyline(path,tint,2,true)

func _draw() -> void:
	var base := stick_origin if move_finger!=-1 else Vector2(88,size.y-86)
	var rim := Color("#d6d0bc99")
	draw_circle(base,RADIUS,Color("#14161470"),true,-1,true)
	for i in 4:
		var angle := PI*.5*i
		draw_arc(base,RADIUS,angle-.55,angle+.55,16,rim,1.5,true)
	draw_circle(base+motion*RADIUS,15,Color("#c5c0ad82"),true,-1,true)
	var font := get_theme_default_font()
	var brass:=Color("#ffce84")
	if lesson in ["move","walk"] and not arrow.is_zero_approx():
		var side:=arrow.orthogonal()
		var head:=base+arrow*(RADIUS+19)
		draw_arc(base,RADIUS+6,arrow.angle()-.58,arrow.angle()+.58,20,brass,3,true)
		draw_colored_polygon(PackedVector2Array([head,head-arrow*14+side*9,head-arrow*11,head-arrow*14-side*9]),brass)
		if move_finger<0:
			draw_string(font,base+Vector2(-55,-76),"向上推" if lesson=="move" and arrow.y<-.95 else "顺箭头推",HORIZONTAL_ALIGNMENT_CENTER,110,teach_px(17),brass)
	for index in ACTIONS.size():
		if simple and (index!=0 or not interact_ready):continue
		var p := button_position(index)
		var active := fingers.has(index)
		if lesson=="interact" and index==0:
			draw_arc(p,BUTTON_RADIUS+7,0,TAU,54,brass,3,true)
		var tint := Color("#fad18c") if index==0 and interact_ready else Color("#ebe6d6")
		draw_circle(p,BUTTON_RADIUS,Color("#4c483bef") if active else Color("#171a17a8"),true,-1,true)
		draw_arc(p,BUTTON_RADIUS,0,TAU,52,Color(tint,.94 if active or (index==0 and interact_ready) else .51),2 if active else 1.4,true)
		glyph(index,p+Vector2(0,-8),tint)
		var label: String = interact_caption if index==0 else (attack_caption if index==1 else CAPTIONS[index])
		draw_string(font,p+Vector2(-31,20),label,HORIZONTAL_ALIGNMENT_CENTER,62,teach_px(15),tint)

func teach_px(base: int) -> int:
	return roundi(base * 1.25) if OS.has_feature("mobile") or DisplayServer.is_touchscreen_available() else base
