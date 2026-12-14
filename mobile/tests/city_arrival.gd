extends "res://tests/city_run.gd"
## 从空档标题开始。到接听为止仅凭题面给的左摇杆和右侧交互键操作，检验提示是否真的可执行。
var approach_kind:="walk"

func end_test() -> void:
	close_test()

func display_ok(id:String) -> void:
	await frames(4)
	var header:=game.ui.header.get_global_rect()
	var area:=game.ui.safe.get_global_rect()
	check(area.grow(2).encloses(header) and not header.intersects(game.ui.scroll.get_global_rect()),id+" 标题与菜单不重叠")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--choice="):approach_kind=arg.get_slice("=",1)
		elif DisplayServer.get_name()!="headless":
			dest=arg
			graphics=true
	root.size=Vector2i(1152,648)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(7)
	check(not game.has_save and game.page=="title" and game.ui.first_button.get_meta("choice","")=="life_start","无存档时只突出第一通呼救")
	await display_ok("首次进入")
	await snap("cover")
	seed(190222)
	await tap("life_start")
	var ui:=game.ui
	var c:=game.city
	var s:=game.state
	var d:=c.story.d
	check(game.page=="field" and c.First.stage(game)=="radio" and ui.touch.lesson=="move","新游戏直接到油站，摇杆有引导")
	await frames(210)
	check(s.clock==0 and d.sec==0 and d.rescue=="idle" and not s.home_owned,"学习时没有错过约定")
	await snap("move")
	if approach_kind=="skip":
		test_paused=true
		game.go_back()
		await tap("skip_guide")
		await frames(45)
		check(ui.touch.lesson=="" and s.clock>.5 and game.page=="field","可跳过首次移动提示，时间继续")
		if not check(await base(),"收起后照常进入值班台"):
			end_test()
			return
		await tap("claim")
		check(s.home_owned and game.page=="base" and d.pledge=="","跳过不代替玩家承诺")
		end_test()
		return
	var stick:=ui.touch.global_position+Vector2(88,ui.touch.size.y-86)
	press(stick,true)
	var drag:=InputEventScreenDrag.new()
	drag.index=1
	drag.position=stick+Vector2(0,-54)
	drag.relative=Vector2(0,-54)
	root.push_input(drag,true)
	for step in 68:
		await physics_frame
		if ui.touch.lesson=="interact":break
	press(stick,false)
	await frames(11)
	print("FIRST ",s.seed_value," ",game.survivor.position," ",ui.objective.text," ",ui.touch.interact_caption)
	if not check(game.find_focus().get("kind","")=="home" and ui.touch.interact_caption=="接听" and ui.touch.lesson=="interact","只向上推摇杆即能接听"):
		end_test()
		return
	await snap("interact")
	var use:=ui.touch.global_position+ui.touch.button_position(0)
	press(use,true)
	await frames(2)
	press(use,false)
	await frames(6)
	if not check(game.page=="first_contact" and s.home_owned and s.items.count(0)==1 and s.clock==0,"点一次电台进入对话，接班绷带只发一次"):
		end_test()
		return
	await display_ok("通话")
	await snap("call")
	if approach_kind=="free":
		game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		game.start_run(false)
		await frames(4)
		check(game.page=="first_contact" and s.items.count(0)==1 and s.clock==0,"在选择前关机重进，原话和物资不变")
		game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		await frames(5)
		check(game.page=="base" and c.story.d.pledge=="" and c.story.d.broadcast=="" and c.First.stage(game)=="","返回键不会替玩家做选择")
		end_test()
		return
	if approach_kind=="call":await tap("first/other")
	await tap("first/"+approach_kind)
	await frames(40)
	if not check(s.clock==0 and game.page=="field" and ui.touch.lesson=="walk","开门前时钟仍暂停，摇杆提示转为带路箭头"):
		end_test()
		return
	await snap("reply")
	test_paused=true
	game.go_back()
	await tap("title_save")
	await display_ok("回访")
	await snap("resume")
	check(ui.first_button.get_meta("choice","")=="continue" and ("贺师傅" if approach_kind=="call" else "红被单") in c.First.return_line(s),"续玩标题接住上次的决定")
	await tap("continue")
	test_paused=false
	await frames(4)
	d=c.story.d
	if approach_kind=="walk":
		check(d.pledge=="self" and d.rescue=="idle" and "铁门" in ui.objective.text,"承诺留存在真实街区")
		if not check(await approach("flat",Vector3(-.3,0,1.21),"window"),"按约走到老人窗下"):
			end_test()
			return
		await snap("need")
		await tap("life/escort")
		if not check(await approach("kitchen",Vector3(-1.36,0,.12),"congee"),"护送到早餐铺"):
			end_test()
			return
		if not c.street.escort_near():
			game.field()
			await frames(185)
			game.interact()
			await frames(3)
		await tap("life/school")
		await snap("thanks")
		await tap("life/porridge")
		check(d.gift==0 and s.available(0)==2,"亲自出门，杜姨留下两碗粥")
		await tap("field")
	else:
		check(d.pledge=="" and d.rescue=="shop" and d.cart=="garage" and "铁门" in ui.objective.text,"委托占用真实三轮，提示找粮")
		if not check(await visit_case(lookup("S1-1")),"实际翻找百货，不保底指定物品"):
			end_test()
			return
		await frames(13)
		await snap("shelf")
		check(d.first_search and c.First.stage(game) in ["searched","return"],"搜空与搜到都能继续")
	if not check(await base(),"第一趟回到电台"):
		end_test()
		return
	await snap("home")
	check(c.First.stage(game)=="" and d.get("first_home",false) and d.journal[-1].from=="回来之后","收束到真实分餐，第一段引导到此结束")
	if approach_kind=="walk":check(s.stock[0]==6 and d.couple=="school","五个人从缺一份到了多一份")
	await tap("field")
	test_paused=true
	game.go_back()
	await tap("camera")
	await tap("side")
	await tap("pause")
	await tap("mute")
	var saved_side:=game.survivor.shoulder_side
	await tap("title_save")
	await tap("life_start")
	await tap("begin")
	await frames(10)
	check(game.audio.muted and game.survivor.shoulder_side==saved_side,"再开一局保留静音与肩位偏好")
	check(c.First.stage(game)=="" and game.state.clock>0 and not game.state.home_owned and game.state.stock[0]==4,"以后开局直接探索，教学、口粮和选择不强制继承")
	end_test()
