extends SceneTree
## 只用进程独有的临时存档，覆盖旧格式、双档回退和重试。

const Game = preload("res://game/story_game.gd")
const Scene = preload("res://story.tscn")
var game: Game
var path := "user://ember_save_test_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var failed := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	if ok:
		print("PASS ", label)
	else:
		failed = true
		printerr("FAIL ", label)

func fixture(step: int) -> Dictionary:
	return {"step":step, "difficulty":1, "health":80, "position":Game.World.SEATS[step],
		"yaw":0.5, "pitch":-0.12, "mute":true, "close":true,
		"history":[{"place":"二〇二门口", "line":"杜姨｜我姓杜。"}]}

func write_slot(name: String, data: Dictionary, schema := 1) -> void:
	var file := ConfigFile.new()
	file.set_value("story", "schema", schema)
	file.set_value("story", "checkpoint", data)
	if file.save(name) != OK: check(false, "写入测试样本")

func read_slot(name: String) -> Dictionary:
	var file := ConfigFile.new()
	if file.load(name) != OK: return {}
	return file.get_value("story", "checkpoint", {})

func has_option(id: String) -> bool:
	for item in game.ui.body.get_children():
		if item.get_meta("choice", "") == id: return true
	return false

func start_scene() -> void:
	game = Scene.instantiate()
	game.save_path = path
	root.add_child(game)
	game.ui.touch_mode = true
	game.choose("story")

func run() -> void:
	var backup := path + ".bak"
	var missing := fixture(15)
	missing.erase("difficulty")
	write_slot(backup, fixture(14))
	write_slot(path, missing)
	start_scene()
	check(game.has_save and game.checkpoint_data.get("step") == 14, "缺难度主档跳过，选择完整的旧格式备份")
	check("备份" in game.ui.header.get_child(-1).text, "剧情菜单说明恢复来源")
	game.choose("continue")
	if game.page == "chapter": game.choose("chapter")
	check(game.page == "field" and game.step == 14 and game.health == 80 and game.audio.muted and game.survivor.close_view and game.history.size() == 1, "从备份回到原步骤，保留生命、偏好与对话")
	if game.page == "field":
		game.attack_delay = 0.0
		game.take_hit(500, 0)
		check(game.page == "fallen", "致命伤后显示重试")
		game.choose("retry")
		if game.page == "chapter": game.choose("chapter")
		check(game.page == "field" and game.health == 80 and game.survivor.position.is_equal_approx(Game.World.SEATS[14]) and game.enemies.size() == 1, "重试恢复落点，感染者未重复生成")
		game.step = 15
		game.apply_checkpoint()
		check(read_slot(path).get("step") == 15 and read_slot(backup) == fixture(14), "回退后第一次写入保留最后一份好备份")
		game.step = 16
		game.apply_checkpoint()
		check(read_slot(path).get("step") == 16 and read_slot(backup).get("step") == 15, "有效主档正常轮换")
		game.queue_free()
		await process_frame
		start_scene()
		check(game.checkpoint_data.get("step") == 16, "重建场景从磁盘读回新档")
	game.show_title()
	write_slot(backup, fixture(14))
	var turns := fixture(15)
	turns.yaw = 2.0 * TAU + .5
	write_slot(path, turns)
	game.load_checkpoint()
	game.choose("story")
	game.choose("continue")
	check(game.step == 15 and is_equal_approx(game.survivor.yaw.rotation.y, .5), "旧档多圈转头仍可恢复，方向等价")
	game.show_title()
	for field in fixture(15):
		var partial := fixture(15)
		partial.erase(field)
		write_slot(path, partial)
		game.load_checkpoint()
		check(game.checkpoint_data.get("step") == 14, "跳过缺字段：" + field)
	for bad in [{"step":-1},{"step":28},{"step":"15"},{"difficulty":3},{"health":0},{"health":101},
		{"position":Vector3(1e6,0,0)},{"position":Vector3(0,INF,0)},{"yaw":NAN},{"pitch":5.0},
		{"history":[1]},{"history":[{"line":3,"place":"店"}]},{"mute":1},{"close":"false"}]:
		var data := fixture(15)
		data.merge(bad, true)
		write_slot(path, data)
		game.load_checkpoint()
		check(is_same(game.checkpoint_data.get("step"), 14), "跳过非法值：" + str(bad))
	write_slot(path, fixture(15), 2)
	game.load_checkpoint()
	check(game.checkpoint_data.get("step") == 14, "不把未知版本按旧格式读取")
	write_slot(path + ".tmp", fixture(15))
	var truncated := FileAccess.open(path, FileAccess.WRITE)
	truncated.store_string("[story]\nschema=1\n")
	truncated.close()
	game.load_checkpoint()
	check(game.checkpoint_data.get("step") == 14, "写入中断时优先已提交的备份，不用临时档")
	write_slot(backup, missing)
	game.load_checkpoint()
	game.choose("story")
	check(not game.has_save and game.checkpoint_data.is_empty() and not has_option("continue") and has_option("new"), "双坏档清除旧内存状态，允许新开")
	check("存档" in game.ui.header.get_child(-1).text, "双坏档显示说明")
	game.choose("new")
	game.choose("standard")
	check(read_slot(path).get("step") == 0, "新开后能保存")
	game.save_path = path + "/not_a_directory.cfg"
	game.step = 1
	game.apply_checkpoint()
	game.pause()
	check("保存" in game.ui.header.get_child(-1).text and read_slot(path).get("step") == 0, "写入失败时暂停页提示，磁盘好档不变")
	game.choose("retry")
	check(game.step == 1 and game.page == "chapter", "写入失败仍可用本次会话的检查点重试")
	game.save_path = path
	game.apply_checkpoint()
	check(not game.save_pending and game.save_notice.is_empty() and read_slot(path).get("step") == 1 and read_slot(backup).get("step") == 0, "恢复可写后保存成功，清除失败提示并保留上个检查点")
	game.queue_free()
	await process_frame
	for suffix in ["", ".bak", ".tmp"]:
		var test_file: String = path + suffix
		if FileAccess.file_exists(test_file): DirAccess.remove_absolute(ProjectSettings.globalize_path(test_file))
	print("STORY_SAVE_FAILED" if failed else "STORY_SAVE_OK")
	quit(1 if failed else 0)
