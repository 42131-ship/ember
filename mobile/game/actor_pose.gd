extends Node3D

const Art = preload("res://game/street_art.gd")
const DYES := ["#596b68","#827360","#637083","#614f4a","#727768","#8a8d81","#4b5352","#5f6758"]
static var instances:Dictionary={}
var armed := false
var skeleton: Skeleton3D
var clips: AnimationPlayer
var right_hand := -1
var one_shot_time := 0.0
var cautious:=false
var low:=false
var infected:=false
var gait:=0
var rushing:=false
var waiting:=false
var pace_scale:=1.0
var variant:=0
var pieces:Array[MeshInstance3D]=[]
var fade:=0.0
var accumulated:=0.0
var travelled:=0.0
var clip_age:=0.0
var moving:=false
var rest_clip:="idle"

## 以每条骨骼轨道的平均朝向为基准，保留上身前倾和肘部弯曲，只收小周期摆幅。
## 新建动作库供同款骨架共用，不在逐帧阶段改写骨骼，不动感染者和直接交互动作。
static var quiet_sets:Dictionary={}

static func reduce_sway(source:Animation,is_jog:bool) -> Animation:
	var result:=source.duplicate() as Animation
	for track in result.get_track_count():
		var path:=result.track_get_path(track)
		var count:=result.track_get_key_count(track)
		if path.get_subname_count()==0 or count<2:continue
		var bone:=str(path.get_subname(0))
		if bone=="DEF-hips" and result.track_get_type(track)==Animation.TYPE_POSITION_3D:
			var center:=Vector3.ZERO
			for k in count:center+=Vector3(result.track_get_key_value(track,k))
			center/=count
			for k in count:
				var point:Vector3=result.track_get_key_value(track,k)
				result.track_set_key_value(track,k,center+(point-center)*Vector3(.74,.68 if is_jog else .57,.95))
			continue
		if result.track_get_type(track)!=Animation.TYPE_ROTATION_3D:continue
		var factor:=1.0
		if bone.begins_with("DEF-upper_arm"):factor=.66 if is_jog else .46
		elif bone.begins_with("DEF-forearm"):factor=.65 if is_jog else .55
		elif bone.begins_with("DEF-shoulder") or bone.begins_with("DEF-spine"):factor=.65 if is_jog else .48
		elif bone in ["DEF-head","DEF-neck"]:factor=.62
		else:continue
		var neutral:Quaternion=result.track_get_key_value(track,0)
		for k in range(1,count-1):
			var sample:Quaternion=result.track_get_key_value(track,k)
			neutral=neutral.slerp(sample,1.0/(k+1))
		for k in count:
			result.track_set_key_value(track,k,neutral.slerp(result.track_get_key_value(track,k),factor).normalized())
	return result

func add_quiet_set(id:String) -> void:
	if not quiet_sets.has(id):
		var library:=AnimationLibrary.new()
		for key in ["walk","jog","cautious","idle"]:
			library.add_animation(key,reduce_sway(clips.get_animation(key),key=="jog"))
		quiet_sets[id]=library
	clips.add_animation_library("soft",quiet_sets[id])

func dress(model: Variant) -> void:
	var id:String=model.resource_path.get_file().get_basename() if model is PackedScene else str(model)
	infected=id in ["walker","screamer","bloater"]
	var skin:=Art.instance(id+"_skin")
	add_child(skin)
	skeleton=skin.find_children("*","Skeleton3D",true,false)[0]
	clips=skin.find_children("*","AnimationPlayer",true,false)[0]
	for mesh in skin.find_children("*","MeshInstance3D",true,false):
		pieces.append(mesh)
	clips.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for loop in ["idle","walk","jog","aim","search","cautious","standby","drag","rush","hunch","reach"]:
		if clips.has_animation(loop):
			clips.get_animation(loop).loop_mode=Animation.LOOP_LINEAR
	if not infected:add_quiet_set(id)
	right_hand=skeleton.find_bone("DEF-hand_R")
	if right_hand<0:
		right_hand=skeleton.find_bone("DEF-hand.R")
	clips.play("idle" if infected else "soft/idle")
	clips.advance(0.0)

func variation(value:int, walk_type:int) -> void:
	variant=value
	gait=walk_type
	pace_scale=.91+float((value>>4)%15)*.012
	var jacket:=Color(DYES[posmod(value,DYES.size())])
	var trousers:=Color(DYES[posmod(value>>7,DYES.size())]).darkened(.22)
	if infected:
		for mesh in pieces:
			for i in mesh.mesh.get_surface_count():
				var material:=mesh.get_active_material(i) as StandardMaterial3D
				if material==null:
					continue
				if material in [Art.finish("Canvas"),Art.finish("Coat"),Art.finish("Leather"),Art.finish("Denim")]:
					var dye:=trousers if material==Art.finish("Denim") else jacket
					var key:="%d/%s"%[material.get_instance_id(),dye.to_html()]
					if not instances.has(key):
						var cloth:=material.duplicate() as StandardMaterial3D
						cloth.albedo_color=dye
						instances[key]=cloth
					mesh.set_surface_override_material(i,instances[key])
		scale=Vector3.ONE*(.934+.011*((value>>13)%12))
	clips.seek(clips.current_animation_length*(value%97)/97.0,true)

func fade_near_camera(follower:=false) -> void:
	# 只改变当前人物的近处像素，避免透视时整身闪灭或改变其他角色的共享材质。
	for mesh in pieces:
		for i in mesh.mesh.get_surface_count():
			var material:=mesh.get_active_material(i) as StandardMaterial3D
			if material==null:
				continue
			var key:="fade/%d/%d"%[material.get_instance_id(),int(follower)]
			if not instances.has(key):
				var surface:=material.duplicate() as StandardMaterial3D
				surface.distance_fade_mode=BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				surface.distance_fade_min_distance=1.05 if follower else .24
				surface.distance_fade_max_distance=1.71 if follower else .72
				instances[key]=surface
			mesh.set_surface_override_material(i,instances[key])

func soft_occlusion(gap:float, delta:float) -> void:
	var desired:=.91*(1.0-smoothstep(.20,.73,gap))
	if fade==0.0 and desired==0.0:
		return
	fade=move_toward(fade,desired,delta*6.7)
	for mesh in pieces:
		# 兼容渲染器通过像素渐隐和遮挡剔除处理挡住视线的同伴。
		mesh.visible=fade<.77

func play_action(clip: StringName, duration: float) -> void:
	if not clips or not clips.has_animation(clip):
		return
	one_shot_time=duration
	clips.stop(true)
	clips.play(clip,.07,clips.get_animation(clip).length/maxf(.1,duration))

func hand_transform() -> Transform3D:
	return skeleton.global_transform*skeleton.get_bone_global_pose(right_hand)

func advance(distance:float, delta:float, searching:=false, down:=false, interval:=0.0) -> void:
	accumulated+=delta
	travelled+=distance
	if accumulated<interval:
		return
	delta=accumulated
	var speed:=travelled/maxf(delta,.001)
	accumulated=0
	travelled=0
	one_shot_time=maxf(0,one_shot_time-delta)
	var was_moving:=moving
	moving=speed>(.17 if was_moving else .36)
	if down or one_shot_time<=0:
		var next:=rest_clip
		var rate:=pace_scale
		if down:
			next="down"
		elif infected:
			if moving:
				next="rush" if rushing else ("jog" if speed>2.03 else "drag" if gait==1 else "walk")
				var reference:=3.9 if rushing else 2.8 if next=="jog" else 1.46
				rate=clampf(speed/reference,.56,1.5)*pace_scale
			elif waiting:
				next="hunch" if gait==2 else "reach"
			elif gait==2:
				next="hunch"
		elif searching:
			next="low" if low else "search"
		elif moving:
			next="cautious" if cautious else ("jog" if speed>(2.35 if clips.assigned_animation=="soft/jog" else 2.63) else "walk")
			rate=clampf(speed/(3.12 if next=="jog" else 1.58),.57,1.38)
		elif armed:
			next="aim"
		if not infected and next in ["idle","walk","cautious","jog"]:next="soft/"+next
		if clips.assigned_animation!=next:
			var stride:=clips.assigned_animation in ["soft/walk","soft/jog"] and next in ["soft/walk","soft/jog"]
			var phase:=clips.current_animation_position/maxf(clips.current_animation_length,.001) if stride else 0.0
			clips.play(next,.19 if not infected else .16,rate)
			if stride:clips.seek(phase*clips.current_animation_length,true)
			clip_age=0.0
		elif moving and not searching and not down:
			clips.play(next,-1,rate)
	clips.advance(delta)
	clip_age+=delta
