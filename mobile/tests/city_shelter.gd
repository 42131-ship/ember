extends "res://tests/city_run.gd"
## 门窗、开局和回家都走真实物理步进，进度只保存在测试档。另放一个受控的追逐者检查门槛。
const Room=District.Refuge
const Traces=preload("res://game/city_traces.gd")

func bowls() -> int:
	var count:=0
	for bowl in game.district.refuge.food:count+=int(bowl.visible)
	return count

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	graphics=not args.is_empty() and DisplayServer.get_name()!="headless"
	if graphics:dest=args[0]
	root.size=Vector2i(1152,648)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(6)
	var h=game.district.refuge
	check(bowls()==4 and h.food.size()==5,"标题四碗有饭，一碗空着")
	await tap("life_start")
	var s:=game.state
	var district:=game.district
	var near:=Room.ENTRY-Vector3(0,0,2.31)
	var far:=Room.ENTRY+Vector3(0,0,2.41)
	check(game.at_base() and game.survivor.sheltered and district.weather.inside,"开场已在营业室，顶棚遮雨")
	check(h.amount==0 and not district.clear_line(near,far),"开局门已合上，视线不能穿过")
	check(not district.clear_line(near+Vector3.LEFT*2.3,far+Vector3.LEFT*2.3),"封窗阻隔视线")
	check(not game.open_spawn(Room.SPAWN,0) and not game.open_spawn(Room.SEAT,0),"追兵不会生成在室内")
	check(game.ui.touch.simple and not game.ui.touch.interact_ready,"教学开始只亮摇杆")
	face(Room.ENTRY)
	await frames(40)
	await snap("gate")
	await frames(345)
	check(game.state.clock==0,"在屋内看门、听敲击，街上没有错过约定")
	if not check(await walk(Room.SEAT),"从室内走到电台"):
		close_test()
		return
	face(Room.RADIO)
	await frames(14)
	game.interact()
	await frames(4)
	await tap("first/other")
	await snap("other")
	game.go_back()
	await frames(4)
	check(game.page=="first_contact" and s.items.count(0)==1,"换个办法后能返回原话，不重复领用")
	await tap("first/walk")
	await frames(405)
	check(game.ui.message.text.contains("敲门") and s.clock==0,"停在屋里时追加门声和转头提示")
	test_paused=true
	game.go_back()
	await tap("title_save")
	await tap("continue")
	test_paused=false
	await frames(4)
	check(game.city.First.stage(game)=="walk" and h.amount==0,"再开应用后保留室内承诺和门")
	if not check(await walk(Room.ENTRY-Vector3(0,0,.41)),"两扇门可从屋里接近"):
		close_test()
		return
	await frames(22)
	face(far)
	check(h.amount==1 and district.clear_line(near,far),"走近时门卫开门，视线通向雨棚")
	await snap("open")
	game.checkpoint()
	game.start_run(false)
	await frames(4)
	check(h.amount==1 and h.blocker.collision_layer==0,"门槛读档不把人挤进门里")
	if not check(await walk(Room.OUTSIDE+Vector3(0,0,2.6)),"走出营业室"):
		close_test()
		return
	await frames(115)
	face(Room.ENTRY)
	check(not game.at_base() and game.state.clock>0 and not game.ui.touch.simple,"出门后才走时和显示完整按键")
	check(h.amount==0 and not district.clear_line(near,far),"离开后门自动合上")
	await snap("outside")
	face(Room.AMBUSH)
	await snap("street")
	check(game.city.story.d.get("street_sound",false),"第一条街的空罐声只触发一次")
	if not check(await walk(Room.SEAT),"从街上回到屋内"):
		close_test()
		return
	await frames(110)
	check(h.amount==0 and game.at_base() and h.blocker.collision_layer==1,"回到桌前，门闩复位")
	var before:=game.state.hp
	var intruder=game.enemies[0]
	intruder.position=far
	intruder.hear(Room.SEAT,22)
	await frames(162)
	check(not Room.contains(intruder.position) and game.state.hp==before and not intruder.observed,"追兵到门外看不见屋内人")
	intruder.set_physics_process(false)
	intruder.position=far
	game.survivor.position=Room.ENTRY-Vector3(0,0,1)
	await frames(34)
	check(h.amount==1 and intruder.test_move(intruder.global_transform,near-far),"门打开仍保留拦阻追兵的门槛")
	game.survivor.position=Room.SEAT
	await frames(54)
	game.state.stock[0]=5
	h.meal(game.state)
	check(bowls()==5,"存粮追加一份，第五碗装上饭")
	game.state.events.city.sheltered=2
	h.meal(game.state)
	check(bowls()==3,"先给两个留宿者分饭")
	var all_found:=true
	for id in game.state.events.supplies_v2:
		var key:=str(id).get_slice("-",0)
		all_found=all_found and Traces.ECHOES.has(key) and Traces.empty(id,13)==Traces.empty(id,13)
	check(all_found and Traces.ECHOES.size()==26,"所有搜点都有相应空搜细节，读档稳定")
	test_paused=true
	game.go_back()
	await tap("title_save")
	await tap("modes")
	await tap("teach_again")
	await tap("title")
	await tap("continue")
	await frames(3)
	check(game.city.First.stage(game)=="walk","取消教学重开不覆盖原局")
	game.go_back()
	await tap("title_save")
	await tap("modes")
	await tap("teach_again")
	await tap("begin")
	await frames(5)
	check(game.city.First.stage(game)=="radio" and not game.state.home_owned and game.state.stock[0]==4,"可以主动重听教学，重新清点四份饭")
	close_test()
