extends "res://tests/city_walks.gd"
## 只给一个固定开局。让同伴自行出门，在求救期间暂停、存档、结束进程内的本局再从菜单接续。

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	graphics=not args.is_empty() and DisplayServer.get_name()!="headless"
	if graphics:dest=args[0]
	root.size=Vector2i(1152,648)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(4)
	game.city.requested=true
	game.start_run(true,13)
	await frames(4)
	var s:=game.state
	var story:=game.city.story
	var d:=story.d
	if not check(await base(),"暴雨中接通油站"):
		close_test()
		return
	await tap("claim")
	await tap("repack")
	await tap("ration_out/0")
	await tap("ration_out/1")
	check(s.stock[0]==3 and s.bag[0]==1 and s.stock[1]==0 and s.bag[1]==1,"领用从仓内逐件扣减")
	await snap("repack")
	await tap("ration_in/0")
	game.go_back()
	await frames(4)
	check(game.page=="base" and s.stock[0]==4 and s.bag[0]==0 and s.stock[1]==1 and s.bag[1]==0,"返回电台自动归还剩余领用物资")
	var saw_trip:=false
	for i in 18:
		if d.rescue=="hurt" or not game.city.can_wait():break
		await tap("watch_city")
		if d.rescue=="out":
			saw_trip=true
			await snap("depart")
			check(game.buddy_index()<0 and not game.buddy.visible and d.cart=="crew","自行出门的同伴不能同时跟在身边")
	if not check(saw_trip and d.rescue=="hurt" and d.job_end-d.sec==62 and not game.city.can_wait(),"救援一开始就停止守候"):
		print("停在 ",s.clock," ",d.rescue," ",game.city.wait_block())
		close_test()
		return
	await snap("distress")
	await tap("field")
	await frames(46)
	test_paused=true
	var then:=s.clock
	var left:int=d.job_end-d.sec
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(90)
	check(game.page=="pause" and s.clock==then and left==d.job_end-d.sec,"后台暂停不消耗救援时间")
	await tap("title_save")
	await tap("continue")
	test_paused=false
	d=story.d
	check(absf(s.clock-then)<.35 and d.job_end-d.sec>=left-1 and d.rescue=="hurt" and game.buddy_index()<0,"恢复后只有一个受伤的苏晚")
	if not check(await approach("flat",Vector3(.15,0,1.24),"hurt"),"从电台实走至红被单下"):
		close_test()
		return
	await snap("help")
	var before:int=s.crew[1].hp
	await tap("life/aid")
	await frames(4)
	check(d.rescue=="done" and d.couple=="school" and s.crew[1].alive and s.crew[1].hp>=before,"把苏晚和老人接应下来")
	check(game.buddy_index()==1 and game.buddy.visible and game.buddy.position.distance_to(game.survivor.position)<3 and d.team.is_empty(),"同伴只在救援现场归队一次")
	await snap("rescued")
	game.checkpoint()
	game.start_run(false)
	await frames(4)
	check(story.d.rescue=="done" and not story.do_action("flat","aid") and game.buddy_index()==1,"重进后不能重复救援")
	test_paused=true
	game.go_back()
	await tap("title_save")
	await tap("modes")
	await tap("quick")
	await tap("title")
	await tap("continue")
	check(game.city.active() and game.state.seed_value==13,"取消覆盖保留街坊存档")
	game.open_menu("pause")
	await tap("title_save")
	await tap("modes")
	await tap("quick")
	await tap("begin")
	check(not game.city.active() and not game.city.street.visible and not game.district.weather.rainy_city and game.state.watch_seconds()==90.0,"切回快速值守，街坊、天气和时长复位")
	close_test()
