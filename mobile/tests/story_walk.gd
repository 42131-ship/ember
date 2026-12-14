extends SceneTree

const Game = preload("res://game/story_game.gd")
const StoryWorld = preload("res://game/story_world.gd")
var game: Game
var path := "user://ember_story_test_%d.cfg" % Time.get_ticks_usec()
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

func run() -> void:
	for word in OS.get_cmdline_user_args():
		if word in ["easy","standard","survival"]:level=word
		elif DisplayServer.get_name()!="headless":dest=word
	root.size=Vector2i(1152,648)
	game=preload("res://story.tscn").instantiate()
	game.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(6)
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
			game.pause()
			if game.page=="pause":
				await tap("title")
				await tap("story")
				await tap("continue")
				if game.page=="chapter":await tap("chapter")
				check(game.step==16 and game.history.size()>10,"跨章存档保留已知剧情")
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
			await tap("next_line")
		if not check(game.step==i+1,"完成步骤 %d"%i):break
	if check(game.page=="ending" and game.step==27,"听完第五章最后的问话"):
		await shot("end")
		await tap("title")
		await tap("story")
		await tap("continue")
		check(game.page=="ending" and game.history[-1].line.contains("谁还能走"),"完成后可继续回到篇末")
	for suffix in ["",".bak",".tmp"]:
		var at:=ProjectSettings.globalize_path(path+suffix)
		if FileAccess.file_exists(at):DirAccess.remove_absolute(at)
	game.queue_free()
	await process_frame
	print("STORY_TEST_OK" if not failed else "STORY_TEST_FAILED")
	quit(1 if failed else 0)
