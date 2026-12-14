extends "res://tests/city_run.gd"

var pages_seen:=0
var controls_seen:=0

func validate(id:String) -> void:
	if id=="field":return
	await frames(4)
	pages_seen+=1
	var area:=game.ui.safe.get_global_rect()
	var view:=game.ui.scroll.get_global_rect()
	if not area.grow(2).encloses(view):check(false,id+" 菜单在安全区外 "+str(view)+" / "+str(area))
	if game.ui.header.visible:
		var header:=game.ui.header.get_global_rect()
		if header.intersects(view) or not area.grow(2).encloses(header):check(false,id+" 标题遮挡或越界 "+str(header))
	for option in game.ui.body.find_children("*","Button",true,false):
		controls_seen+=1
		var rect:Rect2=option.get_global_rect()
		if rect.position.x<view.position.x-2 or rect.end.x>view.end.x+2 or rect.size.y<49:
			check(false,id+" 按钮越界或难以点按 "+option.text+" "+str(rect)+" / "+str(view))

func run() -> void:
	var sizes:=OS.get_cmdline_user_args()
	var dims:=PackedInt32Array([1152,648,32,6,24])
	for part in sizes:
		if part.begins_with("--surface="):
			var values:=part.trim_prefix("--surface=").split(",")
			if values.size()==5:
				for i in 5:dims[i]=values[i].to_int()
	root.size=Vector2i(dims[0],dims[1])
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	game.ui.safe.offset_left=dims[2]
	game.ui.safe.offset_right=-dims[2]
	game.ui.safe.offset_top=dims[3]
	game.ui.safe.offset_bottom=-dims[4]
	await frames(6)
	print("CANVAS ",root.get_visible_rect()," SAFE ",game.ui.safe.get_global_rect())
	await validate("title")
	await tap("modes")
	await validate("modes")
	await tap("life_help")
	await validate("life_help")
	game.go_back()
	await frames(4)
	game.city.requested=true
	game.start_run(true,5)
	await frames(4)
	if not check(await base(),"接班站位"):
		close_test()
		return
	await tap("claim")
	await validate("base")
	for target in ["repack","return_stock","channel","life/call","letters","plans","letters","city_back","base"]:
		if not await tap(target):
			close_test()
			return
		await validate(game.page)
	for day in 3:
		if not check(await finish_day(),"第 %d 晚可交班"%(day+1)):
			close_test()
			return
		await tap("settle" if day<2 else "outcome")
		await validate(game.page)
		await tap("dest/next" if day<2 else "dest/stay")
		if day<2:
			await tap("channel")
			await validate(game.page)
			await tap("letters")
			await validate(game.page)
			await tap("city_back")
			await tap("base")
		else:
			await validate("retell")
	await tap("title_save")
	await validate("title2")
	await tap("tapes")
	await validate("tapes")
	await tap("tape/0")
	await validate("same")
	await tap("relive")
	check(game.page=="field" and game.city.active(),"触控界面可返回同一街坊")
	print("CITY_LAYOUT ",pages_seen," views ",controls_seen," buttons")
	close_test()
