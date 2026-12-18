extends CanvasLayer

signal choice(id: String)
const Touch = preload("res://game/touch_controls.gd")
const Broadcast = preload("res://game/broadcast_cover.gd")
const PAPER := Color("#e6e0d1")
const BRASS := Color("#dcb778")
const ASH := Color("#bcbab1")
const INK := Color("#151816")
const ALERT := Color("#f29d86")
const MENU_TARGET_DP := 48.0

var safe := Control.new()
var hud := Control.new()
var overlay := Control.new()
var touch := Touch.new()
var objective: Label
var band: Label
var noise: Label
var stats: Label
var vitals := VBoxContainer.new()
var life: ProgressBar
var message: Label
var hint: Label
var prompt := VBoxContainer.new()
var progress: ProgressBar
var header: VBoxContainer
var body: VBoxContainer
var first_button: Button
var crosshair: Label
var inventory_button: Button
var touch_mode := false
var screen_dpi := DisplayServer.screen_get_dpi()
var scroll: ScrollContainer
var menu_finger := -1
var pressed_button: Button
var press_at := Vector2.ZERO
var scroll_at := 0
var dragged := false
var watch_number := 1
var menu_context := ""
var serif := SystemFont.new()
const Chart=preload("res://game/trail_chart.gd")
var rings:=Chart.new()
var map_page:Chart
var pin_buttons:Array[Button]=[]
var pockets:Array[Button]=[]
var vignette:=TextureRect.new()
var reticle:Label
var task_point:=Vector3.INF
var broadcast: Broadcast
var menu_page := ""
var menu_shade: TextureRect

func _ready() -> void:
	touch_mode = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	serif.font_names = PackedStringArray(["Noto Serif CJK SC","Source Han Serif SC","SimSun","Noto Serif CJK TC","serif"])
	serif.font_weight = 700
	add_child(safe)
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_viewport().size_changed.connect(fit_safe_area)
	get_viewport().size_changed.connect(fit_menu, CONNECT_DEFERRED)
	fit_safe_area()
	safe.add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge:=GradientTexture2D.new()
	edge.fill=GradientTexture2D.FILL_RADIAL
	edge.fill_from=Vector2(.5,.49)
	edge.fill_to=Vector2(1,1)
	edge.width=192
	edge.height=108
	edge.gradient=Gradient.new()
	edge.gradient.offsets=PackedFloat32Array([0,.42,.8,1])
	edge.gradient.colors=PackedColorArray([Color(1,1,1,0),Color(1,1,1,0),Color(1,1,1,.41),Color(1,1,1,.75)])
	vignette.texture=edge
	vignette.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	vignette.mouse_filter=Control.MOUSE_FILTER_IGNORE
	vignette.modulate=Color("#111d198c")
	hud.add_child(vignette)
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bleed_full(vignette)
	reticle=caption("◇",22,BRASS)
	reticle.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	reticle.size=Vector2(42,34)
	hud.add_child(reticle)
	reticle.hide()
	var briefing := VBoxContainer.new()
	hud.add_child(briefing)
	briefing.position = Vector2(30,22)
	briefing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	briefing.custom_minimum_size.x = 448
	briefing.add_theme_constant_override("separation",2)
	band = caption("",16,BRASS)
	briefing.add_child(band)
	objective = caption("",20)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	briefing.add_child(objective)
	noise = caption("",18,ALERT)
	briefing.add_child(noise)
	noise.hide()

	inventory_button = Button.new()
	decorate_button(inventory_button)
	inventory_button.text = "行囊"
	inventory_button.pressed.connect(func(): choice.emit("pause"))
	hud.add_child(inventory_button)
	inventory_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	inventory_button.offset_left = -132
	inventory_button.offset_right = -24
	inventory_button.offset_top = 18
	inventory_button.offset_bottom = 68
	crosshair = caption("·",24)
	hud.add_child(crosshair)
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -12
	crosshair.offset_right = 12
	crosshair.offset_top = -20
	crosshair.offset_bottom = 20
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	hud.add_child(vitals)
	vitals.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	vitals.offset_left = -272
	vitals.offset_right = -28
	vitals.add_theme_constant_override("separation",3)
	stats = caption("",17)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vitals.add_child(stats)
	life = meter(BRASS,5)
	vitals.add_child(life)
	hud.add_child(prompt)
	prompt.anchor_left = .23
	prompt.anchor_right = .75
	prompt.anchor_top = 1
	prompt.anchor_bottom = 1
	prompt.offset_top = -119
	prompt.offset_bottom = -69
	prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	hint = caption("",19)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt.add_child(hint)
	var center := CenterContainer.new()
	prompt.add_child(center)
	progress = meter(BRASS,5)
	progress.custom_minimum_size.x = 155
	progress.max_value = 1
	center.add_child(progress)
	message = caption("",16)
	hud.add_child(message)
	message.anchor_left = .18
	message.anchor_right = .8
	message.anchor_top = 1
	message.anchor_bottom = 1
	message.offset_top = -60
	message.offset_bottom = -16
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for i in 2:
		var button:=Button.new()
		decorate_button(button)
		button.add_theme_font_size_override("font_size",text_px(15))
		button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		button.clip_text=true
		button.add_theme_constant_override("icon_max_width",36)
		button.pressed.connect(choice.emit.bind("pouch/%d"%i))
		hud.add_child(button)
		button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		button.offset_left=26
		button.offset_right=169
		button.offset_top=-295+i*56
		button.offset_bottom=button.offset_top+48
		button.hide()
		pockets.append(button)
	hud.add_child(rings)
	rings.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rings.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rings.hud_only=true
	hud.add_child(touch)
	safe.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.hide()

func fit_safe_area() -> void:
	if not OS.has_feature("android"):
		return
	var rect := DisplayServer.get_display_safe_area()
	if not rect.has_area():
		return
	var screen_to_canvas := get_viewport().get_screen_transform().affine_inverse()
	var area := (screen_to_canvas * Rect2(rect)).intersection(get_viewport().get_visible_rect())
	if area.has_area():
		safe.offset_left = area.position.x
		safe.offset_top = area.position.y
		safe.offset_right = area.end.x - get_viewport().get_visible_rect().end.x
		safe.offset_bottom = area.end.y - get_viewport().get_visible_rect().end.y
	if vignette.get_parent() != null:
		bleed_full(vignette)
	if is_instance_valid(menu_shade): bleed_full(menu_shade)

func bleed_full(control: Control) -> void:
	# 压暗/暗角要铺满整块屏幕（包括挖孔安全区外），内容本身仍留在 safe 内。
	control.offset_left = -safe.offset_left
	control.offset_top = -safe.offset_top
	control.offset_right = -safe.offset_right
	control.offset_bottom = -safe.offset_bottom

func text_px(base: int) -> int:
	# 手机上的正文略放大一档：520dpi 下 19 逻辑字号只有约 11.5sp。
	return roundi(base * 1.25) if touch_mode and base <= 20 else base

func skin(color: Color, border := 0, edge := BRASS) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = color
	result.border_color = edge
	result.border_width_left = border
	result.content_margin_left = 14
	result.content_margin_right = 14
	result.content_margin_top = 4
	result.content_margin_bottom = 4
	return result

func meter(color: Color, height: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show_percentage = false
	bar.custom_minimum_size.y = height
	for key in ["background","fill"]:
		var style := StyleBoxFlat.new()
		style.bg_color = color if key=="fill" else Color("#1a1b19d9")
		bar.add_theme_stylebox_override(key,style)
	return bar

func caption(value: String, size_px: int, color := PAPER) -> Label:
	var label := Label.new()
	label.text = value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",text_px(size_px))
	label.add_theme_color_override("font_color",color)
	label.add_theme_color_override("font_shadow_color",Color("#10120ff0"))
	label.add_theme_constant_override("shadow_offset_y",1)
	label.add_theme_constant_override("shadow_outline_size",3)
	return label

func decorate_button(button: Button) -> void:
	button.custom_minimum_size.y = 50
	button.add_theme_font_size_override("font_size",text_px(19))
	button.add_theme_color_override("font_color",PAPER)
	button.add_theme_color_override("font_disabled_color",Color("#a4a49a"))
	button.add_theme_stylebox_override("normal",skin(Color("#242723dc"),1,Color("#807d70")))
	button.add_theme_stylebox_override("hover",skin(Color("#49483c"),3))
	button.add_theme_stylebox_override("pressed",skin(Color("#695a43"),4))
	button.add_theme_stylebox_override("disabled",skin(Color("#25262389"),1,Color("#56574e")))
	var focus_style := skin(Color.TRANSPARENT,3)
	focus_style.draw_center = false
	focus_style.border_width_bottom = 1
	button.add_theme_stylebox_override("focus",focus_style)

func show_pockets(state) -> void:
	for i in 2:
		var button:Button=pockets[i]
		button.visible=state.bleed<=0 and i<state.events.pockets.size()
		if button.visible:
			var index:int=state.events.pockets[i]
			button.text=(" " if touch_mode else "%d  "%(i+1))+state.item_title(state.items[index])
		touch.pocket_count=state.events.pockets.size() if state.bleed<=0 else 0

func show_marker(camera:Camera3D) -> void:
	reticle.visible=task_point.is_finite() and not camera.is_position_behind(task_point)
	if not reticle.visible:
		return
	var p:=camera.unproject_position(task_point)-safe.global_position
	reticle.visible=Rect2(Vector2(24,80),safe.size-Vector2(48,214)).has_point(p)
	reticle.position=p-reticle.size*.5

func show_vitals(active: bool, hp: int, infection: int, weapon: String, ammo: int) -> void:
	vitals.visible = active
	vignette.modulate=Color("#741e18e3") if hp<=25 else Color("#431715b4") if hp<=45 or infection>=65 else Color("#101c1a8c")
	if not active:
		return
	vitals.offset_top = -337 if touch_mode else -88
	vitals.offset_bottom = vitals.offset_top + 64
	stats.text = "%s%s\n生命 %d　感染 %d%%" % [weapon, "　× %d"%ammo if ammo>=0 else "", hp, infection]
	var critical := hp<=35 or infection>=70
	stats.modulate = ALERT if critical else Color.WHITE
	life.value = hp
	life.modulate = ALERT if critical else Color.WHITE

func show_prompt(value: String, fraction: float, actionable: bool, verb := "交互") -> void:
	hint.text = value
	prompt.visible = not value.is_empty()
	progress.visible = fraction>=0
	progress.value = maxf(0,fraction)
	if touch.interact_ready!=actionable or touch.interact_caption!=verb:
		touch.interact_caption = verb
		touch.interact_ready = actionable
		touch.queue_redraw()

func set_station(front: bool, muted: bool) -> void:
	if not broadcast and not front: return
	if not broadcast:
		broadcast = Broadcast.new()
		add_child(broadcast)
		move_child(broadcast,0)
	broadcast.tune(front,muted)

func menu(title: String, description: String, cover := false, page := "") -> void:
	menu_page = page
	first_button = null
	map_page=null
	pin_buttons.clear()
	menu_finger = -1
	pressed_button = null
	for item in overlay.get_children():
		overlay.remove_child(item)
		item.queue_free()
	hud.hide()
	touch.controller_enabled = false
	touch.reset_input()
	overlay.show()
	var shade := TextureRect.new()
	menu_shade = shade
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0,.35,.68,1])
	gradient.colors = PackedColorArray([Color("#111410fa"),Color("#151711ee"),Color("#191b1540"),Color("#12141015")]) if cover else PackedColorArray([Color("#101310fa"),Color("#171a16f9"),Color("#1b1d18f2"),Color("#111411e8")])
	if page == "title":
		shade.hide()
	elif page == "dialogue":
		gradient.offsets = PackedFloat32Array([0,.55,.75,1])
		gradient.colors = PackedColorArray([Color("#07101700"),Color("#07101700"),Color("#071017bd"),Color("#060e13fc")])
	elif not page.is_empty():
		gradient.colors = PackedColorArray([Color("#09121afa"),Color("#0e1b21ed"),Color("#121b228c"),Color("#141e2635")]) if cover else PackedColorArray([Color("#0b151ce9"),Color("#121b20cc"),Color("#0c151cf3"),Color("#08151bee")])
	var surface := GradientTexture2D.new()
	surface.gradient = gradient
	surface.width = 1 if page == "dialogue" else 128
	surface.height = 128 if page == "dialogue" else 1
	surface.fill_to = Vector2.DOWN if page == "dialogue" else Vector2.RIGHT
	shade.texture = surface
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bleed_full(shade)

	header = VBoxContainer.new()
	overlay.add_child(header)
	header.anchor_left = .065
	header.anchor_right = .42
	header.anchor_top = .095 if cover else .15
	header.add_theme_constant_override("separation",8)
	if page == "title":
		broadcast.masthead(self,title,description)
	elif page == "dialogue":
		# 舞台仍在：字幕靠下，换行向上长；播放键单独留出整块触控区。
		header.anchor_right = .732
		header.anchor_top = .926
		header.anchor_bottom = .926
		header.grow_vertical = Control.GROW_DIRECTION_BEGIN
		header.add_child(caption(title+"    /    "+menu_context,17,Color("#ffbf78")))
		var line := caption(description,20 if touch_mode else 22,Color("#fffae9"))
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		header.add_child(line)
	else:
		menu_heading(title,description,cover)

	scroll = ScrollContainer.new()
	overlay.add_child(scroll)
	scroll.anchor_left = .065 if cover else .475
	scroll.anchor_right = .415 if cover else .93
	scroll.anchor_top = (.54 if touch_mode else .50) if cover else .115
	scroll.anchor_bottom = .96 if cover else .915
	if page == "title":
		scroll.anchor_right = .408
		scroll.anchor_top = .52
	elif page == "dialogue":
		scroll.anchor_left = .761
		scroll.anchor_right = .945
		scroll.anchor_top = .775 if touch_mode else .841
		scroll.anchor_bottom = .978
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",8 if page == "title" else 6)
	scroll.add_child(body)
	if touch_mode:
		header.item_rect_changed.connect(fit_scroll.bind(cover))
		body.minimum_size_changed.connect(fit_scroll.bind(cover))
		# 等本页选项全部创建完；背包卡片等会在 option() 之后指定自己的最小高度。
		fit_menu.call_deferred()

func menu_heading(title: String, description: String, cover: bool) -> void:
	var label := menu_context if not menu_context.is_empty() else ("城 南 电 台　 /　值 守 频 段" if cover else "城 南 电 台　 /　第 %02d 班"%watch_number)
	header.add_child(caption(label,15,BRASS))
	var dial := Control.new()
	dial.custom_minimum_size.y = 21
	header.add_child(dial)
	dial.draw.connect(func():
		var width := minf(272,dial.size.x)
		dial.draw_line(Vector2(0,17),Vector2(width,17),Color("#7b7765"),1)
		for i in 37:
			var x := width*i/36.0
			dial.draw_line(Vector2(x,5 if i%6==0 else 12),Vector2(x,16),Color("#aaa592"),1)
		var needle := width*(.23+.2*posmod(watch_number-1,4))
		dial.draw_rect(Rect2(needle,1,3,19),BRASS))
	var heading := caption(title,56 if cover and not menu_page.is_empty() else 76 if cover else 47)
	heading.add_theme_font_override("font",serif)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(heading)
	var sub := caption(description,19,ASH)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(sub)

func fit_menu() -> void:
	if not touch_mode or not is_instance_valid(body): return
	var scale := get_viewport().get_screen_transform().y.length()
	if scale <= 0: return
	var target := ceilf(MENU_TARGET_DP * screen_dpi / 160.0 / scale)
	# 极小窗口（包括 64×64 的无头视口）即使一个按钮也可能超出字幕栏。
	# 此处只有一句对应一个动作，按栏宽与可用高度约束，不让按钮中心落在裁切区外。
	if menu_page == "dialogue":
		target = minf(target, floorf(minf(overlay.size.y*.27, overlay.size.x*.18)))
	for button: Button in body.find_children("*", "Button", true, false):
		if not button.has_meta("base_height"):
			button.set_meta("base_height", button.custom_minimum_size.y)
		button.custom_minimum_size.y = maxf(button.get_meta("base_height"), target)

func fit_scroll(cover: bool) -> void:
	var height := (scroll.anchor_bottom - scroll.anchor_top) * overlay.size.y
	var wanted := height
	if cover:
		# 封面优先完整露出三项；长菜单仍可滚动，副标题换行时让出空间。
		var room := scroll.anchor_bottom * overlay.size.y - header.position.y - header.size.y - 12
		wanted = minf(room, maxf(height, body.get_combined_minimum_size().y + 1))
	elif menu_page == "dialogue":
		wanted = maxf(height, body.get_combined_minimum_size().y + 1)
	# scroll_vertical 按整像素滚动，避免末项下沿在滚到底时仍被裁掉。
	scroll.offset_top = height - floorf(wanted)

func manifest(names: Array, bag: Array, stock: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",22)
	grid.add_theme_constant_override("v_separation",3)
	header.add_child(grid)
	for column in ["物资","随身","据点"]:
		grid.add_child(caption(column,16,BRASS))
	for i in names.size():
		grid.add_child(caption(names[i],18))
		for amount in [bag[i],stock[i]]:
			var number := caption(str(amount),18,ASH if int(amount)==0 else PAPER)
			number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			grid.add_child(number)

func section(value: String) -> void:
	var row := HBoxContainer.new()
	body.add_child(row)
	row.add_child(caption(value,16,BRASS))
	var rule := HSeparator.new()
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(rule)

func paragraph(value: String) -> void:
	if value.is_empty():
		return
	var label := caption(value,18,ASH)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(label)

func option(id: String, value: String, disabled := false, container: Container=null) -> Button:
	var button := Button.new()
	button.set_meta("choice",id)
	button.text = value
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	decorate_button(button)
	button.disabled = disabled
	if menu_page in ["title","story","difficulty","confirm","dialogue","chapter","ending","endless","endless_confirm"] and broadcast:
		broadcast.plate(button, id != "quit" and not disabled and first_button == null)
	button.pressed.connect(func(): choice.emit(id))
	(container if container else body).add_child(button)
	if not disabled and first_button==null:
		first_button = button
		if not touch_mode:
			button.grab_focus()
	return button

func map_display(game) -> void:
	header.hide()
	map_page=Chart.new()
	map_page.clip_contents=true
	map_page.atlas=game.atlas
	map_page.floor_id=game.map_floor
	map_page.hero=game.survivor.position
	map_page.heading=game.survivor.yaw.rotation.y
	map_page.marks=game.state.events.chalk
	map_page.now=game.state.played
	overlay.add_child(map_page)
	map_page.anchor_left=.045
	map_page.anchor_right=.445
	map_page.anchor_top=.095
	map_page.anchor_bottom=.895
	map_page.mouse_filter=Control.MOUSE_FILTER_IGNORE

func field() -> void:
	menu_finger=-1
	pressed_button=null
	overlay.hide()
	hud.show()
	touch.controller_enabled = true
	touch.visible = touch_mode

func button_at(at: Vector2) -> Button:
	if not overlay.visible:
		for button in pockets:
			if button.visible and button.get_global_rect().has_point(at):
				return button
		if inventory_button.get_global_rect().has_point(at):
			return inventory_button
		return null
	if is_instance_valid(map_page) and map_page.get_global_rect().has_point(at):
		for i in mini(pin_buttons.size(),map_page.choices.size()):
			if at.distance_to(map_page.global_position+map_page.choices[i])<26:
				return pin_buttons[i]
	if not is_instance_valid(scroll) or not scroll.get_global_rect().has_point(at):
		return null
	for widget in body.find_children("*","Button",true,false):
		if widget.is_visible_in_tree() and not widget.disabled and widget.get_global_rect().has_point(at):
			return widget
	return null

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and overlay.visible and is_instance_valid(map_page) and map_page.get_global_rect().has_point(event.position):
		var pin:=button_at(event.position)
		if is_instance_valid(pin):
			get_viewport().set_input_as_handled()
			pin.pressed.emit()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if menu_finger!=-1:
				return
			var button := button_at(event.position)
			if button==null and not overlay.visible:
				return
			menu_finger=event.index
			pressed_button=button
			if is_instance_valid(button):
				button.modulate = Color("#f5d095")
			press_at=event.position
			dragged=false
			scroll_at=scroll.scroll_vertical if overlay.visible else 0
			get_viewport().set_input_as_handled()
		elif event.index==menu_finger:
			var button := pressed_button
			if is_instance_valid(button):
				button.modulate = Color.WHITE
			menu_finger=-1
			pressed_button=null
			get_viewport().set_input_as_handled()
			if not dragged and not event.canceled and is_instance_valid(button) and button_at(event.position)==button:
				button.pressed.emit()
	elif event is InputEventScreenDrag and event.index==menu_finger:
		var offset: Vector2=event.position-press_at
		dragged=dragged or offset.length()>12
		if dragged and is_instance_valid(pressed_button):
			pressed_button.modulate = Color.WHITE
		if dragged and overlay.visible:
			scroll.scroll_vertical=scroll_at-roundi(offset.y)
		get_viewport().set_input_as_handled()
