extends RefCounted

const State = preload("res://game/campaign_state.gd")
const District = preload("res://game/district.gd")

static func draw(game, page: String) -> void:
	var ui = game.ui
	var s: State = game.state
	ui.watch_number = s.watch+1
	match page:
		"title":
			ui.menu("余  烬", "最后一班车队还在等一个呼号。", true)
			if game.has_save:
				ui.option("continue","继续上次值守" if s.ending.is_empty() else "查看值守结局")
			ui.option("new","标准值守　·　约 30–45 分钟")
			ui.option("quick","快速值守　·　压缩昼夜")
			ui.option("help","操作与生存")
			ui.option("quit","退出")
		"confirm":
			ui.menu("重新值守","开始后会用新的街区物资分布替换本机进度。")
			ui.option("title","保留进度")
			ui.option("begin","开始新周目")
		"help":
			ui.menu("出门之前","左侧滑动移动，右侧滑动转动视角。靠近容器后轻触交互，留在附近直到搜刮结束。开柜、攻击和奔走都会引来感染者。")
			ui.paragraph("电脑可用 WASD 移动、单击锁定视角、左键攻击、E 交互、空格闪避、Tab 打开行囊。倒地后，在同行者赶到时交互自救。")
			ui.paragraph("标准模式每班十二分钟。带回值守记录，并完成两项街区巡查，夜间即可联络车队。稍晚抵达仍可完成较早的巡查。快速模式每班九十秒，巡查选做。")
			ui.option("back","返回")
		"pause":
			ui.menu("值班行囊", "%s · %s　　生命 %d　感染 %d%%" % [s.NAMES[s.leader],s.ROLES[s.leader],s.hp,s.infection])
			ui.option("field","返回街区")
			ui.option("journal","值守记录与方位")
			ui.option("pack","背包与装备")
			ui.option("roster","幸存者名册")
			ui.option("mute","声音：" + ("关" if game.audio.muted else "开"))
			ui.option("title_save","保存并回到标题")
		"journal":
			ui.menu("值守记录", "第 %d 班　%s" % [s.watch+1,s.CHAPTERS[s.watch]])
			ui.section("本班记录")
			for k in s.RECORDS[s.watch].size():
				var found := s.papers.has("%d:%d" % [s.watch,k])
				ui.paragraph("%s　%s　%s" % ["✓" if found else "○",s.SIGNS[s.RECORDS[s.watch][k]],s.NOTES[s.watch][k]])
			ui.section("街区方位")
			for i in District.CENTERS.size():
				var location: Vector3 = District.CENTERS[i]
				ui.paragraph("%s　%s" % [s.SIGNS[District.NAMES[i]],game.bearing(location)])
			ui.section("巡查呼叫")
			ui.paragraph(game.dispatch_summary())
			var calls := ["护送居民回油站","用一个零件修中继","回收燃料"]
			for i in 3:
				var result := "已完成" if s.events.has(game.dispatch_key(i)) else ("已呼叫" if i<=game.dispatch_index() else "稍后呼叫")
				ui.paragraph("%s　%s天线　·　%s"%[calls[i],District.NAMES[game.dispatch_site(i)],result])
			ui.option("pause","返回行囊")
		"pack":
			ui.menu("背包与装备",s.NAMES[s.leader]+"　·　"+s.ROLES[s.leader])
			ui.manifest(s.CATEGORIES,s.bag,s.stock)
			ui.section("随身武器")
			for arm in s.arms:
				ui.option("equip/%d"%arm,("已装备　" if s.weapon==int(arm) else "装备　")+str(s.WEAPONS[int(arm)]),s.weapon==int(arm))
			if not s.items.is_empty():
				ui.section("携带物品")
				var unique := {}
				for index in s.items.size():
					var id := int(s.items[index])
					if unique.has(id):
						continue
					unique[id] = true
					ui.option("item/%d"%index,"%s ×%d　·　%s" % [s.TOOLS[id],s.items.count(id),s.TOOL_HINT[id]])
			ui.option("pause","返回行囊")
		"item":
			var item := int(s.items[game.item_slot])
			ui.menu(str(s.TOOLS[item]), "随身数量　× %d"%s.items.count(item))
			ui.option("use",str(s.TOOL_HINT[item]))
			ui.option("throw","抛出，吸引前方感染者")
			ui.option("pack","放回背包")
		"roster":
			ui.menu("幸存者名册","据点内可交接领队和同行人。失联者的名字将留在记录里。")
			for i in s.crew.size():
				var living := bool(s.crew[i].alive)
				var role := "领队" if i==s.leader else ("同行" if i==game.buddy_index() else "留守")
				ui.paragraph("%s　%s　·　%s\n%s" % [s.NAMES[i],s.ROLES[i],role if living else "已失联",s.crew[i].memory])
				if game.at_base() and living and i!=s.leader:
					ui.option("lead/%d"%i,"交给%s带队" % s.NAMES[i])
					if i != game.buddy_index():
						ui.option("buddy/%d"%i,"让%s同行" % s.NAMES[i])
			ui.option(game.roster_origin,"返回油站" if game.roster_origin=="base" else "返回行囊")
		"base":
			ui.menu("城南油站","门窗加固 %d/3　·　医务位%s\n仓库：%s" % [s.boards,"已启用" if s.medbay else "待修复",resource_line(s.stock)])
			ui.option("field","离开电台")
			if not s.home_owned:
				ui.option("claim","接通值班电台，占领据点")
			else:
				ui.paragraph(game.radio_status())
				ui.option("report","提交本班记录，呼叫车队" if s.watch==2 else "提交本班记录，交班",not s.can_report())
				ui.option("rest","休整 · 口粮 ×1",int(s.stock[0])<1 or (s.hp>=100 and s.infection==0))
				ui.option("fortify","加固门窗 · 零件 ×1",s.boards>=3 or int(s.stock[2])<1)
				ui.option("power","启动本班泛光灯 · 燃料 ×1",s.events.has("power/%d"%s.watch) or int(s.stock[3])<1)
				ui.option("medbay","设立医务位 · 药品和零件各一",s.medbay or int(s.stock[1])<1 or int(s.stock[2])<1)
				ui.option("roster","分配幸存者")
		"event":
			var ev: int = game.event_type()
			var titles := ["货架后的求救", "夜莺路牌", "路过的尸群", "失落的补给袋"]
			var lines := ["黑暗中有人要一份药，声音在发抖。", "游民把手放在车门上，等你先开口。", "路口传来杂乱的拖步声，人群正在靠近。", "路边挂着补给袋。拉开扣环会让铁架倒下。"]
			ui.menu(titles[ev],lines[ev])
			for i in 2:
				var labels := [["留下药品，结交巡夜人","记下位置，绕开"],["分享一份口粮，换回情报","绕过路牌"],["等待尸群经过","引走尸群，找物资"],["取走物资","留下记号，安静离开"]]
				var locked: bool = (ev==0 and i==0 and not game.has_resource(1)) or (ev==1 and i==0 and not game.has_resource(0))
				ui.option("event/%d"%i,labels[ev][i],locked)
			ui.option("field","稍后再决定")
		"knock":
			ui.menu("夜里的门", "电台亮起时，有人在拍油站的卷闸。辨认近处的脚步。")
			ui.paragraph("四下脚步等距停住，接着是两声敲击。" if game.guest_is_human() else "拖行声忽快忽慢，铁皮上留下一串刮擦声。")
			ui.option("gate/1","拉开门，接应来人")
			ui.option("gate/0","扣住门闩，隔门守候")
			ui.option("field","先回到院里")
		"loss":
			ui.menu("无线电静默",game.loss_message)
			ui.option("field","由幸存者接班")
		"ending":
			var lost := 0
			for person in s.crew:
				if not bool(person.alive):
					lost+=1
			var story := "收音机里传来回答。城南的门灯还亮着，车队知道了你们的位置。" if s.ending=="守住频段" else "最后一个呼号消失在静电声里。"
			ui.menu(s.ending,story)
			ui.paragraph("出门 %d 分 %02d 秒　·　搜过 %d 个容器\n留在据点 %d 人　·　失联 %d 人　·　游民信任 %d" % [int(s.played/60),int(s.played)%60,s.opened.size(),5-lost,lost,s.trust])
			for i in s.crew.size():
				ui.paragraph("%s　%s" % [s.NAMES[i],s.crew[i].memory])
			ui.option("title_save","返回标题")

static func resource_line(list: Array) -> String:
	var words := PackedStringArray()
	for i in list.size():
		words.append("%s %d" % [State.CATEGORIES[i],list[i]])
	return "　".join(words)
