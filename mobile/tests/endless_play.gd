extends SceneTree
## 独立无尽：越过第三夜、现场兑现、分餐跨日、主备恢复。只操作临时存档。
const State = preload("res://game/campaign_state.gd")
const Story = preload("res://game/city_story.gd")
const Convoy = preload("res://game/city_convoy.gd")
var failures := 0
var stem := "user://ember_endless_play_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]

class Host extends RefCounted:
	var s: State
	var d: Dictionary
	var dirty := false
	var last_line := ""
	var cache_changed := false
	var noise := ""

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> bool:
	if ok:
		print("PASS ", label)
	else:
		failures += 1
		printerr("FAIL ", label)
	return ok

func cleanup(path: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))

func run() -> void:
	var state_path := stem + ".cfg"
	var ordinary_path := stem + "_old.cfg"
	cleanup(state_path)
	cleanup(ordinary_path)
	var s := State.new()
	s.endless = true
	s.save_path = state_path
	s.begin(271828)
	s.home_owned = true
	s.events.quick = false
	s.events.compact_streets = true
	s.bag = [0, 0, 2, 2, 0]
	s.items.append(0)
	var host := Host.new()
	var story := Story.new()
	host.s = s
	story.setup(s, true)
	host.d = story.d
	check(story.active() and s.watch == 0 and not story.on_outer_line(), "无尽从第一天早起，与旧街坊共用前两天原型")
	check(story.plan() == story.d.plans[0] and not story.d.has("convoy"), "前三天不生成外线约定")
	var days := 10
	for day in days:
		check(s.watch == day and s.ending.is_empty(), "第 %d 天开始" % (day + 1))
		if day < 3:
			story.advance(258)
		else:
			s.bag = [0, 3, 3, 3, 0]
			check(story.on_outer_line() and story.d.today.day == day, "第 %d 天使用独立日程" % (day + 1))
			var conv: Dictionary = story.d.convoy
			check(int(conv.day) == day and str(conv.kind) in Convoy.KINDS, "第 %d 天约定与绝对日期相合" % (day + 1))
			check(str(conv.stage) in ["waiting", "open"], "外线在清晨等待")
			story.advance(int(conv.open) + 1)
			check(str(conv.stage) == "open" and int(conv.need) >= 0, "到开摊时刻，现场可交接")
			var label := story.site_line(str(conv.site))
			check(not label.is_empty() and Convoy.note(story).contains("外线") and story.d.goal == str(conv.site), "电台摘要和方向指向外线点")
			var taken := false
			for code in ["line_link", "line_haul", "line_water", "line_fuel", "line_part", "line_treat"]:
				var offered := story.actions(str(conv.site)).any(func(a): return a.code == code and not a.blocked)
				if not offered:
					continue
				var before_food := int(s.bag[0])
				var before_stock: Array = s.stock.duplicate()
				var before_size: int = story.d.journal.size()
				check(story.do_action(str(conv.site), code), "第 %d 天在站点亲手交接 %s" % [day + 1, code])
				check(str(conv.stage) == "done" and not story.do_action(str(conv.site), code), "同一班交接只兑现一次")
				check(conv.has("reply_sent") and conv.has("reply_at"), "回信有发送标记")
				if code in ["line_link", "line_haul", "line_water", "line_fuel", "line_part", "line_treat"]:
					check(int(s.bag[0]) >= before_food and int(s.bag[0]) - before_food <= int(conv.carried), "带回份数与背包一致")
				check(story.d.journal.size() >= before_size, "交接留下记录")
				check(s.stock[0] == before_stock[0], "现场领取不凭空写入仓库")
				taken = true
				break
			check(taken, "第 %d 天有可兑现的现场动作" % (day + 1))
			if day == 3:
				check(s.save() == OK, "第四天现场可写入临时主档")
				var copy := State.new()
				copy.endless = true
				copy.save_path = state_path
				check(copy.restore() and copy.watch == 3 and copy.events.city.has("today") and copy.events.city.convoy.result == str(conv.result), "第四天读回外线结果与跨日字段")
			s.clock = 258.0
			story.advance(258)
		s.clock = 258.0
		var old_watch := s.watch
		check(s.can_report(), "第 %d 天到分餐时刻" % (day + 1))
		check(story.settle("next"), "第 %d 天亲手分饭并过夜" % (day + 1))
		check(s.watch == old_watch + 1 and story.d.shift == s.watch and s.ending.is_empty(), "第 %d 天交班到次日，无尽不误入结局" % (day + 1))
	check(s.watch == days and s.is_final_watch() == false, "十日仍可继续值守")
	var final_city: Dictionary = s.events.city
	check(final_city.convoy.history.size() <= 8, "外线历史有上限")
	check(int(final_city.convoy.favor) <= 3, "信用有上限")
	check(final_city.journal.size() <= 70, "日志不会无界增长")
	check(s.save() == OK and s.save() == OK, "连续存两代")
	var restored := State.new()
	restored.endless = true
	restored.save_path = state_path
	check(restored.restore() and restored.watch == days, "十日进度可恢复")
	var bad_src := FileAccess.open(state_path, FileAccess.WRITE)
	bad_src.store_string("not a valid config {{{")
	bad_src.close()
	var backup := State.new()
	backup.endless = true
	backup.save_path = state_path
	check(backup.restore() and backup.watch == days and not backup.slot_notice.is_empty(), "主档损坏退回上一份有效备份并说明")
	var story_only := State.new()
	story_only.save_path = ordinary_path
	story_only.begin(7)
	story_only.home_owned = true
	check(story_only.save() == OK, "旧模式存档写入不受无尽覆盖")
	var old := State.new()
	old.save_path = ordinary_path
	check(old.restore() and not old.endless and old.watch == 0, "旧模式无旗标可读回")
	var wrong := State.new()
	wrong.save_path = state_path
	wrong.begin(5)
	check(not wrong.restore(), "普通模式不能把无尽档当作三日旧档载入")
	cleanup(state_path)
	cleanup(ordinary_path)
	print("ENDLESS_PLAY_FAILED" if failures else "ENDLESS_PLAY_OK")
	quit(1 if failures else 0)
