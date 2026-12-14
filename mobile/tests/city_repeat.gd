extends "res://tests/city_news.gd"
const Tapes=preload("res://game/city_tapes.gd")

func reach_stand(id:int) -> Story:
	var c:=create(id)
	c.do_action("radio","call")
	if c.d.relief.day==1:advance_day(c)
	c.advance(int(c.d.relief.open))
	return c

func end_one(c:Story,route:="stay") -> void:
	while c.s.watch<2 and c.s.ending=="":
		if not advance_day(c):
			errors+=1
			return
	c.advance(259)
	if c.d.resident=="waiting":c.do_action("radio","deny")
	c.s.clock=259
	if not c.settle(route):errors+=1
	Tapes.keep(c.s)

func _initialize() -> void:
	var count:=300 if "--full" in OS.get_cmdline_user_args() else 40
	var days:={}
	var pickups:={}
	var crises:={}
	var failed:=0
	var later:=0
	var quick:=0
	var dry_days:=0
	var power:=0
	for seed_id in range(1,count+1):
		var a:=reach_stand(seed_id)
		var b:=reach_stand(seed_id)
		var untreated:=reach_stand(seed_id)
		var r:Dictionary=a.d.relief
		var kind:int=a.d.crisis
		crises[kind]=1
		days[r.day]=1
		pickups[r.at]=1
		if a.d!=b.d or r.stage!="open" or r.at==a.d.lost.site:failed+=1
		if not a.do_action(r.at,"relief_take") or not a.has_delivery() or a.do_action(r.at,"relief_send") or a.do_action(r.at,"relief_take"):failed+=1
		if not a.do_action("clinic","deliver") or a.do_action("clinic","deliver") or a.has_delivery():failed+=1
		if kind==2:
			if Story.Relief.dark(a,4) or Story.Relief.dark(a,1)==Story.Relief.dark(a,2):failed+=1
			power+=1
		if kind==1 and b.s.watch==1:
			if not Story.Relief.dry(b) or Story.Relief.dry(a):failed+=1
			dry_days+=1
		if seed_id%2==0:b.do_action("shop","borrow")
		var food:int=b.s.stock[0]
		var paid:int=b.d.paid
		var before:int=amount(b.s)+int(b.d.stores)+food
		if not b.do_action(r.at,"relief_send") or b.do_action(r.at,"relief_take"):failed+=1
		var due:int=b.d.relief.due
		if due-b.d.sec==54:later+=1
		elif due-b.d.sec==28:quick+=1
		else:failed+=1
		b.advance(due-1)
		if b.d.relief.stage!="sent" or b.s.stock[0]!=food:failed+=1
		b.advance(due)
		if b.d.relief.stage!="shared" or b.s.stock[0]!=food+1 or b.d.paid!=paid+1 or amount(b.s)+int(b.d.stores)+int(b.s.stock[0])!=before:failed+=1
		if kind==1 and Story.Relief.dry(b):failed+=1
		untreated.advance(r.close)
		if untreated.d.relief.stage!="gone" or untreated.do_action(r.at,"relief_take"):failed+=1
	print("MUTUAL_SAMPLE ",count," places ",pickups," days ",days," crises ",crises," on_foot ",later," ride ",quick," power ",power," dry ",dry_days," errors ",failed)
	test(failed==0 and quick>0 and later>0,"互助车限领、撤摊、两种送达时间和早餐铺粮食守恒")
	test(pickups.size()==4 and days.size()==2 and crises.size()==3 and power>0 and dry_days>0,"两日四个停靠点，雨、水和照明规则互不覆盖")
	var exhausted:=reach_stand(5)
	exhausted.d.stores=0
	exhausted.d.hauled=true
	exhausted.s.events.supplies_v2.clear()
	var prior:int=exhausted.s.stock[0]
	exhausted.do_action(exhausted.d.relief.at,"relief_send")
	exhausted.advance(exhausted.d.relief.due)
	test(exhausted.s.stock[0]==prior and "锅里空了" in exhausted.d.relief.word,"送出东西也可能等不到回礼")
	var h:=create(13)
	h.do_action("radio","call")
	end_one(h)
	var other:=create(13)
	other.s.events.tapes=Tapes.recorded(h.s).duplicate(true)
	end_one(other)
	test(Tapes.recorded(other.s).size()==2 and "苏晚失联" in Tapes.compare(other.s),"同一清晨，能对照上一次活下来的人")
	var current:=other
	for i in range(101,109):
		var fresh:=create(i)
		fresh.s.events.tapes=Tapes.recorded(current.s).duplicate(true)
		end_one(fresh)
		Tapes.keep(fresh.s)
		current=fresh
	var archive:=Tapes.recorded(current.s)
	test(archive.size()==6 and archive.front().seed==108 and archive.back().seed==103,"磁带保留最近六局，重复保存不占新位置")
	current.s.save()
	var restored:=State.new()
	restored.save_path=path
	test(restored.restore() and Tapes.recorded(restored)==archive,"磁带与结局写盘后可重新读取")
	Tapes.keep(restored)
	test(Tapes.recorded(restored).size()==6 and Tapes.recorded(restored)[1].seed==107,"重进结局不重复归档")
	for ext in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+ext):DirAccess.remove_absolute(path+ext)
	print("CITY_REPEAT_OK" if errors==0 else "CITY_REPEAT_FAILED")
	quit(0 if errors==0 else 1)
