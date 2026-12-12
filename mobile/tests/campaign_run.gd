extends SceneTree

const Campaign = preload("res://game/campaign.gd")
const State = preload("res://game/campaign_state.gd")
const District = preload("res://game/district.gd")
var game: Campaign
var path := "user://ember_test_%d.cfg" % Time.get_ticks_usec()
var failures := 0
var mode_standard := false

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, label: String) -> bool:
	if value:
		print("PASS ",label)
	else:
		printerr("FAIL ",label)
		failures+=1
	return value

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func run() -> void:
	mode_standard = "--standard" in OS.get_cmdline_user_args()
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	await frames(3)
	check(game.page=="title","标题是游戏入口")
	game.quick_start = not mode_standard
	game.start_run(true,314159)
	await frames(3)
	check(game.state.seed_value==314159 and game.enemies.size()==10,"建立固定种子周目")
	check(not game.player_pose.joints.has(null) and not game.enemies[0].figure.joints.has(null),"Blender 人物和感染者的四个步态关节")
	await walk_use(District.BASE+Vector3(-2,0,-2.35),"base")
	if not check(game.page=="base","走到油站电台"):
		close_test()
		return
	game.choose("claim")
	game.choose("field")
	for watch in 3:
		for j in game.state.RECORDS[watch].size():
			var place: String=game.state.RECORDS[watch][j]
			var id := "%s/%d"%[place,watch]
			var point := lookup(id)
			var ok := await visit_case(point)
			if not check(ok,"实际移动并搜刮 "+id):
				close_test()
				return
			if watch==0 and j==0:
				game.checkpoint()
				var restored := State.new()
				restored.save_path=path
				check(restored.restore() and restored.opened.has(id),"断点保存一次性容器")
				game.start_run(false)
				await frames(3)
				var count := game.state.items.size()
				game.queue_action(&"interact")
				await frames(140)
				check(game.state.items.size()==count,"读档后重复交互无新增掉落")
		if not await walk_use(District.BASE+Vector3(-2,0,-2.35),"base"):
			close_test()
			return
		if not check(game.page=="base","返回油站 "+str(watch)):
			close_test()
			return
		game.choose("field")
		if mode_standard:
			if not await standard_patrols(watch):
				close_test()
				return
		# 使用真实时钟和物理步进度过监听前的空档，不改写任务标记或时间。
		var ticks := 0
		while not game.state.can_report() and ticks<45000 and not game.state.ending:
			if game.state.bleed>0:
				game.queue_action(&"interact")
			fight()
			await physics_frame
			ticks+=1
		game.queue_action(&"interact")
		await frames(3)
		if not check(game.page=="base" and game.state.can_report(),"监听窗口开放"):
			close_test()
			return
		game.choose("report")
		if not check(game.page=="knock","夜间门外抉择"):
			close_test()
			return
		game.choose("gate/1" if game.guest_is_human() else "gate/0")
		await frames(2)
	check(game.page=="ending" and game.state.ending=="守住频段","从标题到三班结局")
	print("GAMEPLAY_SECONDS ",game.state.played)
	if mode_standard:
		check(game.state.played>=1800 and game.state.played<=2700,"标准路线时长范围")
	var restore := State.new()
	restore.save_path=path
	check(restore.restore() and restore.ending=="守住频段","通关结果可恢复")
	var other := State.new()
	other.begin(271828)
	var same := State.new()
	same.begin(314159)
	for i in 8:
		same.find_cache("比较/%d"%i,"加油站",1,false)
		other.find_cache("比较/%d"%i,"加油站",1,false)
	check(same.items!=other.items,"新周目的搜索结果会改变")
	other.lose_leader()
	check(not other.crew[0].alive and other.leader==1,"永久失联和领队交接")
	close_test()

func lookup(id: String) -> Dictionary:
	for p in game.district.points:
		if p.id==id:
			return p
	return {}

func standard_patrols(watch: int) -> bool:
	for task in [0,2]:
		var did: int = task
		while game.dispatch_index()<did:
			var restocked := false
			for site in range(1,6):
				var id := "%s/%d"%[District.NAMES[site],3+watch]
				if not game.state.opened.has(id):
					if not check(await visit_case(lookup(id)),"补充据点物资 "+id):
						return false
					restocked=true
					break
			if not restocked:
				if not game.at_base() and not await walk(District.BASE):
					return check(false,"巡查间返回据点")
				for tick in 180:
					fight()
					await physics_frame
		var point: Dictionary
		for p in game.district.points:
			if p.kind=="dispatch" and int(p.place)==game.dispatch_site(did):
				point=p
				break
		if not await walk_use(point.pos+Vector3(0,0,1.05),"巡查天线"):
			return false
		if not await walk_use(District.BASE+Vector3(-2,0,-2.35),"值班电台"):
			return false
		if not check(game.page=="base" and game.state.events.has(game.dispatch_key(did)),"完成巡查 "+str(did)):
			return false
		game.choose("field")
	return true

func fight() -> void:
	var best
	var nearest := 2.05
	for enemy in game.enemies:
		var d := game.survivor.position.distance_to(enemy.position)
		if d<nearest and enemy.visible_from(game.survivor.position+Vector3.UP,enemy.position+Vector3.UP):
			best=enemy
			nearest=d
	if best!=null:
		var dir: Vector3=best.position-game.survivor.position
		game.survivor.yaw.rotation.y=atan2(-dir.x,-dir.z)
		game.queue_action(&"attack")
	if game.state.bleed>0:
		game.queue_action(&"interact")

func walk(goal: Vector3) -> bool:
	var waypoints := PackedVector2Array()
	var index := 0
	var last_pos := game.survivor.position
	for tick in 6600:
		if game.page!="field":
			break
		var pos := game.survivor.position
		var here := Vector2(pos.x,pos.z)
		var dest := Vector2(goal.x,goal.z)
		if here.distance_to(dest)<.27:
			game.ui.touch.motion=Vector2.ZERO
			return true
		if tick==0 or tick%120==0:
			var a := game.district.walkable_cell(pos)
			var b := game.district.walkable_cell(goal)
			waypoints=game.district.navigation.get_point_path(a,b)
			index=1
			if tick>0 and last_pos.distance_to(pos)<.5:
				game.queue_action(&"dodge")
			last_pos=pos
		var next := dest
		while index<waypoints.size() and here.distance_to(waypoints[index])<.22:
			index+=1
		if index<waypoints.size():
			next=waypoints[index]
		var world_dir := (next-here).normalized()
		fight()
		var local := game.survivor.yaw.transform.basis.inverse()*Vector3(world_dir.x,0,world_dir.y)
		game.ui.touch.motion=Vector2(local.x,local.z)
		await physics_frame
	game.ui.touch.motion=Vector2.ZERO
	printerr("路线失败 ",goal," 当前 ",game.survivor.position," 生命 ",game.state.hp," 页面 ",game.page)
	return false

func walk_use(goal: Vector3, expected: String) -> bool:
	if not await walk(goal):
		check(false,"步行 "+expected)
		return false
	await frames(2)
	game.queue_action(&"interact")
	await frames(2)
	return true

func visit_case(point: Dictionary) -> bool:
	if not await walk(point.pos+Vector3(0,0,1.10)):
		return false
	for tick in 430:
		if game.state.opened.has(point.id):
			return true
		fight()
		if tick%12==0 and game.search_point.is_empty():
			game.queue_action(&"interact")
		await physics_frame
	printerr("搜刮失败 ",point.id," 交互 ",game.find_focus()," 页面 ",game.page)
	return false

func close_test() -> void:
	print("CAMPAIGN_TEST_OK" if failures==0 else "CAMPAIGN_TEST_FAILED")
	game.started=false
	for suffix in ["",".bak",".tmp"]:
		var file: String = path+str(suffix)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	quit(0 if failures==0 else 1)
