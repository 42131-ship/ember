extends SceneTree
## 从同一个人物的原始动画和克制版动画各均匀取样，比较手腕前后、髋部上下的行程。
const Actor=preload("res://game/actor_pose.gd")

func _initialize() -> void:
	call_deferred("run")

func sample(a,clip:String) -> Vector3:
	var p:AnimationPlayer=a.clips
	var rig:Skeleton3D=a.skeleton
	var wrist:=rig.find_bone("DEF-hand.R")
	var left:=rig.find_bone("DEF-hand.L")
	var hip:=rig.find_bone("DEF-hips")
	var largest:=Vector3(-INF,-INF,-INF)
	var smallest:=Vector3(INF,INF,INF)
	p.stop()
	p.play(clip,0)
	for i in 80:
		p.seek(p.get_animation(clip).length*i/80.0,true)
		var b:=rig.get_bone_global_pose(hip).origin
		var r:=rig.get_bone_global_pose(wrist).origin
		var l:=rig.get_bone_global_pose(left).origin
		var data:=Vector3(r.z-b.z,l.z-b.z,b.y)
		largest=largest.max(data)
		smallest=smallest.min(data)
	return largest-smallest

func run() -> void:
	var failed:=false
	for id in ["rider","nurse","guard","mechanic","teacher"]:
		var a:=Actor.new()
		root.add_child(a)
		a.dress(id)
		for name in ["walk","jog","cautious"]:
			var full:=sample(a,name)
			var quiet:=sample(a,"soft/"+name)
			print(id," ",name," ORIGINAL ",full," NEW ",quiet)
			if quiet.x>=full.x or quiet.y>=full.y or full.x<=.005 or quiet.z>=full.z:
				failed=true
		a.queue_free()
	await process_frame
	print("CITY_GAIT_OK" if not failed else "CITY_GAIT_FAILED")
	quit(1 if failed else 0)
