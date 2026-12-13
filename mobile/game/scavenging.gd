extends RefCounted

const Data = preload("res://game/supply_table.gd")
const SLOT_LIMIT := 12
const POCKET_LIMIT := 2
const RESOURCE := {"食物":0, "医疗":1, "维修零件":2, "燃料":3, "弹药":4}
const ARM := {"木棒":4, "旧钢管":0, "短柄斧":2, "手枪":5, "步枪":6}
const MIGRATION := {
	"加油站":["S8"], "超市":["S1","S2"], "公寓":["S10","S11","S12"],
	"便利店":["S4","S5"], "诊所":["S6","S7"], "路障":["S13","S14","S15"]
}

static func roll(world: int, key: String) -> int:
	# 对相邻编号做一次混合，避免同房搜点共用一次随机数。
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%d" % [key,world])
	return rng.randi_range(0,9999)

static func layout(world: int) -> Dictionary:
	var result := {}
	for room_id: String in Data.ROOMS:
		var room: Dictionary = Data.ROOMS[room_id]
		var cleared := roll(world,room_id+"/room") < int(room.empty)
		result[room_id] = cleared
		for point: Dictionary in room.points:
			var key := str(point.id)
			if roll(world,key+"/present") >= int(point.chance):
				continue
			result[key] = ""
			if cleared:
				continue
			var remaining := roll(world,key+"/contents")
			var pool: Dictionary = Data.GROUPS[point.group].pool
			for item: String in pool:
				remaining -= int(pool[item])
				if remaining < 0:
					result[key] = item
					break
	return result

static func migrate(opened: Dictionary) -> void:
	# 历史柜子按原地标和次序各抵扣一个新搜点。任务凭证在独立的字段内保存。
	for site: String in MIGRATION:
		var ids := []
		for room in MIGRATION[site]:
			for point in Data.ROOMS[room].points:
				ids.append(point.id)
		for i in ids.size():
			if opened.has("%s/%d" % [site,i]):
				opened[ids[i]] = "旧档已查"

static func category(item: Variant) -> String:
	if item is not String:
		return "随身物品"
	return Data.GROUPS[Data.ITEMS[item].group].category

static func slots(item: Variant) -> int:
	return 2 if category(item)=="衣物" and item not in ["旧手套","旧围巾"] else 1

static func quantity(item: Variant) -> int:
	if item is not String:
		return 0
	var portions := int(Data.ITEMS[item].food)
	if portions>0:
		return portions
	return int({"小份弹药":2,"封存弹药包":3,"完好燃料桶":2}.get(item,1))

static func resource(item: Variant) -> int:
	if item is String and int(Data.ITEMS[item].food)>0:
		return 0
	return int(RESOURCE.get(category(item),-1))

static func effect(item: String) -> String:
	if resource(item)==0:
		return "吃一份 · 恢复 12 生命"
	if item=="半瓶水" or category(item)=="饮水":
		return "饮用 · 缓解感染"
	if item=="单片创可贴" or category(item)=="医疗":
		return "处理伤口"
	if item=="折叠口罩" or category(item)=="衣物":
		return "穿戴 · 减轻受伤"
	if item in ["手电筒","手摇工作灯"]:
		return "照亮周围"
	if item in ["短胶带","活动扳手","便携检修表"]:
		return "修补随身护具"
	if category(item)=="梗类":
		return "收藏到值班留言板"
	if category(item)=="恶搞类":
		return "拨弄出声 · 吸引附近动静"
	if item=="粉笔头":
		return "标记脚下位置"
	return "带回电台交存"

static func describe(item: String) -> String:
	var row: Dictionary = Data.ITEMS[item]
	var rule: Dictionary = Data.GROUPS[row.group]
	var title := "%s · %s · %d 格" % [rule.category,rule.tier,slots(item)]
	if int(row.food)>0:
		title += " · %d 人份" % int(row.food)
	return title
