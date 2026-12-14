extends "res://tests/city_walks.gd"
## 互助车、卫生站、物主和信源均为当局真实落点，按普通玩家可见的提示作决定。

func run() -> void:
	var first:=5
	var route:="union"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):first=int(arg.get_slice("=",1))
		elif arg.begins_with("--route="):route=arg.get_slice("=",1)
		elif DisplayServer.get_name()!="headless":
			dest=arg
			graphics=true
	root.size=Vector2i(1152,648)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(4)
	game.city.requested=true
	game.start_run(true,first)
	await frames(4)
	var s:=game.state
	var c:=game.city.story
	var d:=c.d
	print("开局 ",first," 危机 ",d.crisis," 互助车 ",d.relief.at)
	if not check(await base(),"回到电台"):
		close_test()
		return
	await tap("claim")
	await tap("channel")
	await tap("life/call")
	await tap("life/promise")
	await tap("base")
	for i in 10:
		if d.relief.stage=="open" or not game.city.can_wait():break
		await tap("watch_city")
	if not check(d.relief.stage=="open" and game.city.street.props.mutual.visible,"互助车到站，值班台可以记方向"):
		close_test()
		return
	if d.crisis==2:
		var count:=0
		for light in game.district.room_lights:
			if not light.visible:count+=1
		check(count>0 and count<game.district.room_lights.size(),"只停一侧街区的照明")
	if d.crisis==0:check(game.district.weather.rain>=.69,"雨一直在下")
	await snap("standby")
	await tap("track/"+d.relief.at)
	if not check(await approach(d.relief.at,Vector3(.2,0,1.26),"vehicle"),"沿街找到布篷手推车"):
		close_test()
		return
	await snap("choice")
	await tap("life/relief_take")
	check(d.relief.stage=="taken" and c.has_delivery() and not game.city.street.props.mutual.visible,"领取最后一份，手推车撤摊")
	await tap("field")
	if not check(await visit("clinic","clinic"),"抵达卫生站"):
		close_test()
		return
	await tap("life/deliver")
	check(d.delivered.has("clinic") and not d.promised_day and d.radio==1,"把约定的物资送到卫生站")
	await tap("field")
	if not check(await base() and await finish_day(),"赶上第一天交班"):
		close_test()
		return
	await tap("settle")
	await tap("dest/next")
	await tap("field")
	if not check(await visit(d.lost.site,"parcel"),"找到保温袋"):
		close_test()
		return
	await tap("life/collect")
	await tap("field")
	if not check(d.lost.proof and await visit(d.goal,"owner"),"按证词找到订饭人"):
		close_test()
		return
	await tap("life/hand")
	if route=="move":
		await tap("life/fix")
		check(s.bag[2]>0,"为明天换路粮留一个零件")
	else:await tap("field")
	if not check(await base() and await finish_day(),"等到第二天交班"):
		close_test()
		return
	await tap("settle")
	await tap("dest/next")
	check(d.lost.verdict=="right" and d.signal.known,"收到票根、供货与核实通知的回话")
	await tap("channel")
	await snap("known")
	await tap("life/forward" if d.signal.authentic else "life/hold")
	await tap("base")
	if route=="move":
		await tap("repack")
		await tap("ration_out/2")
		await tap("field")
		if not check(await visit("kitchen","breakfast"),"带上昨晚存的零件找方姨"):
			close_test()
			return
		await tap("life/trade")
		await tap("field")
		if not check(await base() and s.stock[0]>=2,"换回两份真实路粮"):
			close_test()
			return
	if not check(await finish_day(),"第三天交班"):
		close_test()
		return
	await tap("outcome")
	await snap("union")
	if not check(c.route_reason("union").is_empty(),"车行、粥铺、老人与卫生站共同认可"):
		print("被挡住 ",d.rep," ",d.couple," ",c.route_reason("union"))
		close_test()
		return
	var kept:int=s.stock[0]
	var store:int=d.stores
	var seats:=c.staying()+c.supper_cost()
	await tap("dest/"+route)
	if route=="union":
		check(kept+store-s.stock[0]-d.stores==mini(kept+store,seats),"共同分餐只用双方真实余粮")
	if route=="move":check(s.stock[0]==maxi(0,kept-2-seats),"扣除两份路粮后分餐")
	check(game.page=="retell" and s.ending==c.OUTCOMES[route] and s.papers.is_empty(),"三天零单据实走结局 "+s.ending)
	await snap("community")
	for i in 3:game.checkpoint()
	check(game.Tapes.recorded(s).size()==1,"同一结局反复保存只有一卷磁带")
	await tap("title_save")
	await tap("modes")
	await tap("new")
	await tap("begin")
	check(not game.city.active() and game.Tapes.recorded(game.state).size()==1 and game.state.watch_seconds()==720,"标准模式保留旧磁带，运行独立规则")
	close_test()
