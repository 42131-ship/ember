extends SceneTree
## 从标题实际进入独立无尽，保存后回剧情标题，再从「继续值守」返回同一街区。
var failed := false
var stem := "user://ember_endless_entry_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	if ok:
		print("PASS ", label)
	else:
		failed = true
		printerr("FAIL ", label)
	return ok

func find_story() -> Node:
	for child in root.get_children():
		if child.has_method("show_endless") and not child.is_queued_for_deletion():
			return child
	return null

func find_district() -> Node:
	for child in root.get_children():
		if child.has_method("checkpoint") and child is Node3D and not child.is_queued_for_deletion():
			return child
	return null

func wait_for(which: String, limit: int) -> Node:
	for i in limit:
		await process_frame
		var found := find_story() if which == "story" else find_district()
		if found != null:
			return found
	return null

func run() -> void:
	var story_path := stem + "_story.cfg"
	var endless_path := stem + "_endless.cfg"
	var first := preload("res://story.tscn").instantiate()
	first.save_path = story_path
	first.endless_path = endless_path
	root.add_child(first)
	for i in 10:
		await process_frame
	check(first.page == "title" and not FileAccess.file_exists(endless_path), "标题可打开，未建档前没有无尽存档")
	first.show_endless()
	await process_frame
	check(first.page == "endless" and first.endless_slot != null, "无尽子页有独立槽位")
	first.choose("endless_new")
	first.choose("endless_new") # 快速连点也只发出一次切换
	var district: Node = await wait_for("district", 900)
	if not check(district != null, "从标题真正切换到街区"):
		finish()
		return
	for i in 6:
		await process_frame
	check(district.state.endless and district.city.active() and district.started, "新局切到无尽街区而非旧战线")
	check(district.state.watch == 0 and FileAccess.file_exists(endless_path), "无尽首日已建立独立存档")
	check(not FileAccess.file_exists(story_path), "进入无尽不创建或替换剧情档")
	district.open_menu("pause")
	await process_frame
	check(district.page == "pause", "无尽现场可暂停")
	district.choose("title_save")
	var back: Node = await wait_for("story", 900)
	if not check(back != null, "从无尽保存并返回剧情标题"):
		finish()
		return
	for i in 6:
		await process_frame
	check(back.page == "endless" and back.endless_slot != null and FileAccess.file_exists(endless_path), "返回标题显示已有无尽进度")
	back.choose("endless_resume")
	var again: Node = await wait_for("district", 900)
	if not check(again != null, "从继续值守重新进入独立街区"):
		finish()
		return
	for i in 6:
		await process_frame
	check(again.started and again.state.endless and again.state.watch == 0 and again.city.active(), "续档保留模式和首日街区")
	again.open_menu("pause")
	again.choose("journal")
	await process_frame
	check(again.page == "journal", "无尽可从行囊查值守记录")
	again.open_menu("letters")
	await process_frame
	check(again.page == "letters", "无尽可翻开街坊来信与外线摘要")
	check(not again.city.story.d.journal.is_empty() and again.city.story.d.shift == 0, "无尽来信保有首日街坊留言")
	again.queue_free()
	finish()

func finish() -> void:
	for child in root.get_children():
		if child.has_method("checkpoint") or child.has_method("show_endless"):
			child.queue_free()
	await process_frame
	for name in ["_story.cfg", "_story.cfg.bak", "_story.cfg.tmp", "_endless.cfg", "_endless.cfg.bak", "_endless.cfg.tmp"]:
		var path: String = stem + name
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("ENDLESS_ENTRY_FAILED" if failed else "ENDLESS_ENTRY_OK")
	quit(1 if failed else 0)
