extends Node3D

const Atlas=preload("res://game/field_atlas.gd")
const Pose=preload("res://game/actor_pose.gd")
const District=preload("res://game/district.gd")
const RESCUE_TIME:=35.0
const WARNING_TIME:=3.6
const SITES:=[Vector3(-9,0,27),Vector3(10,0,28),Vector3(-9,0,9),Vector3(10,0,3),Vector3(-8,0,-7),
	Vector3(9,0,-14),Vector3(-9,0,-24),Vector3(2,0,-24),Vector3(-21,0,26),Vector3(22,0,26),
	Vector3(-21,0,1),Vector3(21,0,-1),Vector3(-6,0,-38),Vector3(-10,0,42),Vector3(10,0,42)]
var game
var state
var atlas:Atlas
var db:Dictionary
var selection:Dictionary
var stranger:Pose
var evaluation:=0.0
var step_wait:=0.0
var destination:=Vector3.ZERO
var check_time:=0.0
var alert_at:=Vector3.ZERO
var tracked:Dictionary
var scout_down:=false

func setup(g) -> void:
	game=g
	state=game.state
	atlas=game.atlas
	if not state.events.has("recon"):
		state.events.recon={"turn":0,"clock":9.0,"sources":{},"job":{},"self":"","last":"","active":"","shift":state.watch}
	db=state.events.recon
	if db.shift!=state.watch:
		db.shift=state.watch
		db.active=""
		db.sources.clear()
		db.self=""
		db.clock=8.0
		db.job={}
		atlas.data.notes.clear()
	selection={}
	tracked={}
	evaluation=0
	check_time=0
	step_wait=0
	refresh_actor()

func refresh_actor() -> void:
	if is_instance_valid(stranger):
		remove_child(stranger)
		stranger.queue_free()
	stranger=null
	if not db.sources.has(db.active):
		return
	var entry:Dictionary=db.sources[db.active]
	if entry.kind not in ["call","traveller"]:
		return
	stranger=Pose.new()
	add_child(stranger)
	stranger.position=entry.at
	stranger.dress(["guard","mechanic","teacher","rider","nurse"][int(entry.identity)%5])
	stranger.variation(entry.identity,0)
	stranger.rotation.y=float(entry.identity%17)*.36
	stranger.rest_clip="standby" if entry.kind=="call" else "idle"

func busy() -> bool:
	return not db.is_empty() and not db.job.is_empty()

func stage() -> String:
	return db.job.get("stage","") if not db.is_empty() else ""

func new_source(at:Vector3, kind:String, key:String, personality:int) -> Dictionary:
	# 意图、准备撤离的路线与惊慌程度在玩家打开地图之前确定。
	var entry:={"at":at,"key":key,"kind":kind,"identity":personality,"risk":personality%100,
		"born":state.played,"next":0.0,"seen":false,"resolved":false,"warned":false}
	db.sources[key]=entry
	return entry

func launch() -> bool:
	var identity:=posmod(hash("%d/rumour/%d/%d"%[state.seed_value,state.watch,db.turn]),2147483629)
	var hero:Vector3=game.survivor.position
	var site:=Vector3.INF
	var best:=INF
	for i in SITES.size():
		var cell:Vector2i=game.district.walkable_cell(SITES[(identity+i)%SITES.size()])
		var at:=Vector3(cell.x,0,cell.y)
		var distance:=at.distance_to(hero)
		if distance<7.0 or distance>16.0:
			continue
		var path:PackedVector2Array=game.district.navigation.get_point_path(game.district.walkable_cell(hero),cell)
		if path.is_empty() or path.size()>24:
			continue
		var visible:bool=game.district.clear_line(hero,at) and game.survivor.forward().dot((at-hero).normalized())>.5
		var score:=absf(distance-10.0)+(22.0 if visible else 0.0)
		if score<best:
			site=at
			best=score
	if not site.is_finite():
		return false
	var kind:String=["wind","traveller","group","call","traveller"][(identity/101)%5]
	if best>20.0 and kind!="wind":
		return false
	db.turn+=1
	var key:="r%d"%int(db.turn)
	var entry:=new_source(site,kind,key,identity)
	db.active=key
	refresh_actor()
	if kind=="group":
		# 先引来老街上已有的个体，玩家是否派人不会改变声源。
		game.make_noise(site,24)
	signal_source(entry)
	return true

func signal_source(entry:Dictionary) -> void:
	entry.next=state.played+5.1+float(entry.identity%9)*.19
	var at:Vector3=entry.at
	var listener:Vector3=game.survivor.position
	var strength:float=game.district.weather.strength(at,listener,23,game.district)
	var distance:=listener.distance_to(at)
	if distance>strength:
		return
	var label:String={"call":"急咳","wind":"金属轻响","traveller":"急促脚步","group":"凌乱脚步"}[entry.kind]
	var sound:String={"call":"cough","wind":"tins","traveller":"rush","group":"rush"}[entry.kind]
	var muffled:bool=not game.district.clear_line(listener,at)
	atlas.hear(at,listener,state.played,entry.key,label,muffled)
	game.audio.play_at(sound,at,.72 if muffled else 1.2)
	if not state.events.has("heard_once"):
		state.events.heard_once=true
		game.notice("有动静。打开地图，点问号决定谁去看。",4)

func heard_enemy(at:Vector3,sound:String,identity:String) -> void:
	var hero:Vector3=game.survivor.position
	var distance:=hero.distance_to(at)
	var strength:float=game.district.weather.strength(at,hero,18.0 if sound=="scream" else 13.5,game.district)
	if distance>strength or strength<=0:
		return
	var muffled:bool=not game.district.clear_line(hero,at)
	game.audio.play_at(sound,at,.37 if muffled else .96)
	if sound=="windup" or distance<1.15:
		return
	# 对每次听闻冻结一个位置。之后移动的角色不能拖着地图上的问号跑。
	var key:="h%d"%hash("%s/%d"%[identity,floori(state.played/12.0)])
	if not db.sources.has(key):
		new_source(at,"trace",key,hash(key))
	var entry:Dictionary=db.sources[key]
	if entry.resolved:
		return
	if entry.at.distance_to(at)>3.0:
		return
	atlas.hear(entry.at,hero,state.played,key,"长鸣" if sound=="scream" else "杂音" if muffled else "拖步",muffled)

func observe_entry(key:String) -> void:
	selection={}
	if not db.sources.has(key) or db.sources[key].resolved:
		return
	for note in atlas.visible_notes(state.played,Atlas.storey(game.survivor.position)):
		if note.key==key:
			selection=note
			return

func request(action:String) -> void:
	if action=="recall":
		if stage() in ["out","warn"]:
			returning("先撤回来。")
		game.field()
		game.checkpoint()
		return
	if action=="cancel_self":
		db.self=""
		game.field()
		game.checkpoint()
		return
	if selection.is_empty() or not db.sources.has(selection.key):
		game.open_menu("map")
		return
	var entry:Dictionary=db.sources[selection.key]
	if entry.resolved or state.played-selection.stamp>Atlas.PERIOD:
		game.open_menu("map")
		return
	match action:
		"pin":
			atlas.remember(selection)
			game.open_menu("map")
		"ignore":
			finish(entry,"记下响声，没去追。")
			game.field()
		"self":
			db.self=entry.key
			atlas.remember(selection)
			game.field()
			game.notice("循着声音找，留意墙角和屋檐。",3)
		"send":
			var who:int=game.buddy_index()
			if who<0 or not game.buddy.visible or busy() or game.survivor.position.y>2.6 or state.bleed>0:
				game.open_menu("map")
				return
			db.self=""
			db.job={"id":entry.key,"person":who,"stage":"out","wait":0.0,"route":[Atlas.xy(game.buddy.position)],"stuck":0.0,
				"last":game.buddy.position,"elapsed":0.0,"ping":0.0,"report_at":game.buddy.position}
			step_wait=0
			atlas.remember(selection)
			game.field()
			game.notice(state.NAMES[who]+" 去查看了。独行时无法请求就地施救。",4)
	game.checkpoint()

func finish(entry:Dictionary, message:String) -> void:
	entry.resolved=true
	atlas.forget(entry.key)
	if db.self==entry.key:
		db.self=""
	if db.active==entry.key:
		db.active=""
		db.clock=43.0+float(entry.identity%29)
		refresh_actor()
	db.last=message
	game.notice(message,4.5)

func hostile(entry:Dictionary) -> bool:
	return entry.kind=="traveller" and int(entry.risk) < clampi(54-int(state.trust)*9+(11 if state.phase()==3 else 0),16,78)

func turnout(entry:Dictionary) -> String:
	match entry.kind:
		"wind": return "是铁皮在响。棚子里面看不清。"
		"group": return "脚步往这边来了，别走大路。"
		"call": return "有人求助，又咳起来了。"
		"traveller": return "对方后退了，路口暂时能走。"
	return "脚步在拐角断了，后面没看清。"

func returning(message:String) -> void:
	var job:Dictionary=db.job
	var entry:Dictionary=db.sources[job.id]
	if job.stage!="hurt":
		atlas.report(job.route,state.played)
	finish(entry,message)
	job.stage="back"
	job.stuck=0.0
	job.elapsed=0.0
	job.wait=0.0
	step_wait=0
	game.buddy_pose.play_action("listen",.53)
	game.audio.play_at("radio",game.survivor.position)
	game.checkpoint()

func wound() -> void:
	var job:Dictionary=db.job
	var person:int=job.person
	var entry:Dictionary=db.sources[job.id]
	job.stage="hurt"
	job.wait=RESCUE_TIME
	entry.seen=true
	state.crew[person].hp=maxi(1,int(state.crew[person].hp)-41)
	state.crew[person].memory="在调查响声时受伤"
	game.make_noise(game.buddy.position,18)
	game.audio.play_at("cough",game.buddy.position)
	game.notice("电台断了。赶到最后联络处救回"+state.NAMES[person]+"。",4)
	game.checkpoint()

func aid() -> void:
	if stage()!="hurt" or game.survivor.position.distance_to(game.buddy.position)>2.3 or not game.district.clear_line(game.survivor.position,game.buddy.position):
		return
	var who:int=db.job.person
	state.crew[who].memory="被"+state.NAMES[state.leader]+"从街口救回"
	if game.has_resource(1):
		state.consume_resource(1,game.at_base())
		state.crew[who].hp=mini(100,int(state.crew[who].hp)+23)
	returning("扶起了"+state.NAMES[who]+"，先离开这里。")

func lose_scout() -> void:
	if stage()!="hurt":
		return
	var who:int=db.job.person
	state.crew[who].alive=false
	state.crew[who].hp=0
	state.crew[who].memory="最后一次通话中只听见杂音"
	var message:String=state.NAMES[who]+" 没有再回话。"
	finish(db.sources[db.job.id],message)
	db.job={}
	state.events.buddy=-1
	state.events["alone"]=true
	game.buddy.hide()
	game.checkpoint()

func leader_lost() -> void:
	if stage()=="hurt":
		lose_scout()
	elif busy():
		finish(db.sources[db.job.id],"出勤中断，同行人独自回到了电台。")
	db.job={}
	db.self=""

func approach(delta:float, target:Vector3) -> bool:
	var actor=game.buddy
	var job:Dictionary=db.job
	var origin:Vector3=actor.position
	step_wait-=delta
	if step_wait<=0 or origin.distance_squared_to(destination)<.05:
		step_wait=.24
		destination=game.district.route(origin,target)
	var step:=destination-origin
	step.y=0
	if step.length()>.03:
		var next:=origin+step.normalized()*minf(step.length(),delta*3.74)
		if game.district.clear_line(origin,next,.72):
			actor.position=next
			actor.rotation.y=lerp_angle(actor.rotation.y,atan2(-step.x,-step.z),.26)
	job.elapsed+=delta
	job.stuck+=delta
	if actor.position.distance_squared_to(job.last)>.25:
		job.last=actor.position
		job.stuck=0.0
	if job.stage=="out" and Atlas.xy(actor.position).distance_to(job.route[-1])>1.16:
		job.route.append(Atlas.xy(actor.position))
	return job.stuck<3.5 and job.elapsed<42

func update_job(delta:float) -> void:
	var job:Dictionary=db.job
	var person:int=job.person
	var entry:Dictionary=db.sources[job.id]
	var pos:Vector3=game.buddy.position
	var hero:Vector3=game.survivor.position
	match job.stage:
		"hurt":
			job.wait-=delta
			if job.wait<=0:
				lose_scout()
			return
		"back":
			if hero.y>2.6:
				hero=District.CENTERS[2]+District.Quarter.FLOOR_PORTAL
			if pos.distance_to(hero)<2.1 and game.district.clear_line(pos,hero):
				db.job={}
				game.buddy_wait=0
				game.notice(state.NAMES[person]+" 回来了。")
				game.checkpoint()
			elif not approach(delta,hero):
				job.stuck=0.0
				job.elapsed=0.0
				game.notice("同伴被挡住了。靠近最后联络处接应。")
			return
		"warn":
			job.wait-=delta
			if job.wait<=0:
				if hostile(entry) or (entry.kind=="group" and entry.risk<46):
					wound()
				else:
					if entry.kind=="call":
						state.trust+=1
					state.crew[person].memory=turnout(entry)
					returning(turnout(entry))
			return
	var target:Vector3=entry.at
	var range_m:=pos.distance_to(target)
	if range_m<3.75 and game.district.clear_line(pos,target):
		job.stage="warn"
		job.wait=WARNING_TIME
		job.report_at=pos
		job.route.append(Atlas.xy(pos))
		atlas.report(job.route,state.played)
		var warning:String={"wind":"棚子在晃。等一下。","call":"看见人了，好像在求救。","traveller":"有人喊别靠近！","group":"不对劲，脚步越来越近。","trace":"脚步停了，等一下。" }[entry.kind]
		game.notice(state.NAMES[person]+"　"+warning+"　地图可召回",WARNING_TIME)
		game.audio.play_at("radio",hero)
		game.checkpoint()
	elif not approach(delta,target):
		returning("前面过不去，沿刚才的路往回走。")
	elif job.elapsed-job.ping>3.6:
		job.ping=job.elapsed
		job.report_at=game.buddy.position
		atlas.report(job.route,state.played)

func focus_point() -> Dictionary:
	var at:Vector3=game.survivor.position
	if stage()=="hurt" and at.distance_to(game.buddy.position)<2.3 and game.district.clear_line(at,game.buddy.position):
		return {"kind":"aid","title":"扶起"+state.NAMES[db.job.person],"pos":game.buddy.position}
	# 擦肩而过只提示交谈。只有地图上主动选择「自己去」才会持续追踪。
	var key:String=db.self
	if key.is_empty() and not busy() and db.sources.has(db.active) and db.sources[db.active].kind in ["call","traveller"]:
		key=db.active
	if not db.sources.has(key):
		return {}
	var entry:Dictionary=db.sources[key]
	if not entry.resolved and at.distance_to(entry.at)<3.7 and game.district.clear_line(at,entry.at):
		return {"kind":"investigate","title":"确认动静","pos":entry.at,"key":key}
	return {}

func inspect() -> void:
	var focus:=focus_point()
	if not focus.has("key"):
		return
	tracked=db.sources[focus.key]
	if tracked.kind in ["traveller","call"] and not tracked.seen:
		tracked.seen=true
		game.open_menu("stranger")
		return
	if tracked.kind=="group":
		game.make_noise(tracked.at,25)
	finish(tracked,turnout(tracked))
	game.checkpoint()

func respond(id:String) -> void:
	if game.page!="stranger" or tracked.is_empty() or tracked.resolved:
		return
	game.field()
	var msg:="退到街角，给对方留出路。"
	if id=="share":
		if game.has_resource(1):
			state.consume_resource(1,game.at_base())
			state.trust+=1
			msg="留下了一份药。对方在雨棚下挥了挥手。"
	elif id=="closer":
		if hostile(tracked):
			game.take_hit(21,0,tracked.at)
			game.make_noise(tracked.at,15)
			msg="对方突然推倒了你，转身逃进巷里。"
		elif tracked.kind=="call":
			msg="问清了方向，他说会自己走到油站。"
			state.trust+=1
		else:
			msg="对方放松下来，告诉你另一条回油站的路。"
			state.trust+=1
	state.crew[state.leader].memory=msg
	finish(tracked,msg)
	game.checkpoint()

func guidance() -> String:
	if stage()=="hurt":
		return "%s 失去联络　%d 秒　·　最后通话在%s"%[state.NAMES[db.job.person],ceili(db.job.wait),game.direction_to(db.job.report_at)]
	if stage()=="warn":
		return "同伴已到观察点　·　地图可召回"
	if busy():
		return "同伴正在返回" if stage()=="back" else "同伴调查中　·　独行"
	if db.sources.has(db.self):
		return "追查响声　·　"+game.direction_to(db.sources[db.self].at)
	return ""

func expire_idle() -> void:
	# 守候时不产生新动静，已经过去的来往者和声音照常失效。
	if busy() or db.self!="":return
	if db.sources.has(db.active) and state.played-db.sources[db.active].born>32.0:
		finish(db.sources[db.active],"响声停了，电台只剩沙沙声。")
	for key in db.sources.keys():
		if key!=db.active and state.played-db.sources[key].born>45.0:db.sources.erase(key)

func advance(delta:float, under_pressure:bool) -> void:
	if busy():
		update_job(delta)
	if is_instance_valid(stranger):
		var diff:Vector3=game.survivor.position-stranger.position
		if diff.length()<8:
			stranger.rotation.y=lerp_angle(stranger.rotation.y,atan2(-diff.x,-diff.z),delta*2.3)
		stranger.advance(0,delta,false,false,.05)
	evaluation-=delta
	if evaluation>0:
		return
	var step:=.4
	evaluation=step
	if db.sources.has(db.active):
		var entry:Dictionary=db.sources[db.active]
		if state.played-entry.born>32.0 and entry.key!=db.self and (not busy() or db.job.id!=entry.key):
			finish(entry,"响声停了，电台只剩沙沙声。")
		elif state.played>=entry.next and not entry.seen and (not busy() or db.job.id!=entry.key):
			signal_source(entry)
	elif not busy() and db.self=="" and not under_pressure and state.home_owned and not game.at_base() and game.survivor.position.y<2:
		db.clock-=step
		if db.clock<=0 and not launch():
			db.clock=3
	for key in db.sources.keys():
		if key!=db.self and key!=db.active and (not busy() or db.job.id!=key) and state.played-db.sources[key].born>45.0:
			db.sources.erase(key)
