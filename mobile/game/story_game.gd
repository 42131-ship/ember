extends Node3D

const Story = preload("res://game/story_script.gd")
const Checkpoint = preload("res://game/story_checkpoint.gd")
const World = preload("res://game/story_world.gd")
const Actor = preload("res://game/survivor.gd")
const Pose = preload("res://game/actor_pose.gd")
const Enemy = preload("res://game/district_enemy.gd")
const Interface = preload("res://game/field_ui.gd")
const Sound = preload("res://game/field_audio.gd")
const Insert = preload("res://game/story_inserts.gd")
const Modes = preload("res://game/mode_switch.gd")
const DistrictState = preload("res://game/campaign_state.gd")
const SEARCH_SECONDS := 1.55

var world := World.new()
var survivor := Actor.new()
var figure := Pose.new()
var ui := Interface.new()
var audio := Sound.new()
var cover := Camera3D.new()
var insert := Insert.new()
var next_noise := 0.0
var sound_source := Vector3.ZERO
var sound_word := ""
var sound_rank := 0
var save_path := "user://ember_story_1.cfg"
var endless_path := DistrictState.ENDLESS_PATH
var mode_data := {}
var endless_slot: DistrictState
var step := 0
var difficulty := 1
var page := "title"
var has_save := false
var playing := false
var history: Array[Dictionary] = []
var lines: Array = []
var line_index := 0
var chapter_shown := -1
var pending_interact := false
var enemies: Array[Enemy] = []
var attack_delay := 0.0
var notice_time := 0.0
var update_wait := 0.0
var step_sound := 0.0
var search_left := 0.0:
	set(remaining):
		var was_quiet := quiet
		search_left = maxf(0.0, remaining)
		if was_quiet != quiet:
			survivor.focusing = quiet
			figure.low = quiet
			update_wait = 0.0
var quiet: bool:
	get: return search_left > 0.0
var pushing := false
var health := 100
var checkpoint_data := {}
var save_notice := ""
var save_pending := false
var guide_direction := Vector3.ZERO
var actionable := false

func _ready() -> void:
	save_path = mode_data.get("story_path",save_path)
	endless_path = mode_data.get("endless_path",endless_path)
	add_child(world)
	survivor.position = World.START
	survivor.real_model = true
	survivor.street_pace = true
	add_child(survivor)
	survivor.model.add_child(figure)
	figure.dress("rider")
	figure.fade_near_camera()
	add_child(audio)
	add_child(ui)
	ui.choice.connect(choose)
	ui.touch.acted.connect(touch_action)
	ui.touch.looked.connect(survivor.look)
	ui.touch.simple = true
	ui.inventory_button.text = "暂停"
	ui.rings.hide()
	ui.crosshair.hide()
	cover.position = Vector3(8.7,2.36,37.1)
	cover.fov = 53
	add_child(cover)
	add_child(insert)
	cover.look_at(Vector3(16.4,1.64,33.4))
	load_checkpoint()
	audio.muted = mode_data.get("muted",checkpoint_data.get("mute",false))
	ui.touch_mode = mode_data.get("touch",ui.touch_mode)
	show_title()
	if mode_data.get("recover",false): show_endless()
	mode_data.clear()

func heading(turn: float) -> void:
	survivor.yaw.rotation.y = turn
	survivor.model.rotation.y = turn

func face(to: Vector3) -> void:
	var direction := to - survivor.position
	if Vector2(direction.x, direction.z).length_squared() > .02:
		heading(atan2(-direction.x, -direction.z))

func show_title() -> void:
	endless_slot = null
	playing = false
	search_left = 0.0
	notice_time = 0.0
	survivor.hide()
	cover.make_current()
	world.apply_step(0, World.CHAIR_OUTSIDE, 0.0)
	clear_enemies()
	audio.stop_all()
	open_menu("title", "余烬", "城南呼叫。听见了，就敲两下。", true, "城南电台")
	ui.option("story", "剧情模式")
	ui.option("endless", "无尽模式")
	ui.option("quit", "退出")

func show_endless() -> void:
	endless_slot = DistrictState.new()
	endless_slot.endless = true
	endless_slot.save_path = endless_path
	var found := endless_slot.restore()
	var copy := "油站里有五个人，只有四份口粮。\n第一通求救来自梧桐里。要派谁去？"
	if found:
		var slot := endless_slot
		copy = "第 %d 天　·　%s\n在队 %d 人　/　存粮 %d 份" % [slot.watch+1, "仍在值守" if slot.ending.is_empty() else slot.ending, slot.living()-slot.events.city.breaks.size(), slot.stock[0]]
	if not endless_slot.slot_notice.is_empty(): copy += "\n" + endless_slot.slot_notice
	if save_pending: copy = "剧情进度尚未写入。回剧情再试一次，存好后再切换。"
	open_menu("endless","无尽模式",copy,false,"完全爆发后　/　独立存档")
	if found: ui.option("endless_resume","继续值守" if endless_slot.ending.is_empty() else "回看最后的记录",save_pending)
	ui.option("endless_new","从第一天开始" if found else "接起第一通呼救",save_pending)
	ui.option("title","返回标题")

func leave_for_district(fresh: bool) -> void:
	if save_pending or not endless_slot or has_meta("changing_mode"): return
	Modes.open(self,Modes.DISTRICT,{"story_path":save_path,"endless_path":endless_path,
		"fresh":fresh,"muted":audio.muted,"touch":ui.touch_mode})

func open_menu(id: String, title: String, copy: String, cover_layout := false, context := "") -> void:
	page = id
	pending_interact = false
	survivor.active = false
	survivor.velocity = Vector3.ZERO
	survivor.set_physics_process(false)
	for enemy in enemies:
		enemy.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ui.menu_context = context
	var front := id in ["title", "story", "confirm", "difficulty", "endless", "endless_confirm"]
	set_front(front)
	ui.menu(title, copy, cover_layout, id)

func set_front(front: bool) -> void:
	# 封面是分层插画；别让看不见的街区和全屏调色还在耗费 GPU。
	world.visible = not front
	world.district.grade_layer.visible = not front
	ui.set_station(front, audio.muted)

func choose(id: String) -> void:
	if has_meta("changing_mode"): return
	match id:
		"endless":
			if page in ["title","endless_confirm"]: show_endless()
		"endless_new":
			if page != "endless" or save_pending: return
			if FileAccess.file_exists(endless_path) or FileAccess.file_exists(endless_path+".bak"):
				open_menu("endless_confirm","重新接班？","新局会替换无尽模式的进度。\n剧情存档仍会保留。",false,"完全爆发后　/　无尽模式")
				ui.option("endless","保留进度，返回")
				ui.option("endless_replace","开始新局")
			else: leave_for_district(true)
		"endless_replace":
			if page == "endless_confirm": leave_for_district(true)
		"endless_resume":
			if page == "endless" and endless_slot and endless_slot.events.has("city"): leave_for_district(false)
		"story":
			if page != "title": return
			var description := save_notice if not save_notice.is_empty() else "梧桐里三号楼二〇二。那扇门，今早有人敲了两次。"
			open_menu("story", "剧情模式", description, false, "余烬 · 城南电台")
			if has_save:
				var stored_step := int(checkpoint_data.step)
				ui.option("continue", "继续　·　" + Story.TITLES[Story.chapter(stored_step)] if stored_step < Story.STEPS.size() else "重听最后的通话")
			ui.option("new", "从第一章开始")
			ui.option("title", "返回")
		"new":
			if has_save:
				open_menu("confirm", "重新开始？", "开始新故事会替换当前剧情存档。", false, "剧情模式")
				ui.option("title", "保留进度，返回")
				ui.option("difficulty", "选择难度")
			else:
				show_difficulties()
		"difficulty":
			show_difficulties()
		"easy", "standard", "survival":
			if page != "difficulty": return
			difficulty = ["easy","standard","survival"].find(id)
			start_story()
		"continue":
			if page != "story" or not has_save: return
			restore_checkpoint()
		"chapter":
			if page == "chapter":
				begin_field()
		"next_line":
			if page != "dialogue": return
			line_index += 1
			if line_index < lines.size():
				show_line()
			elif step == Story.STEPS.size():
				show_ending()
			else:
				finish_step()
		"pause":
			if page == "field":
				pause()
		"resume":
			if page == "pause":
				begin_field()
		"retry":
			restore_checkpoint()
		"transcript":
			if page == "pause":
				show_transcript()
		"back_pause":
			if page == "transcript":
				pause()
		"title":
			show_title()
		"sound":
			if page == "pause":
				audio.muted = not audio.muted
				if audio.muted: audio.stop_all()
				pause()
		"view":
			if page == "pause":
				survivor.close_view = not survivor.close_view
				pause()
		"quit":
			get_tree().quit()

func show_difficulties() -> void:
	open_menu("difficulty", "选择难度", "五章按同一顺序推进。\n难度影响敌人察觉范围和受伤后的容错。", false, "剧情模式")
	ui.option("standard", "标准　·　敌人会对脚步作出反应")
	ui.option("easy", "叙事　·　更宽松的察觉距离与容错")
	ui.option("survival", "求生　·　更容易被发现，受伤更重")
	ui.option("title", "返回标题")

func pause() -> void:
	var description: String = Story.STEPS[step][2]
	if save_pending: description += "\n" + save_notice
	open_menu("pause", "暂停", description, false, chapter_context())
	ui.option("resume", "继续")
	ui.option("transcript", "回看已经发生的事")
	ui.option("sound", "声音　·　" + ("关" if audio.muted else "开"))
	ui.option("view", "越肩镜头　·　" + ("近景" if survivor.close_view else "宽景"))
	ui.option("retry", "回到当前检查点")
	ui.option("title", "返回标题")

func show_transcript() -> void:
	open_menu("transcript", "一路上", "最近听见的话和看见的事。", false, chapter_context())
	ui.option("back_pause", "返回暂停")
	for index in range(history.size()-1,-1,-1):
		var entry := history[index]
		ui.section(str(entry.place))
		ui.paragraph(str(entry.line).replace("｜","　"))

func start_story() -> void:
	step = 0
	health = 100
	chapter_shown = -1
	history.clear()
	pushing = false
	playing = true
	survivor.position = World.START
	survivor.show()
	face(World.SEATS[0])
	survivor.pitch.rotation.x = -.115
	survivor.camera.make_current()
	apply_checkpoint()
	enter_step()

func chapter_context() -> String:
	return "第%s章　/　%s" % [["一","二","三","四","五"][Story.chapter(step)],Story.TIME[Story.chapter(step)]]

func enter_step(replay := false) -> void:
	set_front(false)
	if step < Story.STEPS.size():
		if insert.current: survivor.camera.make_current()
		figure.show()
	clear_noise()
	search_left = 0.0
	if step >= Story.STEPS.size():
		world.apply_step(step, World.CHAIR_STOP, PI)
		if replay:
			# 已通关时保留篇末步号，不走记录对白和提交检查点的路径。
			refresh_weather()
			audio.play_at("radio", World.District.Refuge.RADIO, .69)
			lines = Story.STEPS[-1][4]
			line_index = 0
			show_line()
		else:
			show_ending()
		return
	playing = true
	var chapter := Story.chapter(step)
	var chair_heading := PI if step >= 26 else 0.0
	world.apply_step(step, World.CHAIR_STOP if step >= 26 else World.CHAIR_OUTSIDE, chair_heading)
	# 旧预览版从脚托前就能接手。保留原存档和站位，引导到把手再推。
	pushing = step == 25 and at_handles()
	if pushing: survivor.model.rotation.y = chair_heading
	clear_enemies()
	attack_delay = 0.8
	if step in [7,8,9]:
		var hunter_at: Vector3 = Vector3(-12.75,.08,24.5) if step == 7 else Vector3(12.77,.08,31.7) if step == 8 else Vector3(22.17,.08,28.9)
		add_enemy("street", hunter_at, 1 if difficulty == 2 else 0)
	elif step in [14,15]:
		add_enemy("warehouse",Vector3(-18.27,.08,11.91),0)
	elif step == 18:
		add_enemy("gate",Vector3(23.77,.08,16.57),0)
	survivor.urgent = step in [7,8,9]
	if chapter_shown != chapter:
		chapter_shown = chapter
		refresh_weather(chapter)
		open_menu("chapter",Story.TITLES[chapter],chapter_lead(chapter),true,chapter_context())
		ui.option("chapter", "走下去")
	else:
		begin_field()
	on_step_sound()

func chapter_lead(chapter: int) -> String:
	return [
		"老城早点刚开门。梁野接了今天的第一单。",
		"梁野调转了车头。百货门口，先有人喊了一声。",
		"窗缝里的日光移过一整块轮胎。外面终于静下来。",
		"门下伸出一张挂号纸。背面有一行字。",
		"梁野沿着挂号纸背面的路线回到了油站。"][chapter]

func begin_field() -> void:
	set_front(false)
	figure.show()
	page = "field"
	survivor.active = true
	survivor.set_physics_process(true)
	survivor.mobile_motion = Vector2.ZERO
	ui.field()
	ui.touch.simple = true
	survivor.camera.make_current()
	for enemy in enemies:
		enemy.set_physics_process(true)
	if not ui.touch_mode and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	update_wait = 0.0
	update_hud()
	refresh_weather()
	if notice_time <= 0.0:
		hint("")
	if step == 0 and history.is_empty():
		hint("左侧推摇杆移动，右侧滑动转头。" if ui.touch_mode else "WASD 移动，鼠标转头，靠近后按 E。",5.5)
	if save_pending: hint(save_notice, 5.5)

func show_ending() -> void:
	var description := "油站回了第一通呼叫。\n尚未接应　梧桐里三号楼二〇二"
	if save_pending: description += "\n" + save_notice
	open_menu("ending","有个人会应",description,true,"第五章完　/　城南电台")
	ui.option("title","返回标题")

func touch_action(action: StringName) -> void:
	if page == "field" and action == &"interact":
		pending_interact = true

func _unhandled_input(event: InputEvent) -> void:
	if page != "field": return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_E: pending_interact = true
			KEY_F2:
				ui.touch_mode = not ui.touch_mode
				ui.touch.visible = ui.touch_mode
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if ui.touch_mode else Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		survivor.look(event.relative)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_TAB]:
		back()
		get_viewport().set_input_as_handled()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		back()
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready():
		if page == "field": pause()
		audio.stop_all()
		if ui.broadcast: ui.broadcast.suspend(true)
	if what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready() and ui.broadcast:
		ui.broadcast.suspend(false)

func back() -> void:
	if has_meta("changing_mode"): return
	match page:
		"endless_confirm": show_endless()
		"field": pause()
		"pause": begin_field()
		"transcript": pause()
		"title": get_tree().quit()
		"dialogue":
			if step == Story.STEPS.size(): show_ending()
		_: show_title()

func add_enemy(id: String, at: Vector3, kind: int) -> void:
	var enemy := Enemy.new()
	enemy.kind = kind
	enemy.simple_mesh = false
	enemy.character_seed = hash(id)
	enemy.position = at
	enemy.target = survivor
	enemy.district = world.district
	enemy.struck.connect(take_hit)
	enemy.sounded.connect(enemy_noise)
	add_child(enemy)
	enemy.perception *= [.68,1.0,1.24][difficulty]
	enemy.hearing *= [.65,1.0,1.25][difficulty]
	if step in [14,15,18]:
		enemy.pause_time = 10.0
	enemies.append(enemy)

func clear_noise() -> void:
	next_noise = 0.0
	sound_rank = 0
	ui.noise.hide()

func enemy_noise(at: Vector3, kind: String) -> void:
	if page != "field" or kind not in ["drag","scream","windup","rush"]: return
	var rank := 1 if kind == "drag" else 2 if kind == "scream" else 3
	var gap := at.distance_to(survivor.position)
	if gap > (10.5 if rank == 1 else 17.0): return
	var blocked := not world.district.clear_line(survivor.position, at, 1.17)
	if blocked and gap > 6.0 and rank == 1: return
	audio.play_at(kind, at, .30 if blocked else .52 if rank == 1 else .82)
	if next_noise > 0.0 and sound_rank > rank: return
	sound_source = at
	sound_rank = rank
	sound_word = {"drag":"拖步声", "scream":"嘶叫声", "windup":"扑过来了", "rush":"脚步突然加快"}[kind]
	if blocked: sound_word = "隔墙的" + sound_word
	next_noise = 1.36 if rank < 3 else .92
	update_noise(0.0)

func update_noise(delta: float) -> void:
	if next_noise <= 0.0: return
	next_noise -= delta
	if next_noise <= 0.0:
		clear_noise()
		return
	# 相对玩家当前的面向计算，转头时提示跟着换边。只传声源方向，不透视轮廓。
	var local := survivor.yaw.global_basis.inverse() * (sound_source - survivor.position)
	var side := ("右侧" if local.x > 0 else "左侧") if absf(local.x) > absf(local.z) else ("身后" if local.z > 0 else "前方")
	ui.noise.text = side + "　·　" + sound_word
	ui.noise.show()

func clear_enemies() -> void:
	for enemy in enemies:
		enemy.active = false
		enemy.set_physics_process(false)
		remove_child(enemy)
		enemy.queue_free()
	enemies.clear()

func take_hit(damage: int, _strain: int) -> void:
	if page != "field" or attack_delay > 0.0: return
	attack_delay = 1.18
	health = maxi(0, health - roundi(damage * [.67,1.0,1.48][difficulty]))
	if health == 0:
		search_left = 0.0
		open_menu("fallen","没能脱身","从上一个检查点接着走。",false,chapter_context())
		ui.option("retry","重试")
		ui.option("title","返回标题")
	else:
		figure.play_action("hit",.32)
		hint("梁野被擦伤了。拉开距离。",3.0)

func on_step_sound() -> void:
	match step:
		5:
			audio.play_at("radio",survivor.position,.88)
			hint("裤袋里的电话震起来了。",4.0)
		14:
			audio.play_at("drag",Vector3(-18.27,0,11.91),1.0)
		17:
			audio.play_at("knock",World.CLINIC,.59)
		23:
			audio.play_at("latch",World.BAY_DOOR,.85)
			hint("铁门上响了一声。",4.0)
		26:
			audio.play_at("radio",World.District.Refuge.RADIO,.64)

func hint(words: String, duration := 0.0) -> void:
	ui.message.text = words
	notice_time = duration

func _physics_process(delta: float) -> void:
	if page != "field": return
	update_noise(delta)
	var moving_chair := step == 25 and pushing
	survivor.sheltered = world.district.quarter.inside(survivor.position) and not survivor.urgent
	var movement := ui.touch.motion
	if moving_chair:
		# 推轮椅时放慢步速。
		movement *= .73
	survivor.mobile_motion = movement
	attack_delay = maxf(0,attack_delay-delta)
	if pending_interact:
		pending_interact = false
		if update_hud(): interact()
		if page != "field": return
	if quiet:
		if survivor.position.distance_to(World.SEATS[step]) > 2.25:
			search_left = 0.0
			hint("先停手。罐头还在原处。",2.7)
		else:
			search_left -= delta
			if not quiet:
				take_can()
				return
	var displacement := survivor.get_real_velocity()
	var speed := Vector2(displacement.x,displacement.z).length()
	figure.cautious = survivor.crouching
	figure.advance(speed*delta,delta,quiet)
	for person in [world.fang,world.guard]:
		if person.visible:person.advance(0,delta)
	var nurse_before := world.nurse.position
	if step == 25 and pushing:
		update_chair(delta)
		if pushing: follow_chair(delta)
	if world.nurse.visible:
		world.nurse.advance(world.nurse.position.distance_to(nurse_before),delta)
	step_sound -= delta
	if speed > .37 and step_sound <= 0.0:
		step_sound = .62 if speed<1.7 else .36
		audio.play_at("step",survivor.position,.38 if speed<1.7 else .58)
		var reach: float = (1.6 if speed<1.7 else 4.0) * [.73,1.0,1.29][difficulty]
		for enemy in enemies:
			if world.district.clear_line(survivor.position,enemy.position,.58):
				enemy.hear(survivor.position,reach)
	if notice_time > 0:
		notice_time -= delta
		if notice_time <= 0: hint("")
	update_wait -= delta
	if update_wait <= 0:
		update_wait = .115
		update_hud()
		refresh_weather()

func take_can() -> void:
	var basket := world.evidence.basket.global_position
	audio.play_at("tins",basket,.56)
	var heard := false
	for enemy in enemies:
		if enemy.observed or enemy.windup > 0: continue
		enemy.hear(basket, 5.5 * enemy.hearing)
		if enemy.mode != "循声" or not enemy.last_known.is_equal_approx(basket): continue
		var turn := enemy.position - basket
		enemy.rotation.y = atan2(turn.x,turn.z)
		enemy.velocity = Vector3.ZERO
		heard = true
	read_lines(["铁罐刮过地砖。那双脚停了一下，转向翻倒的塑料筐。梁野把罐头揣进怀里。" if heard else "铁罐刮过地砖。梁野用掌心按住罐底，等响声散了，才把它揣进怀里。"])

func _process(_delta: float) -> void:
	if page == "field":
		ui.show_marker(survivor.camera)

func refresh_weather(force_chapter := -1) -> void:
	var chapter := Story.chapter(step) if force_chapter < 0 else force_chapter
	var look: float = [.06,.17,.36,.52,.62][chapter]
	var at := survivor.position if playing else cover.position
	var inside := world.district.quarter.inside(at)
	world.district.weather.update_weather(206,1,look,at,inside)
	world.district.weather.rain = 0.0
	world.district.weather.drops.hide()
	world.district.weather.drops.emitting = false
	world.district.weather.haze = .09 if chapter == 0 else .16 if chapter < 4 else .30
	world.district.set_time(look)
	world.district.refuge.lamp.light_energy = 2.75 if chapter == 4 else .17
	world.district.update_visibility(at)

func at_handles() -> bool:
	var local := (survivor.position-world.chair.position).rotated(Vector3.UP,-world.chair.rotation.y)
	return absf(local.x) <= .29 and local.z >= .69 and local.z <= 1.14 and absf(local.y)<.5

func approach_handles() -> Vector3:
	var here := survivor.position
	var chair := world.chair.position
	var facing := Basis(Vector3.UP,world.chair.rotation.y)
	var local := facing.inverse()*(here-chair)
	var handles := chair + facing.z*World.GRIP
	# 从机修间出门先走完门洞，再绕过脚托和车轮。离车较远仍走街区寻路。
	if chair.is_equal_approx(World.CHAIR_OUTSIDE) and here.z < World.BAY_DOOR.z+.40:
		return way_to(World.BAY_DOOR + Vector3.BACK*.50)
	if local.length() > 2.3: return way_to(handles)
	if local.z < .74:
		var side := -1.0 if local.x < -.58 else 1.0
		var end := .96 if absf(local.x)>.78 or local.z>0 else -1.12
		return chair + facing*Vector3(side*.99,0,end)
	return handles

func follow_chair(delta: float) -> void:
	var start := world.nurse.position
	var gap := survivor.position-start
	gap.y = 0
	if gap.length_squared() < .001: return
	# 苏晚跟随推车人而非把手；过窄门时沿门心排成一列。
	var stride := gap.normalized()*(gap.length()-.94)
	var next := start + stride.limit_length(2.25*delta)
	if absf(start.x-World.BAY_DOOR.x)<.65 and absf(start.z-World.BAY_DOOR.z)<.53:
		next.x = move_toward(start.x,World.BAY_DOOR.x,delta*1.6)
	var from := Transform3D(Basis.IDENTITY,start+Vector3.UP*.16)
	if survivor.test_move(from,next-start): return
	var yaw := rotate_toward(world.nurse.rotation.y,atan2(-gap.x,-gap.z),delta*5.0)
	world.set_nurse(next,yaw)

func update_chair(delta: float) -> void:
	var here := world.chair.position
	var yaw := world.chair.rotation.y
	var movement := survivor.get_real_velocity()
	movement.y = 0
	# 倒退时把手仍朝人，避免车身原地翻转穿过推车人。
	if movement.length_squared()>.01:
		var desired := atan2(-movement.x,-movement.z)
		if absf(angle_difference(yaw,desired)) > 2.4: desired += PI
		yaw = rotate_toward(yaw,desired,delta*2.65)
	var target := survivor.position - Basis(Vector3.UP,yaw).z*World.GRIP
	target.y = here.y
	# 外门净宽仅 .92 m，轮子在门槛上时保持正对门心。
	if absf(here.z-World.BAY_DOOR.z)<.91 and absf(here.x-World.BAY_DOOR.x)<.32 and absf(yaw)<.6:
		yaw = 0
		target.x = World.BAY_DOOR.x
		target.z = survivor.position.z-World.GRIP
	if here.distance_to(target) > 1.1:
		# 玩家走远时，椅子留在原处。回到椅后再次扶住即可继续。
		pushing = false
		hint("轮椅还在后面。回去扶住它。",3.1)
		return
	if here.is_equal_approx(target) and is_equal_approx(yaw,world.chair.rotation.y): return
	var next := here.move_toward(target,delta*3.5)
	if world.chair_fits(next,yaw):
		world.set_chair(next,yaw)
	elif here.distance_to(survivor.position)<.76:
		pushing = false
		hint("车轮抵住了。退一点，重新扶住把手。",3.1)

func path_blocked(start: Transform3D, motion: Vector3) -> bool:
	if step != 25 or not pushing: return survivor.test_move(start,motion)
	# 路标向前试走时别把正在推的车当成墙；真实胶囊移动仍与轮椅相撞。
	var probe := PhysicsTestMotionParameters3D.new()
	probe.from = start
	probe.motion = motion
	probe.exclude_bodies = [world.chair_body.get_rid()]
	return PhysicsServer3D.body_test_motion(survivor.get_rid(),probe)

func way_to(goal: Vector3) -> Vector3:
	var here := survivor.position
	# 进入狭窄门洞时先对正门心，避免胶囊擦到门框。
	if step == 25 and pushing:
		# 椅子和人都过了外门再横向转弯，留足脚托扫过隔板的余量。
		var aisle := World.BAY_DOOR.z-.65
		if here.z > aisle and absf(here.x-World.BAY_DOOR.x)<.6:
			return Vector3(World.BAY_DOOR.x,here.y,aisle-.06)
		if here.x < World.INNER_DOOR.x-.20 and here.z > World.INNER_DOOR.z+1.3:
			goal = Vector3(World.INNER_DOOR.x,here.y,aisle)
	if step == 10 and here.z > World.BAY_DOOR.z - .20 and absf(here.x-World.BAY_DOOR.x) > .10:
		return Vector3(World.BAY_DOOR.x,here.y,maxf(here.z,World.BAY_DOOR.z+.26))
	if step in [22,25] and here.z > World.INNER_DOOR.z-.17 and here.z < World.INNER_DOOR.z+1.3 and absf(here.x-World.INNER_DOOR.x) > .20:
		return Vector3(World.INNER_DOOR.x,here.y,here.z)
	if here.distance_to(goal) < 1.18:
		return goal
	var district := world.district
	if here.y > 2.5 or goal.y > 2.5:
		return goal
	if district.clear_line(here,goal,.44) and district.clear_line(here,goal,1.14):
		var delta := goal-here
		var head := survivor.global_transform
		head.origin.y += .09
		if not path_blocked(head,delta.limit_length(3.5)):return goal
	var cells := district.navigation.get_point_path(district.walkable_cell(here), district.walkable_cell(goal), true)
	var start := survivor.global_transform
	start.origin.y += .1
	for index in range(mini(4,cells.size()-1),0,-1):
		var at := Vector3(cells[index].x, here.y, cells[index].y)
		if here.distance_squared_to(at) > .20 and not path_blocked(start,at-here):
			return at
	if cells.size() > 1:
		return Vector3(cells[1].x,here.y,cells[1].y)
	return goal

func update_hud() -> bool:
	if step >= Story.STEPS.size(): return false
	var data: Array = Story.STEPS[step]
	var goal: Vector3 = World.SEATS[step]
	var here := survivor.position
	var verb := str(data[3])
	var seeking_handles := step == 24 or (step == 25 and not pushing)
	if step == 25 and not pushing: verb = "扶住"
	var radius := 1.40
	if step == 5: radius = 2.25
	if step == 6: radius = 2.0
	if step == 25 and pushing: radius = 1.26
	actionable = here.distance_to(goal) <= radius
	if seeking_handles:
		actionable = at_handles()
	elif actionable and step not in [5,11,15,23,25]:
		actionable = world.district.clear_line(here,goal,.97)
	if step == 25 and pushing:
		actionable = actionable and world.chair.position.distance_to(World.CHAIR_STOP) <= 1.28
	ui.band.text = "%s　·　%s" % [chapter_context(),data[1]]
	ui.objective.text = "绕到轮椅后，扶住把手" if seeking_handles else str(data[2])
	var direction := (approach_handles() if seeking_handles else way_to(goal))-here
	guide_direction = direction
	var local := survivor.yaw.global_basis.inverse()*direction
	var arrow := Vector2(local.x,local.z).normalized()
	ui.task_point = Vector3.INF if actionable or quiet else here+direction+Vector3.UP*1.31
	if quiet:
		ui.touch.teaching("")
		ui.show_prompt("慢慢抽出罐头",1.0-search_left/SEARCH_SECONDS,false,"搜寻")
	elif actionable:
		ui.touch.teaching("interact")
		ui.show_prompt(verb if ui.touch_mode else "E　"+verb,-1,true,verb)
	else:
		ui.touch.teaching("move" if step==0 else "walk",arrow)
	if not actionable and not quiet:ui.show_prompt("",-1,false)
	ui.show_vitals(health<100,health,0,"", -1)
	return actionable

func interact() -> void:
	if quiet: return
	match step:
		2:
			move_floor(true)
		3:
			audio.play_at("knock",Vector3(16.14,3.86,16.69),.83)
		4:
			move_floor(false)
		5:
			audio.play_at("radio",survivor.position,.54)
		6:
			audio.play_at("glass",world.bus + Vector3(1.2,.65,.74),.75)
		9,12,20:
			audio.play_at("door",World.BAY_DOOR)
		10:
			world.gate(false)
			audio.play_at("latch",World.BAY_DOOR)
		15:
			hint("")
			search_left = SEARCH_SECONDS
			audio.play_at("sift",World.SEATS[15],.50)
			return
		21:
			audio.play_at("drag",World.INNER_DOOR,.57)
		24:
			audio.play_at("door",World.BAY_DOOR,.63)
		25:
			if not pushing:
				pushing = true
				survivor.model.rotation.y = world.chair.rotation.y
				update_wait = 0.0
				return
		26:
			audio.play_at("radio",World.District.Refuge.RADIO,.69)
	var copy: Array = Story.STEPS[step][4]
	if copy.is_empty():
		finish_step()
	else:
		read_lines(copy)

func move_floor(up: bool) -> void:
	survivor.position = World.SEATS[4 if up else 2] + Vector3(0,.05,.08)
	survivor.velocity = Vector3.ZERO
	face(World.SEATS[3 if up else 5])

func read_lines(copy: Array) -> void:
	lines = copy
	line_index = 0
	for line in lines:
		history.append({"place":Story.STEPS[step][1],"line":line})
	show_line()

func show_line() -> void:
	var line := str(lines[line_index])
	var pieces := line.split("｜",true,1)
	var source_step := mini(step, Story.STEPS.size()-1)
	if line_index == 0 and Insert.SHOTS.has(source_step):
		figure.hide()
		insert.frame(source_step)
	if line_index == 1:
		# 物件随着句子出现。退出重来仍从已提交的步号重建，不提前推进主档。
		match source_step:
			3:
				world.delivery.show()
				audio.play_at("drag",Vector3(16.26,3.0,16.41),.57)
			6:
				world.bike.show()
				world.evidence.spill.show()
				audio.play_at("tins",world.bike.position,.43)
			16:
				world.evidence.registration.show()
		if Insert.REVEALS.has(source_step): insert.frame(source_step,true)
	elif source_step == 26 and line_index == 3:
		# 杜姨报门牌时看夹在台边的存根；说「你还活着呀」时再看亮着的电台。
		insert.frame(26)
	var title := pieces[0] if pieces.size() == 2 else str(Story.STEPS[source_step][1])
	var copy := pieces[1] if pieces.size() == 2 else line
	open_menu("dialogue",title,copy,false,chapter_context())
	ui.option("next_line","继续" if line_index<lines.size()-1 else "放下话筒" if source_step==Story.STEPS.size()-1 else "回到现场")

func finish_step() -> void:
	step += 1
	notice_time = 0.0
	if step > Story.STEPS.size(): step = Story.STEPS.size()
	apply_checkpoint()
	enter_step()

func apply_checkpoint() -> void:
	var snapshot := {"step":step, "difficulty":difficulty, "position":survivor.position,
		"yaw":wrapf(survivor.yaw.rotation.y,-PI,PI), "pitch":survivor.pitch.rotation.x, "health":health,
		"history":history.duplicate(true), "mute":audio.muted, "close":survivor.close_view}
	var error := Checkpoint.save(save_path, snapshot)
	# 存储空间不足时仍可在本次游戏中重试，下一步会再次尝试写盘。
	if error != ERR_INVALID_DATA:
		checkpoint_data = snapshot
		has_save = true
	save_pending = error != OK
	save_notice = "本次进度尚未保存，退出游戏后可能丢失。" if save_pending else ""
	if save_pending:
		push_warning("剧情存档：" + error_string(error))

func load_checkpoint() -> void:
	save_pending = false
	save_notice = ""
	checkpoint_data = Checkpoint.read_slot(save_path)
	if checkpoint_data.is_empty():
		checkpoint_data = Checkpoint.read_slot(save_path + ".bak")
		if not checkpoint_data.is_empty():
			save_notice = "已找到备份，继续将回到上一个检查点。"
		elif FileAccess.file_exists(save_path) or FileAccess.file_exists(save_path + ".bak"):
			save_notice = "剧情存档读取失败。可从第一章重新开始。"
	has_save = not checkpoint_data.is_empty()

func restore_checkpoint() -> void:
	if checkpoint_data.is_empty(): return
	step = int(checkpoint_data.step)
	difficulty = clampi(int(checkpoint_data.difficulty),0,2)
	health = maxi(1,int(checkpoint_data.health))
	history.assign(checkpoint_data.history)
	playing = true
	survivor.show()
	survivor.camera.make_current()
	survivor.position = checkpoint_data.position
	survivor.velocity = Vector3.ZERO
	heading(wrapf(float(checkpoint_data.yaw),-PI,PI))
	survivor.pitch.rotation.x = float(checkpoint_data.pitch)
	audio.muted = bool(checkpoint_data.mute)
	survivor.close_view = bool(checkpoint_data.close)
	notice_time = 0.0
	chapter_shown = -1
	enter_step(step == Story.STEPS.size())
