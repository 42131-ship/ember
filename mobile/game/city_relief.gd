extends RefCounted
## 一趟流动互助车，一份未领物品。领走后归随身物资，留给街坊则由学徒或跑腿的人送走。
const LOCATIONS:=["market","corner","sewing","parcel"]
const ITEMS:=["一卷干绷带","一瓶饮水","一小罐燃料"]
const MISSING:=["雨棚漏水，搬货的人划破了手。","水压掉了，锅底的米还没泡开。","老街停电，粥铺的炉子也熄了。"]
const OFFERS:=["给搬货的人包扎","给方姨留水","给摊上的炉子加油"]
const NOTES:=["绷带留给了搬货的人。雨停时，他替粥铺送了一碗饭。","方姨用那瓶水熬了稀粥，第一碗托人送到油站。","火重新点起来了。一碗热饭在天黑前送到了。"]

static func start(c) -> void:
	var d:Dictionary=c.d
	if not d.has("relief"):
		var chosen:=LOCATIONS.duplicate()
		chosen.erase(d.lost.site)
		var opens:int=39+c.roll("互助车到站",27)
		d.relief={"day":c.roll("互助车进城",2),"at":chosen[c.roll("停车点",chosen.size())],
			"open":opens,"close":opens+78+c.roll("车停多久",31),"stage":"waiting","runner":"","word":"","due":-1}
		d.dark_side=1+c.roll("轮停街区",2)
	if c.s.watch==d.relief.day:
		var r:Dictionary=d.relief
		c.log_line("临时互助车","只进城一趟。"+c.stamp(r.open)+" 在"+c.PLACES[r.at]+"门口开摊，剩"+ITEMS[d.crisis]+"。",false)
	if d.crisis==2:
		c.log_line("电工","今天轮到"+("西街" if dark(c,1) else "东街")+"停电。给卫生站送去燃料，诊室就能亮灯。",false)
	elif d.crisis==1 and c.s.watch>0 and dry(c):
		c.log_line("方姨","我还剩一点粥。水没来，今天得拿水来换饭。",false)

static func dark(c,place:int) -> bool:
	if c.d.crisis!=2 or place<=0:return false
	if place==4 and c.d.delivered.has("clinic"):return false
	return (place+c.s.watch)%2==int(c.d.dark_side)%2

static func dry(c) -> bool:
	return c.d.crisis==1 and c.s.watch>0 and not c.d.delivered.has("clinic") and c.d.relief.stage!="shared" and not c.d.get("water_shared",false)

static func advance(c) -> void:
	var d:Dictionary=c.d
	var r:Dictionary=d.relief
	if c.s.watch!=r.day:return
	var at:String=r.at
	if d.sec==r.open and r.stage=="waiting":
		r.stage="open"
		c.log_line("互助车",c.PLACES[at]+"门口有"+ITEMS[d.crisis]+"。"+c.stamp(r.close)+" 撤摊。卫生站和方姨都在等。")
	if d.sec==r.close and r.stage=="open":
		r.stage="gone"
		r.word="车已经走了，门口只剩两道车辙。"
		c.trace_at(at,r.word)
		c.log_line("停车点",c.PLACES[at]+"的人先领了最后"+ITEMS[d.crisis]+"。")
		if d.goal==at:d.goal="base"
	if d.sec==r.due and r.stage=="sent":
		r.stage="shared"
		var portion:bool=int(d.stores)>0
		if portion:
			d.stores-=1
			d.paid+=1
			c.s.stock[0]=int(c.s.stock[0])+1
		r.word=NOTES[d.crisis] if portion else "人已经回到粥铺。可惜锅里空了，今天没饭能往回捎。"
		c.reputation("kitchen",1)
		c.log_line("送来的回信",r.word)
		c.trace_at(at,r.word)
		d.followup.append(r.word)

static func line(c) -> String:
	var r:Dictionary=c.d.relief
	if r.stage!="open":return r.word
	return MISSING[c.d.crisis]+"车上只剩"+ITEMS[c.d.crisis]+"。可以拿走，也可以让人送往早餐铺。还停 %d 秒。"%(int(r.close)-int(c.d.sec))

static func offer(c,place:String,options:Array) -> void:
	var r:Dictionary=c.d.relief
	if c.s.watch!=r.day or place!=r.at or r.stage!="open":return
	var kind:int=c.d.crisis
	var full:bool=kind!=2 and not c.s.can_carry(kind)
	c.offer(options,"relief_take","自己领走"+ITEMS[kind]+("　·　背包已满" if full else "　·　也可送去卫生站"),full)
	c.offer(options,"relief_send",OFFERS[kind]+"　·　请人捎饭回来")

static func act(c,code:String) -> bool:
	if code not in ["relief_take","relief_send"]:return false
	var d:Dictionary=c.d
	var r:Dictionary=d.relief
	if code=="relief_take":
		if d.crisis==2:c.s.bag[3]=int(c.s.bag[3])+1
		else:c.s.carry(int(d.crisis))
		r.stage="taken"
		r.word="取走"+ITEMS[d.crisis]+"。用掉，还是留给卫生站，得由你决定。"
		d.goal="clinic" if not d.delivered.has("clinic") else "base"
	else:
		r.stage="sent"
		r.runner="shop" if d.cart=="shop" and not c.shop_out() else "foot"
		r.due=int(d.sec)+(28 if r.runner=="shop" else 54)
		r.word="顺路的学徒骑自行车送去，稍后等回信。" if r.runner=="shop" else "车行没人接话，跑腿的人只好走过去。要晚一阵。"
		d.goal="base"
	c.trace_at(r.at,r.word)
	c.log_line("互助车",r.word)
	return true
