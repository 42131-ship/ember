extends "res://tests/campaign_run.gd"

const CENTER: Vector3 = District.CENTERS[1]
const DOOR := CENTER+District.LOADING_DOOR
const CACHE := "超市/0"
const LISTENER := "test/chime"
const DEFAULT_SEED := 314159
var run_seed := DEFAULT_SEED
var capture_dir := ""

func tap(button: Control) -> void:
	await frames(4)
	game.ui.scroll.ensure_control_visible(button)
	await frames(3)
	var at := button.get_global_rect().get_center()
	if not game.ui.scroll.get_global_rect().has_point(at):
		check(false,"滚动后按钮仍不可见："+str(button.get_meta("choice","")))
		return
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position=at
		event.index=0
		event.pressed=down
		root.push_input(event,true)
		await frames(2)

func click(id: String) -> bool:
	await frames(4)
	for button in game.ui.body.get_children():
		if button.get_meta("choice","")==id and not button.disabled:
			await tap(button)
			return true
	return check(false,"缺少可用按钮 "+id+" / "+game.page)

func shot(id: String) -> void:
	if capture_dir.is_empty():
		return
	for i in 3:
		await process_frame
		RenderingServer.force_draw(false)
	check(root.get_texture().get_image().save_jpg(capture_dir+"/"+id+".jpg",.93)==OK,"保存游戏画面 "+id)

func depart() -> bool:
	if not await click("modes"):return false
	if not await click("quick"):
		return false
	if game.page=="confirm":
		await click("begin")
	print("SEED ",game.state.seed_value)
	if not await walk_use(District.BASE+Vector3(-2,0,-2.35),"值班电台"):
		return false
	if not check(game.page=="base","走到油站接班"):
		return false
	await click("claim")
	await click("field")
	return check(game.state.items.count(0)==1,"新周目领到一卷绷带")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			run_seed = arg.get_slice("=",1).to_int()
		else:
			capture_dir = arg
	path="user://ember_routes_%d_%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(5)
	# 保留实际菜单开局。默认回归可复现，抽测时传 --seed=N 并记录各局种子。
	seed(run_seed)
	print("MARKET_RUN_SEED ",run_seed)
	if await depart():
		await front_route()
	for branch in ["wrapped","dropped"]:
		game.open_menu("pause")
		await click("title_save")
		if not check(game.page=="title","滚动到暂停末项并返回标题："+branch):break
		if await depart():
			await alley_route(branch)
	game.started=false
	print("MARKET_ROUTES_OK" if failures==0 else "MARKET_ROUTES_FAILED")
	close_test()

func front_route() -> void:
	var departed := game.state.played
	if not check(await walk(CENTER+Vector3(0,0,8.2)),"走到临街雨棚"):
		return
	game.survivor.yaw.rotation.y=0
	await shot("front")
	if not check(await walk(CENTER+Vector3(0,0,3.6)),"从前门穿进卖场"):
		return
	check(await visit_case(lookup(CACHE)) and game.state.papers.has("0:0"),"正门拿到配给单")
	print("前门取件用时 ",snappedf(game.state.played-departed,.1))
	check(not game.state.events.has("market_chime"),"前门不触发后门铁罐")
	await return_to_radio()

func alley_route(branch: String) -> void:
	var departed := game.state.played
	for waypoint in [Vector3(-4,0,29),CENTER+Vector3(9.5,0,1),CENTER+Vector3(9.4,0,-7.0),DOOR+Vector3(0,0,-1.4)]:
		if not check(await walk(waypoint),"走通卸货巷 "+str(waypoint)):
			return
	game.survivor.yaw.rotation.y=PI
	game.survivor.model.rotation.y=PI
	game.refresh_hud()
	check(game.focus.get("kind")=="chime","从巷内能看见铁罐提示")
	# 有些种子到门前已经打倒了附近唯一的感染者。两条支线在走过的巷口放同一个
	# 听者，只停用移动与碰撞，仍由游戏的墙体衰减、听力与存档流程处理铁罐声。
	game.spawn(LISTENER,0,CENTER+Vector3(9.4,0,-7),{"seed":42})
	if not check(game.enemies.back().tag==LISTENER,"卸货巷有固定听者"): return
	var listener := game.enemies.back() as Campaign.Enemy
	listener.process_mode = Node.PROCESS_MODE_DISABLED
	listener.collision_layer = 0
	listener.hide()
	if branch=="wrapped":
		await shot("alley")
		game.queue_action(&"interact")
		await frames(4)
		if not check(game.page=="chime","触摸解绳出现代价选择"):
			return
		await shot("choice")
		await click("field")
		check(not game.state.events.has("market_chime") and game.state.items.count(0)==1,"退回巷中保留绳与绷带")
		game.queue_action(&"interact")
		await frames(4)
		await click("wrap_chime")
		check(game.state.items.count(0)==0,"安静解绳只消耗一卷绷带")
	# 在门洞前后贴近正中行走，穿过碰撞墙缺口。
	if not check(await walk(DOOR+Vector3(0,0,1.22)),"从卸货门跨入库房"):
		return
	check(game.state.events.get("market_chime","")==branch,"门槛结果 "+branch)
	# 取解绳/落罐当帧保存的现场，不用跨门一米后可能被视线和脚步覆盖的实时目标。
	var snapshot: Dictionary = game.state.events.population.list
	var ear: Dictionary = snapshot.get(LISTENER,{})
	check(not ear.is_empty(),"门槛检查点包含固定听者")
	var heard_door: bool = not ear.is_empty() and ear.alert>0 and ear.mode=="循声" and DOOR.is_equal_approx(ear.last_known)
	check(heard_door==(branch=="dropped"),"固定听者只在落罐时循声追踪门口："+branch)
	game.enemies.erase(listener)
	listener.queue_free()
	if branch=="dropped":
		check(game.state.items.count(0)==1,"直接穿过保留绷带")
		var natural := 0
		var still_tracking := 0
		for enemy in game.enemies:
			var saved: Dictionary = snapshot.get(enemy.tag,{})
			if not saved.is_empty() and saved.alert>0 and saved.mode=="循声" and DOOR.is_equal_approx(saved.last_known):
				natural+=1
			if enemy.alert>0 and enemy.last_known.distance_to(DOOR)<.1:
				still_tracking+=1
		print("CHIME fixed=",heard_door," natural_at_drop=",natural," after_walk=",still_tracking)
		if run_seed==DEFAULT_SEED:
			check(natural>0,"默认种子下自然生成的感染者也循声追踪门口")
	game.checkpoint()
	var count := game.state.items.size()
	game.start_run(false)
	await frames(4)
	check(not game.district.market_chime.visible and game.state.items.size()==count,"续档后绳已取下且库存一致")
	check(await visit_case(lookup(CACHE)) and game.state.papers.has("0:0"),"后巷到达同一配给柜")
	print("后巷取件用时 ",branch," ",snappedf(game.state.played-departed,.1))
	await return_to_radio()

func return_to_radio() -> void:
	await walk_use(District.BASE+Vector3(-2,0,-2.35),"油站返程")
	check(game.page=="base" and game.state.papers.has("0:0"),"携记录返回电台")
	if game.page=="base":
		await click("field")
