extends SceneTree

const Game = preload("res://game/story_game.gd")
const StoryWorld = preload("res://game/story_world.gd")
var game: Game
var path := "user://ember_story_test_%d_%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
var failed := false
var dest := ""
var level := "standard"

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count: await physics_frame

func check(value: bool, label: String) -> bool:
	if not value:
		failed = true
		printerr("FAIL ",label)
	else:
		print("PASS ",label)
	return value

func shot(name: String) -> void:
	if dest.is_empty():return
	await process_frame
	RenderingServer.force_draw()
	root.get_texture().get_image().save_jpg(dest+"/"+name+".jpg",.92)

func tap_point(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.index = 2
	event.pressed = down
	root.push_input(event,true)

func tap(id: String) -> bool:
	await frames(4)
	for control in game.ui.body.find_children("*","Button",true,false):
		if control.get_meta("choice","")!=id or control.disabled:continue
		game.ui.scroll.ensure_control_visible(control)
		await frames(3)
		var at: Vector2 = control.get_global_rect().get_center()
		tap_point(at,true)
		await frames(2)
		tap_point(at,false)
		await frames(4)
		return true
	return check(false,"找不到按钮 "+id+" / "+game.page)

func acts() -> void:
	var pad := game.ui.touch
	var at := pad.global_position+pad.button_position(0)
	tap_point(at,true)
	await frames(2)
	tap_point(at,false)
	await frames(4)

func load_scene() -> void:
	if is_instance_valid(game):
		game.queue_free()
		await process_frame
	game=preload("res://story.tscn").instantiate()
	game.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	game.show_title()
	await frames(6)

func run() -> void:
	for word in OS.get_cmdline_user_args():
		if word in ["easy","standard","survival"]:level=word
		elif DisplayServer.get_name()!="headless":dest=word
	root.size=Vector2i(1152,648)
	await load_scene()
	await shot("title")
	await tap("story")
	await tap("new")
	await tap(level)
	for i in Game.Story.STEPS.size():
		if game.page=="chapter":
			await shot("chapter%d"%Game.Story.chapter(i))
			await tap("chapter")
		check(game.step==i and game.page=="field","到达步骤 %d %s"%[i,Game.Story.STEPS[i][0]])
		if i==0:check(not game.world.nurse.visible and game.enemies.is_empty(),"开局没有苏晚或主动攻击的感染者")
		if i==17:check(game.world.nurse.visible,"第四章才看见苏晚")
		if i==16:
			var expected := game.history.duplicate(true)
			game.pause()
			if game.page=="pause":
				await tap("title")
				await load_scene()
				await tap("story")
				await tap("continue")
				if game.page=="chapter":await tap("chapter")
				check(game.step==16 and game.history==expected and expected.size()>10 and game.difficulty==["easy","standard","survival"].find(level),"重建场景从磁盘恢复剧情和难度")
		var still:=0
		var last:=game.survivor.position
		for j in 1350:
			if game.page!="field" or game.step!=i or game.actionable:break
			if j%8==0:
				var direction := game.guide_direction
				if direction.length_squared()>.063:
					var desired := atan2(-direction.x,-direction.z)
					game.heading(rotate_toward(game.survivor.yaw.rotation.y,desired,.40))
				if (last-game.survivor.position).length_squared()<.006:still+=1
				else:still=0
				last=game.survivor.position
			var local := game.survivor.yaw.basis.inverse()*game.guide_direction
			var move := Vector2(local.x,local.z).normalized()
			game.ui.touch.motion = move * (.66 if i==15 else .98)
			await physics_frame
		game.ui.touch.motion=Vector2.ZERO
		if not check(game.actionable and game.page=="field","沿箭头走到 %d %s"%[i,Game.Story.STEPS[i][1]]):
			print("位置 ",game.survivor.position," 目标 ",StoryWorld.SEATS[i]," 指向 ",game.guide_direction," 页 ",game.page," 轮椅 ",game.world.chair.position," 停顿 ",still)
			break
		if i in [0,1,3,6,7,9,10,14,15,17,18,21,23,25,26]:await shot("step%02d"%i)
		await acts()
		if i==15:
			await frames(102)
		while game.page=="dialogue":
			if not await tap("next_line"):break
		if not check(game.step==i+1,"完成步骤 %d"%i):break
		var saved := Game.Checkpoint.read_slot(path)
		if not check(not game.save_pending and saved.get("step")==i+1 and saved.get("history")==game.history and saved.get("health")==game.health, "写入并读回检查点 %d"%[i+1]):
			print("存档失败 步号=",game.step," 坐标=",game.survivor.position," yaw=",game.survivor.yaw.rotation.y," pitch=",game.survivor.pitch.rotation.x," 生命=",game.health)
	if check(game.page=="ending" and game.step==27,"听完第五章最后的问话"):
		await shot("end")
		var log_before := game.history.duplicate(true)
		var main_hash := FileAccess.get_sha256(path)
		var backup_hash := FileAccess.get_sha256(path+".bak")
		var final_lines: Array = Game.Story.STEPS[-1][4]
		check(not game.save_pending and game.checkpoint_data.get("step")==27 and Game.Checkpoint.read_slot(path+".bak").get("step")==26 and not main_hash.is_empty() and not backup_hash.is_empty(), "通关进度和上一步备份均已保存")
		for replay in 2:
			await tap("title")
			if replay==1: await load_scene()
			await tap("story")
			await tap("continue")
			for i in final_lines.size():
				var copy := str(final_lines[i]).get_slice("｜",1) if "｜" in final_lines[i] else str(final_lines[i])
				if not check(game.page=="dialogue" and game.ui.header.get_child(-1).text==copy, "第 %d 次重听通话　第 %d 句" % [replay+1,i+1]): break
				if replay==0 and i==1: await shot("replay")
				await tap("next_line")
			check(game.page=="ending" and game.step==27 and game.history==log_before, "重听回到篇末，历史与步号保持不变")
			check(FileAccess.get_sha256(path)==main_hash and FileAccess.get_sha256(path+".bak")==backup_hash, "重听保持主档和备份内容不变")
		await tap("title")
		await tap("story")
		await tap("continue")
		await tap("next_line")
		game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		check(game.page=="ending" and game.history==log_before and FileAccess.get_sha256(path)==main_hash and FileAccess.get_sha256(path+".bak")==backup_hash, "重听中途用系统返回键退出，进度与历史不变")
	for suffix in ["",".bak",".tmp"]:
		var at:=ProjectSettings.globalize_path(path+suffix)
		if FileAccess.file_exists(at):DirAccess.remove_absolute(at)
	game.queue_free()
	await process_frame
	print("STORY_TEST_OK" if not failed else "STORY_TEST_FAILED")
	quit(1 if failed else 0)
