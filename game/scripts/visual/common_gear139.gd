extends RefCounted
## Original civilian sprites share the same joints, face and torso mesh
## in camp, mounted play and after separation. Hat brims are visual only.
const ROOT = "res://assets/art/commons139/"
const HATS = {"hat_straw139":82,"hat_cone139":86,"hat_hood139":62,"hat_coif139":55,
	"hat_courier158":78,"hat_dyer158":62,"hat_scout158":78,"hat_scale158":58,
	"hat_falcon158":58,"hat_dawn158":58}
const ARMOUR158=["coat_scout158","coat_scale158","coat_falcon158","coat_dawn158"]
const CLOTH = {
	"coat_courier158":[Color("15292c"),Color("204138"),Color("34715b"),Color("67a376"),Color("b1cc89")],
	"coat_dyer158":[Color("402a28"),Color("755238"),Color("aa805d"),Color("d4ad80"),Color("f9d79e")],
	"tunic_linen139":[Color("503a2b"),Color("8e6c4d"),Color("be9f70"),Color("e4cc96"),Color("f1dda9")],
	"tunic_wool139":[Color("35232a"),Color("572c2b"),Color("873e32"),Color("ad5537"),Color("cc8b51")],
	"tunic_leather139":[Color("332c28"),Color("594a36"),Color("9f8762"),Color("b49a71"),Color("d5bb92")],
	"tunic_quilt139":[Color("1e292b"),Color("313f3c"),Color("475f55"),Color("678575"),Color("abbd9f")]
}
const HOSE = [Color("291f21"),Color("3a2d28"),Color("584435"),Color("71543c"),Color("88674b")]
const FACE_FIT = {"size":[56,72],"offset":[0,-147],"face":[.124,.19,.92,.75],"face_clip":[-22,-129,49,49]}
static var _descriptors: Dictionary = {}
static var _ear: Texture2D

static func descriptor(id:String) -> Dictionary:
	if not _descriptors.has(id):
		_descriptors[id]={"image_path":ROOT+id+".png","open_face":HATS.has(id) and id!="hat_dawn158"}
	return _descriptors[id]

static func hat_box(helmet:Rect2, id:String) -> Rect2:
	if not HATS.has(id):return helmet
	var size=Vector2(float(HATS[id]),68.0)
	return Rect2(helmet.get_center()-size*.5,size)

const DRAPE140={"coat_courier158":.92,"coat_dyer158":.71,"tunic_linen139":1.12,"tunic_wool139":.77,"tunic_leather139":.36,"tunic_quilt139":.53}

static func lift140(arm:Dictionary)->float:
	return clampf((.88-(Vector2(arm.elbow)-Vector2(arm.shoulder)).normalized().y)*5.0,0,6)

# POLISH-143. These points are local to the head, already mirrored by
# head_draw_transform. The padded lining must stay behind the jaw.
static func lining143(c: CanvasItem, id: String) -> void:
	if id == "hat_coif139" or id == "hat_hood139":
		var wool := id == "hat_hood139"
		var rim := Color("212830") if wool else Color("402932")
		var inside := Color("304440") if wool else Color("886245")
		# The far flap hangs from the brim behind the cheek. Its lower
		# point meets the existing chin tape, also when mirrored.
		if wool:
			c.draw_colored_polygon(PackedVector2Array([Vector2(5,-130),Vector2(18,-126),
				Vector2(16,-113),Vector2(16,-96),Vector2(21,-87),Vector2(1,-92)]),rim)
			c.draw_colored_polygon(PackedVector2Array([Vector2(10,-126),Vector2(16,-125),
				Vector2(14,-108),Vector2(15,-95),Vector2(18,-90),Vector2(8,-96)]),inside)
		else:
			c.draw_colored_polygon(PackedVector2Array([Vector2(4,-127),Vector2(19,-124),
				Vector2(18,-114),Vector2(19,-99),Vector2(17,-94),Vector2(10,-91)]),rim)
			c.draw_colored_polygon(PackedVector2Array([Vector2(9,-124),Vector2(17,-123),
				Vector2(16,-115),Vector2(17,-99),Vector2(15,-95),Vector2(9,-94)]),inside)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-17,-117),Vector2(-4,-130),
			Vector2(11,-125),Vector2(14,-115),Vector2(13,-97),Vector2(9,-90),
			Vector2(-8,-91),Vector2(-15,-99)]),rim)
		c.draw_colored_polygon(PackedVector2Array([Vector2(-15,-115),Vector2(0,-125),
			Vector2(12,-117),Vector2(12,-98),Vector2(8,-92),Vector2(-9,-94)]),inside)

static func facing_trim143(c: CanvasItem, id: String) -> void:
	match id:
		"hat_straw139","hat_cone139":
			# A short cast shadow runs along the underside, above both eyebrows.
			c.draw_colored_polygon(PackedVector2Array([Vector2(-11,-118),Vector2(14,-118),
				Vector2(14,-115),Vector2(4,-115),Vector2(-8,-113)]),Color("4925384d"))
			if id == "hat_straw139":
				c.draw_polyline(PackedVector2Array([Vector2(-15,-118),Vector2(-15,-108),
					Vector2(-10,-97),Vector2(-5,-93)]),Color("5a3628"),1.5)
				c.draw_line(Vector2(-14,-111),Vector2(-12,-104),Color("d4994f"),1)
		"hat_coif139":
			c.draw_colored_polygon(PackedVector2Array([Vector2(-17,-112),Vector2(-10,-115),
				Vector2(-9,-104),Vector2(-6,-96),Vector2(-10,-93),Vector2(-16,-98)]),Color("4d3029"))
			c.draw_colored_polygon(PackedVector2Array([Vector2(-16,-114),Vector2(-11,-114),
				Vector2(-10,-103),Vector2(-8,-97),Vector2(-11,-95),Vector2(-15,-100)]),Color("b38a5c"))
			c.draw_line(Vector2(-14,-109),Vector2(-12,-99),Color("efd49a"),2)
			c.draw_line(Vector2(-11,-97),Vector2(-3,-91),Color("452b25"),3)
			c.draw_line(Vector2(-11,-97),Vector2(-3,-91),Color("d4ad79"),1)
			c.draw_polyline(PackedVector2Array([Vector2(13,-94),Vector2(17,-98),
				Vector2(16,-111),Vector2(17,-122)]),Color("452e25"),2.5)
			c.draw_line(Vector2(17,-98),Vector2(16,-111),Color("d8ae72"),1)
		"hat_hood139":
			c.draw_polyline(PackedVector2Array([Vector2(-14,-114),Vector2(-13,-103),
				Vector2(-10,-97),Vector2(-9,-92)]),Color("16272a"),2)
			c.draw_line(Vector2(-15,-109),Vector2(-14,-102),Color("86a180"),1.5)
			c.draw_line(Vector2(-19,-95),Vector2(-15,-91),Color("93ac83"),1.3)

# Use the same deformation as the hem for the folds below the belt.
# The centre seam, buckle and lacing stay with the rider during recoil.
static func tailoring143(c: CanvasItem, id: String, project: Callable) -> void:
	if id.ends_with("158"):return # Trim and belt are baked into the moving mesh.
	var linen := id == "tunic_linen139"
	var wool := id == "tunic_wool139"
	var vest := id == "tunic_leather139"
	var t: Array = CLOTH[id]
	var dark := Color("341f20")
	var brass := Color("dcab5d")
	var waist: Vector2 = project.call(Vector2(0,-27))
	for side in [-1,1]:
		var rib: Vector2 = project.call(Vector2(23*side,-52))
		var fold: Vector2 = project.call(Vector2(13*side,-32))
		c.draw_line(rib,fold,t[1],2.4)
		c.draw_line(rib+Vector2(-3*side,3),fold+Vector2(-2*side,-3),t[3],2)
		var hip: Vector2 = project.call(Vector2(16*side,-22))
		var skirt: Vector2 = project.call(Vector2(21*side,-6 if vest else -2))
		c.draw_line(hip,skirt,t[1],2.0)
		c.draw_line(hip+Vector2(2,2),skirt+Vector2(3,-2),t[3],1.5)
		if vest:
			c.draw_line(hip,skirt,Color("773b24"),4)
			c.draw_line(hip,skirt,Color("b47945"),1)
		elif wool:
			c.draw_line(hip,skirt,Color("642e31"),3)
			c.draw_line(hip+Vector2(1,0),skirt+Vector2(1,0),Color("c17a49"),1)
	if linen or wool:
		var neck: Vector2 = project.call(Vector2(4,-72 if wool else -68))
		c.draw_line(neck,neck+Vector2(0,11),t[0],2)
		for j in 2:
			var p := neck+Vector2(-3,j*5)
			c.draw_line(p,p+Vector2(6,3),t[1],2)
			c.draw_line(p+Vector2(0,3),p+Vector2(6,0),t[4],1.5)
	if vest:
		for j in 3:
			var loop: Vector2 = project.call(Vector2(2,-65+9*j))
			c.draw_line(loop+Vector2(-6,0),loop+Vector2(6,0),dark,5)
			c.draw_line(loop+Vector2(-5,-1),loop+Vector2(5,-1),Color("a95c31"),2)
			c.draw_rect(Rect2(loop+Vector2(1,-2),Vector2(4,4)),brass,false,1)
	# Dark tucked leather, broken edge highlights and a projecting tongue.
	var belt_end: Vector2 = project.call(Vector2(-24,-27))
	var belt_front: Vector2 = project.call(Vector2(22,-27))
	c.draw_line(belt_end,belt_front,dark,6)
	c.draw_line(belt_end,belt_front,Color("754329"),4)
	c.draw_line(belt_end+Vector2(3,-2),waist+Vector2(0,-2),Color("b57942"),1)
	var clasp: Vector2 = project.call(Vector2(7,-27))
	c.draw_rect(Rect2(clasp-Vector2(6,4),Vector2(12,8)),dark)
	c.draw_rect(Rect2(clasp-Vector2(5,3),Vector2(10,6)),brass,false,1.5)
	c.draw_line(clasp,clasp+Vector2(5,0),brass,1.5)
	c.draw_line(clasp+Vector2(-5,1),clasp+Vector2(-9,11),dark,4)
	c.draw_line(clasp+Vector2(-5,1),clasp+Vector2(-9,10),Color("99603a"),2)
	c.draw_rect(Rect2(clasp+Vector2(-10,8),Vector2(3,2)),brass)

static func collar140(c:CanvasItem,tones:Array,id:String,facing:int):
	var drop=9.0 if id=="tunic_linen139" else (2.0 if id=="tunic_quilt139" else 6.0)
	var v=Vector2(4*facing,-83+drop)
	for sign_x in [-1,1]:
		var a=Vector2(sign_x*12,-88)
		var b=Vector2(sign_x*17,-82)
		var edge=v+Vector2(sign_x*3,4)
		c.draw_colored_polygon(PackedVector2Array([a,b,edge,v]),tones[2])
		c.draw_line(a,v,tones[0],2.2)
		c.draw_line(a+Vector2(0,2),v+Vector2(0,2),tones[4],1.5)
		c.draw_line(b,edge,tones[1],1.5)

# Keep the shoulder seam inside the cloth. It runs from the collar to the
# elevated arm, never across the wrist. The far shoulder turns away.
static func yoke(c:CanvasItem, side:float, arm:Dictionary, tones:Array, tint:Color, near:bool) -> void:
	var s:Vector2=arm.shoulder
	var lift=lift140(arm)
	var root=Vector2(10*side,-85)
	var seam=s+Vector2(3*side,-13-lift)
	var tip=s+Vector2(11*side,-6-lift)
	var under=s+Vector2(8*side,6)
	var pit=s+Vector2(-6*side,7)
	var inside=Vector2(11*side,-73)
	var tone:Color=tones[2]*tint
	c.draw_colored_polygon(PackedVector2Array([root,seam,tip,under,pit,inside]),tone)
	c.draw_polyline(PackedVector2Array([root,seam,tip]),tones[0]*tint,2.2)
	c.draw_line(root+Vector2(0,2),seam+Vector2(0,2),tones[3]*tint,2.4)
	if near:
		c.draw_line(root+Vector2(-side,4),seam+Vector2(-2*side,5),tones[4]*tint,1.4)
	c.draw_line(inside+Vector2(0,4),pit,tones[1]*tint,2.1)
	c.draw_line(s+Vector2(-7*side,1),s+Vector2(-2*side,-5),tones[3]*tint,2.5)
	c.draw_line(s+Vector2(-2*side,-5),s+Vector2(5*side,-6),tones[3]*tint,1.7)
	c.draw_line(s+Vector2(-5*side,7),s+Vector2(side,3),tones[1]*tint,1.8)

# The yoke belongs to the tunic, behind the raised shield. Only the
# rounded sleeve head can sit in front of the shield at this angle.
static func sleeve_head149(c:CanvasItem, arm:Dictionary, tones:Array, tint:Color, side:float):
	var limb=(Vector2(arm.elbow)-Vector2(arm.shoulder)).normalized()
	var frame=Transform2D(Vector2(limb.y,-limb.x)*side,limb,arm.shoulder)
	var seam=frame*PackedVector2Array([Vector2(-12,6),Vector2(-13,-4),Vector2(-9,-11),Vector2(-4,-14),Vector2(5,-13),Vector2(12,-7),Vector2(13,4)])
	c.draw_colored_polygon(seam,tones[2]*tint)
	c.draw_polyline(seam,tones[0]*tint,2)
	c.draw_polyline(frame*PackedVector2Array([Vector2(-10,-3),Vector2(-6,-10),Vector2(1,-11),Vector2(7,-9)]),tones[3]*tint,2)
	c.draw_line(frame*Vector2(-10,5),frame*Vector2(-3,0),tones[1]*tint,2.4)
	c.draw_line(frame*Vector2(-9,2),frame*Vector2(-1,-3),tones[3]*tint,2)
	c.draw_line(frame*Vector2(8,-4),frame*Vector2(10,4),tones[1]*tint,2)

# Four stations on each sleeve. The middle swells over the upper arm,
# cloth bunches at the inside of the bend, and the wrist tapers to a cuff.
static func sleeve(c:CanvasItem, a:Vector2, b:Vector2, tones:Array, tint:Color, fore:bool, id:String, flex:float, side:float):
	var delta:Vector2=b-a
	var length:float=delta.length()
	if length<1.0:return
	var d:Vector2=delta/length
	var n:Vector2=Vector2(-d.y,d.x)*side
	var quilt := id=="tunic_quilt139"
	var vest := id=="tunic_leather139"
	var wool := id=="tunic_wool139"
	var ease := 1.4 if quilt else (.8 if wool else (-.45 if vest else 0.0))
	var r=(10.5 if fore else 13.1)+ease
	var end=(7.7 if fore else 9.7)+ease*.45
	var bump=flex*(1.1 if quilt else 2.6)
	var centers=[a,a+delta*.29,a+delta*.76,b]
	var radii=[r,r+1.2+(bump if fore else 0),end+.8+(.0 if fore else bump),end]
	var light_side:float=-1.0 if fore else 1.0
	for i in 4:
		var shade:Color=tones[i]*tint
		var lo=[-1.0,-.87,-.48,.12][i]
		var hi=[1.0,.87,.85,.56][i]
		var poly=PackedVector2Array()
		for j in 4:poly.append(centers[j]+n*light_side*radii[j]*lo)
		for j in [3,2,1,0]:poly.append(centers[j]+n*light_side*radii[j]*hi)
		c.draw_colored_polygon(poly,shade)
	var crease=a+delta*(.24 if fore else .75)
	var rise=d*(2.0+3.0*flex)
	c.draw_line(crease-n*(r*.67),crease+n*1.5+rise,tones[1]*tint,2.0)
	c.draw_line(crease-n*(r*.43)+d*2,crease+rise+d*2,tones[3]*tint,1.5)
	if quilt:
		for t in [-.48,.18,.58]:
			c.draw_line(a+n*r*t,b+n*end*t,tones[1]*tint,1.2)
	# The same short axis can be seen end-on during a fall. All local
	# details are inset from the segment ends and scale with projected reach.
	if length>13.0:
		var outer := n*light_side
		var fold := a+delta*(.42 if fore else .56)
		c.draw_line(fold-outer*r*.68,fold+d*(2+flex*3),tones[1]*tint,1.5)
		c.draw_line(fold-outer*r*.57+d*2,fold+d*(4+flex*3),tones[3]*tint,1.4)
		c.draw_line(a+delta*.22+outer*r*.54,a+delta*.44+outer*r*.47,tones[4]*tint,1.4)
		if vest and fore:
			var lo:=a+delta*.33
			var hi:=a+delta*.91
			c.draw_colored_polygon(PackedVector2Array([lo-n*8,hi-n*7,hi+n*7,lo+n*8]),Color("371f20")*tint)
			c.draw_colored_polygon(PackedVector2Array([lo-n*6+d,hi-n*5,hi+n*6,lo+n*7+d]),Color("854324")*tint)
			c.draw_line(lo+outer*3+d,hi+outer*3,Color("bb773b")*tint,2)
			for f in [.46,.78]:
				var band:Vector2=a+delta*f
				c.draw_line(band-n*7,band+n*7,Color("472321")*tint,2.5)
				c.draw_circle(band+outer*3,1.4,Color("e6b160")*tint)
		elif wool or (vest and not fore):
			var trim:=a+delta*(.80 if fore else .28)
			var w:float=end if fore else r
			c.draw_line(trim-n*w,trim+n*w,Color("562a25")*tint,5)
			c.draw_line(trim-n*w,trim+n*w,Color("cd8a42")*tint,1.6)
		elif not quilt and fore:
			var roll:=a+delta*.69
			c.draw_line(roll-n*8,roll+n*8,tones[1]*tint,5)
			c.draw_line(roll-n*7,roll+n*7,tones[4]*tint,2.5)
	if fore:
		var band=b-d*3
		c.draw_line(band-n*end,band+n*end,tones[0]*tint,6)
		c.draw_line(band-n*(end-.7),band+n*(end-.7),tones[1]*tint,4)
		c.draw_line(band-n*(end-.6)+d,band+n*(end-.6)+d,tones[3]*tint,1.6)

static func bend(c:CanvasItem,arm:Dictionary,tones:Array,tint:Color,side:float,flex:float):
	var joint:Vector2=arm.elbow
	var first=(joint-Vector2(arm.shoulder)).normalized()
	var last=(Vector2(arm.palm140)-joint).normalized()
	# A soft turn over both segment ends. The long fold follows the
	# outside of the elbow, while the inner pleat deepens as it closes.
	var turn=signf(first.cross(last))
	if turn==0:turn=side
	var n=Vector2(first.y,-first.x)*turn
	var m=Vector2(last.y,-last.x)*turn
	var outer=n.lerp(m,.5).normalized()
	var spread=first.angle_to(last)
	if outer.length_squared()<.01:outer=first
	c.draw_circle(joint,10.3,tones[0]*tint)
	c.draw_circle(joint,9.3,tones[2]*tint)
	c.draw_line(joint-first*8,joint,tones[2]*tint,16.5)
	c.draw_line(joint,joint+last*minf(7,joint.distance_to(arm.wrist140)*.33),tones[2]*tint,16.5)
	var arc=PackedVector2Array([joint+n*6.4-first*6])
	for i in 5:arc.append(joint+n.rotated(spread*i*.25)*6.7)
	arc.append(joint+m*6.0+last*5)
	c.draw_polyline(arc,tones[1]*tint,2.1)
	c.draw_line(joint+n*4-first*5,joint+outer*4,tones[3]*tint,2.6)
	if flex>.15:
		var crease=joint-outer*(2+4*flex)
		c.draw_line(crease-first*4,joint+last*2,tones[1]*tint,1.7)
		c.draw_line(crease+last*5,joint+last*3,tones[3]*tint,1.6)

static func fabric(canvas:CanvasItem, a:Vector2, b:Vector2, radius:float, tones:Array, tint:Color, cuff:bool, quilt:bool=false):
	# Every strip is a convex, joint-relative quadrilateral. Crossing wrists
	# can collapse the axis in projection; the joint caps cover that instant.
	var axis=b-a
	var length=axis.length()
	if length<.5:return
	var down=axis/length
	var n=Vector2(-down.y,down.x)
	var root=a-down*radius*.35
	var tip=b+down*radius*.25
	var width=radius*(.72 if cuff else .85)
	var points=PackedVector2Array([root-n*radius,tip-n*width,tip+n*width,root+n*radius])
	canvas.draw_colored_polygon(points,tones[0]*tint)
	root+=down
	tip-=down
	for i in 3:
		var side=[-.86,-.45,.31][i]
		var top=[.86,.82,.63][i]
		canvas.draw_colored_polygon(PackedVector2Array([root+side*n*radius,tip+side*n*width,tip+top*n*width,root+top*n*radius]),tones[i+1]*tint)
	if quilt:
		for offset in [-.4,.15,.55]:
			canvas.draw_line(a+n*radius*offset,b+n*width*offset,tones[1]*tint,1.3)
	else:
		canvas.draw_line(a+axis*.42-n*radius*.6,a+axis*.62+n*radius*.16,tones[1]*tint,2.0)
		canvas.draw_line(a+axis*.62+n*radius*.27,a+axis*.74+n*radius*.57,tones[4]*tint,1.5)
	if cuff:
		var at=b-down*minf(3.5,length*.18)
		canvas.draw_line(at-n*width,at+n*width,tones[0]*tint,5)
		canvas.draw_line(at-n*width,at+n*width,tones[4]*tint,2)

static func donkey_ears(canvas:CanvasItem, root:Vector2, heading:float, stride:float, drive:float, tint:Color):
	if _ear==null:_ear=load(ROOT+"donkey_ear.png") as Texture2D
	if _ear==null:return
	# Both bases stay on the moving poll. Their tips trail acceleration.
	for i in [1,0]:
		var angle=heading+(.09 if i==1 else -.38)-.13*drive+sin(stride-.4*i)*.045
		var ear_root=root+Vector2(4 if i==1 else -4,0).rotated(heading)
		var across=Vector2(8,0).rotated(angle)
		var a=ear_root+Vector2(0,5).rotated(angle)
		var b=ear_root+Vector2(0,-30 if i==1 else -35).rotated(angle)
		canvas.draw_polygon(PackedVector2Array([b-across,b+across,a+across,a-across]),PackedColorArray([tint.darkened(.22) if i==1 else tint]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]),_ear)


# Overlap the gaiter down to the leather cuff. Keep the fold on the
# inside of the knee as the foot turns free of the stirrup.
# Match each split skirt in the moving hip/knee basis, including the fall.
# The padded underlayer covers the joint even in a foreshortened pose.
const THIGH158={
	"coat_scout158":[Color("15292c"),Color("204138"),Color("34715b"),Color("67a376"),Color("b1cc89")],
	"coat_scale158":[Color("361e24"),Color("5d3027"),Color("975033"),Color("ce8243"),Color("efb56a")],
	"coat_falcon158":[Color("371928"),Color("632035"),Color("a83440"),Color("dc604e"),Color("ffac6c")],
	"coat_dawn158":[Color("202136"),Color("343951"),Color("596785"),Color("8ca5b7"),Color("e4eaf0")]
}

static func thigh158(c:CanvasItem,pose:Dictionary,id:String,tint:Color):
	var tones=THIGH158[id]
	var hip=Vector2(pose.hip)
	var knee=Vector2(pose.knee)
	fabric(c,hip,knee,16,tones,tint,false)
	if knee.distance_to(hip)<10:return
	var axis=hip.direction_to(knee)
	var across=Vector2(-axis.y,axis.x)
	var plated=id=="coat_scale158" or id=="coat_dawn158"
	for pos in ([.36,.58,.8] if plated else [.72]):
		var mid=hip.lerp(knee,pos)
		var a=mid-across*12
		var b=mid+across*12
		var ridge=mid+axis*4
		c.draw_polyline(PackedVector2Array([a,ridge,b]),tones[0]*tint,4)
		c.draw_polyline(PackedVector2Array([a-axis,ridge-axis,b-axis]),(tones[4] if plated else Color("dba74e"))*tint,2)
		if plated or id=="coat_falcon158":
			for x in [-9,9]:c.draw_circle(mid+across*x-axis*2,1.25,Color("ffda82")*tint)

static func hose_knee151(c:CanvasItem,pose:Dictionary,tint:Color):
	var axis=(Vector2(pose.ankle)-Vector2(pose.knee)).normalized()
	var across=Vector2(axis.y,-axis.x)
	var f=Transform2D(across,axis,pose.knee)
	var bend=clampf((Vector2(pose.knee)-Vector2(pose.hip)).normalized().dot(axis),-.9,.9)
	var crease=1.5+3.0*bend
	var patch=f*PackedVector2Array([Vector2(-13,-6),Vector2(-6,-11),Vector2(7,-12),Vector2(13,-7),Vector2(13,5),Vector2(10,12),Vector2(-11,11)])
	c.draw_colored_polygon(patch,HOSE[2]*tint)
	c.draw_polyline(patch.slice(1),HOSE[0]*tint,1.7)
	c.draw_colored_polygon(f*PackedVector2Array([Vector2(0,-9),Vector2(6,-10),Vector2(11,-6),Vector2(10,4),Vector2(4,7),Vector2(-3,3)]),HOSE[3]*tint)
	c.draw_polyline(f*PackedVector2Array([Vector2(-12,-3),Vector2(-4,crease),Vector2(3,crease-2)]),HOSE[1]*tint,2.3)
	c.draw_line(f*Vector2(-7,6),f*Vector2(2,crease+1),HOSE[4]*tint,1.8)
	c.draw_line(f*Vector2(-11,10),f*Vector2(10,11),Color("6c3e27")*tint,2.6)
