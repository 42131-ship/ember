extends "res://game/infected.gd"

signal struck(amount: int, strain: int)
signal sounded(source: Vector3, kind: String)
const ActorPose=preload("res://game/actor_pose.gd")
const SNAPSHOT:=["kind","position","rotation","anchor","health","alert","last_known","next_step","sense_wait",
	"route_wait","attack_wait","windup","stagger","noise_wait","pace","hesitation","rush","breath","wander",
	"interested","pause_time","survey","sample","mode","charge","step_number","observed"]
var kind:=0
var tag:=""
var district
var figure:=ActorPose.new()
var anchor:=Vector3.ZERO
var next_step:=Vector3.ZERO
var wander:=Vector3.ZERO
var route_wait:=0.0
var windup:=0.0
var stagger:=0.0
var noise_wait:=0.0
var night:=false
var pace:=0.0
var character_seed:=0
var temperament:=0
var hearing:=1.0
var perception:=1.0
var stride:=1.0
var memory:=6.5
var hesitation:=0.0
var rush:=0.0
var breath:=0.0
var charge:=0.0
var interested:=0.0
var pause_time:=0.0
var survey:=0.0
var sample:=0
var mode:="徘徊"
var observed:=false
var step_number:=0
var far_wait:=0.0
var elapsed:=0.0

func _ready() -> void:
	super._ready()
	collision_mask|=8
	var rng:=RandomNumberGenerator.new()
	rng.seed=character_seed
	temperament=rng.randi_range(0,3)
	hearing=rng.randf_range(.84,1.19)
	perception=rng.randf_range(.83,1.09)
	stride=rng.randf_range(.83,1.12)
	memory=rng.randf_range(5.4,8.25)
	pause_time=rng.randf_range(1.1,6.4)
	rotation.y=rng.randf_range(-PI,PI)
	noise_wait=rng.randf_range(1.15,4.7)
	sense_wait=rng.randf_range(0,.27)
	breath=rng.randf_range(1.8,5.3)
	add_child(figure)
	figure.dress(["walker","screamer","bloater"][kind])
	figure.variation(character_seed,rng.randi_range(0,2))
	health=[6,4,10][kind]
	anchor=position
	wander=position
	next_step=position

func snapshot() -> Dictionary:
	var values:={"seed":character_seed}
	for field in SNAPSHOT:
		values[field]=get(field)
	return values

func resume(info:Dictionary) -> void:
	for field in SNAPSHOT:
		if info.has(field):
			set(field,info[field])
	if windup>0:
		figure.play_action("lunge",windup)
	elif stagger>0:
		figure.play_action("stumble",stagger)

func next_random() -> float:
	sample+=1
	return float(posmod(hash("%d|%d|%d"%[sample*7457,character_seed,sample*233]),10007))/10007

func hear(source:Vector3, noise_range:float) -> void:
	if not active or absf(position.y-source.y)>2.3 or position.distance_squared_to(source)>noise_range*noise_range:
		return
	if alert<=0:
		hesitation=.16+next_random()*(.22 if temperament==1 else .87)
		if noise_range>=18.0:
			hesitation*=.5
		route_wait=0.0
	interested=minf(2.5,interested+.32)
	survey=0.0
	last_known=source
	alert=memory+interested*.56
	mode="循声"

func hurt(amount: int) -> bool:
	health-=amount
	stagger=.37 if kind!=2 else .21
	windup=0
	charge=0
	rush=0
	hear(target.global_position,100)
	hesitation=0
	figure.play_action("hit" if next_random()>.38 else "stumble",stagger+.17)
	if health<=0:
		active=false
		collision_layer=0
		return true
	return false

func watch_target(distance:float, gap:Vector3) -> void:
	var front:=-transform.basis.z
	var radius:float=(8.8 if night else 11.25)*perception*(1.0-district.weather.haze*.29)
	if target.crouching and alert<=0:
		radius*=.7
	observed=distance<radius and absf(gap.y)<2.1 and (distance<2.6 or front.dot(gap.normalized())>-.10)
	if observed:
		observed=visible_from(position+Vector3.UP*1.32,target.position+Vector3.UP*1.1)
	if observed:
		if alert<=0:
			hesitation=.13+.38*next_random()
		alert=memory
		last_known=target.position
		survey=0.0
		mode="追赶"
		if distance>3.65 and distance<7.85 and breath<=0 and charge<=0 and rush<=0 and stagger<=0 and (kind==1 or temperament==1):
			charge=.48
			breath=6.2+next_random()*3.7
			sounded.emit(position,"rush")

func plan_wander() -> void:
	pause_time=4.5+next_random()*8
	var offset:=Vector3.FORWARD.rotated(Vector3.UP,TAU*next_random())*(1.3+next_random()*2.8)
	var cell:Vector2i=district.walkable_cell(anchor+offset)
	if district.navigation.region.has_point(cell) and not district.navigation.is_point_solid(cell):
		wander=Vector3(cell.x,0,cell.y)

func walk_to(goal:Vector3,delta:float) -> void:
	var flat:=goal-position
	flat.y=0
	if flat.length_squared()<.32:
		if alert>0 and not observed:
			mode="搜寻"
			survey+=delta
			rotation.y+=delta*sin(survey*2.6)*1.68
			if survey>1.85+temperament*.34:
				alert=0
				wander=position
				pause_time=4.25
		return
	if route_wait<=0 or position.distance_squared_to(next_step)<.035:
		route_wait=.29 if alert>0 else .62
		if district.clear_line(position,goal,.65) and district.clear_line(position,goal,1.34):
			next_step=goal
		else:
			next_step=district.route(position,goal)
	var step:=next_step-position
	step.y=0
	if step.length()<=.1:
		return
	step=step.normalized()
	var speed:float=[1.70,2.14,1.22][kind]*stride
	speed*=1.16 if night else 1.0
	if alert<=0:
		speed*=.52
	elif not observed:
		speed*=.80
	if rush>0 and observed:
		speed=3.98*stride
		mode="短冲"
	elif figure.gait==1:
		speed*=.91+.12*sin(pace)
	velocity.x=step.x*speed
	velocity.z=step.z*speed
	rotation.y=lerp_angle(rotation.y,atan2(-step.x,-step.z),1-exp(-delta*10.0))
	pace+=delta*speed*4.0

func _physics_process(delta: float) -> void:
	if not active or not is_instance_valid(target):
		return
	var gap:=target.global_position-global_position
	var distance:=gap.length()
	# 视野之外的空闲个体低频更新，有线索时立即恢复物理步进。
	if distance>27 and alert<=0:
		elapsed+=delta
		far_wait-=delta
		if far_wait>0:
			return
		far_wait=.32+float(character_seed%8)*.022
		delta=elapsed
	elapsed=0
	attack_wait-=delta
	noise_wait-=delta
	sense_wait-=delta
	route_wait-=delta
	breath-=delta
	pause_time-=delta
	interested=maxf(0,interested-delta*.26)
	alert=maxf(0,alert-delta)
	stagger=maxf(0,stagger-delta)
	hesitation=maxf(0,hesitation-delta)
	if sense_wait<=0:
		sense_wait=.185+float(temperament)*.039
		watch_target(distance,gap)
	if charge>0:
		charge-=delta
		if charge<=0 and observed and distance>2.1:
			rush=.84
	if rush>0:
		rush-=delta
		if not observed or distance<1.52:
			rush=0
		elif rush<=0 and distance>2.8:
			stagger=.4
			figure.play_action("stumble",.52)
	if windup>0:
		windup-=delta
		if windup<=0 and distance<1.7 and visible_from(position+Vector3.UP,target.position+Vector3.UP):
			struck.emit([13,9,20][kind],[7,5,11][kind])
	velocity.x=0
	velocity.z=0
	if stagger<=0 and windup<=0:
		if hesitation>0 or charge>0:
			mode="迟疑"
			rotation.y=lerp_angle(rotation.y,atan2(position.x-last_known.x,position.z-last_known.z),1-exp(-delta*8.8))
		elif distance<1.43 and attack_wait<=0 and visible_from(position+Vector3.UP,target.position+Vector3.UP):
			windup=(.56 if kind!=2 else .83)+next_random()*.12
			attack_wait=windup+1.37+next_random()*.36
			mode="扑击"
			figure.play_action("lunge" if next_random()>.45 else "swipe",windup+.26)
			sounded.emit(position,"windup")
		else:
			if alert<=0:
				mode="徘徊"
				if pause_time<=0:
					plan_wander()
			walk_to(last_known if alert>0 else wander,delta)
	velocity.y=-.18 if is_on_floor() else velocity.y-16*delta
	move_and_slide()
	figure.rushing=rush>0
	figure.waiting=mode in ["迟疑","搜寻"]
	figure.rotation.z=lerpf(figure.rotation.z,(-.15 if stagger>0 else .044*sin(pace)+.045*(figure.gait-1)),minf(1,delta*8))
	figure.rotation.x=lerpf(figure.rotation.x,-.20 if windup>0 else -.12 if figure.gait==1 else -.036,minf(1,delta*7))
	figure.visible=distance<33.0
	if figure.visible:
		figure.advance(Vector2(get_real_velocity().x,get_real_velocity().z).length()*delta,delta,false,false,.08 if distance>17 else .033 if distance>8 else 0.0)
	if noise_wait<=0 and distance<17:
		noise_wait=(3.8 if kind==1 else 2.3)+next_random()*1.5
		sounded.emit(position,"scream" if kind==1 and alert>0 and observed else "drag")
