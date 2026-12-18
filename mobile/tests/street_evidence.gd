extends SceneTree
## --headless --path mobile --script res://tests/street_evidence.gd
## 图形窗口另加 -- --out=<目录>；图像不作为无头通过的条件。

const Game = preload("res://game/story_game.gd")
const World = Game.World
var game: Game
var world: World
var clues: World.Evidence
var path := "user://ember_evidence_%d_%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
var failed := false
var out := ""
var visuals: Array[MeshInstance3D] = []
var roads: Array[AABB] = []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",label)
	else:
		print("PASS ",label)

func collect_pavement(node: Node) -> void:
	# 无头后端对 MultiMesh 恒返单位变换；在合批前收集街道实际变换。
	if node is MeshInstance3D and node.get_parent()==world.district and node.mesh is BoxMesh:
		if node.mesh==world.district.box_meshes.get("#485151"):
			roads.append(node.global_transform*node.get_aabb())

func load_game() -> void:
	game = Game.new()
	game.save_path = path
	world = game.world
	roads.clear()
	node_added.connect(collect_pavement)
	root.add_child(game)
	node_added.disconnect(collect_pavement)
	game.ui.touch_mode = true
	game.audio.muted = true
	clues = world.evidence
	for i in 3: await physics_frame
	visuals.assign(world.find_children("*","MeshInstance3D",true,false))
	var triangles := 0
	var parts := 0
	var compact := true
	for part in visuals:
		if part.material_override != clues.paint and part.material_override != clues.glint: continue
		triangles += part.mesh.get_faces().size()/3
		parts += 1
		compact = compact and part.mesh.get_surface_count()==1 and part.visibility_range_end<=13.0 and not part.cast_shadow
	check(compact and parts>0 and parts<=18 and triangles<6500,"%d 个单面批次、%d 三角形，13m 内显示且不投影" % [parts,triangles])

func enter(step: int) -> void:
	game.step = step
	game.chapter_shown = Game.Story.chapter(step)
	game.survivor.position = World.SEATS[step]
	game.survivor.velocity = Vector3.ZERO
	game.enter_step()
	game.survivor.set_physics_process(false)
	game.survivor.hide()
	for enemy in game.enemies: enemy.set_physics_process(false)
	game.ui.hide()
	game.page = "shot"
	world.district.update_visibility(game.survivor.position,true)
	await physics_frame

# 不拿碰撞体代替可见网格。门窗和门禁栏杆即使有整块防穿碰撞，缝隙里仍看得见人。
func hit_mesh(item: MeshInstance3D, a: Vector3, b: Vector3) -> Vector3:
	var local := item.global_transform.affine_inverse()
	var start := local*a
	var end := local*b
	if item.get_aabb().intersects_segment(start,end) == null: return Vector3.INF
	var mesh := item.mesh.generate_triangle_mesh()
	if not mesh: return Vector3.INF
	var hit := mesh.intersect_segment(start,end)
	return Vector3.INF if hit.is_empty() else item.to_global(hit.position)

func in_sight(item: MeshInstance3D, probe: Vector3, label: String) -> void:
	var cam := root.get_camera_3d()
	var eye := cam.global_position
	var focus := item.to_global(probe)
	var hit := hit_mesh(item,eye,focus+eye.direction_to(focus)*.07)
	var visible := item.is_visible_in_tree() and hit.is_finite() and cam.is_position_in_frustum(hit)
	if visible:
		var end := hit.move_toward(eye,.003)
		for other in visuals:
			if other==item or not other.mesh or other.skin or not other.is_visible_in_tree(): continue
			if hit_mesh(other,eye,end).is_finite():
				print("遮挡 ",item.name," 由 ",other.get_path()," 镜头 ",eye," 到 ",hit)
				visible = false
				break
	check(visible,"实景机位 · "+label+" "+str(hit))

func ground(item: MeshInstance3D, floor_name: StringName) -> void:
	var samples := 0
	var gap := 0.0
	var vertices := item.global_transform*item.mesh.get_faces()
	var bottom := (item.global_transform*item.get_aabb()).position.y
	for floor_mesh in visuals:
		if floor_mesh.name != floor_name or not floor_mesh.is_visible_in_tree(): continue
		if not (floor_mesh.global_transform * floor_mesh.get_aabb()).grow(.1).intersects(item.global_transform * item.get_aabb()): continue
		for p in vertices:
			if p.y > bottom+.0002: continue
			var point := hit_mesh(floor_mesh,p+Vector3.UP*.07,p-Vector3.UP*.07)
			gap = maxf(gap,absf(point.y-p.y))
			samples += 1
	check(samples>0 and gap<.0031,"%s 贴合 %s；最大误差 %.2f mm" % [item.name,floor_name,gap*1000])

func lane(a: Vector3, b: Vector3, label: String) -> void:
	var body := game.survivor
	var clear := not body.test_move(Transform3D(Basis.IDENTITY,a),b-a) and not body.test_move(Transform3D(Basis.IDENTITY,b),a-b)
	check(clear and world.district.clear_line(a,b),label+" · 双向胶囊和视线通过")

func shot(id: String) -> void:
	if out.is_empty(): return
	for i in 3: await process_frame
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	check(image!=null and not image.is_empty() and image.save_jpg(out.path_join(id+".jpg"),.95)==OK,"写出 "+id)

func scenes() -> void:
	await enter(0)
	game.insert.frame(0)
	var first := world.counter_bags.get_node("Order202") as MeshInstance3D
	in_sight(first,Vector3.ZERO,"早餐取餐签")
	check(not clues.spill.visible and not clues.pass_case.visible and not clues.crack.visible,"开局还没出事")
	await shot("01_counter")
	await enter(3)
	game.insert.frame(3)
	var delivered := world.delivery.get_node("Order202") as MeshInstance3D
	check(not first.is_visible_in_tree() and not delivered.is_visible_in_tree(),"纸签随纸袋离开矮台，未送达不先摆凳子")
	in_sight(clues.get_node("Room202"),Vector3.ZERO,"门牌")
	in_sight(clues.get_node("PharmacyBag"),Vector3.ZERO,"把手上的药房纸袋")
	lane(Vector3(14.9,3.61,18.07),World.SEATS[3],"楼梯到二〇二")
	await enter(4)
	game.insert.frame(3)
	in_sight(delivered,Vector3.ZERO,"小凳上的签")
	await shot("01_door")
	await enter(6)
	game.insert.frame(6)
	check(not clues.spill.visible and not world.bike.visible,"玻璃先响，车还没倒")
	in_sight(clues.crack,Vector3(.114,.255,.017),"碎玻璃")
	var before := clues.crack.global_position
	await shot("02_window")
	await enter(7)
	game.insert.frame(6,true)
	check(world.bike.visible and absf(before.z-clues.crack.global_position.z-.47)<.002,"车门开时碎窗与门一起移位")
	in_sight(clues.spill,Vector3(-.08,.1,0),"翻粥")
	var base := clues.spill.global_transform*clues.spill.get_aabb()
	var on_road := false
	for road in roads:
		if road.grow(.002).has_point(base.position) and absf(road.end.y-base.position.y)<.002: on_road = true
	check(on_road,"杯沿落在合批前的沥青路面而非物理零面")
	lane(Vector3(-7.26,.09,25.38),Vector3(-7.26,.09,27.68),"公交车门前")
	await shot("02_spill")
	await enter(14)
	game.insert.frame(14)
	var rack := clues.get_node("PickedClean") as MeshInstance3D
	in_sight(rack,Vector3(-.22,.438,0),"被搬空的水架")
	ground(rack,&"room_drawer")
	ground(clues.tracks,&"department_store")
	in_sight(clues.tracks,Vector3(-4.45,.003,1.463),"从卸货口转进来的两道轮印")
	await shot("03_tracks")
	await enter(15)
	game.insert.frame(15)
	ground(clues.basket,&"department_store")
	in_sight(clues.basket,Vector3(-.134,.393,.158),"罐头旁侧翻的筐")
	lane(Vector3(-15.18,.12,13.39),Vector3(-20.64,.12,13.39),"水架至柜底")
	check(world.can.visible,"拿走前还有罐头")
	await shot("03_crate")
	await enter(16)
	game.insert.frame(16)
	check(not world.can.visible and not clues.registration.visible and not world.nurse.visible,"罐头已取，尚未留字和见护士")
	await shot("04_notice")
	await enter(17)
	game.insert.frame(16,true)
	in_sight(clues.registration,Vector3.ZERO,"玻璃门上新增门牌")
	check(world.nurse.visible and not clues.boots.visible and not clues.pass_case.visible,"护士出现，东门物件仍在后一步")
	await shot("04_note")
	game.cover.position = Vector3(16.17,1.57,-2.86)
	game.cover.look_at(Vector3(15.78,1.54,-4.71))
	game.cover.make_current()
	await shot("04_clinic")
	await enter(18)
	game.insert.frame(18)
	for i in 8:
		world.guard.advance(0,.09)
		await process_frame
	check(clues.pass_case.global_position.distance_to(world.guard.hand_transform().origin)<.002,"蓝皮套跟随邱叔待机的手腕")
	in_sight(clues.pass_case,Vector3(.063,-.197,.14),"栏杆后蓝皮套")
	in_sight(clues.boots,Vector3(.184,.22,.073),"门前小雨靴")
	ground(clues.boots,&"walkup")
	lane(Vector3(24.39,.12,18.36),Vector3(25.34,.12,18.36),"门前可横向折返")
	await shot("04_gate")
	await enter(19)
	check(not clues.pass_case.is_visible_in_tree() and clues.boots.visible,"折返后只剩雨靴，腕套不悬空")
	await enter(22)
	game.insert.frame(22)
	var battery := clues.get_node("CarBattery") as MeshInstance3D
	ground(battery,&"oil_station")
	in_sight(battery,Vector3(.232,.18,0),"桌下的旧电瓶")
	in_sight(clues.pilot,Vector3.ZERO,"亮起的台盘刻度")
	check(not clues.duplicate_ticket.visible,"第一次开机尚未回电")
	lane(Vector3(-.58,.13,32.44),Vector3(-2.53,.13,31.42),"营业室通道")
	await shot("05_battery")
	await enter(26)
	game.insert.frame(26)
	in_sight(clues.duplicate_ticket,Vector3.ZERO,"回电时桌边的二〇二副联")
	await shot("05_radio")

func recover() -> void:
	await enter(18)
	game.apply_checkpoint()
	game.begin_field()
	game.attack_delay = 0.0
	game.take_hit(300,0)
	check(game.page=="fallen","东门死亡进入重试")
	game.choose("retry")
	check(game.step==18 and clues.pass_case.is_visible_in_tree() and not clues.pilot.visible,"重试恢复腕套，无后续电台")
	game.choose("title")
	check(not clues.crack.visible and not clues.basket.visible and not clues.registration.visible and not clues.boots.visible,"回封面复位后续现场")
	game.queue_free()
	await process_frame
	await load_game()
	game.choose("story")
	game.choose("continue")
	check(game.step==18 and clues.pass_case.is_visible_in_tree() and world.find_children("BluePass","MeshInstance3D",true,false).size()==1,"独立存档重建场景，腕套没有叠加")
	game.choose("title")
	game.start_story()
	check(game.step==0 and world.counter_bags.is_visible_in_tree() and not clues.spill.visible and not clues.pass_case.visible,"重新开始只还原清晨")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	if not out.is_empty() and (DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(out)!=OK):
		printerr("--out 需要图形窗口和有效路径")
		quit(1)
		return
	root.size = Vector2i(1600,900)
	await load_game()
	await scenes()
	await recover()
	game.queue_free()
	await process_frame
	for suffix in ["",".bak",".tmp"]:
		var at := ProjectSettings.globalize_path(path+suffix)
		if FileAccess.file_exists(at): DirAccess.remove_absolute(at)
	print("STREET_EVIDENCE_FAILED" if failed else "STREET_EVIDENCE_OK")
	quit(1 if failed else 0)
