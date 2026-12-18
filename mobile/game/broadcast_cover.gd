extends Control
## 全出血的城南远景。字牌、按键交由 FieldUI 的安全区与输入处理。

const CITY := preload("res://assets/airwaves/blackout.jpg")
const RELAY := preload("res://assets/airwaves/relay.png")
const BRUSH := preload("res://assets/airwaves/title.png")
const TAPE := preload("res://assets/airwaves/tape.png")
const IRON := preload("res://assets/airwaves/metal.png")
const PAPER := preload("res://assets/airwaves/paper.png")
const STATIC := preload("res://assets/airwaves/carrier.wav")
const EMBER := Color("#fe873e")
var seconds := 0.0
var carrier := AudioStreamPlayer.new()
var fade: Tween
var on_air := false
var suspended := false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	carrier.stream = STATIC
	if AudioServer.get_bus_index(&"Airwaves") == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count-1, &"Airwaves")
	carrier.bus = &"Airwaves"
	carrier.finished.connect(_repeat)
	add_child(carrier)
	hide()
	set_process(false)

func _repeat() -> void:
	if on_air and not suspended: carrier.play()

func suspend(value: bool) -> void:
	suspended = value
	set_process(visible and not suspended)
	if value:
		if fade: fade.kill()
		carrier.stop()
	elif on_air:
		on_air = false
		tune(visible,false)

func tune(active: bool, muted: bool) -> void:
	visible = active
	set_process(active and not suspended)
	var wanted := active and not muted and DisplayServer.get_name() != "headless"
	if wanted == on_air and not muted: return
	on_air = wanted
	if fade: fade.kill()
	if muted or suspended:
		carrier.stop()
		return
	fade = create_tween()
	if wanted:
		if not carrier.playing:
			carrier.volume_db = -60
			carrier.play()
		fade.tween_property(carrier, "volume_db", -11.0, .65)
	else:
		fade.tween_property(carrier, "volume_db", -60.0, .52)
		fade.tween_callback(carrier.stop)

func _process(delta: float) -> void:
	seconds = fmod(seconds + delta, 240.0)
	queue_redraw()

func city_rect() -> Rect2:
	# 长屏裁地面多于天空；4:3 裁去左侧建筑，保留右侧铁塔和道路。
	var plate := CITY.get_size()
	var scale_px := maxf(size.x/plate.x, size.y/plate.y) * 1.014
	var extent := plate * scale_px
	var slack := size - extent
	return Rect2(slack * Vector2(.79 + .009*sin(seconds*.31), .112), extent)

func _draw() -> void:
	var frame := city_rect()
	var px := frame.size.x / 1600.0
	draw_texture_rect(CITY, frame, false)
	var offset := Vector2(600 + 4.8*sin(seconds*.24), 0)
	draw_texture_rect(RELAY, Rect2(frame.position + px*offset, RELAY.get_size()*px), false)
	var lamp := frame.position + Vector2(1094, 67)*px
	var pulse := .2 + .8*pow(.5+.5*cos(seconds*2.8), 7)
	draw_circle(lamp, 12*px, Color(1,.15,.02,.17*pulse), true,-1,true)
	draw_circle(lamp, 4.2*px, Color(1,.25,.04,.68*pulse), true,-1,true)
	draw_circle(lamp, 1.8*px, Color(1,.83,.52,pulse), true,-1,true)
	# 余火向上飘过街口。避开标题与阅读区，避免整屏噪点。
	for i in 38:
		var u := fposmod(i*.381966 + seconds*(.043+.007*(i%7)), 1.0)
		var x := .43 + .55*fposmod(.61803*i+.2, 1.0) + u*.054 + .008*sin(11*u+i)
		var p := size*Vector2(x, 1.07-u*(.29+.061*(i%8)))
		var tint := Color(EMBER, (.28+.13*(i%5))*sin(PI*u))
		draw_line(p,p+Vector2(.6+(i%3),-1.6-(i%5))*px,tint,(1+i%2)*px,true)

func masthead(ui, heading: String, prompt: String) -> void:
	var stack: VBoxContainer = ui.header
	stack.anchor_top = .082
	stack.anchor_right = .408
	var mark := TextureRect.new()
	mark.name = "Brush"
	mark.accessibility_name = heading
	mark.texture = BRUSH
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mark.custom_minimum_size.y = 146
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(mark)
	var strip := TextureRect.new()
	strip.texture = TAPE
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.custom_minimum_size = Vector2(228,42)
	strip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(strip)
	strip.rotation_degrees = -1.2
	var sign := Label.new()
	strip.add_child(sign)
	sign.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sign.text = "城  南  电  台"
	sign.add_theme_font_override("font",ui.serif)
	sign.add_theme_font_size_override("font_size",24)
	sign.add_theme_color_override("font_color",Color("#181a18"))
	sign.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sign.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var callout: Label = ui.caption(prompt,18,Color("#f1ddbc"))
	callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	callout.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(callout)

func plate(button: Button, primary: bool) -> void:
	var dark := Color("#171e21")
	for state: String in ["normal","hover","pressed","disabled","hover_pressed"]:
		var lit := state in ["hover","pressed","hover_pressed"]
		var paper := primary or lit
		var style := StyleBoxTexture.new()
		style.texture = PAPER if paper else IRON
		style.set_texture_margin_all(16)
		style.content_margin_left = 42
		style.content_margin_right = 26
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		if lit: style.modulate_color = Color("#ffbe8c") if state == "hover" else Color("#ffa16f")
		button.add_theme_stylebox_override(state,style)
		var key := "font_color" if state == "normal" else "font_"+state+"_color"
		button.add_theme_color_override(key,dark if paper else Color("#b1bbb5") if state == "disabled" else Color("#ebe5d5"))
	button.add_theme_color_override("font_focus_color",dark if primary else Color("#fff5dc"))
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = EMBER
	focus.border_width_left = 5
	focus.border_width_bottom = 2
	button.add_theme_stylebox_override("focus",focus)
