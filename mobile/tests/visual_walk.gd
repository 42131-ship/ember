extends "res://tests/campaign_run.gd"

var dest: String
var auto_resume:=true

func _process(_dt:float) -> bool:
	if auto_resume and is_instance_valid(game) and game.page=="pause":
		game.choose("field")
		for enemy in game.enemies:
			enemy.set_physics_process(false)
	return false

func snap(id:String) -> void:
	for i in 5:
		await process_frame
		RenderingServer.force_draw(false)
	var im:=root.get_texture().get_image()
	check(im.save_jpg(dest+"/"+id+".jpg",.94)==OK,"截图 "+id)
	print("DRAW ",id," ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," ",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func visit(at:Vector3, angle:float, time:float, pitch:=-.115) -> void:
	game.state.clock=game.state.watch_seconds()*time
	game.survivor.position=at
	game.survivor.yaw.rotation.y=angle
	game.survivor.pitch.rotation.x=pitch
	game.survivor.model.rotation.y=angle
	game.survivor.velocity=Vector3.ZERO
	game.previous_field_position=at
	game.notice_time=0
	game.buddy.position=at+game.survivor.yaw.basis*Vector3(-1.45,0,1.33)
	game.refresh_weather()
	game.refresh_hud()
	for i in 49:
		await physics_frame

func run() -> void:
	if OS.get_cmdline_user_args().is_empty() or DisplayServer.get_name()=="headless":
		printerr("指定游戏截图目录并启用图形窗口")
		quit(1)
		return
	dest=OS.get_cmdline_user_args()[0]
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await snap("cover")
	game.start_run(true,19)
	game.state.home_owned=true
	for enemy in game.enemies:
		enemy.set_physics_process(false)
	var c:Vector3=District.CENTERS[1]
	await visit(c+Vector3(1.6,0,9.4),.07,.42)
	await snap("shoulder")
	var head:=game.survivor.position+Vector3.UP*1.68
	print("SCREEN ",game.survivor.camera.unproject_position(head)/root.get_visible_rect().size," FOV ",game.survivor.camera.fov," ARM ",game.survivor.arm.get_hit_length())
	await visit(Vector3(.55,0,27.7),.17,.52,-.035)
	await snap("street")
	await visit(Vector3(1.65,0,18.8),-.16,.88,-.065)
	await snap("night")
	await visit(Vector3(-8.55,0,12.91),-.14,.61,-.44)
	await snap("branches")
	await visit(Vector3(-6.66,0,12.34),.82,.55,-.47)
	await snap("remains")
	await visit(Vector3(1.35,0,11.82),.47,.644,-.074)
	await snap("shuttle")
	await visit(c+Vector3(-.28,0,3.32),.02,.72,-.121)
	await snap("aisle")
	game.ui.touch.fingers[3]=3
	await frames(24)
	await snap("focus")
	game.state.items=[0,"小瓶水"]
	game.state.events.pockets=[0,1]
	game.state.hp=23
	game.refresh_hud()
	await snap("hurt")
	game.state.hp=100
	game.state.items.clear()
	game.state.events.pockets.clear()
	game.ui.touch.reset_input()
	await visit(c+Vector3(3.91,0,-8.43),PI,.82)
	await snap("alley")
	await visit(District.CENTERS[3]+Vector3(1.0,0,4.23),.13,.88)
	await snap("shop")
	await visit(District.CENTERS[4]+Vector3(-.9,0,3.3),-.46,.46)
	await snap("clinic")
	await visit(District.CENTERS[2]+Vector3(0,3.59,3.1),.19,.64)
	await snap("flat")
	await visit(District.BASE,.17,.63,-.09)
	game.state.items=[0,"小瓶水","豆豉鱼罐头","防雨外套","半瓶水","手摇工作灯","继电器组","小桶机用油","过期取餐号"]
	game.state.events.pockets=[0,1]
	game.state.events.reserved=[8]
	game.open_menu("pack")
	await snap("pack")
	game.choose("item/2")
	await snap("detail")
	game.open_menu("camera")
	await snap("options")
	game.open_menu("base")
	await snap("base")
	game.field()
	auto_resume=false
	game.ui.hide()
	game.set_physics_process(false)
	game.set_process(false)
	game.buddy.hide()
	game.survivor.set_physics_process(false)
	var cam:=Camera3D.new()
	game.add_child(cam)
	cam.current=true
	var loc:Vector3=game.survivor.position
	cam.position=loc+Vector3(.58,1.61,-1.42)
	cam.look_at(loc+Vector3(0,1.52,0))
	cam.fov=32
	await snap("face")
	game.district.weather.haze=0
	game.district.weather.rain=0
	game.district.weather.inside=false
	game.district.set_time(.33)
	game.district.update_visibility(Vector3(0,0,5),true)
	cam.position=Vector3(17,26,45)
	cam.look_at(Vector3(0,0,8))
	cam.fov=58
	await snap("city")
	close_test()
