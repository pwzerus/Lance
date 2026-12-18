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
		rim.append(e+outer*xy.x+along*xy.y)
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
