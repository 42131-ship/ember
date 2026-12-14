extends SceneTree
## 美术验收截图：不写入正式存档。
## 用法（需要图形窗口）：
##   godot --path mobile --script res://tests/beauty.gd -- --out=<目录> [--only=name1,name2]
## 预设覆盖：标题、老城早点（越肩/远景）、城南油站（黄昏/前场）、百货后仓、城市俯瞰。

const Story = preload("res://game/story_script.gd")
const World = preload("res://game/story_world.gd")
var game
var outdir := ""
var only: PackedStringArray = []

func _initialize() -> void:
	call_deferred("run")

func frames(count: int) -> void:
	for i in count:
		await process_frame

func physics(count: int) -> void:
	for i in count:
		await physics_frame

func shot(name: String) -> void:
	await frames(3)
	await physics(4)
	RenderingServer.force_draw()
	var image := root.get_texture().get_image()
	var path := outdir.path_join(name + ".jpg")
	var err := image.save_jpg(path, .94)
	print("BEAUTY ", name, " ", "ok" if err == OK else "FAIL", " ", image.get_width(), "x", image.get_height())

func free_cam(pos: Vector3, target: Vector3, fov: float) -> void:
	var cam := Camera3D.new()
	cam.fov = fov
	add_root_child(cam)
	cam.position = pos
	cam.look_at(target)
	cam.current = true

func add_root_child(node: Node) -> void:
	root.add_child(node)

func enter_step(step: int, chapter_override := -1, time_override := -1.0, hide_ui := false, hide_player := false) -> void:
	game.step = step
	game.difficulty = 1
	game.health = 100
	game.history.clear()
	game.chapter_shown = Story.chapter(step)
	game.survivor.position = World.START
	game.survivor.show()
	game.survivor.camera.make_current()
	game.enter_step()
	game.clear_enemies()
	game.survivor.set_physics_process(false)
	game.ui.visible = not hide_ui
	game.survivor.visible = not hide_player
	if chapter_override >= 0:
		game.refresh_weather(chapter_override)
	if time_override >= 0.0:
		game.world.district.set_time(time_override)
	await frames(6)

func place_player(pos: Vector3, yaw: float, pitch := -.115) -> void:
	game.survivor.position = pos
	game.survivor.velocity = Vector3.ZERO
	game.heading(yaw)
	game.survivor.pitch.rotation.x = pitch

func preset(p: Dictionary) -> void:
	var step: int = p.get("step", 0)
	await enter_step(step, p.get("chapter", -1), p.get("time", -1.0), p.get("hide_ui", true), p.get("hide_player", true))
	if p.get("player", false):
		game.survivor.visible = true
		place_player(p.get("pos", World.START), p.get("yaw", 0.0), p.get("pitch", -.115))
		if p.has("time"):
			game.refresh_weather(Story.chapter(step))
		await frames(4)
	if p.has("cam"):
		game.page = "shot"
		game.playing = false
		game.cover.position = Vector3(p["cam"].x, p["cam"].y, p["cam"].z)
		var look_chapter: int = p.get("chapter", -1)
		game.refresh_weather(look_chapter if look_chapter >= 0 else Story.chapter(step))
		if p.has("time"):
			game.world.district.set_time(p["time"])
		free_cam(p["cam"], p["target"], p.get("fov", 55.0))
		await frames(6)
	await shot(p["name"])

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			outdir = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
		else:
			outdir = arg
	if outdir.is_empty() or DisplayServer.get_name() == "headless":
		printerr("需要图形窗口并指定输出目录：-- --out=<dir>")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(outdir)
	root.size = Vector2i(1600, 900)
	game = preload("res://story.tscn").instantiate()
	game.save_path = "user://ember_beauty_%d.cfg" % Time.get_ticks_usec()
	root.add_child(game)
	await frames(8)

	# 标题
	game.show_title()
	await frames(8)
	await shot("beauty_title")

	var P := [
		{"name": "beauty_breakfast_player", "step": 0, "hide_ui": false, "hide_player": false, "player": true,
			"pos": World.START, "yaw": atan2(-(World.SEATS[0].x - World.START.x), -(World.SEATS[0].z - World.START.z))},
		{"name": "beauty_breakfast_wide", "step": 0, "hide_ui": true, "hide_player": true,
			"cam": Vector3(10.6, 1.9, 38.0), "target": Vector3(16.4, 2.3, 33.4), "fov": 58.0},
		{"name": "beauty_breakfast_dusk", "step": 0, "hide_ui": true, "hide_player": true, "time": 0.62,
			"cam": Vector3(10.6, 1.9, 38.0), "target": Vector3(16.4, 2.3, 33.4), "fov": 58.0},
		{"name": "beauty_gas_dusk", "step": 22, "hide_ui": true, "hide_player": true, "time": 0.62,
			"cam": Vector3(3.6, 2.0, 50.6), "target": Vector3(-1.4, 2.5, 36.4), "fov": 55.0},
		{"name": "beauty_gas_front", "step": 22, "hide_ui": true, "hide_player": true, "time": 0.50,
			"cam": Vector3(6.5, 2.2, 53.5), "target": Vector3(-2.5, 2.8, 37.5), "fov": 50.0},
		{"name": "beauty_market_player", "step": 14, "hide_ui": true, "hide_player": false, "player": true,
			"pos": Vector3(-16.0, .08, 17.5), "yaw": 0.0, "pitch": -.03},
		{"name": "beauty_city_aerial", "step": 0, "hide_ui": true, "hide_player": true, "time": 0.62,
			"cam": Vector3(34.0, 26.0, 76.0), "target": Vector3(0.0, 3.0, 5.0), "fov": 52.0},
	]
	for p in P:
		if not only.is_empty() and not only.has(p["name"]):
			continue
		await preset(p)

	for suffix in ["", ".bak", ".tmp"]:
		var at := ProjectSettings.globalize_path(game.save_path + suffix)
		if FileAccess.file_exists(at):
			DirAccess.remove_absolute(at)
	game.queue_free()
	await process_frame
	print("BEAUTY_OK")
	quit(0)
