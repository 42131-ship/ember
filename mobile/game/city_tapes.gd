extends RefCounted
## 随存档带走最近六段简短的收台记录。重玩时只读取旧局叙述，不拷贝任何物品或属性。
const State=preload("res://game/campaign_state.gd")
const LIMIT:=6

static func recorded(s:State) -> Array:
	return s.events.get("tapes",[])

static func summary(s:State) -> Dictionary:
	var d:Dictionary=s.events.city
	var crew:=PackedStringArray()
	for i in s.crew.size():
		if not s.crew[i].alive:crew.append(State.NAMES[i]+"失联")
		elif i in d.breaks:crew.append(State.NAMES[i]+"另找了去处")
	var family:String={"waiting":"窗口还挂着那条红被单。","home":"两位老人留在油站。","school":"两位老人去了小学。","missing":"屋里的灯灭了。","escort":"老人还在路上。"}[d.couple]
	var bag:String={"right":"饭送到了订餐人手里。","wrong":"饭交错了人。","kept":"那两份饭，留给了油站。","missed":"没人来收饭盒。"}.get(d.lost.verdict,"")
	return {"seed":s.seed_value,"ending":s.ending,"crisis":d.crisis,"family":family,"bag":bag,
		"crew":"五个人都还在。" if crew.is_empty() else "、".join(crew)+"。",
		"radio":d.signal.outcome,"voice":d.journal[-1].text if not d.journal.is_empty() else ""}

static func keep(s:State) -> void:
	if not s.events.has("city") or s.ending.is_empty() or s.events.city.get("archived",false):return
	var entries:Array=recorded(s)
	entries.push_front(summary(s))
	if entries.size()>LIMIT:entries.pop_back()
	s.events.tapes=entries
	s.events.city.archived=true

static func compare(s:State) -> String:
	var current:=summary(s)
	var history:=recorded(s)
	for i in range(1 if s.events.city.get("archived",false) else 0,history.size()):
		var old:Dictionary=history[i]
		if old.seed!=current.seed:continue
		for kind in ["crew","family","bag","radio","ending"]:
			if old[kind]!=current[kind] and old[kind]!="" and current[kind]!="":
				return "上一次　%s\n这一次　%s"%[old[kind],current[kind]]
		return "同一条街，你又做了一次相似的选择。"
	return ""
