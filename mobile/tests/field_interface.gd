extends SceneTree

var game
var failures := 0
var save_path := "user://ember_interface_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	for i in 3:
		await process_frame

func verify(result: bool, label: String) -> void:
	if result:
		print("PASS ",label)
	else:
		failures += 1
		printerr("FAIL ",label)

func press(point: Vector2, finger: int, down: bool) -> void:
	var input := InputEventScreenTouch.new()
	input.position = point
	input.index = finger
	input.pressed = down
	root.push_input(input,true)

func drag(origin: Vector2, dest: Vector2, finger: int) -> void:
	var input := InputEventScreenDrag.new()
	input.position = dest
	input.relative = dest-origin
	input.index = finger
	root.push_input(input,true)

func tap(widget: Control) -> void:
	if not is_instance_valid(widget):
		verify(false,"找不到可点击的控件")
		return
	if game.ui.overlay.visible and game.ui.scroll.is_ancestor_of(widget):
		game.ui.scroll.ensure_control_visible(widget)
		await settle()
	var at := widget.get_global_rect().get_center()
	press(at,0,true)
	press(at,0,false)
	await settle()

func option(id: String) -> Button:
	for item in game.ui.body.find_children("*","Button",true,false):
		if item.get_meta("choice","")==id:
			return item
	return null

func back() -> void:
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()

func run() -> void:
	root.size=Vector2i(1152,648)
	game = preload("res://campaign.tscn").instantiate()
	game.state.save_path = save_path
	root.add_child(game)
	game.ui.touch_mode = true
	game.ui.screen_dpi = 264 # 1152×648 画布下约 80 逻辑像素，覆盖原型标题和长菜单。
	game.open_menu("title")
	await settle()
	await tap(option("help"))
	verify(game.page=="help","滚动到旧标题下方的操作与生存")
	await back()
	verify(game.page=="title","系统返回键从操作页返回标题")
	await tap(option("modes"))
	verify(game.page=="modes","从其他值守选择独立模式")
	await tap(option("quick"))
	verify(game.page=="field" and not game.ui.vitals.visible,"快速值守进入收敛的探索界面")
	var pad: Control = game.ui.touch
	var left := pad.size*Vector2(.2,.7)
	var right := pad.size*Vector2(.7,.4)
	var initial_yaw: float = game.survivor.yaw.rotation.y
	press(left,0,true)
	press(right,1,true)
	drag(left,left+Vector2(34,0),0)
	drag(right,right+Vector2(39,0),1)
	verify(pad.motion.x>.5 and game.survivor.yaw.rotation.y!=initial_yaw,"两指同时移动和转视角")
	press(left,0,false)
	press(right,1,false)
	game.state.weapon = 6
	game.state.arms.append(6)
	game.state.bag[4] = 8
	game.set_weapon()
	var trigger: Vector2 = pad.button_position(1)
	press(trigger,2,true)
	for i in 47:
		await physics_frame
	press(trigger,2,false)
	verify(game.state.bag[4]<=6 and pad.attack_finger==-1 and game.ui.vitals.visible,"按住连发、松开停止并显示状态")
	var ammo: int = game.state.bag[4]
	for i in 35:
		await physics_frame
	verify(ammo==game.state.bag[4],"松开后弹药停止消耗")
	game.state.items = [0,"小瓶水","防雨外套"]
	game.state.events.pockets = [0,1]
	game.state.infection = 18
	game.refresh_hud()
	await settle()
	var first:Button=game.ui.pockets[0]
	var second:Button=game.ui.pockets[1]
	verify(first.visible and second.visible and first.text.contains("绷带") and second.text.contains("水"),"随身物品按实际顺序显示")
	var origin:=first.get_global_rect().get_center()
	press(origin,1,true)
	drag(origin,origin+Vector2(44,0),1)
	press(origin+Vector2(44,0),1,false)
	await settle()
	verify(game.page=="field" and pad.move_finger==-1 and pad.motion==Vector2.ZERO,"划出随身按钮取消且不抢摇杆")
	await tap(first)
	verify(game.page=="item" and game.quick_item and game.item_slot==0,"触摸第一个随身格进入物品页")
	await back()
	verify(game.page=="field","系统返回键从随身详情回到街区")
	press(left,0,true)
	drag(left,left+Vector2(34,0),0)
	var tap_pos:=second.get_global_rect().get_center()
	press(tap_pos,1,true)
	press(tap_pos,1,false)
	press(left+Vector2(34,0),0,false)
	await settle()
	verify(game.page=="item" and game.item_slot==1 and pad.move_finger==-1 and pad.motion==Vector2.ZERO,"移动中用第二指查看第二格并释放摇杆")
	await tap(option("use"))
	verify(game.page=="field" and game.state.infection==6 and game.state.events.pockets==[0] and not second.visible,"饮水后仅扣对应格，自动回到街区")
	var shortcut:=InputEventKey.new()
	shortcut.physical_keycode=KEY_1
	shortcut.pressed=true
	root.push_input(shortcut,true)
	await settle()
	verify(game.page=="item" and game.item_slot==0,"桌面数字键进入随身详情")
	await back()
	game.state.bleed=18.0
	game.refresh_hud()
	verify(not first.visible and not second.visible and game.ui.hint.text.contains("秒"),"倒地时隐藏快捷格、显示求救时限")
	game.state.bleed=0.0
	game.state.events.pockets.clear()
	game.state.items = range(12)
	game.refresh_hud()
	await tap(game.ui.inventory_button)
	await tap(option("pack"))
	var item := option("item/0")
	verify(item.size.y >= 80,"背包格保留卡片布局并扩大触摸高度")
	var start := item.get_global_rect().get_center()
	press(start,0,true)
	drag(start,start-Vector2(0,190),0)
	press(start-Vector2(0,190),0,false)
	await settle()
	verify(game.page=="pack" and game.ui.scroll.scroll_vertical>0,"滑动物品列表取消原按钮")
	var visible_item: Button
	for button in game.ui.body.find_children("*","Button",true,false):
		if not button.disabled and str(button.get_meta("choice","")).begins_with("item/") and game.ui.scroll.get_global_rect().encloses(button.get_global_rect()):
			visible_item = button
			break
	verify(visible_item!=null,"滚动后可见完整物品按钮")
	if visible_item!=null:
		await tap(visible_item)
		verify(game.page=="item","滚动后触摸选中物品")
		await back()
		verify(game.page=="pack","物品详情返回背包")
	await back()
	await back()
	verify(game.page=="field" and pad.motion==Vector2.ZERO,"退出两层菜单恢复街区并释放摇杆")
	var cache: Dictionary
	for point in game.district.points:
		if point.kind=="cache" and point.place==1:
			cache=point
			break
	game.survivor.position = cache.pos+Vector3(0,0,1.10)
	game.refresh_hud()
	verify(pad.interact_caption=="搜寻","容器附近出现搜寻动作")
	press(pad.button_position(0),0,true)
	press(pad.button_position(0),0,false)
	for i in 24:
		await physics_frame
	verify(game.ui.progress.visible and game.ui.progress.value>0,"搜寻显示实际进度")
	game.survivor.position = game.district.BASE
	for i in 12:
		await physics_frame
	verify(not game.ui.progress.is_visible_in_tree() and not game.state.opened.has(cache.id),"离开容器取消进度")
	game.checkpoint()
	game.open_menu("pause")
	await settle()
	await tap(option("title_save"))
	verify(game.page=="title" and game.has_save,"保存并回标题")
	await tap(option("continue"))
	verify(game.page=="field" and game.state.items.size()==12,"保存后经标题继续读取同一周目")
	game.started=false
	for suffix in ["",".tmp",".bak"]:
		if FileAccess.file_exists(save_path+suffix):
			DirAccess.remove_absolute(save_path+suffix)
	print("FIELD_INTERFACE_OK" if failures==0 else "FIELD_INTERFACE_FAILED")
	quit(0 if failures==0 else 1)
