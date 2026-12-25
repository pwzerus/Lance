extends StyleBox
## UI-162 drawn surfaces: tooled leather, deckled parchment, crest cards and
## camp banners. All are vector shapes, painted only when a control redraws.
@export_storage var kind: String = "leather"
@export_storage var fill: Color = Color(.07,.12,.095,.95)
@export_storage var edge: Color = Color("7d7448")
@export_storage var weight: float = 1.0
@export_storage var lift: float = 0.0

static func make(shape: String, face: Color, rim: Color, line: float = 1.0) -> StyleBox:
	var style = new()
	style.kind = shape
	style.fill = face
	style.edge = rim
	style.weight = line
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style

## A plaque whose corners are scooped out by a quarter circle.
static func scooped(area: Rect2, radius: float) -> PackedVector2Array:
	var points = PackedVector2Array()
	var corners = [[area.position,PI*.5,0.0],[Vector2(area.end.x,area.position.y),PI,PI*.5],[area.end,PI*1.5,PI],[Vector2(area.position.x,area.end.y),TAU,PI*1.5]]
	for corner in corners:
		for i in range(6):
			points.append(corner[0]+Vector2.from_angle(lerpf(corner[1],corner[2],i/5.0))*radius)
	return points

static func pointed(area: Rect2, tip: float) -> PackedVector2Array:
	var a = area.position
	var b = area.end
	var mid = area.get_center().y
	return PackedVector2Array([Vector2(a.x+tip,a.y),Vector2(b.x-tip,a.y),Vector2(b.x,mid),Vector2(b.x-tip,b.y),Vector2(a.x+tip,b.y),Vector2(a.x,mid)])

static func crest(area: Rect2) -> PackedVector2Array:
	var a = area.position
	var b = area.end
	var cut = minf(22.0,area.size.y*.16)
	return PackedVector2Array([Vector2(a.x+7,a.y),Vector2(b.x-7,a.y),Vector2(b.x,a.y+7),Vector2(b.x,b.y-cut),Vector2(b.x-cut*1.5,b.y),Vector2(a.x+cut*1.5,b.y),Vector2(a.x,b.y-cut),Vector2(a.x,a.y+7)])

static func deckled(area: Rect2) -> PackedVector2Array:
	# The same sheet keeps the same torn edge on every redraw.
	var points = PackedVector2Array()
	var salt = area.size.x*.37+area.size.y*.71
	var runs = [[area.position,Vector2(area.end.x,area.position.y),Vector2.DOWN],[Vector2(area.end.x,area.position.y),area.end,Vector2.LEFT],[area.end,Vector2(area.position.x,area.end.y),Vector2.UP],[Vector2(area.position.x,area.end.y),area.position,Vector2.RIGHT]]
	for run in runs:
		var steps = maxi(4,int(run[0].distance_to(run[1])/19.0))
		for i in range(steps):
			var ragged = absf(sin(salt+i*2.399)*1.9+sin(salt*1.7+i*.83)*1.5)
			points.append(run[0].lerp(run[1],float(i)/steps)+run[2]*(.6+ragged))
		salt += 13.7
	return points

static func _stroke(canvas: RID, points: PackedVector2Array, color: Color, width: float) -> void:
	var closed = points.duplicate()
	closed.append(points[0])
	RenderingServer.canvas_item_add_polyline(canvas,closed,PackedColorArray([color]),width,true)

func _draw(canvas: RID, rect: Rect2) -> void:
	if rect.size.x<4 or rect.size.y<4: return
	match kind:
		"parchment": _parchment(canvas,rect)
		"crest": _crest(canvas,rect)
		"banner": _banner(canvas,rect)
		"plank": _plank(canvas,rect)
		_: _leather(canvas,rect)

func _leather(canvas: RID, rect: Rect2) -> void:
	if fill.a<=0.0: return
	if rect.size.x<150 or rect.size.y<70 or rect.size.x>=1400:
		RenderingServer.canvas_item_add_rect(canvas,rect,fill)
		RenderingServer.canvas_item_add_line(canvas,Vector2(rect.position.x,rect.end.y-1),rect.end-Vector2(0,1),Color(edge,.75),1.0)
		return
	var radius = 13.0
	RenderingServer.canvas_item_add_polygon(canvas,scooped(rect,radius),PackedColorArray([fill]))
	_stroke(canvas,scooped(rect.grow(-1),radius),edge,1.5)
	_stroke(canvas,scooped(rect.grow(-6),radius),Color(edge,.38),1.0)
	if rect.size.y<125: return
	# Wrought corner pieces pinned with a brass stud.
	var reach = clampf(minf(rect.size.x,rect.size.y)/480.0,.62,1.0)
	for corner in [[rect.position,Vector2(1,1)],[Vector2(rect.end.x,rect.position.y),Vector2(-1,1)],[rect.end,Vector2(-1,-1)],[Vector2(rect.position.x,rect.end.y),Vector2(1,-1)]]:
		var at: Vector2 = corner[0]
		var s: Vector2 = corner[1]*reach
		var iron = PackedVector2Array([at+Vector2(17,3)*s,at+Vector2(44,3)*s,at+Vector2(31,8)*s,at+Vector2(21,14)*s,at+Vector2(14,21)*s,at+Vector2(8,31)*s,at+Vector2(3,44)*s,at+Vector2(3,17)*s,at+Vector2(10,14)*s,at+Vector2(14,10)*s])
		RenderingServer.canvas_item_add_polygon(canvas,iron,PackedColorArray([Color("8d7a48")]))
		RenderingServer.canvas_item_add_circle(canvas,at+Vector2(17,17)*s,2.6,Color("dcc084"))

func _parchment(canvas: RID, rect: Rect2) -> void:
	var shadow = deckled(Rect2(rect.position+Vector2(4,6),rect.size))
	RenderingServer.canvas_item_add_polygon(canvas,shadow,PackedColorArray([Color(0,0,0,.34)]))
	var sheet = deckled(rect)
	RenderingServer.canvas_item_add_polygon(canvas,sheet,PackedColorArray([fill]))
	# Aged rim, then a few long fibres. Kept faint so small text stays clear.
	for band in range(5):
		_stroke(canvas,deckled(rect.grow(-1.5-band*3.0)),Color(.42,.27,.11,.20-band*.035),3.0)
	var salt = rect.size.x*.13+rect.size.y
	for i in range(int(rect.size.y/23.0)):
		var y = rect.position.y+14+i*23.0
		var x = rect.position.x+20+absf(sin(salt+i*1.9))*rect.size.x*.45
		var length = 50+absf(cos(salt+i*2.7))*rect.size.x*.32
		RenderingServer.canvas_item_add_line(canvas,Vector2(x,y),Vector2(minf(x+length,rect.end.x-18),y+sin(salt+i)*2.0),Color(.46,.32,.15,.075),1.0,true)
	_stroke(canvas,sheet,Color("745630"),1.2)

func _crest(canvas: RID, rect: Rect2) -> void:
	if fill.a>0.0:
		RenderingServer.canvas_item_add_polygon(canvas,crest(rect),PackedColorArray([fill]))
	if weight>0.0: _stroke(canvas,crest(rect.grow(-weight*.5)),edge,weight)
	if fill.a>.5:
		var y = rect.position.y+4
		RenderingServer.canvas_item_add_line(canvas,Vector2(rect.position.x+12,y),Vector2(rect.end.x-12,y),Color(1,1,1,.07),2.0)

func _banner(canvas: RID, rect: Rect2) -> void:
	# A swallow-tailed cloth laced to a lance staff on the left.
	var a = rect.position
	var b = rect.end
	var tail = minf(26.0,rect.size.y*.3)
	var mid = rect.get_center().y
	var left = a.x+9
	var cloth = PackedVector2Array([Vector2(left,a.y+5),Vector2(left+rect.size.x*.45,a.y+3),Vector2(b.x-2,a.y+6),Vector2(b.x-tail,mid),Vector2(b.x-2,b.y-6),Vector2(left+rect.size.x*.45,b.y-3),Vector2(left,b.y-5)])
	var shade = PackedVector2Array()
	for point in cloth: shade.append(point+Vector2(3,5))
	RenderingServer.canvas_item_add_polygon(canvas,shade,PackedColorArray([Color(0,0,0,.35)]))
	var top = fill.lightened(.07+lift)
	var low = fill.darkened(.20-lift*.6)
	RenderingServer.canvas_item_add_polygon(canvas,cloth,PackedColorArray([top,top,top,fill.lightened(lift),low,low,low]))
	for fold in [.36,.63,.84]:
		var x = left+(rect.size.x-9)*fold
		RenderingServer.canvas_item_add_polygon(canvas,PackedVector2Array([Vector2(x,a.y+5),Vector2(x+13,a.y+5),Vector2(x+5,b.y-5),Vector2(x-9,b.y-5)]),PackedColorArray([Color(0,0,0,.085)]))
	var trim = PackedVector2Array([Vector2(left+3,a.y+11),Vector2(b.x-14,a.y+11),Vector2(b.x-tail-8,mid),Vector2(b.x-14,b.y-11),Vector2(left+3,b.y-11)])
	RenderingServer.canvas_item_add_polyline(canvas,trim,PackedColorArray([Color(edge,.85)]),1.6,true)
	_stroke(canvas,cloth,fill.darkened(.55),1.2)
	# Staff, bands and finial.
	RenderingServer.canvas_item_add_rect(canvas,Rect2(a.x+2,a.y-3,7,rect.size.y+6),Color("3c2b1b"))
	RenderingServer.canvas_item_add_rect(canvas,Rect2(a.x+3,a.y-3,2,rect.size.y+6),Color("916b40"))
	for y in [a.y+10,mid,b.y-10]: RenderingServer.canvas_item_add_rect(canvas,Rect2(a.x+1,y-2,12,4),Color("c9a75f"))
	RenderingServer.canvas_item_add_circle(canvas,Vector2(a.x+5.5,a.y-3),5.0,Color("d9bb77"))

func _plank(canvas: RID, rect: Rect2) -> void:
	# A tavern-style board: chamfered ends, grain and two iron nails.
	var a = rect.position
	var b = rect.end
	var board = PackedVector2Array([Vector2(a.x+5,a.y+3),Vector2(b.x-8,a.y),Vector2(b.x,a.y+9),Vector2(b.x-4,b.y-4),Vector2(b.x-12,b.y),Vector2(a.x+9,b.y-2),Vector2(a.x,b.y-11),Vector2(a.x+3,a.y+12)])
	var shade = PackedVector2Array()
	for point in board: shade.append(point+Vector2(2,4))
	RenderingServer.canvas_item_add_polygon(canvas,shade,PackedColorArray([Color(0,0,0,.35)]))
	RenderingServer.canvas_item_add_polygon(canvas,board,PackedColorArray([fill.lightened(lift)]))
	var rows = maxi(2,int(rect.size.y/15.0))
	for i in range(1,rows):
		var y = lerpf(a.y,b.y,float(i)/rows)
		RenderingServer.canvas_item_add_polyline(canvas,PackedVector2Array([Vector2(a.x+8,y),Vector2(lerpf(a.x,b.x,.4),y+2.5*sin(i*1.7)),Vector2(b.x-9,y+1)]),PackedColorArray([Color(0,0,0,.17)]),1.2,true)
	RenderingServer.canvas_item_add_line(canvas,Vector2(a.x+7,a.y+4),Vector2(b.x-9,a.y+2),Color(1,.9,.7,.20),1.5)
	_stroke(canvas,board,edge,1.4)
	for x in [a.x+13,b.x-15]:
		RenderingServer.canvas_item_add_circle(canvas,Vector2(x,a.y+12),2.6,Color("1c1611"))
		RenderingServer.canvas_item_add_circle(canvas,Vector2(x-.7,a.y+11.3),1.1,Color("a89a83"))

## A heading rule with a lozenge and two tapering leaves.
class Ornament extends Control:
	var tint = Color("c5a568")
	var centred = true
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var x = size.x*.5 if centred else 34.0
		draw_line(Vector2.ZERO,Vector2(x-34,0),Color(tint,.55),1.0)
		draw_line(Vector2(x+34,0),Vector2(size.x,0),Color(tint,.55),1.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x-6,0),Vector2(x,-6),Vector2(x+6,0),Vector2(x,6)]),tint)
		for s in [-1,1]:
			draw_colored_polygon(PackedVector2Array([Vector2(x+s*10,0),Vector2(x+s*18,-5),Vector2(x+s*32,0),Vector2(x+s*18,5)]),Color(tint,.8))

## Small painted devices for camp banners. Purely decorative.
class Emblem extends Control:
	var kind = "lance"
	var ink = Color("f0dcab")
	var shade = Color(0,0,0,.45)
	func _init() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _poly(points: Array, color: Color) -> void:
		var out = PackedVector2Array()
		for p in points: out.append(Vector2(p[0],p[1]))
		draw_colored_polygon(out,color)
	func _bar(a: Vector2, b: Vector2, width: float) -> void:
		draw_line(a+Vector2(1,2),b+Vector2(1,2),shade,width+1,true)
		draw_line(a,b,ink,width,true)
	func _ring(at: Vector2, radius: float, width: float) -> void:
		draw_arc(at+Vector2(1,2),radius,0,TAU,28,shade,width+1,true)
		draw_arc(at,radius,0,TAU,28,ink,width,true)
	func _draw() -> void:
		var unit = minf(size.x,size.y)/48.0
		draw_set_transform(size*.5,0,Vector2.ONE*unit)
		match kind:
			"lance":
				_bar(Vector2(-20,18),Vector2(17,-17),3)
				_poly([[14,-20],[23,-23],[20,-14]],ink)
				_poly([[-13,-15],[7,-15],[7,2],[-3,14],[-13,2]],ink)
				_poly([[-10,-12],[-4,-12],[-4,9],[-10,1]],Color(0,0,0,.42))
			"cross":
				for s in [-1,1]:
					_bar(Vector2(-19*s,19),Vector2(17*s,-17),3)
					_poly([[14*s,-20],[23*s,-23],[20*s,-14]],ink)
				_ring(Vector2.ZERO,6,2.5)
			"helm":
				_poly([[-14,-4],[-11,-15],[0,-21],[11,-15],[14,-4],[14,14],[5,20],[-5,20],[-14,14]],ink)
				_poly([[-12,-5],[12,-5],[12,-1],[-12,-1]],Color(0,0,0,.72))
				_poly([[-1.5,-1],[1.5,-1],[1.5,18],[-1.5,18]],Color(0,0,0,.45))
				for x in [-9,-5,5,9]:
					for y in [5,10]: draw_circle(Vector2(x,y),1.2,Color(0,0,0,.6))
			"target":
				_ring(Vector2(0,-4),16,3)
				_ring(Vector2(0,-4),8,2.5)
				draw_circle(Vector2(0,-4),3,ink)
				_bar(Vector2(0,12),Vector2(0,22),4)
			"scroll":
				_poly([[-13,-16],[13,-16],[13,14],[-13,14]],ink)
				_bar(Vector2(-17,-17),Vector2(17,-17),5)
				_bar(Vector2(-17,16),Vector2(17,16),5)
				for y in [-9,-3,3,9]: draw_line(Vector2(-8,y),Vector2(8 if y!=9 else 1,y),Color(0,0,0,.5),1.6)
			"star":
				for i in range(8):
					var a = i*PI/4
					var reach = 21.0 if i%2==0 else 12.0
					var tip = Vector2.from_angle(a)*reach
					var side = Vector2.from_angle(a+PI/8)*5
					var other = Vector2.from_angle(a-PI/8)*5
					draw_colored_polygon(PackedVector2Array([Vector2.ZERO,side,tip]),ink)
					draw_colored_polygon(PackedVector2Array([Vector2.ZERO,other,tip]),ink.darkened(.35))
			"book":
				_poly([[-20,-13],[-3,-9],[-3,16],[-20,12]],ink)
				_poly([[20,-13],[3,-9],[3,16],[20,12]],ink)
				for y in [-4,1,6]:
					draw_line(Vector2(-16,y-1),Vector2(-7,y+1),Color(0,0,0,.5),1.4)
					draw_line(Vector2(16,y-1),Vector2(7,y+1),Color(0,0,0,.5),1.4)
			"shoe":
				draw_arc(Vector2(0,-2),14,PI*.82,PI*2.18,24,ink,6,true)
				_bar(Vector2(-12,6),Vector2(-9,17),5)
				_bar(Vector2(12,6),Vector2(9,17),5)
			"quill":
				_poly([[18,-21],[10,-19],[-4,-4],[-9,9],[4,3],[17,-11]],ink)
				_bar(Vector2(-14,19),Vector2(10,-11),1.8)
			"tent":
				_poly([[0,-17],[21,16],[-21,16]],ink)
				_poly([[0,-6],[7,16],[-7,16]],Color(0,0,0,.6))
				_bar(Vector2(0,-23),Vector2(0,-15),2)
			"face":
				_ring(Vector2(0,-7),9,3)
				draw_arc(Vector2(0,20),16,PI,TAU,20,ink,4,true)
			"coat":
				_poly([[-8,-18],[8,-18],[20,-9],[14,1],[10,-3],[10,19],[-10,19],[-10,-3],[-14,1],[-20,-9]],ink)
				_poly([[-1,-13],[1,-13],[1,19],[-1,19]],Color(0,0,0,.5))
				_poly([[-10,6],[10,6],[10,9],[-10,9]],Color(0,0,0,.5))
			"swords":
				for s in [-1,1]:
					_bar(Vector2(-13*s,13),Vector2(17*s,-19),3.4)
					_bar(Vector2(-16*s,4),Vector2(-5*s,15),3)
					draw_circle(Vector2(-17*s,18),3,ink)
