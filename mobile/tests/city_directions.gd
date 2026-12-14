extends "res://tests/city_arrival.gd"
## 只读屏幕文字，按提示推动左摇杆。往返期间不访问目标坐标、导航格、角色位置或敌人列表。
const COMPASS:=["前方","右前方","右方","右后方","后方","左后方","左方","左前方"]

func base() -> bool:
	return await approach("oil",Vector3.ZERO,"oil")

func approach(place:String,_offset:Vector3,photo:="") -> bool:
	var label:String={"flat":"梧桐里","kitchen":"早餐铺","oil":"电台"}[place]
	var caption:="电台" if place=="oil" else "查看"
	var ui:=game.ui
	var pad:=ui.touch
	var origin:=pad.global_position+Vector2(88,pad.size.y-86)
	var last_move:=Vector2.ZERO
	var held:=false
	var last_line:=""
	for step in 130:
		if game.page!="field":break
		var msg:=ui.objective.text
		if ui.hint.visible and label in ui.hint.text and pad.interact_ready and pad.interact_caption==caption:
			if held:press(origin+last_move,false)
			await frames(6)
			await snap(photo)
			var open:=pad.global_position+pad.button_position(0)
			press(open,true)
			await frames(3)
			press(open,false)
			await frames(4)
			print("SIGN ",label," ",step," ",msg," ",game.page)
			if place=="oil":return game.page=="base"
			return game.page=="neighbour" and game.city.place==place
		var dir:=-1
		for i in [1,3,5,7,0,2,4,6]:
			if COMPASS[i] in msg:
				dir=i
				break
		if msg!=last_line:
			print("STEP ",step," ",msg)
			last_line=msg
		if dir<0:
			if held:press(origin+last_move,false)
			held=false
			last_move=Vector2.ZERO
			await frames(12)
			continue
		if not held:
			press(origin,true)
			held=true
		var requested:=Vector2.UP.rotated(float(dir)*PI/4)*38.0
		var event:=InputEventScreenDrag.new()
		event.index=1
		event.position=origin+requested
		event.relative=requested-last_move
		root.push_input(event,true)
		last_move=requested
		await frames(10)
		if step==33 and graphics:await snap(photo+"_street")
	if held:press(origin+last_move,false)
	print("STOP ",label," ",ui.objective.text," ",ui.hint.text)
	return false
