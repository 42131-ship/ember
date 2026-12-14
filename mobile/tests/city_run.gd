extends "res://tests/campaign_run.gd"
## 同一批触控输入可在无窗口回归或有画面录制中使用。使用独立临时存档。
var dest:=""
var test_paused:=false
var graphics:=false
var markers:=[]
var snapshots:=false

func _process(_dt:float) -> bool:
	if not test_paused and is_instance_valid(game) and game.started and game.page=="pause":
		game.choose("field")
	return false

func snap(id:String) -> void:
	if not graphics:return
	for i in 4:await process_frame
	RenderingServer.force_draw(false)
	var image:=root.get_texture().get_image()
	check(image.save_jpg(dest+"/"+id+".jpg",.945)==OK,"保留画面 "+id)
	print("FRAME ",id," ",Engine.get_process_frames()," DRAW ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func press(p:Vector2,down:bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=1
	event.position=p
	event.pressed=down
	root.push_input(event,true)

func tap(id:String) -> bool:
	await frames(3)
	var option:Button
	for widget in game.ui.body.find_children("*","Button",true,false):
		if widget.get_meta("choice","")==id and not widget.disabled:
			option=widget
			break
	if not is_instance_valid(option):
		check(false,"菜单中找不到 "+id+" "+game.page)
		return false
	game.ui.scroll.ensure_control_visible(option)
	await frames(3)
	var at:=option.get_global_rect().get_center()
	if not game.ui.scroll.get_global_rect().has_point(at):
		check(false,"按钮移出可见区域 "+id)
		return false
	press(at,true)
	await frames(2)
	press(at,false)
	await frames(4)
	return true

func approach(place:String,offset:Vector3,photo:="") -> bool:
	var point:Vector3=game.city.street.sites[place]
	var here:Vector3=point+offset
	if photo!="" and graphics:
		if not await walk(here+offset.normalized()*3.0):return false
		face(point)
		await frames(16)
		await snap(photo)
	if not await walk(here):return false
	face(point)
	await frames(3)
	var selected:=game.find_focus()
	print("VISIT ",place," ",game.survivor.position," 目标 ",point," 选中 ",selected.get("id",""))
	if selected.get("site","")!=place:
		return false
	game.queue_action(&"interact")
	await frames(3)
	return game.page=="neighbour" and game.city.place==place

func face(p:Vector3) -> void:
	var diff:=p-game.survivor.position
	game.survivor.yaw.rotation.y=atan2(-diff.x,-diff.z)
	game.survivor.model.rotation.y=game.survivor.yaw.rotation.y
	game.survivor.pitch.rotation.x=-.15

func base() -> bool:
	if not await walk_use(District.Refuge.SEAT,"值班台"):return false
	return game.page=="base"

func finish_day() -> bool:
	var s:=game.state
	for i in 24:
		if game.page!="base":return false
		if game.city.story.d.resident=="waiting":
			await tap("channel")
			await tap("life/deny")
			await tap("base")
		if s.can_report():return true
		if not game.city.can_wait():
			print("守候暂停 ",s.clock," ",game.city.wait_block()," / ",game.city.settle_block()," ",game.city.story.d.signal)
			for enemy in game.enemies:
				if enemy.alert>0:print("附近动静 ",enemy.position.distance_to(game.survivor.position)," ",enemy.alert)
			return false
		await tap("watch_city")
	return false

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	graphics=not args.is_empty() and DisplayServer.get_name()!="headless"
	if graphics:dest=args[0]
	root.size=Vector2i(1152,648)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(5)
	await snap("title")
	await tap("life_start")
	if not check(game.page=="field" and game.city.active(),"从标题点按进入街坊生存"):
		close_test()
		return
	print("DAY ",game.state.seed_value," ",game.city.street.sites)
	# 另开同一固定开局，方便复查多台机器上的交互。
	game.city.requested=true
	game.start_run(true,3)
	await frames(4)
	var c:=game.city.story
	var s:=game.state
	if not check(await base(),"走到电台"):
		close_test()
		return
	await tap("claim")
	await snap("base")
	await tap("channel")
	await snap("channel")
	await tap("life/pledge")
	check(c.d.pledge=="self" and game.page=="channel","触屏向杜姨作出承诺")
	await tap("letters")
	await snap("letters")
	check(await tap("track/shop") and game.page=="field" and c.d.goal=="shop","从来信簿选方向，返回街区")
	if not check(await approach("shop",Vector3(1.22,0,.1),"garage"),"走到修车铺和贺师傅谈话"):
		close_test()
		return
	await snap("loan")
	var parked:Vector3=game.city.street.props.cart.position
	await tap("life/borrow")
	check(c.d.cart=="player" and game.city.street.props.cart.position.is_equal_approx(parked),"借到三轮，车仍停在眼前")
	await tap("life/fix")
	check(game.page=="field" and s.bag[2]==1,"补内胎取得一个真实零件")
	game.checkpoint()
	game.start_run(false)
	await frames(5)
	check(game.city.active() and c.d.cart=="player" and c.d.pledge=="self" and s.bag[2]==1,"退出后借车、承诺、物资一致")
	if not check(await approach("flat",Vector3(-.3,0,1.21),"quilt"),"沿街找到梧桐里红被单"):
		close_test()
		return
	check(game.city.street.props.cart.position.distance_to(parked)>8 and game.city.street.props.cart.position.distance_to(game.survivor.position)<5,"借来的三轮沿街走到梧桐里")
	await snap("family")
	await tap("life/escort")
	check(c.d.couple=="escort" and game.page=="field","接老人下楼")
	if not check(await approach("kitchen",Vector3(-1.36,0,.12),"breakfast"),"护送到早餐铺"):
		close_test()
		return
	if not game.city.street.escort_near():
		game.field()
		await frames(205)
		game.interact()
		await frames(3)
	print("Escort gap ",game.city.street.escort_pos.distance_to(game.survivor.position))
	await snap("food")
	await tap("life/school")
	await tap("life/porridge")
	await tap("life/trade")
	check(c.d.couple=="school" and s.bag[0]==4 and s.bag[2]==0 and c.d.gift==0,"护送、换粮、库存三者一致")
	await tap("field")
	if not check(await base(),"回台交存"):
		close_test()
		return
	check(s.stock[0]==8 and s.bag[0]==0,"八份口粮已入库")
	await tap("channel")
	await tap("life/invite")
	await tap("base")
	while c.d.resident=="none" and s.clock<200:
		if not game.city.can_wait():break
		await tap("watch_city")
	check(c.d.resident=="waiting","广播收留承诺引来访客，守候没有越过决策时刻")
	await tap("channel")
	await snap("visitor")
	await tap("life/accept")
	await tap("base")
	for day in 3:
		if not check(await finish_day(),"守候到第 %d 天交班，未要求固定单据"%[day+1]):
			print("STOP ",game.page," ",s.clock," ",game.city.settle_block())
			close_test()
			return
		check(s.phase()==3 and game.enemies.all(func(enemy):return enemy.night),"守候也会入夜")
		if day<2:
			await tap("settle")
			await snap("evening"+str(day))
			await tap("dest/next")
			if not check(s.watch==day+1 and game.page=="base","分餐进入下一天"):break
		else:
			await tap("outcome")
			await snap("routes")
			await tap("dest/stay")
	check(s.ending==("各自谋生" if c.d.famine>=2 else "守住门灯") and game.page=="retell" and s.papers.is_empty(),"三天不靠固定清单完成留守结局")
	await snap("outcome")
	await tap("title_save")
	await tap("continue")
	check(game.page=="retell" and s.ending==("各自谋生" if c.d.famine>=2 else "守住门灯"),"结局重读")
	await tap("same")
	await tap("relive")
	check(game.state.seed_value==3 and game.city.story.d.cart=="shop" and game.state.opened.is_empty(),"同一开局重新选择")
	close_test()
