extends RefCounted
## 街坊共用同一辆车、同一批物资和同一张时刻表。只在街区时钟经过整数秒时结算。
## 这里不依赖节点。读档、补时与正常行走走同一套事件顺序。
const State = preload("res://game/campaign_state.gd")
const Cases = preload("res://game/city_cases.gd")
const Relief = preload("res://game/city_relief.gd")
const Convoy = preload("res://game/city_convoy.gd")
const CRISES := ["连日暴雨","水站停供","分区停电"]
const PLEDGES := ["送一份药到卫生站","把饮水送到卫生站","给卫生站带一份燃料"]
const PLACES := {"shop":"修车铺","kitchen":"早餐铺","flat":"梧桐里","base":"油站","clinic":"卫生站","market":"兴隆百货","corner":"二十四时便利","parcel":"快递驿站","sewing":"裁缝店","club":"社区活动室","printer":"打印店"}
const OUTCOMES := {"stay":"守住门灯","ride":"赶上末班车","move":"整队搬迁","union":"一条街的饭桌"}
const PERSONAL := [
	"梁野把没送完的单子夹回了车筐。他说有一户还在等。",
	"苏晚把空药盒带在身边。她总说，答应了人就得去。",
	"周桥记得每一辆车的声音。谁借了车，他也记得。",
	"鲁青清点了三遍铺位。他担心今晚有人要睡在雨棚底下。",
	"沈老师翻出一摞作业本。她想把没来领饭的名字抄一遍。"
]
const FAREWELLS := [
	"我去把最后几单送完。你们别等我吃饭。",
	"卫生站还缺人，别再替我排晚班了。",
	"车行那边还留着我的工位。扳手我带走了。",
	"棚子底下那几个人，我总不能一直让他们淋着。",
	"我去守粥锅了。今天又有两个孩子没吃上。"
]

var s: State
var d: Dictionary = {}
var dirty := false
var cache_changed := false
var last_line := ""
var noise := ""
var protected_search := ""
var scout := -1
var escort_busy := false

func roll(key: String, count: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/城南/%s"%[s.seed_value,key])
	return rng.randi_range(0,count-1)

func setup(state: State, fresh: bool) -> void:
	s=state
	dirty=false
	cache_changed=false
	last_line=""
	noise=""
	protected_search=""
	scout=-1
	escort_busy=false
	if fresh:
		s.events.city={
			"version":1, "crisis":roll("危机",3), "shift":-1, "sec":0, "journal":[], "trail":{},
			"bonds":[0,0,0,0,0], "traits":[], "away":[], "breaks":[],
			"rep":{"shop":0,"kitchen":0}, "contacts":{}, "rumours":[], "delivered":{},
			"cart":"shop", "couple":"waiting", "helper":-1, "driver":-1, "team":[],
			"rescue":"idle", "pledge":"", "job_end":0, "resident":"none", "due":-1,
			"stores":3+roll("余粮",2), "taken":{}, "paid":0, "gift":0, "radio":0,
			"plans":[], "goal":"flat", "sheltered":0, "spare":1, "path":"", "closing":[],
			"early":roll("老师傅的约定",3)==0, "risk":roll("楼梯扶手",3),
			"market_first":roll("后门钥匙",2)==0,
			"family_note":"", "supper":""
		}
		d=s.events.city
		for i in State.NAMES.size():
			d.traits.append(roll("脾气/%d"%i,3))
			s.crew[i].memory=PERSONAL[i]
		for day in 3:
			d.plans.append(make_plan(day))
	else:
		d=s.events.get("city",{})
	if active() and int(d.shift)!=s.watch and s.ending.is_empty():
		begin_day()

func active() -> bool:
	return not d.is_empty()

func make_plan(day:int) -> Dictionary:
	# 保持旧街坊的三天种子不变。再往后只生成并保存当天的班表，留住临时改道。
	var diverted := day == 1 if day < 3 else roll("取粮路/%d"%day,2)==1
	var roster := {
		"run":65+roll("取粮/%d"%day,37), "go":131+roll("赴约/%d"%day,31),
		"shop":72+roll("来车/%d"%day,29), "stray":92+roll("敲门/%d"%day,60),
		"market":"market" if bool(d.market_first)!=diverted else "corner",
		"rumour":31+roll("传话/%d"%day,30), "visitor":roll("过客/%d"%day,3)
	}
	if day>=3:roster.day=day
	return roster

func on_outer_line() -> bool:
	return s.endless and s.watch>=3

func plan() -> Dictionary:
	return d.today if on_outer_line() else d.plans[s.watch]

func stamp(sec: int) -> String:
	var minutes:=360+int(sec*3.6)
	return "%02d:%02d"%[minutes/60,minutes%60]

func log_line(who:String, line:String, aloud:=true) -> void:
	d.journal.append({"day":s.watch,"time":int(d.sec),"from":who,"text":line})
	if d.journal.size()>70:
		d.journal.pop_front()
	if aloud:
		last_line=who+"　"+line
	dirty=true

func trace_at(place:String, line:String) -> void:
	d.trail[place]={"day":s.watch,"time":int(d.sec),"text":line}
	dirty=true

func remember(person:int, line:String, change:=0) -> void:
	if person<0 or not s.crew[person].alive:
		return
	s.crew[person].memory=line
	d.bonds[person]=clampi(int(d.bonds[person])+change,-4,4)
	dirty=true

func standing(who:String) -> int:
	return int(d.rep[who])

func reputation(who:String, delta:int) -> void:
	d.rep[who]=clampi(standing(who)+delta,-4,5)
	dirty=true

func absent(i:int) -> bool:
	return active() and (i in d.away or i in d.breaks)

func available(i:int) -> bool:
	return i>=0 and i<s.crew.size() and s.crew[i].alive and i!=s.leader and i!=scout and not absent(i) and not (s.watch==1 and int(s.events.get("sent_water",-1))==i)

func company() -> int:
	var i:=int(s.events.get("buddy",-1))
	if s.events.get("alone",false) or (s.watch==1 and s.events.has("sent_water")):
		return -1
	return i if available(i) else -1

func begin_day() -> void:
	d.shift=s.watch
	d.sec=0
	if on_outer_line():
		d.today=make_plan(s.watch)
		if (s.watch-3)%2==0:
			# 卫生站一个缺口持续两天。新状况不会抹掉旧凭据或改写已经送达的货。
			d.crisis=(int(d.crisis)+1+roll("轮换/%d"%s.watch,2))%CRISES.size()
			d.delivered.erase("clinic")
			d.water_shared=false
			log_line("值班员","今天起，城南"+CRISES[d.crisis]+"。卫生站要重新登记物资。",false)
	d.broadcast=""
	d.day_job="idle"
	d.worker=-1
	d.work_due=0
	d.help=false
	d.hauled=false
	d.barter=false
	d.apology=false
	d.chore=false
	d.promised_day=false
	d.market_msg=""
	d.resident="none"
	d.due=-1
	d.invite=false
	d.dispute=false
	d.away.clear()
	if s.watch==0:
		d.helper=1
		log_line("梧桐里 · 杜姨","我老伴下不了楼。窗外晒着条红被单，瞧得见吗？",false)
		log_line("苏晚","天黑前我会去。周桥，修车铺那辆三轮还在不在？",false)
		if d.early:
			log_line("修车铺 · 贺师傅","我也听见了。要是车还在，上午我会先跑一趟。",false)
		elif d.risk==2:
			log_line("门卫","二楼那截扶手松了。一个人可别硬抬。",false)
	else:
		d.goal="clinic" if not d.delivered.has("clinic") else "kitchen"
		log_line("卫生站",("昨晚的东西收到了。还缺人手。" if d.delivered.has("clinic") else "还能听见吗？"+PLEDGES[d.crisis]+"，赶在天黑以前。"),false)
		if d.couple=="school" and s.watch<=2:
			log_line("杜姨","被单我带到小学去了。"+("早餐铺留的那两碗粥，你们记得领。" if int(d.gift)>0 else "这边有灯，我老伴终于睡着了。"),false)
		elif d.couple=="home" and s.watch<=2:
			log_line("陈伯","两双筷子洗干净了。我去门口替你们看车。",false)
		elif d.couple=="missing" and s.watch<=2:
			log_line("门卫","梧桐里还有一盏灯亮着。敲了门，里面没有回声。",false)
	log_line("方姨","我去%s看看还有没有米。要换粥的，等我回来。"%PLACES[plan().market])
	Cases.start(self)
	Relief.start(self)
	if on_outer_line():Convoy.start(self)
	if d.cart=="player":
		log_line("车行","三轮借条还在我这儿，别忘了你答应过的事。",false)
	dirty=true

func cart_job() -> bool:
	return d.rescue=="shop"

func on_trip() -> bool:
	return d.rescue in ["out","hurt"] or d.day_job=="out" or cart_job()

func supper_cost() -> int:
	return int(d.sheltered)+2*int(d.couple=="home")

func market_out() -> bool:
	return int(d.sec)>=int(plan().run)-25 and int(d.sec)<int(plan().run)+25

func shop_out() -> bool:
	return cart_job() or d.cart=="haul"

func worker_site(i:int) -> String:
	return "clinic" if i==1 else "shop" if i==2 else "kitchen"

func schedule_word(source:String, dest:String, msg:String, delta:int) -> void:
	# 一张口信有出发时间和送达人。没有人传话，另一方就不知道。
	d.rumours.append({"day":s.watch,"at":int(d.sec)+int(plan().rumour),"src":source,"dest":dest,"msg":msg,"delta":delta})
	dirty=true

func relay() -> void:
	for r in d.rumours.duplicate():
		if int(r.day)==s.watch and int(d.sec)<int(r.at):
			continue
		if r.dest=="kitchen" and market_out() or r.dest=="shop" and shop_out():
			continue
		reputation(r.dest,r.delta)
		d.rumours.erase(r)
		log_line("辗转来信","%s把话捎到了%s。%s"%[r.src,PLACES[r.dest],r.msg])

func gather() -> void:
	# 两个队伍都看同一份周目库存。已取、正在翻找和本来就空的格子不能被再次拿走。
	var market: String=plan().market
	var room_ids:=["S1","S2"] if market=="market" else ["S4","S5"]
	var found:=""
	for room in room_ids:
		for point in State.Scavenge.Data.ROOMS[room].points:
			var key:String=point.id
			if s.opened.has(key) or protected_search==key or not s.events.supplies_v2.has(key):
				continue
			var item:=str(s.events.supplies_v2[key])
			if item.is_empty() or State.Scavenge.resource(item)!=0:
				continue
			found=item
			d.taken[key]=item
			d.stores+=State.Scavenge.quantity(item)
			s.events.supplies_v2[key]=""
			cache_changed=true
			break
		if not found.is_empty():
			break
	d.market_msg="货架早空了，只好带回一沓报纸。" if found.is_empty() else "拿走了"+found+"，记在粥铺的账上了。"
	trace_at(market,"方姨的粉笔字　"+d.market_msg)
	d.hauled=true

func hand_over(route:String,by_shop:=false) -> void:
	var school:=route=="school"
	d.couple=route
	d.goal="kitchen" if school else "base"
	d.family_note="人送到小学了。两只搪瓷碗在方姨那儿。" if school else "两位老人已安顿在油站，每晚要多留两份饭。"
	if by_shop:d.family_note="贺师傅送他们去了小学。两碗粥给了跑腿的师傅。"
	trace_at("flat",d.family_note)
	if school:
		d.gift=0 if by_shop else 2
		schedule_word("杜姨","kitchen","「给贺师傅留两碗，他推了一路。」" if by_shop else "「给替我推车的人留两碗。」",1)
	else:
		schedule_word("陈伯","shop","「油站那儿还肯留铺位。」",1)
	if s.crew[1].alive:
		remember(1,"红被单收进来了。这回我们说话算了数。",2)
	log_line("梧桐里",d.family_note)

func free_team() -> void:
	for i in d.team:
		d.away.erase(i)
	d.team=[]
	d.driver=-1
	if d.cart=="crew" or d.cart=="garage":
		d.cart="shop"
	d.rescue="done"
	d.job_end=0

func depart_shop() -> void:
	if d.couple!="waiting" or d.cart!="shop" or d.rescue!="idle":
		return
	d.rescue="shop"
	d.cart="garage"
	d.job_end=int(d.sec)+35
	trace_at("shop","铁门背后的字　去梧桐里抬人。贺。")
	log_line("贺师傅","三轮推走了，梧桐里我去。")

func warn_departure() -> void:
	if d.couple!="waiting" or d.rescue!="idle":
		return
	var person:=1 if available(1) else (2 if available(2) else -1)
	d.helper=person
	if person<0:
		log_line("梧桐里","楼道里没听见脚步。你们谁能来？")
		return
	if d.pledge=="delay" and int(d.bonds[person])>=0:
		log_line(State.NAMES[person],"我再等一会儿。天黑之前，给我个准信。")
		return
	var comment:="我和周桥去。你先走，别等我回头救你。" if person==1 and available(2) and int(d.traits[2])!=0 else "我得去趟梧桐里。你要拦我，就当面把话说清楚。"
	if d.pledge=="self":
		comment="你说你去接人，可我还没等到消息。我再等半分钟。"
	log_line(State.NAMES[person],comment)

func depart_crew() -> void:
	if d.couple!="waiting" or d.rescue!="idle":
		return
	var person:=int(d.helper)
	if d.pledge=="delay" and person>=0 and int(d.bonds[person])>=0:
		log_line(State.NAMES[person],"我留下。不过门口那盏灯，得给他们亮着。")
		return
	if not available(person) or s.bleed>0:
		log_line("电台","答应出门的人还脱不开身。梧桐里只能靠你了。")
		return
	d.team=[person]
	if person==1 and available(2) and (int(d.traits[2])!=0 or d.pledge=="send"):
		d.team.append(2)
		d.driver=2
	if d.cart=="shop":
		d.cart="crew"
	for who in d.team:
		d.away.append(who)
		remember(who,"自己去接梧桐里的老人。")
	d.rescue="out"
	d.job_end=int(d.sec)+32
	d.goal="flat"
	var note:="车是我借她的。别怪她。——周桥" if d.driver==2 and d.cart=="crew" else "%s留了字条　我去梧桐里。"%State.NAMES[person]
	trace_at("base",note)
	log_line("门缝里的纸",note)

func finish_trip() -> void:
	if d.rescue=="shop":
		free_team()
		hand_over("school",true)
		reputation("shop",1)
		trace_at("shop","后轮缠着一根红棉线。贺师傅推着车回来了。")
	elif d.rescue=="out":
		var person:=int(d.helper)
		var strain:=int(d.risk)+int(d.crisis==0)+int(s.crew[person].get("missed",0)>0)
		var support:=int(d.cart=="crew")+int(d.driver>=0)+int(d.help)
		if support<1 or strain>support:
			d.rescue="hurt"
			d.job_end=int(d.sec)+62
			s.crew[person].hp=maxi(1,int(s.crew[person].hp)-38)
			remember(person,"在梧桐里门前摔伤。")
			log_line(State.NAMES[person],"楼梯塌了一截！我在红被单下面，快来……还剩 62 秒。")
			noise="flat"
		else:
			free_team()
			hand_over("school")
	elif d.rescue=="hurt":
		var person:=int(d.helper)
		s.crew[person].memory="最后的声音来自梧桐里。名字还留在饭桌上。"
		s.crew[person].alive=false
		s.crew[person].hp=0
		if d.cart=="crew":
			d.cart="flat"
		free_team()
		d.couple="missing"
		d.family_note="红被单还在。门口只剩半张借车条。"
		trace_at("flat",d.family_note)
		log_line("静电声",State.NAMES[person]+"失联了。接下来，没人再应那一头的呼号。")

func day_worker() -> int:
	var best:=-1
	var need:=-99
	for i in s.crew.size():
		if not available(i):
			continue
		var score:=int(s.crew[i].get("missed",0))*4-int(d.bonds[i])*2+int(d.traits[i])+int(i==4)
		if score>need:
			best=i
			need=score
	return best

func announce_worker() -> void:
	var who:=day_worker()
	d.worker=who
	if who<0:
		return
	d.day_job="warn"
	d.dispute=int(d.bonds[who])<=-2 or int(s.crew[who].get("missed",0))>=2
	var line:String=FAREWELLS[who] if d.dispute else "我想去早餐铺帮工，换一份口粮。你需要我就提前说。"
	log_line(State.NAMES[who],line)

func worker_leaves() -> void:
	var who:=int(d.worker)
	if d.day_job not in ["warn","insist"]:
		return
	if not available(who) or s.bleed>0:
		d.day_job="done"
		log_line("换班簿","人手不够，今天的帮工取消。")
		return
	if d.dispute:
		d.breaks.append(who)
		d.day_job="done"
		remember(who,FAREWELLS[who],-1)
		d.goal=worker_site(who)
		log_line(State.NAMES[who],"我去"+PLACES[d.goal]+"了。要聊，就过来找我。")
		trace_at("base",FAREWELLS[who])
	else:
		d.day_job="out"
		d.work_due=int(d.sec)+62
		d.away.append(who)
		remember(who,"去早餐铺替方姨搭把手。")
		log_line(State.NAMES[who],"我去帮工，这一趟你得自己多小心。")

func finish_work() -> void:
	var who:=int(d.worker)
	d.away.erase(who)
	d.day_job="done"
	reputation("kitchen",1)
	if int(d.stores)>0:
		d.stores-=1
		d.paid+=1
		s.stock[0]=int(s.stock[0])+1
		remember(who,"替粥铺搭了把手，带回了一份热饭。",1)
		log_line(State.NAMES[who],"粥只剩一碗。放油站了，你们分。")
	else:
		remember(who,"洗了一摞空饭盒，粥棚已经没米了。")
		log_line(State.NAMES[who],"粥锅都洗了。今天没带回吃的。")

func tick() -> void:
	var t:=int(d.sec)
	var p:=plan()
	if t==int(p.run)-25:
		trace_at("kitchen","方姨出门取粮。门口挂的饭牌还在。")
	if t==int(p.run):
		gather()
	if t==int(p.run)+25:
		log_line("早餐铺","从%s回来了。%s"%[PLACES[p.market],d.market_msg])
		trace_at("kitchen","灶台贴着新账　"+d.market_msg)
	if s.watch==0:
		if t==int(p.shop) and d.early:
			depart_shop()
		if t==int(p.go)-32:
			warn_departure()
		if t==int(p.go):
			depart_crew()
		if int(d.job_end)>0 and t==int(d.job_end):
			finish_trip()
		if t==255 and d.couple=="waiting" and d.rescue=="idle":
			d.couple="missing"
			d.family_note="门开着，一行泥印消失在街口。老人已经不在了。"
			trace_at("flat",d.family_note)
			remember(1,"我答应过天黑以前到。可我们没去。",-2 if d.pledge=="self" else -1)
			log_line("门卫","红被单还在，人已经走了。")
	else:
		if t==int(p.go)-38:
			announce_worker()
		if t==int(p.go):
			worker_leaves()
		if t==int(d.work_due) and d.day_job=="out":
			finish_work()
		if t==int(p.shop) and d.cart=="shop" and not d.delivered.has("clinic"):
			d.cart="haul"
			trace_at("shop","车送去卫生站了。别再空跑。")
			log_line("修车铺","我去卫生站，三轮晚点还。")
		if t==int(p.shop)+74 and d.cart=="haul":
			d.cart="shop"
			d.spare=mini(4,int(d.spare)+1) if s.endless else int(d.spare)+1
			trace_at("shop","车上带回一包拆下来的零件。")
			log_line("贺师傅","回来了，拆下来一个能用的零件。")
	if (t==int(d.due) or (t==int(p.stray) and s.watch>0)) and d.resident=="none":
		d.resident="waiting"
		d.due=t+66
		trace_at("base","雨棚底下有人抱着行李，在等一句回话。")
		log_line("门岗","有人在油站等。请在 66 秒内回来决定接不接。")
	elif d.resident=="waiting" and t==int(d.due):
		refuse(true)
	if t==238 and d.promised_day and not d.delivered.has("clinic"):
		d.promised_day=false
		remember(1,"卫生站又打电话来了。下次别替我许诺。",-1)
		schedule_word("值班护士","kitchen","约好的补给没到。",-1)
		log_line("卫生站","窗口关了，东西只能下次再收。")
	if t==250 and d.cart=="player":
		reputation("shop",-1)
		remember(2,"贺师傅收摊了。欠的车还没还。",-1)
		log_line("车行","空位给你留了一天。明天还有人用车。")
	Cases.advance(self)
	Relief.advance(self)
	if on_outer_line():Convoy.advance(self)
	if t==258:
		log_line("值班台","夜间频段已开。你可以回油站，也可以再跑一趟。")
	relay()

func advance(until:int) -> void:
	if not active() or not s.ending.is_empty():
		return
	var target:=clampi(until,0,300)
	while int(d.sec)<target:
		d.sec+=1
		tick()

func refuse(late:bool) -> void:
	if d.resident!="waiting":
		return
	d.resident="left"
	trace_at("base","桌上是张退回来的饭票。雨棚下没人了。")
	if d.invite:
		schedule_word("没进门的街坊","kitchen","油站说有空位，人到了却没开门。",-2)
		remember(4,"大家听见了你的广播。现在要怎么解释？",-2)
	log_line("门岗","等门的人已经走了。" if late else "门闩扣上了。有人在檐下停了一会儿，走远了。")

func tag_place(id:String) -> String:
	if id.begins_with("friend"):
		return worker_site(int(id.trim_prefix("friend")))
	return id

func has_delivery() -> bool:
	match int(d.crisis):
		0: return s.available(1)>0 or s.items.has(0)
		1: return s.water_slot()>=0
		_: return s.available(3)>0

func visitor_hint() -> String:
	match int(plan().visitor):
		0: return "布袋里有股米糠味。他问能不能拿米换个铺位。"
		1: return "她提着一只搪瓷缸，反复说自己两天没吃饭了。"
		_: return "来人问了两次米缸放哪儿，却没问铺位在哪。"

func couple_line() -> String:
	match str(d.couple):
		"waiting":
			match str(d.rescue):
				"shop": return "贺师傅已经推车往这儿赶了。门卫把楼道清了出来。"
				"out": return State.NAMES[d.helper]+"在赶来的路上，扶手有一截是空的。"
				"hurt": return State.NAMES[d.helper]+"受伤了。再晚一点，恐怕连人也找不到。"
			return "二楼有人隔着栏杆喊「能来搭把手吗？」楼下靠着半张折叠椅。"
		"escort": return "两位老人跟在你身后。去早餐铺找方姨，或回油站交接。"
	return d.family_note

func staying() -> int:
	return s.living()-d.breaks.size()

func home_line() -> String:
	var cost:=supper_cost()
	return "晚饭需要 %d 份，油站存粮 %d 份。"%[staying()+cost,int(s.stock[0])]+("其中街坊 %d 份。"%cost if cost>0 else "")

func cart_line() -> String:
	return {"shop":"三轮停在修车铺","player":"你拿着三轮车钥匙","garage":"贺师傅推车去梧桐里了","crew":"车让同伴借走了","haul":"车在送零件","flat":"车落在梧桐里了"}[d.cart]

func site_line(place:String) -> String:
	if on_outer_line():
		var outer:=Convoy.line(self,place)
		if not outer.is_empty():return outer
	if place==d.relief.at and d.relief.stage=="open":return Relief.line(self)
	match place:
		"shop":
			if shop_out() or d.cart=="haul":return "修车铺的门虚掩着。"+cart_line()+"。"
			return cart_line()+"。"+("贺师傅收起账本，不肯再赊车了。" if standing("shop")<0 else "贺师傅用旧票根写借条，习惯在背面写上还车时间。")
		"kitchen":
			if market_out():return "灶火已经关了。方姨去"+PLACES[plan().market]+"找米了。"
			return "锅边还压着 %d 张饭票。"%int(d.stores)+("方姨把小碗翻回去了。她想先听你解释。" if standing("kitchen")<0 else "「一个人只能换一回，后面还有人等着吃。」")
		"flat":return couple_line()
		"clinic":
			if d.delivered.has("clinic"):return "走廊里有人念起了油站的呼号。值班簿上盖着一枚蓝章。"
			return ["积水没过了库房，干净的药和绷带都能用。","水龙头里只有铁锈味。护士把空水壶挂在门把手上。","冷藏柜的温度一直往上爬。小发电机没有油。"][d.crisis]
		"base":return visitor_hint() if d.resident=="waiting" else home_line()
		"market","corner":return "地上有刚划过的粉笔痕。"
		"work":return "袖口卷到了手肘。这里很忙，得等帮工结束才能回队。"
		"cart":return cart_line()+"。"
	if place==Cases.site(self):return Cases.line(self,place)
	if place.begins_with("friend"):
		var i:=int(place.trim_prefix("friend"))
		return State.NAMES[i]+"把椅子往旁边挪了挪。「你先坐。咱们把上次的事说完。」"
	return ""

func offer(menu:Array,code:String,label:String,blocked:=false) -> void:
	menu.append({"code":code,"label":label,"blocked":blocked})

func actions(place:String) -> Array:
	var options:=[]
	var t:=int(d.sec)
	var p:=plan()
	var pending:bool=d.couple=="waiting" and d.rescue=="idle"
	Relief.offer(self,place,options)
	Cases.offer(self,place,options)
	if on_outer_line():Convoy.offer(self,place,options)
	match place:
		"radio":
			if d.broadcast=="" and t<=205:
				offer(options,"invite","广播油站地址，答应留一张铺位",d.resident!="none")
				if pending and d.cart=="shop" and t<181:
					offer(options,"call","请车行代接　·　三轮和两碗粥归师傅",standing("shop")<0)
				offer(options,"private","只给早餐铺回话　·　透露一处粮源")
			if pending and t<int(p.go) and d.pledge=="":
				offer(options,"pledge","我去接，给我留到 "+stamp(p.go))
				if available(1) or available(2):
					offer(options,"delay","劝苏晚留下　·　她会自己决定" if available(1) else "让周桥先留下")
					offer(options,"send","支持他们自行接人　·　届时可能独行")
			if d.day_job=="warn":
				offer(options,"keep","跟"+State.NAMES[d.worker]+"谈谈，请对方留下")
			if not d.delivered.has("clinic") and not d.promised_day and t<211:
				offer(options,"promise","答应在 "+stamp(238)+" 前"+PLEDGES[d.crisis])
			if d.resident=="waiting":
				offer(options,"accept","留宿　·　每晚多留一份饭")
				offer(options,"deny","婉拒门外的人")
		"shop":
			if not shop_out() and d.cart!="haul":
				if d.cart=="shop":
					offer(options,"borrow","借走三轮车　·　请在 "+stamp(250)+" 前归还",standing("shop")<0 or t>=250)
				elif d.cart=="player":
					offer(options,"return","把车还给贺师傅",d.couple=="escort")
				if not d.chore and t<240:
					offer(options,"fix","替贺师傅补内胎　·　动静大，得零件",int(d.spare)<1)
				if pending and d.cart=="shop" and t<181:
					offer(options,"call","请他现在去接人　·　两碗粥归师傅",standing("shop")<0)
		"flat":
			if d.rescue=="hurt":
				offer(options,"aid","扶起"+State.NAMES[d.helper]+"，搭把手送老人下楼")
			if d.rescue=="out" and not d.help:
				offer(options,"assist","清空楼梯口，留下接应记号")
			if pending and not escort_busy and t<230:
				var capable:bool=company()>=0 or d.cart=="player" or d.help
				offer(options,"escort","送两位老人下楼　·　去早餐铺或油站" if capable else "需同伴、三轮车或先清楼道",not capable)
				if not d.help:
					offer(options,"assist","搬开楼梯杂物　·　附近会听见")
			if d.cart=="flat":
				offer(options,"recover","拿回遗落的车钥匙")
		"kitchen":
			if not market_out():
				if d.couple=="escort":
					offer(options,"school","交给方姨，转去小学安置点")
				if int(d.gift)>0:
					offer(options,"porridge","拿走杜姨留下的两份粥")
				if not d.barter:
					offer(options,"trade","灶上缺水，暂不收零件" if Relief.dry(self) else "用一份零件换两碗粥",Relief.dry(self) or standing("kitchen")<0 or s.available(2)<1 or d.stores<2)
					offer(options,"water","用饮水换一碗粥",standing("kitchen")<0 or s.water_slot()<0 or d.stores<1)
				if not d.apology:
					offer(options,"give","捐一份随身口粮，请她照顾街坊",s.available(0)<1)
		"clinic":
			if not d.delivered.has("clinic") and t<238:
				offer(options,"deliver",["留下药品或绷带","留下饮水","留下燃料"][d.crisis],not has_delivery())
		"base":
			if d.couple=="escort":
				offer(options,"home","在油站安置老人　·　每晚两份饭")
			if d.resident=="waiting":
				offer(options,"accept","给门外的人留一张铺位")
				offer(options,"deny","请对方另寻去处")
		_:
			if place.begins_with("friend") and int(place.trim_prefix("friend")) in d.breaks:
				offer(options,"rejoin","分一份随身口粮，一起回家" if s.available(0)>0 else "需要随身口粮，可回值班台领一份",s.available(0)<1)
	return options

func do_action(place:String, code:String) -> bool:
	var allowed:=false
	for choice in actions(place):
		if choice.code==code and not choice.blocked:
			allowed=true
			break
	if not allowed:
		return false
	if (on_outer_line() and Convoy.act(self,place,code)) or Cases.act(self,place,code) or Relief.act(self,code):
		dirty=true
		return true
	match code:
		"invite":
			d.broadcast=code
			d.invite=true
			d.due=int(d.sec)+31
			log_line("公开频段","油站有个干铺位。听到的，来敲两下门。")
			d.goal="base"
		"private":
			d.broadcast=code
			reputation("kitchen",1)
			if int(d.sec)<int(plan().run)-25:
				plan().market="corner" if plan().market=="market" else "market"
			log_line("方姨","只跟我说就行。"+("我改去"+PLACES[plan().market]+"。" if int(d.sec)<int(plan().run)-25 else "明天也留意着点。"))
		"call":
			if place=="radio": d.broadcast=code
			depart_shop()
		"pledge","delay","send":
			d.pledge={"pledge":"self","delay":"delay","send":"send"}[code]
			var person:=1 if available(1) else (2 if available(2) else -1)
			d.helper=person
			var refused:bool=person<0 or int(d.traits[person])==2 or int(d.bonds[person])<0
			if code=="delay" and refused:
				d.pledge="refused"
			var msg: String={"pledge":"你说你亲自去。我等到"+stamp(plan().go)+"。","delay":"这次听你的。老人还在等，咱们得另想办法。","send":"我会去。车若还在，能快一些。"}[code]
			if code=="delay" and refused:
				msg="不行，我已经答应了。到 "+stamp(plan().go)+" 我自己去。"
			log_line(State.NAMES[person] if person>=0 and s.crew[person].alive else "值班簿",msg)
			d.goal="flat"
		"keep":
			var who:=int(d.worker)
			if not d.dispute and int(d.bonds[who])>=0:
				d.day_job="done"
				log_line(State.NAMES[who],"成。我留下，粥铺那碗饭就不要了。")
			else:
				d.day_job="insist"
				log_line(State.NAMES[who],"你先顾好你自己。我到点照走。")
		"promise":
			d.promised_day=true
			d.goal="clinic"
			log_line("卫生站","说定了，"+stamp(238)+" 前到。晚了就得等明天。")
		"accept":
			d.resident="admitted"
			d.sheltered+=1
			d.goal="base"
			var visitor:=int(plan().visitor)
			var msg:="客人在雨棚下搭起了铺盖。"
			if visitor==0:
				s.stock[0]=int(s.stock[0])+2
				msg="米袋里有两份口粮。客人把它们倒进了公用的缸。"
			elif visitor==2 and not d.delivered.has("clinic") and s.boards==0 and int(s.stock[0])>0:
				s.stock[0]=int(s.stock[0])-1
				d.sheltered-=1
				d.resident="gone"
				msg="铺位空了。米缸少了一份饭，脚印一直到后门。"
				remember(3,"没人守后门。丢的那份米我记得。",-1)
			else:
				schedule_word("住客","shop","门口给人留了一张干铺。",1)
				remember(4,"好歹有人肯给他们开门。",1)
			trace_at("base",msg)
			log_line("门岗",msg)
		"deny": refuse(false)
		"borrow","recover":
			d.cart="player"
			d.erase("cart_at")
			d.erase("cart_yaw")
			d.goal="flat" if d.couple=="waiting" else "shop"
			log_line("借车条","三轮的钥匙在你手里。车行今晚 "+stamp(250)+" 收摊。")
			trace_at("shop","锁扣空了，车钥匙在油站的人手里。")
		"return":
			d.cart="shop"
			d.erase("cart_at")
			d.erase("cart_yaw")
			if not d.delivered.has("cart") and int(d.sec)<250:
				d.delivered.cart=s.watch
				reputation("shop",1)
				remember(2,"这一次把车完好无损地还了。",1)
			trace_at("shop","车把上系着新绳，贺师傅把借车条划掉了。")
			log_line("贺师傅","成，把车留在这儿。")
		"fix":
			d.spare-=1
			d.chore=true
			noise="shop"
			s.bag[2]=int(s.bag[2])+1
			reputation("shop",1)
			log_line("贺师傅","气打足了。这个零件归你，拿去粥铺也行。")
		"aid":
			var person:=int(d.helper)
			remember(person,"倒地时看见你一路跑过来。",2)
			if s.available(1)>0:
				s.consume_resource(1,false)
				s.crew[person].hp=mini(100,int(s.crew[person].hp)+22)
			free_team()
			hand_over("school")
			remember(person,"我记得你跑来扶我的样子。",1)
		"assist":
			d.help=true
			noise="flat"
			log_line("楼道","挪开椅子，腾出一条能抬人的路。响声一直传到巷口。")
		"escort":
			d.couple="escort"
			d.goal="kitchen"
			d.rescue="done"
			log_line("杜姨","慢些。带我们到早餐铺找方姨，或者去你们的油站。")
		"home","school": hand_over(code)
		"porridge":
			s.bag[0]=int(s.bag[0])+int(d.gift)
			d.gift=0
			log_line("方姨","杜姨特意留了两碗。带回去，别洒了。")
		"water","trade":
			var n:=1 if code=="water" else 2
			if code=="water":
				s.remove_item(s.water_slot())
				d.water_shared=true
			else:s.consume_resource(2,false)
			d.stores-=n
			d.paid+=n
			s.bag[0]=int(s.bag[0])+n
			d.barter=true
			reputation("kitchen",1)
			log_line("方姨","一手交一手。%d 份口粮装好了。"%n)
		"give":
			s.consume_resource(0,false)
			d.stores+=1
			d.apology=true
			reputation("kitchen",2)
			schedule_word("方姨","shop","油站的人肯分粮。",1)
			log_line("早餐铺","饭票翻了过来。方姨说会托人给修车铺捎句话。")
		"deliver":
			match int(d.crisis):
				0:
					if s.available(1)>0:s.consume_resource(1,false)
					else:s.remove_item(s.items.find(0))
				1:s.remove_item(s.water_slot())
				2:s.consume_resource(3,false)
			d.delivered.clinic=s.watch
			d.radio+=1
			remember(1,"卫生站等到我们了。",1)
			schedule_word("值班护士","kitchen","卫生站能开门了，记住这个呼号。",2 if d.promised_day else 1)
			d.promised_day=false
			log_line("卫生站","记上你的呼号。以后来人，我会帮你核实身份。")
		"rejoin":
			var who:=int(place.trim_prefix("friend"))
			s.consume_resource(0,false)
			d.breaks.erase(who)
			s.crew[who].missed=0
			remember(who,"我们坐下来分了饭。我愿意再试一次。",3)
			log_line(State.NAMES[who],"给我留双筷子。我在油站等你。")
	dirty=true
	return true

func learn(site:String, token:String) -> void:
	if not active() or d.contacts.has(token):
		return
	d.contacts[token]=true
	d.radio+=1
	var lines:={
		"超市":"饭票背面有方姨的记号。早餐铺收零件，也收水。",
		"公寓":"住户簿上那户人名下面压着一个旧号码，可以用来联系车队。",
		"诊所":"值班簿附了求助条。"+PLEDGES[d.crisis]+"。",
		"便利店":"柜台下面是备用频道的频率。",
		"路障":"抄下夜车呼号。接驳的人也用这条频段。" if s.endless else "抄下夜车呼号。三天后，也许能用得上。"
	}
	log_line("抄件",lines.get(site,"抄到一段可用的频率。"))

func route_reason(route:String) -> String:
	match route:
		"stay": return ""
		"ride":
			if int(d.radio)<2 and standing("shop")<2 and int(s.stock[3])<1:
				return "需两份情报、车行担保或一份燃料"
		"move":
			if d.cart!="player" and not d.delivered.has("cart") and standing("shop")<2:
				return "借到车、按时还过车或获得车行担保"
			if int(s.stock[0])<2:return "留两份路粮"
		"union":
			if standing("shop")<1 or standing("kitchen")<1:return "须两处街坊都愿意帮忙"
			if d.couple not in ["home","school"] and int(d.sheltered)<1:return "先帮老人安顿或收留一位街坊"
			if not d.delivered.has("clinic") and not s.medbay:return "还需要卫生站或油站医务位"
		_:return "去向不明"
	return ""

func settle(route:String) -> bool:
	if not active() or not s.ending.is_empty() or not s.can_report() or on_trip() or d.couple=="escort" or d.resident=="waiting":
		return false
	var final:=s.is_final_watch()
	if final and not route_reason(route).is_empty() or not final and route!="next":
		return false
	advance(300)
	if final and route=="ride" and int(d.radio)<2 and standing("shop")<2:s.stock[3]=int(s.stock[3])-1
	if final and route=="move":s.stock[0]=int(s.stock[0])-2
	if final and route=="union":
		var need:=maxi(0,staying()+supper_cost()-int(s.stock[0]))
		var shared:=mini(need,int(d.stores))
		if shared>0:
			d.stores-=shared
			d.paid+=shared
			s.stock[0]+=shared
			d.followup.append("方姨把锅端了过来。这顿饭补上了 %d 份。"%shared)
	var seats:=supper_cost()
	var fed:=mini(seats,int(s.stock[0]))
	s.stock[0]=int(s.stock[0])-fed
	if fed<seats:
		d.sheltered=maxi(0,int(d.sheltered)-(seats-fed))
		remember(4,"铺位有了，没能把饭分足。",-1)
		log_line("饭桌","少了 %d 份客饭。有人抱着铺盖往外走。"%(seats-fed),false)
	if d.cart=="player" and d.couple=="waiting":
		trace_at("shop","空荡荡的车位。")
	var kept:String=s.crew[s.leader].memory
	if not s.report():
		return false
	s.crew[s.leader].memory=kept
	d.supper="每双筷子都动了。" if s.events.no_meal.is_empty() else "没吃上饭　"+"、".join(s.events.no_meal)
	if s.events.no_meal.size()*2>=staying():d.famine+=1
	if final:
		d.path=route
		s.ending=OUTCOMES[route]
		d.closing=[{"stay":"车声沿外环路远去。油站那盏灯还亮着。","ride":"车门合上前，你把旧频率写在了起雾的玻璃上。","move":"锅和铺盖捆上三轮，你们沿河堤去找下一个住处。","union":"两张桌子搬到雨棚下，贺师傅把修车铺的钥匙也搁了上来。"}[route],d.family_note,d.supper]
		if route=="stay" and d.famine>=2:
			s.ending="各自谋生"
			d.closing[0]="有两晚，至少一半的人没吃饱。车尾灯一灭，守门的人也卷起了铺盖。"
		d.closing.append_array(d.followup)
		if not s.crew[1].alive:d.closing.append("沈老师多摆了一双筷子。她看了看苏晚的位置，又把它收了回去。")
		if d.breaks.size()>0:d.closing.append("有人选择了另一条路。"+State.NAMES[d.breaks[0]]+"没有跟你们走。")
	else:
		begin_day()
	dirty=true
	return true
