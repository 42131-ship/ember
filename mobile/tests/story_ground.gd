extends SceneTree
## 用剧情实际胶囊、相机探针和导入后的车轮、鞋底测接触。测试档与正式档隔离。

const Game = preload("res://game/story_game.gd")
const World = Game.World
var game: Game
var path := "user://ember_ground_test_%d_%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()]
var failed := false
var floors := PackedVector3Array()
var wheels := PackedVector3Array()
var biggest_step := 0.0
var closest_escort := INF
var closest_chair := INF
var crossed_bay := false
var crossed_inner := false
var rim_clear := true
var nurse_walked := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",label)
	else:
		print("PASS ",label)

func blocked(a: Vector3, b: Vector3) -> bool:
	return game.survivor.test_move(Transform3D(Basis.IDENTITY,a),b-a)

func hits_prop(start: Vector3, goal: Vector3, prop: MeshInstance3D) -> bool:
	var hit := KinematicCollision3D.new()
	if not game.survivor.test_move(Transform3D(Basis.IDENTITY,start),goal-start,hit): return false
	var body := hit.get_collider() as StaticBody3D
	return body and body.global_position.is_equal_approx(prop.global_position)

func enter(step: int, at: Vector3) -> void:
	game.step = step
	game.chapter_shown = Game.Story.chapter(step)
	game.survivor.position = at
	game.survivor.velocity = Vector3.ZERO
	game.survivor.show()
	game.heading(0)
	game.enter_step()
	game.update_hud()

func walk(limit: int, reverse_at_bay := false) -> bool:
	var reversing := 0
	var turn_start := Vector3.ZERO
	var turned_safely := true
	for i in limit:
		if game.actionable or game.page != "field": break
		var local := game.survivor.yaw.basis.inverse()*game.guide_direction
		if reverse_at_bay and reversing < 34 and (reversing > 0 or game.survivor.position.z < World.BAY_DOOR.z+.55):
			if reversing == 0: turn_start = game.world.chair.position
			local = game.survivor.yaw.basis.inverse()*Vector3.BACK
			reversing += 1
		game.ui.touch.motion = Vector2(local.x,local.z).normalized()*(.55 if reverse_at_bay else .98)
		var y := game.world.chair.position.y
		await physics_frame
		if game.step in [24,25]:
			var player := game.survivor.position
			var nurse := game.world.nurse.position
			var chair := game.world.chair
			if reversing > 0 and reversing <= 34:
				turned_safely = turned_safely and game.pushing and absf(chair.rotation.y)<.25
				if reversing == 34:
					turned_safely = turned_safely and chair.position.z > turn_start.z+.22
					reversing += 1
			closest_escort = minf(closest_escort,Vector2(player.x-nurse.x,player.z-nurse.z).length())
			closest_chair = minf(closest_chair,Vector2(player.x-chair.position.x,player.z-chair.position.z).length())
			if game.step != 25 or not game.pushing: continue
			nurse_walked = nurse_walked or game.world.nurse.moving
			biggest_step = maxf(biggest_step,absf(chair.position.y-y))
			if absf(chair.position.z-World.BAY_DOOR.z)<.05: crossed_bay = true
			if absf(chair.position.z-World.INNER_DOOR.z)<.05: crossed_inner = true
			for point in wheels:
				var wheel := chair.to_global(point)
				if absf(wheel.z-World.BAY_DOOR.z)<.09 and absf(wheel.x-World.BAY_DOOR.x)>.46: rim_clear = false
				if absf(wheel.z-World.INNER_DOOR.z)<.11 and absf(wheel.x-World.INNER_DOOR.x)>1.05: rim_clear = false
			if absf(nurse.z-World.BAY_DOOR.z)<.2 and absf(nurse.x-World.BAY_DOOR.x)>.20: rim_clear = false
			if absf(nurse.z-World.INNER_DOOR.z)<.2 and absf(nurse.x-World.INNER_DOOR.x)>.79: rim_clear = false
	game.ui.touch.motion = Vector2.ZERO
	if reverse_at_bay: check(reversing == 35 and turned_safely, "外门慢推时倒退 34 帧，椅子后移且没有翻转或脱手")
	if not game.actionable: print("STUCK ",game.step," ",game.survivor.position," goal=",World.SEATS[game.step]," direction=",game.guide_direction)
	return game.actionable and game.page == "field"

func breakfast() -> void:
	var panel: MeshInstance3D
	var counter: MeshInstance3D
	var legs: Array[MeshInstance3D] = []
	for item: MeshInstance3D in game.world.find_children("*","MeshInstance3D",true,false):
		if not item.mesh is BoxMesh or item.global_position.distance_to(Vector3(14.95,0,34.35))>1.6: continue
		if item.mesh.size.is_equal_approx(Vector3(.64,.88,.045)): panel = item
		if item.mesh.size.is_equal_approx(Vector3(.06,.18,.06)): legs.append(item)
		if item.mesh.size.is_equal_approx(Vector3(.62,.40,.56)): counter = item
	check(panel != null and legs.size() == 2 and counter != null, "找到菜单牌面、两脚与取餐台")
	if not panel or not counter: return
	for leg in legs:
		var relative := panel.global_transform.affine_inverse()*leg.global_transform
		var foot := leg.global_transform*leg.get_aabb()
		check(panel.get_aabb().intersects(relative*leg.get_aabb()) and absf(foot.position.y)<.001,"牌脚接地并接入牌面 %s" % relative.origin)
	check(game.world.counter_bags.position.distance_to(counter.position+Vector3.UP*.20)<.05,"纸袋仍在矮台面上")
	for item: MeshInstance3D in [panel,counter]:
		var p:=item.global_position
		p.y=.11
		var front := Vector3.LEFT*1.1 if item==panel else Vector3(-1.1,0,-.24)
		var rear := Vector3(.47,0,.13) if item==panel else Vector3.RIGHT*.78
		var side := Vector3.BACK*.67 if item==panel else Vector3(-.13,0,.67)
		for offset: Vector3 in [front,rear,Vector3.FORWARD*.67,side]:
			check(hits_prop(p+offset,p,item),"胶囊命中目标实体 %s → %s" % [p+offset,p])
		check(game.survivor.cast_distance(p-Vector3.RIGHT+Vector3.UP*1.1,Vector3.RIGHT*1.15)>1.14,"相机探针从上方通过 %s" % p)
	check(blocked(Vector3(14.18,.11,31.50),Vector3(15.28,.11,31.50)),"早餐车仍阻挡")
	var route: Array[Vector3] = [
		Vector3(15.39,.11,34.45),Vector3(15.39,.11,35.03),Vector3(14.57,.11,35.03),
		Vector3(14.57,.11,32.61),Vector3(16.39,.11,32.61),Vector3(16.39,.11,33.17),Vector3(14.57,.11,33.17)]
	for i in range(1,route.size()):
		var a:=route[i-1]
		var b:=route[i]
		check(not blocked(a,b) and not blocked(b,a),"双向擦边 %s ↔ %s" % [a,b])
	var nav:=game.world.district.navigation
	check(nav.get_id_path(Vector2i(14,33),Vector2i(17,33)).size()==4,"门心格可由街面直通店内")
	enter(0,World.START)
	check(await walk(320),"跟随路标抵达取餐站位")
	if game.actionable:
		game.interact()
		while game.page == "dialogue": game.choose("next_line")
		check(game.step==1 and not game.world.counter_bags.visible,"取粥并收起纸袋")
		check(await walk(640),"取餐后去门卫室")
	enter(7,World.SEATS[6])
	check(await walk(750),"从公交车返回早餐铺进店")

# 从可见网格取样，而非用生产代码里的高度函数验证自身。只保留近地的大三角形。
func collect_meshes() -> void:
	for item: MeshInstance3D in game.world.find_children("*","MeshInstance3D",true,false):
		if item.name in [&"oil_station",&"health_station",&"ThresholdRamp"]:
			var faces := item.global_transform*item.mesh.get_faces()
			for i in range(0,faces.size(),3):
				var a := faces[i]
				var b := faces[i+1]
				var c := faces[i+2]
				if a.y<.02 or a.y>.16 or absf((b-a).cross(c-a).y)<.5: continue
				floors.append_array([a,b,c])
		elif item.name == &"story_wheelchair":
			var local := game.world.chair.global_transform.affine_inverse()*item.global_transform
			for v in local*item.mesh.get_faces():
				if v.y < .02 and not wheels.has(v): wheels.append(v)
	check(not floors.is_empty() and not wheels.is_empty(),"读取导入后的地面与轮胎顶点")

func visible_floor(at: Vector3) -> float:
	var top := -INF
	var a := Vector3(at.x,.2,at.z)
	for i in range(0,floors.size(),3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(a,a-Vector3.UP*.24,floors[i],floors[i+1],floors[i+2])
		if hit != null: top = maxf(top,hit.y)
	return top

func wheel_error() -> float:
	var gaps: Array[float] = [INF,INF,INF,INF]
	for v in wheels:
		var p := game.world.chair.to_global(v)
		var wheel := int(v.x>0)+2*int(v.z<-.25)
		gaps[wheel] = minf(gaps[wheel],p.y-visible_floor(p))
	return maxf(absf(gaps.min()),absf(gaps.max()))

func sole_error() -> float:
	# 鞋底顶点为单骨骼全权重；按实际骨姿还原，不拿角色原点或静态 AABB 代替鞋底。
	var nurse := game.world.nurse
	var rig := nurse.skeleton
	var gaps: Array[float] = [INF,INF]
	for part in nurse.pieces:
		for i in part.mesh.get_surface_count():
			var arr := part.mesh.surface_get_arrays(i)
			var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for v in points.size():
				if points[v].y>.009: continue
				if arr[Mesh.ARRAY_WEIGHTS][v*4]<.999: return INF
				var bind: int = arr[Mesh.ARRAY_BONES][v*4]
				var bone := rig.find_bone(part.skin.get_bind_name(bind))
				if bone<0: bone = part.skin.get_bind_bone(bind)
				var p := rig.global_transform*rig.get_bone_global_pose(bone)*part.skin.get_bind_pose(bind)*points[v]
				var side := int(nurse.to_local(p).x>0)
				gaps[side] = minf(gaps[side],p.y-visible_floor(p))
	return maxf(absf(gaps[0]),absf(gaps[1]))

func poses() -> void:
	var world := game.world
	enter(17,World.CLINIC)
	check(sole_error()<.003,"卫生站两脚贴合地面")
	enter(24,World.BAY_INSIDE)
	# 外门碰撞层延迟切换，待物理空间更新再扫地面。
	for i in 2: await physics_frame
	for at: Vector3 in [World.CHAIR_OUTSIDE,World.BAY_DOOR,World.BAY_INSIDE,World.CHAIR_STOP]:
		world.set_chair(at,0)
		world.set_nurse(at + Vector3.BACK*World.GRIP,0)
		# 只扫场景层，排除刚放在测量点上的轮椅实体。
		var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.25,at-Vector3.UP*.25,1)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(ray)
		var physical: float = hit.position.y if not hit.is_empty() else -INF
		var expected := .06 if at==World.CHAIR_STOP else 0.0
		check(absf(physical-expected)<.002 and wheel_error()<.002 and sole_error()<.003,"四轮与双脚落地 z=%.2f，可见 %.3f / 物理 %.3f" % [at.z,visible_floor(at),physical])
	for yaw: float in [0.0,.4,PI]:
		var max_wheel := 0.0
		var max_sole := 0.0
		var jump := 0.0
		for i in 81:
			var t := i/80.0 if yaw!=PI else 1.0-i/80.0
			var before := world.chair.position.y
			world.set_chair(Vector3(.5+(.5-t)*sin(yaw),0,36.1-t*3.2),yaw)
			world.set_nurse(world.chair.position + Vector3.BACK.rotated(Vector3.UP,yaw)*.68,yaw)
			if i>0: jump = maxf(jump,absf(world.chair.position.y-before))
			max_wheel = maxf(max_wheel,wheel_error())
			if i%2==0:
				world.nurse.advance(0,1.0/30.0)
				max_sole = maxf(max_sole,sole_error())
		check(jump<.004 and max_wheel<.008 and max_sole<.012,"过门 yaw=%.2f：最大轮差 %.2f mm，脚差 %.2f mm，帧差 %.2f mm" % [yaw,max_wheel*1000,max_sole*1000,jump*1000])

func push_chair() -> void:
	# 旧预览可在门洞内隔着脚托触发第 25 步，载入时应先找回把手，椅子不要向人滑来。
	enter(25,World.BAY_DOOR)
	game.apply_checkpoint()
	game.restore_checkpoint()
	if game.page=="chapter": game.choose("chapter")
	for i in 12: await physics_frame
	check(game.step==25 and not game.pushing and game.world.chair.position.is_equal_approx(World.CHAIR_OUTSIDE),"旧门口检查点恢复后轮椅原地等候")
	var center := World.CHAIR_OUTSIDE
	check(blocked(center + Vector3.FORWARD*1.1,center) and blocked(center + Vector3.RIGHT,center),"玩家胶囊碰到脚托和车轮，不能直穿车身")
	check(not blocked(center + Vector3.FORWARD*1.1,center + Vector3(1,0,-1.1)),"门框与脚托之间能横向绕过")
	check(await walk(420) and game.survivor.position.z>World.CHAIR_OUTSIDE.z+.55,"旧档能绕到把手后重新扶车")
	if game.actionable: game.interact()
	check(game.pushing and game.step==25,"旧档从扶车继续，不跳过送人")
	enter(24,World.BAY_INSIDE)
	check(await walk(420) and game.survivor.position.z>World.CHAIR_OUTSIDE.z+.55,"从机修间到把手后才接手，隔着脚托不触发")
	if game.actionable: game.interact()
	check(game.step==25 and game.pushing,"接手后立即可推")
	check(await walk(980) and game.pushing and crossed_bay and crossed_inner,"接手后沿引导实际穿过外门与内门")
	check(rim_clear and nurse_walked,"轮胎和跟行的苏晚均通过门洞净宽")
	check(closest_escort>.55 and closest_chair>.61,"接手与推行全程最小水平间距：两人 %.3f m，人椅 %.3f m" % [closest_escort,closest_chair])
	enter(25,World.CHAIR_OUTSIDE+Vector3.BACK)
	game.apply_checkpoint()
	var initial:=game.world.chair.position
	for i in 12: await physics_frame
	var after:=game.world.chair.position
	check(after.z>initial.z and absf(after.y-initial.y)<.001 and wheel_error()<.002,"门外推动 12 帧 %s → %s" % [initial,after])
	game.survivor.position = after+Vector3.RIGHT*3
	for i in 3: await physics_frame
	check(not game.pushing and game.world.chair.position.is_equal_approx(after),"走远后轮椅停留在地面")
	var yaw := game.world.chair.rotation.y
	game.heading(yaw)
	game.survivor.position = after+Vector3.BACK.rotated(Vector3.UP,yaw)*.76
	if game.update_hud(): game.interact()
	check(game.pushing and game.step==25,"回到把手后重新扶住")
	game.pause()
	game.choose("retry")
	if game.page=="chapter": game.choose("chapter")
	check(game.pushing and game.world.chair.position.is_equal_approx(World.CHAIR_OUTSIDE) and wheel_error()<.002,"重试恢复室外椅位和接地点")
	check(await walk(1600,true) and game.pushing and rim_clear and biggest_step<.006,"实推通过两扇门，最大高度帧差 %.2f mm" % (biggest_step*1000))
	if game.pushing and game.actionable:
		game.interact()
		while game.page=="dialogue": game.choose("next_line")
		# 从走路混合回待机需要 .19 秒；抬起的脚不算站立接地误差。
		for i in 15: await physics_frame
		check(game.step==26 and game.world.chair.position.is_equal_approx(World.CHAIR_STOP) and wheel_error()<.002 and sole_error()<.003,"停椅后四轮和护士脚底贴合室内砖面，鞋底误差 %.2f mm" % (sole_error()*1000))

func run() -> void:
	game = Game.new()
	game.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	game.audio.muted=true
	for i in 4: await physics_frame
	await breakfast()
	collect_meshes()
	await poses()
	await push_chair()
	game.queue_free()
	await process_frame
	for suffix in ["",".bak",".tmp"]:
		var at:=ProjectSettings.globalize_path(path+suffix)
		if FileAccess.file_exists(at):DirAccess.remove_absolute(at)
	print("STORY_GROUND_FAILED" if failed else "STORY_GROUND_OK")
	quit(1 if failed else 0)
