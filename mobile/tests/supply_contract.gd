extends SceneTree
const State = preload("res://game/campaign_state.gd")
const Loot = State.Scavenge
var errors:=0
var path := "user://supply_%d.cfg"%Time.get_ticks_usec()

func check(ok:bool, title:String) -> void:
	if ok:
		print("PASS ",title)
	else:
		printerr("FAIL ",title)
		errors+=1

func _initialize() -> void:
	var table:=Loot.Data
	var whitelist:={}
	var categories:={}
	var valid:=true
	for id in table.GROUPS:
		var group:Dictionary=table.GROUPS[id]
		categories[group.category]=true
		var sum:=0
		for item in group.pool:
			sum+=int(group.pool[item])
			valid=valid and not whitelist.has(item) and table.ITEMS[item].group==id
			whitelist[item]=id
		valid=valid and sum<=10000
	check(valid and categories.size()==13 and whitelist.size()==63 and table.GROUPS.size()==36,"物资大类、品阶、权重及白名单互斥")
	var count:=10000
	if "--full" in OS.get_cmdline_user_args():
		count=100000
	var wrong:=0
	var empty_back:=0
	var found_food:=0
	var bodied:=0
	var double_take:=0
	var rare:=0
	var none_market:=0
	var times:=0
	for n in count:
		var s:=State.new()
		s.begin(49001+n)
		var layout:Dictionary=s.events.supplies_v2
		var empty:=true
		var nothing:=true
		for id in table.ROOMS:
			for pick in table.ROOMS[id].points:
				var item:String=layout.get(pick.id,"")
				if item.is_empty():
					continue
				if layout[id] or whitelist[item]!=pick.group:
					wrong+=1
				if item=="步枪":
					rare+=1
					if pick.id!="S14-1":
						wrong+=1
				if id=="S2":
					empty=false
				if id in ["S1","S2","S3"]:
					nothing=false
				if pick.group=="B1":
					bodied+=1
				found_food+=int(table.ITEMS[item].food)
				if n<100:
					s.take_supply(pick.id)
					var before:=s.items.size()
					var old_ammo:=int(s.bag[4])
					s.take_supply(pick.id)
					if before!=s.items.size() or old_ammo!=int(s.bag[4]):
						double_take+=1
					times+=1
		empty_back+=int(empty)
		none_market+=int(nothing)
		if n<100 and empty:
			s.read_record("超市/0","超市",0)
			if not s.papers.has("0:0"): wrong+=1
	print("SAMPLE runs=",count," BACK_EMPTY=",float(empty_back)/count," MARKET_EMPTY=",float(none_market)/count," REMAINS_EMPTY=",1.0-float(bodied)/(4*count)," MEALS=",float(found_food)/count," G3=",float(rare)/count)
	check(wrong==0 and double_take==0 and times>0,"互斥物资与重复搜取、空仓登记")
	check(absf(float(empty_back)/count-.627)<.024 and absf(float(found_food)/count-7.0555)<.22 and absf(float(rare)/count-.0024)<.0023,"周目抽样在预设误差内")
	var state:=State.new()
	state.begin(19)
	state.save_path=path
	var saved:Dictionary=state.events.supplies_v2.duplicate()
	state.items=[0,"豆豉鱼罐头","防雨外套","大瓶净水"]
	state.switch_pocket(1)
	state.switch_pocket(3)
	state.events.reserved.append(2)
	check(state.cargo_size()==3 and not state.switch_pocket(2),"随身格、双格衣物占用")
	state.remove_item(0)
	check(state.events.pockets==[0,2] and state.events.reserved==[1],"删除前项后正确改写格号")
	state.deposit()
	check(state.stock[0]==6 and state.events.stow==["防雨外套"] and state.items==["大瓶净水"],"按人份交存和保留")
	state.items.clear()
	state.events.pockets.clear()
	for i in 14:
		state.carry("半瓶水")
	var once:="S1-1"
	state.events.supplies_v2[once]="小袋苏打饼"
	state.take_supply(once)
	check(not state.opened.has(once) and state.cargo_size()==12 and state.events.pockets.size()==2,"满包不吞搜点")
	state.remove_item(12)
	state.take_supply(once)
	check(state.opened.has(once) and state.items.size()==14,"腾出随身格再搜仍是同一物品")
	state.stock[0]=1
	state.events.ration_first=4
	state.allocate_meals()
	check(state.events.no_meal.size()==4 and not state.events.no_meal.has(state.NAMES[4]),"指定分餐和缺餐后果")
	state.save()
	var restored:=State.new()
	restored.save_path=path
	check(restored.restore() and restored.events==state.events and restored.items==state.items and restored.opened==state.opened,"新档逐项还原")
	state.events={"quick":true}
	state.items=[0,1,3]
	state.opened={"超市/0":true}
	state.save()
	check(restored.restore() and restored.opened.has("S1-1") and restored.events.supplies_v2==saved and restored.use_tool(0)=="恢复生命","旧档柜号迁移和整数道具可用")
	state.events={"quick":false}
	state.items=range(15)
	state.save()
	check(restored.restore() and restored.cargo_size()==12 and restored.events.pockets==[12,13] and restored.events.stow==[14],"旧版超容物品转存电台，不丢失、不复制")
	restored.save()
	check(restored.restore() and restored.items.size()==14 and restored.events.stow==[14],"已迁移的背包不会重复转存")
	for ext in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+ext):
			DirAccess.remove_absolute(path+ext)
	print("SUPPLY_CONTRACT_OK" if errors==0 else "SUPPLY_CONTRACT_FAILED")
	quit(0 if errors==0 else 1)
