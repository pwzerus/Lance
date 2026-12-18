extends RefCounted
## Original code-native pixel clusters on a 32x40 grid; no bitmap recolouring.
## Coordinates face right. The caller owns pose/facing and the CanvasItem transform.
const Appearance = preload("res://scripts/core/character_appearance.gd")
const Equipment = preload("res://scripts/visual/equipment_art.gd")
const SKIN = [Color("e9bc8b"),Color("dca270"),Color("c78a56"),Color("ad885c"),Color("91613e"),Color("63432f")]
const HAIR = [Color("543726"),Color("282a27"),Color("914b2d"),Color("ba985b")]
const EYES = [Color("744625"),Color("508db2"),Color("5d8b4e"),Color("929c9c"),Color("c49837")]
const INK = Color("2b2926")

class FaceSurface:
	extends RefCounted
	var target: Object
	var bounds: Rect2
	func _init(canvas: Object, clip: Rect2) -> void:
		target = canvas
		bounds = clip
	func draw_rect(rectangle: Rect2, color: Color) -> void:
		var visible = rectangle.intersection(bounds) if bounds.has_area() else rectangle
		if visible.has_area():
			target.draw_rect(visible,color)

## PHYS-114: records the face's pixel clusters once so they can be clipped to
## a jaw-shaped polygon (not a rectangle) and cached in head space.
class FaceRecorder:
	extends RefCounted
	var blocks: Array = []
	func draw_rect(rectangle: Rect2, color: Color) -> void:
		blocks.append([rectangle,color])

static var _mounted: Dictionary = {}
const MAX_MOUNTED = 32
# Mail coif under a brimmed hat, in face-grid cells (32 x 40, facing right).
# The hood wraps the skull, cheeks and chin and lies on the shoulders; the
# face shows through an oval opening. Historically a kettle hat was worn over
# a mail coif or aventail, not on a bare head.
const COIF_HOOD = [Vector2(3,13),Vector2(5,6),Vector2(11,2.5),Vector2(21,2),Vector2(27,6),Vector2(29.5,13),Vector2(29.5,23),
	Vector2(27.5,31),Vector2(26,35),Vector2(30,40),Vector2(31,45),Vector2(1,45),Vector2(1.5,35),Vector2(2,24)]
const COIF_OPENING = [Vector2(11,12.5),Vector2(16,11),Vector2(24,11),Vector2(28,13.5),Vector2(28.5,20),Vector2(27,27),
	Vector2(24,31.5),Vector2(19,32.5),Vector2(14,31),Vector2(11,27.5),Vector2(10,20)]

static func _cells(rect: Rect2, cells: Array) -> PackedVector2Array:
	var unit = rect.size/Vector2(32,40)
	var result = PackedVector2Array()
	for cell in cells:
		result.append(rect.position+Vector2(cell)*unit)
	return result

static func _rect_polygon(rect: Rect2) -> PackedVector2Array:
	return PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])

static func _clipped(blocks: Array, clip: PackedVector2Array, out: Array) -> void:
	for block in blocks:
		var polygon = _rect_polygon(block[0])
		var inside = true
		for corner in polygon:
			if not Geometry2D.is_point_in_polygon(corner,clip):
				inside = false
				break
		if inside:
			# Whole blocks stay cheap rectangle commands; only the few blocks on
			# the jaw/clip edge become polygons (hundreds of heads in one view
			# otherwise grew canvas memory past the 1 GiB guard, lance055).
			out.append([block[0],block[1]])
			continue
		for piece in Geometry2D.intersect_polygons(polygon,clip):
			if piece.size()>=3: out.append([piece,block[1]])

static func _coif(face: Rect2, out: Array) -> PackedVector2Array:
	var hood = _cells(face,COIF_HOOD)
	var opening = _cells(face,COIF_OPENING)
	var unit = face.size/Vector2(32,40)
	var outline = PackedVector2Array()
	var center = Vector2.ZERO
	for point in hood: center += point
	center /= hood.size()
	for point in hood: outline.append(point+(point-center).normalized()*maxf(1.0,unit.x*.8))
	out.append([outline,INK])
	# Same dark ring mail as the hauberk and shoulder underlaps (343c40 base,
	# 929a9d highlights); a light grey fill read as a cloth hood.
	out.append([hood,Color("3a4347")])
	# Rows of riveted rings, offset every other row; none inside the opening.
	var rings: Array = []
	# Sparse enough that the battle pixel pass keeps the dark base visible
	# (a 2-cell grid read as light grey, phys114-helmets02).
	for row in range(4,45,3):
		for column in range(2,31,3):
			var cell = Vector2(column+(1.5 if (row/3)%2==1 else 0.0),row)
			var point = face.position+cell*unit
			if Geometry2D.is_point_in_polygon(point,hood) and not Geometry2D.is_point_in_polygon(point,opening):
				rings.append([Rect2(point,unit*Vector2(1.0,.7)),Color("8a9396") if (row/3)%2==0 else Color("5f696e")])
	_clipped(rings,hood,out)
	out.append([opening,Color("2c2a28")])
	return opening

static func draw_mounted_face(canvas: CanvasItem, appearance: Dictionary, fit: Dictionary, eyes_closed: bool = false) -> void:
	# Head-space geometry depends only on appearance, fit and the eye state;
	# build it once and replay it every frame (bounded cache).
	var a = Appearance.sanitize(appearance)
	var face: Rect2 = fit.face
	var clip: PackedVector2Array = fit.get("clip_polygon",_rect_polygon(fit.face_clip))
	var coif = bool(fit.get("coif",false))
	var key = [str(a),face,clip,coif,eyes_closed]
	var pieces: Array = _mounted.get(key,[])
	if pieces.is_empty():
		var rim = PackedVector2Array()
		if coif:
			var opening = _coif(face,pieces)
			var inside = Geometry2D.intersect_polygons(clip,opening)
			clip = inside[0] if not inside.is_empty() else opening
			rim = opening
		var recorder = FaceRecorder.new()
		draw_face(recorder,a,face,Rect2(),false,eyes_closed)
		_clipped(recorder.blocks,clip,pieces)
		if not rim.is_empty():
			# The ring edge of the opening sits in front of the cheeks.
			var unit = face.size/Vector2(32,40)
			for i in range(rim.size()):
				var from = rim[i]
				var to = rim[(i+1)%rim.size()]
				var across = (to-from).orthogonal().normalized()*maxf(1.0,unit.x*.7)
				pieces.append([PackedVector2Array([from-across,to-across,to+across,from+across]),Color("7d868c")])
		if _mounted.size()>=MAX_MOUNTED: _mounted.erase(_mounted.keys()[0])
		_mounted[key] = pieces
	for piece in pieces:
		if piece[0] is Rect2: canvas.draw_rect(piece[0],piece[1])
		else: canvas.draw_colored_polygon(piece[0],piece[1])

static func block(canvas: Object, rect: Rect2, x: float, y: float, w: float, h: float, color: Color) -> void:
	var unit = rect.size/Vector2(32,40)
	canvas.draw_rect(Rect2(rect.position+Vector2(x,y)*unit,Vector2(w,h)*unit),color)

static func face_span(shape: int, row: int) -> Vector2i:
	# Skull, cheek plane and jaw are separate steps, not a rectangular mask.
	# Exclusive right edge. All shapes retain the existing neck/helmet aperture.
	match shape:
		1: # wider masseter and a short, square chin
			if row<11: return Vector2i(8,24)
			if row<17: return Vector2i(6,24)
			if row<22: return Vector2i(6,25)
			if row<26: return Vector2i(7,24)
			if row<28: return Vector2i(8,24)
			return Vector2i(10,23)
		2: # longer oval, narrower temples; no pinched triangular chin
			if row<11: return Vector2i(9,23)
			if row<14: return Vector2i(8,23)
			if row<22: return Vector2i(8,24)
			if row<27: return Vector2i(9,24)
			if row<30: return Vector2i(10,23)
			return Vector2i(12,22)
		3: # higher cheekbone and a more defined jaw angle
			if row<12: return Vector2i(8,24)
			if row<18: return Vector2i(7,25)
			if row<22: return Vector2i(6,25)
			if row<25: return Vector2i(8,24)
			if row<28: return Vector2i(9,24)
			return Vector2i(11,22)
		_:
			if row<11: return Vector2i(8,24)
			if row<17: return Vector2i(7,24)
			if row<22: return Vector2i(6,25)
			if row<25: return Vector2i(7,24)
			if row<27: return Vector2i(8,24)
			if row<29: return Vector2i(10,23)
			return Vector2i(12,22)

static func draw_face(source_canvas: Object, appearance: Dictionary, rect: Rect2, clip: Rect2 = Rect2(), include_neck: bool = true, eyes_closed: bool = false) -> void:
	# Mounted faces are clipped to their aperture/jaw. Their collar is drawn
	# behind the cuirass, rather than painting a second neck over the armour.
	var canvas = FaceSurface.new(source_canvas,clip)
	var a = Appearance.sanitize(appearance)
	var skin: Color = SKIN[a.skin]
	var shade = skin.darkened(.21)
	var soft_shade = skin.darkened(.10)
	var light = skin.lightened(.09)
	var contour = skin.darkened(.48)
	var hair: Color = HAIR[a.hair]
	var iris: Color = EYES[a.eyes]
	var shape = int(a.face_shape)
	var chin_row = 31 if shape==2 else 29
	# Short neck behind the jaw. Mounted callers provide their own fitted neck.
	if include_neck:
		block(canvas,rect,11,28,11,11,contour)
		block(canvas,rect,12,28,9,11,shade)
		block(canvas,rect,16,30,5,8,soft_shade)
	block(canvas,rect,10,3,10,1,INK)
	block(canvas,rect,7,4,16,2,INK)
	# A stepped occiput, temple and nape make the skull read in profile.
	block(canvas,rect,6,6,19,2,INK)
	block(canvas,rect,4,8,21,6,INK)
	block(canvas,rect,4,13,7,6,INK)
	block(canvas,rect,5,17,6,5,INK)
	block(canvas,rect,6,21,4,3,INK)
	block(canvas,rect,7,6,17,7,hair)
	block(canvas,rect,5,9,9,8,hair)
	block(canvas,rect,6,16,4,6,hair.darkened(.16))
	block(canvas,rect,7,20,2,3,hair.darkened(.24))
	block(canvas,rect,5,13,2,3,hair.lightened(.08))
	block(canvas,rect,8,5,14,4,hair)
	block(canvas,rect,11,4,9,2,hair)
	block(canvas,rect,9,6,7,2,hair.lightened(.12))
	block(canvas,rect,17,7,5,2,hair.lightened(.07))
	for row in range(8,chin_row+1):
		var span = face_span(shape,row)
		block(canvas,rect,span.x-1,row,span.y-span.x+2,1,contour)
		block(canvas,rect,span.x,row,span.y-span.x,1,skin)
		var rear_width = 3 if row>=16 and row<25 else 2
		block(canvas,rect,span.x,row,rear_width,1,shade)
		block(canvas,rect,span.x+rear_width,row,1,1,soft_shade)
		if row>=27:
			block(canvas,rect,span.x,row,span.y-span.x,1,soft_shade)
	# Cheek and brow ridge use coherent planes, not noise or a bright face border.
	var near_x = 12 if shape==2 else 11
	var eye_y = 17 if shape==2 else 16
	block(canvas,rect,near_x,12,6,2,light)
	block(canvas,rect,near_x,20,5,2,light)
	block(canvas,rect,near_x+1,22,4,1,light)
	if shape==3:
		block(canvas,rect,9,22,3,2,shade)
		block(canvas,rect,11,24,3,1,soft_shade)
	block(canvas,rect,16,28 if shape!=2 else 30,5,1,skin)
	# The back plane turns under the cheek before it meets the chin.
	for j in 5:
		var jy = 22+j
		var span140 = face_span(shape,jy)
		block(canvas,rect,span140.x,jy,3.0-j*.28,1,shade)
	block(canvas,rect,12,chin_row,7,1,shade)
	block(canvas,rect,14,chin_row+1,7,1,contour)
	block(canvas,rect,21,chin_row,2,1,contour)
	# Break the straight temple-to-chin line. Keep a stepped silhouette
	# above the neck even when the beard is shaved.
	for row in range(24,chin_row):
		var span_jaw=face_span(shape,row)
		block(canvas,rect,span_jaw.x,row,2+(row-24)*.45,1,shade)
		block(canvas,rect,span_jaw.x-1,row,1,1,contour)
	block(canvas,rect,12,chin_row-1,3,1,soft_shade)
	# A receding temple, a small zygomatic highlight and the turn beneath
	# the jaw keep the far plane narrow, including under a low brim.
	block(canvas,rect,near_x-1,eye_y+3,4.5,1,light)
	block(canvas,rect,near_x-2,eye_y+4,2.5,2,soft_shade)
	block(canvas,rect,near_x-1,eye_y+6,2,2,shade)
	block(canvas,rect,near_x+1,eye_y+7,2,1,soft_shade)
	block(canvas,rect,13,chin_row-1,3,1,shade)
	block(canvas,rect,16,chin_row,4,.5,soft_shade)
	# Near ear and cropped hairline, both behind the eye plane.
	block(canvas,rect,5 if shape!=2 else 7,16,3,6,contour)
	block(canvas,rect,6 if shape!=2 else 8,16,2,5,shade)
	block(canvas,rect,6 if shape!=2 else 8,17,1,2,skin)
	block(canvas,rect,7 if shape!=2 else 8,9,2,7,hair)
	block(canvas,rect,9,8,5,2,hair)
	block(canvas,rect,14,9,5,2,hair)
	block(canvas,rect,19,10,4,1,hair)
	var temple=8 if shape==2 else 6
	block(canvas,rect,temple,14,3,2,hair.lightened(.08))
	block(canvas,rect,temple+2,15,1.5,4,hair)
	block(canvas,rect,temple+2,19,1,2,hair.darkened(.17))
	block(canvas,rect,temple,17,1,1.5,light)
	block(canvas,rect,temple+.5,18.5,1,1,contour)
	block(canvas,rect,temple,20,1.5,1,soft_shade)
	block(canvas,rect,10,11,4,1.5,shade)
	block(canvas,rect,14,11,7,1,soft_shade)
	# HORSE-065 face pass: same 32x40 layout and options, features drawn at
	# half-cell precision (block() takes fractional cells) so eyes, brows,
	# nose and lips read as shapes instead of single 1-cell bars.
	# Eye socket shade first: gives the brow ridge depth without black boxes.
	var lid = hair.lerp(INK,.45)
	var socket = skin.darkened(.14)
	block(canvas,rect,near_x-1,eye_y-2,7,2,shade)
	block(canvas,rect,20,eye_y-2,4,2,soft_shade)
	block(canvas,rect,near_x-.5,eye_y-.5,6,1,socket)
	block(canvas,rect,20.5,eye_y-.5,3.5,1,socket)
	# Near eye: almond white, iris with pupil and catch light, upper lid line
	# thicker toward the outer corner, soft lower lid.
	block(canvas,rect,near_x+.5,eye_y+.5,4.5,1.5,Color("e6dccb"))
	block(canvas,rect,near_x+1.5,eye_y+.5,2,1.5,iris)
	block(canvas,rect,near_x+2.5,eye_y+.5,1.25,1.5,INK)
	block(canvas,rect,near_x+2,eye_y+.5,.5,.5,Color("fbf6ec"))
	block(canvas,rect,near_x,eye_y,5.5,.75,lid)
	block(canvas,rect,near_x+4,eye_y+.5,1.5,.5,lid)
	block(canvas,rect,near_x+.5,eye_y+2,4.5,.5,skin.darkened(.12))
	block(canvas,rect,near_x+1,eye_y+2.5,3.5,.5,light)
	# Far eye, foreshortened.
	block(canvas,rect,21,eye_y+.5,2.5,1.5,Color("d8ccb6"))
	block(canvas,rect,21.5,eye_y+.5,1.25,1.5,iris.darkened(.55))
	block(canvas,rect,20.5,eye_y,3,.75,lid)
	block(canvas,rect,21,eye_y+2,2.5,.5,skin.darkened(.12))
	if eyes_closed:
		# State-specific lids replace the iris clusters without changing the
		# player's eye colour or saved appearance. No comic cross-shaped eyes.
		block(canvas,rect,near_x-.5,eye_y,6.5,3,skin)
		block(canvas,rect,20.5,eye_y,3.5,3,skin)
		block(canvas,rect,near_x,eye_y+1,5.5,.75,lid)
		block(canvas,rect,near_x+1,eye_y+1.75,3.5,.5,soft_shade)
		block(canvas,rect,20.5,eye_y+1,3,.75,lid)
	# Brows: tapered, thicker at the inner end.
	var brow_color = hair.lerp(skin,.38) if a.brows==3 else hair
	var brow_y = eye_y-2
	block(canvas,rect,near_x+.5,brow_y,2.5,1,brow_color)
	block(canvas,rect,near_x+3,brow_y+.4,2.5,1,brow_color)
	block(canvas,rect,near_x-.5,brow_y+.5,1,.75,brow_color)
	block(canvas,rect,20.5,brow_y+.4,2.5,1,brow_color)
	if a.brows==1:
		block(canvas,rect,near_x+1,brow_y-.75,4,.75,brow_color)
		block(canvas,rect,21,brow_y-.75,2,.75,brow_color)
	elif a.brows==2:
		block(canvas,rect,near_x+1.5,brow_y-.75,3,.75,brow_color)
		block(canvas,rect,near_x-.5,brow_y+.5,1,.75,skin)
	# Nose: lit bridge, shaded side plane, rounded tip and a nostril, so the
	# profile reads three-quarter rather than as a flat L.
	var nose_base = 22 if shape!=2 else 23
	block(canvas,rect,19,eye_y+1.5,1,nose_base-eye_y-1.5,shade)
	block(canvas,rect,20,eye_y+1.5,.75,nose_base-eye_y-2,light)
	block(canvas,rect,19.5,nose_base-1,3,1.5,skin)
	block(canvas,rect,21,nose_base-1,1,.75,light)
	block(canvas,rect,20,nose_base+.5,2.5,.75,shade)
	block(canvas,rect,19.5,nose_base+.5,.75,.75,skin.darkened(.38))
	# A three-quarter nose breaks the flat far-cheek plane.
	block(canvas,rect,21,nose_base-2,1.5,2.0,light)
	block(canvas,rect,22.5,nose_base-1,1.5,1.5,skin)
	block(canvas,rect,22,nose_base+.5,2,1,shade)
	block(canvas,rect,19,nose_base,1.25,1,shade)
	# Cheek warmth and nasolabial fold, very low contrast.
	block(canvas,rect,near_x+.5,nose_base-1,3.5,2,skin.lerp(Color("c9705a"),.10))
	block(canvas,rect,18,nose_base+1,.75,2,soft_shade)
	# Mouth: philtrum shadow, upper lip, parting line, lit lower lip.
	var mouth_y = 27 if shape==2 else 26
	block(canvas,rect,20,mouth_y-1.5,1.5,.75,soft_shade)
	block(canvas,rect,17,mouth_y-.5,5,.75,skin.darkened(.22).lerp(Color("a4534a"),.18))
	block(canvas,rect,17.5,mouth_y+.25,4.5,.5,skin.darkened(.42))
	block(canvas,rect,18,mouth_y+.75,3.5,.75,skin.lerp(Color("c46a5c"),.16))
	block(canvas,rect,18.5,mouth_y+1.5,2.5,.5,skin.lightened(.06))
	block(canvas,rect,16.5,mouth_y,.75,.75,shade)
	block(canvas,rect,22,mouth_y-.25,.75,.75,shade)
	# Chin: a small lit plane and the shadow under it.
	block(canvas,rect,18,mouth_y+2.5,3,1,light)
	block(canvas,rect,17,mouth_y+3.5,5,.5,soft_shade)
	# Facial hair follows the jaw and keeps the mouth readable.
	match int(a.beard):
		1:
			block(canvas,rect,15,mouth_y-2,4,1,hair)
			block(canvas,rect,20,mouth_y-2,3,1,hair)
			block(canvas,rect,14,mouth_y-1,3,1,hair)
			block(canvas,rect,22,mouth_y-1,2,1,hair)
		2:
			for row in range(21,chin_row+2):
				var span = face_span(shape,mini(row,chin_row))
				block(canvas,rect,span.x,row,3,1,hair)
				if row>=mouth_y+2:
					block(canvas,rect,span.x+2,row,span.y-span.x-2,1,hair)
			block(canvas,rect,15,mouth_y-2,4,1,hair)
			block(canvas,rect,20,mouth_y-2,3,1,hair)
			block(canvas,rect,22,mouth_y-1,2,3,hair)
			block(canvas,rect,13,chin_row,4,1,hair.lightened(.16))
			block(canvas,rect,15,chin_row+1,5,1,hair.darkened(.24))
			block(canvas,rect,12,26,1,2,hair.lightened(.15))
			block(canvas,rect,19,chin_row-1,2,1,hair.lightened(.10))
		3:
			block(canvas,rect,15,mouth_y-2,4,1,hair)
			block(canvas,rect,20,mouth_y-2,3,1,hair)
			block(canvas,rect,16,mouth_y+2,6,1,hair.darkened(.15))
			block(canvas,rect,17,mouth_y+3,5,2,hair)
			block(canvas,rect,18,mouth_y+5,3,1,hair)
			block(canvas,rect,17,mouth_y+3,1,1,hair.lightened(.16))
		4:
			for row in range(21,28):
				var span = face_span(shape,row)
				block(canvas,rect,span.x,row,3,1,hair)
			block(canvas,rect,15,mouth_y-2,4,1,hair)
			block(canvas,rect,20,mouth_y-2,3,1,hair)
			block(canvas,rect,22,mouth_y-1,2,3,hair)
			for row in range(mouth_y+2,37):
				var taper = maxf(0,row-30)*.72
				var span = face_span(shape,mini(row,chin_row))
				var start = maxf(9.0+taper,span.x-1)
				var width = 23.5-taper-start
				block(canvas,rect,start,row,width,1,hair.darkened(.28))
				block(canvas,rect,start+1,row,width-2,1,hair)
				if row<34:
					block(canvas,rect,start+1.5,row,1,1,hair.lightened(.15))
			block(canvas,rect,14,29,2,2,hair.lightened(.17))
			block(canvas,rect,16,31,1,3,hair.lightened(.12))
			block(canvas,rect,18,30,1,3,hair.darkened(.22))
			block(canvas,rect,19,31,1,2,hair.lightened(.09))
			block(canvas,rect,16,35,2,1,hair.darkened(.16))

static func draw_portrait(canvas: CanvasItem, appearance: Dictionary, rect: Rect2) -> void:
	# Only the character editor owns this shoulder crop. Mounted/legacy helmet
	# callers still use draw_face, so no tunic can leak into a helmet aperture.
	var skin: Color = SKIN[Appearance.sanitize(appearance).skin]
	block(canvas,rect,11,28,11,8,skin.darkened(.48))
	block(canvas,rect,12,28,9,7,skin.darkened(.21))
	block(canvas,rect,16,30,5,5,skin.darkened(.10))
	var cloth = Color("59605a")
	for row in range(34,40):
		var inset = maxi(3,10-(row-34)*2)
		block(canvas,rect,inset-1,row,34-inset*2,1,Color("2b3432"))
		block(canvas,rect,inset,row,32-inset*2,1,cloth)
		block(canvas,rect,inset,row,3,1,cloth.darkened(.19))
	block(canvas,rect,11,34,11,1,Color("3c4541"))
	block(canvas,rect,12,35,9,1,Color("3c4541"))
	block(canvas,rect,14,34,6,1,skin.darkened(.17))
	block(canvas,rect,15,36,2,4,cloth.darkened(.17))
	block(canvas,rect,20,37,5,1,cloth.lightened(.07))
	# Beard tips belong in front of the collar, including the long-face goatee.
	draw_face(canvas,appearance,rect,Rect2(),false)

static func draw_head(canvas: CanvasItem, appearance: Dictionary, helmet_tier: int, helmet_color: Color, head_rect: Rect2, eyes_closed: bool = false) -> void:
	if helmet_tier>0:
		# Enclosed helmets still obscure the real face, as they should.
		canvas.draw_texture_rect(Equipment.helmet(helmet_tier),head_rect,false)
		return
	var metal = Color("8e999b").lerp(helmet_color,.22)
	var unit = head_rect.size/Vector2(32,40)
	# Coif under the face and cap. Large colour groups avoid procedural noise.
	block(canvas,head_rect,6,9,22,27,INK)
	block(canvas,head_rect,7,13,20,23,Color("56616b"))
	block(canvas,head_rect,4,29,25,10,INK)
	block(canvas,head_rect,5,30,23,8,Color("586470"))
	draw_face(canvas,appearance,Rect2(head_rect.position+Vector2(4,5)*unit,Vector2(27,33)*unit),Rect2(),true,eyes_closed)
	block(canvas,head_rect,5,14,4,20,Color("44515c"))
	block(canvas,head_rect,6,16,2,17,Color("899197"))
	block(canvas,head_rect,25,15,3,20,Color("44515c"))
	for row in range(4):
		block(canvas,head_rect,7,19+row*4,2,1,Color("afafb0"))
		block(canvas,head_rect,25,19+row*4,2,1,Color("949da1"))
	# Stepped conical nasal helmet, metal band and nasal guard.
	block(canvas,head_rect,16,1,4,2,INK)
	block(canvas,head_rect,13,3,10,3,INK)
	block(canvas,head_rect,10,6,16,3,INK)
	block(canvas,head_rect,7,9,21,6,INK)
	block(canvas,head_rect,16,3,3,2,metal.lightened(.25))
	block(canvas,head_rect,14,5,7,3,metal)
	block(canvas,head_rect,11,8,13,3,metal)
	block(canvas,head_rect,8,11,18,3,metal.darkened(.15))
	block(canvas,head_rect,14,6,2,6,metal.lightened(.28))
	block(canvas,head_rect,7,14,22,3,INK)
	block(canvas,head_rect,8,14,20,2,Color("b59851"))
	for x in [10,15,24,27]:
		block(canvas,head_rect,x,14,1,1,Color("e8c57c"))
	block(canvas,head_rect,18,16,3,10,INK)
	block(canvas,head_rect,19,16,2,9,metal)
	block(canvas,head_rect,19,17,1,6,metal.lightened(.28))
