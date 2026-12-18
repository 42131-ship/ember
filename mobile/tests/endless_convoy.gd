extends SceneTree
## task-12：外线接驳的独立回归。只读写内存 State / CityStory 与临时文件；
## 不调用 State.save()，不碰真实用户档，不导入资源。
##
## 运行：
##   Godot_v4.7.2 --headless --path ember/mobile --script res://tests/endless_convoy.gd

const State = preload("res://game/campaign_state.gd")
const Story = preload("res://game/city_story.gd")
const Convoy = preload("res://game/city_convoy.gd")
const AFTERS := ["guided", "corrected", "scattered", "missed_bus"]
const OUTCOMES := {
	"guided": "车灯从河堤亮了起来。候车的人在玻璃上画了个圈。",
	"corrected": "有人带着传单来道谢。幸好没赶去河堤。",
	"scattered": "河堤一片漆黑。等错车的人在回来的路上走散了。",
	"missed_bus": "有人错过了河堤那班车。",
}

var failures := 0
var checks := 0
var quiet_checks := 0
var tmp_files: Array[String] = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	_test_contract()
	_test_aftermath()
	_test_crisis_schedule()
	_test_capacity_and_need_cap()
	_test_day_four_link_and_recovery()
	_test_daily_costs_once()
	_test_injured_tradeoff()
	_test_tracking_and_text()
	_test_favor_window()
	_test_read_write_boundary()
	_test_ten_seeds_ten_days()
	for path in tmp_files:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
	print("CHECKS ", checks, " + ", quiet_checks, " QUIET, FAILURES ", failures)
	print("ENDLESS_CONVOY_OK" if failures == 0 else "ENDLESS_CONVOY_FAILED")
	quit(0 if failures == 0 else 1)

func check(value: bool, label: String, quiet := false) -> bool:
	checks += 1
	if quiet:
		quiet_checks += 1
	if value:
		if not quiet:
			print("PASS ", label)
	else:
		failures += 1
		printerr("FAIL ", label)
	return value

func _new_city(seed: int, companion := true, cart := false, stock_food := 0, materials := true, endless := true):
	var s = State.new()
	s.endless = endless
	s.save_path = OS.get_temp_dir().path_join("ember_convoy_unused_%d_%d.cfg" % [OS.get_process_id(), seed])
	s.begin(seed)
	s.home_owned = true
	s.watch = 0
	s.clock = 0.0
	s.stock[0] = stock_food
	s.bag[0] = 0
	if materials:
		s.stock[1] = 10
		s.stock[2] = 10
		s.stock[3] = 10
	s.events["buddy"] = 1
	s.events["alone"] = not companion
	var c = Story.new()
	c.setup(s, true)
	c.d.cart = "player" if cart else "shop"
	c.d.sheltered = 0
	c.d.breaks.clear()
	c.d.away.clear()
	c.d.couple = "waiting"
	c.s.events["buddy"] = 1
	c.s.events["alone"] = not companion
	return c

func _set_signal(c, after: String, case: String = "outcome") -> void:
	var sig: Dictionary = c.d.signal
	sig.erase("aftermath")
	sig["authentic"] = after == "guided" or after == "missed_bus"
	sig["known"] = true
	match after:
		"guided":
			sig["stage"] = "heard"
		"corrected":
			sig["stage"] = "shelved"
		"scattered":
			sig["stage"] = "heard"
		"missed_bus":
			sig["stage"] = "shelved"
	if case == "outcome":
		sig["outcome"] = str(OUTCOMES.get(after, ""))
	elif case == "fields":
		sig["outcome"] = ""
	elif case == "marker":
		sig["outcome"] = "河堤的消息已经说不清了。"
		sig["aftermath"] = after

func _direct_day(c, day: int, after: String = "", crisis: int = 0) -> Dictionary:
	c.s.watch = day
	c.s.clock = 0.0
	c.d.sec = 0
	c.d.crisis = crisis
	if after != "":
		_set_signal(c, after)
	Convoy.start(c)
	return c.d.get("convoy", {})

func _open(c) -> void:
	var conv: Dictionary = c.d.convoy
	c.d.sec = int(conv.open) - 1
	Convoy.advance(c)
	c.d.sec = int(conv.open)
	Convoy.advance(c)

func _options(c, place: String = "") -> Array:
	var opts: Array = []
	if place == "":
		place = str(c.d.convoy.site)
	Convoy.offer(c, place, opts)
	return opts

func _offer_for(opts: Array, code: String) -> Dictionary:
	for o in opts:
		if str(o.get("code", "")) == code:
			return o
	return {}

func _act_at(c, code: String, place: String = "", offset: int = 1) -> bool:
	if place == "":
		place = str(c.d.convoy.site)
	c.d.sec = int(c.d.convoy.open) + offset
	return Convoy.act(c, place, code)

func _to_close(c) -> void:
	c.d.sec = int(c.d.convoy.close)
	Convoy.advance(c)

func _next_day_direct(c) -> Dictionary:
	c.s.watch = int(c.s.watch) + 1
	c.s.clock = 0.0
	c.d.sec = 0
	Convoy.start(c)
	return c.d.convoy

func _provision(c) -> void:
	for category in [1, 2, 3]:
		if int(c.s.bag[category]) == 0 and int(c.s.stock[category]) > 0:
			c.s.stock[category] = int(c.s.stock[category]) - 1
			c.s.bag[category] = 1

func _meal_cycle(c) -> void:
	var s = c.s
	s.deposit()
	var guests := int(c.supper_cost())
	var fed := mini(guests, int(s.stock[0]))
	s.stock[0] = int(s.stock[0]) - fed
	if fed < guests:
		c.d.sheltered = maxi(0, int(c.d.get("sheltered", 0)) - (guests - fed))
	s.allocate_meals()

func _resume_bytes(c):
	c.d["convoy"] = bytes_to_var(var_to_bytes(c.d.convoy))
	var resumed = Story.new()
	resumed.s = c.s
	resumed.d = c.d
	return resumed

func _summary(c) -> Dictionary:
	var conv: Dictionary = c.d.convoy
	return {
		"stock": c.s.stock.duplicate(),
		"bag": c.s.bag.duplicate(),
		"sheltered": int(c.d.sheltered),
		"link": bool(conv.get("link", false)),
		"favor": int(conv.get("favor", 0)),
		"history": conv.get("history", []).duplicate(true),
		"day": int(conv.get("day", -1)),
		"stage": str(conv.get("stage", "")),
	}

func _test_contract() -> void:
	var c = _new_city(11, true, false)
	var not_endless = _new_city(12, true, false, 0, true, false)
	not_endless.s.watch = 3
	not_endless.d.crisis = 0
	Convoy.start(not_endless)
	check(not not_endless.d.has("convoy"), "非无尽局即使 watch>=3 也不创建 convoy")
	c.s.watch = 2
	Convoy.start(c)
	check(not c.d.has("convoy"), "watch<3 不创建 convoy")
	c.s.watch = 3
	_set_signal(c, "guided")
	Convoy.start(c)
	var conv: Dictionary = c.d.convoy
	check(int(conv.day) == 3, "第四天 day 为 0 基 3")
	check(str(conv.site) in Convoy.SITES, "站点来自四个现有外线点")
	check(str(conv.kind) == "link", "第四天是外线接驳")
	check(str(conv.after) == "guided", "第四天读取第三夜实际消息")
	check(str(conv.stage) == "waiting", "开始前停在 waiting")
	check(int(conv.open) > 0 and int(conv.open) < int(conv.close) and int(conv.close) < 300, "open/close 是日内有效秒")
	for code in Convoy.ACTION_CODES:
		check(str(code).begins_with("line_") and not str(code).contains("/"), "动作遵守 line_ 且无斜杠: " + str(code), true)
	var copy = conv.duplicate(true)
	Convoy.start(c)
	check(c.d.convoy == copy, "同一天重复 start 不会重掷")
	check(not conv.has("crew") and not conv.has("team"), "不把队伍/人物对象存进 convoy")
	check(conv.npc is String and int(conv.npc_variant) >= 0 and int(conv.npc_variant) < 5, "只存 NPC 角色与变体，不存人物分身")
	check(str(conv.npc) == "rider" and str(conv.cargo) == "parcel", "第4天 link 的现场身份与货物")
	check(int(conv.need) <= 3 and int(conv.need) >= 0, "need 不超过 3")

func _test_aftermath() -> void:
	for after in AFTERS:
		var c = _new_city(17)
		_set_signal(c, after, "outcome")
		check(Convoy.aftermath(c) == after, "由 outcome/stage 判定 " + after)
		var cf = _new_city(17)
		_set_signal(cf, after, "fields")
		check(Convoy.aftermath(cf) == after, "无 outcome 时从真实 stage/authentic/known 回退 " + after)
		var cm = _new_city(17)
		_set_signal(cm, after, "marker")
		check(Convoy.aftermath(cm) == after, "持久 aftermath 标记优先 " + after)
	var cm2 = _new_city(19)
	cm2.d.signal["aftermath"] = "scattered"
	cm2.d.signal["outcome"] = str(OUTCOMES["guided"])
	check(Convoy.aftermath(cm2) == "scattered", "aftermath 标记覆盖模糊旧文本")

func _test_crisis_schedule() -> void:
	for day in [4, 5, 6, 7]:
		for crisis in [0, 1, 2]:
			var c = _new_city(23 + day + crisis)
			var conv := _direct_day(c, day, "", crisis)
			var expected := ""
			if crisis == 1:
				expected = "water"
			elif crisis == 2:
				expected = "power"
			elif day % 2 == 0:
				expected = "grain"
			else:
				expected = "injured"
			check(str(conv.kind) == expected, "危机%d 第%d天真值 kind=%s" % [crisis, day + 1, expected])
			check(str(conv.kind) in Convoy.DAILY_KINDS, "每天只出一种日常外线")
			check(int(conv.need) <= int(Convoy.MAX_GAIN.get(str(conv.kind), 0)), "need 不超过该类型的需求上限")

func _test_capacity_and_need_cap() -> void:
	var cases := [
		[false, false, 1, "空手"],
		[true, false, 2, "同行"],
		[false, true, 2, "三轮"],
		[true, true, 3, "同行+三轮"],
	]
	for item in cases:
		var c = _new_city(31, bool(item[0]), bool(item[1]))
		c.s.stock[0] = 0
		var conv := _direct_day(c, 4, "", 0)
		check(str(conv.kind) == "grain", "运力用例落在运粮日")
		check(Convoy.capacity(c) == int(item[2]), str(item[3]) + " 运力 %d" % int(item[2]))
		_open(c)
		var opts := _options(c)
		check(not _offer_for(opts, "line_haul").is_empty(), "运粮现场可以搬")
		check(_act_at(c, "line_haul"), "搬粮成功 " + str(item[3]))
		check(int(c.s.bag[0]) == int(item[2]), "空手/同行/三轮/双运力分别带回对应份数")
		var bag_after := int(c.s.bag[0])
		check(not _act_at(c, "line_haul"), "同一趟不能重复搬")
		check(int(c.s.bag[0]) == bag_after, "重复行动不再发粮")
		_to_close(c)
		var c2 = _new_city(33, true, true)
		c2.s.stock[0] = 0
		var conv2 := _direct_day(c2, 4, "", 0)
		check(str(conv2.kind) == "grain", "缺口封顶用例")
		c2.s.stock[0] = 4
		c2.s.bag[0] = 0
		# need 已在 start 按缺口生成，这里把 stock 调回 4 验证 start need 与现场缺口两道封顶。
		_open(c2)
		check(_act_at(c2, "line_haul"), "有运力时搬粮")
		check(int(c2.s.bag[0]) == 1, "库存只缺 1 份时，满运力也只发 1 份")
		check(not _act_at(c2, "line_haul"), "封顶后再次行动无效")
		check(int(c2.s.bag[0]) == 1, "第二道缺口封顶不吃过头")

func _test_day_four_link_and_recovery() -> void:
	var c = _new_city(41, false, false)
	var conv := _direct_day(c, 3, "scattered")
	check(str(conv.kind) == "link" and str(conv.after) == "scattered", "第四天走散分支")
	_open(c)
	var opts := _options(c)
	check(bool(_offer_for(opts, "line_recover").get("blocked", false)), "空手不能接回走散的人")
	check(_offer_for(opts, "line_link").size() > 0, "空手仍能接上话")
	check(_act_at(c, "line_recover") == false, "空手 recovery 动作被拒绝")
	var bag_before := int(c.s.bag[0])
	check(_act_at(c, "line_link"), "接上外线")
	check(bool(conv.link), "link 被持久写入")
	check(int(c.s.bag[0]) == bag_before, "走散分支接话不凭空发粮")
	check(not _act_at(c, "line_link"), "接话不能重复")
	var sh := int(c.d.sheltered)
	_to_close(c)
	check(str(conv.stage) == "gone", "现场处理后到点归档")
	var c2 = _new_city(41, true, true)
	conv = _direct_day(c2, 3, "scattered")
	_open(c2)
	opts = _options(c2)
	check(not bool(_offer_for(opts, "line_recover").get("blocked", true)), "有同行/三轮可接回人")
	check(_act_at(c2, "line_recover"), "接回走散的街坊")
	check(int(c2.d.sheltered) == sh + 1, "接回人会增加今晚与往后的饭桌负担")
	check(bool(conv.link), "接回人也算接上线")
	var guest_after_recover := int(c2.d.sheltered)
	_next_day_direct(c2)
	check(int(c2.d.sheltered) == guest_after_recover, "第四天接回的人是长期负担，不在次日消失")
	# 第四天不同结果给不同的次日信用。
	for after in ["guided", "corrected", "missed_bus"]:
		var cc = _new_city(43 + after.length())
		var v := _direct_day(cc, 3, after)
		_open(cc)
		check(_act_at(cc, "line_link"), "第四天 link " + after)
		check(bool(v.link), "link 成功 " + after)
		var pending_favor := 0
		_to_close(cc)
		var next := _next_day_direct(cc)
		if after == "guided":
			pending_favor = 2
		elif after == "corrected" or after == "missed_bus":
			pending_favor = 1
		check(int(next.favor) == pending_favor, "第四天 %s 的次日信用 %d" % [after, pending_favor])
		check(bool(next.link), "link 跨日保留 " + after)

func _test_daily_costs_once() -> void:
	# 停电：燃料/零件是互斥的一次成本。
	var c = _new_city(51, true, false)
	c.s.stock[0] = 0
	c.s.bag[3] = 1
	c.s.bag[2] = 1
	var conv := _direct_day(c, 4, "", 2)
	check(str(conv.kind) == "power", "停电日电工接驳")
	_open(c)
	var opts := _options(c)
	check(_offer_for(opts, "line_fuel").size() > 0 and not bool(_offer_for(opts, "line_fuel").get("blocked", true)), "可交随身燃料")
	check(_offer_for(opts, "line_part").size() > 0 and not bool(_offer_for(opts, "line_part").get("blocked", true)), "可交随身零件")
	var supplies_before: Dictionary = c.s.events.supplies_v2.duplicate(true)
	check(_act_at(c, "line_fuel"), "交燃料")
	check(int(c.s.bag[3]) == 0 and int(c.s.bag[2]) == 1, "只扣燃料、不扣零件")
	check(int(c.s.bag[0]) == 1, "换回 1 份热饭且不超过需求")
	check(not _act_at(c, "line_part"), "同一趟不能再选零件")
	check(int(c.s.bag[2]) == 1, "重复行动不扣第二份")
	check(c.s.events.supplies_v2 == supplies_before, "不碰 supplies_v2、不补空容器")
	_to_close(c)
	# 同一停电日、只带零件的人走另一条仍只有一次效果。
	var c2 = _new_city(52, true, false)
	c2.s.stock[0] = 0
	c2.s.bag[2] = 1
	var conv2 := _direct_day(c2, 4, "", 2)
	_open(c2)
	check(_act_at(c2, "line_part"), "用零件通电")
	check(int(c2.s.bag[2]) == 0 and int(c2.s.bag[0]) == 1, "零件只扣一次")
	var before_again := int(c2.s.bag[0])
	check(not _act_at(c2, "line_fuel"), "已处理不能再交燃料")
	check(int(c2.s.bag[0]) == before_again, "不能再拿第二份饭")
	# 没有随身物资：两个选项应禁用，不消耗。
	var c3 = _new_city(53, true, false)
	c3.s.stock[0] = 0
	var conv3 := _direct_day(c3, 4, "", 2)
	_open(c3)
	var no_resource := _options(c3)
	check(bool(_offer_for(no_resource, "line_fuel").get("blocked", false)), "无燃料时禁用")
	check(bool(_offer_for(no_resource, "line_part").get("blocked", false)), "无零件时禁用")
	check(not _act_at(c3, "line_fuel"), "无燃料时动作也拒绝")
	check(str(conv3.stage) == "open", "拒绝的动作不改变 open")
	# 停水：按运力带回，但只限当日需求。
	for pair in [[false, 1], [true, 2]]:
		var w = _new_city(55, bool(pair[0]), false)
		w.s.stock[0] = 0
		var wc := _direct_day(w, 4, "", 1)
		check(str(wc.kind) == "water", "停水日水车接驳")
		_open(w)
		check(_act_at(w, "line_water"), "接水")
		check(int(w.s.bag[0]) == int(pair[1]), "停水日空手/同行带回对应份数")
		w.s.stock[0] = 0
		_to_close(w)

func _test_injured_tradeoff() -> void:
	var c = _new_city(61, false, false)
	c.s.stock[0] = 0
	c.s.bag[1] = 1
	var conv := _direct_day(c, 5, "", 0)
	check(str(conv.kind) == "injured", "暴雨奇数日伤员")
	_open(c)
	var opts := _options(c)
	check(not bool(_offer_for(opts, "line_treat").get("blocked", true)), "有药时可救")
	check(bool(_offer_for(opts, "line_evacuate").get("blocked", false)), "空手不能接回伤员")
	check(_act_at(c, "line_treat"), "用药救伤员")
	check(int(c.s.bag[1]) == 0, "药品扣一次")
	check(int(c.s.bag[0]) == 1, "救人有即时的热食补偿但有限")
	var before := int(c.s.bag[0])
	check(not _act_at(c, "line_treat"), "伤员效果只一次")
	check(int(c.s.bag[0]) == before, "不重复给口粮")
	# 同行把伤员接回，有代价：今晚多一张床，次日外线来领走。
	var c2 = _new_city(62, true, false)
	c2.s.stock[0] = 0
	var conv2 := _direct_day(c2, 5, "", 0)
	_open(c2)
	var opts2 := _options(c2)
	check(not bool(_offer_for(opts2, "line_evacuate").get("blocked", true)), "同行可接回伤员")
	var food_before := int(c2.s.bag[0])
	var shelter_before := int(c2.d.sheltered)
	check(_act_at(c2, "line_evacuate"), "把伤员接回油站")
	check(int(c2.d.sheltered) == shelter_before + 1, "接回伤员会增加一张床/一份饭")
	check(int(c2.s.bag[0]) == food_before, "接回伤员没有额外免费口粮")
	_to_close(c2)
	_next_day_direct(c2)
	check(int(c2.d.sheltered) == shelter_before, "临时伤员次日随外线车离开，压力不会无限累积")
	# 第四天 recovery 是长期，不应该被误删。
	var c3 = _new_city(63, true, true)
	var conv3 := _direct_day(c3, 3, "scattered")
	_open(c3)
	check(_act_at(c3, "line_recover"), "第四天接回走散的街坊")
	check(bool(conv3.link) and int(c3.d.sheltered) == 1, "第四天 recovery 留下长期街坊负担")
	_to_close(c3)
	_next_day_direct(c3)
	check(int(c3.d.sheltered) == 1, "release_guest 不误删第四天的长期负担")
	# 第四天 guided 的食物也受当日缺口约束。
	var c4 = _new_city(64, true, true)
	c4.s.stock[0] = 4
	var conv4 := _direct_day(c4, 3, "guided")
	_open(c4)
	check(_act_at(c4, "line_link"), "引导成功后的接话")
	check(int(c4.s.bag[0]) == 1, "第4天回礼也不超过当日缺口")
	check(bool(conv4.link), "guided link")

func _test_tracking_and_text() -> void:
	var c = _new_city(71, true, false)
	var conv := _direct_day(c, 4, "", 0)
	c.d.goal = "base"
	check(Convoy.note(c).contains("外线"), "note 给电台阶段一行")
	check(Convoy.line(c, str(conv.site)).contains("还没听见车声"), "waiting 的地点文字说明尚未到")
	check(Convoy.line(c, "parcel" if str(conv.site) != "parcel" else "sewing") == "", "非当前站点无外线文字")
	var opts := _options(c, "radio")
	check(not _offer_for(opts, "line_track").is_empty(), "radio 可记方向")
	check(Convoy.act(c, "radio", "line_track"), "执行 record 方向")
	check(str(c.d.goal) == str(conv.site), "track 只设置 goal")
	check(str(conv.stage) == "waiting", "track 不改变等待阶段")
	_open(c)
	check(Convoy.line(c, str(conv.site)).contains("外线车"), "open 的现场文字")
	check(Convoy.note(c).contains("收摊"), "open 的 note 含剩余时间")
	check(_offer_for(_options(c), "line_track").is_empty(), "站点本身不提供 track", true)
	# 现场完成，过期后文字改为 gone。
	check(_act_at(c, "line_decline"), "现场可以说这趟不接")
	check(str(conv.stage) == "done", "decline 也收口")
	check(not Convoy.act(c, str(conv.site), "line_decline"), "decline 不可重复")
	_to_close(c)
	check(str(conv.stage) == "gone", "close 后阶段 gone")
	check(Convoy.line(c, str(conv.site)).contains("外线车已经走了"), "gone 的地点文字")
	check(Convoy.note(c).contains("已收摊"), "gone 的 note")
	# 错过：留痕和 trace 都存在。
	var miss = _new_city(72)
	var mconv := _direct_day(miss, 4, "", 0)
	_open(miss)
	_to_close(miss)
	check(str(mconv.stage) == "gone" and str(mconv.result) == "missed", "错过标记 missed")
	check(str(mconv.residue) != "" and str(mconv.residue_text) != "", "错过有遗留物")
	check(miss.d.trail.has(str(mconv.site)), "错过写入 d.trail 留痕")
	check(Convoy.line(miss, str(mconv.site)).contains(str(mconv.residue_text)), "错过时现场读得到留痕")

func _test_favor_window() -> void:
	var seed := 77
	var linked = _new_city(seed, true, true)
	var v := _direct_day(linked, 3, "guided")
	_open(linked)
	check(_act_at(linked, "line_link"), "信用窗口用例接上话")
	_to_close(linked)
	var next := _next_day_direct(linked)
	check(int(next.favor) == 2, "信用窗口用例的 favor=2")
	var plain = _new_city(seed, true, true)
	_direct_day(plain, 3, "guided")
	_open(plain)
	_to_close(plain)
	var plain_next := _next_day_direct(plain)
	check(int(plain_next.favor) == 0 and bool(plain_next.link) == false, "未接话的对照无信用")
	check(str(next.site) == str(plain_next.site) and str(next.kind) == str(plain_next.kind), "信用窗口对照站点/类型相同")
	# 信用 2 -> 外线愿意把窗口向两边各延 8 秒。
	check(int(next.open) == maxi(15, int(plain_next.open) - 8), "外线信用让开场提前")
	check(int(next.close) == mini(295, int(plain_next.close) + 8), "外线信用让收摊延后")
	check(Convoy.note(linked).contains("信用 2/3"), "note 展示外线信用")

func _test_read_write_boundary() -> void:
	var c = _new_city(81, true, false)
	var conv := _direct_day(c, 3, "guided")
	_open(c)
	check(_act_at(c, "line_link"), "读写用例先完成一天外线")
	_to_close(c)
	var path := OS.get_temp_dir().path_join("ember_convoy_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()])
	tmp_files.append(path)
	var cfg := ConfigFile.new()
	cfg.set_value("convoy", "state", c.d.convoy)
	check(cfg.save(path) == OK, "把 d.convoy 写入临时文件")
	var back := ConfigFile.new()
	check(back.load(path) == OK, "读回临时 convoy 文件")
	c.d["convoy"] = back.get_value("convoy", "state")
	var resumed = Story.new()
	resumed.s = c.s
	resumed.d = c.d
	check(str(resumed.d.convoy.stage) == "gone", "读回的阶段不丢")
	check(str(resumed.d.convoy.result) == "linked_guided", "读回的结果不丢")
	check(int(resumed.d.convoy.history.size()) == 0 or int(resumed.d.convoy.day) >= 3, "读回后的 convoy 结构可再次 start")
	var next := _next_day_direct(resumed)
	check(int(next.day) == 4, "读回后能正常开下一天")
	check(bool(next.link), "link 跨读回保留")
	check(int(next.favor) == 2, "pending 的次日信用只在跨日兑现")
	check(int(next.history.size()) >= 1, "前一天的摘要已归档")
	# 深拷贝换对象（模拟分段接续）也不能丢 stage/pending。
	var c2 = _new_city(82, true, false)
	var conv2 := _direct_day(c2, 4, "", 0)
	_open(c2)
	check(_act_at(c2, "line_haul"), "分段用例动作")
	var done_copy = c2.d.convoy.duplicate(true)
	var resumed2 = _resume_bytes(c2)
	check(resumed2.d.convoy == done_copy, "var_to_bytes 读回完整")
	_to_close(resumed2)
	check(str(resumed2.d.convoy.stage) == "gone", "读回后 close 仍生效")
	check(str(resumed2.d.convoy.result) == "haul", "读回后 result 保留")
	var c3 = _new_city(83, true, false)
	var conv3 := _direct_day(c3, 3, "guided")
	_open(c3)
	check(_act_at(c3, "line_link"), "link pending 用例")
	check(not _act_at(c3, "line_link"), "link 效果仅一次")
	check(int(c3.s.bag[0]) == 1, "link 回礼不重复")
	check(str(conv3.stage) == "done", "link 完成")

func _sig_for(seed: int) -> String:
	return AFTERS[seed % AFTERS.size()]

func _bot_code(c, conv: Dictionary, seed: int) -> String:
	var kind := str(conv.get("kind", ""))
	if kind == "link":
		if str(conv.get("after", "")) == "scattered" and seed % 2 == 0 and Convoy.capacity(c) >= 2:
			return "line_recover"
		return "line_link"
	if kind == "grain":
		return "line_haul"
	if kind == "water":
		return "line_water"
	if kind == "power":
		if int(c.s.bag[3]) > 0:
			return "line_fuel"
		if int(c.s.bag[2]) > 0:
			return "line_part"
		return "line_decline"
	if kind == "injured":
		if int(c.s.available(1)) > 0 or c.s.items.has(0):
			return "line_treat"
		if Convoy.capacity(c) >= 2:
			return "line_evacuate"
		return "line_decline"
	return "line_decline"

func _matrix_start(seed: int) -> Object:
	var c = _new_city(seed, true, seed % 2 == 0)
	_set_signal(c, _sig_for(seed))
	c.s.watch = 3
	c.s.clock = 0.0
	c.begin_day()
	_provision(c)
	Convoy.start(c)
	return c

func _matrix_run(seed: int, mode: String) -> Dictionary:
	var c = _matrix_start(seed)
	for day_index in 10:
		var day := int(c.s.watch)
		var conv: Dictionary = c.d.convoy
		var day_before := str(c.d.convoy.get("day", -1))
		var food_before := int(c.s.bag[0])
		var stock_before := int(c.s.stock[0])
		var shelter_before := int(c.d.sheltered)
		var code := ""
		if mode != "missed":
			code = _bot_code(c, conv, seed)
		for t in range(1, 301):
			c.d.sec = t
			Convoy.advance(c)
			if mode != "missed" and t == int(conv.open) + 2:
				check(str(conv.stage) == "open", "矩阵 open " + mode, true)
				check(Convoy.act(c, str(conv.site), code), "矩阵行动 %s seed%d day%d %s" % [mode, seed, day, code], true)
				var done_bag := int(c.s.bag[0])
				var done_stock := int(c.s.stock[0])
				var done_shelter := int(c.d.sheltered)
				check(not Convoy.act(c, str(conv.site), code), "矩阵行动只一次 " + mode, true)
				check(int(c.s.bag[0]) == done_bag and int(c.s.stock[0]) == done_stock and int(c.d.sheltered) == done_shelter, "矩阵第二次无效果 " + mode, true)
				if mode == "segmented":
					c = _resume_bytes(c)
		check(int(c.d.convoy.day) == day and str(c.d.convoy.id) == str(conv.id), "矩阵 day/id 稳定 " + mode, true)
		check(str(c.d.convoy.stage) == "gone", "矩阵到点分晓 " + mode, true)
		if mode == "missed":
			check(str(c.d.convoy.result) == "missed", "矩阵错过 " + mode, true)
			check(str(c.d.convoy.residue) != "" and c.d.trail.has(str(conv.site)), "矩阵错过留痕 " + mode, true)
			check(int(c.s.bag[0]) == food_before and int(c.s.stock[0]) == stock_before and int(c.d.sheltered) == shelter_before, "矩阵错过无奖励 " + mode, true)
		else:
			check(str(c.d.convoy.result) != "missed", "矩阵处理成功 " + mode, true)
			check(int(c.d.convoy.day) == day, "矩阵行动未改日 " + mode, true)
		check(int(c.d.convoy.history.size()) <= 8, "矩阵历史有界 " + mode, true)
		check(str(day_before) == str(day), "矩阵 day 无并行变化 " + mode, true)
		_meal_cycle(c)
		if day_index < 9:
			c.s.watch = int(c.s.watch) + 1
			c.s.clock = 0.0
			c.begin_day()
			if mode != "missed":
				_provision(c)
			Convoy.start(c)
	return _summary(c)

func _test_ten_seeds_ten_days() -> void:
	var history_max := 0
	for seed in range(1, 11):
		var normal := _matrix_run(seed, "normal")
		var seg := _matrix_run(seed, "segmented")
		var missed := _matrix_run(seed, "missed")
		check(normal == seg, "seed %d 正常与分段结果一致" % seed)
		check(int(missed.favor) == 0 and missed.link == false, "seed %d 全错过不获得信用/link" % seed)
		history_max = maxi(history_max, int(normal.history.size()))
		print("MATRIX seed=", seed, " after=", _sig_for(seed), " day=", normal.day, " stock=", normal.stock, " bag=", normal.bag, " sheltered=", normal.sheltered, " favor=", normal.favor, " link=", normal.link, " hist=", normal.history.size())
	check(history_max <= 8, "10 天历史仍不超过 8 条")
	check(history_max >= 1, "10 天有可读的历史")
