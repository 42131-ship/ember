extends "res://tests/campaign_run.gd"

const CENTER: Vector3 = District.CENTERS[1]
const DOOR := CENTER+District.LOADING_DOOR
const CACHE := "超市/0"
var capture_dir := ""

func tap(button: Control) -> void:
	await frames(4)
	var at := button.get_global_rect().get_center()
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
	return check(false,"缺少可用按钮 "+id)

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
	if not await walk_use(District.BASE+Vector3(-2,0,-2.35),"值班电台"):
		return false
	if not check(game.page=="base","走到油站接班"):
		return false
	await click("claim")
	await click("field")
	return check(game.state.items.count(0)==1,"新周目领到一卷绷带")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		capture_dir=args[0]
	path="user://ember_routes_%d.cfg"%Time.get_ticks_usec()
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(5)
	if await depart():
		await front_route()
	for branch in ["wrapped","dropped"]:
		game.open_menu("pause")
		await click("title_save")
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
	if branch=="dropped":
		check(game.state.items.count(0)==1,"直接穿过保留绷带")
		var heard := false
		for enemy in game.enemies:
			if enemy.alert>0 and enemy.last_known.distance_to(DOOR)<.1:
				heard=true
		check(heard,"铁罐声确实改变附近感染者的追踪目标")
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
