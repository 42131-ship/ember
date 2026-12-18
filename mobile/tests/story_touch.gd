extends SceneTree
## 不用 ensure_control_visible 代替手势：在实际菜单上按下、滑动、松开，再点末项。

const Game = preload("res://game/story_game.gd")
var game: Game
var path := "user://ember_touch_test_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var failed := false
var choices: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	for i in 4: await process_frame

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failed = true
		printerr("FAIL ", label)

func touch(point: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 2
	event.position = point
	event.pressed = down
	root.push_input(event, true)

func drag(start: Vector2, end: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 2
	event.position = end
	event.relative = end - start
	root.push_input(event, true)

func option(id: String) -> Button:
	for child in game.ui.body.get_children():
		if child.get_meta("choice", "") == id: return child
	return null

func tap(id: String) -> void:
	var button := option(id)
	if button == null or not game.ui.scroll.get_global_rect().grow(.01).encloses(button.get_global_rect()):
		check(false, game.page + " 选项未完整显示：" + id)
		return
	# 点下沿而非中心，证明放大后的部分也能响应。
	var rect := button.get_global_rect()
	var point := Vector2(rect.get_center().x, rect.end.y - 3)
	touch(point, true)
	touch(point, false)
	await settle()

func check_menu(all_visible := true) -> void:
	var ui := game.ui
	var safe := ui.safe.get_global_rect().grow(1)
	var view := ui.scroll.get_global_rect()
	var head := ui.header.get_global_rect()
	var ok := safe.encloses(head) and safe.encloses(view) and not head.intersects(view)
	for child in ui.header.get_children():
		if child is Label:
			ok = ok and child.get_visible_line_count() == child.get_line_count()
	var last := view.position.y
	var height := INF
	for child in ui.body.get_children():
		if child is not Button: continue
		var rect: Rect2 = child.get_global_rect()
		ok = ok and rect.position.y >= last - .01 and rect.position.x >= view.position.x and rect.end.x <= view.end.x + .01
		last = rect.end.y
		height = minf(height, minf(rect.size.x, rect.size.y))
	var scale := minf(root.size.x / 1152.0, root.size.y / 648.0)
	var dp := height * scale * 160.0 / ui.screen_dpi
	check(ok and (not all_visible or last <= view.end.y + .01), game.page + " 安全区内排列，标题和选项互不遮挡")
	check(dp >= 48 and dp < 49, "%s 按钮最短边 %.0f px / %.2f dp" % [game.page, height, dp])

func check_swipe() -> void:
	var ui := game.ui
	var button := option("view")
	if button == null or option("title") == null:
		check(false, "缺少用于测试滑动的暂停选项")
		return
	var at := button.get_global_rect().get_center()
	var end := at - Vector2(0, maxf(24, ceilf(ui.body.size.y - ui.scroll.size.y)))
	check(not ui.scroll.get_global_rect().encloses(option("title").get_global_rect()), "暂停末项需要上滑")
	choices.clear()
	touch(at, true)
	drag(at, at.lerp(end, .5))
	await settle()
	drag(at.lerp(end, .5), end)
	await settle()
	var offset := ui.scroll.scroll_vertical
	check(offset > 0 and button.get_global_rect().has_point(end), "两段滑动滚动 %d px，松手点仍在原按钮内" % offset)
	touch(end, false)
	await settle()
	check(choices.is_empty() and game.page == "pause" and ui.scroll.scroll_vertical == offset, "松手不误触，滚动位置保留")
	await tap("title")
	check(game.page == "title" and choices == ["title"], "点击暂停末项只返回标题一次")

func back() -> void:
	game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()

func check_surface(size: Vector2i, dpi: int, expect_scroll: bool, notch := false) -> void:
	var ui := game.ui
	root.size = size
	ui.screen_dpi = dpi
	ui.safe.offset_left = 48 if notch else 0
	ui.safe.offset_right = -16 if notch else 0
	ui.safe.offset_bottom = -24 if notch else 0
	game.show_title()
	await settle()
	print("WINDOW ", root.size, " dpi=", dpi, " safe=", ui.safe.get_global_rect())
	check_menu()
	if notch:
		root.size = Vector2i(1920, 1080)
		await settle()
		check(option("story").size.y == 94, "窗口变化后，当前标题按钮随画布比例增大")
		root.size = size
		await settle()
		check(option("story").size.y == 79, "恢复长屏时，按钮回到对应高度")
	check(ui.body.get_child_count() == 3 and option("endless") != null and not option("endless").disabled, "标题三项，无尽可触控")
	await tap("endless")
	check(game.page == "endless" and option("endless_new") != null and option("endless_resume") == null, "独立空档只显示新局和返回")
	check_menu()
	await tap("title")
	check(game.page == "title" and not FileAccess.file_exists(game.endless_path), "看过开局介绍后可返回，不自动建档")
	await tap("story")
	await tap("new")
	if game.page == "confirm": await tap("difficulty")
	check_menu()
	await tap("standard")
	check_menu()
	await tap("chapter")
	if game.page != "field":
		check(false, "标准难度从章节页进入现场")
		return
	await back()
	check(game.page == "pause", "系统返回键暂停现场")
	check_menu(not expect_scroll)
	if expect_scroll:
		await check_swipe()
	else:
		await back()
		check(game.page == "field", "系统返回键从暂停回现场")
		await back()
		await tap("title")
		check(game.page == "title", "大屏可直接点暂停末项")
	var longest := ""
	for step in Game.Story.STEPS:
		for line: String in step[4]:
			if line.split("｜")[-1].length() > longest.split("｜")[-1].length():
				longest = line
	game.read_lines([longest])
	await settle()
	check_menu()
	check(ui.header.get_child(-1).text == longest.split("｜")[-1], "完整显示最长对白正文")
	await back()
	check(game.page == "dialogue", "系统返回键不跳过最长对白")

func check_desktop() -> void:
	game.ui.touch_mode = false
	game.show_title()
	await settle()
	check(option("story").has_focus() and option("story").size.y == 50, "键鼠模式保持原按钮高度和默认焦点")
	for down in [true, false]:
		var key := InputEventKey.new()
		key.keycode = KEY_ENTER
		key.pressed = down
		root.push_input(key, true)
	await settle()
	check(game.page == "story", "回车打开剧情菜单")
	if game.page != "story": return
	var point := option("title").get_global_rect().get_center()
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.position = point
		mouse.pressed = down
		root.push_input(mouse, true)
	await settle()
	check(game.page == "title", "鼠标返回标题")

func run() -> void:
	game = preload("res://story.tscn").instantiate()
	game.save_path = path
	game.endless_path = path+".endless"
	root.add_child(game)
	game.ui.touch_mode = true
	game.ui.choice.connect(func(id: String): choices.append(id))
	await check_surface(Vector2i(1920, 1080), 520, true)
	await check_surface(Vector2i(2772, 1280), 520, true, true)
	await check_surface(Vector2i(1600, 1200), 240, false)
	await check_desktop()
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		var file: String = path + suffix
		if FileAccess.file_exists(file): DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("STORY_TOUCH_FAILED" if failed else "STORY_TOUCH_OK")
	quit(1 if failed else 0)
