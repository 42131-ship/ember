extends RefCounted

const ROOT := "res://assets/street/"
const CLASSIC := {"ink":"Soot","green":"Enamel","paint":"TileGreen","brass":"Saffron",
	"cream":"Ivory","rust":"Oxide","glass":"Glass","skin":"Skin","ash":"Canvas","blood":"Oxide"}
static var prefabs: Dictionary = {}
static var finishes: Dictionary = {}
static var bound_meshes: Dictionary = {}

static func finish(id: String, world_size := 0.0) -> StandardMaterial3D:
	var key := "%s/%s" % [id,world_size]
	if not finishes.has(key):
		var result := load(ROOT+"finishes/"+id+".tres") as StandardMaterial3D
		if world_size > 0:
			result=result.duplicate()
			result.uv1_triplanar=true
			result.uv1_world_triplanar=true
			result.uv1_scale=Vector3.ONE/world_size
		finishes[key]=result
	return finishes[key]

static func bind_surfaces(root: Node3D, legacy := false) -> void:
	var instances := root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D:
		instances.append(root)
	for node in instances:
		var mesh: Mesh = node.mesh
		if not mesh or bound_meshes.has(mesh.get_instance_id()):
			continue
		for i in mesh.get_surface_count():
			var original := mesh.surface_get_material(i)
			if original==null:
				continue
			var name := original.resource_name
			if legacy:
				if not CLASSIC.has(name):
					continue
				mesh.surface_set_material(i,finish(CLASSIC[name],1.7))
			elif ResourceLoader.exists(ROOT+"finishes/"+name+".tres"):
				mesh.surface_set_material(i,finish(name))
		bound_meshes[mesh.get_instance_id()]=true

static func instance(id: String) -> Node3D:
	if not prefabs.has(id):
		prefabs[id]=load(ROOT+"models/"+id+".glb")
	var model: Node3D=prefabs[id].instantiate()
	bind_surfaces(model)
	return model
