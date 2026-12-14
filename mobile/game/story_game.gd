extends Node3D

const Story = preload("res://game/story_script.gd")
const World = preload("res://game/story_world.gd")
const Actor = preload("res://game/survivor.gd")
const Pose = preload("res://game/actor_pose.gd")
const Enemy = preload("res://game/district_enemy.gd")
const Interface = preload("res://game/field_ui.gd")
const Sound = preload("res://game/field_audio.gd")

var world := World.new()
var survivor := Actor.new()
var figure := Pose.new()
var ui := Interface.new()
var audio := Sound.new()
var cover := Camera3D.new()
var save_path := "user://ember_story_1.cfg"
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
var search_left := 0.0
var quiet := false
var reading := false
var carrying := false
var pushing := false
var health := 100
var checkpoint_data := {}
var guide_direction := Vector3.ZERO
var actionable := false

func _ready() -> void:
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
	cover.look_at(Vector3(16.4,1.64,33.4))
	load_checkpoint()
	show_title()

func heading(turn: float) -> void:
	survivor.yaw.rotation.y = turn
	survivor.model.rotation.y = turn

func face(to: Vector3) -> void:
	var direction := to - survivor.position
	if Vector2(direction.x, direction.z).length_squared() > .02:
		heading(atan2(-direction.x, -direction.z))

func show_title() -> void:
	playing = false
	survivor.hide()
	cover.make_current()
	world.apply_step(0, World.CHAIR_OUTSIDE, 0.0)
	clear_enemies()
	refresh_weather(0)
	open_menu("title", "余  烬", "城南电台\n那天清早，还有两碗粥要送。", true, "城南　/　爆发当天")
	ui.option("story", "剧情模式")
	ui.option("endless", "无尽模式　·　尚未开放", true)
	ui.option("quit", "退出")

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
	ui.menu(title, copy, cover_layout)

func choose(id: String) -> void:
	match id:
		"story":
			if page != "title": return
			open_menu("story", "剧情模式", "爆发当天　/　从送一份早餐开始", false, "余烬 · 城南电台")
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
	open_menu("pause", "暂停", Story.STEPS[step][2], false, chapter_context())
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

func enter_step() -> void:
	if step >= Story.STEPS.size():
		world.apply_step(step, World.CHAIR_STOP, PI)
		show_ending()
		return
	playing = true
	pushing = step == 25
	var chapter := Story.chapter(step)
	var chair_heading := PI if step >= 26 else 0.0
	world.apply_step(step, World.CHAIR_STOP if step >= 26 else World.CHAIR_OUTSIDE, chair_heading)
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

func show_ending() -> void:
	open_menu("ending","有个人会应","油站回了第一通呼叫。\n尚未接应　梧桐里三号楼二〇二",true,"第五章完　/　城南电台")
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
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready() and page == "field":
		pause()

func back() -> void:
	match page:
		"field": pause()
		"pause": begin_field()
		"transcript": pause()
		"title": get_tree().quit()
		"dialogue": pass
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
	add_child(enemy)
	enemy.perception *= [.68,1.0,1.24][difficulty]
	enemy.hearing *= [.65,1.0,1.25][difficulty]
	if step in [14,15,18]:
		enemy.pause_time = 10.0
	enemies.append(enemy)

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
		6:
			audio.play_at("glass",World.SEATS[6],.75)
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
	var moving_chair := step == 25 and pushing
	survivor.sheltered = world.district.quarter.inside(survivor.position) and not survivor.urgent
	survivor.focusing = quiet and step == 15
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
	if search_left > 0.0:
		if survivor.position.distance_to(World.SEATS[step]) > 2.25:
			search_left = 0.0
			hint("先停手。罐头还在原处。",2.7)
		else:
			search_left = maxf(0.0,search_left-delta)
			if search_left == 0.0:
				read_lines(["铁罐刮过地砖。那双脚停了一下，转向隔墙翻倒的塑料筐。梁野把罐头揣进怀里。"])
				return
	var displacement := survivor.get_real_velocity()
	var speed := Vector2(displacement.x,displacement.z).length()
	figure.cautious = survivor.crouching
	figure.low = search_left > 0.0
	figure.advance(speed*delta,delta,search_left>0.0)
	for person in [world.fang,world.guard,world.nurse]:
		if person.visible:person.advance(0,delta)
	if moving_chair:
		update_chair(delta)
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

func _process(_delta: float) -> void:
	if page == "field":
		ui.show_marker(survivor.camera)

func refresh_weather(force_chapter := -1) -> void:
	var chapter := Story.chapter(step) if force_chapter < 0 else force_chapter
	var look: float = [.08,.17,.36,.50,.81][chapter]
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

func update_chair(delta: float) -> void:
	var target := survivor.position + survivor.model.basis * Vector3(0,.02,-.76)
	target.y = .08
	var here := world.chair.position
	var difference := target-here
	if difference.length() < .05: return
	var next := here.move_toward(target,delta*2.45)
	if here.distance_to(target) > 2.1:
		# 玩家走远时，椅子留在原处。回到椅后再次扶住即可继续。
		pushing = false
		hint("轮椅还在后面。回去扶住它。",3.1)
		return
	if world.district.clear_line(here,next,.45):
		var yaw := lerp_angle(world.chair.rotation.y, atan2(-difference.x,-difference.z), minf(1.0,delta*9.0))
		world.set_chair(next,yaw)

func way_to(goal: Vector3) -> Vector3:
	var here := survivor.position
	# 进入狭窄门洞时先对正门心，避免胶囊擦到门框。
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
		if not survivor.test_move(head,delta.limit_length(3.5)):return goal
	var cells := district.navigation.get_point_path(district.walkable_cell(here), district.walkable_cell(goal), true)
	var start := survivor.global_transform
	start.origin.y += .1
	for index in range(mini(4,cells.size()-1),0,-1):
		var at := Vector3(cells[index].x, here.y, cells[index].y)
		if here.distance_squared_to(at) > .20 and not survivor.test_move(start,at-here):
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
	if step == 25 and not pushing:
		goal = world.chair.position + Vector3(0,0,.47).rotated(Vector3.UP,world.chair.rotation.y)
		verb = "扶住"
	var radius := 1.40
	if step == 5: radius = 2.25
	if step == 6: radius = 2.0
	if step == 25 and pushing: radius = 1.26
	actionable = here.distance_to(goal) <= radius
	if actionable and step not in [5,11,15,23,25]:
		actionable = world.district.clear_line(here,goal,.97)
	if step == 25 and pushing:
		actionable = actionable and world.chair.position.distance_to(World.CHAIR_STOP) <= 1.28
	ui.band.text = "%s　·　%s" % [chapter_context(),data[1]]
	ui.objective.text = str(data[2]) if pushing or step!=25 else "回到轮椅后，重新扶住它"
	var direction := way_to(goal)-here
	guide_direction = direction
	var local := survivor.yaw.global_basis.inverse()*direction
	var arrow := Vector2(local.x,local.z).normalized()
	ui.task_point = Vector3.INF if actionable or search_left>0.0 else here+direction+Vector3.UP*1.31
	if search_left > 0.0:
		ui.touch.teaching("")
		ui.show_prompt("慢慢抽出罐头",1.0-search_left/1.55,false,"搜寻")
	elif actionable:
		ui.touch.teaching("interact")
		ui.show_prompt(verb if ui.touch_mode else "E　"+verb,-1,true,verb)
	else:
		ui.touch.teaching("move" if step==0 else "walk",arrow)
	if not actionable and search_left<=0.0:ui.show_prompt("",-1,false)
	ui.show_vitals(health<100,health,0,"", -1)
	return actionable

func interact() -> void:
	if search_left > 0.0: return
	match step:
		2:
			move_floor(true)
		4:
			move_floor(false)
		5:
			audio.play_at("radio",survivor.position,.54)
		9,12,20:
			audio.play_at("door",World.BAY_DOOR)
		10:
			world.gate(false)
			audio.play_at("latch",World.BAY_DOOR)
		15:
			quiet = true
			search_left = 1.55
			audio.play_at("sift",World.SEATS[15],.50)
			return
		21:
			audio.play_at("drag",World.INNER_DOOR,.57)
		24:
			audio.play_at("door",World.BAY_DOOR,.63)
		25:
			if not pushing:
				pushing = true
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
	var title := pieces[0] if pieces.size() == 2 else str(Story.STEPS[step][1])
	var copy := pieces[1] if pieces.size() == 2 else line
	open_menu("dialogue",title,copy,false,chapter_context())
	ui.option("next_line","继续" if line_index<lines.size()-1 else "放下话筒" if step==26 else "回到现场")

func finish_step() -> void:
	step += 1
	search_left = 0.0
	quiet = false
	notice_time = 0.0
	if step > Story.STEPS.size(): step = Story.STEPS.size()
	apply_checkpoint()
	enter_step()

func apply_checkpoint() -> void:
	checkpoint_data = {"step":step, "difficulty":difficulty, "position":survivor.position,
		"yaw":survivor.yaw.rotation.y, "pitch":survivor.pitch.rotation.x, "health":health,
		"history":history.duplicate(true), "mute":audio.muted, "close":survivor.close_view}
	var config := ConfigFile.new()
	config.set_value("story","schema",1)
	config.set_value("story","checkpoint",checkpoint_data)
	var temporary := save_path+".tmp"
	if config.save(temporary) != OK:
		push_warning("剧情检查点未能写入。")
		return
	var target := ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(save_path):
		var backup := ProjectSettings.globalize_path(save_path+".bak")
		if DirAccess.rename_absolute(target,backup) != OK:
			push_warning("剧情存档未能备份。")
			return
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),target) != OK:
		push_warning("剧情检查点未能提交。")
		return
	has_save = true

func load_checkpoint() -> void:
	for path in [save_path,save_path+".bak"]:
		var config := ConfigFile.new()
		if config.load(path) != OK or config.get_value("story","schema",-1) != 1: continue
		var result: Variant = config.get_value("story","checkpoint",{})
		if result is Dictionary and int(result.get("step",-1)) in range(Story.STEPS.size()+1) and result.get("position") is Vector3 and result.get("history") is Array:
			checkpoint_data = result
			has_save = true
			return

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
	heading(float(checkpoint_data.yaw))
	survivor.pitch.rotation.x = float(checkpoint_data.pitch)
	audio.muted = bool(checkpoint_data.mute)
	survivor.close_view = bool(checkpoint_data.close)
	search_left = 0.0
	notice_time = 0.0
	quiet = false
	chapter_shown = -1
	enter_step()
