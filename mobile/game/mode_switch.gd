extends CanvasLayer
## 一次只保留一套街区。入口确认后才加载另一模式，上一场在接班前释放。
## 不借用磁盘上的偏好文件传参，回标题时由剧情自己读取原来的槽位。

const STORY := "res://story.tscn"
const DISTRICT := "res://campaign.tscn"

static func open(source: Node, target: String, data: Dictionary) -> void:
	if source.has_meta("changing_mode"): return
	source.set_meta("changing_mode", true)
	var veil := new()
	veil.layer = 90
	source.get_tree().root.add_child(veil)
	veil.call_deferred("switch",source,target,data)

func switch(source: Node, target: String, data: Dictionary) -> void:
	if not is_instance_valid(source) or not source.is_inside_tree():
		queue_free()
		return
	var tree := get_tree()
	var owner_node := source.get_parent()
	var primary := source == tree.current_scene
	var old_mode := source.process_mode
	source.process_mode = Node.PROCESS_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#091418")
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var message := Label.new()
	bg.add_child(message)
	message.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	message.add_theme_color_override("font_color",Color("#ffbf78"))
	message.add_theme_font_size_override("font_size",23)
	var caption := "城南电台　/　重新调频" if target == STORY else "城南油站　/　接通街坊频段"
	message.text = caption + " …"
	await tree.process_frame
	# 场景脚本含预载纹理；主线程加载避免在无头与移动导出环境中跨线程预载失败。
	var packed := ResourceLoader.load(target, "PackedScene", ResourceLoader.CACHE_MODE_REUSE) as PackedScene
	if not is_instance_valid(source) or not source.is_inside_tree():
		queue_free()
		return
	if not packed or not packed.can_instantiate():
		message.text = "没有接通信号，正在返回。"
		await tree.create_timer(.85).timeout
		if is_instance_valid(source):
			source.remove_meta("changing_mode")
			source.process_mode = old_mode
		queue_free()
		return
	var incoming := packed.instantiate()
	incoming.set("mode_data",data)
	# 主场景与测试嵌入场景都走相同路径；等旧世界退出后再运行新场景的 _ready。
	if primary: tree.current_scene = null
	source.queue_free()
	await tree.process_frame
	if not is_instance_valid(owner_node):
		incoming.free()
		queue_free()
		return
	owner_node.add_child(incoming)
	if primary: tree.current_scene = incoming
	queue_free()
