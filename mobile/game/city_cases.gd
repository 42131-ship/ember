extends RefCounted
## 后两天的消息按当事人的经历生成。只有现场证词、已送到的口信及真实收据能证明一件事。
const SITES:=["parcel","sewing","club","printer"]
const SIGNS:=["白线缝过的蓝口袋","两道褪色的红铅笔印","打了死结的鞋带","倒贴的油站饭票"]
const CLAIMANTS:={"shop":"修车铺的学徒","kitchen":"早餐铺的帮工"}

static func start(c) -> void:
	var d:Dictionary=c.d
	var s=c.s
	if s.watch==0:
		var i:int=c.roll("寄件地址",2)
		var j:int=c.roll("广播地址",2)
		var name:String=["shop","kitchen"][c.roll("物主",2)]
		d.lost={"site":SITES[i],"owner":name,"mark":c.roll("补丁",4),"stage":"unopened",
			"close":142+c.roll("代领时间",54),"proof":false,"receiver":"","verdict":""}
		d.signal={"site":SITES[2+j],"authentic":c.roll("末班广播",2)==1,"private":false,"known":false,
			"stage":"unheard","deadline":148+c.roll("空频",47),"effect":-1,"outcome":""}
		d.famine=0
		d.followup=[]
		return
	if s.watch==1:
		var lost:Dictionary=d.lost
		lost.stage="shelf"
		d.goal=lost.site
		if d.couple in ["home","school"]:
			c.log_line("杜姨","昨天那袋饭是"+CLAIMANTS[lost.owner]+"寄的。我缝的袋子，认得。",false)
			lost.proof=true
		c.log_line("失物招领",c.PLACES[lost.site]+"门口有两份热饭。两拨人都说是自己的。按墙上的字，"+c.stamp(lost.close)+" 有人来代领。")
	elif s.watch==2:
		receipt(c)
		var sig:Dictionary=d.signal
		sig.stage="open"
		d.goal=sig.site
		# 帮助过当事人，次日收到的就可能多一句能核实身份的话。
		if d.lost.verdict=="right" or d.delivered.has("clinic"):
			sig.known=true
			c.log_line("值班员","谢谢你昨天帮的忙。"+answer(sig),false)
		c.log_line("无署名传单","「末班车改走河堤。」"+c.PLACES[sig.site]+"门外还留着原件。"+c.stamp(sig.deadline)+" 以前，要不要广播？")

static func answer(sig:Dictionary) -> String:
	return "这是今晚的新通知。车队的章压过了今天的日期。" if sig.authentic else "印章下面压着上个月的日期。今晚并没有改道。"

static func receipt(c) -> void:
	var d:Dictionary=c.d
	var lost:Dictionary=d.lost
	var text:=""
	match str(lost.receiver):
		"self":
			text="来找饭的人只拿到了两双筷子。"+CLAIMANTS[lost.owner]+"认出了你留下的收条。"
			c.schedule_word(CLAIMANTS[lost.owner],lost.owner,"饭让油站的人拿走了。",-1)
			lost.verdict="kept"
		"shop","kitchen":
			if lost.receiver==lost.owner:
				text="饭盒洗净了，还回来时压着一张车队的票根。"+CLAIMANTS[lost.owner]+"记得你。"
				c.reputation(lost.owner,1)
				d.radio+=1
				lost.verdict="right"
			else:
				text=CLAIMANTS[lost.owner]+"带着存根来找饭。签收栏填的却是另一家。"
				c.reputation(lost.owner,-1)
				lost.verdict="wrong"
		_:
			text="昨晚的饭没能送到。有人把两个空饭盒挂在了篱笆上。"
			lost.verdict="missed"
	lost.stage="closed"
	d.followup.append(text)
	c.log_line("退回的饭盒",text,false)

static func advance(c) -> void:
	var d:Dictionary=c.d
	var now:int=d.sec
	if c.s.watch==1:
		var lost:Dictionary=d.lost
		if lost.stage=="shelf" and now==lost.close-35:
			c.log_line("失物招领","还有 35 秒，过时就得去找代领人。")
		if lost.stage=="shelf" and now==lost.close:
			lost.stage="proxy"
			lost.proxy="kitchen" if c.shop_out() or c.roll("顺路",2)==0 else "shop"
			c.trace_at(lost.site,"一张代领条，按了半个手印。饭盒转至"+c.PLACES[lost.proxy]+"。")
			c.log_line("代领条","两份饭暂由"+c.PLACES[lost.proxy]+"保管。取走前要先核对存根。")
			if d.goal==lost.site:d.goal=lost.proxy
		if now==240 and lost.stage=="carried":
			c.log_line("饭盒","天凉了。可以原路送到店里，或者回油站把饭分掉。")
	if c.s.watch==2:
		var sig:Dictionary=d.signal
		if now==sig.deadline-30 and sig.stage=="open":
			c.log_line("候车点","三十秒后有人要转发改道消息。你决定好了吗？")
		if now==sig.deadline and sig.stage=="open":
			if c.standing("shop")>=2 or d.lost.verdict=="right":
				sig.stage="shelved"
				sig.effect=now+24
				c.log_line("修车铺","贺师傅叫住了送信的人，先等回话。")
			else:
				sig.stage="forwarded"
				sig.effect=now+21
				sig.private=true
				c.log_line("生疏的声音","你没回话。有人自己抄了一份，往街口去了。")
		if now==sig.effect and sig.stage=="shelved":
			sig.known=true
			sig.outcome="有人错过了河堤那班车。" if sig.authentic else "有人带着传单来道谢。幸好没赶去河堤。"
			sig.aftermath="missed_bus" if sig.authentic else "corrected"
			if not sig.authentic:
				c.reputation("kitchen",1)
				d.radio+=1
			else:c.reputation("kitchen",-1)
			d.followup.append(sig.outcome)
			c.log_line("末班车",sig.outcome)
		if now==sig.effect and sig.stage=="forwarded":
			sig.known=true
			sig.stage="heard"
			if sig.authentic:
				sig.outcome="车灯从河堤亮了起来。候车的人在玻璃上画了个圈。"
				sig.aftermath="guided"
				d.radio+=1
				c.reputation("shop",1)
			else:
				sig.outcome="河堤一片漆黑。等错车的人在回来的路上走散了。"
				sig.aftermath="scattered"
				c.reputation("shop",-1)
				if not sig.private:
					c.remember(3,"我带人去了河边。你信错了那张单子。",-2)
					c.reputation("kitchen",-1)
					d.radio=maxi(0,int(d.radio)-1)
			c.trace_at(sig.site,sig.outcome)
			c.log_line("末班车",sig.outcome)
			d.followup.append(sig.outcome)

static func site(c) -> String:
	if c.s.watch==1:return c.d.lost.site
	if c.s.watch==2:return c.d.signal.site
	return ""

static func note(c) -> String:
	var d:Dictionary=c.d
	if c.s.watch==1:
		var lost:Dictionary=d.lost
		var proof:String="收条写着"+CLAIMANTS[lost.owner]+"的名字。" if lost.proof else "卫生站有存根。也可以去认领人那儿听听他们怎么说。"
		match str(lost.stage):
			"shelf":return c.PLACES[lost.site]+"有两份饭，"+c.stamp(lost.close)+" 转交代领人。"+proof
			"proxy":return c.PLACES[lost.proxy]+"代领了热饭。"+proof
			"carried":return "两份饭放在保温袋里。交给车行或粥铺，也能留给油站。"+proof
			"sent":return "收条上留了手印。明早听回信。"
	if c.s.watch==2:
		var sig:Dictionary=d.signal
		if not str(sig.outcome).is_empty():return sig.outcome
		if sig.stage=="shelved":return "送信人暂时停下了，等候车点回话。"
		if sig.stage=="forwarded":
			var left:=maxi(0,int(sig.effect)-int(d.sec))
			return ("旧传单！趁送信人还没走远，能赶紧更正。" if sig.known and not sig.authentic else "改道消息已经传出，还没有人回话。")+"　余 %d 秒"%left
		if sig.known:return answer(sig)+" 在值班台决定要不要转告大家。"
		return c.PLACES[sig.site]+"有一张改道通知。"+c.stamp(sig.deadline)+" 以前，回台决定要不要转发。"
	return ""

static func line(c,place:String) -> String:
	var d:Dictionary=c.d
	if c.s.watch==1:
		var lost:Dictionary=d.lost
		if place==lost.site:
			if lost.stage=="shelf":
				return "收件人一栏被雨洇花了。保温袋上有"+SIGNS[lost.mark]+"。"
			return "门拉开一条缝，地上只剩外卖贴纸。"
		if place in ["shop","kitchen"] and lost.stage in ["shelf","proxy","carried"]:
			var mark:int=lost.mark if lost.owner==place else (int(lost.mark)+1)%4
			return "「我那袋上面有"+SIGNS[mark]+"。你看一眼就知道。」"
	elif c.s.watch==2 and place==d.signal.site:
		return "「末班车改走河堤。」"+(answer(d.signal) if d.signal.known else "纸面沾满泥浆，右下角像是盖过章。")
	return ""

static func offer(c,place:String,options:Array) -> void:
	var d:Dictionary=c.d
	if c.s.watch==1:
		var lost:Dictionary=d.lost
		if place==lost.site and lost.stage=="shelf":
			c.offer(options,"collect","拿上保温袋　·　先代管，暂不入口粮")
		if place=="clinic" and not lost.proof and lost.stage!="sent":
			c.offer(options,"stub","请值班员翻一下饭盒的存根")
		if place in ["shop","kitchen"] and not (c.market_out() if place=="kitchen" else c.shop_out()):
			if lost.stage=="proxy" and lost.proxy==place:
				c.offer(options,"collect","凭存根取回代领的饭盒",not lost.proof)
			if lost.stage=="carried":
				c.offer(options,"hand","把两份饭交给"+CLAIMANTS[place])
		if place=="radio" and lost.stage=="carried":c.offer(options,"keep_food","把两份热饭留下来，写张收条")
	elif c.s.watch==2:
		var sig:Dictionary=d.signal
		if place==sig.site and not sig.known:
			c.offer(options,"read_date","用袖子擦去泥，核对印章日期")
		if place=="radio" and sig.stage=="open":
			c.offer(options,"forward","广播河堤改道消息　·　大家都会听见")
			c.offer(options,"hold","请大家留在原地，别传这张单子")
		elif place=="radio" and sig.stage=="forwarded" and sig.known and not sig.authentic:
			c.offer(options,"correct","赶紧更正，叫住还没走远的人")

static func act(c,place:String,code:String) -> bool:
	var d:Dictionary=c.d
	var lost:Dictionary=d.lost
	var sig:Dictionary=d.signal
	match code:
		"collect":
			lost.stage="carried"
			c.trace_at(lost.site,"保温袋被油站的人取走。")
			c.log_line("保温袋","袋上有"+SIGNS[lost.mark]+"。饭可以送到修车铺或早餐铺，卫生站留有存根。")
			d.goal=lost.owner if lost.proof else "clinic"
		"stub":
			lost.proof=true
			d.goal=lost.proxy if lost.stage=="proxy" else (lost.site if lost.stage=="shelf" else lost.owner)
			c.log_line("值班员","翻到了，订饭的是"+CLAIMANTS[lost.owner]+"。")
		"hand","keep_food":
			lost.stage="sent"
			lost.receiver="self" if code=="keep_food" else place
			if code=="keep_food":c.s.stock[0]=int(c.s.stock[0])+2
			d.goal="base"
			c.log_line("收条","油站留下了两份饭。收条我放回门口了。" if code=="keep_food" else "交给了"+CLAIMANTS[place]+"。明天再来收饭盒。")
		"read_date":
			sig.known=true
			d.goal="base"
			c.log_line("纸上的日期",answer(sig))
		"forward":
			sig.stage="forwarded"
			sig.effect=int(d.sec)+27
			c.log_line("公共频段","通知已经播出。第一批接信的人要动身了。")
		"hold","correct":
			sig.stage="shelved"
			sig.effect=int(d.sec)+24
			c.log_line("值班台","已通知送信人停下，等候车点回话。" if code=="correct" else "传单压在了茶缸底下。先等回话。")
		_:return false
	return true
