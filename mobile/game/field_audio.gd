extends Node

var sounds: Dictionary = {}
var players: Array[AudioStreamPlayer3D] = []
var slot := 0
var muted := false
var rain_loop:=AudioStreamPlayer.new()

func _ready() -> void:
	var specs := {"step":[.09,95,0.27],"drag":[.27,74,0.70],"windup":[.32,134,.48],
		"scream":[.47,338,.24],"swing":[.14,130,.85],"shot":[.23,82,.95],
		"loot":[.18,490,.13],"radio":[.35,615,.21],"door":[.28,110,.53],"tins":[.77,690,.26],"glass":[.36,1780,.28],"sift":[.57,94,.73],
		"latch":[.47,162,.31],"tin_roll":[1.56,341,.23],"knock":[.92,186,.25],"drip":[.26,540,.14],"cough":[.63,122,.72],"rush":[.24,81,.81],"gust":[1.24,122,.98]}
	for id in specs:
		var p: Array = specs[id]
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = 16000
		var samples := int(16000 * float(p[0]))
		var bytes := PackedByteArray()
		bytes.resize(samples*2)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		var previous := 0.0
		for i in samples:
			var t := float(i)/16000
			var u := float(i)/samples
			previous = lerpf(previous,rng.randf_range(-1,1),.48)
			var tone := sin(TAU * float(p[1]) * t * (1.0-.29*u))
			var envelope := minf(1.0,t/.008)*pow(1.0-u,2)
			if id=="tins":
				var strike := fmod(t,.14)
				tone = sin(TAU*692*t)*.56+sin(TAU*1097*t)*.38
				envelope = exp(-strike*31.0)*(1-u)
			if id=="glass":
				var flake:=fmod(t,.067)
				tone=sin(TAU*(1700+300*floorf(t/.067))*t)
				envelope=exp(-flake*67)*(1-u)
			if id=="sift":
				envelope*=.58+.36*sin(t*55)
			if id=="drip":
				tone=sin(TAU*(480+285*u)*t)
			if id=="latch":
				var t0:=t if t<.14 else t-.14
				tone=.41*sin(TAU*138*t0)+.21*sin(TAU*680*t0)
				envelope=exp(-t0*26)*minf(1,t0*430)
			if id=="tin_roll":
				var phase:=fmod(11*t-2.8*t*t,1.0)
				tone=.42*sin(TAU*774*t)+.26*sin(TAU*1378*t)
				envelope=(.064+exp(-phase*8))*pow(1-u,1.28)*minf(1,t*400)
			if id=="knock":
				var elapsed:=t if t<.37 else t-.37
				tone=.57*sin(TAU*196*elapsed)+.31*sin(TAU*384*elapsed)
				envelope=exp(-elapsed*20)*minf(1.0,elapsed*650.0)
			if id=="cough":
				envelope=sin(minf(1,fmod(t,.31)*4)*PI)*(1-u*.49)
			if id=="gust":
				envelope=sin(PI*u)*.63
			var value := lerpf(tone,previous,float(p[2])) * envelope
			bytes.encode_s16(i*2,int(value*17000))
		stream.data = bytes
		sounds[id] = stream
	var bed:=AudioStreamWAV.new()
	bed.mix_rate=16000
	bed.format=AudioStreamWAV.FORMAT_16_BITS
	bed.loop_mode=AudioStreamWAV.LOOP_FORWARD
	bed.loop_end=64000
	var data:=PackedByteArray()
	data.resize(128000)
	var weather_rng:=RandomNumberGenerator.new()
	weather_rng.seed=821
	var rumble:=0.0
	for j in bed.loop_end:
		var drop:=weather_rng.randf_range(-1,1)
		rumble=lerpf(rumble,drop,.052)
		data.encode_s16(j*2,int(13100*(.21*drop+rumble)))
	bed.data=data
	rain_loop.stream=bed
	add_child(rain_loop)
	for i in 8:
		var player := AudioStreamPlayer3D.new()
		player.unit_size = 3.2
		player.max_distance = 24
		add_child(player)
		players.append(player)

func weather(rain: float, inside: bool) -> void:
	if muted or rain<.02 or DisplayServer.get_name()=="headless":
		rain_loop.stop()
		return
	rain_loop.volume_db=linear_to_db(rain*(.14 if inside else .47))
	if not rain_loop.playing:
		rain_loop.play()

func play_at(id: String, at: Vector3, gain:=1.0) -> void:
	if muted or DisplayServer.get_name()=="headless" or not sounds.has(id):
		return
	var player := players[slot]
	slot = (slot+1)%players.size()
	player.volume_db=linear_to_db(maxf(.01,gain))
	player.position = at + Vector3.UP
	player.stream = sounds[id]
	player.play()

func _exit_tree() -> void:
	stop_all()
	rain_loop.stream=null

func stop_all() -> void:
	rain_loop.stop()
	for player in players:
		player.stop()
		player.stream=null
