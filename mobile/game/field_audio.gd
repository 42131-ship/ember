extends Node

var sounds: Dictionary = {}
var players: Array[AudioStreamPlayer3D] = []
var slot := 0
var muted := false

func _ready() -> void:
	var specs := {"step":[.09,95,0.27],"drag":[.27,74,0.70],"windup":[.32,134,.48],
		"scream":[.47,338,.24],"swing":[.14,130,.85],"shot":[.23,82,.95],
		"loot":[.18,490,.13],"radio":[.35,615,.21],"door":[.28,110,.53]}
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
			var value := lerpf(tone,previous,float(p[2])) * envelope
			bytes.encode_s16(i*2,int(value*17000))
		stream.data = bytes
		sounds[id] = stream
	for i in 8:
		var player := AudioStreamPlayer3D.new()
		player.unit_size = 3.2
		player.max_distance = 24
		add_child(player)
		players.append(player)

func play_at(id: String, at: Vector3) -> void:
	if muted or DisplayServer.get_name()=="headless" or not sounds.has(id):
		return
	var player := players[slot]
	slot = (slot+1)%players.size()
	player.position = at + Vector3.UP
	player.stream = sounds[id]
	player.play()

func stop_all() -> void:
	for player in players:
		player.stop()
		player.stream=null
