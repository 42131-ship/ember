extends Node3D

const State = preload("res://game/campaign_state.gd")
const District = preload("res://game/district.gd")
const Survivor = preload("res://game/survivor.gd")
const Enemy = preload("res://game/district_enemy.gd")
const UI = preload("res://game/field_ui.gd")
const Menus = preload("res://game/campaign_menus.gd")
const Audio = preload("res://game/field_audio.gd")
const ActorPose = preload("res://game/actor_pose.gd")
const Modes = preload("res://game/mode_switch.gd")

var state := State.new()
var mode_data := {}
var save_error := ""
const Tapes=preload("res://game/city_tapes.gd")
var city:=preload("res://game/city_control.gd").new()
var atlas:=preload("res://game/field_atlas.gd").new()
var recon:=preload("res://game/street_recon.gd").new()
var map_floor:=0
var map_origin:="field"
var relief:=0.0
var pressure:=false
var population_shift:=-1
var retiring:=[]
var stress:=0.0
var knock_wait:=0.0
var district := District.new()
var survivor := Survivor.new()
var ui := UI.new()
var audio := Audio.new()
var enemies: Array[Enemy] = []
var buddy := Node3D.new()
var player_pose: ActorPose
var buddy_pose: ActorPose
var guest_pose := ActorPose.new()
var held := Node3D.new()
var handlight := SpotLight3D.new()
var bounce:=OmniLight3D.new()
var title_camera := Camera3D.new()
var page := "title"
var roster_origin := "pause"
var has_save := false
var started := false
var item_slot := -1
var quick_item:=false
var loss_message := ""
var focus: Dictionary = {}
var search_point: Dictionary = {}
var search_time := 0.0
var search_elapsed := 0.0
var search_quiet := false
var swap_point: Dictionary = {}
var previous_field_position := Vector3.ZERO
var chosen_event: Dictionary = {}
var pending: Array[StringName] = []
var attack_wait := 0.0
var swing_anim := 0.0
var footsteps := 0.0
var refresh_wait := 0.0
var save_wait := 0.0
var danger_wait := 0.0
var status_time := 0.0
var night_ticks := 0.0
var buddy_wait := 0.0
var buddy_goal := Vector3.ZERO
var notice_time := 0.0
var quick_start := false
var guest := Node3D.new()
var guest_goal := Vector3.ZERO
var guest_wait := 0.0
var last_dispatch := -1

func _ready() -> void:
	add_child(district)
	survivor.real_model=true
	survivor.position = District.BASE
	add_child(survivor)
	add_child(buddy)
	add_child(guest)
	add_child(recon)
	city.attach(self)
	ui.rings.atlas=atlas
	guest.add_child(guest_pose)
	guest_pose.dress("mechanic")
	guest_pose.fade_near_camera(true)
	guest.hide()
	survivor.model.add_child(held)
	handlight.position = Vector3(0,1.7,-1)
	handlight.light_color = Color("#ffe1a7")
	handlight.spot_range=9.5
	handlight.spot_angle=33
	handlight.spot_angle_attenuation=1.22
	handlight.spot_attenuation=.77
	handlight.light_energy = 1.8
	survivor.pitch.add_child(handlight)
	bounce.light_color=Color("#d5e4d8")
	bounce.omni_range=2.37
	bounce.omni_attenuation=1.12
	bounce.position=Vector3(.12,1.01,1.15)
	survivor.yaw.add_child(bounce)
	handlight.hide()
	add_child(audio)
	add_child(ui)
	ui.choice.connect(choose)
	ui.touch.acted.connect(queue_action)
	ui.touch.looked.connect(survivor.look)
	title_camera.position=Vector3(-2.28,2.22,32.87)
	title_camera.fov=51
	add_child(title_camera)
	title_camera.look_at(Vector3(-2.99,1.18,30.34))
	if mode_data.has("endless_path"):
		state.endless = true
		state.save_path = mode_data.endless_path
		ui.touch_mode = mode_data.get("touch",ui.touch_mode)
		var fresh := bool(mode_data.get("fresh",false))
		if fresh:
			has_save = state.restore()
			state.events.silent = mode_data.get("muted",false)
		start_run(fresh,mode_data.get("seed",0))
		return
	has_save = state.restore()
	if has_save:district.refuge.meal(state)
	open_menu("title")

func return_to_story(recover := false) -> void:
	if has_meta("changing_mode"): return
	if started:
		checkpoint()
		if not save_error.is_empty():
			open_menu("pause" if state.ending.is_empty() else "ending")
			return
	started = false
	audio.stop_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Modes.open(self,Modes.STORY,{"story_path":mode_data.story_path,"endless_path":state.save_path,
		"muted":audio.muted,"touch":ui.touch_mode,"recover":recover})

func apply_detail(low:bool) -> void:
	district.economy=low
	district.weather.effects_on=not low
	district.sun.shadow_enabled=not low
	district.update_visibility(survivor.position,true)
	if OS.has_feature("mobile"):
		get_viewport().scaling_3d_scale=.72 if low else .90
		Engine.max_fps=30 if low else 60

func open_menu(next: String) -> void:
	if next=="title" and state.endless:
		return_to_story(not started)
		return
	if next=="ending" and city.active():next="retell"
	if next=="map" and page in ["field","pause"]:
		map_floor=atlas.storey(survivor.position)
		map_origin=page
	if next=="roster" and page in ["pause","base"]:
		roster_origin = page
	page = next
	audio.stop_all()
	pending.clear()
	search_point = {}
	survivor.active = false
	survivor.set_physics_process(false)
	for enemy in enemies:
		enemy.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_camera.current = page in ["title","confirm","tapes","modes"] or (page=="same" and not started) or (page=="life_help" and not started) or (page=="help" and not started)
	if started:
		survivor.visible=not (page=="base" and city.homecoming)
		if page=="base" and city.homecoming:
			buddy.hide()
			city.street.hide()
		elif city.active():
			buddy.visible=buddy_index()>=0
			city.street.show()
	if not started:
		survivor.hide()
		buddy.hide()
		guest.hide()
		city.street.hide()
		district.update_visibility(District.Refuge.RADIO,true)
		if has_save:district.refuge.meal(state)
	elif page=="base" and city.homecoming:
		title_camera.current=true
	Menus.draw(self,page)

func field() -> void:
	if page=="base":
		if not survivor.visible:
			survivor.show()
			buddy.visible=buddy_index()>=0
			city.street.visible=city.active()
		city.homecoming=false
		state.load_ammo()
	ui.touch.simple=false
	ui.touch.teaching("")
	previous_field_position = survivor.position
	page = "field"
	title_camera.current = false
	(survivor.arm.get_child(0) as Camera3D).current = true
	survivor.active = state.bleed <= 0
	survivor.mobile_motion = Vector2.ZERO
	survivor.set_physics_process(true)
	for enemy in enemies:
		enemy.set_physics_process(true)
	ui.field()
	district.refuge.meal(state)
	if not ui.touch_mode and DisplayServer.get_name()!="headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	refresh_hud()

func start_run(fresh: bool, seed_override := 0) -> void:
	if fresh:
		var path := state.save_path
		var endless := state.endless
		var recordings:=Tapes.recorded(state).duplicate(true)
		var preferences:={}
		for setting in ["heard_intro","silent","side","sens","fine","view_b","economy"]:
			if state.events.has(setting):preferences[setting]=state.events[setting]
		state = State.new()
		state.endless = endless
		if endless:
			city.requested = true
			city.guide_requested = true
			quick_start = false
		state.events.merge(preferences)
		if not recordings.is_empty():state.events.tapes=recordings
		state.save_path = path
		state.begin(seed_override if seed_override!=0 else randi())
		state.events["quick"] = quick_start
		state.events["buddy"] = 1
		state.events["compact_streets"] = true
		state.load_ammo()
		survivor.position = state.position
	elif not state.restore():
		open_menu("title")
		return
	else:
		has_save = true
	if not state.events.has("compact_streets"):
		state.position = District.BASE
		state.events["compact_streets"] = true
	if not state.events.has("shop_interiors"):
		if not fresh:
			state.position=District.BASE
		state.events["shop_interiors"]=true
	started = true
	survivor.show()
	district.quarter.arrange(state)
	atlas.setup(state)
	recon.setup(self)
	search_point={}
	swap_point={}
	night_ticks=0
	save_wait=0
	pending.clear()
	guest.visible=bool(state.events.get("carrying_passenger",false))
	city.setup(state,fresh)
	survivor.street_pace=city.active()
	survivor.urgent=false
	survivor.effort=0.0
	if fresh and city.active():
		state.position=District.Refuge.SPAWN
		state.angle=1.349
	relief=float(state.events.get("relief",0.0))
	pressure=false
	stress=float(state.events.get("stress",0.0))
	survivor.position = state.position
	survivor.sheltered=District.Refuge.contains(state.position)
	district.refuge.reset(self)
	survivor.yaw.rotation.y = state.angle
	survivor.pitch.rotation.x=float(state.events.get("pitch",-.115))
	survivor.focus_weight=0
	survivor.follow_wait=0
	survivor.corner_side=0
	survivor.close_view=bool(state.events.get("view_b",false))
	apply_detail(bool(state.events.get("economy",false)))
	survivor.shoulder_side=int(state.events.get("side",1))
	survivor.sensitivity=float(state.events.get("sens",1.0))
	survivor.focus_sensitivity=float(state.events.get("fine",.65))
	survivor.pitch.position.x=survivor.shoulder_side*(.735 if survivor.close_view else .86)
	survivor.arm.spring_length=1.95 if survivor.close_view else 2.15
	survivor.model.rotation.y=state.angle
	survivor.velocity = Vector3.ZERO
	survivor.dodge_time = 0
	survivor.dodge_cooldown = 0
	attack_wait = 0
	danger_wait = 0
	status_time = 0
	last_dispatch = -1
	var rally:Vector3=survivor.position if survivor.position.y<2 else District.CENTERS[2]+District.Quarter.FLOOR_PORTAL
	guest.position = state.events.get("guest_position",rally+Vector3(1.3,0,1))
	buddy.position = state.events.get("buddy_position",Vector3(-2.55,.07,33.18) if survivor.sheltered else rally+Vector3(-1.3,0,1.35))
	buddy_wait=0
	guest_wait=0
	audio.muted = bool(state.events.get("silent",false))
	district.door_open = bool(state.events.get("door_open",false))
	district.door_animation.play("DoorSwing")
	district.door_animation.seek(district.door_animation.current_animation_length if district.door_open else 0.0,true)
	district.door_animation.pause()
	refresh_weather()
	district.market_chime.visible = not state.events.has("market_chime")
	refresh_models()
	district.update_visibility(survivor.position,true)
	atlas.observe(self,0,true)
	populate()
	mark_caches()
	if not state.ending.is_empty():
		open_menu("ending")
	else:
		field()
		if city.active():
			if city.First.stage(self) in ["radio","reply"]:
				city.First.on_entry(self)
			elif fresh:notice("去油站接班。行囊里能翻看街坊来信。")
			else:notice(city.First.return_line(state),4.4)
		elif fresh:notice("在加油站收音机旁交互，接下第一班值守。")
		if fresh:checkpoint()

func checkpoint() -> void:
	if not started:
		return
	state.position = survivor.position
	state.angle = survivor.yaw.rotation.y
	if population_shift==state.watch:
		var population:={}
		for enemy in enemies:
			if enemy.active and not enemy.is_queued_for_deletion():
				population[enemy.tag]=enemy.snapshot()
		state.events.population={"shift":state.watch,"list":population}
	state.events.relief=relief
	state.events.stress=stress
	state.events.pitch=survivor.pitch.rotation.x
	state.events.view_b=survivor.close_view
	state.events.side=survivor.shoulder_side
	state.events.sens=survivor.sensitivity
	state.events.fine=survivor.focus_sensitivity
	state.events.buddy_position=buddy.position
	state.events.guest_position=guest.position
	Tapes.keep(state)
	var error := state.save()
	if error==OK:
		has_save = true
		save_error = ""
	else:
		save_error = "尚未保存：" + error_string(error) + "。请留在本局，稍后再试。"
		notice(save_error,5)

func _notification(what: int) -> void:
	if what==NOTIFICATION_PREDELETE and is_instance_valid(audio) and audio.is_inside_tree():
		audio.stop_all()
	if what==NOTIFICATION_WM_GO_BACK_REQUEST:
		if page=="title":
			get_tree().quit()
		else:
			go_back()
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_CLOSE_REQUEST] and started:
		if page=="field":
			open_menu("pause")
		checkpoint()

func choose(id: String) -> void:
	if has_meta("changing_mode"):return
	if state.endless:
		if id=="title_save":
			return_to_story(true)
			return
		if id in ["quick","new","begin","continue","life_start","teach_again","modes","plans","tapes"]:return
	if city.choice(id):return
	var bits := id.split("/")
	match bits[0]:
		"quit":
			if started:
				checkpoint()
			get_tree().quit()
		"new","quick":
			city.requested=false
			city.guide_requested=false
			quick_start = id=="quick"
			if has_save:
				open_menu("confirm")
			else:
				start_run(true)
		"wrap_chime","drop_chime":
			if page=="chime" and not state.events.has("market_chime"):
				if id=="wrap_chime" and not state.items.has(0):
					return
				field()
				clear_market_chime(id=="wrap_chime")
		"begin": start_run(true)
		"continue": start_run(false)
		"title_save":
			checkpoint()
			started = false
			open_menu("title")
		"title","pause","pack","journal","roster","help","base","camera":
			open_menu(bits[0])
		"map": open_menu("map")
		"floor":
			map_floor=1-map_floor
			open_menu("map")
		"noise":
			recon.observe_entry(bits[1])
			if not recon.selection.is_empty():
				open_menu("noise")
		"scout": recon.request(bits[1])
		"respond": recon.respond(bits[1])
		"back":
			open_menu("pause" if started else "title")
		"field": field()
		"quality":
			apply_detail(not district.economy)
			state.events.economy=district.economy
			checkpoint()
			open_menu("camera")
		"view","side","sens","fine","reset_view":
			match bits[0]:
				"view": survivor.close_view=not survivor.close_view
				"side": survivor.shoulder_side*=-1
				"sens": survivor.sensitivity=clampf(survivor.sensitivity+float(bits[1]),.4,1.8)
				"fine": survivor.focus_sensitivity=clampf(survivor.focus_sensitivity+float(bits[1]),.25,1.5)
				"reset_view":
					survivor.close_view=false
					survivor.shoulder_side=1
					survivor.sensitivity=1.0
					survivor.focus_sensitivity=.65
			checkpoint()
			open_menu("camera")
		"mute":
			audio.muted = not audio.muted
			state.events["silent"] = audio.muted
			checkpoint()
			open_menu("pause")
		"equip":
			var index := int(bits[1])
			if state.arms.has(index):
				state.weapon = index
				set_weapon()
				checkpoint()
			open_menu("pack")
		"pouch":
			var slot:=int(bits[1])
			if page=="field" and state.bleed<=0 and slot<state.events.pockets.size():
				item_slot=state.events.pockets[slot]
				quick_item=true
				open_menu("item")
		"item":
			quick_item=false
			item_slot = int(bits[1])
			open_menu("item")
		"use","throw":
			if item_slot >= 0 and item_slot < state.items.size():
				if id=="throw":
					state.remove_item(item_slot)
					make_noise(survivor.position+survivor.forward()*8.0,15)
					notice("落点的声音传开了。")
				else:
					state.position=survivor.position
					var effect := state.use_tool(item_slot)
					if effect.begins_with("拨弄"):
						make_noise(survivor.position,13)
						audio.play_at("tins",survivor.position)
					if effect=="延缓追击":
						for enemy in enemies:
							if enemy.position.distance_to(survivor.position)<9:
								enemy.stagger=3.2
					notice(effect)
				checkpoint()
			field()
		"lead","buddy":
			var index := int(bits[1])
			if at_base() and not recon.busy() and not city.story.absent(index) and bool(state.crew[index].alive) and not (state.watch==1 and int(state.events.get("sent_water",-1))==index):
				if bits[0]=="lead":
					var previous := state.leader
					if buddy_index()==index:
						state.events["buddy"]=previous
					state.select_leader(index)
				else:
					state.events["buddy"]=index
					state.events["alone"]=false
					buddy.position=survivor.position+Vector3.LEFT
				refresh_models()
				city.last_buddy=buddy_index()
				if city.active():city.street.refresh()
				checkpoint()
			open_menu("roster")
		"swap": swap_item(int(bits[1]))
		"reserve": reserve_item(item_slot)
		"pocket":
			if state.switch_pocket(item_slot):
				checkpoint()
			open_menu("pack")
		"ration":
			state.events.ration_first=int(bits[1])
			checkpoint()
			open_menu("roster")
		"retrieve":
			var stored: Array=state.events.stow
			var at:=int(bits[1])
			if at_base() and at>=0 and at<stored.size() and state.carry(stored[at]):
				stored.remove_at(at)
				checkpoint()
			open_menu("base")
		"claim","rest","fortify","medbay","power","early","water","tune","report":
			base_action(id)
		"event": resolve_event(int(bits[1]))
		"gate":
			if page=="knock" and state.can_report():
				var opened := bits[1]=="1"
				var human := guest_is_human()
				state.events["gate/%d"%state.watch]=true
				if opened and human:
					state.trust+=1
					state.crew[state.leader].memory="在夜里给陌生人开了门"
				elif opened:
					state.hp=maxi(12,state.hp-maxi(3,17-state.boards*4))
					state.infection=mini(94,state.infection+6)
				elif human:
					state.trust-=1
				checkpoint()
				base_action("report")

func base_action(id: String) -> void:
	if city.active() and id in ["tune","early","report"]:return
	if not at_base():
		return
	if recon.busy() and id in ["early","report","water"]:
		return
	match id:
		"claim":
			if not state.home_owned:
				state.home_owned = true
				if city.active() and state.watch==0 and city.story.d.couple=="waiting" and city.story.d.rescue=="idle" and state.crew[1].alive:
					city.story.log_line("苏晚","梧桐里，晒着红被单那家。我答应天黑以前去接他们。",false)
				if state.carry(0):
					notice("领到一卷绷带。可以包扎，也能裹住卸货门的铁罐。",5)
				else:
					state.events.stow.append(0)
					notice("行囊已满，绷带暂存电台。",4)
		"tune":
			if can_listen():
				state.clock=(dispatch_index()+1)*state.watch_seconds()/3.0+.012
				refresh_weather()
				notice("守到下次呼叫 · "+dispatch_summary(),4)
		"water":
			send_water()
		"early":
			if state.can_call_early():
				state.stock[3]=int(state.stock[3])-1
				state.events["early/%d"%state.watch]=true
				make_noise(survivor.position,23)
				checkpoint()
				base_action("report")
				return
		"power":
			var key := "power/%d"%state.watch
			if not state.events.has(key) and int(state.stock[3])>0:
				state.stock[3]=int(state.stock[3])-1
				state.events[key]=true
		"fortify":
			if int(state.stock[2])>0 and state.boards<3:
				state.stock[2] = int(state.stock[2])-1
				state.boards+=1
		"medbay":
			if int(state.stock[1])>0 and int(state.stock[2])>0 and not state.medbay:
				state.stock[1]=int(state.stock[1])-1
				state.stock[2]=int(state.stock[2])-1
				state.medbay=true
		"rest":
			if int(state.stock[0])>0:
				state.stock[0]=int(state.stock[0])-1
				state.hp=mini(100,state.hp+35)
				state.infection=maxi(0,state.infection-(35 if state.medbay else 8))
		"report":
			if state.can_report() and not state.events.has("gate/%d"%state.watch):
				audio.play_at("step" if guest_is_human() else "drag",survivor.position)
				open_menu("knock")
				return
			if state.report():
				recon.setup(self)
				checkpoint()
				audio.play_at("radio",survivor.position)
				if not state.ending.is_empty():
					open_menu("ending")
				else:
					state.load_ammo()
					refresh_models()
					populate()
					mark_caches()
					field()
					notice("交班完成 · "+str(state.CHAPTERS[state.watch])+("　缺餐："+"、".join(state.events.no_meal) if state.events.no_meal.size()>0 else "　大家都吃上了。"),5)
				return
	checkpoint()
	open_menu("base")

func has_resource(category: int) -> bool:
	return state.available(category)>0 or (at_base() and int(state.stock[category])>0)

func guest_is_human() -> bool:
	return posmod(hash("%d/night/%d"%[state.seed_value,state.watch]),2)==0

func can_listen() -> bool:
	# 玩家已找齐本班记录时可在电台守到下一次巡查，仍须完成两项任务。
	if not at_base() or not state.home_owned or not state.ready_to_report() or bool(state.events.get("quick",false)):
		return false
	if state.patrol_count()>=2 or dispatch_index()>=2 or recon.busy() or guest.visible or state.bleed>0 or not recon.db.self.is_empty():
		return false
	for enemy in enemies:
		if enemy.alert>0 and enemy.position.distance_squared_to(survivor.position)<100:
			return false
	return true

func dispatch_index() -> int:
	return mini(2,floori(state.clock/state.watch_seconds()*3.0))

func dispatch_key(index: int) -> String:
	return "dispatch/%d/%d"%[state.watch,index]

func dispatch_site(index: int) -> int:
	return 1+posmod(hash("%d/call/%d"%[state.seed_value,state.watch])+index*2,5)

func dispatch_summary() -> String:
	if guest.visible:
		return "带受困居民回油站电台"
	var tasks := ["护送受困居民","抢修街区中继","回收应急燃料"]
	for i in range(dispatch_index(),-1,-1):
		if not state.events.has(dispatch_key(i)):
			return "%s · %s入口天线　%s"%[tasks[i],State.SIGNS[District.NAMES[dispatch_site(i)]],direction_to(District.CENTERS[dispatch_site(i)])]
	return "已完成当前巡查"

func dispatch() -> void:
	var i := -1
	for task in range(dispatch_index()+1):
		if int(focus.place)==dispatch_site(task) and not state.events.has(dispatch_key(task)):
			i=task
			break
	if i<0:
		notice(dispatch_summary())
		return
	if city.active() and i==0 and city.story.d.couple=="escort":
		notice("先把老人送到安置点。")
		return
	if i==0 and guest.visible:
		notice("先将身边的居民送回油站。")
		return
	if i==1:
		if not has_resource(2):
			notice("修复中继需要一个零件，可在附近的容器寻找。")
			return
		state.consume_resource(2,at_base())
		state.crew[state.leader].memory="让巡查中继重新上线"
		notice("中继恢复了，值班员记下了你的呼号。")
	elif i==0:
		guest.position=focus.pos+Vector3.RIGHT
		guest.show()
		state.events["carrying_passenger"]=true
		state.events["passenger_key"]=dispatch_key(i)
		notice("居民跟上了。带他回油站值班台。")
	else:
		state.bag[3]=int(state.bag[3])+1
		make_noise(focus.pos,24)
		notice("取回一份备用燃料，铁桶声传遍街口。")
	if i!=0:
		state.events[dispatch_key(i)]=true
	checkpoint()

func radio_status() -> String:
	var remaining := ceili(state.watch_seconds()*.86-state.clock)
	var patrol := "" if bool(state.events.get("quick",false)) else "巡查 %d/2　·　"%mini(2,state.patrol_count())
	if remaining<=0 or state.events.has("early/%d"%state.watch):
		return patrol+"车队正在监听"
	return patrol+"电台倒计时 %d:%02d"%[floori(remaining/60.0),remaining%60]

func event_type() -> int:
	return posmod(hash("%s/%s"%[state.seed_value,chosen_event.get("id","")]),4)

func resolve_event(index: int) -> void:
	var key := str(chosen_event.get("id",""))
	if key.is_empty() or state.events.has(key):
		field()
		return
	var kind := event_type()
	if index==0 and kind in [0,1]:
		var category := 1 if kind==0 else 0
		if not has_resource(category):
			return
		state.consume_resource(category,at_base())
		state.trust+=1
		state.crew[state.leader].memory="给夜莺游民留过补给"
		notice("游民记住了你的呼号，提醒你留意卸货巷。")
	elif (kind==2 and index==1) or (kind==3 and index==0):
		make_noise(survivor.position,28)
		spawn_wave()
		notice("袋里只剩包装纸，附近的脚步声开始聚拢。")
	else:
		for enemy in enemies:
			if enemy.position.distance_to(survivor.position)<10:
				enemy.hear(survivor.position+Vector3(9,0,-6),20)
		notice("记下路线，趁空隙离开。")
	state.events[key]=index
	checkpoint()
	field()

func at_base() -> bool:
	if city.active():return District.Refuge.contains(survivor.position)
	return survivor.position.distance_to(District.BASE)<10.0

func buddy_index() -> int:
	if state.events.get("alone",false):
		return -1
	if city.active():
		var who:=int(state.events.get("buddy",-1))
		if city.story.absent(who) or who<0 or not state.crew[who].alive or who==state.leader:return -1
	if state.watch==1 and state.events.has("sent_water"):
		return -1
	var index := int(state.events.get("buddy",1))
	if index>=0 and index<state.crew.size() and index!=state.leader and bool(state.crew[index].alive):
		return index
	for i in state.crew.size():
		if i!=state.leader and bool(state.crew[i].alive):
			return i
	return -1

func refresh_models() -> void:
	for child in survivor.model.get_children():
		if child!=held:
			survivor.model.remove_child(child)
			child.queue_free()
	player_pose=ActorPose.new()
	survivor.model.add_child(player_pose)
	player_pose.dress(state.MODELS[state.leader])
	player_pose.variation(hash("%d/lead/%d"%[state.seed_value,state.leader]),0)
	player_pose.fade_near_camera()
	for child in buddy.get_children():
		buddy.remove_child(child)
		child.queue_free()
	var index := buddy_index()
	buddy.visible = index>=0
	if index>=0:
		buddy_pose=ActorPose.new()
		buddy.add_child(buddy_pose)
		buddy_pose.dress(state.MODELS[index])
		buddy_pose.variation(hash("%d/buddy/%d"%[state.seed_value,index]),0)
		buddy_pose.fade_near_camera(true)
	set_weapon()

func set_weapon() -> void:
	ui.touch.attack_caption="射击" if state.weapon>=5 else "挥击"
	ui.touch.queue_redraw()
	for child in held.get_children():
		held.remove_child(child)
		child.queue_free()
	player_pose.armed = state.weapon>=5
	held.position = Vector3(.31,.84,-.08)
	var piece := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	if state.weapon>=5:
		mesh.size=Vector3(.085,.12,.36 if state.weapon==5 else .67)
		piece.position.z=-mesh.size.z*.4
	else:
		mesh.size=Vector3(.06,.06,[.70,.72,.53,.43,.87][state.weapon])
		piece.position.z=-mesh.size.z*.35
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#876648") if state.weapon==4 else Color("#43504e")
	piece.material_override=mat
	piece.mesh=mesh
	held.add_child(piece)
	if state.weapon>=5:
		var detail := MeshInstance3D.new()
		var profile := BoxMesh.new()
		profile.size = Vector3(.058,.095,.14)
		detail.mesh = profile
		detail.position = Vector3(0,-.084,-.035)
		detail.rotation.x = -.15
		detail.material_override = mat
		held.add_child(detail)

func populate() -> void:
	for pair in retiring:
		pair[0].queue_free()
	retiring.clear()
	for enemy in enemies:
		enemy.set_physics_process(false)
		remove_child(enemy)
		enemy.queue_free()
	enemies.clear()
	population_shift=state.watch
	var saved:Dictionary=state.events.get("population",{})
	if saved.get("shift",-1)==state.watch:
		for key:String in saved.list:
			if not state.events.has("kill/"+key):
				var data:Dictionary=saved.list[key]
				spawn(key,data.kind,data.position,data)
		return
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("%d/streets/%d"%[state.seed_value,state.watch])
	for i in range(1,6):
		var center:Vector3=District.CENTERS[i]
		var choices:=[Vector3(-2,0,10),Vector3(5,0,8),Vector3(-8,0,2),Vector3(8,0,-2),Vector3(2,0,-7),Vector3(0,0,3),Vector3(-1,0,-3)]
		var total:=2+int(rng.randf()<.26 and enemies.size()<i*2)
		for j in total:
			var id:="%d/%d/%d"%[state.watch,i,j]
			if state.events.has("kill/"+id):
				continue
			var off:Vector3=choices.pop_at(rng.randi_range(0,choices.size()-1))
			if i==1 and j==1:
				off=Vector3(6,0,-7)
			var cell:=district.walkable_cell(center+off)
			var place:=Vector3(cell.x,.06,cell.y)
			if not district.navigation.region.has_point(cell) or district.navigation.is_point_solid(cell) or not open_spawn(place,7.6):
				place=free_street(center+Vector3(2,0,9),rng,7.6)
			if place.is_finite():
				spawn(id,rng.randi_range(0,2),place)
	if state.phase()==3:
		spawn_wave()

func open_spawn(at:Vector3, radius:float) -> bool:
	if District.Refuge.contains(at):return false
	if at.distance_to(survivor.position)<radius:
		return false
	for other in enemies:
		if other.position.distance_squared_to(at)<3.25:
			return false
	return true

func free_street(center:Vector3, rng:RandomNumberGenerator, radius:float, unseen:=false) -> Vector3:
	for _attempt in 64:
		var offset:=Vector3.FORWARD.rotated(Vector3.UP,rng.randf_range(-PI,PI))*rng.randf_range(radius if unseen else 1.0,22.0 if unseen else 9.0)
		var cell:=district.walkable_cell(center+offset)
		if not district.navigation.region.has_point(cell) or district.navigation.is_point_solid(cell):
			continue
		var at:=Vector3(cell.x,.06,cell.y)
		if not open_spawn(at,radius) or district.quarter.inside(at):
			continue
		if unseen and survivor.forward().dot((at-survivor.position).normalized())>-.15 and district.clear_line(survivor.position,at):
			continue
		if district.navigation.get_id_path(cell,district.walkable_cell(survivor.position)).is_empty():
			continue
		return at
	return Vector3.INF

func spawn(id:String, kind:int, at:Vector3, saved:Dictionary={}) -> void:
	if enemies.size()>=15:
		return
	var enemy:=Enemy.new()
	enemy.kind=kind
	enemy.simple_mesh=false
	enemy.character_seed=saved.get("seed",hash("%d/face/%s"%[state.seed_value,id]))
	enemy.tag=id
	enemy.position=at
	enemy.target=survivor
	enemy.district=district
	enemy.night=state.phase()==3
	enemy.struck.connect(func(damage:int,strain:int): take_hit(damage,strain,enemy.position))
	enemy.sounded.connect(enemy_noise.bind(id))
	add_child(enemy)
	if not saved.is_empty():
		enemy.resume(saved)
	enemies.append(enemy)

func spawn_wave() -> void:
	if pressure or relief>0 or survivor.position.y>2:
		return
	var rng:=RandomNumberGenerator.new()
	rng.seed=hash("%d/wave/%d"%[state.seed_value,state.watch])
	for i in 3:
		var id:="wave/%d/%d"%[state.watch,i]
		var exists:=state.events.has("kill/"+id)
		for enemy in enemies:
			exists=exists or enemy.tag==id
		if exists or enemies.size()>=15:
			continue
		var at:=free_street(survivor.position,rng,13.5,true)
		if at.is_finite():
			spawn(id,rng.randi_range(0,2),at)
			enemies[-1].hear(survivor.position,23)

func update_pressure(delta:float) -> void:
	var close:=0
	for enemy in enemies:
		if enemy.alert>0 and enemy.position.distance_squared_to(survivor.position)<95:
			close+=1
	if close>=3 or stress>3.6:
		pressure=true
	elif pressure and close<=1:
		pressure=false
		relief=30.0+float(posmod(hash("%d/relief/%d"%[state.seed_value,int(state.played)]),16))
	stress=maxf(0,stress-.22*delta)

func enemy_noise(at:Vector3,kind:String,id:String) -> void:
	if page!="field":
		return
	recon.heard_enemy(at,kind,id)
	if kind=="scream":
		make_noise(at,16)

func make_noise(at: Vector3, reach: float) -> void:
	var radius:=reach*(1.17 if state.phase()==3 else 1.0)
	if reach>=7:
		stress=minf(6.0,stress+reach*.052)
	for enemy in enemies:
		var audible:=district.weather.strength(at,enemy.position,radius*enemy.hearing,district)
		if audible>0:
			enemy.hear(at,audible)

func take_hit(damage: int, strain: int, source := Vector3.INF) -> void:
	if page!="field" or state.bleed>0 or survivor.dodge_time>0 or danger_wait>0:
		return
	status_time = 5
	player_pose.play_action("hit",.3)
	danger_wait=.72
	var interrupted := not search_point.is_empty()
	search_point={}
	if state.shield>0:
		state.shield-=1
		damage=ceili(damage*.38)
	if at_base():
		damage=maxi(2,damage-state.boards*3)
		if state.events.has("power/%d"%state.watch):
			damage=maxi(1,damage-3)
	if state.leader==3:
		damage=maxi(1,damage-2)
	state.hp=maxi(0,state.hp-damage)
	state.infection=mini(100,state.infection+strain)
	if state.hp==0 or state.infection>=100:
		state.bleed=24.0 if state.infection<100 else 12.0
		survivor.active=false
		notice("倒地了。同行人靠近时交互施救。",4)
		checkpoint()
	else:
		notice(("搜寻中断，先脱身" if interrupted else "受伤") + ("　·　"+direction_to(source) if source.is_finite() else ""),1.5)

func rescue() -> void:
	if recon.busy():
		notice("同伴还没有回来。")
		return
	if buddy_index()<0 or buddy.position.distance_to(survivor.position)>3.4 or not district.clear_line(survivor.position,buddy.position):
		notice("还没有人能赶到你身边。")
		return
	var key := "rescue/%d/%d"%[state.watch,buddy_index()]
	if state.events.has(key) and not has_resource(1):
		notice("同行人已用过随身急救包。")
		return
	if state.events.has(key):
		state.consume_resource(1,at_base())
	state.events[key]=true
	state.crew[buddy_index()].memory="救回过"+str(state.NAMES[state.leader])
	state.bleed=0
	state.hp=45 if buddy_index()==1 else 30
	state.infection=mini(70,state.infection)
	survivor.active=true
	danger_wait=3.5
	for enemy in enemies:
		if enemy.position.distance_to(survivor.position)<4:
			enemy.stagger=2.2
	notice("被拉了起来，尽快返回据点。")
	checkpoint()

func attack() -> void:
	if attack_wait>0 or state.bleed>0:
		return
	search_point={}
	status_time = 4
	var arm := state.weapon
	if arm>=5 and not state.consume_ammo():
		notice("弹药用尽，可在行囊换回近战武器。")
		return
	attack_wait=state.COOLDOWN[arm]
	swing_anim=.25
	player_pose.play_action("shoot" if arm>=5 else "swing",state.COOLDOWN[arm])
	audio.play_at("shot" if arm>=5 else "swing",survivor.position)
	make_noise(survivor.position,24 if arm>=5 else 5)
	var best: Enemy
	var score := -INF
	var eye := survivor.position+Vector3.UP*1.16
	var camera := survivor.arm.get_child(0) as Camera3D
	var camera_dir := -camera.global_transform.basis.z
	for enemy in enemies:
		var offset := enemy.position+Vector3.UP*1.08-eye
		var dist := offset.length()
		if dist>float(state.REACH[arm]) or dist<.01:
			continue
		var alignment := survivor.forward().dot(offset.normalized())
		if arm>=5:
			alignment=camera_dir.dot((enemy.position+Vector3.UP*1.1-camera.global_position).normalized())
		if alignment < (.963 if arm>=5 else .27) or not enemy.visible_from(eye,enemy.position+Vector3.UP):
			continue
		var weight := alignment-dist*.008
		if weight>score:
			score=weight
			best=enemy
	if best!=null:
		if best.hurt(int(state.DAMAGE[arm])):
			if best.kind==2 and best.position.distance_to(survivor.position)<2.4:
				take_hit(9,7)
			state.events["kill/"+best.tag]=true
			enemies.erase(best)
			best.set_physics_process(false)
			best.collision_mask=0
			best.figure.play_action("down",.96)
			retiring.append([best,0.0])
			notice("前方威胁解除。",.85)
		else:
			notice("命中",.4)

func find_focus() -> Dictionary:
	return nearest_spot()

func interact() -> void:
	if state.bleed>0:
		rescue()
		return
	focus=find_focus()
	if focus.is_empty():
		return
	match str(focus.kind):
		"local":city.visit(focus.site)
		"aid": recon.aid()
		"investigate": recon.inspect()
		"home","base":
			if guest.visible and guest.position.distance_to(survivor.position)<6:
				guest.hide()
				state.events["carrying_passenger"]=false
				state.events[str(state.events.get("passenger_key",dispatch_key(0)))]=true
				state.trust+=1
				if state.watch==0 and not state.events.has("family_meals"):
					state.events.family_meals=true
					state.stock[0]=int(state.stock[0])+2
				state.crew[state.leader].memory="从街区带回一位居民"
			state.deposit()
			district.refuge.meal(state)
			if city.active():
				if city.First.lift(self):return
				city.First.home(self)
			checkpoint()
			open_menu("base")
		"chime":
			if not state.events.has("market_chime"):
				open_menu("chime")
		"door":
			if district.door_animation.is_playing():
				return
			district.door_open=not district.door_open
			if district.door_open:
				district.door_animation.play("DoorSwing")
			else:
				district.door_animation.play_backwards("DoorSwing")
			state.events["door_open"]=district.door_open
			audio.play_at("door",district.door_location)
			make_noise(district.door_location,7)
		"stairs": use_stairs()
		"cache","record","copy","memory":
			if spent(focus):
				notice("这里已查过。")
			else:
				begin_search(focus)
		"event":
			if not state.events.has(focus.id):
				chosen_event=focus
				open_menu("event")
			else:
				notice("这里已经平静下来。")
		"dispatch":
			dispatch()

func clear_market_chime(quiet: bool) -> void:
	if state.events.has("market_chime"):
		return
	var at := District.CENTERS[1]+District.LOADING_DOOR
	if quiet:
		state.remove_item(state.items.find(0))
		notice("绷带裹住了罐口。可以进去了。")
	else:
		audio.play_at("tins",at)
		make_noise(at,21)
		notice("铁罐落地，响声传到了前街。")
	state.events["market_chime"] = "wrapped" if quiet else "dropped"
	district.market_chime.hide()
	checkpoint()
	refresh_hud()

func check_market_threshold(before: Vector3, after: Vector3) -> void:
	if state.events.has("market_chime"):
		return
	var at := District.CENTERS[1]+District.LOADING_DOOR
	if (before.z<at.z)==(after.z<at.z) or before.distance_squared_to(after)>4.0:
		return
	var cross_x := lerpf(before.x,after.x,(at.z-before.z)/(after.z-before.z))
	if absf(cross_x-at.x)<1.6:
		clear_market_chime(false)

func refresh_weather() -> void:
	var fraction:=state.clock/state.watch_seconds()
	var at:=survivor.position
	district.weather.update_weather(state.seed_value,state.watch,fraction,at,district.quarter.inside(at))
	district.set_time(fraction)
	district.apply_outage(city.story)
	if not district.spot_lights.is_empty():
		var powered:=state.events.has("power/%d"%state.watch)
		district.spot_lights[0].light_energy=1.55 if powered else .7
		if powered:district.spot_lights[0].show()
	district.update_visibility(at)
	audio.weather(district.weather.rain,district.weather.inside)
	handlight.visible=(state.lamp>0 or district.weather.inside or state.phase()==3) and (not District.Refuge.contains(at) or state.lamp>0)
	handlight.light_energy=(5.6 if state.lamp>0 else 3.4)+survivor.focus_weight*1.46
	handlight.spot_angle=lerpf(32.5,21.0,survivor.focus_weight)
	handlight.spot_range=11.0 if state.lamp>0 else 7.7
	handlight.position=Vector3(-survivor.pitch.position.x*.45,-.012,-.07)
	handlight.light_color=Color("#c7ebfb") if district.weather.inside else Color("#eadbb7")
	bounce.light_energy=.43 if District.Refuge.contains(at) else .91 if district.weather.inside else .42 if state.phase()==3 else .66

func soundscape(delta: float) -> void:
	footsteps-=delta
	if survivor.moving and footsteps<=0:
		var speed:=survivor.get_real_velocity().length()
		footsteps=clampf(1.05/maxf(speed,.3),.32,.78)
		var step_type:="step"
		var radius:=2.0 if speed<1.7 else 4.6
		for broken in district.quarter.glass:
			if broken.distance_squared_to(survivor.position)<1.04:
				step_type="glass"
				radius=12.0
				break
		audio.play_at(step_type,survivor.position)
		make_noise(survivor.position,radius)
	district.weather.gap-=delta
	if district.weather.gap<0:
		district.weather.gap=1.14+fmod(state.played*.16,1.2)
		for at in district.quarter.drips:
			if at.distance_squared_to(survivor.position)<86:
				audio.play_at("drip",at,.57)
	district.weather.gust_wait-=delta
	if district.weather.gust_wait<=0:
		district.weather.gust_wait=8+fmod(state.played,5)
		var gust:=survivor.position+Vector3(-5,1,-4)
		audio.play_at("gust",gust,.62)

func begin_search(p: Dictionary) -> void:
	if not search_point.is_empty():
		return
	search_point=p
	search_quiet=false
	search_elapsed=0
	search_time=search_duration()
	audio.play_at("sift",p.pos,.28)

func process_search(delta: float) -> void:
	if search_point.is_empty():
		return
	var p:=search_point
	var held_button:=ui.touch.fingers.has(0) or Input.is_physical_key_pressed(KEY_E)
	if survivor.position.distance_to(p.pos)>2.31 or state.bleed>0 or (search_quiet and not held_button) or not district.clear_line(survivor.position,p.pos,1.16):
		search_point={}
		notice("已停手，东西还在原处。",1.1)
		return
	search_elapsed+=delta
	if search_elapsed>=.25 and search_elapsed-delta<.25:
		search_quiet=held_button and p.kind in ["cache","memory"]
		make_noise(p.pos,2.3 if search_quiet else (8.0 if p.kind in ["cache","memory"] else 3.2))
		audio.play_at("sift",p.pos,.29 if search_quiet else .88)
	search_time=search_duration()-search_elapsed
	if search_time>0:
		return
	search_point={}
	if p.kind=="memory":
		state.opened[p.id]=p.fragment
		notice("没有补给。"+str(p.fragment),4.3)
	elif p.kind=="cache":
		var result:=state.take_supply(p.id)
		if city.active():
			city.First.visited(self,p)
			if state.opened.get(p.id,"")=="空":result=preload("res://game/city_traces.gd").empty(p.id,state.seed_value)
		if city.active() and city.story.d.taken.has(p.id):result="只剩半截粉笔。有人在货架上画了一只饭碗。"
		if not state.opened.has(p.id):
			swap_point=p
			open_menu("swap")
			return
		notice(result,4.1 if city.active() else 2.7)
	else:
		var original:=str(p.get("original",p.id))
		notice(state.read_record(original,District.NAMES[int(p.place)],int(p.shift)),2.6)
		if city.active():city.story.learn(District.NAMES[int(p.place)],original)
	mark_caches()
	audio.play_at("loot",p.pos,.58)
	checkpoint()

func spent(p: Dictionary) -> bool:
	if p.kind=="event":
		return state.events.has(p.id)
	if p.kind in ["record","copy"]:
		var shift:=int(p.shift)
		var index:int=State.RECORDS[shift].find(District.NAMES[int(p.place)])
		return state.papers.has("%d:%d"%[shift,index])
	return p.kind in ["cache","memory"] and state.opened.has(p.id)

func mark_caches() -> void:
	for p in district.points:
		if not p.has("model"):
			continue
		var show_item:bool=not spent(p) and (p.kind!="record" or int(p.shift)==state.watch)
		if p.kind=="cache":
			show_item=show_item and p.group!="B1" and not str(state.events.supplies_v2.get(p.id,"")).is_empty()
		p.model.visible=show_item

func nearest_spot() -> Dictionary:
	var found:=recon.focus_point()
	if found.get("kind","")=="aid":
		return found
	var best_score:=INF if found.is_empty() else 1.55
	for p in district.points:
		if city.active() and (p.kind=="base" or (p.kind=="home" and not at_base())):continue
		if p.get("disabled",false) or (p.kind=="chime" and state.events.has("market_chime")):
			continue
		var offset:Vector3=p.pos-survivor.position
		var dist:=offset.length()
		var reach:=1.89 if p.kind in ["record","copy","cache","memory"] else 2.32
		if dist>reach:
			continue
		if p.kind=="copy" and (int(p.shift)!=state.watch or spent(p)):
			continue
		if p.kind=="record" and int(p.shift)!=state.watch:
			continue
		var direction:=survivor.forward().dot(offset.normalized())
		if p.kind in ["cache","copy","record","memory"] and direction<-.24 and dist>1.1:
			continue
		var score:=dist-.42*direction+(3.2 if spent(p) else 0.0)
		if p.kind in ["record","chime","stairs"]:
			score-=.31
		if p.kind=="copy":
			score+=.18
		elif p.kind=="memory":
			score+=.49
		if score>=best_score:
			continue
		if p.kind!="door" and not district.clear_line(survivor.position,p.pos,1.16):
			continue
		best_score=score
		found=p
	return city.street.closest(found,best_score) if city.active() else found

func use_stairs() -> void:
	var up:=survivor.position.y<2.0
	survivor.position=District.CENTERS[2]+District.Quarter.FLOOR_PORTAL+Vector3.UP*(District.Quarter.UPPER+.04 if up else .055)
	survivor.velocity=Vector3.ZERO
	previous_field_position=survivor.position
	survivor.yaw.rotation.y=-PI*.43
	atlas.observe(self,0,true)
	make_noise(survivor.position,6)
	notice("梧桐里　二楼合租间 · 同伴在楼下接应" if up else "梧桐里　一楼门卫室")
	checkpoint()

func objective_hint() -> String:
	if not state.home_owned:
		return bearing(District.BASE+Vector3(-2,0,-3))
	if city.active():return city.radio_goal()
	for index in state.RECORDS[state.watch].size():
		if not state.papers.has("%d:%d"%[state.watch,index]):
			var site:=District.NAMES.find(state.RECORDS[state.watch][index])
			if site==1 and state.watch==0 and at_base() and survivor.position.x>-7.0:
				return "沿"+direction_to(District.BASE+Vector3(-8.8,0,-1.25))+"出口绕行"
			var target:Vector3=District.CENTERS[site]
			if target.distance_to(survivor.position)<8.4:
				return ["","查收银台或值班栏","查门卫或报修簿","查店主隔间","查分诊或交接台","查检修或交接台"][site]
			return direction_to(target)
	return direction_to(District.BASE)

func direction_to(at: Vector3) -> String:
	var diff:=at-survivor.position
	var angle:=atan2(diff.dot(survivor.yaw.transform.basis.x),diff.dot(survivor.forward()))
	return str(["前","右前","右","右后","后","左后","左","左前"][posmod(roundi(angle/(PI/4)),8)])+"方"

func search_duration() -> float:
	if search_point.get("kind","")=="copy":
		return 3.25
	if search_point.get("kind","")=="record":
		return .83
	return (2.4 if search_quiet else 1.10)*(.83 if state.leader==4 else 1.0)

func swap_item(index: int) -> void:
	if page!="swap" or swap_point.is_empty() or index<0 or index>=state.items.size():
		return
	var incoming:=str(state.events.supplies_v2[swap_point.id])
	var removed:Variant=state.items[index]
	if not swap_fits(index,incoming) or state.opened.has(swap_point.id):
		return
	state.remove_item(index)
	var result:=state.take_supply(swap_point.id)
	if city.active():city.First.visited(self,swap_point)
	# 丢弃的是玩家确认换出的旧物，原搜点不能再次产出。
	swap_point={}
	mark_caches()
	checkpoint()
	field()
	notice("放下%s · %s"%[state.item_title(removed),result])

func swap_fits(index: int, incoming: String) -> bool:
	var cost:=State.Scavenge.slots(incoming)
	if state.events.pockets.has(index):
		return cost==1 and state.events.pockets.size()<=State.Scavenge.POCKET_LIMIT
	return state.cargo_size()-State.Scavenge.slots(state.items[index])+cost<=State.Scavenge.SLOT_LIMIT

func reserve_item(index: int) -> void:
	if state.events.reserved.has(index):
		state.events.reserved.erase(index)
	else:
		state.events.reserved.append(index)
	checkpoint()
	open_menu("pack")

func send_water() -> void:
	if state.watch!=1 or state.events.has("sent_water") or buddy_index()<0:
		return
	var index:=state.water_slot()
	if index>=0:
		state.remove_item(index)
		state.events.sent_water=buddy_index()
		state.stock[0]=int(state.stock[0])+2
		buddy.hide()
		notice("同伴出门送水，本班独行。换回两份口粮。",4)

func bearing(at: Vector3) -> String:
	var diff := at-survivor.position
	var forward := survivor.forward()
	var angle := atan2(diff.dot(survivor.yaw.transform.basis.x),diff.dot(forward))
	var labels := ["前","右前","右","右后","后","左后","左","左前"]
	return "%s方 %d 米"%[labels[posmod(roundi(angle/(PI/4.0)),8)],roundi(Vector2(diff.x,diff.z).length())]

func visible_paper() -> Vector3:
	if not state.home_owned or not focus.is_empty() or not search_point.is_empty() or state.bleed>0:
		return Vector3.INF
	for point in district.points:
		if point.kind!="record" or int(point.shift)!=state.watch or spent(point):
			continue
		var target:Vector3=point.pos+Vector3.UP*1.31
		if target.distance_squared_to(survivor.position)>24 or absf(target.y-survivor.position.y)>2:
			continue
		if district.clear_line(survivor.position,point.pos,1.27) and district.clear_line(survivor.camera.global_position,target,0):
			return target
	return Vector3.INF

func refresh_hud() -> void:
	if page!="field":
		return
	focus = find_focus()
	ui.show_pockets(state)
	ui.task_point=visible_paper()
	var phases := ["拂晓","白昼","黄昏","夜晚"]
	if city.active():
		var phase_name:String = phases[state.phase()]+"　" if state.endless else ""
		ui.band.text="第 %d 天　%s%s　/　%s　%s"%[state.watch+1,phase_name,city.story.stamp(city.story.d.sec),district.weather.title(),city.story.CRISES[city.story.d.crisis]]
		ui.objective.text=city.radio_goal()
		city.First.refresh(self)
	else:
		ui.band.text = "电台　/　第 %02d 班　·　%s　%s" % [state.watch+1,phases[state.phase()],district.weather.title()]
		var task := state.needed() if state.home_owned else "接通油站电台"
		ui.objective.text = task+"　"+objective_hint()
		if state.ready_to_report() and not state.can_report():
			if bool(state.events.get("quick",false)) or state.patrol_count()>=2:
				ui.objective.text="回油站　"+direction_to(District.BASE)+"　"+radio_status()
			else:
				ui.objective.text=dispatch_summary()+"　"+radio_status()
	var aim:=recon.guidance()
	if not aim.is_empty():
		ui.objective.text+="\n"+aim
	var vitals_needed := status_time>0 or state.hp<=35 or state.infection>=70
	if not vitals_needed:
		for enemy in enemies:
			if enemy.alert>0 and survivor.position.distance_squared_to(enemy.position)<36:
				vitals_needed = true
				break
	ui.show_vitals(vitals_needed,state.hp,state.infection,state.WEAPONS[state.weapon],int(state.bag[4]) if state.weapon>=5 else -1)
	ui.crosshair.visible = (state.weapon>=5 or survivor.focusing) and state.bleed<=0
	var key := "交互" if ui.touch_mode else "[ E ]"
	if state.bleed>0:
		var near:=buddy_index()>=0 and not recon.busy()
		ui.show_prompt(("%s　求救　·　剩余 %d 秒"%[key,ceili(state.bleed)]) if near else ("无人接应　·　剩余 %d 秒"%ceili(state.bleed)),-1,near,"求救")
	elif not search_point.is_empty():
		ui.show_prompt(("轻翻　" if search_quiet else "查看　")+str(search_point.title),1.0-search_time/search_duration(),false)
	elif not focus.is_empty():
		if city.active() and city.First.stage(self) in ["walk","call"] and not city.story.d.get("departed",false) and focus.kind=="home":
			ui.show_prompt("",-1,false)
			return
		var checked := spent(focus)
		var verb: String = {"local":"查看","aid":"救援","investigate":"辨认","record":"查阅","copy":"核对","stairs":"换层","chime":"解绳","cache":"搜寻","memory":"搜寻","door":"关门" if district.door_open else "开门","base":"电台","home":"电台","dispatch":"接听","event":"查看"}.get(focus.kind,"交互")
		if city.active() and focus.kind=="home" and city.First.stage(self)=="radio":verb="接听"
		var action := "已查看" if checked else (verb if ui.touch_mode else key+" "+verb)
		var tip:="　按住轻翻" if focus.kind in ["cache","memory"] and not checked and state.opened.size()<5 else ""
		ui.show_prompt("%s　%s%s"%[action,focus.title,tip],-1,not checked,verb if not checked else "已查")
	else:
		ui.show_prompt("",-1,false)

func notice(value: String, duration := 2.8) -> void:
	ui.message.text=value
	notice_time=duration

func queue_action(id: StringName) -> void:
	if page=="field" and id not in pending:
		pending.append(id)

func go_back() -> void:
	if page in city.Pages.PAGES:
		if page=="retell":choose("title_save")
		else:city.back()
		return
	match page:
		"field":
			open_menu("pause")
			checkpoint()
		"pause","base","event","chime","swap": field()
		"item":
			if quick_item:
				field()
			else:
				open_menu("pack")
		"map":
			if map_origin=="field":
				field()
			else:
				open_menu("pause")
		"noise": open_menu("map")
		"stranger": recon.respond("leave")
		"pack","journal","camera": open_menu("pause")
		"roster": open_menu(roster_origin)
		"confirm": open_menu("title")
		"help": open_menu("pause" if started else "title")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_ESCAPE or (event.physical_keycode==KEY_M and page=="map") or (event.physical_keycode==KEY_TAB and page in ["field","pause"]):
			go_back()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if page!="field":
			return
		match event.physical_keycode:
			KEY_E: queue_action(&"interact")
			KEY_Q: queue_action(&"shoulder")
			KEY_1: choose("pouch/0")
			KEY_2: choose("pouch/1")
			KEY_M: queue_action(&"map")
			KEY_SPACE: queue_action(&"dodge")
			KEY_F2:
				ui.touch_mode=not ui.touch_mode
				ui.touch.visible=ui.touch_mode
	if page!="field" or event.device==InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
			queue_action(&"attack")
		else:
			Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		survivor.look(event.relative)

func _physics_process(delta: float) -> void:
	if page!="field":
		return
	for i in range(retiring.size()-1,-1,-1):
		var pair:Array=retiring[i]
		pair[1]+=delta
		pair[0].figure.advance(0,delta,false,true)
		if pair[1]>8.0:
			pair[0].queue_free()
			retiring.remove_at(i)
	survivor.mobile_motion=ui.touch.motion
	survivor.focusing=ui.touch.fingers.has(3) or (not ui.touch_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	survivor.tired=int(state.crew[state.leader].get("missed",0))>=2
	if state.weapon==6 and (ui.touch.attack_finger>=0 or (not ui.touch_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))):
		queue_action(&"attack")
	var actions := pending.duplicate()
	pending.clear()
	for action in actions:
		match action:
			&"interact": interact()
			&"attack": attack()
			&"shoulder": survivor.shoulder_side*=-1
			&"map": open_menu("map")
			&"dodge":
				if survivor.dodge():
					player_pose.play_action("roll",.58)
					search_point={}
					make_noise(survivor.position,5)
		if page!="field":
			return
	check_market_threshold(previous_field_position,survivor.position)
	previous_field_position = survivor.position
	state.played+=delta
	var old_phase := state.phase()
	if not city.active() or not city.First.holding(self):
		state.clock=minf(state.watch_seconds(),state.clock+delta)
	if state.phase()!=old_phase and state.phase()==3:
		spawn_wave()
		notice("天黑了。感染者的听觉更敏锐。")
	if state.clock>=state.watch_seconds() and not at_base():
		night_ticks+=delta
		if night_ticks>18:
			night_ticks=0
			take_hit(5,2)
	attack_wait=maxf(0,attack_wait-delta)
	status_time = maxf(0,status_time-delta)
	danger_wait=maxf(0,danger_wait-delta)
	state.lamp=maxf(0,state.lamp-delta)
	swing_anim=maxf(0,swing_anim-delta)
	held.rotation.y=sin((.25-swing_anim)*PI/.25)*1.3 if swing_anim>0 else 0.0
	if state.bleed>0:
		state.bleed=maxf(0,state.bleed-delta)
		if state.bleed<=0:
			loss_message=str(state.NAMES[state.leader])+" 的呼号再也没有响起。随身物资遗失，仓库和已搜记录保留。"
			recon.leader_lost()
			state.lose_leader()
			if city.active():city.First.stop(self)
			if city.active() and buddy_index()<0:state.events.alone=true
			survivor.position=state.position
			district.refuge.reset(self)
			buddy.position=state.position+Vector3.LEFT
			refresh_models()
			checkpoint()
			open_menu("ending" if not state.ending.is_empty() else "loss")
			return
	process_search(delta)
	if page!="field":
		return
	atlas.observe(self,delta)
	if not atlas.data.notes.is_empty() or ui.rings.visible:
		ui.rings.floor_id=atlas.storey(survivor.position)
		ui.rings.now=state.played
		ui.rings.heading=survivor.yaw.rotation.y
		ui.rings.visible=not atlas.data.notes.is_empty() and state.played-float(atlas.data.notes[0].stamp)<3.1
		if ui.rings.visible:
			ui.rings.queue_redraw()
	district.refuge.update(self,delta)
	held.visible=not survivor.sheltered and search_point.is_empty()
	city.advance(delta)
	var previous_buddy:=buddy.position
	relief=maxf(0.0,relief-delta)
	recon.advance(delta,pressure or relief>0)
	if buddy.visible:
		if not recon.busy():
			update_buddy(delta)
		buddy_pose.advance(previous_buddy.distance_to(buddy.position),delta,false,recon.stage()=="hurt")
	player_pose.cautious=survivor.crouching
	player_pose.low=bool(search_point.get("low",false))
	player_pose.advance(Vector2(survivor.get_real_velocity().x,survivor.get_real_velocity().z).length()*delta,delta,not search_point.is_empty(),state.bleed>0)
	if player_pose.armed or survivor.focusing:
		survivor.model.rotation.y = survivor.yaw.rotation.y
	var hand := player_pose.hand_transform()
	held.global_position = hand.origin + hand.basis.y*.055
	if not player_pose.armed:
		held.global_basis = hand.basis * Basis(Vector3.RIGHT,PI*.5)
	else:
		held.global_basis = survivor.yaw.global_basis
	if guest.visible:
		var previous := guest.position
		guest_wait-=delta
		if guest.position.distance_to(survivor.position)>2.1:
			if guest_wait<=0 or guest.position.distance_to(guest_goal)<.27:
				guest_wait=.35
				guest_goal=district.route(guest.position,survivor.position)
			var direction := guest_goal-guest.position
			direction.y=0
			guest.position+=direction.normalized()*minf(direction.length(),delta*3.8)
			if direction.length_squared()>.05:
				guest.rotation.y=atan2(-direction.x,-direction.z)
		guest_pose.advance(previous.distance_to(guest.position),delta)
	if dispatch_index()!=last_dispatch:
		last_dispatch=dispatch_index()
		if state.home_owned and not city.active():
			notice(dispatch_summary(),4.0)
			audio.play_at("radio",survivor.position)
	soundscape(delta)
	notice_time-=delta
	if notice_time<=0:
		ui.message.text=""
	refresh_wait-=delta
	if refresh_wait<=0:
		refresh_wait=.14
		refresh_weather()
		update_pressure(.14)
		survivor.urgent=pressure or status_time>0
		for enemy in enemies:
			enemy.night=state.phase()==3
		refresh_hud()
	save_wait+=delta
	if save_wait>=12:
		save_wait=0
		checkpoint()

func _process(_delta: float) -> void:
	if page!="field" or not is_instance_valid(player_pose):
		return
	var camera := survivor.arm.get_child(0) as Camera3D
	ui.show_marker(camera)
	var eye := camera.global_position
	var shoulder := survivor.global_position+Vector3.UP*1.36
	held.visible = state.bleed<=0 and search_point.is_empty()
	if buddy.visible and is_instance_valid(buddy_pose):
		var center := buddy.global_position+Vector3.UP*1.42
		var nearest := Geometry3D.get_closest_point_to_segment(center,eye,shoulder)
		buddy_pose.soft_occlusion(nearest.distance_to(center),_delta)
	if guest.visible:
		var center := guest.global_position+Vector3.UP*1.42
		var nearest := Geometry3D.get_closest_point_to_segment(center,eye,shoulder)
		guest_pose.soft_occlusion(nearest.distance_to(center),_delta)

func update_buddy(delta: float) -> void:
	var destination:Vector3=survivor.position if survivor.position.y<2 else District.CENTERS[2]+District.Quarter.FLOOR_PORTAL
	var dist := buddy.position.distance_to(destination)
	if city.active() and city.First.stage(self)=="radio" and at_base():return
	if dist<2.2 and survivor.position.y<2 and state.bleed<=0:
		var to_side:=survivor.yaw.global_basis.x*float(-survivor.shoulder_side)
		var shoulder_line:=survivor.camera.global_position
		shoulder_line.y=buddy.position.y
		var gap:=buddy.position.distance_to(Geometry3D.get_closest_point_to_segment(buddy.position,shoulder_line,Vector3(destination.x,buddy.position.y,destination.z)))
		if gap<.91:
			var offset:=destination+to_side*1.24-survivor.forward()*.71
			offset.y=buddy.position.y
			if district.clear_line(buddy.position,offset,.62) and district.clear_line(buddy.position,offset,1.24):
				buddy.position=buddy.position.move_toward(offset,delta*2.25)
				buddy_wait=0
				return
	if dist<1.55:
		return
	buddy_wait-=delta
	if buddy_wait<=0 or buddy.position.distance_to(buddy_goal)<.23:
		buddy_wait=.27
		buddy_goal=district.route(buddy.position,destination)
	var direction := buddy_goal-buddy.position
	direction.y=0
	if direction.length_squared()>.015:
		var stride:=1.71 if at_base() and city.active() else 2.12 if dist<3 and city.active() else 4.1
		buddy.position+=direction.normalized()*minf(direction.length(),delta*stride)
		buddy.rotation.y=lerp_angle(buddy.rotation.y,atan2(-direction.x,-direction.z),.25)
