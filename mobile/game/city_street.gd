extends Node3D
## 只呈现附近的居民。远处的决定和口信由 CityStory 推进，镜头看不到也会发生。
const Art=preload("res://game/street_art.gd")
const Pose=preload("res://game/actor_pose.gd")
const City=preload("res://game/city_story.gd")
const State=preload("res://game/campaign_state.gd")
const PARKING:=Vector3(-.08,.02,-2.8)
const TARGETS:={
	"shop":Vector3(-13,0,35), "kitchen":Vector3(14,0,33),
	"flat":Vector3(14,0,22), "clinic":Vector3(14,0,-3),
	"base":Vector3(4,0,45),"market":Vector3(-18,0,24),"corner":Vector3(-19,0,-1),
	"parcel":Vector3(14,0,43),"sewing":Vector3(13,0,5),
	"club":Vector3(12,0,-20),"printer":Vector3(9,0,-35)
}
var game
var story:City
var d:Dictionary
var sites:Dictionary={}
var people:Dictionary={}
var props:Dictionary={}
var signs:Dictionary={}
var routes:Dictionary={}
var targets:Array[Dictionary]=[]
var walkers:Dictionary={}
var cloth:Dictionary={}
var escort_pos:Vector3
var escort_dest:Vector3
var escort_wait:=0.0
var step:=0.0
var parked_body:StaticBody3D
var blocked_cells:Array[Vector2i]=[]
var cart_dest:=Vector3.ZERO
var cart_wait:=0.0

func setup(g,city:City) -> void:
	if is_instance_valid(parked_body):park(false)
	game=g
	story=city
	d=story.d
	step=0
	cart_wait=0
	routes.clear()
	escort_wait=0
	targets.clear()
	walkers.clear()
	for actor in people.values():
		actor.hide()
	for prop in props.values():
		prop.hide()
	for board in signs.values():
		board.hide()
	visible=story.active()
	if not visible:
		return
	for place in TARGETS:
		var cell:Vector2i=game.district.walkable_cell(TARGETS[place])
		sites[place]=Vector3(cell.x,0,cell.y)
	escort_pos=d.get("elders_at",sites.flat)
	escort_dest=escort_pos
	refresh()

func park(occupied:bool) -> void:
	# 车斗靠墙放置，留出门口对话空间。借走时仅释放本车占用的空格。
	if not is_instance_valid(parked_body):
		if not occupied:return
		parked_body=StaticBody3D.new()
		parked_body.collision_layer=0
		add_child(parked_body)
		var box:=BoxShape3D.new()
		box.size=Vector3(.96,.85,2.14)
		var shape:=CollisionShape3D.new()
		shape.shape=box
		parked_body.add_child(shape)
	if (parked_body.collision_layer!=0)==occupied:return
	var grid:AStarGrid2D=game.district.navigation
	if occupied:
		parked_body.position=sites.shop+PARKING+Vector3(0,.46,-.09)
		parked_body.collision_layer=1
		for dz in [-4,-3,-2]:
			var cell:=Vector2i(roundi(sites.shop.x),roundi(sites.shop.z)+dz)
			if grid.region.has_point(cell) and not grid.is_point_solid(cell):
				grid.set_point_solid(cell)
				blocked_cells.append(cell)
	else:
		parked_body.collision_layer=0
		for cell in blocked_cells:grid.set_point_solid(cell,false)
		blocked_cells.clear()
	routes.clear()

func prop(id:String,mesh:String,pos:Vector3,yaw:float=0) -> void:
	if not props.has(id):
		var model:Node3D=Art.instance("city_"+mesh)
		# 由引擎按相机距离剔除，走回来或读档时道具能再次出现。
		for part in model.find_children("*","GeometryInstance3D",true,false):
			part.visibility_range_end=52 if mesh=="quilt" else 32
			part.visibility_range_end_margin=2
		add_child(model)
		props[id]=model
	var node:Node3D=props[id]
	node.position=pos
	node.rotation.y=yaw
	node.show()

func board(id:String,pos:Vector3,yaw:float,words:String) -> void:
	prop(id,"board",pos,yaw)
	if not signs.has(id):
		var sign:=Label3D.new()
		sign.font_size=48
		sign.outline_size=4
		sign.pixel_size=.00223
		sign.visibility_range_end=16
		sign.modulate=Color("#fff1c8")
		sign.outline_modulate=Color("#222c24")
		sign.line_spacing=-4
		sign.position=Vector3(0,1.06,.08)
		props[id].add_child(sign)
		signs[id]=sign
	signs[id].text=words
	signs[id].show()

func cover_at(key:String) -> Vector3:
	return sites.get(key,sites.base)

func traveller(id:String,model:String,where:Vector3,heading:float,tone:String,mode:="idle",scale_y:=1.0) -> void:
	var tag:=id+"_"+model
	var actor:Pose
	if not people.has(tag):
		actor=Pose.new()
		add_child(actor)
		actor.dress(model)
		actor.scale=Vector3(scale_y,scale_y,scale_y)
		for piece in actor.pieces:
			for n in piece.mesh.get_surface_count():
				var mat:=piece.get_active_material(n) as StandardMaterial3D
				if mat==null:continue
				var base:=mat.albedo_color
				var dye:=Color(tone)
				if mat in [Art.finish("Coat"),Art.finish("Canvas"),Art.finish("Leather"),Art.finish("Denim"),Art.finish("Transit")]:
					base=base.lerp(dye,.72)
				elif id in ["du","chen","fan","he"] and mat in [Art.finish("WetHair"),Art.finish("CourierHair")]:
					base=Color("#9d9a91")
				else:continue
				var key:=str(mat.get_instance_id())+base.to_html()
				if not cloth.has(key):
					var tint:=mat.duplicate() as StandardMaterial3D
					tint.albedo_color=base
					cloth[key]=tint
				piece.set_surface_override_material(n,cloth[key])
		actor.fade_near_camera(true)
		people[tag]=actor
	else:
		actor=people[tag]
	actor.visible=true
	actor.rest_clip="idle"
	if not walkers.has(tag) or not walkers[tag].walking and actor.position.distance_to(where)>4.6:
		actor.position=where
		actor.rotation.y=heading
	walkers[tag]={"at":where,"face":heading,"mode":mode,"walking":false}

func leg(a:String,b:String,p:float) -> Vector3:
	var key:=a+"-"+b
	if not routes.has(key):
		var first:Vector3=sites[a]
		var last:Vector3=sites[b]
		var points:PackedVector2Array=game.district.navigation.get_point_path(Vector2i(int(first.x),int(first.z)),Vector2i(int(last.x),int(last.z)))
		var curve:=Curve3D.new()
		for pt in points:curve.add_point(Vector3(pt.x,0,pt.y))
		routes[key]=curve
	var path:Curve3D=routes[key]
	if path.point_count<2:return sites[b]
	return path.sample_baked(path.get_baked_length()*clampf(p,0,1))

func add_site(key:String,caption:String,at:Vector3) -> void:
	targets.append({"kind":"local","id":"city/"+key,"title":caption,"pos":at,"site":key})

func refresh() -> void:
	if not visible:return
	for prop_item in props.values():prop_item.hide()
	for actor in people.values():actor.hide()
	targets.clear()
	park(d.cart=="shop")
	var p:=story.plan()
	var shop:Vector3=sites.shop
	var kitchen:Vector3=sites.kitchen
	var flat:Vector3=sites.flat
	var base:Vector3=sites.base
	var clinic:Vector3=sites.clinic
	add_site("shop","修车铺 · "+("门边的借条" if story.shop_out() else "贺师傅"),shop)
	add_site("kitchen","早餐铺 · "+("门口的纸条" if story.market_out() else "方姨的粥摊"),kitchen)
	add_site("flat","梧桐里 · "+("扶起"+State.NAMES[d.helper] if d.rescue=="hurt" else ("红被单" if d.couple=="waiting" else "门卫留言")),flat)
	add_site("clinic","康宁卫生站 · 值班护士",clinic)
	if d.resident=="waiting" or d.couple=="escort" or d.trail.has("base"):
		add_site("base","油站 · "+("门外的人" if d.resident=="waiting" else "铺位与纸条"),base)
	if d.relief.stage=="open":
		var stand:Vector3=sites[d.relief.at]
		add_site(d.relief.at,"临时互助车 · "+City.Relief.ITEMS[d.crisis],stand)
		var yaw:=PI*.48 if stand.x<0 else -PI*.48
		board("mutual_sign",stand+Vector3(.0,.025,-1.18),yaw,"互助车\n余一份")
		prop("mutual","mutual",stand+Vector3(.0,.02,.15),yaw)
		prop("relief","satchel",stand+Vector3(.0,.878,.035),yaw)
		traveller("courier","rider",stand+Vector3(.26,0,1.07),-yaw,"#a88036","idle",.96)
	for store in ["market","corner"]:
		if d.trail.has(store) and not (d.relief.stage=="open" and d.relief.at==store):
			add_site(store,"地上的粉笔字",sites[store])
			var clue:String=d.trail[store].text
			var writing:="已取粮\n 方 记" if not clue.contains("早空") else "空 了\n 方 记"
			board(store,sites[store]+Vector3(-.31,.02,0),.1,writing if "方姨" in clue else "互助车\n已收摊")
	prop("congee","congee",kitchen+Vector3(-.05,.03,.8),-PI*.42)
	board("lunch",kitchen+Vector3(.35,.025,-1.19),-PI*.43,"出去取粮" if story.market_out() else " 热 粥\n剩 %d 份"%d.stores)
	board("repair",shop+Vector3(-.3,.025,1.33),PI*.47," 车在铺" if d.cart=="shop" else "已 借 出")
	board("door",flat+Vector3(.32,.015,-.58),-.2,"等 人 接" if d.couple=="waiting" else "留 了 言")
	board("aid",clinic+Vector3(.78,.02,-.2),-.38,"已 收 到" if d.delivered.has("clinic") else ["急 缺 药","停 水","停 电"][d.crisis])
	var case_site:String=City.Cases.site(story)
	if not case_site.is_empty():
		var point:Vector3=sites[case_site]
		var parcel:bool=story.s.watch==1
		add_site(case_site,City.PLACES[case_site]+(" · 认领处" if parcel else " · 改道传单"),point)
		board("claim",point+Vector3(.23,.04,0),-1.2,"饭盒代领" if parcel else "改道通知")
		if parcel and d.lost.stage=="shelf":prop("package","satchel",point+Vector3(-.21,.01,.27))
	if d.couple in ["waiting","missing"]:
		prop("quilt","quilt",Vector3(14.06,4.91,21.77))
	if d.couple=="waiting":
		prop("bag","satchel",flat+Vector3(-.81,0,.4),.4)
		traveller("du","teacher",flat+Vector3(-.67,0,-.25),PI-.4,"#96705f","wait",.92)
	if d.couple in ["escort","home"]:
		var e:Vector3=Vector3(2.45,.064,33.61) if d.couple=="home" else escort_pos
		traveller("du","teacher",e,PI-.3,"#96705f","idle",.92)
		traveller("chen","guard",e+Vector3(-.54,0,.31),PI+.42,"#595e7d","wait",.94)
	if d.couple=="home" or int(d.sheltered)>0:
		prop("bed","bedroll",Vector3(-2.61,.068,34.02),PI/2)
	if d.resident=="waiting":
		traveller("visitor",["rider","teacher","mechanic"][p.visitor],base,1.3,"#725054","wait",.97)
		prop("satchel","satchel",base+Vector3(-.31,.02,-.26))
	elif d.resident=="admitted":
		traveller("visitor",["rider","teacher","mechanic"][p.visitor],Vector3(-3.31,.07,33.74),.3,"#725054","wait",.97)
	# 屋里留下的人和名册相符。离队、出门、失联或正在跟随时都不再占同一个位置。
	var seats:=[Vector3(-4.8,.063,31.24),Vector3(-4.81,.063,32.33),Vector3(2.38,.063,30.32),Vector3(2.42,.063,31.94),Vector3(-.15,.063,30.28)]
	for i in story.s.crew.size():
		if i==story.s.leader or i==game.buddy_index() or story.absent(i) or not story.s.crew[i].alive:continue
		if story.s.watch==1 and int(story.s.events.get("sent_water",-1))==i:continue
		traveller("home"+str(i),State.MODELS[i],seats[i],1.11 if i in [2,3] else PI-.41,"#525b48","wait")
	if d.trail.has("base"):
		board("ledger",base+Vector3(.69,.01,.73),-1.45,"值班留言")
	if d.cart in ["shop","player","flat"]:
		var cart_at:Vector3=flat+Vector3(1.49,0,1.2) if d.cart=="flat" else shop+PARKING
		if d.cart=="player":
			cart_at=d.get("cart_at",cart_at)
		prop("cart","cart",cart_at,d.get("cart_yaw",-.12) if d.cart=="player" else -.12)
	if d.rescue=="hurt" and d.cart=="crew":
		prop("cart","cart",flat+Vector3(1.49,0,1.2),-.12)
	traveller("nurse","nurse",clinic+Vector3(-.37,0,-.52),-2.78,"#546e62","wait",.95)
	for i in d.breaks:
		var position_at:Vector3=sites[story.worker_site(i)]+Vector3(-1.25,0,1.2)
		traveller("separate_"+str(i),State.MODELS[i],position_at,.34,"#877a6d","wait")
		add_site("friend"+str(i),"单独谈谈 · "+State.NAMES[i],position_at)
	if d.rescue=="hurt":
		traveller("injured",State.MODELS[d.helper],flat+Vector3(.07,0,.44),.25,"#4f635c","down")
	if d.rescue=="out":
		for who in d.team:traveller("assist"+str(who),State.MODELS[who],sites.base,0,"#68786c")
	if d.day_job=="out":
		traveller("worker",State.MODELS[d.worker],sites.base,0,"#726953")
	traveller("he","mechanic",shop+Vector3(-.56,0,0),-1.52,"#876842","wait",1.02)
	traveller("fan","teacher",kitchen+Vector3(.47,0,.19),1.48,"#7c4645","idle",.97)
	for key in walkers.keys():
		if not people[key].visible:walkers.erase(key)
	move_routes()

func move_routes() -> void:
	var now:=float(game.state.clock)
	var p:=story.plan()
	if story.market_out():
		var k:=now-float(p.run)
		var a:=leg("kitchen",p.market,1.0-absf(k)/25.0)
		set_walk("fan_teacher",a)
	if story.cart_job() or d.cart=="haul":
		var freight:bool=d.cart=="haul"
		var progress:float=(now-float(p.shop))/74.0 if freight else 1.0-(float(d.job_end)-now)/35.0
		var dest:="clinic" if freight else "flat"
		var loc:=leg("shop",dest,1.0-absf(progress*2-1.0))
		set_walk("he_mechanic",loc)
		prop("cart","cart",loc+Vector3(.79,.01,.05),people.he_mechanic.rotation.y)
	if d.rescue=="out":
		var move:=1.0-(float(d.job_end)-now)/32.0
		var location:=leg("base","flat",move)
		if d.cart=="crew":
			location=leg("base","shop",move/.35) if move<.35 else leg("shop","flat",(move-.35)/.65)
		for who in d.team:
			set_walk("assist"+str(who)+"_"+State.MODELS[who],location+Vector3(-.62 if who==d.driver else 0.0,0,.07))
		if d.cart=="crew":
			if move<.35:prop("cart","cart",sites.shop+PARKING,-.12)
			else:prop("cart","cart",location+Vector3(.74,.01,.0),people["assist"+str(d.helper)+"_"+State.MODELS[d.helper]].rotation.y)
	if d.day_job=="out":
		var move:=1.0-absf(1.0-(float(d.work_due)-now)/31.0)
		set_walk("worker_"+State.MODELS[d.worker],leg("base","kitchen",minf(1.0,move*1.65)))

func set_walk(key:String,at:Vector3) -> void:
	if not walkers.has(key):return
	walkers[key].walking=true
	walkers[key].at=at

func pull_cart(delta:float,viewer:Vector3) -> void:
	# 沿街面跟随，进屋或上楼后停在门外。位置写入周目，回来仍得从原处推走。
	var cart:Node3D=props.cart
	var at:=cart.position
	var target:Vector3=escort_pos if d.couple=="escort" else viewer
	if target.y>2 or game.district.quarter.inside(target):return
	cart_wait-=delta
	var gap:=at.distance_to(target)
	var follow:=1.0 if d.couple=="escort" else 1.74
	if gap>follow:
		if cart_wait<=0 or cart_dest.distance_to(at)<.12:
			cart_wait=.19
			cart_dest=game.district.route(at,target)
			cart_dest.y=.02
		var next:=at.move_toward(cart_dest,minf(delta*4.6,gap-follow))
		if game.district.clear_line(at,next,.65):
			cart.position=next
			var move:=next-at
			if move.length_squared()>.0001:cart.rotation.y=lerp_angle(cart.rotation.y,atan2(-move.x,-move.z),minf(1,delta*7))
	d.cart_at=cart.position
	d.cart_yaw=cart.rotation.y

func escort_near() -> bool:
	return d.couple!="escort" or escort_pos.distance_to(game.survivor.position)<6.4

func update(delta:float) -> void:
	if not visible:return
	step-=delta
	if step<=0:
		step=.10
		move_routes()
	var viewer:Vector3=game.survivor.position
	if d.couple=="escort":
		var target:Vector3=viewer if viewer.y<2 else game.district.CENTERS[2]+game.district.Quarter.FLOOR_PORTAL
		escort_wait-=delta
		if escort_pos.distance_to(target)>1.94:
			if escort_wait<=0 or escort_dest.distance_to(escort_pos)<.25:
				escort_wait=.25
				escort_dest=game.district.route(escort_pos,target)
				escort_dest.y=0
			escort_pos=escort_pos.move_toward(escort_dest,delta*2.6)
		d.elders_at=escort_pos
		set_walk("du_teacher",escort_pos)
		set_walk("chen_guard",escort_pos+Vector3(-.54,0,.31))
	if d.cart=="player":pull_cart(delta,viewer)
	for key in walkers:
		var person:Pose=people[key]
		var w:Dictionary=walkers[key]
		var dest:Vector3=w.at
		var diff:=dest-person.position
		var dis:=diff.length()
		var show_near:=viewer.distance_squared_to(dest)<(306 if game.district.economy else 590)
		person.visible=show_near
		if not show_near:
			person.position=dest
			continue
		var prev:=person.position
		if dis>3:person.position=dest
		elif dis>.005:
			person.position=person.position.move_toward(dest,delta*3.12)
			person.rotation.y=lerp_angle(person.rotation.y,atan2(-diff.x,-diff.z),.22)
		elif not w.walking:
			var dir:=viewer-person.position
			person.rotation.y=lerp_angle(person.rotation.y,atan2(-dir.x,-dir.z) if dir.length_squared()<12 else float(w.face),.13)
		person.advance(person.position.distance_to(prev),delta,false,w.mode=="down",.065 if viewer.distance_squared_to(dest)>81 else .033)
		if viewer.distance_squared_to(dest)<14:
			var center:=person.position+Vector3.UP*1.32
			var nearest:=Geometry3D.get_closest_point_to_segment(center,game.survivor.camera.global_position,viewer+Vector3.UP*1.37)
			person.soft_occlusion(nearest.distance_to(center),delta)
		elif person.fade>0:
			person.soft_occlusion(3,delta)

func closest(found:Dictionary,best:float) -> Dictionary:
	if not visible:return found
	var pos:Vector3=game.survivor.position
	for target in targets:
		var offset:Vector3=target.pos-pos
		var dist:=offset.length()
		if dist>2.45:continue
		var score:float=dist-.41*game.survivor.forward().dot(offset.normalized())-.29
		if target.site=="flat" and d.rescue=="hurt":score-=4
		if score>=best or not game.district.clear_line(pos,target.pos,1.15):continue
		found=target
		best=score
	return found
