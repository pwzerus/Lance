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

static func shoulder(canvas:CanvasItem, point:Vector2, tones:Array, tint:Color):
	# The shoulder blends into the sleeve. A complete dark ring made the
	# joint read as a separate wooden ball when a rider leaned forward.
	var extent=1.0 if point.x>0 else -1.0
	var axis=Vector2(extent,0)
	var top=point-Vector2(0,12)
	var cuff=point+axis*13+Vector2(0,4)
	var fold=PackedVector2Array([top-axis*6,top+axis*4,point+axis*12-Vector2(0,7),cuff,point+axis*6+Vector2(0,11),point-axis*7+Vector2(0,7),point-axis*10-Vector2(0,2)])
	canvas.draw_colored_polygon(fold,tones[2]*tint)
	canvas.draw_polyline(PackedVector2Array([top-axis*6,top+axis*4,point+axis*12-Vector2(0,7),cuff]),tones[1]*tint,2)
	canvas.draw_polyline(PackedVector2Array([top-axis*4+Vector2(0,3),top+axis*4+Vector2(0,3),point+axis*8-Vector2(0,5)]),tones[3]*tint,3)
	canvas.draw_line(top-axis*5+Vector2(0,3),top-axis+Vector2(0,3),tones[4]*tint,1.5)
	canvas.draw_line(point-axis*7,point-axis*2+Vector2(0,4),tones[1]*tint,2)
	canvas.draw_line(point-axis*5+Vector2(0,6),point+axis*2+Vector2(0,8),tones[3]*tint,2)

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
