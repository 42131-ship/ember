extends RefCounted

const Scavenge = preload("res://game/scavenging.gd")
const SAVE_VERSION := 1
const DISTRICT_PATH := "user://ember_district_v1.cfg"
const ENDLESS_PATH := "user://ember_endless_v1.cfg"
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
var stock: Array = [4, 1, 0, 0, 0]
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
# 模式和槽位由入口指定，绝不从存档覆盖。
var save_path := DISTRICT_PATH
var endless := false
var slot_notice := ""

func is_final_watch() -> bool:
	return not endless and watch == CHAPTERS.size() - 1

func begin(new_seed: int) -> void:
	seed_value = new_seed
	prepare_district()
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
	if endless or events.has("city"):
		return 300.0
	return 90.0 if bool(events.get("quick",false)) else WATCH_SECONDS

func can_report() -> bool:
	if not ending.is_empty():
		return false
	if endless or events.has("city"):
		return home_owned and clock>=258.0
	var enough_patrols := bool(events.get("quick",false)) or patrol_count()>=2
	return home_owned and ready_to_report() and enough_patrols and (clock >= watch_seconds() * .86 or events.has("early/%d"%watch))

func patrol_count() -> int:
	var count:=0
	for i in 3:
		if events.has("dispatch/%d/%d"%[watch,i]):
			count+=1
	return count

func needed() -> String:
	if endless:
		return "第 %d 天 · 回油站分晚饭" % (watch+1) if can_report() else "第 %d 天 · 收听街坊来信" % (watch+1)
	for index in RECORDS[watch].size():
		if not papers.has(str(watch) + ":" + str(index)):
			return "%s · 寻找%s" % [SIGNS[RECORDS[watch][index]], NOTES[watch][index]]
	return "返回加油站，在电台提交记录"

func ready_to_report() -> bool:
	if endless or events.has("city"):
		return true
	for index in RECORDS[watch].size():
		if not papers.has(str(watch) + ":" + str(index)):
			return false
	return true

func prepare_district() -> void:
	if not events.has("supplies_v2"):
		Scavenge.migrate(opened)
		events["supplies_v2"]=Scavenge.layout(seed_value)
		events["pockets"]=[]
		events["reserved"]=[]
		events["stow"]=[]
		events["no_meal"]=[]
		events["chalk"]=[]
		events["guest_notes"]=[]
		events["ration_first"]=-1
		# 旧档允许无限堆放道具。先填背包和随身格，溢出物去电台暂存。
		var previous:=items.duplicate()
		items.clear()
		for item in previous:
			if not carry(item):
				events.stow.append(item)

func can_carry(item: Variant) -> bool:
	return cargo_size()+Scavenge.slots(item)<=Scavenge.SLOT_LIMIT or (Scavenge.slots(item)==1 and events.pockets.size()<Scavenge.POCKET_LIMIT)

func carry(item: Variant) -> bool:
	if not can_carry(item):
		return false
	if cargo_size()+Scavenge.slots(item)>Scavenge.SLOT_LIMIT:
		events.pockets.append(items.size())
	items.append(item)
	return true

func water_slot() -> int:
	for i in items.size():
		if Scavenge.category(items[i])=="饮水" or item_title(items[i]) in ["半瓶水","水瓶"]:
			return i
	return -1

func item_effect(item: Variant) -> String:
	return str(TOOL_HINT[int(item)]) if item is int else Scavenge.effect(str(item))

func cargo_size() -> int:
	var total := 0
	for i in items.size():
		if not events.pockets.has(i):
			total+=Scavenge.slots(items[i])
	return total

func item_title(item: Variant) -> String:
	return str(TOOLS[int(item)]) if item is int else str(item)

func available(category: int) -> int:
	var count := int(bag[category])
	for item in items:
		if Scavenge.resource(item)==category:
			count+=Scavenge.quantity(item)
	return count

func remove_item(index: int) -> void:
	items.remove_at(index)
	for key in ["pockets","reserved"]:
		var slots: Array = events[key]
		slots.erase(index)
		for i in slots.size():
			if int(slots[i])>index:
				slots[i]=int(slots[i])-1

func consume_resource(category: int, warehouse: bool) -> bool:
	if int(bag[category])>0:
		bag[category]=int(bag[category])-1
		return true
	for i in items.size():
		if Scavenge.resource(items[i])==category:
			bag[category]=int(bag[category])+Scavenge.quantity(items[i])-1
			remove_item(i)
			return true
	if warehouse and int(stock[category])>0:
		stock[category]=int(stock[category])-1
		return true
	return false

func switch_pocket(index: int) -> bool:
	var cost := Scavenge.slots(items[index])
	if events.pockets.has(index):
		if cargo_size()+cost>Scavenge.SLOT_LIMIT:
			return false
		events.pockets.erase(index)
	elif cost==1 and events.pockets.size()<Scavenge.POCKET_LIMIT:
		events.pockets.append(index)
	else:
		return false
	return true

func take_supply(id: String) -> String:
	if opened.has(id) or not events.supplies_v2.has(id):
		return "这里已经查过。"
	var item := str(events.supplies_v2[id])
	if item.is_empty():
		opened[id]="空"
		return "衣袋里只有碎纸。" if id in ["S3-1","S24-1","S25-1","S26-1"] else "已经被翻过了。"
	if Scavenge.ARM.has(item):
		var arm := int(Scavenge.ARM[item])
		if not arms.has(arm):
			arms.append(arm)
		opened[id]=item
		return "登记装备 · "+item
	if Scavenge.category(item)=="弹药":
		bag[4]=int(bag[4])+Scavenge.quantity(item)
	elif not carry(item):
		return "背包已满 · %s 留在原处，整理后可再来。" % item
	opened[id]=item
	return "找到 "+item+"　"+Scavenge.describe(item)

func read_record(id: String, place: String, shift: int) -> String:
	if shift < 0 or shift >= RECORDS.size() or (endless and shift != watch):
		return ""
	var index: int = RECORDS[shift].find(place)
	if index<0:
		return ""
	var key := "%d:%d"%[shift,index]
	opened[id]="记录"
	if papers.has(key):
		return "这条消息已经记下。"
	papers[key]=true
	return "记下了 · "+str(NOTES[shift][index])

func living() -> int:
	var count := 0
	for person in crew:
		if person.alive:
			count+=1
	return count

func meal_order() -> Array:
	var order := []
	for i in crew.size():
		if crew[i].alive and (not events.has("city") or not i in events.city.breaks):
			order.append(i)
	order.sort_custom(func(a,b): return int(crew[a].get("missed",0))>int(crew[b].get("missed",0)))
	var first := int(events.get("ration_first",-1))
	if order.has(first):
		order.erase(first)
		order.push_front(first)
	return order

func ration_status() -> String:
	var order := meal_order()
	var left_out := PackedStringArray()
	for slot in range(int(stock[0]),order.size()):
		left_out.append(NAMES[order[slot]])
	if left_out.is_empty():
		return "够全员这一餐，剩 %d 份" % (int(stock[0])-order.size())
	return "照现在分餐，%s 会挨饿" % "、".join(left_out)

func allocate_meals() -> void:
	var order := meal_order()
	events.ration_first=-1
	events.no_meal.clear()
	for i in order:
		if int(stock[0])>0:
			stock[0]=int(stock[0])-1
			crew[i].missed=0
		else:
			crew[i].missed=int(crew[i].get("missed",0))+1
			events.no_meal.append(NAMES[i])
	events["meals/%d"%watch]=events.no_meal.duplicate()

func can_call_early() -> bool:
	if endless or events.has("city"):
		return false
	return home_owned and ready_to_report() and patrol_count()>=2 and not can_report() and int(stock[3])>0

func use_supply(slot: int) -> String:
	var item := str(items[slot])
	var effect := Scavenge.effect(item)
	match effect:
		"吃一份 · 恢复 12 生命":
			hp=mini(100,hp+12)
			bag[0]=int(bag[0])+Scavenge.quantity(item)-1
		"饮用 · 缓解感染": infection=maxi(0,infection-12)
		"处理伤口": hp=mini(100,hp+(32 if item=="完好急救包" else 17))
		"穿戴 · 减轻受伤","修补随身护具": shield=mini(4,shield+2)
		"照亮周围": lamp=105
		"收藏到值班留言板": events.guest_notes.append(item)
		"标记脚下位置": events.chalk.append(position)
		"拨弄出声 · 吸引附近动静": pass
		_: return effect
	remove_item(slot)
	return effect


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
	if items[slot] is String:
		return use_supply(slot)
	var item := int(items[slot])
	remove_item(slot)
	match str(TOOL_HINT[item]):
		"恢复生命": hp = mini(100, hp + 28)
		"降低感染": infection = maxi(0, infection - 28)
		"加固护具": shield = mini(3, shield + 2)
		"照亮周围": lamp = 90.0
	return str(TOOL_HINT[item])

func deposit() -> void:
	for i in range(items.size()-1,-1,-1):
		var category := Scavenge.resource(items[i])
		if category>=0:
			stock[category]=int(stock[category])+Scavenge.quantity(items[i])
			remove_item(i)
		elif events.reserved.has(i):
			events.stow.append(items[i])
			remove_item(i)
	for index in bag.size():
		stock[index] = int(stock[index]) + int(bag[index])
		bag[index] = 0

func record_leader() -> void:
	crew[leader]["hp"] = hp
	crew[leader]["infection"] = infection

func select_leader(index: int) -> bool:
	if events.has("city") and (index in events.city.away or index in events.city.breaks):
		return false
	if index < 0 or index >= crew.size() or not bool(crew[index].alive):
		return false
	record_leader()
	leader = index
	hp = int(crew[index].hp)
	infection = int(crew[index].infection)
	return true

func lose_leader() -> void:
	crew[leader]["alive"] = false
	crew[leader]["memory"] = "在第 %d 天失联" % (watch+1) if endless else "在%s的值守中失联" % CHAPTERS[watch]
	crew[leader]["hp"] = 0
	bleed = 0.0
	bag = [0, 0, 0, 0, 0]
	items.clear()
	events.pockets.clear()
	events.reserved.clear()
	shield=0
	lamp=0
	for index in crew.size():
		if bool(crew[index].alive) and (not events.has("city") or index not in events.city.away and index not in events.city.breaks and not (watch==1 and index==int(events.get("sent_water",-1)))):
			leader = index
			hp = int(crew[index].hp)
			infection = int(crew[index].infection)
			position = preload("res://game/refuge.gd").SPAWN if events.has("city") else Vector3(0, 0.08, 43)
			return
	ending = "失联"

func report() -> bool:
	if not can_report():
		return false
	deposit()
	allocate_meals()
	if not endless:
		crew[leader]["memory"] = "带回了" + str(NOTES[watch][-1])
	if is_final_watch():
		ending = "守住频段"
	else:
		watch += 1
		clock = 0.0
		record_leader()
		for person in crew:
			if person.alive and int(person.get("missed",0))==0:
				person.hp=mini(100,int(person.hp)+(35 if medbay else 15))
				person.infection=maxi(0,int(person.infection)-(25 if medbay else 5))
		hp=crew[leader].hp
		infection=crew[leader].infection
	return true

func save() -> Error:
	record_leader()
	if endless and not events.has("city"):
		return ERR_INVALID_DATA
	if not endless and watch not in range(CHAPTERS.size()):
		return ERR_INVALID_DATA
	var file := ConfigFile.new()
	file.set_value("存档", "version", SAVE_VERSION)
	for key in keys():
		file.set_value("街区", key, get(key))
	var temp := save_path + ".tmp"
	var error := file.save(temp)
	if error != OK:
		return error
	var check := ConfigFile.new()
	if check.load(temp) != OK or not _candidate_valid(check):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
		return ERR_FILE_CORRUPT
	var backup := save_path + ".bak"
	var rotate := false
	if FileAccess.file_exists(save_path):
		var main := ConfigFile.new()
		rotate = main.load(save_path) == OK and _candidate_valid(main)
	if rotate:
		error = DirAccess.rename_absolute(save_path, backup)
		if error != OK:
			return error
	error = DirAccess.rename_absolute(temp, save_path)
	if error != OK and FileAccess.file_exists(backup):
		DirAccess.rename_absolute(backup, save_path)
	return error

func restore() -> bool:
	slot_notice = ""
	var found_any := false
	for path in [save_path, save_path + ".bak"]:
		var file := ConfigFile.new()
		if not FileAccess.file_exists(path):
			continue
		found_any = true
		if file.load(path) != OK or not _candidate_valid(file):
			continue
		for key in keys():
			set(key, file.get_value("街区", key))
		prepare_district()
		if path == save_path + ".bak":
			slot_notice = "主档有误，已从备份恢复到上一个检查点。"
		return true
	if found_any:
		slot_notice = "存档读取失败，可重新开始。" if endless else ""
	return false

func _candidate_valid(file: ConfigFile) -> bool:
	if file.get_value("存档", "version", -1) != SAVE_VERSION:
		return false
	for key in keys():
		if not file.has_section_key("街区", key) or typeof(file.get_value("街区", key)) != typeof(get(key)):
			return false
	var saved_crew: Array = file.get_value("街区", "crew")
	var saved_watch: int = int(file.get_value("街区", "watch"))
	if saved_crew.size() != 5 or int(file.get_value("街区", "leader")) not in range(5):
		return false
	if not endless:
		return saved_watch in range(CHAPTERS.size())
	if saved_watch < 0 or saved_watch > 10000:
		return false
	var ev: Dictionary = file.get_value("街区", "events")
	if not ev.get("city") is Dictionary:
		return false
	var city: Dictionary = ev.city
	if int(city.get("shift", -1)) != saved_watch:
		return false
	if not city.get("plans") is Array or city.plans.size() != 3:
		return false
	if saved_watch >= 3:
		if not city.get("today") is Dictionary or int(city.today.get("day", -1)) != saved_watch:
			return false
		if not city.get("convoy") is Dictionary:
			return false
	return true

func keys() -> Array:
	return ["seed_value", "watch", "clock", "played", "leader", "crew", "bag", "stock",
		"opened", "papers", "events", "items", "arms", "weapon", "medbay", "boards", "trust",
		"home_owned", "ending", "hp", "infection", "bleed", "shield", "lamp", "position", "angle"]
