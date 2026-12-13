extends "res://tests/campaign_run.gd"

func run() -> void:
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	await frames(3)
	game.start_run(true,314159)
	await frames(3)
	game.open_menu("pause")
	var q=game.district.quarter
	var all_points:={}
	var closets:=[]
	var reachable:={}
	var district=game.district
	var map: AStarGrid2D=district.navigation
	var home:Vector2i=district.walkable_cell(District.BASE)
	# 先对静态场景逐点查找。门的动画另测，二层从楼梯口验收。
	for p in district.points:
		if p.kind not in ["cache","record","copy","stairs","home","base","dispatch","event","door","chime","memory"]:
			continue
		if p.kind=="cache":
			closets.append(p.id)
		if p.get("disabled",false):
			p.disabled=false
		if p.kind in ["record","copy"]:
			game.state.watch=p.shift
		var pt:Vector3=p.pos
		var label:String=p.kind+"/"+p.id
		var cell:=Vector2i(roundi(pt.x),roundi(pt.z))
		var on_floor:=pt.y>2
		var exception:bool=p.get("room","")=="S8"
		for dx in range(-2,3):
			for dz in range(-2,3):
				var test:=cell+Vector2i(dx,dz)
				var here:=Vector3(test.x,pt.y+.04,test.y)
				if here.distance_to(pt)>1.71:
					continue
				if not on_floor and not exception:
					if map.is_point_solid(test):
						continue
					if not reachable.has(test):
						reachable[test]=map.get_id_path(home,test).size()>0
					if not reachable[test]:
						continue
				if not standing_space(here):
					continue
				game.survivor.position=here
				game.survivor.yaw.rotation.y=atan2(here.x-pt.x,here.z-pt.z)
				var result:=game.nearest_spot()
				if not result.is_empty() and result.kind==p.kind and result.id==p.id:
					all_points[label]=here
					break
			if all_points.has(label):
				break
		if not all_points.has(label):
			check(false,"无法接近 "+label+" "+str(pt))
	var stories:=0
	for label in all_points:
		if str(label).begins_with("memory/"):
			stories+=1
	check(stories==10,"十处街坊遗物可以翻查")
	print("可交互位置 ",all_points.size()," 搜点 ",closets.size())
	check(closets.size()==75,"75 个独立搜点")
	var tested:=0
	var failed_seed:=0
	for seed_id in 100:
		var world:=State.new()
		world.begin(seed_id*3911+11)
		q.arrange(world)
		var valid:=true
		for p in district.points:
			if p.kind=="cache" and p.disabled:
				continue
			if p.kind in ["record","copy","cache"]:
				var label:String=p.kind+"/"+p.id
				if not all_points.has(label):
					valid=false
				elif p.kind=="cache":
					var drop:String=world.events.supplies_v2[p.id]
					if not drop.is_empty() and not State.Scavenge.Data.GROUPS[p.group].pool.has(drop):
						valid=false
				else:
					game.state.watch=p.shift
					var here:Vector3=all_points[label]
					game.survivor.position=here
					game.survivor.yaw.rotation.y=atan2(here.x-p.pos.x,here.z-p.pos.z)
					if game.nearest_spot().get("id","")!=p.id:
						valid=false
				tested+=1
		if not valid:
			failed_seed+=1
	check(failed_seed==0,"100 周目约束通过 %d 处，异常周目 %d"%[tested,failed_seed])
	game.start_run(true,3002)
	game.state.watch=1
	game.state.home_owned=true
	var portal:Vector3=District.CENTERS[2]+District.Quarter.FLOOR_PORTAL
	if check(await walk(portal),"从油站实走至楼梯"):
		game.survivor.yaw.rotation.y=0
		game.queue_action(&"interact")
		await frames(24)
		check(game.survivor.position.y>3.4 and game.survivor.is_on_floor(),"上楼并站稳")
		game.checkpoint()
		game.start_run(false)
		await frames(12)
		check(game.survivor.position.y>3.4 and game.buddy.position.y<2,"续档不把同伴带到二层")
		game.queue_action(&"interact")
		await frames(20)
		check(game.survivor.position.y<1,"回到一楼")
	close_test()

func standing_space(at:Vector3) -> bool:
	var shape:=CapsuleShape3D.new()
	shape.radius=.28
	shape.height=1.68
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=shape
	q.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.91)
	q.collision_mask=1
	return game.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
