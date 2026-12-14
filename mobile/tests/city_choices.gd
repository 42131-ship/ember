extends SceneTree
const Story=preload("res://game/city_story.gd")
const State=preload("res://game/campaign_state.gd")
var errors:=0
var path:="user://city_choices_%d.cfg"%Time.get_ticks_usec()

func create(id:int) -> Story:
	var state:=State.new()
	state.begin(id)
	state.home_owned=true
	state.events.buddy=1
	state.save_path=path
	var city:=Story.new()
	city.setup(state,true)
	return city

func test(ok:bool,caption:String) -> void:
	if ok:print("PASS ",caption)
	else:
		printerr("FAIL ",caption)
		errors+=1

func _initialize() -> void:
	var batches:=1200 if "--full" in OS.get_cmdline_user_args() else 200
	var branches:={}
	var crises:={}
	var owner:={}
	var mismatch:=0
	var late:=0
	var food:=0
	var bruise:=0
	var occupied:=0
	var ally:=0
	var lost:=0
	var dusk:=0
	var good_seed:=0
	var risk_seed:=0
	var first_seed:=0
	for id in range(1,batches+1):
		var city:=create(id)
		var other:=create(id)
		if other.d!=city.d:mismatch+=1
		var d:=city.d
		var s:=city.s
		var early:=bool(d.early)
		var before:int=amount(s)+d.stores
		crises[d.crisis]=true
		var go:=int(city.plan().go)
		other.advance(290)
		city.advance(go-2)
		city.advance(go)
		if d.rescue=="out":
			occupied+=1
			if city.company()!=-1 or not city.absent(1):mismatch+=1
		city.advance(go+32)
		owner[d.cart]=true
		if d.rescue=="hurt":
			bruise+=1
			risk_seed=id
			if d.job_end-d.sec!=62:mismatch+=1
		if d.rescue=="done" and d.couple=="school" and not early:ally+=1
		city.advance(290)
		if int(d.stores)+amount(s)!=before:food+=1
		if d!=other.d or s.crew!=other.s.crew:mismatch+=1
		if not s.crew[1].alive:lost+=1
		if d.couple=="waiting" or city.on_trip():late+=1
		if early:
			first_seed=id
		elif int(d.traits[1])<2 and good_seed==0:good_seed=id
		branches[d.couple]=true
		if id<77:
			var all:=create(id)
			all.advance(300)
			for watch in 3:
				if watch>0:
					all.advance(220)
					if all.d.resident=="waiting":all.do_action("radio","deny")
				all.advance(280)
				all.s.clock=280
				if not all.settle("stay" if watch==2 else "next"):dusk+=1
			if all.s.ending not in [Story.OUTCOMES.stay,"各自谋生"] or all.staying()<1:dusk+=1
			if (int(all.d.famine)>=2)!=(all.s.ending=="各自谋生"):dusk+=1
	print("SAMPLE ",batches," CRISES ",crises," VARIABLES ",branches," AUTO ",occupied," INJURED ",bruise," LOST ",lost," SAFE ",ally," CHOOSE ",good_seed," RISK ",risk_seed," EARLY ",first_seed," CART ",owner)
	test(mismatch==0,"同一开局逐段或一次性推进，人员与库存完全相同")
	test(occupied>0 and bruise>0 and lost==bruise and ally>0 and first_seed>0,"独立出发、楼道意外、错过救援和车行先到均可发生")
	test(crises.size()==3 and late==0 and dusk==0,"三个危机、无人干预的三天进程与缺粮散伙结局")
	test(food==0,"早餐铺从实际搜点取走口粮，全城存量守恒")
	var hurt:=create(risk_seed)
	hurt.advance(hurt.plan().go+32)
	test(hurt.d.rescue=="hurt" and hurt.d.team.has(1),"伤者留在队伍中等待救援")
	hurt.s.clock=hurt.d.sec
	hurt.s.save()
	var load_state:=State.new()
	load_state.save_path=path
	test(load_state.restore(),"真实读取街坊事件存档")
	var loaded:=Story.new()
	loaded.setup(load_state,false)
	test(loaded.d==hurt.d and loaded.absent(1),"重进不重抽居民和失联窗口")
	loaded.advance(loaded.d.job_end-1)
	test(loaded.do_action("flat","aid") and not loaded.do_action("flat","aid"),"最后一秒可以接应，不能重复救援")
	loaded.advance(300)
	test(loaded.s.crew[1].alive and loaded.d.couple=="school" and not loaded.absent(1),"介入改变同一开局结局")
	var sent:=create(first_seed)
	sent.do_action("shop","borrow")
	sent.advance(sent.plan().shop)
	test(sent.d.rescue=="idle" and sent.d.cart=="player","先借走唯一的车，车行不能再自行出发")
	var active:=create(good_seed)
	active.scout=1
	active.advance(active.plan().go)
	test(not active.absent(1),"已派去调查的同行人不会同时被派去救人")
	var delay:=create(good_seed)
	test(delay.do_action("radio","delay"),"可以劝说同伴暂时留下")
	delay.advance(255)
	test(delay.s.crew[1].alive and delay.d.couple=="missing" and delay.d.rescue=="idle","选择等待会错过救人，但保住自己的同行人")
	var rep:=create(32)
	rep.do_action("radio","invite")
	rep.advance(31)
	rep.do_action("base","deny")
	test(rep.standing("kitchen")==0 and rep.d.rumours.size()==1,"街坊并不立刻知道油站里发生了什么")
	var control:=create(32)
	control.advance(202)
	rep.advance(202)
	test(rep.standing("kitchen")==control.standing("kitchen")-2 and rep.d.rumours==control.d.rumours,"口信确实抵达，拒绝留宿有后果")
	var routes:=0
	for ending in ["ride","stay","move","union"]:
		var target:=create(good_seed)
		var s:=target.s
		var d:=target.d
		target.do_action("shop","borrow")
		target.do_action("shop","fix")
		target.do_action("flat","escort")
		test(target.do_action("kitchen","school"),"接应老人到早餐铺 "+ending)
		target.do_action("shop","return")
		target.do_action("kitchen","porridge")
		s.deposit()
		for w in 3:
			target.advance(245)
			if d.resident=="waiting":target.do_action("base","deny")
			target.advance(260)
			s.clock=260
			if w==2:
				s.medbay=true
				s.stock[0]=4
				target.learn("超市","one")
				target.learn("公寓","two")
				target.learn("公寓","two")
			if not target.settle(ending if w==2 else "next"):break
		if s.ending==Story.OUTCOMES[ending] and d.radio==2 and not target.settle(ending):routes+=1
	test(routes==4,"四条出路均可结算，情报与结局不能重复领取")
	var auto:=create(1)
	auto.d.delivered.clinic=0
	auto.advance(260)
	auto.s.clock=260.0
	auto.settle("next")
	auto.d.bonds[4]=-3
	auto.advance(auto.plan().go-1)
	var dropout:=int(auto.d.worker)
	test(auto.d.dispute and auto.do_action("radio","keep"),"离队有先兆，能尝试谈话")
	auto.advance(auto.plan().go)
	test(auto.d.breaks.has(dropout) and not auto.s.select_leader(dropout),"自主拒绝命令后离队，不能在据点换出同一人")
	auto.s.bag[0]=1
	test(auto.do_action("friend%d"%dropout,"rejoin") and not auto.absent(dropout) and auto.s.bag[0]==0,"现场分粮后重归队伍且不复制口粮")
	for ext in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+ext):DirAccess.remove_absolute(path+ext)
	print("CITY_CHOICES_OK" if errors==0 else "CITY_CHOICES_FAILED")
	quit(0 if errors==0 else 1)

func amount(s:State) -> int:
	var n:=0
	for value in s.events.supplies_v2.values():
		if value is String and not value.is_empty() and State.Scavenge.resource(value)==0:
			n+=State.Scavenge.quantity(value)
	return n
