extends "res://tests/campaign_run.gd"

func step_onto(at:Vector3,ticks:=125) -> bool:
	for i in ticks:
		var dir:=at-game.survivor.position
		dir.y=0
		if dir.length()<.096:
			break
		var local:=game.survivor.yaw.basis.inverse()*dir.normalized()
		game.ui.touch.motion=Vector2(local.x,local.z)
		await physics_frame
	game.ui.touch.motion=Vector2.ZERO
	await frames(6)
	return game.survivor.position.distance_to(at)<.29

func run() -> void:
	root.size=Vector2i(1152,648)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	game.start_run(true,19)
	await frames(4)
	var s:=game.state
	s.home_owned=true
	var door:=game.district.door_location
	var outer:=door+Vector3(-.11,0,1.14)
	var inner:=door+Vector3(-.11,0,-1.2)
	check(await walk(outer),"步行抵达储藏间门口")
	game.survivor.yaw.rotation.y=0
	check(game.find_focus().get("kind")=="door","门口优先提示开门")
	check(not await step_onto(inner,46) and game.survivor.position.z>door.z,"储藏间关闭时不能穿过门板")
	await step_onto(outer)
	game.queue_action(&"interact")
	await frames(106)
	check(game.district.door_open and await step_onto(inner),"实际开门并穿过门框")
	print("储藏间入口 ",game.survivor.position," ",game.find_focus().get("id"))
	for n in 3:
		var point:=lookup("S8-%d"%(n+1))
		var at:=Vector3(point.pos.x,0,inner.z)
		if n==1: at.x-=.12
		var arrived:=await step_onto(at)
		game.survivor.yaw.rotation.y=atan2(at.x-point.pos.x,at.z-point.pos.z)
		var matched:bool=game.find_focus().get("id","")==point.id
		check(arrived and matched,"储藏间内走到 "+point.id+" "+str(game.survivor.position))
		if matched:
			game.queue_action(&"interact")
			await frames(77)
			check(s.opened.has(point.id),"搜取 "+point.id)
	game.checkpoint()
	game.start_run(false)
	await frames(5)
	check(game.district.door_open and await step_onto(inner) and await step_onto(outer),"从储藏间读档后能够出门")
	game.start_run(true,3991)
	s=game.state
	s.home_owned=true
	var c:Vector3=District.CENTERS[1]
	game.survivor.position=c+Vector3(-.15,0,3.54)
	game.survivor.yaw.rotation.y=0
	game.previous_field_position=game.survivor.position
	await frames(25)
	game.refresh_hud()
	check(game.visible_paper().is_finite(),"在百货收银纸张附近看到任务提示")
	game.survivor.position=c+Vector3(0,0,8.1)
	check(not game.visible_paper().is_finite(),"远处不暴露任务位置")
	var memorial:=lookup("memory/0")
	game.survivor.position=memorial.pos+Vector3(0,0,.65)
	game.survivor.yaw.rotation.y=0
	var prior_count:=s.items.size()
	game.queue_action(&"interact")
	await frames(78)
	check(s.opened.get("memory/0","")==memorial.fragment and s.items.size()==prior_count,"遇难者记录可翻查，没有额外物资")
	game.open_menu("journal")
	var listed:=false
	for label in game.ui.body.find_children("*","Label",true,false):
		if label.text==memorial.fragment:
			listed=true
	check(listed,"值守记录可复看遗物线索")
	game.survivor.position=District.BASE
	game.open_menu("base")
	check(not game.can_listen(),"未带齐记录无法等巡查")
	s.papers={"0:0":true,"0:1":true}
	game.guest.show()
	check(not game.can_listen(),"护送途中不能跳过时间")
	game.guest.hide()
	var enemy:=game.enemies[0]
	enemy.position=District.BASE+Vector3.LEFT*3.0
	enemy.alert=2
	check(not game.can_listen(),"被追击时不能跳过时间")
	enemy.alert=0
	check(game.can_listen(),"回到安全的电台可等下一次呼叫")
	game.choose("tune")
	check(game.dispatch_index()==1 and s.patrol_count()==0 and not s.can_report(),"推进到第二次呼叫不会增加巡查记录")
	game.choose("tune")
	check(game.dispatch_index()==2 and not game.can_listen(),"第三次呼叫后停止推进")
	s.clock=s.watch_seconds()
	game.choose("report")
	check(s.watch==0 and game.page=="base" and not s.can_report(),"听到车队不代表已完成巡查")
	s.events[game.dispatch_key(0)]=true
	s.events[game.dispatch_key(2)]=true
	check(s.can_report(),"完成两次巡查且监听开放后可以交班")
	close_test()
