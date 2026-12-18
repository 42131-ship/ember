extends "res://tests/story_touch.gd"
## 无头校验布局、声画状态与插镜投影。图形模式 -- --out=... 额外输出实帧和移除单件道具的反证帧。
var out := ""

func capture(label: String, probe: Node3D = null) -> void:
	if out.is_empty(): return
	await settle()
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	check(image.save_png(out.path_join(label+".png")) == OK, "实帧 "+label)
	if probe:
		probe.hide()
		RenderingServer.force_draw()
		var without := root.get_texture().get_image()
		check(without.save_png(out.path_join("probe/"+label+".png")) == OK,"移除单件 "+label)
		probe.show()
	print("DRAW ",label," ",image.get_size()," calls=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))

func title_surface(label: String, dims: Vector2i, dpi: int) -> void:
	root.size = dims
	var ui := game.ui
	ui.screen_dpi = dpi
	ui.safe.offset_left = 48 if label == "wide" else 0
	ui.safe.offset_right = -16 if label == "wide" else 0
	ui.safe.offset_bottom = -24 if label == "wide" else 0
	game.show_title()
	await settle()
	var sky := ui.broadcast
	var frame := sky.city_rect()
	var light := frame.position+frame.size*Vector2(1094.0/1600.0,67.0/900.0)
	check(sky.visible and sky.is_processing() and not game.world.visible and not game.world.district.grade_layer.visible,"标题不绘制隐藏的街区与调色层")
	check(frame.encloses(root.get_visible_rect()) and ui.safe.get_global_rect().has_point(light) and light.x > ui.header.get_global_rect().end.x,"塔灯避开题字与安全区外，底片全出血 "+label)
	check(ui.header.has_node("Brush") and ui.header.get_node("Brush").texture == sky.BRUSH and not ui.header.get_global_rect().intersects(ui.scroll.get_global_rect()),"使用题字原画，保留操作区 "+label)
	check(ui.scroll.get_global_rect().grow(1).encloses(option("quit").get_global_rect()),"首屏完整显示末项 "+label)
	await capture("cover_"+label)

func evidence(label: String, obj: Node3D) -> void:
	var point := obj.global_position
	if obj is MeshInstance3D: point = obj.to_global(obj.get_aabb().get_center())
	var p := game.insert.unproject_position(point) / root.get_visible_rect().size
	print("FOCUS ",label," ",point," screen=",p)
	check(obj.is_visible_in_tree() and game.insert.is_position_in_frustum(point) and p.y < .735,"物证中心在字幕上方 "+label)
	await capture(label,obj)

func insert_at(index: int) -> void:
	var w := game.world
	var ui := game.ui
	game.step = index
	game.chapter_shown = Game.Story.chapter(index)
	game.survivor.position = Game.World.SEATS[index]
	game.enter_step()
	var before := game.survivor.global_transform
	var aim := game.survivor.yaw.rotation.y
	if index == 15:
		game.take_can()
		var walker := game.enemies.front() as Game.Enemy
		check(walker.mode == "循声" and walker.last_known.is_equal_approx(w.evidence.basket.global_position) and not walker.is_physics_processing(),"听到筐响的感染者转向声源，对白时停止逼近")
	else: game.interact()
	await settle()
	check(game.page == "dialogue" and game.insert.current and not game.figure.visible and w.visible and w.district.grade_layer.visible,"现场插镜 %d"%index)
	check(ui.header.get_global_rect().position.y > ui.safe.size.y*.65 and (ui.menu_shade.texture as GradientTexture2D).gradient.sample(.53).a == 0 and not ui.hud.visible,"视野中心无遮挡 %d"%index)
	var key := "line_%02d" % index
	match index:
		0: await evidence(key,w.counter_bags.get_node("Order202"))
		3: await evidence(key,w.evidence.get_node("PharmacyBag"))
		6: await evidence(key,w.evidence.crack)
		14: await evidence(key,w.evidence.get_node("PickedClean"))
		15: await evidence(key,w.can)
		16: await capture(key)
		18:
			await evidence(key,w.evidence.pass_case)
			await evidence(key+"_boots",w.evidence.boots)
		22: await evidence(key,w.evidence.get_node("CarBattery"))
		26: await evidence(key,w.evidence.pilot)
	var n := game.lines.size()
	for i in n:
		check(game.line_index == i and game.page == "dialogue" and game.survivor.global_transform.is_equal_approx(before) and is_equal_approx(aim,game.survivor.yaw.rotation.y),"对白保留站位和转向 %d/%d"%[index,i])
		if i == 1:
			match index:
				3: await evidence(key+"_drop",w.delivery.get_node("Order202"))
				6: await evidence(key+"_spill",w.evidence.spill)
				16: await evidence(key+"_note",w.evidence.registration)
				26: await evidence(key+"_call",w.evidence.duplicate_ticket)
		await tap("next_line")
	check(game.step == index+1 and (game.page == "ending" if index == 26 else game.survivor.camera.current and game.figure.visible),"交还越肩镜头或抵达结尾 %d"%index)

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out.path_join("probe"))
	game = preload("res://story.tscn").instantiate()
	game.save_path = path
	root.add_child(game)
	game.ui.touch_mode = true
	var sky := game.ui.broadcast
	await title_surface("wide",Vector2i(1848,854),360)
	await title_surface("tablet",Vector2i(1200,900),240)
	await title_surface("phone",Vector2i(1600,900),420)
	var start := sky.seconds
	for i in 44: await process_frame
	check(sky.seconds > start and (sky.carrier.playing == (DisplayServer.get_name() != "headless")),"塔灯推进且无头模式不占音频通道")
	await capture("cover_later")
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check(not sky.carrier.playing and not sky.is_processing(),"后台静音并停止重绘")
	game.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await tap("story")
	await capture("story")
	await tap("new")
	await capture("difficulty")
	check(sky == game.ui.broadcast and sky.is_processing() and sky.seconds > start,"翻页保留同一幕布和声轨")
	await tap("standard")
	await capture("chapter")
	await tap("chapter")
	for i in 36: await process_frame
	check(not sky.visible and not sky.is_processing() and not sky.carrier.playing and game.world.visible and game.survivor.camera.current,"入街后停止封面绘制和播放")
	await capture("street")
	game.audio.muted = true
	game.heading(0)
	game.enemy_noise(game.survivor.position+Vector3.RIGHT,"windup")
	game.enemy_noise(game.survivor.position+Vector3.LEFT,"drag")
	check(game.ui.noise.visible and "右侧" in game.ui.noise.text and "扑" in game.ui.noise.text,"静音下高优先级扑击提示不被拖步覆盖")
	game.heading(PI)
	game.update_noise(.1)
	check("左侧" in game.ui.noise.text,"转头更新相对声源方位")
	game.update_noise(2)
	check(not game.ui.noise.visible,"声音提示按时消失")
	game.enemy_noise(game.survivor.position+Vector3.RIGHT*21,"scream")
	check(not game.ui.noise.visible,"超出听觉范围的嘶叫不暴露位置")
	game.pause()
	game.enemy_noise(game.survivor.position+Vector3.RIGHT,"windup")
	check(not game.ui.noise.visible and game.next_noise == 0,"暂停时不接收新的危险提示")
	game.begin_field()
	for index in Game.Insert.SHOTS: await insert_at(index)
	game.show_title()
	await settle()
	check(not sky.carrier.playing and sky.visible and game.cover.current and not game.world.evidence.spill.visible and not game.world.evidence.registration.visible,"静音回标题重置临时物证")
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		var file: String = path + suffix
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("BROADCAST_COVER_FAILED" if failed else "BROADCAST_COVER_OK")
	quit(1 if failed else 0)
