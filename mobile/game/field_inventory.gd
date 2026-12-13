extends RefCounted

const State = preload("res://game/campaign_state.gd")
const Loot = State.Scavenge
const ACCENTS := {"普通":Color("#a1b6ab"),"稀有":Color("#77bbb6"),"罕见":Color("#f1bf70")}
const SIGNS := {"食物":"口粮","饮水":"水","医疗":"急救","衣物":"穿戴","工具":"工具","维修零件":"零件","燃料":"燃料","梗类":"纪念","恶搞类":"玩具","随身必需品":"随身"}
const ICONS := ["医疗","食物","饮水","衣物","工具","维修零件","燃料","梗类","恶搞类","随身必需品"]

static func columns(ui, count: int) -> GridContainer:
	var panel := GridContainer.new()
	panel.columns=count
	panel.add_theme_constant_override("h_separation",5)
	panel.add_theme_constant_override("v_separation",5)
	ui.body.add_child(panel)
	return panel

static func illustration(group: String) -> Texture2D:
	var item:=maxi(0,ICONS.find(group))
	var tile:=AtlasTexture.new()
	tile.atlas=preload("res://assets/street/field_items.png")
	tile.region=Rect2(item%5*144,floori(item/5.0)*112,144,112)
	return tile

static func card(ui, grid: GridContainer, s: State, slot: int, unit: int=0) -> void:
	var taken:=slot>=0
	var button: Button=ui.option("item/%d"%slot,"",not taken,grid)
	button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button.custom_minimum_size=Vector2(0,74)
	if not taken:
		button.add_theme_stylebox_override("disabled",ui.skin(Color("#232922a0"),1,Color("#3d4841")))
		button.alignment=HORIZONTAL_ALIGNMENT_CENTER
		button.text="·"
		return
	var item:Variant=s.items[slot]
	var category:=Loot.category(item) if item is String else "医疗" if item==0 else "随身必需品"
	var grade: String=Loot.Data.GROUPS[Loot.Data.ITEMS[item].group].tier if item is String else "普通"
	var tint:Color=ACCENTS[grade]
	button.add_theme_stylebox_override("normal",ui.skin(Color("#27312ef5").lerp(tint,.055),3,tint))
	button.clip_text=true
	var icon:=TextureRect.new()
	icon.texture=illustration(category)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_top=2
	icon.offset_bottom=-22
	icon.offset_right=-9
	var label:Label=ui.caption(s.item_title(item) if unit==0 else "同件 · ②",15)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top=-25
	label.offset_left=5
	label.offset_right=-3
	var mark:="存" if s.events.reserved.has(slot) else ""
	if Loot.resource(item)==0:
		mark="%d份"%Loot.quantity(item)
	elif Loot.slots(item)>1:
		mark="%d/2"%(unit+1)
	if not mark.is_empty():
		var tag:Label=ui.caption(mark,14,tint)
		button.add_child(tag)
		tag.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		tag.offset_left=-34
		tag.offset_top=3

static func pack(ui,s: State) -> void:
	ui.menu("值班行囊",s.NAMES[s.leader]+"　/　"+s.ROLES[s.leader]+"　·　"+s.WEAPONS[s.weapon])
	var carried:=[]
	for i in s.CATEGORIES.size():
		carried.append(s.available(i))
	ui.manifest(s.CATEGORIES,carried,s.stock)
	var tip:Label=ui.caption("接触电台时交存口粮、药品、零件、燃料和标记物。记录与地图另存。",16,ui.ASH)
	tip.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	ui.header.add_child(tip)
	ui.section("随身　%d / 2"%s.events.pockets.size())
	var pouch:=columns(ui,2)
	for i in 2:
		card(ui,pouch,s,s.events.pockets[i] if i<s.events.pockets.size() else -1)
	ui.section("背包　%d / 12　　轻触查看"%s.cargo_size())
	var bag:=columns(ui,4)
	for i in s.items.size():
		if not s.events.pockets.has(i):
			for j in Loot.slots(s.items[i]):
				card(ui,bag,s,i,j)
	for i in maxi(0,12-s.cargo_size()):
		card(ui,bag,s,-1)
	ui.section("装备　·　弹药 %d"%int(s.bag[4]))
	for arm in s.arms:
		ui.option("equip/%d"%arm,("使用中　" if s.weapon==int(arm) else "换用　")+s.WEAPONS[arm],s.weapon==int(arm))
	ui.option("pause","返回行囊")

static func inspect(ui,s: State,index: int) -> void:
	var item:Variant=s.items[index]
	var where:bool=s.events.pockets.has(index)
	var hint:=Loot.describe(item) if item is String else "个人用品 · 1 格"
	ui.menu(s.item_title(item),("随身" if where else "背包")+"　/　"+hint)
	var image:=TextureRect.new()
	image.texture=illustration(Loot.category(item) if item is String else "医疗" if item==0 else "随身必需品")
	image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.custom_minimum_size.y=165
	ui.header.add_child(image)
	var effect:=s.item_effect(item)
	ui.section("生命 %d　·　感染 %d%%　·　护具 %d"%[s.hp,s.infection,s.shield])
	if Loot.resource(item)>=0:
		ui.paragraph("回到电台自动交存。"+("够 %d 人吃一餐。"%Loot.quantity(item) if Loot.resource(item)==0 else ""))
	if effect!="带回电台交存":
		ui.option("use",effect)
	var can_move:bool=s.cargo_size()<Loot.SLOT_LIMIT if where else (Loot.slots(item)==1 and s.events.pockets.size()<Loot.POCKET_LIMIT)
	ui.option("pocket","移回背包" if where else "装进随身格" if Loot.slots(item)==1 else "这件衣物需要两格",not can_move)
	if Loot.resource(item)<0:
		ui.option("reserve","取消留给据点" if s.events.reserved.has(index) else "留给据点 · 回台交存")
	ui.option("throw","丢向前方引开动静 · 失去物品")
	ui.option("pack","返回背包")

static func replace(game) -> void:
	var s:State=game.state
	var ui=game.ui
	var incoming:String=s.events.supplies_v2[game.swap_point.id]
	ui.menu("行囊已满",incoming+"　/　"+Loot.describe(incoming))
	ui.option("field","暂时留下，腾出地方再来")
	ui.option("pack","整理行囊")
	ui.section("点选要丢弃的旧物，换取「"+incoming+"」")
	for i in s.items.size():
		var item:Variant=s.items[i]
		var slot:="随身" if s.events.pockets.has(i) else "背包"
		ui.option("swap/%d"%i,"%s　%s　·　%d 格"%[slot,s.item_title(item),Loot.slots(item)],not game.swap_fits(i,incoming))
