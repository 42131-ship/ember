extends Node3D

const State = preload("res://game/campaign_state.gd")
const District = preload("res://game/district.gd")
const Survivor = preload("res://game/survivor.gd")
const Enemy = preload("res://game/district_enemy.gd")
const UI = preload("res://game/field_ui.gd")
const Menus = preload("res://game/campaign_menus.gd")
const Audio = preload("res://game/field_audio.gd")
const ActorPose = preload("res://game/actor_pose.gd")

var state := State.new()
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
var handlight := OmniLight3D.new()
var title_camera := Camera3D.new()
var page := "title"
var roster_origin := "pause"
var has_save := false
var started := false
var item_slot := -1
var loss_message := ""
var focus: Dictionary = {}
var search_point: Dictionary = {}
var search_time := 0.0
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
	survivor.position = District.BASE
	add_child(survivor)
	add_child(buddy)
	add_child(guest)
	guest.add_child(guest_pose)
	guest_pose.dress(load(District.SCENES+"mechanic.glb"))
	guest.hide()
	survivor.model.add_child(held)
	handlight.position = Vector3(0,1.7,-1)
	handlight.light_color = Color("#ffe1a7")
	handlight.omni_range = 9.5
	handlight.light_energy = 1.8
	survivor.add_child(handlight)
	handlight.hide()
	add_child(audio)
	add_child(ui)
	ui.choice.connect(choose)
	ui.touch.acted.connect(queue_action)
	ui.touch.looked.connect(survivor.look)
	title_camera.position = District.BASE + Vector3(5.8,3.5,13.5)
	title_camera.fov = 51
	add_child(title_camera)
	title_camera.look_at(District.BASE+Vector3(-3.7,2.0,2.7))
	has_save = state.restore()
	open_menu("title")

func open_menu(next: String) -> void:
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
	title_camera.current = page in ["title","confirm"] or (page=="help" and not started)
	Menus.draw(self,page)

func field() -> void:
	if page=="base":
		state.load_ammo()
	page = "field"
	title_camera.current = false
	(survivor.arm.get_child(0) as Camera3D).current = true
	survivor.active = state.bleed <= 0
	survivor.mobile_motion = Vector2.ZERO
	survivor.set_physics_process(true)
	for enemy in enemies:
		enemy.set_physics_process(true)
	ui.field()
	if not ui.touch_mode and DisplayServer.get_name()!="headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	refresh_hud()

func start_run(fresh: bool, seed_override := 0) -> void:
	if fresh:
		var path := state.save_path
		state = State.new()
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
	if not state.events.has("compact_streets"):
		state.position = District.BASE
		state.events["compact_streets"] = true
	started = true
	survivor.position = state.position
	survivor.yaw.rotation.y = state.angle
	survivor.velocity = Vector3.ZERO
	survivor.dodge_time = 0
	survivor.dodge_cooldown = 0
	attack_wait = 0
	danger_wait = 0
	status_time = 0
	last_dispatch = -1
	guest.visible = bool(state.events.get("carrying_passenger",false))
	guest.position = survivor.position+Vector3(1.3,0,1)
	buddy.position = survivor.position+Vector3(-1.3,0,1.35)
	audio.muted = bool(state.events.get("silent",false))
	district.door_open = bool(state.events.get("door_open",false))
	district.door_animation.play("DoorSwing")
	district.door_animation.seek(district.door_animation.current_animation_length if district.door_open else 0.0,true)
	district.door_animation.pause()
	district.set_time(state.clock/state.watch_seconds())
	refresh_models()
	populate()
	mark_caches()
	if not state.ending.is_empty():
		open_menu("ending")
	else:
		field()
		if fresh:
			notice("在加油站收音机旁交互，接下第一班值守。")
			checkpoint()

func checkpoint() -> void:
	if not started:
		return
	state.position = survivor.position
	state.angle = survivor.yaw.rotation.y
	var error := state.save()
	if error==OK:
		has_save = true
	else:
		notice("存档写入失败：" + error_string(error))

func _notification(what: int) -> void:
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
	var bits := id.split("/")
	match bits[0]:
		"quit":
			if started:
				checkpoint()
			get_tree().quit()
		"new","quick":
			quick_start = id=="quick"
			if has_save:
				open_menu("confirm")
			else:
				start_run(true)
		"begin": start_run(true)
		"continue": start_run(false)
		"title_save":
			checkpoint()
			started = false
			open_menu("title")
		"title","pause","pack","journal","roster","help","base":
			open_menu(bits[0])
		"back":
			open_menu("pause" if started else "title")
		"field": field()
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
		"item":
			item_slot = int(bits[1])
			open_menu("item")
		"use","throw":
			if item_slot >= 0 and item_slot < state.items.size():
				if id=="throw":
					state.items.remove_at(item_slot)
					make_noise(survivor.position+survivor.forward()*8.0,15)
					notice("落点的声音传开了。")
				else:
					var effect := state.use_tool(item_slot)
					if effect=="延缓追击":
						for enemy in enemies:
							if enemy.position.distance_to(survivor.position)<9:
								enemy.stagger=3.2
					notice(effect)
				checkpoint()
			field()
		"lead","buddy":
			var index := int(bits[1])
			if at_base() and bool(state.crew[index].alive):
				if bits[0]=="lead":
					var previous := state.leader
					if buddy_index()==index:
						state.events["buddy"]=previous
					state.select_leader(index)
				else:
					state.events["buddy"]=index
				refresh_models()
				checkpoint()
			open_menu("roster")
		"claim","rest","fortify","medbay","power","report":
			base_action(id)
		"event": resolve_event(int(bits[1]))
		"gate":
			if page=="knock" and state.can_report():
				var opened := bits[1]=="1"
				var human := guest_is_human()
				state.events["gate/%d"%state.watch]=true
				if opened and human:
					state.trust+=1
					state.stock[0]=int(state.stock[0])+2
					state.crew[state.leader].memory="在夜里给陌生人开了门"
				elif opened:
					state.hp=maxi(12,state.hp-maxi(3,17-state.boards*4))
					state.infection=mini(94,state.infection+6)
				elif human:
					state.trust-=1
				checkpoint()
				base_action("report")

func base_action(id: String) -> void:
	if not at_base():
		return
	match id:
		"claim": state.home_owned = true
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
				checkpoint()
				audio.play_at("radio",survivor.position)
				if not state.ending.is_empty():
					open_menu("ending")
				else:
					state.load_ammo()
					populate()
					field()
					notice("交班完成 · "+str(state.CHAPTERS[state.watch]))
				return
	checkpoint()
	open_menu("base")

func has_resource(category: int) -> bool:
	return int(state.bag[category])>0 or (at_base() and int(state.stock[category])>0)

func guest_is_human() -> bool:
	return posmod(hash("%d/night/%d"%[state.seed_value,state.watch]),2)==0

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
			return "%s · %s入口天线"%[tasks[i],District.NAMES[dispatch_site(i)]]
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
	if i==0 and guest.visible:
		notice("先将身边的居民送回油站。")
		return
	if i==1:
		if not has_resource(2):
			notice("修复中继需要一个零件，可在附近的容器寻找。")
			return
		var inventory := state.bag if int(state.bag[2])>0 else state.stock
		inventory[2]=int(inventory[2])-1
		state.bag[4]=int(state.bag[4])+5
		state.crew[state.leader].memory="让巡查中继重新上线"
		notice("中继恢复了，值班员补给了五发弹药。")
	elif i==0:
		guest.position=focus.pos+Vector3.RIGHT
		guest.show()
		state.events["carrying_passenger"]=true
		state.events["passenger_key"]=dispatch_key(i)
		notice("居民跟上了。带他回油站值班台。")
	else:
		state.bag[3]=int(state.bag[3])+3
		make_noise(focus.pos,24)
		notice("取回三份备用燃料，铁桶声传遍街口。")
	if i!=0:
		state.events[dispatch_key(i)]=true
	checkpoint()

func radio_status() -> String:
	var remaining := ceili(state.watch_seconds()*.86-state.clock)
	var patrol := "" if bool(state.events.get("quick",false)) else "巡查 %d/2　·　"%mini(2,state.patrol_count())
	if remaining<=0:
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
		var inventory := state.bag if int(state.bag[category])>0 else state.stock
		inventory[category] = int(inventory[category])-1
		state.trust+=1
		state.bag[4]=int(state.bag[4])+4
		state.crew[state.leader].memory="给夜莺游民留过补给"
		notice("游民留下四发弹药，并记住了你的呼号。")
	elif (kind==2 and index==1) or (kind==3 and index==0):
		state.bag[2]=int(state.bag[2])+2
		make_noise(survivor.position,28)
		spawn_wave()
		notice("拿到了零件，附近的脚步声开始聚拢。")
	else:
		for enemy in enemies:
			if enemy.position.distance_to(survivor.position)<10:
				enemy.hear(survivor.position+Vector3(9,0,-6),20)
		notice("记下路线，趁空隙离开。")
	state.events[key]=index
	checkpoint()
	field()

func at_base() -> bool:
	return survivor.position.distance_to(District.BASE)<10.0

func buddy_index() -> int:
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
	player_pose.dress(load(District.SCENES+str(state.MODELS[state.leader])+".glb"))
	for child in buddy.get_children():
		buddy.remove_child(child)
		child.queue_free()
	var index := buddy_index()
	buddy.visible = index>=0
	if index>=0:
		buddy_pose=ActorPose.new()
		buddy.add_child(buddy_pose)
		buddy_pose.dress(load(District.SCENES+str(state.MODELS[index])+".glb"))
	set_weapon()

func set_weapon() -> void:
	ui.touch.attack_caption="射击" if state.weapon>=5 else "挥击"
	ui.touch.queue_redraw()
	for child in held.get_children():
		held.remove_child(child)
		child.queue_free()
	player_pose.armed = state.weapon>=5
	survivor.arm.spring_length = 1.43 if player_pose.armed else 1.88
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
	for enemy in enemies:
		enemy.set_physics_process(false)
		remove_child(enemy)
		enemy.queue_free()
	enemies.clear()
	for i in range(1,6):
		var center: Vector3 = District.CENTERS[i]
		for j in 2:
			var id := "%d/%d/%d"%[state.watch,i,j]
			if not state.events.has("kill/"+id):
				var off := Vector3(4.2 if j==0 else -8.4,0.08,9.7 if j==0 else 4)
				spawn(id,(i+j+state.watch)%3,center+off)
	if state.phase()==3:
		spawn_wave()

func spawn(id: String, kind: int, at: Vector3) -> void:
	if enemies.size()>=15:
		return
	var enemy := Enemy.new()
	enemy.kind=kind
	enemy.tag=id
	enemy.position=at
	enemy.target=survivor
	enemy.district=district
	enemy.struck.connect(func(damage: int, strain: int): take_hit(damage,strain,enemy.position))
	enemy.sounded.connect(enemy_noise)
	add_child(enemy)
	enemies.append(enemy)

func spawn_wave() -> void:
	for i in 3:
		var id := "wave/%d/%d"%[state.watch,i]
		var exists := state.events.has("kill/"+id)
		for enemy in enemies:
			exists = exists or enemy.tag==id
		if not exists:
			var off := Vector3(-7+i*4,0,13)
			var pos := survivor.position+off
			pos.x=clampf(pos.x,-38,38)
			pos.z=clampf(pos.z,-47,57)
			var cell := Vector2i(roundi(pos.x),roundi(pos.z))
			# 波次落点沿街坊搜索空地，避开新补入的封闭住房。
			for radius in range(0,15):
				var found := false
				for dx in range(-radius,radius+1):
					for dz in range(-radius,radius+1):
						var test := cell+Vector2i(dx,dz)
						if maxi(absi(dx),absi(dz))==radius and district.navigation.region.has_point(test) and not district.navigation.is_point_solid(test):
							pos = Vector3(test.x,0,test.y)
							found = true
							break
					if found: break
				if found:
					spawn(id,i,pos)
					break

func enemy_noise(at: Vector3, kind: String) -> void:
	audio.play_at(kind,at)
	if kind=="scream":
		make_noise(at,16)
	if at.distance_to(survivor.position)<9 and notice_time<.25:
		notice(("尖叫" if kind=="scream" else "拖步声")+" · "+bearing(at),1.05)

func make_noise(at: Vector3, reach: float) -> void:
	for enemy in enemies:
		enemy.hear(at,reach*(1.30 if state.phase()==3 else 1.0))

func take_hit(damage: int, strain: int, source := Vector3.INF) -> void:
	if page!="field" or state.bleed>0 or survivor.dodge_time>0 or danger_wait>0:
		return
	status_time = 5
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
		notice(("搜寻中断，先脱身" if interrupted else "受伤") + ("　·　"+bearing(source) if source.is_finite() else ""),1.5)

func rescue() -> void:
	if buddy_index()<0 or buddy.position.distance_to(survivor.position)>3.4:
		notice("还没有人能赶到你身边。")
		return
	var key := "rescue/%d/%d"%[state.watch,buddy_index()]
	if state.events.has(key) and not has_resource(1):
		notice("同行人已用过随身急救包。")
		return
	if state.events.has(key):
		var inv := state.bag if int(state.bag[1])>0 else state.stock
		inv[1]=int(inv[1])-1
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
			best.queue_free()
			notice("前方威胁解除。",.85)
		else:
			notice("命中",.4)

func find_focus() -> Dictionary:
	var closest := 2.4
	var found := {}
	for p in district.points:
		var location: Vector3 = p.pos
		var distance := survivor.position.distance_to(location)
		if distance<closest:
			var ray := PhysicsRayQueryParameters3D.create(survivor.position+Vector3.UP*1.15,location+Vector3.UP*1.16,1)
			if p.kind!="door" and not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				continue
			closest=distance
			found=p
	return found

func interact() -> void:
	if state.bleed>0:
		rescue()
		return
	focus=find_focus()
	if focus.is_empty():
		return
	match str(focus.kind):
		"home","base":
			if guest.visible and guest.position.distance_to(survivor.position)<6:
				guest.hide()
				state.events["carrying_passenger"]=false
				state.events[str(state.events.get("passenger_key",dispatch_key(0)))]=true
				state.trust+=1
				state.stock[1]=int(state.stock[1])+2
				state.crew[state.leader].memory="从街区带回一位居民"
			state.deposit()
			checkpoint()
			open_menu("base")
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
		"cache":
			if state.opened.has(focus.id):
				notice("这个容器已经搜过。")
			elif search_point.is_empty():
				search_point=focus
				search_time=search_duration()
				make_noise(focus.pos,5)
		"event":
			if not state.events.has(focus.id):
				chosen_event=focus
				open_menu("event")
			else:
				notice("这里已经平静下来。")
		"dispatch":
			dispatch()

func mark_caches() -> void:
	for p in district.points:
		if p.has("model"):
			p.model.scale.y=.74 if state.opened.has(p.id) else 1.0

func bearing(at: Vector3) -> String:
	var diff := at-survivor.position
	var forward := survivor.forward()
	var angle := atan2(diff.dot(survivor.yaw.transform.basis.x),diff.dot(forward))
	var labels := ["前","右前","右","右后","后","左后","左","左前"]
	return "%s方 %d 米"%[labels[posmod(roundi(angle/(PI/4.0)),8)],roundi(Vector2(diff.x,diff.z).length())]

func objective_position() -> Vector3:
	if state.home_owned:
		for i in state.RECORDS[state.watch].size():
			if not state.papers.has("%d:%d"%[state.watch,i]):
				var id := "%s/%d"%[state.RECORDS[state.watch][i],state.watch]
				for p in district.points:
					if p.id==id:
						return p.pos
	return District.BASE+Vector3(-2,0,-3)

func search_duration() -> float:
	return 1.15 if state.leader==4 else 1.8

func refresh_hud() -> void:
	if page!="field":
		return
	focus = find_focus()
	var phases := ["拂晓","白昼","黄昏","夜晚"]
	ui.band.text = "电台　/　第 %02d 班　·　%s" % [state.watch+1,phases[state.phase()]]
	var task := state.needed() if state.home_owned else "接通油站电台"
	ui.objective.text = task+"　"+bearing(objective_position())
	if state.ready_to_report() and not state.can_report():
		ui.objective.text = dispatch_summary()+"　"+radio_status()

	var vitals_needed := status_time>0 or state.hp<=35 or state.infection>=70
	if not vitals_needed:
		for enemy in enemies:
			if enemy.alert>0 and survivor.position.distance_squared_to(enemy.position)<36:
				vitals_needed = true
				break
	ui.show_vitals(vitals_needed,state.hp,state.infection,state.WEAPONS[state.weapon],int(state.bag[4]) if state.weapon>=5 else -1)
	ui.crosshair.visible = state.weapon>=5 and state.bleed<=0
	var key := "交互" if ui.touch_mode else "[ E ]"
	if state.bleed>0:
		ui.show_prompt("%s　求救　·　剩余 %d 秒"%[key,ceili(state.bleed)],-1,true,"求救")
	elif not search_point.is_empty():
		ui.show_prompt("正在搜寻　"+str(search_point.title),1.0-search_time/search_duration(),false)
	elif not focus.is_empty():
		var spent: bool = (focus.kind=="cache" and state.opened.has(focus.id)) or (focus.kind=="event" and state.events.has(focus.id))
		var verb: String = {"cache":"搜寻","door":"关门" if district.door_open else "开门","base":"电台","home":"电台","dispatch":"接听","event":"查看"}.get(focus.kind,"交互")
		var action := "已查看" if spent else (verb if ui.touch_mode else key+" "+verb)
		ui.show_prompt("%s　%s"%[action,focus.title],-1,not spent,verb if not spent else "已查")
	else:
		ui.show_prompt("",-1,false)

func notice(value: String, duration := 2.8) -> void:
	ui.message.text=value
	notice_time=duration

func queue_action(id: StringName) -> void:
	if page=="field" and id not in pending:
		pending.append(id)

func go_back() -> void:
	match page:
		"field":
			open_menu("pause")
			checkpoint()
		"pause","base","event": field()
		"item": open_menu("pack")
		"pack","journal": open_menu("pause")
		"roster": open_menu(roster_origin)
		"confirm": open_menu("title")
		"help": open_menu("pause" if started else "title")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_ESCAPE or (event.physical_keycode==KEY_TAB and page in ["field","pause"]):
			go_back()
			get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if page!="field":
			return
		match event.physical_keycode:
			KEY_E: queue_action(&"interact")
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
	survivor.mobile_motion=ui.touch.motion
	if state.weapon==6 and (ui.touch.attack_finger>=0 or (not ui.touch_mode and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))):
		queue_action(&"attack")
	var actions := pending.duplicate()
	pending.clear()
	for action in actions:
		match action:
			&"interact": interact()
			&"attack": attack()
			&"dodge":
				if survivor.dodge():
					search_point={}
					make_noise(survivor.position,5)
		if page!="field":
			return
	state.played+=delta
	var old_phase := state.phase()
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
	handlight.visible=state.lamp>0
	swing_anim=maxf(0,swing_anim-delta)
	held.rotation.y=sin((.25-swing_anim)*PI/.25)*1.3 if swing_anim>0 else 0.0
	if state.bleed>0:
		state.bleed=maxf(0,state.bleed-delta)
		if state.bleed<=0:
			loss_message=str(state.NAMES[state.leader])+" 的呼号再也没有响起。随身物资遗失，仓库和已搜记录保留。"
			state.lose_leader()
			survivor.position=state.position
			buddy.position=state.position+Vector3.LEFT
			refresh_models()
			checkpoint()
			open_menu("ending" if not state.ending.is_empty() else "loss")
			return
	if not search_point.is_empty():
		if survivor.position.distance_to(search_point.pos)>2.5 or state.bleed>0:
			search_point={}
		else:
			search_time-=delta
			if search_time<=0:
				var p := search_point
				search_point={}
				notice(state.find_cache(p.id,District.NAMES[int(p.place)],int(p.category),true))
				if p.has("model"):
					p.model.scale.y=.74
				make_noise(p.pos,8)
				audio.play_at("loot",p.pos)
				checkpoint()
	if buddy.visible:
		var previous := buddy.position
		update_buddy(delta)
		buddy_pose.advance(previous.distance_to(buddy.position),delta)
	player_pose.advance(Vector2(survivor.get_real_velocity().x,survivor.get_real_velocity().z).length()*delta,delta)
	if player_pose.armed:
		survivor.model.rotation.y = survivor.yaw.rotation.y
	held.global_position = player_pose.forearms[1].to_global(Vector3(-.013,-.31,-.14))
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
		if state.home_owned:
			notice(dispatch_summary(),4.0)
			audio.play_at("radio",survivor.position)
	footsteps-=delta
	if survivor.moving and footsteps<=0:
		footsteps=.44
		audio.play_at("step",survivor.position)
		make_noise(survivor.position,2.5 if state.leader==0 else 3.7)
	notice_time-=delta
	if notice_time<=0:
		ui.message.text=""
	refresh_wait-=delta
	if refresh_wait<=0:
		refresh_wait=.14
		district.set_time(state.clock/state.watch_seconds())
		if not district.spot_lights.is_empty() and state.events.has("power/%d"%state.watch):
			district.spot_lights[0].show()
			district.spot_lights[0].light_energy=1.55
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
	var eye := camera.global_position
	var shoulder := survivor.global_position+Vector3.UP*1.36
	player_pose.visible = eye.distance_to(shoulder)>.57
	held.visible = player_pose.visible
	if buddy.visible and is_instance_valid(buddy_pose):
		var center := buddy.global_position+Vector3.UP*1.42
		var nearest := Geometry3D.get_closest_point_to_segment(center,eye,shoulder)
		buddy_pose.visible = nearest.distance_squared_to(center)>.46
	if guest.visible:
		var center := guest.global_position+Vector3.UP*1.42
		var nearest := Geometry3D.get_closest_point_to_segment(center,eye,shoulder)
		guest_pose.visible = nearest.distance_squared_to(center)>.46

func update_buddy(delta: float) -> void:
	var dist := buddy.position.distance_to(survivor.position)
	if dist<1.55:
		return
	buddy_wait-=delta
	if buddy_wait<=0 or buddy.position.distance_to(buddy_goal)<.23:
		buddy_wait=.27
		buddy_goal=district.route(buddy.position,survivor.position)
	var direction := buddy_goal-buddy.position
	direction.y=0
	if direction.length_squared()>.015:
		buddy.position+=direction.normalized()*minf(direction.length(),delta*4.1)
		buddy.rotation.y=lerp_angle(buddy.rotation.y,atan2(-direction.x,-direction.z),.25)
