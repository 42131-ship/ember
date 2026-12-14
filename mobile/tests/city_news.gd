extends "res://tests/city_choices.gd"

func advance_day(c: Story) -> bool:
	c.advance(259)
	if c.d.resident=="waiting":c.do_action("base","deny")
	c.s.clock=259
	return c.settle("next")

func _initialize() -> void:
	var total:=600 if "--full" in OS.get_cmdline_user_args() else 86
	var sites:={}
	var identities:={}
	var wait_cases:=0
	var rights:=0
	var lost_meals:=0
	var prevented:=0
	var settle_ok:=0
	var broadcast_ok:=0
	var wrong:=0
	var fronts:=0
	var proofs:=0
	var proxy:=0
	var risk:=0
	var changed:=0
	var hungry:=0
	var quick_help:=0
	var examples:=[]
	var repeat_error:=0
	for id in range(1,total+1):
		var recipient:=create(id)
		var abandon:=create(id)
		var reply:=create(id)
		var neutral:=create(id)
		for c in [recipient,abandon,reply,neutral]:
			# 三次开局都拿走三轮，明确选择自己先去清理楼道。
			c.do_action("shop","borrow")
			c.do_action("flat","assist")
			c.do_action("flat","escort")
			c.do_action("kitchen","school")
			if not advance_day(c):wrong+=1
		if abandon.d!=recipient.d:repeat_error+=1
		var lost:Dictionary=recipient.d.lost
		sites[lost.site]=true
		identities[lost.owner]=true
		if lost.proof:proofs+=1
		var opposite:="shop" if lost.owner=="kitchen" else "kitchen"
		var start_food:int=abandon.s.stock[0]
		for c in [recipient,abandon,reply]:
			if not c.do_action(lost.site,"collect") or c.do_action(lost.site,"collect"):wrong+=1
		if recipient.do_action(lost.owner,"hand") and not recipient.do_action(lost.owner,"hand"):rights+=1
		if reply.do_action(opposite,"hand"):lost_meals+=1
		if abandon.do_action("radio","keep_food") and not abandon.do_action("radio","keep_food") and abandon.s.stock[0]==start_food+2:wait_cases+=1
		neutral.advance(lost.close)
		if neutral.d.lost.stage=="proxy" and not neutral.do_action(lost.site,"collect"):
			proxy+=1
		if not neutral.do_action(neutral.d.lost.proxy,"collect"):wrong+=1
		for c in [recipient,abandon,reply,neutral]:
			if not advance_day(c):wrong+=1
		var sig:Dictionary=abandon.d.signal
		sites[sig.site]=true
		if recipient.d.lost.verdict!="right" or abandon.d.lost.verdict!="kept" or reply.d.lost.verdict!="wrong":wrong+=1
		if not sig.known and recipient.d.signal.known and recipient.d.radio==1 and reply.d.radio==0:changed+=1
		if sig.authentic:fronts+=1
		else:risk+=1
		if not abandon.do_action(sig.site,"read_date") or not sig.known:wrong+=1
		if not abandon.do_action("radio","forward"):wrong+=1
		if not sig.authentic and abandon.do_action("radio","correct") and not abandon.do_action("radio","correct"):prevented+=1
		if not reply.do_action("radio","forward") or reply.do_action("radio","forward"):wrong+=1
		if not recipient.do_action("radio","hold"):wrong+=1
		for c in [recipient,abandon,reply,neutral]:
			c.advance(259)
			if c.d.resident=="waiting":c.do_action("base","deny")
			c.s.clock=259
			if not c.settle("stay"):wrong+=1
			if c.s.ending=="各自谋生":hungry+=1
		if abandon.d.radio==1 and int(reply.d.radio)==int(sig.authentic) and int(recipient.d.radio)==1+int(not sig.authentic):
			broadcast_ok+=1
		if not sig.authentic and "走散" in reply.d.signal.outcome and "幸好" in abandon.d.signal.outcome:
			settle_ok+=1
		if examples.size()<3 and not sig.authentic:examples.append([id,recipient.d.lost.site,sig.site])
		# 单独验证错过与查证，杜姨不在时不能无凭代领。
		var late:=create(id)
		late.do_action("radio","delay")
		if not advance_day(late):wrong+=1
		if late.d.lost.proof:continue
		late.advance(late.d.lost.close)
		if not late.do_action(late.d.lost.proxy,"collect") and late.do_action("clinic","stub") and late.do_action(late.d.lost.proxy,"collect"):quick_help+=1
		else:wrong+=1
	print("CROSS_SAMPLE ",total," sites ",sites," real ",fronts," outdated ",risk," false_intercepted ",prevented," missed ",proxy," crisis ",hungry," verified_after ",quick_help," error ",wrong," examples ",examples)
	test(identities.size()==2 and sites.size()==4 and fronts>0 and risk>0,"饭袋认领人、四处落点和传单真假改变")
	test(repeat_error==0 and wrong==0,"同一开局四条路线独立执行，不重复代领和收下回报")
	test(rights==total and lost_meals==total and wait_cases==total and proxy==total and quick_help>0,"交还、误交、留给自己、代领与补查都有真实结果")
	test(proofs==total and changed==total,"第一天救下的街坊会作证，第二天守信能影响第三天的情报")
	test(settle_ok==risk and prevented==risk and broadcast_ok==total,"旧传单可以更正，传开后不能撤回，情报有代价")
	test(hungry>0,"空耗多日，会走向散伙结局")
	print("CITY_CASES_OK" if errors==0 else "CITY_CASES_FAILED")
	quit(0 if errors==0 else 1)
