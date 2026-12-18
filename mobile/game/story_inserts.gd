extends Camera3D
## 对白中的实景插镜：只拍现场已存在的物件，不挪动玩家、相机弹簧、敌人或任务位置。
## 镜头位置、注视点、垂直视野，焦点保留在画面上半部，底部留给字幕。
const SHOTS := {
	0: [Vector3(14.13,1.23,32.68),Vector3(15.89,.61,33.59),54.0],
	3: [Vector3(15.65,4.80,19.12),Vector3(16.32,4.37,16.84),53.0],
	6: [Vector3(-5.68,1.48,27.72),Vector3(-8.03,1.22,26.47),55.0],
	14:[Vector3(-14.62,1.56,14.69),Vector3(-16.82,.90,12.54),49.0],
	15:[Vector3(-19.48,1.19,14.56),Vector3(-20.24,.47,12.55),43.0],
	16:[Vector3(16.31,1.63,-3.34),Vector3(15.82,1.82,-4.54),43.0],
	18:[Vector3(24.12,1.34,19.18),Vector3(24.69,.36,17.28),56.0],
	22:[Vector3(-1.66,1.24,32.41),Vector3(-3.82,.78,31.48),49.0],
	26:[Vector3(-2.05,1.24,31.97),Vector3(-3.65,.94,31.4),46.0],
}

const REVEALS := {
	6: [Vector3(-5.86,1.23,28.47),Vector3(-6.96,.14,27.43),49.0],
	16:[Vector3(16.06,1.39,-3.66),Vector3(15.71,.99,-4.56),35.0],
	26:[Vector3(-2.74,1.03,32.12),Vector3(-3.46,.84,31.83),34.0],
}

func frame(at_step: int, reveal := false) -> void:
	var shot: Array = REVEALS[at_step] if reveal else SHOTS[at_step]
	position = shot[0]
	var target: Vector3 = shot[1]
	var view := (target-position).normalized()
	look_at(target, Vector3.BACK if absf(view.y) > .999 else Vector3.UP)
	near = .04
	fov = shot[2]
	make_current()
