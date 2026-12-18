extends RefCounted
const First=preload("res://game/city_first.gd")
const Story=preload("res://game/city_story.gd")
const State=preload("res://game/campaign_state.gd")
const Pages=preload("res://game/city_pages.gd")
var street:=preload("res://game/city_street.gd").new()
var story:=Story.new()
var requested:=false
var guide_requested:=false
var retake:=false
var game
var s:State
var place:=""
var reply:=""
var origin:="pause"
var last_buddy:=-1
var selected_seed:=0
var expanded:=false
var homecoming:=false

func attach(owner_game) -> void:
	game=owner_game
	game.add_child(street)
	street.hide()

func setup(state:State,fresh:bool) -> void:
	s=state
	expanded=false
	homecoming=false
	story.setup(state,fresh and requested)
	game.ui.touch.teaching("")
	if fresh and requested and retake:s.events.erase("heard_intro")
	retake=false
	First.setup(game,fresh,guide_requested and requested)
	guide_requested=false
	requested=false
	reply=""
	place=""
	street.setup(game,story)
	if active():
		last_buddy=game.buddy_index()
		update_inputs()
		story.dirty=false
		story.last_line=""
		game.district.weather.rainy_city=int(story.d.crisis)==0
	else:
		game.district.weather.rainy_city=false

func active() -> bool:
	return story.active()

func update_inputs() -> void:
	story.scout=int(game.recon.db.job.person) if game.recon.busy() else -1
	story.escort_busy=game.guest.visible
	story.protected_search=game.search_point.get("id","")

func wait_block() -> String:
	if not game.at_base() or not s.home_owned:return "先回油站接通电台。"
	if s.clock>=258:return "已经到了交班时间。"
	if s.bleed>0:return "先处理伤势，再回来守候。"
	if game.guest.visible:return "先等受困居民跟上，带他进站。"
	if game.recon.busy():return "先接应或召回外出调查的同伴。"
	if not game.recon.db.self.is_empty():return "自己接下的调查还没结束。"
	if story.d.couple=="escort":return "先把老人安置在油站或早餐铺。"
	if story.d.rescue=="hurt":return "梧桐里还有人受伤，守候会错过救援。"
	if story.d.resident=="waiting":return "门外有人在等，先在街坊来信里回话。"
	for enemy in game.enemies:
		if game.district.refuge.opened and enemy.alert>0 and enemy.position.distance_squared_to(game.survivor.position)<100:
			return "附近有感染者在追赶。离开电台，甩开它们再回来。"
	return ""

func can_wait() -> bool:
	return wait_block().is_empty()

func skip() -> void:
	if not can_wait():return
	update_inputs()
	var previous:=int(story.d.sec)
	var old_phase:=s.phase()
	# 以最后一封信本身为准，来信簿达到上限之后长度不再变化。
	var before:Dictionary=story.d.journal[-1]
	# 只守到第一条新消息，留出行动窗口。一次至多推进一分钟。
	while int(story.d.sec)<mini(previous+60,258):
		story.advance(int(story.d.sec)+1)
		if before!=story.d.journal[-1] or story.d.rescue=="hurt":break
	var spent:=maxf(0.0,float(story.d.sec)-s.clock)
	s.clock=float(story.d.sec)
	s.played+=spent
	s.lamp=maxf(0.0,s.lamp-spent)
	game.relief=maxf(0.0,game.relief-spent)
	game.recon.expire_idle()
	if old_phase!=3 and s.phase()==3:
		game.spawn_wave()
	for enemy in game.enemies:enemy.night=s.phase()==3
	game.refresh_weather()
	game.last_dispatch=game.dispatch_index()
	commit_change()
	game.checkpoint()
	game.open_menu("base")

func commit_change() -> void:
	if story.cache_changed:
		game.mark_caches()
		story.cache_changed=false
	if not story.noise.is_empty():
		var loc:Vector3=street.sites[story.noise]
		game.make_noise(loc,16)
		game.audio.play_at("tins",loc)
		story.noise=""
	var who:int=game.buddy_index()
	if last_buddy!=who:
		last_buddy=who
		if who>=0:
			var returned_here:bool=game.page=="neighbour" and (place=="flat" or place=="friend"+str(who))
			game.buddy.position=game.survivor.position+Vector3.LEFT if returned_here else First.Room.SPAWN
			game.buddy_wait=0
		game.refresh_models()
	if not story.last_line.is_empty():
		reply=story.last_line
		if game.page=="field":
			game.notice(reply,5)
			game.audio.play_at("radio",game.survivor.position,.52)
		story.last_line=""
	street.refresh()
	story.dirty=false

func advance(delta:float) -> void:
	if not active():return
	if int(s.clock)>int(story.d.sec):
		update_inputs()
		story.advance(int(s.clock))
		if story.dirty:
			commit_change()
			game.checkpoint()
	street.update(delta)

func settle_block() -> String:
	if game.recon.busy():return "先接应或召回调查的同伴。"
	if game.guest.visible:return "等受困的居民跟上来，再交接。"
	if story.d.couple=="escort":return "先送老人到早餐铺或油站雨棚。"
	if story.d.resident=="waiting":return "门外有人在等。请回信或到棚下见面。"
	if story.on_trip():return "还有人在外面。"
	return ""

func supper_line() -> String:
	var d:=story.d
	var portions:=maxi(0,int(s.stock[0])-story.supper_cost())
	var hungry:=PackedStringArray()
	var order:=s.meal_order()
	for i in range(portions,order.size()):hungry.append(State.NAMES[order[i]])
	var result:="按当前分配，大家都能吃到。" if hungry.is_empty() else "可能缺餐　"+"、".join(hungry)
	if int(s.stock[0])<story.supper_cost():result+="　客人也吃不饱。"
	if d.rescue=="hurt":return "梧桐里有人在求救。"
	return result

func base_menu(ui) -> void:
	var d:=story.d
	Pages.recent(ui,story,ui.header)
	if d.get("first_home",false) and not s.can_report() and s.watch==0:
		ui.paragraph("回站自动交存。想继续找东西就出门，想听下一条来信就守候。")
	ui.section(Story.CRISES[d.crisis]+"　/　"+story.stamp(d.sec))
	Pages.lead(ui,"channel","街坊来信　·　接听与回话")
	ui.paragraph(story.home_line()+"\n"+supper_line())
	if not s.can_report():
		var reason:=wait_block()
		ui.option("watch_city","守到下一条消息　·　时间会流逝",not reason.is_empty())
		ui.paragraph(reason if not reason.is_empty() else "21:28 后可交班。搜寻单据和巡查随你决定。")
		if not game.recon.db.self.is_empty():
			ui.option("leave_trace","放下自己追查的动静，留在电台")
	else:
		var why:=settle_block()
		Pages.lead(ui,"outcome" if s.is_final_watch() else "settle","决定明天去哪里" if s.is_final_watch() else "分晚饭，交班",not why.is_empty())
		if not why.is_empty():ui.paragraph(why)
	if d.relief.stage=="open":
		ui.option("track/"+d.relief.at,"去"+Story.PLACES[d.relief.at]+"找互助车　·　余 %d 秒"%(int(d.relief.close)-int(d.sec)))
	ui.option("letters","翻看来信，选个方向")
	ui.option("repack","备好随身物资　·　从仓里领用")
	if d.couple=="escort" and street.escort_near():
		Pages.lead(ui,"receive","接老人进油站　·　每晚两份饭")
	ui.option("life_help","街坊生存玩法")

func radio_goal() -> String:
	var d:=story.d
	if not s.home_owned:return "接听营业室电台　"+game.bearing(First.RADIO)
	var end:=int(d.job_end)-int(d.sec)
	if d.rescue=="hurt":return "%s受伤　%d 秒　梧桐里%s"%[State.NAMES[d.helper],end,game.bearing(street.sites.flat)]
	if d.couple=="escort":
		if not street.escort_near():return "等等老人　"+game.bearing(street.escort_pos)
		if game.survivor.position.distance_to(street.sites.base)<5:return "安置老人　"+game.bearing(street.sites.base)
		if story.market_out():return "方姨外出，可先去油站　"+game.bearing(street.sites.base)
		return "送老人到早餐铺或油站　"+game.direction_to(street.sites.kitchen)
	if d.resident=="waiting":
		return "油站有人等门　%d 秒　%s"%[int(d.due)-int(d.sec),game.bearing(street.sites.base)]
	if d.rescue=="out":return State.NAMES[d.helper]+"去接人了　"+game.bearing(street.sites.flat)
	if d.day_job in ["warn","insist"]:
		return State.NAMES[d.worker]+"想要离开　"+str(int(story.plan().go)-int(d.sec))+" 秒后出发"
	if s.watch==2 and d.signal.stage=="forwarded" and d.signal.known and not d.signal.authentic:
		return "旧传单可更正　%d 秒　%s"%[int(d.signal.effect)-int(d.sec),game.bearing(street.sites.base)]
	if s.can_report():return "可以回台"+("决定去向" if s.is_final_watch() else "交班")+"　"+game.bearing(First.RADIO)
	if d.goal=="none":return "按自己的打算走　·　行囊可查看来信"
	var goal:String=d.goal
	if goal=="flat" and d.couple!="waiting":goal="base"
	var dest:Vector3=First.RADIO if goal=="base" else street.cover_at(goal)
	var title:String=Story.PLACES[goal]
	if goal=="flat":title+=" · 红被单"
	if d.relief.stage=="open" and goal==d.relief.at:title="互助车　%d 秒"%[int(d.relief.close)-int(d.sec)]
	if goal=="kitchen" and story.market_out():title+=" · 方姨外出"
	if goal=="shop" and story.shop_out():title+=" · 贺师傅外出"
	return title+"　"+game.bearing(dest)

func visit(site:String) -> void:
	expanded=false
	place=site
	reply=""
	update_inputs()
	game.open_menu("neighbour")

func choice(id:String) -> bool:
	if id=="modes" and not game.started:
		game.open_menu("modes")
		return true
	if id=="tapes" and not game.started:
		game.open_menu("tapes")
		return true
	if id.begins_with("tape/") and game.page=="tapes":
		var entries:Array=game.Tapes.recorded(game.state)
		var at:=int(id.get_slice("/",1))
		if at>=0 and at<entries.size():
			selected_seed=int(entries[at].seed)
			game.open_menu("same")
		return true
	if id=="relive" and game.page=="same" and selected_seed>0:
		guide_requested=false
		requested=true
		game.quick_start=false
		game.start_run(true,selected_seed)
		return true
	if id in ["life_start","teach_again"]:
		retake=id=="teach_again"
		guide_requested=true
		requested=true
		game.quick_start=false
		if game.has_save:game.open_menu("confirm")
		else:game.start_run(true)
		return true
	if id=="life_help":
		game.open_menu(id)
		return true
	if not active():return false
	if id=="back" and game.page=="life_help":
		back()
		return true
	var parts:=id.split("/")
	if game.page=="base" and homecoming:
		game.survivor.show()
		game.buddy.visible=game.buddy_index()>=0
		street.show()
		homecoming=false
	match parts[0]:
		"unfold":
			if game.page in ["base","neighbour"]:
				expanded=true
				game.open_menu(game.page)
		"bring_home":
			if game.page=="neighbour" and story.d.couple=="escort":
				story.d.bringing_home=true
				story.d.goal="base"
				game.checkpoint()
				game.field()
		"first":First.answer(game,parts[1])
		"skip_guide":
			if game.page=="pause":
				First.stop(game)
				game.checkpoint()
				game.field()
				game.notice("引导已收起。街坊的来信还在行囊里。")
		"watch_city":
			if game.page=="base":skip()
		"leave_trace":
			if game.page=="base" and not game.recon.db.self.is_empty():
				game.recon.db.self=""
				game.checkpoint()
				game.open_menu("base")
		"channel":
			if game.at_base() and s.home_owned:
				place="radio"
				update_inputs()
				game.open_menu("channel")
		"letters":
			if game.page in ["map","pause","base","channel","neighbour","field","journal"]:
				origin=game.page
			game.open_menu("letters")
		"city_back":back()
		"plans":game.open_menu("plans")
		"return_stock":
			if game.page=="repack" and game.at_base():
				s.deposit()
				game.checkpoint()
				game.open_menu("base")
		"repack":
			if game.page=="base" and game.at_base():game.open_menu("repack")
		"ration_out","ration_in":
			if game.page!="repack" or not game.at_base() or not s.home_owned:return true
			var item:=int(parts[1])
			if item<0 or item>=4:return true
			var taking:=parts[0]=="ration_out"
			var source:Array=s.stock if taking else s.bag
			var dest:Array=s.bag if taking else s.stock
			if int(source[item])>0:
				source[item]-=1
				dest[item]+=1
				game.checkpoint()
				game.open_menu("repack")
		"settle","outcome":
			if game.at_base() and game.page=="base" and s.can_report() and settle_block().is_empty():
				game.open_menu("outcome" if s.is_final_watch() else "settle")
		"dest":
			if game.page not in ["settle","outcome"] or not game.at_base() or not settle_block().is_empty():return true
			if not story.settle(parts[1]):return true
			game.district.weather.rainy_city=int(story.d.crisis)==0
			game.recon.setup(game)
			game.last_dispatch=-1
			game.population_shift=-1
			commit_change()
			game.checkpoint()
			if not s.ending.is_empty():
				game.open_menu("ending")
				return true
			game.refresh_models()
			game.night_ticks=0
			game.populate()
			game.mark_caches()
			game.refresh_weather()
			game.checkpoint()
			game.open_menu("base")
		"track":
			if parts[1]=="none" or street.sites.has(parts[1]):
				First.stop(game)
				story.d.goal=parts[1]
				game.checkpoint()
				game.field()
				game.notice("已收起方向提示。" if parts[1]=="none" else Pages.DIRECTION[parts[1]],4)
		"receive":
			if game.page=="base" and game.at_base() and street.escort_near() and story.do_action("base","home"):
				commit_change()
				game.checkpoint()
				game.open_menu("base")
		"life":
			if game.page not in ["channel","neighbour"]:return true
			if game.page=="channel" and not game.at_base():return true
			if parts[1] in ["school","home"] and not street.escort_near():return true
			update_inputs()
			if story.do_action(place,parts[1]):
				if parts[1]=="porridge" and First.stage(game)=="walk":story.d.took_gift=true
				if parts[1] in ["borrow","recover"]:
					story.d.cart_at=street.props.cart.position
					story.d.cart_yaw=street.props.cart.rotation.y
					street.cart_wait=0
				if parts[1]=="escort":
					street.escort_pos=street.sites.flat
					street.escort_dest=street.escort_pos
					story.d.elders_at=street.escort_pos
				commit_change()
				game.checkpoint()
				if parts[1] in ["escort","aid","assist","fix","rejoin"]:
					game.field()
					game.notice(reply,4.6)
				else:game.open_menu(game.page)
		"same":
			if not s.ending.is_empty():
				selected_seed=s.seed_value
				game.open_menu("same")
		"ending":game.open_menu("ending")
		_:return false
	return true

func back() -> void:
	match game.page:
		"channel","settle","outcome":game.open_menu("base")
		"repack":game.choose("return_stock")
		"letters":
			if origin=="field":game.field()
			else:game.open_menu(origin)
		"neighbour":game.field()
		"plans":game.open_menu("letters")
		"same":game.open_menu("ending" if game.started else "tapes")
		"tapes","modes":game.open_menu("title")
		"first_contact":First.answer(game,"free")
		"first_other":First.answer(game,"back")
		"life_help":game.open_menu("base" if game.started else "title")
