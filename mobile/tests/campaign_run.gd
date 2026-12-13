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
	var run_id:=314159
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--seed="):
			run_id=maxi(1,value.get_slice("=",1).to_int())
	print("SEED ",run_id)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	await frames(3)
	check(game.page=="title","标题是游戏入口")
	game.quick_start = not mode_standard
	game.start_run(true,run_id)
	await frames(3)
	check(game.state.seed_value==run_id and game.enemies.size()>=8,"建立固定种子周目")
	check(game.player_pose.right_hand>=0 and game.player_pose.skeleton.get_bone_count()>=20 and game.enemies[0].figure.skeleton.get_bone_count()>=50 and game.enemies[0].figure.clips.has_animation("rush"),"幸存者蒙皮骨架、持械手骨与感染者步态关节")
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
	check(same.events.supplies_v2!=other.events.supplies_v2,"新周目的搜索结果会改变")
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
			for id in ["S1-1","S2-1","S4-1","S10-1","S6-1","S5-1"]:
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
	var nearest := 1.86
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
		if game.page=="pause":
			await process_frame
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
	# 站在能看清正面的空地，避免走进斜倒货架、墙体或另一个陈列柜。
	var destination:=Vector3.INF
	var score:=INF
	var at:Vector3=point.pos
	var cell:=Vector2i(roundi(at.x),roundi(at.z))
	for x in range(cell.x-2,cell.x+3):
		for z in range(cell.y-2,cell.y+3):
			var stand:=Vector3(x,0,z)
			var cost:=stand.distance_to(at+Vector3(0,0,1))
			if cost>=score or stand.distance_to(at)>1.62 or game.district.navigation.is_point_solid(Vector2i(x,z)):
				continue
			if game.district.clear_line(stand,at):
				destination=stand
				score=cost
	if not destination.is_finite():
		printerr("找不到落脚点 ",point.id)
		return false
	if not await walk(destination):
		return false
	var started_search:=""
	var attempts:=0
	for tick in 850:
		if not game.search_point.is_empty() and started_search!=game.search_point.id:
			started_search=game.search_point.id
			attempts+=1
		elif game.search_point.is_empty():
			started_search=""
		if game.state.opened.has(point.id):
			if attempts>1:
				print("重新搜寻 ",point.id," 开始搜寻次数 ",attempts)
			return true
		fight()
		if game.page=="swap":
			game.choose("field")
			return true
		if tick%60==0 and game.survivor.position.distance_to(at)>1.81:
			if not await walk(destination):
				return false
		if tick%12==0 and game.search_point.is_empty() and game.attack_wait<=0:
			var facing:Vector3=point.pos-game.survivor.position
			game.survivor.yaw.rotation.y=atan2(-facing.x,-facing.z)
			game.queue_action(&"interact")
		await physics_frame
	printerr("搜刮失败 ",point.id," 交互 ",game.find_focus()," 页面 ",game.page," 目标 ",point.pos," 站位 ",destination," 实际 ",game.survivor.position," HP ",game.state.hp," 交互提示 ",game.ui.hint.text," 对象 ",game.enemies.size()," 尝试 ",attempts," 进度 ",game.search_elapsed," 伤情 ", game.state.bleed)
	return false

func close_test() -> void:
	print("CAMPAIGN_TEST_OK" if failures==0 else "CAMPAIGN_TEST_FAILED")
	game.started=false
	for suffix in ["",".bak",".tmp"]:
		var file: String = path+str(suffix)
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	quit(0 if failures==0 else 1)
