extends Node3D
## 只在剧情地图组装一次。一个近景一个面批次，取走、换位与重试只切显隐。

const PAPER := Color("#fff2d3")
const OXIDE := Color("#ba5736")
const TEAL := Color("#417671")
const INK := Color("#302f29")
const BRASS := Color("#e3ad58")
const STEEL := Color("#88928c")

# 用同一张街区旧漆底图，颜色和局部磨损烘进顶点。无透明面、投影或逐帧脚本。
class Batch:
	var tool := SurfaceTool.new()

	func _init() -> void:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)

	func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
		var n := (b-a).cross(c-a).normalized()
		tool.set_normal(n)
		tool.set_color(color)
		var axis := n.abs().max_axis_index()
		for p: Vector3 in [a,c,b,a,d,c] if c != d else [a,c,b]:
			tool.set_uv(Vector2(p[(axis+1)%3],p[(axis+2)%3])*1.7)
			tool.add_vertex(p)

	func box(p: Vector3, size: Vector3, color: Color, turn := Basis.IDENTITY) -> void:
		var half := turn.scaled_local(size*.5)
		for i in 3:
			var a := half[(i+1)%3]
			var b := half[(i+2)%3]
			var q := p+half[i]
			face(q-a-b,q+a-b,q+a+b,q-a+b,color)
			q = p-half[i]
			face(q-a-b,q-a+b,q+a+b,q+a-b,color.darkened(.19 if i==1 else .04))

	func tube(start: Vector3, end: Vector3, radius: float, color: Color, top := -1.0, sides := 8) -> void:
		if top < 0: top = radius
		var turn := Basis(Quaternion(Vector3.UP,(end-start).normalized()))
		var u := turn.x
		for i in sides:
			var t := TAU*(i+1)/sides
			var v := turn.x*cos(t)+turn.z*sin(t)
			face(start+u*radius,end+u*top,end+v*top,start+v*radius,color)
			face(start,start+u*radius,start+v*radius,start+v*radius,color)
			face(end,end+v*top,end+u*top,end+u*top,color)
			u = v

	func line(points: Array[Vector3], radius: float, color: Color) -> void:
		for i in range(1,points.size()):
			tube(points[i-1],points[i],radius,color,-1,5)

	func finish(parent: Node3D, id: String, pos: Vector3, material: Material, yaw := 0.0) -> MeshInstance3D:
		tool.index()
		var item := MeshInstance3D.new()
		item.name = id
		item.mesh = tool.commit()
		item.material_override = material
		item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.visibility_range_end = 13.0
		item.position = pos
		item.rotation.y = yaw
		parent.add_child(item)
		return item

var paint := StandardMaterial3D.new()
var glint := StandardMaterial3D.new()
var crack: MeshInstance3D
var spill: MeshInstance3D
var tracks: MeshInstance3D
var basket: MeshInstance3D
var registration: MeshInstance3D
var boots: MeshInstance3D
var pass_case: MeshInstance3D
var pilot: MeshInstance3D
var duplicate_ticket: MeshInstance3D

func build(world) -> void:
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.albedo_texture = preload("res://assets/street/surfaces/metal.jpg")
	paint.roughness = .78
	glint.vertex_color_use_as_albedo = true
	glint.vertex_color_is_srgb = true
	glint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ticket(world.counter_bags,Vector3(0,.104,-.274),PI)
	ticket(world.delivery,Vector3(0,.104,.274),0)
	landing()
	bus_stop(world.panel)
	warehouse()
	clinic(world.CLINIC)
	east_gate(world.guard)
	receiver()
	apply_step(0)

func apply_step(step: int) -> void:
	crack.visible = step >= 6
	spill.visible = step >= 7
	tracks.visible = step >= 13
	basket.visible = step >= 13
	registration.visible = step >= 17
	boots.visible = step >= 18
	pass_case.visible = step == 18
	pilot.visible = step >= 22
	duplicate_ticket.visible = step >= 26

func light(parent: Node3D, pos: Vector3, tint: Color, energy: float, reach: float) -> void:
	var fill := OmniLight3D.new()
	fill.light_color = tint
	fill.light_energy = energy
	fill.position = pos
	fill.shadow_enabled = false
	fill.omni_range = reach
	fill.omni_attenuation = 1.45
	fill.distance_fade_enabled = true
	fill.distance_fade_begin = 7.0
	fill.distance_fade_length = 3.0
	parent.add_child(fill)

func print_on(parent: Node3D, words: String, at: Vector3, size: float, tint: Color) -> void:
	var ink := Label3D.new()
	ink.text = words
	ink.position = at
	ink.font_size = 48
	ink.pixel_size = size
	ink.modulate = tint
	ink.outline_size = 0
	ink.double_sided = false
	ink.visibility_range_end = 9.0
	parent.add_child(ink)

# 早单的橘边签贴在袋上，收音机旁只剩梁野手里那联。
func ticket(parent: Node3D, at: Vector3, yaw: float) -> MeshInstance3D:
	var b := Batch.new()
	b.box(Vector3.ZERO,Vector3(.209,.136,.009),PAPER)
	b.box(Vector3(0,.048,.006),Vector3(.211,.034,.006),OXIDE)
	for i in 6:
		b.box(Vector3(-.081+i*.031,-.055,.005),Vector3(.015,.005,.004),BRASS)
	b.box(Vector3(-.071,.067,0),Vector3(.042,.039,.012),BRASS,Basis(Vector3.BACK,.18))
	var slip := b.finish(parent,"Order202",at,paint,yaw)
	print_on(slip,"202",Vector3(0,-.009,.009),.00155,INK)
	return slip

func landing() -> void:
	# 门牌固定在铁门原横档上；药房纸袋的提绳绕过门把上端。
	var b := Batch.new()
	b.box(Vector3(0,0,-.012),Vector3(.51,.229,.061),INK)
	b.box(Vector3.ZERO,Vector3(.498,.21,.046),TEAL)
	for x in [-.218,.218]:
		b.tube(Vector3(x,0,.02),Vector3(x,0,.031),.012,BRASS)
	var plate := b.finish(self,"Room202",Vector3(16.147,5.27,16.765),paint)
	print_on(plate,"202",Vector3(0,0,.028),.0037,PAPER)
	b = Batch.new()
	for side in [-1,1]:
		b.line([Vector3(0,.45,-.067),Vector3(.018*side,.415,.007),Vector3(.121*side,.17,.045)],.009,PAPER)
	b.box(Vector3.ZERO,Vector3(.327,.36,.11),PAPER)
	b.box(Vector3(0,.156,0),Vector3(.34,.042,.126),TEAL)
	b.box(Vector3(.108,.049,.056),Vector3(.053,.139,.01),OXIDE)
	b.box(Vector3(.108,.049,.059),Vector3(.126,.048,.01),OXIDE)
	for i in 3:
		b.box(Vector3(-.041,-.036-i*.036,.056),Vector3(.186-i*.038,.012,.006),TEAL)
	b.tube(Vector3(-.071,.176,0),Vector3(-.071,.232,0),.042,BRASS)
	b.tube(Vector3(-.071,.232,0),Vector3(-.071,.257,0),.037,TEAL)
	var bag := b.finish(self,"PharmacyBag",Vector3(16.523,4.46,16.83),paint)
	light(bag,Vector3(-.36,.86,.54),Color("#ffc181"),.83,2.4)

func bus_stop(panel: MeshInstance3D) -> void:
	# 车门向旁边滑开时碎窗仍跟着门走，地上的粥则留在自行车旁。
	var b := Batch.new()
	b.box(Vector3(0,0,-.009),Vector3(1.044,1.414,.022),INK)
	b.box(Vector3(0,.188,.007),Vector3(.934,.874,.015),Color("#53848a"))
	for y in [-.53,-.45]: b.box(Vector3(0,y,.007),Vector3(1.0,.042,.018),BRASS)
	var pane := b.finish(panel,"SlidingWindow",Vector3(.049,0,0),paint,PI*.5)
	b = Batch.new()
	var center := Vector3(.114,.255,.017)
	var edge: Array[Vector3] = []
	for i in 9:
		var angle := i*TAU/9.0
		var dir := Vector3(cos(angle),sin(angle),0)
		var radial := dir*(.073+.019*(i%3))
		var point := center+dir*(.204+.018*(i%4))+Vector3(-dir.y,dir.x,0)*.049
		edge.append(center+radial)
		b.line([center+radial,point,center+dir*(.324+.044*(i%2))],.006,Color("#d3f0db"))
	for i in 9:
		b.face(center,edge[i],edge[(i+1)%9],edge[(i+1)%9],INK)
		b.tube(edge[i],edge[(i+1)%9],.009,STEEL,-1,5)
	crack = b.finish(pane,"SafetyGlass",Vector3.ZERO,glint)
	b = Batch.new()
	for i in 6:
		var p := Vector3(.079+i*.057,.002+i*.001,sin(i*3.61)*.071)
		b.tube(p,p+Vector3.UP*.003,.132-i*.013,Color("#e5bd86"),-1,10)
	for i in 13:
		var p := Vector3(.157+i*.026,.003,cos(i*4.73)*.182)
		b.tube(p,p+Vector3.UP*.009,.009+.005*(i%3),PAPER,-1,5)
	b.tube(Vector3(-.19,.112,0),Vector3(0,.112,0),.095,PAPER,.111,12)
	b.tube(Vector3(-.13,.112,0),Vector3(-.072,.112,0),.107,OXIDE,-1,12)
	b.tube(Vector3(-.006,.112,0),Vector3(.008,.112,0),.112,BRASS,-1,12)
	b.tube(Vector3(.008,.112,0),Vector3(.011,.112,0),.093,INK,-1,12)
	b.tube(Vector3(-.31,0,-.175),Vector3(-.31,.019,-.175),.116,TEAL,-1,12)
	spill = b.finish(self,"SpilledCongee",Vector3(-7.006,.025,27.55),paint,-.35)

func warehouse() -> void:
	# 水箱码过的褪色轮廓，留下两道撕到一半的封条。背板靠在后墙上。
	var b := Batch.new()
	for x in [-.441,.441]:
		b.box(Vector3(x,.484,-.39),Vector3(.034,.969,.048),STEEL)
		for i in 9: b.box(Vector3(x,.07+.108*i,-.363),Vector3(.01,.043,.006),INK)
	for y in [.0,.417,.834]:
		b.box(Vector3(0,y+.017,-.216),Vector3(.91,.034,.382),STEEL)
		b.box(Vector3(0,y+.023,-.021),Vector3(.91,.051,.018),OXIDE)
		for x in [-.218,.218]:
			b.box(Vector3(x,y+.036,-.216),Vector3(.407,.004,.33),Color("#414f50"))
			b.box(Vector3(x,y+.02,-.009),Vector3(.127,.036,.008),PAPER)
	for x in [-.064,.035]:
		b.box(Vector3(x,.363,.006),Vector3(.04,.179,.011),BRASS,Basis(Vector3.BACK,x*2))
	b.finish(self,"PickedClean",Vector3(-16.55,1.05,12.38),paint)
	# 卸货口冷光切进暖色货架，轮痕穿过光带，转弯指向空格。
	b = Batch.new()
	var route := PackedVector3Array([Vector3(0,0,0),Vector3(-.37,0,.91),Vector3(-.84,0,1.49),Vector3(-1.52,0,1.86),Vector3(-2.39,0,1.94),Vector3(-4.56,0,1.74)])
	# 从卷闸口漏进来、被门框切开的几道天光。低于车辙，兼容模式也保留方向。
	for i in 4:
		var p := Vector3(1.27-i*.194,0,.14)
		var end := p+Vector3(-1.94-i*.17,0,2.43+i*.053)
		var width := Vector3.RIGHT*(.095 if i!=2 else .021)
		b.face(p,p-width,end-width*1.35,end,Color("#c3e4e2"))
	for i in range(1,route.size()):
		var delta := route[i]-route[i-1]
		var turn := Basis.looking_at(-delta)
		for side in [-1,1]:
			var mid: Vector3 = (route[i]+route[i-1])*.5+turn.x*(side*.286)
			b.box(mid+Vector3.UP*.0025,Vector3(.075,.003,delta.length()),INK,turn)
			for j in range(int(delta.length()/.135)):
				var p := mid+turn.z*(.068+j*.135-delta.length()*.5)
				b.box(p+Vector3.UP*.005,Vector3(.051,.003,.042),Color("#5e6051"),turn)
	tracks = b.finish(self,"WheelScuffs",Vector3(-11.91,.101,11.5),paint)
	light(tracks,Vector3(-2.31,.76,1.85),Color("#8fced9"),1.36,3.35)
	b = Batch.new()
	# 塑料周转筐横倒在两柜空隙内，筐口朝走廊。
	for x in [-.326,.326]:
		for y in [.024,.391]: b.box(Vector3(x,y,0),Vector3(.038,.048,.29),OXIDE)
		for j in 6: b.box(Vector3(x,.205,-.116+j*.046),Vector3(.026,.34,.021),OXIDE)
	for y in [.022,.393]:
		for j in 6: b.box(Vector3(0,y,-.11+j*.044),Vector3(.63,.026,.024),OXIDE)
	for j in 6: b.box(Vector3(0,.043+j*.066,-.132),Vector3(.646,.034,.027),OXIDE)
	for x in [-.328,.328]: b.box(Vector3(x,.208,.138),Vector3(.043,.414,.038),BRASS)
	for y in [.021,.394]: b.box(Vector3(0,y,.138),Vector3(.63,.042,.038),BRASS)
	b.box(Vector3(-.134,.393,.159),Vector3(.169,.055,.009),PAPER)
	basket = b.finish(self,"TippedCrate",Vector3(-19.55,.10,12.49),paint,-.24)
	light(basket,Vector3(-.51,.78,.82),Color("#aad6df"),1.03,2.06)

func clinic(at: Vector3) -> void:
	# 留出玻璃后的视线，纸条在下横档，不贴在苏晚脸上。
	var b := Batch.new()
	for x in [-.492,.492]: b.box(Vector3(x,1.184,0),Vector3(.065,2.37,.105),TEAL)
	for y in [.857,1.674,2.327]: b.box(Vector3(0,y,0),Vector3(.966,.063,.119),STEEL)
	b.box(Vector3(.362,1.013,.08),Vector3(.04,.277,.064),BRASS)
	var frame := b.finish(self,"ClinicFrame",at+Vector3(-.72,.02,-.97),paint)
	light(frame,Vector3(-.41,1.76,-.24),Color("#9cd6d9"),.28,1.51)
	b = Batch.new()
	b.box(Vector3.ZERO,Vector3(.491,.23,.014),Color("#c7ba9f"))
	b.box(Vector3(0,.091,.008),Vector3(.48,.022,.006),OXIDE)
	for side in [-1,1]: b.box(Vector3(side*.18,-.087,.011),Vector3(.054,.13,.009),BRASS,Basis(Vector3.BACK,.26*side))
	registration = b.finish(frame,"Registration",Vector3(-.05,.978,.066),glint)
	print_on(registration,"3 — 202\n未见本人",Vector3(0,-.014,.013),.00123,INK)

func east_gate(guard) -> void:
	var b := Batch.new()
	for i in 2:
		var heel := Vector3(i*.184,0,i*.073)
		var toe := heel+Vector3(.018-i*.069,0,.122)
		for p: Vector3 in [heel,toe,heel.lerp(toe,.5)]:
			b.tube(p,p+Vector3.UP*.025,.079,INK,-1,10)
			b.tube(p+Vector3.UP*.024,p+Vector3.UP*.102,.077,BRASS,.055,10)
		b.tube(heel+Vector3.UP*.071,heel+Vector3.UP*.224,.067,BRASS,.078,10)
		b.tube(heel+Vector3.UP*.218,heel+Vector3.UP*.244,.081,OXIDE,-1,10)
		b.tube(heel+Vector3.UP*.244,heel+Vector3.UP*.246,.066,INK,-1,10)
		b.box(heel+Vector3(0,.237,-.074),Vector3(.039,.084,.011),OXIDE)
	boots = b.finish(self,"SmallBoots",Vector3(24.821,.10,17.756),paint,-.14)
	# 邱叔的手在待机时仍会动。骨骼挂接，非世界坐标悬浮图标。
	var wrist := BoneAttachment3D.new()
	wrist.name = "GateWrist"
	guard.skeleton.add_child(wrist)
	wrist.bone_idx = guard.right_hand
	b = Batch.new()
	var blue := Color("#2987c9")
	b.line([Vector3(-.046,0,0),Vector3(0,.021,.049),Vector3(.052,-.025,.102),Vector3(.063,-.124,.127)],.009,blue)
	b.box(Vector3(.063,-.197,.127),Vector3(.117,.154,.023),blue)
	b.box(Vector3(.063,-.194,.14),Vector3(.084,.081,.006),PAPER)
	b.box(Vector3(.063,-.175,.145),Vector3(.085,.011,.005),TEAL)
	b.tube(Vector3(.063,-.134,.136),Vector3(.063,-.134,.147),.01,BRASS)
	pass_case = b.finish(wrist,"BluePass",Vector3.ZERO,paint)
	pass_case.basis = guard.hand_transform().basis.inverse()

func receiver() -> void:
	# 收银台左边是抽屉。红黑夹线从另一边贴台沿爬到机背，脚下保留通道。
	var b := Batch.new()
	b.box(Vector3(0,.184,0),Vector3(.448,.368,.61),INK)
	b.box(Vector3(0,.356,0),Vector3(.476,.072,.633),TEAL)
	b.box(Vector3(.226,.18,0),Vector3(.014,.176,.436),PAPER)
	for i in 5: b.box(Vector3(.237,.181,-.16+i*.08),Vector3(.012,.113,.045),TEAL if i<4 else OXIDE)
	for side in [-1,1]:
		var z: float = side*.192
		var tint := OXIDE if side>0 else INK
		b.tube(Vector3(.082,.39,z),Vector3(.082,.464,z),.048,STEEL)
		b.box(Vector3(.092,.441,z),Vector3(.143,.049,.085),tint)
		b.line([Vector3(.15,.44,z),Vector3(.328,.503,z),Vector3(.42,.676,z-.088),Vector3(.42,.895,z-.143),Vector3(.189,.91,z-.209),Vector3(.01,1.0,-.16)],.015,tint)
	b.finish(self,"CarBattery",Vector3(-3.813,.06,31.636),paint)
	b = Batch.new()
	b.box(Vector3(-.014,0,0),Vector3(.032,.083,.311),Color("#ffb34b"))
	for i in 8: b.box(Vector3(.011,-.013,-.125+i*.036),Vector3(.014,.044 if i%2 else .026,.006),INK)
	b.box(Vector3(.015,0,.035),Vector3(.012,.077,.012),OXIDE)
	pilot = b.finish(self,"RadioDial",Vector3(-3.542,1.38,31.13),glint)
	duplicate_ticket = ticket(self,Vector3(-3.436,.825,31.938),PI*.5)
