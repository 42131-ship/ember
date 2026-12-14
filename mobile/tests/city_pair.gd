extends "res://tests/city_run.gd"
## 两局使用相同开局。只改变第一天是否让车行提前去，余下的事由街区决定。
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
	var original:=game.state.events.supplies_v2.duplicate(true) as Dictionary
	var people:=game.city.story.d.plans.duplicate(true) as Array
	for pass_id in 2:
		var s:=game.state
		var d:=game.city.story.d
		if not check(s.seed_value==13 and original==s.events.supplies_v2 and people==d.plans,"两次清晨的搜点和人物计划相同"):
			close_test()
			return
		if not check(await base(),"回到值班台"):
			close_test()
			return
		await tap("claim")
		if pass_id==0:
			for step in 18:
				if not game.city.can_wait():break
				await tap("watch_city")
			if not check(d.rescue=="hurt","没有提前干预，苏晚在梧桐里遇险"):
				close_test()
				return
			await tap("field")
			for i in 4000:
				if d.rescue!="hurt":break
				fight()
				await physics_frame
			if not check(not s.crew[1].alive and d.couple=="missing" and d.cart=="flat","错过求救，苏晚失联，车也留在楼下"):
				close_test()
				return
			if not await base():
				close_test()
				return
			await snap("silence")
		else:
			await tap("channel")
			await tap("life/call")
			await snap("intervene")
			await tap("base")
		for day in 3:
			if not check(await finish_day(),"等到第 %d 晚"%(day+1)):
				close_test()
				return
			if day<2:
				await tap("settle")
				await tap("dest/next")
			else:
				await tap("outcome")
				await tap("dest/stay")
		if not check(game.page=="retell" and game.Tapes.recorded(s).size()==pass_id+1,"每次收台各保留一条结局"):
			close_test()
			return
		await snap("alone" if pass_id==0 else "together")
		if pass_id==0:
			await tap("same")
			await tap("relive")
		else:
			var result:String=game.Tapes.compare(s)
			print("COMPARE ",result)
			check(s.crew[1].alive and d.couple=="school" and "苏晚失联" in result and "五个人都还在" in result,"改一次选择，旧磁带能说出谁活了下来")
			await tap("title_save")
			await tap("tapes")
			await snap("archive")
	close_test()
