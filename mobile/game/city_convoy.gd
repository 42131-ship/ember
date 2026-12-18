extends RefCounted
## 城南电台 · 无尽第四日起的“外线”接驳。
##
## 本文件由 city_story.gd 以 CityStory.Convoy 预载；不反向依赖 CityStory。
## 它只操作 c.s / c.d，不另存人物对象：外线来的是角色名、出现时间和一段暂时在场，
## 同行/三轮只作为本日运力快照，避免把幸存者复制进 convoy 结构。

const VERSION := 1
const SITES := ["parcel", "sewing", "club", "printer"]
const SITE_NAMES := {
	"parcel": "快递驿站",
	"sewing": "裁缝店",
	"club": "社区活动室",
	"printer": "打印店",
}
const DAILY_KINDS := ["water", "power", "injured", "grain"]
const KINDS := ["link", "water", "power", "injured", "grain"]
const AFTERMATHS := ["guided", "corrected", "scattered", "missed_bus"]
const STAGES := ["waiting", "open", "done", "gone"]
const ACTION_CODES := [
	"line_track", "line_link", "line_recover", "line_decline",
	"line_haul", "line_water", "line_fuel", "line_part",
	"line_treat", "line_evacuate",
]
const MAX_HISTORY := 8
const MAX_FAVOR := 3
const MAX_GAIN := {"link": 1, "water": 2, "power": 1, "injured": 1, "grain": 3}
const RESIDUES := {
	"link": "chalk_line",
	"grain": "sacks",
	"water": "hose",
	"power": "wire",
	"injured": "wrap",
}
const KIND_TITLES := {
	"link": "外线接驳",
	"grain": "运粮",
	"water": "水车",
	"power": "电工",
	"injured": "伤员",
}
const AFTER_TITLES := {
	"guided": "昨夜带路",
	"corrected": "昨夜更正",
	"scattered": "昨夜走散",
	"missed_bus": "误了末班车",
}

## 每日开始：归档上一天、兑现“次日影响”、生成今天唯一的约定。
## 入口仅在 s.endless 且 s.watch >= 3 时调用（第四天即 watch == 3）。
static func start(c) -> void:
	var s = c.s
	var day := int(s.watch)
	if not bool(s.endless) or day < 3:
		return
	var d: Dictionary = c.d
	var raw = d.get("convoy", {})
	var old: Dictionary = raw if raw is Dictionary else {}
	if int(old.get("day", -1)) == day:
		return
	var hist: Array = []
	var old_hist = old.get("history", [])
	if old_hist is Array:
		hist = old_hist.duplicate(true)
	var link := bool(old.get("link", false))
	var favor := clampi(int(old.get("favor", 0)), 0, MAX_FAVOR)
	if int(old.get("day", -1)) >= 0:
		_archive(c, old, hist)
		_apply_pending(c, old)
		_flush_reply(c, old, true)
		favor = clampi(int(old.get("favor", favor)), 0, MAX_FAVOR)
		link = bool(old.get("link", link))
	var job := _make_job(c, day, favor)
	job["version"] = VERSION
	job["history"] = hist
	job["link"] = link
	job["favor"] = favor
	d["convoy"] = job
	if not str(job.get("site", "")).is_empty():
		d["goal"] = str(job["site"])
	_start_log(c, job)
	c.dirty = true

## 每个整数秒结束后调用：开场、收摊留痕、延迟回信。
static func advance(c) -> void:
	var conv := _current(c)
	if conv.is_empty():
		return
	var now := int(c.d.get("sec", 0))
	var open_at := int(conv.get("open", 0))
	var close_at := int(conv.get("close", 0))
	var stage := str(conv.get("stage", ""))
	if stage == "waiting" and now >= open_at and now < close_at:
		conv["stage"] = "open"
		stage = "open"
		_refresh_transport(c, conv)
		c.log_line("外线", _open_line(c, conv), false)
		c.dirty = true
	if stage == "open" and now >= close_at:
		_mark_missed(c, conv, false)
		stage = "gone"
	elif stage == "waiting" and now >= close_at:
		_mark_missed(c, conv, false)
		stage = "gone"
	elif stage == "done" and now >= close_at:
		conv["stage"] = "gone"
		stage = "gone"
		c.dirty = true
	if stage == "waiting" or stage == "open":
		_refresh_transport(c, conv)
	_flush_reply(c, conv, false)

## 四天与之后各日的站点交互。radio/base 只记方向，真正结算只在现场。
static func offer(c, place: String, options: Array) -> void:
	var conv := _current(c)
	if conv.is_empty():
		return
	var site := str(conv.get("site", ""))
	var stage := str(conv.get("stage", ""))
	if place == "radio" or place == "base":
		if (stage == "waiting" or stage == "open") and str(c.d.get("goal", "")) != site:
			var text := "外线 · 去%s接车（%s–%s）" % [
				str(SITE_NAMES.get(site, site)),
				str(c.stamp(int(conv.get("open", 0)))),
				str(c.stamp(int(conv.get("close", 0)))),
			]
			c.offer(options, "line_track", text, false)
		return
	if place != site or not _open_now(c, conv):
		return
	var kind := str(conv.get("kind", ""))
	if kind == "link":
		var after := str(conv.get("after", ""))
		var link_label := "接过外线话筒 · 记下这条线"
		match after:
			"guided":
				link_label = "接过外线话筒 · 昨夜的带路人替这条街作保"
			"corrected":
				link_label = "接过外线话筒 · 把昨夜更正的话说完"
			"scattered":
				link_label = "接过外线话筒 · 先问走散的人"
			"missed_bus":
				link_label = "接过外线话筒 · 没等到车的人还在这里"
		c.offer(options, "line_link", link_label, false)
		if after == "scattered":
			var can_walk_back := capacity(c) >= 2
			var recover_label := "把走散的街坊接回油站 · 需要同行或三轮"
			if not can_walk_back:
				recover_label = "空手接不回走散的人 · 需要同行或三轮"
			c.offer(options, "line_recover", recover_label, not can_walk_back)
		c.offer(options, "line_decline", "不接这趟，让外线车走", false)
		return
	var cap := capacity(c)
	var mode := transport_mode(c)
	var gain := _gain_preview(c, conv, cap)
	match kind:
		"grain":
			var label := "搬 %d 份口粮回油站 · 运力 %d（%s）" % [gain, cap, _mode_title(mode)]
			if gain <= 0:
				label = "今天不缺这一口 · 白帮一趟只记一份情"
			c.offer(options, "line_haul", label, false)
		"water":
			var label := "把水接到灶台 · 带回 %d 份热粥（运力 %d · %s）" % [gain, cap, _mode_title(mode)]
			if gain <= 0:
				label = "今天不缺这一口 · 帮水车接一程只记一份情"
			c.offer(options, "line_water", label, false)
		"power":
			var food_words := "换 %d 份热饭" % gain if gain > 0 else "记一份情"
			c.offer(options, "line_fuel", "交出随身一份燃料 · %s" % food_words, not _has_resource(c, 3))
			c.offer(options, "line_part", "交出随身一个零件 · %s" % food_words, not _has_resource(c, 2))
		"injured":
			var treat_gain := _gain_preview(c, conv, 1)
			var treat_words := "换 %d 份口粮" % treat_gain if treat_gain > 0 else "记一份情"
			c.offer(options, "line_treat", "留下药品或绷带救下伤员 · %s" % treat_words, not _has_medicine(c))
			var can_evac := capacity(c) >= 2
			var evac_label := "用同行或三轮把伤员接回油站 · 今晚多一张床"
			if not can_evac:
				evac_label = "空手扶不回伤员 · 需要同行或三轮"
			c.offer(options, "line_evacuate", evac_label, not can_evac)
	c.offer(options, "line_decline", "不接这趟，让外线车走", false)

## 现场行动；line_track 只在 radio/base 设置目标，不产生奖励。
static func act(c, place: String, code: String) -> bool:
	var conv := _current(c)
	if conv.is_empty():
		return false
	var site := str(conv.get("site", ""))
	if code == "line_track":
		if place != "radio" and place != "base":
			return false
		if str(conv.get("stage", "")) != "waiting" and str(conv.get("stage", "")) != "open":
			return false
		c.d["goal"] = site
		c.log_line("外线", "已记下外线点：" + str(SITE_NAMES.get(site, site)) + "。", false)
		c.dirty = true
		return true
	if place != site or not _open_now(c, conv):
		return false
	var kind := str(conv.get("kind", ""))
	var after := str(conv.get("after", ""))
	if code == "line_decline":
		_refresh_transport(c, conv)
		_finish(c, conv, "declined", 0, "away", "")
		return true
	if kind == "link":
		if code == "line_link":
			_refresh_transport(c, conv)
			var favor_gain := 0
			var gain := 0
			match after:
				"guided":
					gain = _grant(c, conv, 1)
					favor_gain = 2
				"corrected":
					gain = _grant(c, conv, 1)
					favor_gain = 1
				"missed_bus":
					favor_gain = 1
				_:
					favor_gain = 0
			conv["link"] = true
			conv["link_day"] = int(conv.get("day", int(c.s.watch)))
			_queue(conv, "favor", favor_gain)
			_finish(c, conv, "linked_" + after, gain, "away", _reply_for("link", "linked_" + after))
			return true
		if code == "line_recover" and after == "scattered":
			if capacity(c) < 2:
				return false
			_refresh_transport(c, conv)
			conv["link"] = true
			conv["link_day"] = int(conv.get("day", int(c.s.watch)))
			c.d["sheltered"] = int(c.d.get("sheltered", 0)) + 1
			_queue(conv, "favor", 2)
			_finish(c, conv, "recovered", 0, "to_base", _reply_for("link", "recovered"))
			return true
		return false
	_refresh_transport(c, conv)
	match kind:
		"grain":
			if code != "line_haul":
				return false
			var gain := _grant(c, conv, capacity(c))
			_queue(conv, "favor", 1)
			_finish(c, conv, "haul", gain, "away", _reply_for("grain", "haul"))
			return true
		"water":
			if code != "line_water":
				return false
			var gain := _grant(c, conv, capacity(c))
			_queue(conv, "favor", 1)
			_finish(c, conv, "water", gain, "away", _reply_for("water", "water"))
			return true
		"power":
			var result := ""
			if code == "line_fuel":
				if not _spend_resource(c, 3):
					return false
				result = "fuel"
			elif code == "line_part":
				if not _spend_resource(c, 2):
					return false
				result = "part"
			else:
				return false
			var gain := _grant(c, conv, 1)
			_queue(conv, "favor", 1)
			_finish(c, conv, result, gain, "away", _reply_for("power", result))
			return true
		"injured":
			if code == "line_treat":
				if not _spend_medicine(c):
					return false
				var gain := _grant(c, conv, 1)
				_queue(conv, "favor", 1)
				_finish(c, conv, "treat", gain, "away", _reply_for("injured", "treat"))
				return true
			if code == "line_evacuate":
				if capacity(c) < 2:
					return false
				c.d["sheltered"] = int(c.d.get("sheltered", 0)) + 1
				_queue(conv, "release_guest", 1)
				_finish(c, conv, "evacuated", 0, "to_base", _reply_for("injured", "evacuated"))
				return true
			return false
	return false

## 电台/来信簿的一行摘要。接口由调用方决定放在哪里，本函数不改 UI。
static func note(c) -> String:
	var conv := _current(c)
	if conv.is_empty():
		return ""
	var stage := str(conv.get("stage", ""))
	var site := str(conv.get("site", ""))
	var title := str(KIND_TITLES.get(str(conv.get("kind", "")), "外线"))
	if str(conv.get("kind", "")) == "link":
		title += "（" + str(AFTER_TITLES.get(str(conv.get("after", "")), "昨夜的事")) + "）"
	var site_name := str(SITE_NAMES.get(site, site))
	if stage == "waiting":
		return "外线 · %s · %s · %s 到 %s 走 · 信用 %d/3" % [
			title, site_name, str(c.stamp(int(conv.get("open", 0)))), str(c.stamp(int(conv.get("close", 0)))),
			int(conv.get("favor", 0)),
		]
	if stage == "open":
		return "外线 · %s · %s · %s 收摊 · %s · 信用 %d/3" % [
			title, site_name, str(c.stamp(int(conv.get("close", 0)))), _action_summary(c, conv),
			int(conv.get("favor", 0)),
		]
	if stage == "done":
		return "外线 · %s · 已交接 · %s · 信用 %d/3" % [site_name, _result_short(conv), int(conv.get("favor", 0))]
	return "外线 · %s · 已收摊 · %s · 信用 %d/3" % [site_name, _result_short(conv), int(conv.get("favor", 0))]

## 地点描述；只有当前外线点返回非空。
static func line(c, place: String) -> String:
	var conv := _current(c)
	if conv.is_empty() or place != str(conv.get("site", "")):
		return ""
	var site_name := str(SITE_NAMES.get(place, place))
	var after := str(conv.get("after", ""))
	var stage := str(conv.get("stage", ""))
	if stage == "waiting":
		return "外线车约在%s。地上粉笔写着 %s 到、%s 走；还没听见车声。" % [
			site_name, str(c.stamp(int(conv.get("open", 0)))), str(c.stamp(int(conv.get("close", 0)))),
		]
	if stage == "open":
		return "%s外线车停到 %s。%s%s" % [
			site_name,
			str(c.stamp(int(conv.get("close", 0)))),
			_after_open_text(conv),
			_action_summary(c, conv),
		]
	if stage == "done":
		return "外线车已经走了。%s" % _result_short(conv)
	return "外线车已经走了。%s" % str(conv.get("residue_text", ""))

## 当前日的公信运力：空手 1、同行 +1、三轮 +1；上限 3。
static func capacity(c) -> int:
	var cap := 1
	if _has_companion(c):
		cap += 1
	if _has_cart(c):
		cap += 1
	return clampi(cap, 1, 3)

static func transport_mode(c) -> String:
	var companion := _has_companion(c)
	var cart := _has_cart(c)
	if companion and cart:
		return "cart+companion"
	if cart:
		return "cart"
	if companion:
		return "companion"
	return "on_foot"

## 第三夜的真实状态。可优先读 d.signal.aftermath；没有就按 outcome/stage 推导。
static func aftermath(c) -> String:
	var sig = c.d.get("signal", {})
	if not (sig is Dictionary) or sig.is_empty():
		return "missed_bus"
	var explicit := str(sig.get("aftermath", ""))
	if explicit in AFTERMATHS:
		return explicit
	var outcome := str(sig.get("outcome", ""))
	if "走散" in outcome:
		return "scattered"
	if "道谢" in outcome:
		return "corrected"
	if "车灯" in outcome:
		return "guided"
	if "错过" in outcome:
		return "missed_bus"
	var authentic := bool(sig.get("authentic", false))
	var stage := str(sig.get("stage", ""))
	var known := bool(sig.get("known", false))
	if authentic:
		if stage == "heard" or stage == "forwarded":
			return "guided"
		if known and stage == "shelved":
			return "missed_bus"
		return "missed_bus"
	if stage == "heard" or stage == "forwarded":
		return "scattered"
	if known or stage == "shelved":
		return "corrected"
	return "scattered"

static func _current(c) -> Dictionary:
	if not bool(c.s.endless):
		return {}
	var d: Dictionary = c.d
	var raw = d.get("convoy", {})
	if not (raw is Dictionary) or raw.is_empty():
		return {}
	if int(raw.get("day", -1)) != int(c.s.watch):
		return {}
	return raw

static func _open_now(c, conv: Dictionary) -> bool:
	return str(conv.get("stage", "")) == "open" and int(c.d.get("sec", 0)) < int(conv.get("close", 0))

static func _has_companion(c) -> bool:
	if c.has_method("company"):
		return int(c.company()) >= 0
	return false

static func _has_cart(c) -> bool:
	return str(c.d.get("cart", "")) == "player"

static func _mode_title(mode: String) -> String:
	match mode:
		"cart+companion":
			return "同行+三轮"
		"cart":
			return "三轮"
		"companion":
			return "同行"
	return "空手"

static func _npc_for(kind: String) -> Dictionary:
	match kind:
		"link":
			return {"role": "rider", "name": "外线车手", "mode": "wait"}
		"grain":
			return {"role": "rider", "name": "运粮押运员", "mode": "work"}
		"water":
			return {"role": "mechanic", "name": "水车师傅", "mode": "work"}
		"power":
			return {"role": "mechanic", "name": "外线电工", "mode": "work"}
		"injured":
			return {"role": "guard", "name": "外线伤员", "mode": "down"}
	return {"role": "rider", "name": "外线车手", "mode": "wait"}

static func _cargo_for(kind: String, after: String) -> String:
	match kind:
		"link":
			return "list" if after == "scattered" else "parcel"
		"grain":
			return "grain"
		"water":
			return "water"
		"power":
			return "cell"
	return "none"

static func _cargo_count(kind: String, need: int, _after: String) -> int:
	if kind == "grain" or kind == "water":
		return need
	if kind == "power":
		return 1
	if kind == "link":
		return 1
	return 0

static func _site_for(c, day: int) -> String:
	var shift := int(c.roll("外线/站点", SITES.size()))
	return str(SITES[(shift + day) % SITES.size()])

static func _kind_for(c, day: int) -> String:
	var crisis := int(c.d.get("crisis", 0))
	if crisis == 1:
		return "water"
	if crisis == 2:
		return "power"
	return "grain" if day % 2 == 0 else "injured"

static func _shortage(c) -> int:
	var s = c.s
	var mouths := int(c.staying()) + int(c.supper_cost())
	var food := int(s.stock[0]) + int(s.available(0))
	return maxi(0, mouths - food)

static func _make_job(c, day: int, favor: int) -> Dictionary:
	var kind := ""
	var after := ""
	if day == 3:
		kind = "link"
		after = aftermath(c)
	else:
		kind = _kind_for(c, day)
	var open_at := 52 + int(c.roll("外线/开场/%d" % day, 24))
	var close_at := open_at + 48 + int(c.roll("外线/停留/%d" % day, 24))
	# 前一日攒下的外线信用不是数字摆设：他们愿意多等一会儿。
	if favor > 0:
		var grace := mini(12, favor * 4)
		open_at = maxi(15, open_at - grace)
		close_at = mini(295, close_at + grace)
	var need := 0
	var shortage := _shortage(c)
	if kind == "link":
		if after != "scattered":
			need = mini(1, shortage)
	else:
		need = mini(int(MAX_GAIN.get(kind, 1)), shortage)
	var npc := _npc_for(kind)
	var job := {
		"version": VERSION,
		"day": day,
		"id": ("convoy/%d/link/%s" % [day, after]) if kind == "link" else ("convoy/%d/%s" % [day, kind]),
		"site": _site_for(c, day),
		"kind": kind,
		"after": after,
		"stage": "waiting",
		"open": open_at,
		"close": close_at,
		"need": need,
		"npc": str(npc["role"]),
		"npc_name": str(npc["name"]),
		"npc_mode": str(npc["mode"]),
		"npc_variant": int(c.roll("外线/身份/%d" % day, 5)),
		"npc_id": "convoy/%d/npc" % day,
		"npc_move": "",
		"cargo": _cargo_for(kind, after),
		"cargo_count": _cargo_count(kind, need, after),
		"capacity": 0,
		"carrier": "",
		"companion": false,
		"cart": false,
		"result": "",
		"carried": 0,
		"residue": "",
		"residue_text": "",
		"reply": "",
		"reply_at": -1,
		"reply_sent": false,
		"pending": [],
		"link_day": -1,
	}
	_refresh_transport(c, job)
	return job

static func _refresh_transport(c, conv: Dictionary) -> void:
	conv["companion"] = _has_companion(c)
	conv["cart"] = _has_cart(c)
	conv["capacity"] = capacity(c)
	conv["carrier"] = transport_mode(c)

static func _grant(c, conv: Dictionary, cap: int) -> int:
	var amount := mini(cap, int(conv.get("need", 0)))
	amount = mini(amount, _shortage(c))
	if amount <= 0:
		return 0
	c.s.bag[0] = int(c.s.bag[0]) + amount
	return amount

static func _gain_preview(c, conv: Dictionary, cap: int) -> int:
	var amount := mini(cap, int(conv.get("need", 0)))
	return mini(amount, _shortage(c))

static func _has_resource(c, category: int) -> bool:
	return int(c.s.available(category)) > 0

static func _spend_resource(c, category: int) -> bool:
	if int(c.s.available(category)) <= 0:
		return false
	return bool(c.s.consume_resource(category, false))

static func _has_medicine(c) -> bool:
	return int(c.s.available(1)) > 0 or c.s.items.has(0)

static func _spend_medicine(c) -> bool:
	if int(c.s.available(1)) > 0:
		return bool(c.s.consume_resource(1, false))
	var at: int = c.s.items.find(0)
	if at >= 0:
		c.s.remove_item(at)
		return true
	return false

static func _queue(conv: Dictionary, op: String, n: int) -> void:
	if n <= 0:
		return
	var pending = conv.get("pending", [])
	if not (pending is Array):
		pending = []
		conv["pending"] = pending
	pending.append({"op": op, "n": n})

static func _finish(c, conv: Dictionary, result: String, carried: int, npc_move: String, reply: String) -> void:
	var kind := str(conv.get("kind", ""))
	conv["stage"] = "done"
	conv["result"] = result
	conv["carried"] = carried
	conv["npc_move"] = npc_move
	conv["cargo_count"] = 0
	conv["residue"] = str(RESIDUES.get(kind, ""))
	conv["residue_text"] = _residue_text(kind, result)
	conv["reply"] = reply
	conv["reply_at"] = int(c.d.get("sec", 0)) + 18 if not reply.is_empty() else -1
	conv["reply_sent"] = reply.is_empty()
	var site := str(conv.get("site", ""))
	if not str(conv["residue_text"]).is_empty():
		c.trace_at(site, str(conv["residue_text"]))
	c.log_line("外线", _result_line(c, conv), false)
	if str(c.d.get("goal", "")) == site:
		c.d["goal"] = "base"
	c.dirty = true

static func _mark_missed(c, conv: Dictionary, quiet: bool) -> void:
	var kind := str(conv.get("kind", ""))
	var site := str(conv.get("site", ""))
	conv["stage"] = "gone"
	conv["result"] = "missed"
	conv["carried"] = 0
	conv["cargo_count"] = 0
	conv["npc_move"] = "away"
	conv["residue"] = str(RESIDUES.get(kind, ""))
	conv["residue_text"] = _residue_text(kind, "missed")
	conv["reply"] = ""
	conv["reply_at"] = -1
	conv["reply_sent"] = true
	if not str(conv["residue_text"]).is_empty():
		c.trace_at(site, str(conv["residue_text"]))
	if not quiet:
		c.log_line("外线", "外线车在%s收摊了。%s" % [str(SITE_NAMES.get(site, site)), str(conv["residue_text"])], false)
		if str(c.d.get("goal", "")) == site:
			c.d["goal"] = "base"
		c.dirty = true

static func _archive(c, conv: Dictionary, hist: Array) -> void:
	if str(conv.get("stage", "")) == "waiting" or str(conv.get("stage", "")) == "open":
		_mark_missed(c, conv, true)
	var entry := {
		"day": int(conv.get("day", -1)),
		"id": str(conv.get("id", "")),
		"site": str(conv.get("site", "")),
		"kind": str(conv.get("kind", "")),
		"after": str(conv.get("after", "")),
		"stage": str(conv.get("stage", "gone")),
		"result": str(conv.get("result", "")),
		"need": int(conv.get("need", 0)),
		"carried": int(conv.get("carried", 0)),
		"residue": str(conv.get("residue", "")),
	}
	hist.append(entry)
	while hist.size() > MAX_HISTORY:
		hist.pop_front()

static func _apply_pending(c, conv: Dictionary) -> void:
	var pending = conv.get("pending", [])
	if not (pending is Array):
		return
	for op in pending:
		if not (op is Dictionary):
			continue
		var what := str(op.get("op", ""))
		var n := maxi(0, int(op.get("n", 0)))
		if what == "favor":
			conv["favor"] = clampi(int(conv.get("favor", 0)) + n, 0, MAX_FAVOR)
		elif what == "release_guest":
			if n > 0:
				c.d["sheltered"] = maxi(0, int(c.d.get("sheltered", 0)) - n)
				c.log_line("油站", "昨天留下的伤员跟着外线车走了。", false)

static func _flush_reply(c, conv: Dictionary, force: bool) -> void:
	if bool(conv.get("reply_sent", false)):
		return
	var text := str(conv.get("reply", ""))
	if text.is_empty():
		conv["reply_sent"] = true
		return
	var at := int(conv.get("reply_at", -1))
	if not force and (at < 0 or int(c.d.get("sec", 0)) < at):
		return
	c.log_line("外线回信", text, false)
	conv["reply_sent"] = true

static func _start_log(c, job: Dictionary) -> void:
	var site_name := str(SITE_NAMES.get(str(job.get("site", "")), str(job.get("site", ""))))
	var open_s := str(c.stamp(int(job.get("open", 0))))
	var close_s := str(c.stamp(int(job.get("close", 0))))
	var line := ""
	if str(job.get("kind", "")) == "link":
		var after := str(job.get("after", ""))
		match after:
			"guided":
				line = "河堤的车灯没白亮。外线车今天停在%s，%s到%s。去把这条线接上。" % [site_name, open_s, close_s]
			"corrected":
				line = "昨夜拦下的假传单有了回音。外线车在%s停到%s，愿意听你们把话说清楚。" % [site_name, close_s]
			"scattered":
				line = "昨夜有人走散。外线车在%s停到%s，说名单上也许还能接回人。" % [site_name, close_s]
			_:
				line = "昨夜没等到车的人还在街上。外线车今天停在%s，%s到%s。" % [site_name, open_s, close_s]
	else:
		var title := str(KIND_TITLES.get(str(job.get("kind", "")), "外线"))
		line = "外线车今天停在%s，%s到%s。%s，需 %d 份。" % [
			site_name, open_s, close_s, title, int(job.get("need", 0)),
		]
	c.log_line("外线", line, false)

static func _open_line(c, conv: Dictionary) -> String:
	var site_name := str(SITE_NAMES.get(str(conv.get("site", "")), str(conv.get("site", ""))))
	return "外线车已在%s停稳，%s收摊。" % [site_name, str(c.stamp(int(conv.get("close", 0))))]

static func _after_open_text(conv: Dictionary) -> String:
	if str(conv.get("kind", "")) == "link":
		return "车手从驾驶室探出头：" + str(AFTER_TITLES.get(str(conv.get("after", "")), "昨夜的事")) + "。"
	return str(KIND_TITLES.get(str(conv.get("kind", "")), "外线")) + "在这儿。"

static func _action_summary(c, conv: Dictionary) -> String:
	var kind := str(conv.get("kind", ""))
	if kind == "link":
		var after := str(conv.get("after", ""))
		if after == "scattered":
			return "要么接上话，要么带人回来；空手接不回人。"
		return "接上话，记下这条外线。"
	var cap := capacity(c)
	var mode := transport_mode(c)
	var need := int(conv.get("need", 0))
	var gain := _gain_preview(c, conv, cap)
	match kind:
		"grain":
			return "缺 %d 份，步行可搬 1、同行 2、三轮 3；当前%s能带回 %d 份。" % [need, _mode_title(mode), gain]
		"water":
			return "缺 %d 份，按运力带回热粥；当前%s能带回 %d 份。" % [need, _mode_title(mode), gain]
		"power":
			return "要一份随身燃料或零件；缺 %d 份口粮。" % need
		"injured":
			return "留药可救；接回油站今夜要多一张床，需同行或三轮。"
	return ""

static func _result_short(conv: Dictionary) -> String:
	var kind := str(conv.get("kind", ""))
	var result := str(conv.get("result", ""))
	var carried := int(conv.get("carried", 0))
	if result == "missed":
		return "错过，%s" % str(conv.get("residue_text", ""))
	if result == "declined":
		return "没有接"
	if result == "recovered":
		return "走散的街坊已接回油站"
	if result == "evacuated":
		return "伤员接回油站，今晚多一张床"
	if result == "linked_guided":
		return "接通了，昨夜带路的人作保"
	if result == "linked_corrected":
		return "接通了，昨夜的更正当了凭据"
	if result == "linked_missed_bus":
		return "接通了，没赶上车的人还在"
	if result == "linked_scattered":
		return "接通了，但走散的人没有回来"
	if kind == "power":
		return "交了%s，外线记下一份情" % ("燃料" if result == "fuel" else "零件")
	if result == "treat":
		return "伤员救下了"
	if carried > 0:
		if kind == "grain":
			return "带回 %d 份口粮" % carried
		if kind == "water":
			return "带回 %d 份热粥" % carried
	return "交接完成"

static func _result_line(c, conv: Dictionary) -> String:
	return "外线交接：" + _result_short(conv) + "。"

static func _residue_text(kind: String, result: String) -> String:
	if result == "missed":
		match kind:
			"link":
				return "粉笔线被雨冲淡了一半，再没人接着画。"
			"grain":
				return "几只空麻袋和车辙留在墙根。"
			"water":
				return "水管盘在墙边，水龙头还在滴。"
			"power":
				return "一只枯电瓶和接线头扔在墙根。"
			"injured":
				return "地上有一片没擦掉的血迹。"
		return "外线车来过的痕迹还在。"
	if result.begins_with("linked") or result == "recovered":
		match kind:
			"link":
				return "粉笔线旁压着一张外线传单。"
			"grain":
				return "空麻袋被风卷到墙根。"
			"water":
				return "接水管留下的一小片湿印。"
			"power":
				return "地上留着一截剪下的电线。"
			"injured":
				return "墙边剩下一圈带血的绷带。"
	if result == "declined":
		return "车辙一直退到巷口。"
	match kind:
		"grain":
			return "空麻袋被风卷到墙根。"
		"water":
			return "接水管留下的一小片湿印。"
		"power":
			return "地上留着一截剪下的电线。"
		"injured":
			return "墙边剩下一圈带血的绷带。"
	return "外线车留下的粉笔线还没被雨冲掉。"

static func _reply_for(kind: String, result: String) -> String:
	if kind == "link":
		if result == "linked_guided":
			return "外线回话说：昨夜的灯认得你们。明早还在这条街。"
		if result == "linked_corrected":
			return "外线回话说：幸亏有人把那张纸拦了下来。明早见。"
		if result == "linked_missed_bus":
			return "外线回话说：下一班车还要两天，先别让人再走散。"
		if result == "linked_scattered":
			return "外线回话说：名单他们带走了，剩下的名字只能等明天。"
		if result == "recovered":
			return "外线回话说：接回来的人今晚有铺。明天他们还会来。"
	if kind == "grain":
		return "外线回话说：搬回去的粮今晚就下锅。"
	if kind == "water":
		return "外线回话说：水接上了，厨房的火没灭。"
	if kind == "power":
		return "外线回话说：电通了。明早车上会多一盏灯。"
	if kind == "injured":
		if result == "treat":
			return "外线回话说：伤者的烧退了，记着这份药。"
		if result == "evacuated":
			return "外线回话说：伤员在油站睡下了，天亮来领他。"
	return ""
