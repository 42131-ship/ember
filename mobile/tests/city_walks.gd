extends "res://tests/city_run.gd"
## 整局只在新开局时固定种子。跨班靠油站守候，街坊、物资和敌人都来自正式工程。

func visit(site:String,photo:String) -> bool:
	var v:Vector3=game.city.street.sites[site]
	var nav:=game.district.navigation
	var from_here:Vector2i=game.district.walkable_cell(game.survivor.position)
	var best:=INF
	var offset:=Vector3.ZERO
	for x in range(-1,2):
		for z in range(-1,2):
			var diff:=Vector3(x,0,z)
			if diff==Vector3.ZERO:continue
			var goal:Vector3=v+diff
			var cell:=Vector2i(roundi(goal.x),roundi(goal.z))
			if nav.is_point_solid(cell) or not game.district.clear_line(goal,v):continue
			var route:=nav.get_id_path(from_here,cell)
			if route.is_empty():continue
			var cost:=float(route.size())+diff.length()
			if cost<best:
				best=cost
				offset=diff
	if not offset.is_finite() or is_inf(best):return false
	print("ROUTE ",site," ",v+offset)
	if not await walk(v+offset):return false
	face(v)
	await frames(8)
	await snap(photo+"_street")
	if game.find_focus().get("site","")!=site:
		print("未对准 ",game.find_focus().get("id",""))
		return false
	game.queue_action(&"interact")
	await frames(4)
	await snap(photo)
	return game.page=="neighbour"

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	var first:=2
	for arg in args:
		if arg.begins_with("--seed="):first=int(arg.get_slice("=",1))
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
	var story:=game.city.story
	var s:=game.state
	var d:=story.d
	print("开局 ",first," 饭盒 ",d.lost.site," 传单 ",d.signal.site," 收条 ",d.lost.owner," 真伪 ",d.signal.authentic)
	if not check(await base(),"接上油站电台"):
		close_test()
		return
	await tap("claim")
	await tap("channel")
	await tap("life/call")
	await tap("base")
	if not check(await finish_day() and d.couple=="school","委托贺师傅接人并等待回信"):
		close_test()
		return
	check(d.gift==0,"车行出力，两碗粥留给贺师傅")
	await tap("settle")
	await tap("dest/next")
	await snap("second")
	await tap("field")
	if not check(await visit(d.lost.site,"lost"),"抵达饭盒所在地"):
		close_test()
		return
	await tap("life/collect")
	check(d.lost.stage=="carried" and d.lost.proof,"杜姨的证词与保温袋一致")
	game.checkpoint()
	game.start_run(false)
	await frames(4)
	d=story.d
	check(d.lost.stage=="carried" and story.actions(d.lost.site).is_empty(),"代管状态跨存档，原地不再有饭袋")
	if not check(await base(),"带回饭盒"):
		close_test()
		return
	await tap("channel")
	await tap("life/keep_food")
	await tap("base")
	if not check(await finish_day(),"第二晚开台"):
		close_test()
		return
	await tap("settle")
	await tap("dest/next")
	check(d.signal.known==false and d.lost.verdict=="kept","前一晚的选择影响第三天的消息")
	await snap("third")
	await tap("field")
	if not check(await visit(d.signal.site,"notice"),"走到改道传单的原件旁"):
		close_test()
		return
	await tap("life/read_date")
	await snap("date")
	await tap("field")
	check(d.signal.known and not d.signal.authentic,"现场查出是过期传单")
	if not check(await base(),"核对原件后返回油站"):
		close_test()
		return
	await tap("channel")
	await tap("life/forward")
	check(d.signal.stage=="forwarded","发出未经更正的通知")
	await tap("life/correct")
	await tap("base")
	if not check(await finish_day() and "幸好" in d.signal.outcome,"在送信人离开前赶上更正"):
		print("第三晚 ",s.clock," ",d.signal," ",game.page)
		close_test()
		return
	await tap("outcome")
	await tap("dest/stay")
	await snap("outcome")
	check(game.page=="retell" and game.Tapes.recorded(s).size()==1,"只生成一条旧磁带")
	await tap("title_save")
	game.city.requested=false
	await tap("tapes")
	await snap("tapes")
	await tap("tape/0")
	await tap("relive")
	check(game.state.seed_value==first and game.city.active() and game.city.story.d.lost.stage=="unopened","旧磁带可从相同周目的清晨再来")
	check(game.Tapes.recorded(game.state).size()==1 and game.state.stock[0]==4,"历史保留，食物与能力重新开始")
	close_test()
