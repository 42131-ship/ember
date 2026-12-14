extends RefCounted

# 地图只保存能亲眼看见的格子、实走线段以及听者当时的位置和粗略角度。
const District=preload("res://game/district.gd")
const PERIOD:=20.0
const FADE:=3.0
var data:Dictionary
var last:=Vector3.INF
var last_yaw:=-INF
var interval:=0.0

func setup(state) -> void:
	if not state.events.has("atlas"):
		state.events.atlas={"rooms":[{},{}],"steps":[{},{}],"seen":[{},{}],"notes":[],"reports":[],
			"marks":[],"stamp":0.0}
	data=state.events.atlas
	last=Vector3.INF
	last_yaw=-INF
	interval=0.0

static func storey(p:Vector3) -> int:
	return int(p.y>2.6)

static func xy(v:Vector3) -> Vector2:
	return Vector2(v.x,v.z)

static func tile(v:Vector3) -> Vector2i:
	return Vector2i(roundi(v.x),roundi(v.z))

func observe(game,delta:float,force:=false) -> void:
	interval-=delta
	if interval>0 and not force:
		return
	interval=.21
	var hero=game.survivor
	var at:Vector3=hero.position
	var yaw:float=hero.yaw.rotation.y
	var floor_id:=storey(at)
	var origin:=tile(at)
	var cells:Dictionary=data.rooms[floor_id]
	var track:Dictionary=data.steps[floor_id]
	if not force and at.distance_squared_to(last)<.14 and absf(angle_difference(yaw,last_yaw))<.39:
		return
	if last.is_finite() and storey(last)==floor_id and last.distance_squared_to(at)<9:
		var previous:=tile(last)
		if previous!=origin:
			var pair:=Vector4i(previous.x,previous.y,origin.x,origin.y) if previous<origin else Vector4i(origin.x,origin.y,previous.x,previous.y)
			track[pair]=true
	last=at
	last_yaw=yaw
	var district=game.district
	var eye:=at+Vector3.UP*1.27
	var space:PhysicsDirectSpaceState3D=district.get_world_3d().direct_space_state
	var query:=PhysicsRayQueryParameters3D.create(eye,eye,1)
	cells[origin]=2 if district.quarter.inside(at) else 1
	var range_m:=3.35 if game.state.phase()!=3 or game.state.lamp>0 else 2.5
	for i in 24:
		var dir:Vector3=Vector3.FORWARD.rotated(Vector3.UP,yaw+i*TAU/24)
		var reach:=range_m if i<=6 or i>=18 else 1.21
		query.to=eye+dir*reach
		var hit:=space.intersect_ray(query)
		if not hit.is_empty():
			reach=maxf(0.0,eye.distance_to(hit.position)-.17)
			var wall:=tile(hit.position)
			if wall!=origin and not cells.has(wall):
				cells[wall]=3
		var distance:=.49
		while distance<=reach:
			var sample:=at+dir*distance
			var cell:=tile(sample)
			if not cells.has(cell) or cells[cell]==3:
				cells[cell]=2 if district.quarter.inside(sample) else 1
			distance+=.56
	if floor_id==1:
		data.seen[1]["合租间"]=origin if not data.seen[1].has("合租间") else data.seen[1]["合租间"]
		return
	for i in District.CENTERS.size():
		var main:Vector3=District.Refuge.RADIO if i==0 and game.city.active() else District.CENTERS[i]
		var threshold:=main if i==0 else main+Vector3(0,0,5.6)
		if at.distance_to(threshold)<4.3 and district.clear_line(at,threshold):
			data.seen[0][game.state.SIGNS[District.NAMES[i]]]=origin if not data.seen[0].has(game.state.SIGNS[District.NAMES[i]]) else data.seen[0][game.state.SIGNS[District.NAMES[i]]]
	for i in District.Quarter.SHOP_LOTS.size():
		var shop:Vector2=District.Quarter.SHOP_LOTS[i]
		var title:String=District.Quarter.Table.ROOMS["S%d"%(i+16)].site
		if not data.seen[0].has(title) and absf(at.x-shop.x)<2.87 and absf(at.z-shop.y)<3.7:
			data.seen[0][title]=origin

func hear(source:Vector3,listener:Vector3,stamp:float,key:String,label:String,muffled:bool) -> void:
	if storey(source)!=storey(listener) or source.distance_squared_to(listener)<.10:
		return
	var angle:=snappedf((xy(source)-xy(listener)).angle(),PI/6)
	var width:=deg_to_rad(100 if muffled else 64)
	var entry:={"origin":tile(listener),"floor":storey(listener),"angle":angle,"width":width,"stamp":stamp,"key":key,"label":label}
	for i in range(data.notes.size()-1,-1,-1):
		var old:Dictionary=data.notes[i]
		if old.key==key or (old.floor==entry.floor and absf(angle_difference(angle,old.angle))<.65):
			if stamp-old.stamp<.36:
				return
			data.notes.remove_at(i)
	data.notes.push_front(entry)
	if data.notes.size()>2:
		data.notes.pop_back()

func visible_notes(now:float, floor_id:int, recent_only:=false) -> Array:
	var result:=[]
	for note in data.notes:
		if note.floor==floor_id and now-note.stamp<(FADE if recent_only else PERIOD):
			result.append(note)
	return result

func remember(note:Dictionary) -> void:
	for saved in data.marks:
		if saved.key==note.key:
			return
	data.marks.push_front(note.duplicate())
	if data.marks.size()>4:
		data.marks.pop_back()

func report(route:Array, stamp:float) -> void:
	if route.is_empty():
		return
	data.reports.push_front({"path":route.duplicate(),"stamp":stamp})
	if data.reports.size()>6:
		data.reports.pop_back()
	data.stamp=stamp

func forget(key:String) -> void:
	for set_name in ["notes","marks"]:
		for i in range(data[set_name].size()-1,-1,-1):
			if data[set_name][i].key==key:
				data[set_name].remove_at(i)
