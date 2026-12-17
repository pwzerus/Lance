extends RefCounted
## Original civilian sprites share the same joints, face and torso mesh
## in camp, mounted play and after separation. Hat brims are visual only.
const ROOT = "res://assets/art/commons139/"
const HATS = {"hat_straw139":82,"hat_cone139":86,"hat_hood139":62,"hat_coif139":55}
const CLOTH = {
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
		_descriptors[id]={"image_path":ROOT+id+".png","open_face":HATS.has(id)}
	return _descriptors[id]

static func hat_box(helmet:Rect2, id:String) -> Rect2:
	if not HATS.has(id):return helmet
	var size=Vector2(float(HATS[id]),68.0)
	return Rect2(helmet.get_center()-size*.5,size)

const DRAPE140={"tunic_linen139":1.12,"tunic_wool139":.77,"tunic_leather139":.36,"tunic_quilt139":.53}

static func lift140(arm:Dictionary)->float:
	return clampf((.88-(Vector2(arm.elbow)-Vector2(arm.shoulder)).normalized().y)*5.0,0,6)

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

# Four stations on each sleeve. The middle swells over the upper arm,
# cloth bunches at the inside of the bend, and the wrist tapers to a cuff.
static func sleeve(c:CanvasItem, a:Vector2, b:Vector2, tones:Array, tint:Color, fore:bool, quilt:bool, flex:float, side:float):
	var delta=b-a
	var length=delta.length()
	if length<1.0:return
	var d=delta/length
	var n=Vector2(-d.y,d.x)*side
	var r=8.5 if fore else 10.8
	var end=6.5 if fore else 8.0
	var bump=flex*1.8
	var centers=[a,a+delta*.29,a+delta*.76,b]
	var radii=[r,r+1.2+(bump if fore else 0),end+.8+(.0 if fore else bump),end]
	var light_side=-1.0 if fore else 1.0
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
	if fore:
		var band=b-d*3
		c.draw_line(band-n*end,band+n*end,tones[0]*tint,6)
		c.draw_line(band-n*(end-.7),band+n*(end-.7),tones[1]*tint,4)
		c.draw_line(band-n*(end-.6)+d,band+n*(end-.6)+d,tones[3]*tint,1.6)

static func bend(c:CanvasItem,arm:Dictionary,tones:Array,tint:Color,side:float,flex:float):
	var joint:Vector2=arm.elbow
	var first=(joint-Vector2(arm.shoulder)).normalized()
	var last=(Vector2(arm.hand)-joint).normalized()
	var outside=Vector2(-first.y,first.x)*side
	var lower=Vector2(-last.y,last.x)*side
	c.draw_circle(joint,8.8,tones[0]*tint)
	c.draw_circle(joint,7.6,tones[2]*tint)
	c.draw_polyline(PackedVector2Array([joint+outside*7-first*4,joint+(outside+lower).normalized()*7.8,joint+lower*7+last*3]),tones[1]*tint,2.4)
	if flex>.15:
		c.draw_line(joint-outside*5-first*5,joint+lower*2,tones[1]*tint,2)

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
