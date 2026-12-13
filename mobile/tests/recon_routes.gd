extends "res://tests/campaign_run.gd"

var folder:=""
var test_pause:=false

func _process(_dt:float) -> bool:
	if is_instance_valid(game) and not test_pause and game.page=="pause" and game.started:
		print("窗口失焦，模拟回到游戏")
		game.choose("field")
		quiet()
	return false
func settle() -> void:
	for i in 6:
		await process_frame

func snap(what:String) -> void:
	if folder.is_empty():
		return
	await settle()
	RenderingServer.force_draw(false)
	check(root.get_texture().get_image().save_jpg(folder+"/"+what+".jpg",.94)==OK,"截图 "+what)

func touch(at:Vector2) -> void:
	for down in [true,false]:
		var input:=InputEventScreenTouch.new()
		input.position=at
		input.index=3
		input.pressed=down
		root.push_input(input,true)
		await settle()

func quiet() -> void:
	for e in game.enemies:
		e.set_physics_process(false)
		e.hide()
		e.collision_layer=0
		e.collision_mask=0

func sound(id:int,kind:String,personal:=false) -> void:
	var rec:=game.recon
	rec.db.active="trial"+str(id)
	var at:=Vector3(0,0,16)
	var entry:=rec.new_source(at,kind,rec.db.active,id)
	rec.refresh_actor()
	rec.signal_source(entry)
	game.open_menu("map")
	game.choose("noise/"+rec.db.active)
	check(game.page=="noise","声音可追查 "+str(id))
	if game.page=="noise":
		game.choose("scout/self" if personal else "scout/send")
	quiet()

func until(key:String,limit:=630) -> void:
	for i in limit:
		if game.recon.stage()==key:
			return
		await physics_frame
	printerr("等待阶段超时 ",key," 当前 ",game.recon.stage()," 坐标 ",game.buddy.position)

func run() -> void:
	root.size=Vector2i(1152,648)
	if not OS.get_cmdline_user_args().is_empty():
		folder=OS.get_cmdline_user_args()[0]
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(4)
	game.start_run(true,7214)
	quiet()
	var rec:=game.recon
	var atlas:=game.atlas
	var s:=game.state
	s.home_owned=true
	rec.db.clock=10000
	await frames(4)
	check(atlas.data.rooms[0].size()>0 and atlas.data.rooms[1].is_empty() and not atlas.data.seen[0].has("兴隆百货"),"开局不展示陌生街区与二层")
	var wall:Vector3=District.CENTERS[1]+Vector3(7.59,0,.01)
	game.survivor.position=wall
	game.survivor.yaw.rotation.y=PI*.5
	atlas.observe(game,0,true)
	check(not atlas.data.rooms[0].has(Vector2i(-11,17)),"隔墙不揭示卖场")
	game.survivor.position=District.BASE
	game.survivor.yaw.rotation.y=0
	check(await walk(Vector3(0,0,26)),"沿街观察街坊")
	await frames(3)
	game.buddy.position=game.survivor.position+Vector3.LEFT
	var hero:=game.survivor.position
	for i in 3:
		atlas.hear(hero+Vector3.FORWARD.rotated(Vector3.UP,PI*.5*i)*10,hero,s.played,"debug%d"%i,"脚步",false)
	check(atlas.data.notes.size()==2,"同时显示的声纹不超过两簇")
	var note:Dictionary=atlas.data.notes[0]
	check(not note.has("at") and not note.has("enemy") and note.width>=deg_to_rad(60) and note.width<=deg_to_rad(100),"声纹只记录听者及粗略扇区")
	atlas.remember(note)
	check(atlas.visible_notes(s.played+3.1,0,true).is_empty() and atlas.visible_notes(s.played+20.1,0).is_empty(),"三秒淡出与二十秒过期")
	atlas.data.notes=[]
	rec.db.active="trial1"
	var event:=rec.new_source(Vector3(0,0,16),"traveller","trial1",1)
	rec.refresh_actor()
	rec.signal_source(event)
	await frames(4)
	await snap("listening")
	await touch(game.ui.touch.button_position(5))
	if not check(game.page=="map","触屏打开地图"):
		close_test()
		return
	await snap("map")
	if not folder.is_empty():
		check(game.ui.map_page.choices.size()==1,"问号热区建立")
		if not game.ui.map_page.choices.is_empty():
			await touch(game.ui.map_page.global_position+game.ui.map_page.choices[0])
	else:
		await touch(game.ui.pin_buttons[0].get_global_rect().get_center())
	check(game.page=="noise","触屏打开问号")
	await snap("noise")
	game.choose("scout/send")
	quiet()
	check(rec.stage()=="out","同伴出发")
	game.state.bleed=8.0
	game.rescue()
	check(game.state.bleed==8.0,"同伴派出后不能就地救援")
	game.state.bleed=0
	await until("warn")
	check(rec.stage()=="warn" and not atlas.data.reports.is_empty(),"沿真实路线到达并电台汇报")
	game.checkpoint()
	game.start_run(false)
	quiet()
	check(rec.stage()=="warn" and rec.db.sources.trial1.risk==1 and rec.db.sources.trial1.kind=="traveller","读档还原既定身份与警告阶段")
	game.choose("scout/recall")
	quiet()
	await until("")
	check(not rec.busy() and s.crew[1].alive,"预警时召回")
	await sound(2,"traveller")
	await until("hurt")
	if not check(rec.stage()=="hurt","危险陌生人导致同伴受伤"):
		close_test()
		return
	await frames(71)
	var remaining:float=rec.db.job.wait
	test_pause=true
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(93)
	test_pause=false
	check(game.page=="pause" and is_equal_approx(rec.db.job.wait,remaining),"切到后台暂停救援倒计时")
	game.start_run(false)
	quiet()
	check(rec.stage()=="hurt" and absf(rec.db.job.wait-remaining)<.03,"救援时间续档不重置")
	game.open_menu("map")
	await snap("sos")
	game.field()
	quiet()
	var rescue_at:=game.buddy.position
	check(await walk(rescue_at+Vector3.BACK),"亲自抵达最后联络点")
	game.interact()
	await until("")
	check(not rec.busy() and s.crew[1].alive and int(s.crew[1].hp)<100,"及时扶回受伤同伴")
	await walk(hero)
	await sound(125,"wind",true)
	check(rec.db.self=="trial125","选择自行确认")
	await walk(Vector3(0,0,18))
	game.interact()
	check(rec.db.self=="" and "铁皮" in rec.db.last,"风声调查完成")
	await walk(hero)
	await sound(175,"call",true)
	await walk(Vector3(0,0,18))
	game.interact()
	check(game.page=="stranger","求助者有交谈选择")
	if game.page=="stranger":
		var old:=s.trust
		game.choose("respond/closer")
		check(s.trust==old+1,"接近友好者增加信任")
	quiet()
	await walk(hero)
	await sound(3,"traveller")
	await until("hurt")
	await until("",2200)
	check(not s.crew[1].alive and game.buddy_index()==-1,"救援超时永久失联，不能凭空换人")
	game.checkpoint()
	game.start_run(false)
	check(not s.crew[1].alive and not game.buddy.visible and not atlas.data.steps[0].is_empty(),"失联和亲自走过的路线存盘")
	test_pause=true
	game.open_menu("pause")
	game.audio.stop_all()
	if DisplayServer.get_name()!="headless":
		await create_timer(.25,true,false,true).timeout
	close_test()
