extends RefCounted
const Story=preload("res://game/city_story.gd")
const State=preload("res://game/campaign_state.gd")
const Grid=preload("res://game/field_inventory.gd")
const PAGES:=["letters","channel","neighbour","settle","plans","outcome","retell","same","life_help","tapes","repack","first_contact","first_other","modes"]
const MONTH:=["第一天","第二天","第三天"]
const DIRECTION:={"shop":"油站西北，青绿货斗","flat":"东街，红被单下面","kitchen":"油站东北，蓝边碗","clinic":"东街，门口的立牌","base":"油站，雨棚下","market":"百货正门旁","corner":"便利店前街","sewing":"东街 · 裁缝店门前","parcel":"油站东边 · 快递驿站","club":"过卫生站往北","printer":"养护站东侧 · 打印店"}

static func ink_card(ui,container:Control,who:String,text:String,accent:Color) -> void:
	var box:=PanelContainer.new()
	var sheet:StyleBoxFlat=ui.skin(Color("#212b28e6"),2,accent.darkened(.24))
	sheet.content_margin_top=10
	sheet.content_margin_bottom=11
	box.add_theme_stylebox_override("panel",sheet)
	container.add_child(box)
	var stack:=VBoxContainer.new()
	stack.add_theme_constant_override("separation",6)
	box.add_child(stack)
	var source:Label=ui.caption(who,15,accent)
	source.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(source)
	var line:Label=ui.caption(text,18)
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(line)

static func lead(ui,code:String,text:String,off:=false) -> Button:
	var b:Button=ui.option(code,text,off)
	if not off:
		b.add_theme_stylebox_override("normal",ui.skin(Color("#364a40ed"),3,Color("#bdcfa1")))
	return b

static func recent(ui,story:Story,container:Control) -> void:
	if story.d.journal.is_empty():return
	var msg:Dictionary=story.d.journal[-1]
	ink_card(ui,container,story.stamp(msg.time)+"   /   "+msg.from,msg.text,ui.BRASS)

static func status(story:Story) -> String:
	return "%s · %s　%s\n%s"%[MONTH[posmod(story.s.watch,MONTH.size())],story.stamp(story.d.sec),Story.CRISES[story.d.crisis],story.home_line()]

static func caption_for(place:String,story:Story) -> String:
	if place.begins_with("friend"):return State.NAMES[int(place.trim_prefix("friend"))]
	return Story.PLACES.get(place,"街坊")

static func choices(ui,game,place:String) -> void:
	var story:Story=game.city.story
	var d:=story.d
	if place=="radio" and story.s.watch>0:
		ui.paragraph(Story.Cases.note(story))
	if place=="kitchen" and Story.Relief.dry(story):ui.paragraph("停水了。给粥铺带水、接济方姨或支援卫生站，都能让炉子恢复。")
	if place in ["shop","kitchen"] and story.s.watch==1:
		ui.paragraph(Story.Cases.line(story,place))
	if place=="radio" and d.resident=="waiting":
		ink_card(ui,ui.body,"门外　/　还等 %d 秒"%maxi(0,int(d.due)-int(d.sec)),story.visitor_hint(),ui.BRASS)
	for a in story.actions(place):
		var locked:bool=a.blocked
		var text:String=a.label
		if a.code in ["home","school"] and not game.city.street.escort_near():
			locked=true
			text="等老人走近，再安排住处"
		if a.code in ["aid","rejoin","escort","school","home","accept","deliver"]:
			lead(ui,"life/"+a.code,text,locked)
		else:
			ui.option("life/"+a.code,text,locked)
	if place=="radio":
		ui.section("这一天的消息")
		if d.couple=="waiting":
			ui.paragraph(story.couple_line()+"\n约好的出发时间　"+story.stamp(story.plan().go))
		ui.paragraph("卫生站　"+("东西送到了。" if d.delivered.has("clinic") else Story.PLEDGES[d.crisis]+"。"))
		ui.paragraph("每班只能主动呼叫一次。公开频段传得远，答应留宿后记得回来开门。")

static func draw(game,page:String) -> void:
	var ui=game.ui
	var city=game.city
	var story:Story=city.story
	var d:=story.d
	var s:State=game.state
	match page:
		"first_contact":city.First.contact(game)
		"first_other":city.First.alternatives(game)
		"modes":
			ui.menu("其他值守","两种老街值守都以查单、交班为目标。想自由决定去向，回标题选择街坊生存。")
			ui.option("title","回到标题")
			if game.has_save:ui.option("teach_again","重听第一通呼救　·　教学新局")
			ui.option("quick","快速值守　·　每班 90 秒")
			ui.option("new","标准值守　·　约 30–45 分钟")
			ui.option("life_help","街坊生存玩法")
		"repack":
			ui.menu("出门前",story.home_line()+"\n随身物资在领队失联时会遗失。回到电台会自动归还余下的物资。")
			ui.option("return_stock","全部交回，返回值班台")
			lead(ui,"field","带上物资，离开电台")
			for k in 4:
				ui.section("%s　仓里 %d　身上 %d"%[State.CATEGORIES[k],s.stock[k],s.bag[k]])
				var row:=Grid.columns(ui,2)
				for dir in ["ration_out","ration_in"]:
					var outwards:bool=dir=="ration_out"
					var label:="领一份" if outwards else "还一份"
					var b:Button=ui.option(dir+"/"+str(k),label,int(s.stock[k] if outwards else s.bag[k])<=0,row)
					b.alignment=HORIZONTAL_ALIGNMENT_CENTER
					b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			ui.paragraph("饮水和绷带用背包携带。若想劝人回来，请带一份口粮。")
		"tapes":
			ui.menu("旧磁带","只保留最近六次收台的声音。选一卷，从相同的清晨重新出发。")
			ui.option("title","回到标题")
			var archive:Array=game.Tapes.recorded(s)
			for i in archive.size():
				var tape:Dictionary=archive[i]
				var body:String=tape.family+tape.bag+tape.radio+tape.crew
				ink_card(ui,ui.body,"%02d   /   %s　·　%s"%[archive.size()-i,tape.ending,Story.CRISES[tape.crisis]],body,ui.BRASS)
				ui.option("tape/%d"%i,"回到这个清晨　·　街区 %d"%int(tape.seed))
		"life_help":
			ui.menu("三日之间","从油站出门。三天后你来决定，往外走，还是留下来。")
			ui.paragraph("每班五分钟。走动、翻找或守候时，街坊也在行动。打开菜单或切到后台会暂停。21:28 后可交班。")
			ui.paragraph("先到油站西侧的值班电台接班。打开「街坊来信」回话、查传闻或选方向。房间单据和巡查都是自选。")
			ui.paragraph("梧桐里红被单下有人求助。修车铺只有一辆车。同行人外出时，倒地没人接应。空车位、纸条和饭票都能说明有人来过。")
			ui.paragraph("每晚先分给收留的街坊，再按名册分餐。连续缺餐会影响移动，同伴也可能决定离开。值班台可领出仓里的口粮，去对方落脚处谈谈。")
			ui.paragraph("互助车只来一趟。车上最后一份补给可以自用、亲自送去卫生站，或请人给粥铺捎去。来信簿可查位置和余时。")
			ui.option("base" if game.started else "title","返回")
		"channel":
			ui.menu("街坊来信",status(story))
			recent(ui,story,ui.header)
			ui.option("base","返回值班台")
			choices(ui,game,"radio")
			ui.option("letters","翻看来信和选方向")
		"letters":
			ui.menu("来信簿",status(story))
			ink_card(ui,ui.header,"借车条  /  修车铺",story.cart_line()+"。"+("请在收摊前还车。" if d.cart=="player" else ""),ui.BRASS)
			ui.option("city_back","收起来")
			var row:=Grid.columns(ui,2)
			for pair in ([["journal","值守与单据"]] if s.endless else [["plans","三日后的去向"],["journal","值守与单据"]]):
				var b:Button=ui.option(pair[0],pair[1],false,row)
				b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			ui.section("记下方向　·　只提示来向")
			var paths:=Grid.columns(ui,3)
			var keys:=["flat","shop","kitchen","base","clinic","none"]
			if s.watch>0:
				keys.insert(0,Story.Cases.site(story))
			if d.relief.stage=="open":
				keys.insert(0,d.relief.at)
			for key in keys:
				var txt:String=Story.PLACES.get(key,"不标记")
				if d.relief.stage=="open" and key==d.relief.at:txt="互助车"
				var b:Button=ui.option("track/"+key,("◇ " if d.goal==key else "")+txt,false,paths)
				b.alignment=HORIZONTAL_ALIGNMENT_CENTER
				b.add_theme_font_size_override("font_size",ui.text_px(16))
				b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			if DIRECTION.has(d.goal):ui.paragraph(DIRECTION[d.goal])
			if d.relief.stage=="open":ui.paragraph(Story.PLACES[d.relief.at]+"　"+Story.Relief.line(story))
			if s.watch>0 and not s.endless:ui.paragraph(Story.Cases.note(story))
			if s.endless and d.has("convoy"):ui.paragraph("外线　"+Story.Convoy.note(story))
			ui.section("收听记录　·　新近的在前")
			for i in range(d.journal.size()-1,-1,-1):
				var msg:Dictionary=d.journal[i]
				ink_card(ui,ui.body,"%s   %s   /   %s"%[MONTH[posmod(int(msg.day),MONTH.size())],story.stamp(msg.time),msg.from],msg.text,ui.BRASS if msg.day==s.watch else ui.ASH)
		"neighbour":
			var place:String=city.place
			if city.First.meeting(game,place):return
			ui.menu(caption_for(place,story),story.site_line(place))
			if d.trail.has(place) and str(d.trail[place].text)!=story.site_line(place) and not (place==d.relief.at and d.relief.stage=="open"):
				var clue:Dictionary=d.trail[place]
				ink_card(ui,ui.header,"留下的字  /  "+MONTH[posmod(int(clue.day),MONTH.size())]+" "+story.stamp(clue.time),clue.text,ui.BRASS)
			ui.section("街坊见面　·　"+story.stamp(d.sec))
			choices(ui,game,place)
			ui.option("field","回到街上")
			if not city.reply.is_empty():ink_card(ui,ui.body,"刚才",city.reply,ui.BRASS)
			ui.option("letters","翻看街坊来信")
			if place=="shop":
				ui.paragraph("零件可以带到早餐铺换饭。车只有一辆，借走后别的人就用不上了。")
			if place=="kitchen":ui.paragraph("饭票用一张少一张。铺里换来的粥记在随身口粮里，回油站再交存。")
			if place=="flat":ui.paragraph("两位老人可以去早餐铺等转移，也可以到油站长住。留在油站每晚要多分两份饭。")
		"plans","outcome":
			var choosing:=page=="outcome"
			ui.menu("最后一班" if choosing else "三日之后",status(story))
			ink_card(ui,ui.header,"值班记录　 /  %d 份情报"%int(d.radio),"撤离能用上单据和担保。搬走需要车。要和街坊留下，得让两边都愿意来。",ui.BRASS)
			if choosing and int(d.famine)>0:
				ui.paragraph("已有两晚至少半数人挨饿。决定留下，大家也会各自离开。" if d.famine>=2 else "已有一晚至少半数人挨饿。今晚若再有半数人没吃上，留下可能意味着散伙。")
			ui.option("base" if choosing else "letters","先不决定" if choosing else "回到来信簿")
			ui.section("今晚的决定会结束这一局" if choosing else "到第三晚再定，途中随时可以改主意")
			for route in ["ride","move","union","stay"]:
				var why:=story.route_reason(route)
				var lines:={"stay":"守住油站，留给还在找路的人","ride":"跟车队撤离"+("　·　耗燃料一份" if int(d.radio)<2 and story.standing("shop")<2 else ""),"move":"沿河堤另找住处　·　带走两份路粮","union":"和街坊组建互助社区　·　粥铺余 %d 份"%int(d.stores)}
				if choosing:
					ui.option("dest/"+route,lines[route],not why.is_empty())
					if not why.is_empty():ui.paragraph(why)
				else:ink_card(ui,ui.body,lines[route],"条件已具备" if why.is_empty() else why,ui.BRASS if why.is_empty() else ui.ASH)
		"settle":
			ui.menu("熄灯之前",status(story))
			recent(ui,story,ui.header)
			ui.paragraph("确认后会分掉晚饭，在油站过夜。没来得及处理的事，明天可能已经变了。")
			ui.paragraph(city.supper_line())
			lead(ui,"dest/next","分饭，守到天亮")
			ui.option("base","再想一想")
		"retell":
			ui.menu(s.ending,"三日之间　 /　街区 %d\n在队 %d 人　另谋去处 %d 人　失联 %d 人"%[s.seed_value,story.staying(),d.breaks.size(),5-s.living()])
			var diff:String=game.Tapes.compare(s)
			if not diff.is_empty():ink_card(ui,ui.header,"同一座城",diff,ui.BRASS)
			for text in d.closing:
				if not str(text).is_empty():ui.paragraph(text)
			ui.paragraph(city.First.question(s))
			lead(ui,"same","同一座城，换个选择")
			ui.option("title_save","保留结局，回到标题")
			ui.section("后来他们记得")
			for i in s.crew.size():
				ink_card(ui,ui.body,State.NAMES[i],s.crew[i].memory,ui.BRASS if s.crew[i].alive else ui.ASH)
			ui.section("留下的声音")
			for i in range(d.journal.size()-1,-1,-1):
				var msg:Dictionary=d.journal[i]
				ui.paragraph("%s  %s　%s　%s"%[MONTH[posmod(int(msg.day),MONTH.size())],story.stamp(msg.time),msg.from,msg.text])
		"same":
			ui.menu("如果那天","街区 %d　/　回到相同的清晨。物资、天气和人物打算按原局重新生成。确认后会覆盖当前进度，旧磁带仍保留。"%city.selected_seed)
			ui.option("tapes" if not game.started else "ending","先留着这个故事")
			lead(ui,"relive","从第一天清晨重新开始")
