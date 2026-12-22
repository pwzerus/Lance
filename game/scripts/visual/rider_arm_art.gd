extends RefCounted
## Dedicated anatomical left/right sleeves and grips; source pixels measured
## from arms_atlas.png. The source sheet is retained without destructive edits.
const ATLAS = preload("res://assets/art/pixel_v047/arms_atlas.png")
const PARTS = {
	"left_upper": {"region":Rect2(248,90,272,505),"a":Vector2(385,225),"b":Vector2(398,540),"width":250.0},
	"right_upper": {"region":Rect2(729,90,280,510),"a":Vector2(873,225),"b":Vector2(856,540),"width":250.0},
	"left_forearm": {"region":Rect2(32,610,555,255),"a":Vector2(150,745),"b":Vector2(536,776),"width":214.0},
	"right_forearm": {"region":Rect2(684,621,511,243),"a":Vector2(780,747),"b":Vector2(1130,779),"width":214.0},
	"left_hand": {"region":Rect2(130,925,401,249),"a":Vector2(201,1077),"b":Vector2(447,1054),"width":226.0},
	"right_hand": {"region":Rect2(717,960,420,222),"a":Vector2(790,1074),"b":Vector2(1000,1075),"width":210.0}
}

static func draw_segment(canvas: CanvasItem, part: String, start: Vector2, end: Vector2, width: float, tint: Color, mirror_cross: bool = false) -> void:
	if start.distance_squared_to(end)<.01:return
	var data: Dictionary = PARTS[part]
	var source: Rect2 = data.region
	var source_axis: Vector2 = (data.b-data.a).normalized()
	var source_side = Vector2(-source_axis.y,source_axis.x)
	var axis = (end-start).normalized()
	var side = Vector2(-axis.y,axis.x)*(-1 if mirror_cross else 1)
	var longitudinal = start.distance_to(end)/(data.b-data.a).length()
	var thickness = width/float(data.width)
	var points = PackedVector2Array()
	var uv = PackedVector2Array()
	for corner in [source.position,Vector2(source.end.x,source.position.y),source.end,Vector2(source.position.x,source.end.y)]:
		var relative: Vector2 = corner-data.a
		points.append(start+axis*relative.dot(source_axis)*longitudinal+side*relative.dot(source_side)*thickness)
		uv.append(corner/ATLAS.get_size())
	canvas.draw_polygon(points,PackedColorArray([tint]),uv,ATLAS)

# A shaped elbow guard overlaps both atlas crops. Face the raised ridge
# away from the inside crease, even while tumbling or facing left.
static func elbow_guard145(c:CanvasItem,arm:Dictionary,tint:Color):
	var e:Vector2=arm.elbow
	var u=(e-Vector2(arm.shoulder)).normalized()
	var f=(Vector2(arm.palm140)-e).normalized()
	# Bias to the upper-arm side as the arm straightens. A sign change
	# around full extension must not flip a metal cup through 180 degrees.
	var lateral=Vector2(-u.y,u.x)
	var bend=u.cross(f)
	var outer=(u*.8-lateral*bend).normalized()
	var along=Vector2(-outer.y,outer.x)
	var rim=PackedVector2Array()
	for xy in [Vector2(-4,-8),Vector2(2,-9),Vector2(7,-7),Vector2(10,-2),Vector2(9,3),Vector2(6,7),Vector2(-2,9),Vector2(-5,5)]:
		rim.append(e+outer*xy.x*1.16+along*xy.y*1.20)
	c.draw_colored_polygon(rim,Color("41414c")*tint)
	rim.append(rim[0])
	c.draw_polyline(rim,Color("201a23")*tint,1.6)
	for i in [0,1,2]:
		var k:float=i*.24
		var band=PackedVector2Array([rim[0].lerp(rim[1],k),rim[1].lerp(rim[2],k),rim[2].lerp(rim[3],k),rim[3].lerp(rim[4],k)])
		for j in band.size():band[j]=band[j].lerp(e,.17+k)
		c.draw_polyline(band,[Color("858895"),Color("b4b8bd"),Color("646475")][i]*tint,1.8)
	c.draw_polyline(PackedVector2Array([e-outer*3-along*6,e+outer*4,e-outer*2+along*6]),Color("292636")*tint,1.6)
	c.draw_line(e+outer*5,e+outer*8,Color("888996")*tint,2)
	c.draw_circle(e+along*5,1.3,Color("dcba70")*tint)

static func relaxed_fingers145(c:CanvasItem,arm:Dictionary,tint:Color,side:float,opened:float):
	var palm:Vector2=arm.palm140
	var axis=(palm-Vector2(arm.wrist140)).normalized()
	if axis==Vector2.ZERO:return
	var normal=Vector2(axis.y,-axis.x)*side
	for i in 4:
		var origin=palm+normal*(3.6-i*2.35)
		var joint=origin+axis*float([5,6,5,4][i])*opened+normal*(1.5-i)*opened*.52
		var end=joint+axis*(opened*2.35)-normal*(opened*1.8)
		c.draw_polyline(PackedVector2Array([origin,joint,end]),Color("291a14")*tint,3.2)
		c.draw_line(origin,joint,Color("ab6739")*tint,1.8)
	c.draw_line(palm-axis*4+normal*4,palm+normal*(4+3*opened),Color("c58443")*tint,3.0)


# Shoulder lames wrap the fixed armhole. The lower edge tracks the
# humerus; the collar edge stays over the chest even in high guard.
static func shoulder147(c:CanvasItem,arm:Dictionary,tint:Color,kit:String,weapon:bool,facing:float)->void:
	var out=(1.0 if weapon else -1.0)*facing
	var root=Vector2((32.0 if weapon else 36.0)*out,-65.0)
	root=root.lerp(arm.shoulder,.36 if weapon else .55)
	var axis=(Vector2(arm.elbow)-Vector2(arm.shoulder)).normalized()
	var shear=clampf(axis.x*out,-.85,.85)
	var gilded=kit in ["coat_dawn158","coat_falcon158","coat_scale158"] or kit.ends_with("_5") or kit=="eng_armor_4" or kit=="fr_armor_3"
	var dark=kit=="coat_falcon158" or kit=="de_armor_5" or kit=="fr_armor_2"
	var mail=kit in ["coat_scout158","mail_basic","eng_armor_2","eng_armor_3","it_armor_2","fr_armor_2"] or kit.ends_with("_0") or kit.ends_with("_1")
	var rim=Color("201c29")*tint
	var shade=(Color("323043") if dark else Color("474458"))*tint
	var steel=(Color("525264") if dark else Color("707892"))*tint
	var lit=(Color("898da4") if dark else Color("a4b1cb"))*tint
	var edge=(Color("edb850") if gilded else Color("d8e0ef"))*tint
	var trim=(Color("96552a") if gilded else Color("383748"))*tint
	if kit=="coat_scale158":
		shade=Color("5d3027")*tint
		steel=Color("975033")*tint
		lit=Color("ce8243")*tint
	var frame=Transform2D(Vector2(out,-shear*.20),Vector2(out*shear*.28,1),root)
	var shell=frame*PackedVector2Array([Vector2(-15,-5),Vector2(-12,-12),Vector2(-5,-17),Vector2(3,-17),Vector2(10,-13),Vector2(14,-6),Vector2(14,7),Vector2(10,15),Vector2(0,12),Vector2(-11,13)])
	c.draw_colored_polygon(shell,shade)
	shell.append(shell[0])
	c.draw_polyline(shell,rim,2.0)
	if mail:
		# Map the upper sleeve's own mail across the socket. The leather seam
		# overlaps both the chest edge and the moving upper sleeve.
		var ring=PackedVector2Array([Vector2(-14,3),Vector2(-14,-5),Vector2(-10,-12),Vector2(-3,-16),Vector2(3,-16),Vector2(10,-12),Vector2(14,-4),Vector2(14,5),Vector2(11,13),Vector2(4,10),Vector2(-4,9),Vector2(-11,11)])
		var weave=PackedVector2Array()
		for q in ring:
			weave.append(Vector2(390.0+q.x*6.5,222.0+q.y*5.8-q.x*1.75)/ATLAS.get_size())
		c.draw_polygon(frame*ring,PackedColorArray([tint]),weave,ATLAS)
		var arc=frame*ring.slice(0,8)
		c.draw_polyline(arc,rim,4.0)
		c.draw_polyline(arc,Color("854626")*tint,2.5)
		c.draw_polyline(arc.slice(1,6),Color("c68852")*tint,1.2)
		c.draw_polyline(frame*ring.slice(8,12),rim,2.1)
		c.draw_line(frame*Vector2(-11,10),frame*Vector2(-4,8),Color("93562b")*tint,1.6)
		for x in [-13,13]:
			c.draw_circle(frame*Vector2(x,-3),2.4,rim)
			c.draw_circle(frame*Vector2(x,-3),1.5,Color("d48b32")*tint)
			c.draw_circle(frame*Vector2(x,-4),.8,Color("ffe693")*tint)
		return
	c.draw_colored_polygon(frame*PackedVector2Array([Vector2(-13,-5),Vector2(-10,-11),Vector2(-4,-15),Vector2(3,-15),Vector2(9,-11),Vector2(11,-5),Vector2(10,6),Vector2(2,2),Vector2(-11,4)]),steel)
	c.draw_colored_polygon(frame*PackedVector2Array([Vector2(-11,-6),Vector2(-5,-13),Vector2(2,-14),Vector2(5,-11),Vector2(-1,-8),Vector2(-4,1),Vector2(-10,2)]),lit)
	c.draw_polyline(frame*PackedVector2Array([Vector2(-10,-8),Vector2(-5,-13),Vector2(2,-14)]),edge,2)
	# Fluting catches the light at different widths around the dome.
	c.draw_polyline(frame*PackedVector2Array([Vector2(-12,-4),Vector2(-6,-12),Vector2(2,-15),Vector2(8,-11),Vector2(11,-6)]),trim,1.6)
	for x in [-7,-2,4,9]:
		var ridge=PackedVector2Array([Vector2(x*.48,-12),Vector2(x*.85,-7),Vector2(x,1)])
		c.draw_polyline(frame*ridge,shade if x>0 else steel,1.0)
		for i in 3:ridge[i].x-=1
		c.draw_polyline(frame*ridge,lit if x>0 else Color("e3e3ed")*tint,1.0)
	c.draw_line(frame*Vector2(-7,-10),frame*Vector2(-10,-4),Color("f3f7ff")*tint,1.5)
	for offset in [0,6]:
		var band=frame*PackedVector2Array([Vector2(-11,5+offset),Vector2(-4,3+offset),Vector2(4,4+offset),Vector2(11,8+offset)])
		c.draw_polyline(band,rim,3.4)
		c.draw_polyline(band,trim if gilded else steel,1.9)
		c.draw_line(band[0],band[1],edge,1.4)
		c.draw_line(band[1],band[2],edge,1.1)
		c.draw_line(band[2],band[3],trim,1.2)
		c.draw_circle(band[2].lerp(band[3],.6),1.1,edge)
	for x in [-9,9]:
		var stud=frame*Vector2(x,-1)
		c.draw_circle(stud,1.8,rim)
		c.draw_circle(stud,1.0,edge)

# Shaft-local leather glove. The thumb points toward the vamplate;
# the wrist enters below and behind the fingers on either facing.
static func closed_grip149(c:CanvasItem,arm:Dictionary,tint:Color,facing:float)->void:
	var axis:Vector2=arm.shaft140
	var down=Vector2(-axis.y,axis.x)*facing
	var palm:Vector2=arm.palm140
	var wrist:Vector2=arm.wrist140
	var cuff=(palm-wrist).normalized()
	var side=Vector2(-cuff.y,cuff.x)*facing
	var ink=Color("24181b")*tint
	var shadow=Color("54281a")*tint
	var leather=Color("924b28")*tint
	var light=Color("cd8445")*tint
	var frame=Transform2D(axis,down,palm)
	# Taper the cuff to the gauntlet. Keep the web of the thumb on
	# the guard side as the wrist rotates past horizontal.
	c.draw_line(wrist-cuff*3,palm+down*2,ink,17)
	c.draw_line(wrist-cuff*2,palm+down*2,shadow,12)
	c.draw_line(wrist-side*6,wrist+side*6,light,2)
	var outline=frame*PackedVector2Array([Vector2(-8,-1),Vector2(-6,-6),Vector2(3,-8),Vector2(8,-5),Vector2(8,3),Vector2(5,7),Vector2(-3,8),Vector2(-8,5)])
	c.draw_colored_polygon(outline,leather)
	outline.append(outline[0])
	c.draw_polyline(outline,ink,1.8)
	# Bent fingers curl under the wood. Stagger the knuckles from
	# the small finger to the index, leaving a dark return at the tips.
	for i in 4:
		var knuckle=palm+axis*(i*3.4-5.0)+down*(absf(i-2.0)-4.0)
		c.draw_line(knuckle-axis*1.5,knuckle-axis*1.5+down*8,shadow,1.4)
		c.draw_line(knuckle,knuckle+down*3,light,2.0)
		c.draw_line(knuckle+down*6,knuckle+down*9-axis,shadow,2.3)
	c.draw_line(palm-axis*4-down*4,palm+axis*5-down*6,ink,5)
	c.draw_line(palm-axis*4-down*5,palm+axis*5-down*7,light,3)
	c.draw_line(palm+axis*5-down*7,palm+axis*7-down*4,Color("e6ad63")*tint,2)


# A padded crook under the stock connects the load to the upper arm.
# It follows the shaft, not the hand, and the shaft covers its top edge.
const Load152=preload("res://scripts/core/lance_load152.gd")
static func stock_support151(c:CanvasItem,arm:Dictionary,facing:float,cloth:bool):
	var axis:Vector2=arm.shaft140
	var down=Vector2(-axis.y,axis.x)*facing
	var pocket=Vector2(arm.shoulder).lerp(arm.elbow,Load152.REST)
	var frame=Transform2D(axis,down,pocket)
	var contour=frame*PackedVector2Array([Vector2(-9,1),Vector2(10,2),Vector2(9,7),Vector2(3,10),Vector2(-6,9)])
	c.draw_colored_polygon(contour,Color("6e4129") if cloth else Color("474350"))
	contour.append(contour[0])
	c.draw_polyline(contour,Color("291d1d"),1.7)
	c.draw_line(frame*Vector2(-6,7),frame*Vector2(6,7),Color("bf8450") if cloth else Color("b3a487"),2)
