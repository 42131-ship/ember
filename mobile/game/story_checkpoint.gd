extends RefCounted
## 沿用 0.8.0 的 ConfigFile 和字段。候选档整份通过才允许替换游戏状态。

const Story = preload("res://game/story_script.gd")
const SCHEMA := 1

static func valid(data: Dictionary) -> bool:
	if not (data.get("step") is int) or data.step < 0 or data.step > Story.STEPS.size():
		return false
	if not (data.get("difficulty") is int) or data.difficulty < 0 or data.difficulty >= Story.DIFFICULTIES.size():
		return false
	if not (data.get("health") is int) or data.health < 1 or data.health > 100:
		return false
	if not (data.get("position") is Vector3):
		return false
	var at: Vector3 = data.position
	# 城南四面围墙内；给地面和二层各留出物理误差。
	if not at.is_finite() or absf(at.x) > 40 or at.z < -50 or at.z > 60 or at.y < -.5 or at.y > 6:
		return false
	for key in ["yaw", "pitch"]:
		if typeof(data.get(key)) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(data[key])):
			return false
	# 连续转向会跨过多圈，旧档的水平角只要求有限，恢复时折回一圈。
	if data.pitch < -.891 or data.pitch > .441:
		return false
	if not (data.get("mute") is bool and data.get("close") is bool and data.get("history") is Array):
		return false
	for entry in data.history:
		if not (entry is Dictionary and entry.get("place") is String and entry.get("line") is String):
			return false
	return true

static func read_slot(path: String) -> Dictionary:
	var config := ConfigFile.new()
	if config.load(path) != OK or not is_same(config.get_value("story", "schema", -1), SCHEMA):
		return {}
	var data: Variant = config.get_value("story", "checkpoint", {})
	if data is Dictionary and valid(data):
		return data
	return {}

static func save(path: String, data: Dictionary) -> Error:
	if not valid(data): return ERR_INVALID_DATA
	var config := ConfigFile.new()
	config.set_value("story", "schema", SCHEMA)
	config.set_value("story", "checkpoint", data)
	var temp := path + ".tmp"
	var error := config.save(temp)
	if error != OK: return error
	if read_slot(temp).is_empty(): return ERR_FILE_CORRUPT
	var target := ProjectSettings.globalize_path(path)
	var backup := target + ".bak"
	# 从备份恢复后的首次存盘，绝不拿损坏的主档覆盖唯一的好档。
	var rotate := not read_slot(path).is_empty()
	if rotate:
		error = DirAccess.rename_absolute(target, backup)
		if error != OK: return error
	error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), target)
	if error != OK and rotate:
		# 即便还原也失败，下次启动仍可直接读备份。
		DirAccess.copy_absolute(backup, target)
	return error
