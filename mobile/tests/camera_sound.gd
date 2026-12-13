extends "res://tests/campaign_run.gd"

var lamp:bool
func run() -> void:
	root.size=Vector2i(1152,648)
	game=preload("res://campaign.tscn").instantiate()
	game.state.save_path=path
	root.add_child(game)
	game.ui.touch_mode=true
	await frames(4)
	game.start_run(true,781329)
	var hero:=game.survivor
	var city:=game.district
	var current:=game.enemies[0]
	for enemy in game.enemies:
		enemy.set_physics_process(false)
		enemy.collision_layer=0
	hero.position=Vector3(0,0,17)
	hero.yaw.rotation.y=0
	hero.pitch.rotation.x=-.115
	await frames(45)
	var deflection:=hero.camera.unproject_position(hero.position+Vector3.UP*1.68).x/root.get_visible_rect().size.x
	check(deflection>=.30 and deflection<=.34 and is_equal_approx(hero.camera.fov,64.0) and absf(hero.arm.spring_length-2.15)<.02,"宽景人物占位 %.3f"%deflection)
	game.ui.touch.fingers[3]=4
	await frames(15)
	check(absf(hero.camera.fov-58)<.1 and absf(hero.arm.spring_length-1.65)<.02,"按住聚焦收至 58°")
	game.ui.touch.reset_input()
	await frames(28)
	game.queue_action(&"shoulder")
	await frames(35)
	var left:=hero.camera.unproject_position(hero.position+Vector3.UP*1.68).x/root.get_visible_rect().size.x
	check(left>.65 and left<.7,"左右换肩平滑越过中心 %.3f"%left)
	game.open_menu("camera")
	game.choose("view")
	game.choose("sens/-0.1")
	game.choose("fine/0.1")
	game.choose("quality")
	game.field()
	for enemy in game.enemies:
		enemy.set_physics_process(false)
	await frames(24)
	check(hero.close_view and absf(hero.arm.spring_length-1.95)<.02 and is_equal_approx(hero.sensitivity,.9) and is_equal_approx(hero.focus_sensitivity,.75),"近景与两个灵敏度分开调节")
	check(city.economy and not city.weather.effects_on and not city.sun.shadow_enabled,"省电档关闭实时日照阴影、粒子")
	game.checkpoint()
	game.start_run(false)
	check(hero.close_view and hero.shoulder_side==-1 and city.economy,"重进保留视角和省电设置")
	game.apply_detail(false)
	hero.shoulder_side=1
	hero.close_view=false
	hero.position=Vector3(2.865,0,35.696)
	hero.yaw.rotation.y=0
	hero.pitch.rotation.x=-.115
	await frames(52)
	check(hero.arm.get_hit_length()>1.42 and hero.shoulder_side==1 and hero.pitch.position.x<0,"油站窗板与储藏间夹角暂时借用左侧视野 %.2f 米"%hero.arm.get_hit_length())
	hero.position=Vector3(0,0,17)
	await frames(55)
	check(hero.corner_side==0 and hero.pitch.position.x>.64,"离开夹角回到玩家选定的右肩")
	hero.shoulder_side=-1
	hero.close_view=true
	await frames(37)
	var blocked:=0
	var hidden:=0
	var min_arm:=10.0
	for enemy in game.enemies:
		enemy.set_physics_process(false)
		enemy.collision_layer=0
	hero.yaw.rotation.y=0
	var entrance:Vector3=District.CENTERS[1]+Vector3(-2.22,0,5.35)
	hero.position=entrance+Vector3.BACK*1.69
	await frames(8)
	for n in 20:
		for tick in 60:
			var k:=tick/59.0
			hero.position=entrance+Vector3.BACK*lerpf(1.69,-1.69,1.0-k if n%2 else k)
			hero.velocity=Vector3.ZERO
			await physics_frame
			min_arm=minf(min_arm,hero.arm.get_hit_length())
			var ray:=PhysicsRayQueryParameters3D.create(hero.yaw.global_position,hero.camera.global_position,1)
			if not hero.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				blocked+=1
			if not game.player_pose.is_visible_in_tree():
				hidden+=1
	check(blocked==0 and hidden==0,"门框来回 20 次，穿墙 %d 帧、整人闪灭 %d 帧、最短 %.2f 米"%[blocked,hidden,min_arm])
	hero.position=District.CENTERS[1]+Vector3(0,.03,-4.63)
	hero.yaw.rotation.y=PI
	await frames(6)
	var retracted:=hero.arm.get_hit_length()
	check(retracted>0 and retracted<.82 and game.player_pose.visible,"背靠实墙自动缩近 %.2f 米"%retracted)
	hero.position=Vector3(0,0,20)
	hero.yaw.rotation.y=0
	await frames(4)
	check(hero.arm.spring_length<1.30,"离墙后保留短暂停顿，避免门框抽动")
	await frames(70)
	check(absf(hero.arm.spring_length-1.95)<.025,"离墙后恢复跟随距离")
	var person:=game.enemies[0]
	person.position=Vector3(0,0,15)
	person.alert=0
	person.hearing=1
	city.weather.rain=0
	game.make_noise(hero.position,2.3)
	check(person.alert==0,"安静轻翻未惊动五米外路人")
	game.make_noise(hero.position,8)
	check(person.alert>0 and person.mode=="循声","快翻让相同个体进入查找")
	var strength:=city.weather.strength(Vector3(0,0,20),Vector3(0,0,15),8,city)
	city.weather.rain=1
	check(city.weather.strength(Vector3(0,0,20),Vector3(0,0,15),8,city)<strength,"雨声影响户外传播")
	var east:=District.CENTERS[1]+Vector3(8.0,0,.5)
	var inside:=east-Vector3(2.7,0,0)
	city.weather.rain=0
	check(city.weather.strength(east,inside,8,city)<8,"墙体削弱声音")
	var sky:={}
	for slot in [0.0,.34,.69]:
		city.weather.update_weather(19,0,slot,hero.position,false)
		sky[city.weather.title()]=true
	check(sky.size()==3,"一班内经历低云、雾和雨")
	for slot in [0.0,.34,.69]:
		city.weather.update_weather(19,0,slot,inside,true)
		if city.weather.rain>.5:
			check(not city.weather.drops.visible,"有顶区域隔雨")
	var id:=person.tag
	var variant:=person.character_seed
	person.hurt(1)
	person.last_known=hero.position
	var remaining:=person.health
	game.checkpoint()
	game.start_run(false)
	var restored:=false
	for enemy in game.enemies:
		if enemy.tag==id:
			restored=enemy.character_seed==variant and enemy.health==remaining and enemy.last_known.distance_to(hero.position)<.01 and enemy.stagger>0
	check(restored,"重载保留同一个体服饰、受创和最后线索")
	var previous:=game.enemies.size()
	game.pressure=true
	game.spawn_wave()
	check(game.enemies.size()==previous,"已有高压时不叠加新一波")
	game.pressure=false
	game.relief=0
	game.spawn_wave()
	var far:=true
	for i in range(previous,game.enemies.size()):
		var e=game.enemies[i]
		far=far and e.position.distance_to(hero.position)>=13.5
	check(far and game.enemies.size()<=15 and game.enemies.size()>previous,"增援避开近处和可见街口，活跃上限十五")
	game.start_run(true,918)
	check(game.enemies[0].character_seed!=variant,"新周目重抽感染者外观与性情")
	close_test()
