extends Control

const Atlas=preload("res://game/field_atlas.gd")
const LINE:=Color("#b8cabe")
const MUTE:=Color("#74948e")
const INK:=Color("#101918")
const AMBER:=Color("#ecc27c")
var atlas:Atlas
var floor_id:=0
var hero:=Vector3.ZERO
var heading:=0.0
var now:=0.0
var marks:Array=[]
var scale_m:=1.0
var center:=Vector2.ZERO
var hud_only:=false
var choices:Array=[]

func screen(p:Vector2) -> Vector2:
	return size*.5+(p-center)*scale_m

func note_text(at:Vector2,value:String,tint:Color,px:=14) -> void:
	draw_string(get_theme_default_font(),at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func sound_arc(p:Vector2, angle:float, width:float, strength:float, radius:float, tag:bool) -> void:
	var color:=Color(AMBER,strength)
	draw_arc(p,radius,angle-width*.5,angle+width*.5,38,color,1.6,true)
	for i in 19:
		var a:=angle+width*(i/18.0-.5)
		var direction:=Vector2.from_angle(a)
		var length:=(4.0 if i%4==0 else 1.8)+absf(sin(i*1.31))*7.0*sin(i*PI/18.0)
		draw_line(p+direction*(radius+3),p+direction*(radius+3+length),color,1.7,true)
	if tag:
		var here:=p+Vector2.from_angle(angle)*(radius+21.0)
		here=here.clamp(Vector2(14,14),size-Vector2(14,14))
		draw_circle(here,13,INK)
		draw_arc(here,13,0,TAU,23,color,1.4,true)
		note_text(here+Vector2(-4.5,6), "?",color,18)
		choices.append(here)

func _draw() -> void:
	choices.clear()
	if not atlas or atlas.data.is_empty():
		return
	if hud_only:
		for note in atlas.visible_notes(now,floor_id,true):
			var angle:float=note.angle+heading
			var delta:float=now-note.stamp
			sound_arc(size*.5,angle,note.width,1-smoothstep(.67,Atlas.FADE,delta),minf(size.y*.243,168.0)+delta*3.8,false)
		return
	draw_rect(Rect2(Vector2.ZERO,size),INK)
	draw_rect(Rect2(Vector2.ZERO,size),Color("#475a52"),false,1.0)
	center=Vector2(17,15) if floor_id==1 else Vector2(0,5)
	scale_m=minf(size.y/15.0,size.x/20.0) if floor_id==1 else minf(size.y/114.0,size.x/85.0)
	var grid:=scale_m*(2 if floor_id==1 else 10)
	for i in range(-6,7):
		for dir in [Vector2.RIGHT,Vector2.DOWN]:
			var pos:Vector2=size*.5+grid*i*dir
			var normal:Vector2=dir.orthogonal()
			draw_line(pos-normal*600,pos+normal*600,Color("#283531"),.75)
	note_text(Vector2(13,22),"北 ↑",MUTE)
	note_text(Vector2(13,size.y-13),"二层" if floor_id==1 else "地面",MUTE)
	for key:Vector2i in atlas.data.rooms[floor_id]:
		var k:int=atlas.data.rooms[floor_id][key]
		var color:=Color("#78877d") if k==3 else Color("#425a52") if k==2 else Color("#334642")
		draw_rect(Rect2(screen(Vector2(key))-Vector2.ONE*scale_m*.5,Vector2.ONE*(scale_m+.15)),color)
	for pair:Vector4i in atlas.data.steps[floor_id]:
		draw_line(screen(Vector2(pair.x,pair.y)),screen(Vector2(pair.z,pair.w)),LINE,2.25,true)
	if floor_id==0:
		for record in atlas.data.reports:
			var track:Array=record.path
			for i in range(1,track.size()):
				draw_dashed_line(screen(track[i-1]),screen(track[i]),Color("#85ccd2b9"),2.1,3.0,true,true)
	for pt:Vector3 in marks:
		if Atlas.storey(pt)==floor_id:
			var here:=screen(Atlas.xy(pt))
			draw_line(here-Vector2(4,4),here+Vector2(4,4),AMBER,2)
			draw_line(here+Vector2(-4,4),here+Vector2(4,-4),AMBER,2)
	var boxes:Array[Rect2]=[]
	for label:String in atlas.data.seen[floor_id]:
		var here:=screen(Vector2(atlas.data.seen[floor_id][label]))
		var w:float=label.length()*14+8
		var pos:=Vector2(here.x+7 if here.x>=size.x*.5 else here.x-w-7,here.y-10)
		pos.x=clampf(pos.x,3,size.x-w-3)
		var rect:=Rect2(pos,Vector2(w,21))
		for box in boxes:
			if box.intersects(rect):
				rect.position.y=box.end.y+1
		boxes.append(rect)
		draw_rect(rect,Color("#0f1917da"))
		note_text(rect.position+Vector2(4,16),label,LINE)
	for note in atlas.data.marks:
		if note.floor==floor_id and now-note.stamp>=Atlas.PERIOD:
			sound_arc(screen(Vector2(note.origin)),note.angle,note.width,.27,26,false)
	for note in atlas.visible_notes(now,floor_id):
		sound_arc(screen(Vector2(note.origin)),note.angle,note.width,.86 if now-note.stamp<Atlas.FADE else .54,31,true)
	if Atlas.storey(hero)==floor_id:
		var here:=screen(Atlas.xy(hero))
		var dir:=Vector2.UP.rotated(-heading)
		draw_circle(here,8,INK)
		draw_colored_polygon(PackedVector2Array([here+dir*12,here-dir*6+dir.orthogonal()*6,here-dir*3,here-dir*6-dir.orthogonal()*6]),AMBER)
