extends RefCounted

const SAVE_VERSION := 1
const WATCH_SECONDS := 720.0
const NAMES := ["梁野", "苏晚", "周桥", "鲁青", "沈老师"]
const ROLES := ["骑手", "护士", "汽修工", "保安", "退休教师"]
const MODELS := ["rider", "nurse", "mechanic", "guard", "teacher"]
const WEAPONS := ["钢管", "撬棍", "短柄斧", "扳手", "木棒", "手枪", "步枪"]
const REACH := [1.9, 2.1, 1.65, 1.5, 2.35, 18.0, 28.0]
const DAMAGE := [2, 2, 4, 3, 2, 4, 6]
const COOLDOWN := [0.52, 0.62, 0.86, 0.68, 0.77, 0.40, 0.27]
const CATEGORIES := ["口粮", "药品", "零件", "燃料", "弹药"]
const CHAPTERS := ["让加油站重新亮灯", "找回失联频段", "接最后一班电台"]
const RECORDS := [
	["超市", "诊所"], ["公寓", "便利店", "路障"], ["超市", "公寓", "诊所", "路障"]
]
const SIGNS := {"超市":"兴隆百货","公寓":"梧桐里","便利店":"二十四时便利","诊所":"康宁社区卫生站","路障":"城南公路养护站","加油站":"城南油站"}
const NOTES := [
	["配给单", "急救箱钥匙"], ["值守名册", "接收机芯", "线圈"], ["水箱封条", "楼顶频率表", "冷链标签", "通行呼号"]
]
const TOOLS := ["绷带", "水瓶", "手摇灯", "药盒", "发条钟", "旧玩具", "修补胶", "净水片",
	"热敷袋", "哨子", "口粮罐", "荧光棒", "护腕", "止痛贴", "收音机"]
const TOOL_HINT := ["恢复生命", "降低感染", "照亮周围", "恢复生命", "延缓追击", "延缓追击", "加固护具",
	"降低感染", "恢复生命", "延缓追击", "恢复生命", "照亮周围", "加固护具", "恢复生命", "延缓追击"]

var seed_value := 0
var watch := 0
var clock := 0.0
var played := 0.0
var leader := 0
var crew: Array = []
var bag: Array = [0, 0, 0, 0, 0]
var stock: Array = [1, 1, 0, 0, 5]
var opened: Dictionary = {}
var papers: Dictionary = {}
var events: Dictionary = {}
var items: Array = []
var arms: Array = [0]
var weapon := 0
var medbay := false
var boards := 0
var trust := 0
var home_owned := false
var ending := ""
var hp := 100
var infection := 0
var bleed := 0.0
var shield := 0
var lamp := 0.0
var position := Vector3(0, 0.08, 43)
var angle := 0.0
var save_path := "user://ember_district_v1.cfg"

func begin(new_seed: int) -> void:
	seed_value = new_seed
	crew.clear()
	for index in NAMES.size():
		crew.append({"alive": true, "hp": 100, "infection": 0, "memory": "刚抵达据点"})

func phase() -> int:
	var time := clock / watch_seconds()
	if time < 0.08:
		return 0
	if time < 0.55:
		return 1
	if time < 0.74:
		return 2
	return 3

func watch_seconds() -> float:
	return 90.0 if bool(events.get("quick",false)) else WATCH_SECONDS

func can_report() -> bool:
	var enough_patrols := bool(events.get("quick",false)) or patrol_count()>=2
	return home_owned and ready_to_report() and enough_patrols and clock >= watch_seconds() * .86

func patrol_count() -> int:
	var count:=0
	for i in 3:
		if events.has("dispatch/%d/%d"%[watch,i]):
			count+=1
	return count

func needed() -> String:
	for index in RECORDS[watch].size():
		if not papers.has(str(watch) + ":" + str(index)):
			return "%s · 寻找%s" % [SIGNS[RECORDS[watch][index]], NOTES[watch][index]]
	return "返回加油站，在电台提交记录"

func ready_to_report() -> bool:
	for index in RECORDS[watch].size():
		if not papers.has(str(watch) + ":" + str(index)):
			return false
	return true

func find_cache(id: String, place: String, category: int, special: bool) -> String:
	if opened.has(id):
		return "容器已空"
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%s" % [seed_value, id])
	var roll := rng.randf() + (0.12 if phase() == 3 else 0.0)
	if int(stock[category])+int(bag[category])<=1:
		roll+=.055
	var tier := 4 if roll > 0.95 else (3 if roll > 0.78 else (2 if roll > 0.49 else 1))
	var rare_key := "稀有缓存/%d"%watch
	if int(events.get("连续普通",0))>=6:
		tier=maxi(3,tier)
	if tier==4:
		if int(events.get(rare_key,0))>=2:
			tier=3
		else:
			events[rare_key]=int(events.get(rare_key,0))+1
	events["连续普通"]=0 if tier>=3 else int(events.get("连续普通",0))+1
	var amount := rng.randi_range(1, 2) + tier - 1
	if leader==2 and category==2:
		amount+=1
	bag[category] = int(bag[category]) + amount
	var tool := rng.randi_range(0, TOOLS.size() - 1)
	items.append(tool)
	opened[id] = tier
	var msg := "L%d · %s ×%d · %s" % [tier,CATEGORIES[category], amount, TOOLS[tool]]
	if special:
		# 同一地点的不同班次留有不同任务柜，先发现的线索一直保留。
		for shift in RECORDS.size():
			var index: int = RECORDS[shift].find(place)
			var key := "%d:%d" % [shift, index]
			if index >= 0 and id.ends_with("/" + str(shift)) and not papers.has(key):
				papers[key] = true
				msg += " · " + str(NOTES[shift][index])
	var unlock := -1
	match place:
		"超市": unlock = 4
		"诊所": unlock = 3
		"公寓": unlock = 1
		"便利店": unlock = 2
		"路障": unlock = 5 if not arms.has(5) else 6
	if unlock >= 0 and not arms.has(unlock):
		arms.append(unlock)
		msg += " · " + str(WEAPONS[unlock])
	return msg

func consume_ammo() -> bool:
	if int(bag[4]) > 0:
		bag[4] = int(bag[4]) - 1
	else:
		return false
	return true

func load_ammo() -> void:
	var rounds := mini(maxi(0,14-int(bag[4])),int(stock[4]))
	bag[4]=int(bag[4])+rounds
	stock[4]=int(stock[4])-rounds

func use_tool(slot: int) -> String:
	if slot < 0 or slot >= items.size():
		return ""
	var item := int(items[slot])
	items.remove_at(slot)
	match str(TOOL_HINT[item]):
		"恢复生命": hp = mini(100, hp + 28)
		"降低感染": infection = maxi(0, infection - 28)
		"加固护具": shield = mini(3, shield + 2)
		"照亮周围": lamp = 90.0
	return str(TOOL_HINT[item])

func deposit() -> void:
	for index in bag.size():
		stock[index] = int(stock[index]) + int(bag[index])
		bag[index] = 0

func record_leader() -> void:
	crew[leader]["hp"] = hp
	crew[leader]["infection"] = infection

func select_leader(index: int) -> bool:
	if index < 0 or index >= crew.size() or not bool(crew[index].alive):
		return false
	record_leader()
	leader = index
	hp = int(crew[index].hp)
	infection = int(crew[index].infection)
	return true

func lose_leader() -> void:
	crew[leader]["alive"] = false
	crew[leader]["memory"] = "在%s的值守中失联" % CHAPTERS[watch]
	crew[leader]["hp"] = 0
	bleed = 0.0
	bag = [0, 0, 0, 0, 0]
	items.clear()
	shield=0
	lamp=0
	for index in crew.size():
		if bool(crew[index].alive):
			leader = index
			hp = int(crew[index].hp)
			infection = int(crew[index].infection)
			position = Vector3(0, 0.08, 43)
			return
	ending = "失联"

func report() -> bool:
	if not can_report():
		return false
	deposit()
	crew[leader]["memory"] = "带回了" + str(NOTES[watch][-1])
	if watch == CHAPTERS.size() - 1:
		ending = "守住频段"
	else:
		watch += 1
		clock = 0.0
		hp = mini(100, hp + (35 if medbay else 15))
		infection = maxi(0, infection - (25 if medbay else 5))
	return true

func save() -> Error:
	record_leader()
	var file := ConfigFile.new()
	file.set_value("存档", "version", SAVE_VERSION)
	for key in keys():
		file.set_value("街区", key, get(key))
	var temp := save_path + ".tmp"
	var error := file.save(temp)
	if error != OK:
		return error
	var backup := save_path + ".bak"
	if FileAccess.file_exists(save_path):
		error = DirAccess.rename_absolute(save_path, backup)
		if error != OK:
			return error
	error = DirAccess.rename_absolute(temp, save_path)
	if error != OK and FileAccess.file_exists(backup):
		DirAccess.rename_absolute(backup, save_path)
	return error

func restore() -> bool:
	for path in [save_path, save_path + ".bak"]:
		var file := ConfigFile.new()
		if file.load(path) != OK or file.get_value("存档", "version", -1) != SAVE_VERSION:
			continue
		var valid := true
		for key in keys():
			if not file.has_section_key("街区", key) or typeof(file.get_value("街区", key)) != typeof(get(key)):
				valid = false
				break
		if not valid:
			continue
		var saved_crew: Array = file.get_value("街区", "crew")
		if saved_crew.size() != 5 or int(file.get_value("街区", "watch")) not in range(3) or int(file.get_value("街区", "leader")) not in range(5):
			continue
		for key in keys():
			set(key, file.get_value("街区", key))
		return true
	return false

func keys() -> Array:
	return ["seed_value", "watch", "clock", "played", "leader", "crew", "bag", "stock",
		"opened", "papers", "events", "items", "arms", "weapon", "medbay", "boards", "trust",
		"home_owned", "ending", "hp", "infection", "bleed", "shield", "lamp", "position", "angle"]
