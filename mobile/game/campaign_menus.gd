extends RefCounted

const State = preload("res://game/campaign_state.gd")
const Inventory = preload("res://game/field_inventory.gd")
const District = preload("res://game/district.gd")

static func draw(game, page: String) -> void:
	var ui = game.ui
	var s: State = game.state
	ui.watch_number = s.watch+1
	if page in game.city.Pages.PAGES:
		game.city.Pages.draw(game,page)
		return
	match page:
		"title":
			var street:bool=game.has_save and s.events.has("city")
			var hook:String=game.city.First.return_line(s) if street else game.city.First.INTRO
			ui.menu("余  烬",hook,true)
			if game.has_save:
				game.city.Pages.lead(ui,"continue",("继续　·　回到城南" if street else "继续上次值守") if s.ending.is_empty() else "重听结局　·　"+s.ending)
				ui.option("life_start","街坊生存　·　打开新一局" if s.events.get("heard_intro",false) else "接起第一通呼救　·　新局")
			else:
				game.city.Pages.lead(ui,"life_start","接起第一通呼救")
			if game.has_save and not game.Tapes.recorded(s).is_empty():ui.option("tapes","旧磁带　·　重访一座城")
			ui.option("modes","其他值守")
			ui.option("help","操作与生存")
			ui.option("quit","退出")
		"confirm":
			ui.menu("重新值守","开始新周目会替换当前进度。"+(" 三班之后，去留由你决定。" if game.city.requested else ""))
			ui.option("title","保留进度")
			ui.option("begin","开始新周目")
		"help":
			ui.menu("出门之前","左侧滑动移动，右侧滑动转动视角。点按快速翻找，按住轻翻。慢翻中松手就停。玻璃碎片、脚步和铁罐都会惊动附近的感染者。")
			ui.paragraph("按住聚焦键轻步移动，拖动可以转向。换肩键调整遮挡。街坊生存可以自己安排行程，值守单据只提供情报。后仓可能被洗劫一空，门外的值班栏可以补查。回电台自动交存物资，交班时每位幸存者需要一份口粮。")
			ui.paragraph("电脑可用 WASD 移动、单击锁定视角、左键攻击、E 交互、空格闪避、Tab 打开行囊。倒地后，在同行者赶到时交互自救。")
			ui.paragraph("把物品放进随身格，探索时点左侧名称查看。地图只会记下走过的路，点问号可亲查、派同伴或忽略。派出后不能就地急救。")
			ui.paragraph("标准模式每班十二分钟。收齐记录可在电台守到下一条巡查。带回值守记录，并完成两项街区巡查，夜间即可联络车队。稍晚抵达仍可完成较早的巡查。快速模式每班九十秒，巡查选做。")
			ui.option("back","返回")
		"pause":
			ui.menu("值班行囊", "%s · %s　　生命 %d　感染 %d%%" % [s.NAMES[s.leader],s.ROLES[s.leader],s.hp,s.infection])
			ui.option("field","返回街区")
			if game.city.active():
				if not game.city.First.stage(game).is_empty():ui.option("skip_guide","收起引导　·　自己探索")
				game.city.Pages.lead(ui,"letters","街坊来信　·　看消息和选方向")
			ui.option("map","手绘地图与动静")
			ui.option("journal","值守记录")
			ui.option("pack","背包与装备")
			ui.option("roster","幸存者名册")
			ui.option("camera","画面与镜头")
			ui.option("mute","声音：" + ("关" if game.audio.muted else "开"))
			ui.option("title_save","保存并回到标题")
		"camera":
			var actor=game.survivor
			ui.menu("越肩镜头","按住聚焦可轻步移动，拖动聚焦键可以转向。用换肩键绕过遮挡。电脑用右键聚焦，Q 换肩，M 看地图。")
			ui.option("view","跟随　"+("近景　61° · 1.95 米" if actor.close_view else "宽景　64° · 2.15 米"))
			ui.option("side","视角　"+("左肩" if actor.shoulder_side<0 else "右肩"))
			for group in ["sens","fine"]:
				var amount:float=actor.sensitivity if group=="sens" else actor.focus_sensitivity
				ui.section(("探索转向　" if group=="sens" else "聚焦转向　")+"%d%%"%roundi(amount*100))
				var row:=Inventory.columns(ui,2)
				for k in [-1,1]:
					var button:Button=ui.option(group+"/%.2f"%(k*.1),"放慢　−" if k<0 else "加快　+",false,row)
					button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			ui.option("quality","画面　"+("省电 · 降低分辨率与特效" if game.district.economy else "标准 · 阴影与雨滴"))
			ui.option("reset_view","恢复默认镜头")
			ui.option("pause","返回行囊")
		"map":
			ui.menu("街区手记","")
			ui.map_display(game)
			ui.section("街区手记　/　"+("梧桐里二层" if game.map_floor==1 else "城南地面"))
			ui.paragraph("实线是你走过的路，虚线是同行人回报的路线。问号是听到声音时的大致方向。")
			if game.recon.busy():
				ui.paragraph(game.recon.guidance())
				if game.recon.stage() in ["out","warn"]:
					ui.option("scout/recall","现在召回")
			elif not game.recon.db.self.is_empty():
				ui.option("scout/cancel_self","结束亲查")
			var notes:Array=game.atlas.visible_notes(s.played,game.map_floor)
			for note in notes:
				var age:=floori(s.played-float(note.stamp))
				var pin:Button=ui.option("noise/"+note.key,"？　%s　·　%s"%[note.label,"刚才" if age<2 else "%d 秒前"%age])
				ui.pin_buttons.append(pin)
			if notes.is_empty():
				ui.paragraph("暂时没有新的响声。")
			if not game.recon.db.last.is_empty():
				ui.paragraph("上次记录　"+game.recon.db.last)
			if s.events.atlas.stamp>0:
				ui.paragraph("最后联络　%d 秒前"%floori(s.played-float(s.events.atlas.stamp)))
			if not s.events.atlas.rooms[1].is_empty():
				ui.option("floor","查看地面" if game.map_floor==1 else "翻到二层")
			ui.option("field","收起地图")
			if game.city.active():ui.option("letters","街坊来信　·　选方向")
			ui.option("journal","核对值守记录")
		"noise":
			var note:Dictionary=game.recon.selection
			var who:int=game.buddy_index()
			ui.menu("来向不明",note.label+"　·　人可能已经离开。\n派出同伴后，回来之前没人能就地施救。")
			ui.option("scout/self","自己去看看",game.recon.busy())
			ui.option("scout/send","让"+s.NAMES[who]+"去门外看看" if who>=0 else "没有同行人",who<0 or game.recon.busy() or s.bleed>0 or game.survivor.position.y>2)
			ui.option("scout/pin","记在图上，稍后再看")
			ui.option("scout/ignore","忽略这个响声",game.recon.busy())
			ui.option("map","回到地图")
		"stranger":
			ui.menu("路口的人","「别再靠近。」那人退到雨棚下面，抓紧了衣角。" if game.recon.tracked.kind=="traveller" else "有人靠着墙咳嗽，抬起手，问你还有没有药。")
			ui.option("respond/leave","保持距离，给对方让路")
			ui.option("respond/share","留下一份药",not game.has_resource(1))
			ui.option("respond/closer","走近询问 · 可能受伤")
		"journal":
			if s.endless:
				ui.menu("值守记录", "第 %d 天　完全爆发后\n在队 %d 人　存粮 %d 份" % [s.watch+1,s.living()-game.city.story.d.breaks.size(),s.stock[0]])
				if game.city.active():
					ui.option("letters","街坊来信与去向")
					ui.paragraph(game.city.story.home_line())
					if s.events.city.has("convoy"):ui.paragraph("外线　"+game.city.story.Convoy.note(game.city.story))
				ui.section("今天发生的事")
				for i in range(game.city.story.d.journal.size()-1,-1,-1):
					var msg:Dictionary=game.city.story.d.journal[i]
					ui.paragraph("%s　%s　%s"%[game.city.story.stamp(msg.time),msg.from,msg.text])
				ui.option("pause","返回行囊")
				return
			ui.menu("值守记录", "第 %d 班　%s" % [s.watch+1,s.CHAPTERS[s.watch]])
			if game.city.active():
				ui.option("letters","街坊来信与去向")
				ui.paragraph("单据和巡查都能选做。两份不同的单据可让车队认出你们。")
			ui.section("本班记录")
			if s.watch==0 and not s.papers.has("0:0"):
				ui.paragraph("百货前门临街。顺着东墙的卸货牌绕到背面，也能进店。")
			for k in s.RECORDS[s.watch].size():
				var found := s.papers.has("%d:%d" % [s.watch,k])
				ui.paragraph("%s　%s　%s" % ["✓" if found else "○",s.SIGNS[s.RECORDS[s.watch][k]],s.NOTES[s.watch][k]])
			ui.paragraph("路过门前的值班栏，停留片刻也可核对本班记录。")
			ui.section("巡查呼叫")
			ui.paragraph(game.dispatch_summary())
			var calls := ["护送居民回油站","用一个零件修中继","回收燃料"]
			for i in 3:
				var result := "已完成" if s.events.has(game.dispatch_key(i)) else ("已呼叫" if i<=game.dispatch_index() else "稍后呼叫")
				ui.paragraph("%s　%s天线　·　%s"%[calls[i],District.NAMES[game.dispatch_site(i)],result])
			var scraps:=[]
			for key in s.opened:
				if str(key).begins_with("memory/"):
					scraps.append(s.opened[key])
			if not scraps.is_empty():
				ui.section("街坊遗物　·　%d 件"%scraps.size())
				for text in scraps:
					ui.paragraph(text)
			ui.option("pause","返回行囊")
		"pack": Inventory.pack(ui,s)
		"item":
			Inventory.inspect(ui,s,game.item_slot)
			if game.quick_item:
				ui.option("field","收起，回到街区")
		"swap": Inventory.replace(game)
		"roster":
			ui.menu("幸存者名册","据点内可交接领队和同行人。失联者的名字将留在记录里。")
			for i in s.crew.size():
				var living := bool(s.crew[i].alive)
				var role := "领队" if i==s.leader else ("同行" if i==game.buddy_index() else "留守")
				var away:bool=s.watch==1 and i==int(s.events.get("sent_water",-1))
				if away:
					role="外出送水"
				if game.city.story.absent(i):
					away=true
					role="在外帮忙" if i in game.city.story.d.away else "离队 · "+str(game.city.story.PLACES[game.city.story.worker_site(i)])
				var hungry:=int(s.crew[i].get("missed",0))
				if hungry>0:
					role+=" · 缺餐 %d 次"%hungry
				ui.paragraph("%s　%s　·　%s\n%s" % [s.NAMES[i],s.ROLES[i],role if living else "已失联",s.crew[i].memory])
				if game.at_base() and living and not game.city.story.absent(i):
					ui.option("ration/%d"%i,"本餐优先　"+s.NAMES[i] if int(s.events.ration_first)==i else "优先分给"+s.NAMES[i],int(s.events.ration_first)==i)
				if game.at_base() and living and not game.recon.busy() and not away and i!=s.leader:
					ui.option("lead/%d"%i,"交给%s带队" % s.NAMES[i])
					if i != game.buddy_index():
						ui.option("buddy/%d"%i,"让%s同行" % s.NAMES[i])
			ui.option(game.roster_origin,"返回油站" if game.roster_origin=="base" else "返回行囊")
		"base":
			if game.city.active() and game.city.First.supper(game):return
			ui.menu("城南油站","门窗加固 %d/3　·　医务位%s\n仓库：%s" % [s.boards,"已启用" if s.medbay else "待修复",resource_line(s.stock)])
			ui.option("field","离开电台")
			if not s.home_owned:
				ui.option("claim","接通电台，领取值班绷带")
				if game.city.active():
					ui.paragraph("有人在找一辆三轮车。接班后打开街坊来信，决定要不要回话。")
			else:
				if game.city.active():
					game.city.base_menu(ui)
				else:
					ui.paragraph(game.radio_status()+"\n"+s.ration_status())
					if s.events.no_meal.size()>0:
						ui.paragraph("上次没吃上饭，未能自然恢复　"+"、".join(s.events.no_meal))
					if s.watch==0 and not s.papers.has("0:0"):
						ui.paragraph("上班留言　百货正门常有拖步声。卸货口沿东墙绕，门绳上挂着罐子。")
					if game.can_listen():
						ui.option("tune","守到下一条巡查呼叫　·　推进班次时间")
					if game.recon.busy():
						ui.paragraph("同伴尚未归队，请先接应或从地图召回。")
					ui.option("report","提交本班记录，呼叫车队" if s.watch==2 else "提交本班记录，交班",not s.can_report() or game.recon.busy())
					if s.can_call_early() and not game.recon.busy():
						ui.option("early","提前呼叫 · 耗一份燃料，动静很大")
				ui.option("roster","安排人手与分餐顺序")
				if not game.city.active() and s.watch==1 and not s.events.has("sent_water"):
					ui.option("water","派同伴送水换两份口粮 · 本班独行",s.water_slot()<0 or game.buddy_index()<0 or game.recon.busy())
				ui.option("rest","休整 · 口粮 ×1",int(s.stock[0])<1 or (s.hp>=100 and s.infection==0))
				ui.option("fortify","加固门窗 · 零件 ×1",s.boards>=3 or int(s.stock[2])<1)
				ui.option("power","启动本班泛光灯 · 燃料 ×1",s.events.has("power/%d"%s.watch) or int(s.stock[3])<1)
				ui.option("medbay","设立医务位 · 药品和零件各一",s.medbay or int(s.stock[1])<1 or int(s.stock[2])<1)
				if not s.events.stow.is_empty():
					ui.section("留给据点")
					for i in s.events.stow.size():
						var item:Variant=s.events.stow[i]
						ui.option("retrieve/%d"%i,"取回　"+s.item_title(item),not s.can_carry(item))
				if not s.events.guest_notes.is_empty():
					ui.section("值班留言板")
					ui.paragraph("　·　".join(s.events.guest_notes))
		"chime":
			ui.menu("卸货门","门洞里横着一条棉绳，五只铁罐贴在一起。前街的脚步声隔着一堵墙。")
			ui.option("wrap_chime","用绷带裹住铁罐　·　随身 %d 卷"%s.items.count(0),not s.items.has(0))
			ui.option("drop_chime","扯落铁罐　·　会惊动附近感染者")
			ui.option("field","松手，退回巷里")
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
			ui.paragraph("出门 %d 分 %02d 秒　·　查过 %d 处\n留在据点 %d 人　·　失联 %d 人　·　游民信任 %d" % [int(s.played/60),int(s.played)%60,s.opened.size(),5-lost,lost,s.trust])
			for i in s.crew.size():
				ui.paragraph("%s　%s" % [s.NAMES[i],s.crew[i].memory])
			ui.option("title_save","返回标题")

static func resource_line(list: Array) -> String:
	var words := PackedStringArray()
	for i in list.size():
		words.append("%s %d" % [State.CATEGORIES[i],list[i]])
	return "　".join(words)
