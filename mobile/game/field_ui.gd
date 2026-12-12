extends CanvasLayer

signal choice(id: String)
const Touch = preload("res://game/touch_controls.gd")
var hud := Control.new()
var overlay := Control.new()
var touch := Touch.new()
var objective: Label
var stats: Label
var message: Label
var hint: Label
var body: VBoxContainer
var first_button: Button
var crosshair: Label
var inventory_button: Button
var touch_mode := false
var scroll: ScrollContainer
var menu_finger := -1
var pressed_button: Button
var press_at := Vector2.ZERO
var scroll_at := 0
var dragged := false

func _ready() -> void:
	touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	panel.position = Vector2(22,18)
	panel.add_theme_stylebox_override("panel",skin(Color("#162422de"),3))
	hud.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	objective = caption("",18,Color("#f7deaa"))
	stats = caption("",15,Color("#c4d6cc"))
	stack.add_child(objective)
	stack.add_child(stats)
	inventory_button = Button.new()
	inventory_button.text = "行囊  ≡"
	inventory_button.pressed.connect(func(): choice.emit("pause"))
	hud.add_child(inventory_button)
	inventory_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	inventory_button.offset_left = -126
	inventory_button.offset_right = -20
	inventory_button.offset_top = 18
	inventory_button.offset_bottom = 63
	crosshair = caption("·",22)
	hud.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.position -= Vector2(3,12)
	hint = centered_line(hud,-112,18)
	message = centered_line(hud,-80,16)
	hud.add_child(touch)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.hide()

func skin(color: Color, border: int) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.border_color = Color("#cfa667")
	result.border_width_left = border
	result.content_margin_left = 16
	result.content_margin_right = 16
	result.content_margin_top = 9
	result.content_margin_bottom = 9
	return result

func centered_line(parent: Control, offset_y: int, size_px: int) -> Label:
	var label := caption("",size_px)
	parent.add_child(label)
	label.anchor_left = .16
	label.anchor_right = .84
	label.anchor_top = 1.0
	label.anchor_bottom = 1.0
	label.offset_top = offset_y
	label.offset_bottom = offset_y + 38
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

func caption(value: String, size_px: int, color := Color("#eee9d9")) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",size_px)
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_outline_color",Color("#142324"))
	label.add_theme_constant_override("outline_size",4)
	return label

func menu(title: String, description: String, cover := false) -> void:
	first_button = null
	menu_finger=-1
	pressed_button=null
	for item in overlay.get_children():
		overlay.remove_child(item)
		item.queue_free()
	hud.hide()
	touch.controller_enabled = false
	touch.reset_input()
	overlay.show()
	var shade := ColorRect.new()
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("#071b1c15") if cover else Color("#071b1cb8")
	var panel := PanelContainer.new()
	overlay.add_child(panel)
	panel.anchor_left = .05 if cover else .20
	panel.anchor_top = .15 if cover else .07
	panel.anchor_right = .40 if cover else .80
	panel.anchor_bottom = .84 if cover else .94
	panel.add_theme_stylebox_override("panel",skin(Color("#172b2aef"),4))
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",9)
	scroll.add_child(body)
	body.add_child(caption(title,48 if cover else 30,Color("#e9d3a2")))
	paragraph(description)

func paragraph(value: String) -> void:
	if value.is_empty():
		return
	var label := caption(value,17,Color("#cedad0"))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(label)

func option(id: String, value: String, disabled := false) -> void:
	var button := Button.new()
	button.text = value
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 48
	button.add_theme_font_size_override("font_size",18)
	button.add_theme_stylebox_override("normal",skin(Color("#29413c"),0))
	button.add_theme_stylebox_override("hover",skin(Color("#41584b"),2))
	button.add_theme_stylebox_override("pressed",skin(Color("#586349"),2))
	button.disabled = disabled
	button.pressed.connect(func(): choice.emit(id))
	body.add_child(button)
	if not disabled and first_button == null:
		first_button = button
		button.grab_focus()

func field() -> void:
	menu_finger=-1
	pressed_button=null
	overlay.hide()
	hud.show()
	touch.controller_enabled = true
	touch.visible = touch_mode

func button_at(at: Vector2) -> Button:
	if not overlay.visible:
		if inventory_button.get_global_rect().has_point(at):
			return inventory_button
		return null
	if not is_instance_valid(scroll) or not scroll.get_global_rect().has_point(at):
		return null
	for widget in body.get_children():
		if widget is Button and not widget.disabled and widget.get_global_rect().has_point(at):
			return widget
	return null

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if menu_finger!=-1:
				return
			var button := button_at(event.position)
			if button==null and not overlay.visible:
				return
			menu_finger=event.index
			pressed_button=button
			press_at=event.position
			dragged=false
			scroll_at=scroll.scroll_vertical if overlay.visible else 0
			get_viewport().set_input_as_handled()
		elif event.index==menu_finger:
			var button := pressed_button
			menu_finger=-1
			pressed_button=null
			get_viewport().set_input_as_handled()
			if not dragged and not event.canceled and is_instance_valid(button) and button_at(event.position)==button:
				button.pressed.emit()
	elif event is InputEventScreenDrag and event.index==menu_finger:
		var offset: Vector2=event.position-press_at
		dragged=dragged or offset.length()>12
		if dragged and overlay.visible:
			scroll.scroll_vertical=scroll_at-roundi(offset.y)
		get_viewport().set_input_as_handled()
