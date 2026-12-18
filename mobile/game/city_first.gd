extends RefCounted
## 首次接听和回访。选择直接改动本局的承诺、车辆和存粮，不另开教学地图。
const State=preload("res://game/campaign_state.gd")
const District=preload("res://game/district.gd")
const Room=District.Refuge
const RADIO:=Room.RADIO
const INTRO:="桌上有五只碗。\n苏晚那只，空着。"

static func stage(game) -> String:
	if not game.city.active() or game.state.watch!=0:return ""
	return str(game.city.story.d.get("opening",""))

static func setup(game,fresh:bool,requested:bool) -> void:
	if not game.city.active() or not fresh or not requested:return
	if game.state.events.get("heard_intro",false):return
	game.state.events.heard_intro=true
	game.city.story.d.opening="radio"

static func holding(game) -> bool:
	var action:=stage(game)
	if action not in ["radio","walk","call"]:return false
	var d:Dictionary=game.city.story.d
	if d.get("departed",false) or game.state.hp<100 or not game.at_base():
		if action=="radio":stop(game)
		else:d.departed=true
		return false
	return action=="radio" or not d.get("departed",false)

static func stop(game) -> void:
	if game.city.active():game.city.story.d.opening=""
	game.ui.touch.teaching("")
	game.ui.touch.simple=false

static func on_entry(game) -> void:
	match stage(game):
		"radio":
			game.audio.play_at("knock",RADIO,1.22)
			game.notice("苏晚　小点声。听，电台里有人。",5.5)
		"reply":game.open_menu("first_contact")

static func lift(game) -> bool:
	if stage(game)!="radio" or game.state.home_owned:return false
	game.city.story.d.opening="reply"
	game.base_action("claim")
	game.open_menu("first_contact")
	game.audio.play_at("radio",game.survivor.position,.72)
	return true

static func contact(game) -> void:
	var ui=game.ui
	ui.menu("杜姨来电","「老陈下不了楼。我把结婚那床红被单挂窗外了。看得见吗？」",true)
	ui.paragraph("苏晚　梧桐里。那扇窗我认得。")
	game.city.Pages.lead(ui,"first/walk","和苏晚去接人")
	ui.option("first/other","换个办法")

static func alternatives(game) -> void:
	var ui=game.ui
	ui.menu("车行回话","贺师傅说，他能推车去。今晚的饭还差一份。",true)
	ui.paragraph("他会用掉街上唯一的三轮，答谢的粥也归他。")
	game.city.Pages.lead(ui,"first/call","请贺师傅去　·　我找吃的")
	ui.option("first/free","先不答应，自己安排")
	ui.option("first/back","再听一遍")

static func answer(game,which:String) -> void:
	if game.page not in ["first_contact","first_other"] or stage(game)!="reply":return
	if which in ["other","back"]:
		game.open_menu("first_other" if which=="other" else "first_contact")
		return
	var c=game.city
	var d:Dictionary=c.story.d
	c.update_inputs()
	if which=="free":
		stop(game)
		game.checkpoint()
		game.open_menu("base")
		return
	if which not in ["walk","call"]:return
	if not c.story.do_action("radio","pledge" if which=="walk" else "call"):return
	d.opening=which
	d.first_plan=which
	d.goal="flat" if which=="walk" else "market"
	c.commit_change()
	game.checkpoint()
	game.field()
	game.audio.play_at("radio",game.survivor.position,.54)
	game.notice("苏晚　往东走。留神脚下。" if which=="walk" else "贺师傅　我去接人。兴隆百货那边，你去看看。",4.0)

static func visited(game,point:Dictionary) -> void:
	if stage(game) not in ["call","searched"] or point.get("kind","")!="cache" or not game.state.opened.has(point.id):return
	var d:Dictionary=game.city.story.d
	d.first_search=true
	if game.state.available(0)>0:
		d.opening="return"
		d.goal="base"
	else:
		d.opening="searched"
		d.goal="market"

static func home(game) -> void:
	var action:=stage(game)
	if action not in ["walk","call","searched","return"]:return
	var c=game.city
	var d:Dictionary=c.story.d
	if d.rescue=="hurt" or d.couple=="escort":return
	if action=="walk" and d.couple=="waiting":return
	if action=="call" and d.rescue=="shop" and not d.get("first_search",false):return
	var news:=""
	if d.couple=="school":
		news="杜姨　老陈睡着了。我把红被单盖在他身上了。"
	elif d.couple=="home":
		news="陈伯　今夜我来守门。你们几个也睡一会儿。"
	elif d.couple=="missing":news="梧桐里的窗还亮着。这次没人应声。"
	var need:=maxi(0,c.story.staying()+c.story.supper_cost()-int(game.state.stock[0]))
	news+=(" 还缺 %d 份饭。"%need if need>0 else " 今晚的饭够分了。")
	stop(game)
	c.story.log_line("回来之后",news.strip_edges(),false)
	d.first_home=true
	game.city.homecoming=true

## 首趟只摆出眼下能做的事。展开后仍使用完整的街坊菜单和原有库存检查。
static func meeting(game,place:String) -> bool:
	var c=game.city
	if stage(game)!="walk" or c.expanded:return false
	var d:Dictionary=c.story.d
	var ui=game.ui
	var choice:=""
	var title:=""
	var line:=""
	var action:=""
	if place=="flat" and d.couple=="waiting" and d.rescue=="idle":
		choice="escort"
		title="红被单"
		line="杜姨用鞋带把老陈的布鞋系在手腕上。腾出的手，攥紧了楼梯扶手。"
		action="扶他们下楼"
	elif place=="kitchen" and not c.story.market_out():
		if d.couple=="escort" and c.street.escort_near():
			choice="school"
			title="留个铺位"
			line="方姨挪开叠在凳子上的蒸笼。「先让他坐。小学的车一会儿来。」"
			action="让两位老人去小学安置"
		elif int(d.gift)>0:
			choice="porridge"
			title="两碗粥"
			line="「我跟老陈在学校吃。」杜姨把饭盒塞到你怀里。"
			action="接过饭盒"
		elif d.get("took_gift",false):
			ui.menu("回家","饭盒还烫。苏晚把围巾叠了两折，垫在你手底下。" if c.story.company()==1 else "饭盒烫手。用围巾垫一下，别洒了。",true)
			c.Pages.lead(ui,"field","回营业室交粮")
			ui.option("unfold","再问问方姨")
			return true
	if choice.is_empty():return false
	for row in c.story.actions(place):
		if row.code!=choice or row.blocked:continue
		ui.menu(title,line,true)
		c.Pages.lead(ui,"life/"+choice,action)
		if choice=="school":
			ui.option("bring_home","带回油站　·　每晚多留两份饭")
		else:ui.option("field","先回街上")
		ui.option("unfold","其他打算")
		return true
	return false

static func supper(game) -> bool:
	var c=game.city
	if not c.homecoming:return false
	var d:Dictionary=c.story.d
	var ui=game.ui
	var left:=int(game.state.stock[0])-int(c.story.staying())-int(c.story.supper_cost())
	var label:="五只碗" if c.story.staying()==5 and c.story.supper_cost()==0 else "开饭前"
	var wake:="苏晚端起自己的碗，先吹了两口热气。" if left>=0 and game.state.crew[1].alive and not c.story.absent(1) else "柜门上，今晚的数目又改了一遍。"
	ui.menu(label,wake,true)
	c.Pages.ink_card(ui,ui.body,"交存后　/　油站",c.story.home_line(),ui.BRASS)
	if d.couple=="school":
		ui.paragraph("杜姨来信　老陈睡着了。那床被单盖在他身上。")
	if d.resident=="waiting" or d.rescue=="hurt" or game.state.can_report():
		c.Pages.lead(ui,"unfold","回到电台　·　还有事等你")
		ui.option("field","回屋看看")
	elif left>=0 and c.can_wait():
		c.Pages.lead(ui,"watch_city","守到下一条消息　·　时间会流逝")
		ui.option("field","再出去走走")
		ui.option("unfold","查看全部安排")
	else:
		c.Pages.lead(ui,"field","再找 %d 份饭"%(-left) if left<0 else "回屋看看")
		ui.option("unfold","回到电台，查看安排")
	return true

static func stick_toward(actor,at:Vector3) -> Vector2:
	var local:Vector3=actor.yaw.global_basis.inverse()*(at-actor.position)
	return Vector2(local.x,local.z).normalized()

static func next_step(game,where:Vector3) -> String:
	# 只报当前能走到的街角。先用玩家胶囊试走，再把方向量化为摇杆的八个方位。
	var actor=game.survivor
	var here:Vector3=actor.position
	var start:Transform3D=actor.global_transform
	start.origin.y+=.11
	var nav=game.district
	var path:PackedVector2Array=nav.navigation.get_point_path(nav.walkable_cell(here),nav.walkable_cell(where))
	var goal:=where
	if path.size()>1:
		for i in range(mini(4,path.size()-1),0,-1):
			goal=Vector3(path[i].x,here.y,path[i].y)
			if not actor.test_move(start,goal-here):break
	var raw:=stick_toward(actor,goal)
	var index:=roundi(Vector2.UP.angle_to(raw)/(PI/4))
	var best:=-INF
	var chosen:=Vector2.ZERO
	for j in [0,-1,1,-2,2,-3,3,4]:
		var axis:=Vector2.UP.rotated((index+int(j))*PI/4)
		var step:Vector3=actor.yaw.global_basis*Vector3(axis.x,0,axis.y)
		if actor.test_move(start,step*.74):continue
		var weight:=axis.dot(raw)
		if weight>best:
			best=weight
			chosen=axis
		if j==0:break
	if chosen==Vector2.ZERO:chosen=raw
	game.ui.touch.teaching("walk",chosen)
	var marker:Vector3=here+actor.yaw.global_basis*Vector3(chosen.x,0,chosen.y)*3.0
	return "往"+game.direction_to(marker)+"走"

static func returning(game) -> String:
	if game.at_base():return "到亮灯的桌前交粮　"+next_step(game,RADIO)
	return "回油站营业室　"+next_step(game,Room.SEAT)

static func hint(game) -> String:
	var c=game.city
	var d:Dictionary=c.story.d
	var ui=game.ui
	var target:Dictionary=game.focus
	var site:String=target.get("site","")
	var press:="点「查看」" if ui.touch_mode else "按 E 查看"
	if d.get("bringing_home",false) and d.couple=="escort" and c.street.escort_near():
		if site=="base":return "把两位老人接进来　"+press
		return "带他们回油站　"+next_step(game,c.street.sites.base)
	if stage(game) in ["call","walk"] and not d.get("departed",false) and game.at_base():
		return "走出铁门　"+next_step(game,Room.OUTSIDE)
	if target.get("kind","") in ["home","base"] and (stage(game) in ["return","searched"] or (stage(game)=="walk" and d.couple in ["home","school","missing"])):
		return "点「电台」交存，清点今晚的饭" if ui.touch_mode else "按 E 交存，清点今晚的饭"
	match stage(game):
		"radio":
			if target.get("kind","") in ["home","base"]:return "点亮起的「接听」" if ui.touch_mode else "按 E 接听求救"
			if not ui.touch_mode:return "按住 W，走向台灯　"+game.direction_to(RADIO)
			return "向上推摇杆，走近台灯" if ui.touch.arrow.y<-.95 else "顺着金箭头，走近台灯"
		"walk":
			if d.couple=="waiting" and d.rescue=="idle":
				if site=="flat":return "找到杜姨了　"+press
				return "去梧桐里找红被单　"+next_step(game,c.street.sites.flat)
			if d.couple=="escort":
				if not c.street.escort_near():return "稍等一下，两位老人还在后面"
				if site in ["kitchen","base"] and (site=="base" or not c.story.market_out()):return "给两位老人安顿住处　"+press
				if game.survivor.position.distance_to(c.street.sites.base)<5 or c.story.market_out():return "去油站雨棚　"+next_step(game,c.street.sites.base)
				return "带他们去早餐铺　"+next_step(game,c.street.sites.kitchen)
			if d.couple=="school" and int(d.gift)>0 and not c.story.market_out():
				if site=="kitchen":return "领两碗粥　"+press
				return "方姨留了两碗粥　"+next_step(game,c.street.sites.kitchen)
			if d.couple!="waiting":return returning(game)
		"call","searched":
			if game.state.available(0)>0:return returning(game)
			if target.get("kind","")=="cache" and not game.spent(target):
				return "点「搜寻」快翻，按住轻翻动静小" if ui.touch_mode else "按 E 快翻，长按轻翻动静小"
			if stage(game)=="searched":return "空手也能回家　"+next_step(game,Room.SEAT)
			if game.survivor.position.distance_to(District.CENTERS[1])<7:
				return "走近货架或角落，朝向要翻的东西"
			return "去兴隆百货找吃的　"+next_step(game,District.CENTERS[1]+Vector3(0,0,4))
		"return":return returning(game)
	return ""

static func refresh(game) -> void:
	var action:=stage(game)
	var ui=game.ui
	ui.touch.simple=action=="radio" or (not action.is_empty() and game.at_base() and game.state.bleed<=0)
	var near:bool=game.focus.get("kind","") in ["base","home"]
	ui.touch.teaching(("interact" if near else "move") if action=="radio" else "",stick_toward(game.survivor,RADIO) if action=="radio" else Vector2.ZERO)
	if action=="radio":
		ui.band.text="清晨　/　城南油站 · 营业室"
		ui.task_point=Vector3.INF if near else RADIO+Vector3.UP*1.38
	if action.is_empty() or not game.search_point.is_empty() or game.state.bleed>0:return
	var d:Dictionary=game.city.story.d
	if d.rescue=="hurt" or d.resident=="waiting" or game.guest.visible or game.state.can_report() or game.recon.busy():return
	var line:=hint(game)
	if not line.is_empty():
		ui.objective.text=line
		if action!="radio":
			ui.task_point=Vector3.INF
			if game.at_base() and not d.get("departed",false):
				ui.task_point=Room.ENTRY+Vector3.UP*1.53
				ui.band.text="营业室　/　靠近时有人替你开门"
			elif ("点「" in line or "按 E" in line) and not game.focus.is_empty():
				ui.touch.teaching("interact")

static func return_line(s:State) -> String:
	if not s.events.has("city"):return INTRO
	var d:Dictionary=s.events.city
	if not s.ending.is_empty():return question(s)
	var lead:="第 %d 天　·　"%[s.watch+1]
	var job:Dictionary=s.events.get("recon",{}).get("job",{})
	if job.get("stage","")=="hurt":
		return lead+State.NAMES[job.person]+"调查时受伤，剩 %d 秒。"%ceili(job.wait)
	if d.rescue=="hurt":return lead+State.NAMES[d.helper]+"还在等你，剩 %d 秒。"%maxi(0,int(d.job_end)-int(d.sec))
	if d.resident=="waiting":return lead+"有人还在雨棚下，等你开门。"
	if d.couple=="escort":return lead+"两位老人还在身后。去早餐铺或油站。"
	if d.get("opening","")=="return":return lead+"口粮还在身上。回油站电台交存。"
	if d.get("opening","")=="walk" and d.couple=="school" and int(d.gift)>0:return lead+"杜姨在早餐铺给你留了粥。"
	if s.watch==1 and d.lost.stage=="carried":return lead+"两份饭还在你手里。要把它交给谁？"
	if s.watch==2 and d.signal.stage=="forwarded":
		if d.signal.known and not d.signal.authentic:return lead+"传单过期了。还有 %d 秒能更正。"%maxi(0,int(d.signal.effect)-int(d.sec))
		return lead+"送信的人刚走。你相信那张纸吗？"
	if d.promised_day:return lead+"你答应过卫生站，别误了关门时间。"
	if not s.home_owned:return "营业室里，台灯旁的电台还在响。"
	if d.get("opening","")=="reply":return "杜姨还在等你回话。窗外挂着红被单。"
	if d.couple=="waiting":
		if d.rescue=="shop":return lead+"贺师傅去接人了。今晚够吃吗？"
		if d.rescue=="out":return lead+State.NAMES[d.helper]+"已经出发。"
		if d.pledge=="self":return lead+"你答应过杜姨。红被单还在窗外。"
		return lead+"有人在梧桐里等接应。"
	if s.watch==1 and d.lost.stage in ["shelf","proxy"]:return lead+"有两家人来认领同一袋饭。"
	if s.watch==2 and d.signal.stage=="open":return lead+"末班车要改道，传单是真的吗？"
	var need:int=s.living()-d.breaks.size()+int(d.sheltered)+2*int(d.couple=="home")-int(s.stock[0])
	if s.clock>=258:return lead+("回油站决定去向。" if s.is_final_watch() else "回油站分晚饭，决定谁先吃。")
	return lead+("今晚还缺 %d 份饭。"%need if need>0 else "口粮够了。听听街坊的消息。")

static func question(s:State) -> String:
	var d:Dictionary=s.events.city
	if not s.crew[1].alive and d.couple=="missing" and d.helper==1:return "如果那天请贺师傅先走，苏晚还会失联吗？"
	if d.couple=="missing":return "如果早点去，红被单会被谁收起来？"
	if d.lost.verdict=="kept":return "如果把两份饭送回去，第三天谁会回话？"
	if d.lost.verdict=="wrong":return "要是先去查存根，谁会拿到那两份饭？"
	if "走散" in str(d.signal.outcome):return "要是当时看清了日期，他们还会走散吗？"
	if s.ending=="各自谋生":return "再多带两份饭回来，会有人愿意留下吗？"
	if d.couple=="school":return "要是把老人接回油站，今晚的饭该怎么分？"
	return "那天电台里有两声轻响。再听一次吗？"
