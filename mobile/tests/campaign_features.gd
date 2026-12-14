extends SceneTree

const State = preload("res://game/campaign_state.gd")
const District = preload("res://game/district.gd")
var game
var path := "user://ember_features_%d.cfg"%Time.get_ticks_usec()
var failed := 0

func _initialize() -> void:
	call_deferred("test")

func verify(ok: bool, message: String) -> void:
	if ok:
		print("PASS ",message)
	else:
		failed+=1
		printerr("FAIL ",message)

func frames(ticks: int) -> void:
	for i in ticks:
		await physics_frame

func tap(node: Control) -> void:
	var point := node.get_global_rect().get_center()
	for down in [true,false]:
		var touch := InputEventScreenTouch.new()
		touch.position=point
		touch.index=0
		touch.pressed=down
		root.push_input(touch,true)
		await frames(2)

func test() -> void:
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	await frames(4)
	var first: Button=game.ui.first_button
	await tap(first)
	verify(game.page=="field","从真实标题按钮接收模拟触屏点击")
	if game.page!="field":
		game.start_run(true,719)
	game.ui.touch_mode=true
	game.ui.touch.show()
	await tap(game.ui.inventory_button)
	verify(game.page=="pause","行囊按钮触屏打开")
	game.field()
	game.state.seed_value=478
	game.choose("claim")
	game.state.stock=[4,4,4,4,4]
	game.choose("fortify")
	game.choose("medbay")
	game.choose("power")
	verify(game.state.boards==1 and game.state.medbay and game.state.events.has("power/0"),"据点资源可实际加固、开医务位、供电")
	game.choose("lead/2")
	game.choose("buddy/1")
	verify(game.state.leader==2 and game.buddy_index()==1,"据点交接领队与同行人")
	game.field()
	game.danger_wait=0
	game.take_hit(200,13)
	verify(game.state.bleed>0,"濒死留有救援窗口")
	game.buddy.position=game.survivor.position
	game.rescue()
	verify(game.state.bleed==0 and game.state.hp==45,"护士救起同行人")
	game.state.items=[0,1,4]
	game.state.hp=30
	game.item_slot=0
	game.choose("use")
	verify(game.state.hp==58 and game.state.items.size()==2,"使用绷带消耗物品并回血")
	game.item_slot=0
	game.choose("throw")
	verify(game.state.items.size()==1,"抛出物品会消耗库存")
	var enemy=game.enemies[0]
	# 选择无遮拦的空街复测命中，不依赖周目里第一位街坊的随机出生位置。
	enemy.position=Vector3(0,0,22)
	enemy.set_physics_process(false)
	game.survivor.position=enemy.position+Vector3(0,0,6)
	game.survivor.yaw.rotation.y=0
	game.survivor.pitch.rotation.x=-.1
	game.state.arms.append(5)
	game.state.weapon=5
	game.state.bag[4]=3
	game.set_weapon()
	await frames(3)
	var rounds := int(game.state.bag[4])
	var initial_hp := int(enemy.health)
	game.attack_wait=0
	game.attack()
	verify(int(game.state.bag[4])==rounds-1 and enemy.health<initial_hp,"视野内射击扣除携带弹药并命中")
	game.state.bag[4]=0
	game.state.stock[4]=10
	verify(not game.state.consume_ammo() and game.state.stock[4]==10,"出门后仓库弹药不能隔空使用")
	for p in game.district.points:
		if p.kind=="dispatch" and int(p.place)==game.dispatch_site(0):
			game.focus=p
			break
	game.dispatch()
	verify(game.guest.visible and not game.state.events.has(game.dispatch_key(0)),"巡查可接到受困居民")
	game.choose("lead/3")
	game.field()
	game.survivor.position=District.Refuge.SEAT
	verify(game.city.active() and game.at_base(),"新标题进入街坊模式，营业室内交接护送")
	game.guest.position=game.survivor.position+Vector3.LEFT
	await frames(3)
	game.interact()
	verify(not game.guest.visible and game.state.trust>0 and game.state.events.has(game.dispatch_key(0)),"带回居民后结清护送任务")
	game.field()
	game.state.bag[0]=2
	game.state.bag[1]=2
	for k in 4:
		for j in 80:
			game.chosen_event={"id":"功能/%d/%d"%[k,j]}
			if game.event_type()==k:
				break
		var id: String=game.chosen_event.id
		game.resolve_event(0)
		verify(game.state.events.has(id),"随机事件选择 %d"%k)
	game.checkpoint()
	game.checkpoint()
	var broken := FileAccess.open(path,FileAccess.WRITE)
	broken.store_string("missing_record=true")
	broken.close()
	var restored := State.new()
	restored.save_path=path
	verify(restored.restore() and restored.seed_value==478,"主存档损坏时回退上一份完整存档")
	var spare := State.new()
	spare.begin(17)
	for n in 5:
		spare.lose_leader()
	verify(spare.ending=="失联","五人全部失联进入失败结局")
	game.started=false
	for suffix in ["",".bak",".tmp"]:
		var filename := path+str(suffix)
		if FileAccess.file_exists(filename):
			DirAccess.remove_absolute(filename)
	print("CAMPAIGN_FEATURES_OK" if failed==0 else "CAMPAIGN_FEATURES_FAILED")
	quit(0 if failed==0 else 1)
