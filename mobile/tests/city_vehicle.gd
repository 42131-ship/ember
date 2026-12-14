extends "res://tests/city_run.gd"

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	graphics=not args.is_empty() and DisplayServer.get_name()!="headless"
	if graphics:dest=args[0]
	root.size=Vector2i(1152,648)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(4)
	game.city.requested=true
	game.start_run(true,5)
	await frames(4)
	var street:=game.city.street
	var grid:=game.district.navigation
	var cell:=Vector2i(-13,32)
	if not check(await base(),"油站接班"):
		close_test()
		return
	await tap("claim")
	await tap("field")
	for dir in [-1,1]:
		check(grid.is_point_solid(cell) and street.parked_body.collision_layer==1,"实体停车与导航一致")
		var p:=Vector3(-13,0,35+dir*5)
		if not check(await walk(p),"从街角靠近修车铺"):
			close_test()
			return
		if not check(await approach("shop",Vector3(0,0,dir*1.1)),"贴近门边交谈"):
			close_test()
			return
		check(game.survivor.position.distance_to(street.props.cart.position)>1.36,"人物没有站进车斗")
		await tap("field")
		face(street.props.cart.position)
		await frames(9)
		await snap("parking"+str(dir))
		face(street.sites.shop)
		game.queue_action(&"interact")
		await frames(4)
		await tap("life/borrow")
		check(not grid.is_point_solid(cell) and street.parked_body.collision_layer==0,"车走后空出停车位")
		await tap("life/return")
		await tap("field")
		await frames(4)
		check(grid.is_point_solid(cell),"归还后恢复实体与占位")
	game.quick_start=true
	game.start_run(true,5)
	check(not grid.is_point_solid(cell) and street.parked_body.collision_layer==0,"旧模式不继承临时路障")
	close_test()
