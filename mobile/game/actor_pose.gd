extends Node3D

const Art = preload("res://game/street_art.gd")

var joints: Array[Node3D] = []
var forearms: Array[Node3D] = []
var armed := false
var phase := 0.0
var amount := 0.0

func dress(model: PackedScene) -> void:
	var skin := Art.instance(model.resource_path.get_file().get_basename())
	add_child(skin)
	for prefix in ["LegL","LegR","ArmL","ArmR"]:
		var joint := skin.find_child(prefix+"*",true,false) as Node3D
		joints.append(joint)

	for prefix in ["ForeL","ForeR"]:
		forearms.append(skin.find_child(prefix+"*",true,false) as Node3D)

func advance(distance: float, delta: float) -> void:
	phase=fmod(phase+distance*5.9,TAU)
	amount=move_toward(amount, minf(1.0,distance/maxf(.001,delta)*.46),delta*7.0)
	var wave := sin(phase)*amount
	for index in joints.size():
		if joints[index]:
			var sign_value := 1.0 if index==0 or index==3 else -1.0
			joints[index].rotation.x = wave*sign_value*(.50 if index<2 else .32)
	for index in forearms.size():
		if not forearms[index]:
			continue
		var side := -1.0 if index==0 else 1.0
		var shoulder := joints[index+2]
		if armed:
			shoulder.rotation = Vector3(.49+wave*.045,side*.14,-side*.15)
			forearms[index].rotation = Vector3(1.27,-side*.29,-side*.14)
		else:
			shoulder.rotation.z = 0
			shoulder.rotation.y = 0
			forearms[index].rotation = Vector3(.17+wave*.10,0,0)
	position.y=absf(cos(phase))*.038*amount
