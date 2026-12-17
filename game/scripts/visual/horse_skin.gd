extends RefCounted
## One continuous coat from muzzle to hooves. Bone landmarks are measured on
## the complete v050 plate; front and hind limbs have separate anatomy.
## ART-063: the four coats are repainted from that one master plate
## (tools/horse_coat_v063.gd) and share its exact alignment. UVs stay in the
## 1536x1024 source space, independent of the 1024x683 runtime size.
const SOURCE_TEXTURE_SIZE = Vector2(1536,1024)
const COAT_DIR = "res://assets/art/horse_coats063/"
const COAT_KEYS = ["bay","grey","flaxen","black"]
# The plate is drawn at .18-.45 of its source size (camera .68-1.65). Nearest
# sampling without mipmaps skipped 2-5 texels per screen pixel, so fine coat
# strokes aliased into crawling crack patterns. Coats are mip-mapped and
# linearly filtered; mounted_pixel still cuts the silhouette at alpha .5.
static var _coat_cache: Dictionary = {}
# Do not allocate bay for the donkey (or each non-bay preview).
# Lazily supply it only for standalone skins without a selected coat.
var coat: Texture2D:
	get:
		if coat==null:coat=coat_texture("bay")
		return coat
const Gait = preload("res://scripts/visual/horse_gait.gd")
const Surface = preload("res://scripts/core/horse_surface.gd")
const PIVOT = Surface.PIVOT
const SOURCE_SADDLE = Surface.SOURCE_SADDLE
const SCALE = Surface.SCALE
const SOURCE_BOUNDS = Rect2(64,8,1436,986)
# hip/shoulder, stifle/elbow, hock/carpus, fetlock, coronet, sole. The
# coronet (v050 landmark) lets a planted hoof stay flat while the fetlock sinks.
const HIND = [Vector2(450,400),Vector2(500,560),Vector2(322,730),Vector2(330,891),Vector2(364,940),Vector2(376,986)]
const FORE = [Vector2(1080,450),Vector2(1011,585),Vector2(1013,752),Vector2(1009,902),Vector2(1036,948),Vector2(1056,992)]
# Far legs: only the limb itself plus a root buried under the trunk. The old
# rectangle also carried the chest front and belly edge, which swung out with
# the far foreleg as a dark sliver in front of the chest and under the girth.
const FAR_FORE_POLYGON = [Vector2(952,432),Vector2(1092,432),Vector2(1098,560),Vector2(1092,640),Vector2(1078,700),Vector2(1062,760),Vector2(1058,860),Vector2(1066,925),Vector2(1108,975),Vector2(1108,998),Vector2(998,998),Vector2(972,925),Vector2(976,850),Vector2(980,770),Vector2(970,700),Vector2(958,640),Vector2(952,560)]
const NECK_BASE = Surface.NECK_BASE
const POLL = Surface.POLL
const MUZZLE = Vector2(1394,269)
const TAIL_ROOT = Vector2(293,340)
const COLUMNS = 52
const ROWS = 40
const TAIL_SPLIT_COLUMN = 8
const COAT_WIDTH_SCALE = SCALE
const FAR_HIND_POLYGON = [Vector2(380,370),Vector2(552,420),Vector2(548,535),Vector2(490,590),Vector2(440,650),Vector2(390,700),Vector2(380,830),Vector2(430,995),Vector2(300,995),Vector2(280,890),Vector2(280,790),Vector2(269,730),Vector2(276,687),Vector2(311,640),Vector2(335,590),Vector2(325,545),Vector2(320,500),Vector2(350,455)]

# Keep the preceding draw's buffer alive while uploading a new pose.
# Each mounted skin owns its pair. Nothing is retained across battles.
var previous_mesh137:ArrayMesh
var cloth_pair137:Array[ArrayMesh]=[]
var cloth_slot137:=0
var mesh = ArrayMesh.new()
var source_points = PackedVector2Array()
var vertices = PackedVector2Array()
var uvs = PackedVector2Array()
var indices = PackedInt32Array()
var weights: Array[Vector3] = []
var rest_points = PackedVector2Array()
var neck_weights = PackedFloat32Array()
var head_weights = PackedFloat32Array()
var tail_weights = PackedFloat32Array()
var tail_bends = PackedFloat64Array()
var limb_name = ""
var hind_weights: Array[PackedFloat32Array] = []
var fore_weights: Array[PackedFloat32Array] = []
var hind_influences: Array[PackedInt32Array] = []
var fore_influences: Array[PackedInt32Array] = []
# Most limb vertices sit wholly on one bone. Keep the exact multi-bone
# blend at joints, but avoid allocating/iterating a blend for a rigid patch.
var hind_single = PackedInt32Array()
var fore_single = PackedInt32Array()
var hind_rigid_indices: Array[PackedInt32Array] = []
var hind_rigid_sources: Array[PackedVector2Array] = []
var fore_rigid_indices: Array[PackedInt32Array] = []
var fore_rigid_sources: Array[PackedVector2Array] = []

# Immutable rest geometry has only three variants; animated meshes/vertices
# remain private to each horse. This avoids rebuilding thousands of weights
# when returning to camp, opening the armoury, or starting the next match.
static var _rest_templates: Dictionary = {}
const REST_FIELDS = ["source_points", "uvs", "indices", "weights", "rest_points", "neck_weights", "head_weights", "tail_weights", "tail_bends", "hind_weights", "fore_weights", "hind_influences", "fore_influences", "hind_single", "fore_single", "hind_rigid_indices", "hind_rigid_sources", "fore_rigid_indices", "fore_rigid_sources", "deformed_indices"]
var deformed_indices = PackedInt32Array()
# Exact repeated-pose reuse only; no angle quantization or dropped animation frames.
var last_deformation: Array = []
var deformation_uploads = 0
var deformation_reuses = 0

func _init(limb: String = "") -> void:
	limb_name = limb
	if _rest_templates.has(limb):
		for field in REST_FIELDS: set(field,_rest_templates[limb][field])
		vertices = rest_points.duplicate()
		_create_mesh()
		return
	var bounds = SOURCE_BOUNDS
	var columns = COLUMNS
	var rows = ROWS
	if limb.is_empty(): columns += 1 # two coincident vertices at the tail gap
	if not limb.is_empty():
		# Far legs use the same coat and joint landmarks. Their top cut is
		# buried under the trunk; no separate circular socket is visible.
		bounds = Rect2(269,370,285,625) if limb=="hind" else Rect2(950,430,185,565)
		columns = 18
		rows = 32
	for row in range(rows+1):
		for column in range(columns+1):
			var source = bounds.position+bounds.size*Vector2(float(column)/columns,float(row)/rows)
			if limb.is_empty():
				var split = tail_seam_x(source.y)
				# Duplicate the transparent seam. Interpolating a tail vertex and
				# a hock vertex inside one triangle stretched coat pixels into
				# alternating teeth when the leg crossed behind the tail.
				if column<=TAIL_SPLIT_COLUMN:
					source.x = lerpf(bounds.position.x,split,float(column)/TAIL_SPLIT_COLUMN)
				else:
					source.x = lerpf(split,bounds.end.x,float(column-TAIL_SPLIT_COLUMN-1)/(columns-TAIL_SPLIT_COLUMN-1))
			source_points.append(source)
			uvs.append(source/SOURCE_TEXTURE_SIZE)
			vertices.append(rest_point(source))
			rest_points.append(rest_point(source))
			hind_weights.append(_limb_weights(source,HIND))
			fore_weights.append(_limb_weights(source,FORE))
			hind_influences.append(_active_influences(hind_weights[-1]))
			fore_influences.append(_active_influences(fore_weights[-1]))
			hind_single.append(hind_influences[-1][0] if hind_influences[-1].size()==1 and hind_weights[-1][hind_influences[-1][0]]==1.0 else -1)
			fore_single.append(fore_influences[-1][0] if fore_influences[-1].size()==1 and fore_weights[-1][fore_influences[-1][0]]==1.0 else -1)
			# The tail and the hock are close in the plate but separated by
			# transparent pixels. A broad X blend incorrectly pinned the back
			# edge of the hock to the tail, stretching it into a triangular flap.
			var tail_boundary = tail_seam_x(source.y)
			var tail_weight = (1.0-smoothstep(tail_boundary-6,tail_boundary+6,source.x))*smoothstep(340,470,source.y)
			if limb.is_empty() and source.y>420:
				tail_weight = smoothstep(340,470,source.y) if column<=TAIL_SPLIT_COLUMN else 0.0
			var neck_weight = smoothstep(0,.85,(source-NECK_BASE).dot(POLL-NECK_BASE)/(POLL-NECK_BASE).length_squared())*smoothstep(860,1000,source.x)
			neck_weights.append(neck_weight if limb.is_empty() else 0.0)
			head_weights.append(head_weight(source) if limb.is_empty() else 0.0)
			tail_weights.append(tail_weight if limb.is_empty() else 0.0)
			tail_bends.append(smoothstep(340,930,source.y))
			var hind = (1.0-smoothstep(520,640,source.x))*smoothstep(390,620,source.y)*(1.0-tail_weight)
			var fore = smoothstep(900,965,source.x)*(1.0-smoothstep(1130,1200,source.x))*smoothstep(440,610,source.y)
			if not limb.is_empty():
				# Far thighs share the fixed croup/shoulder at their buried root.
				# Rotating the whole copied haunch produced a broad orange flap.
				hind = smoothstep(420,620,source.y) if limb=="hind" else 0.0
				fore = smoothstep(450,610,source.y) if limb=="fore" else 0.0
			weights.append(Vector3(1.0-hind-fore,hind,fore))
	var far_hind_polygon = PackedVector2Array(FAR_HIND_POLYGON)
	var far_fore_polygon = PackedVector2Array(FAR_FORE_POLYGON)
	var tail_indices = PackedInt32Array()
	for row in range(rows):
		for column in range(columns):
			if limb.is_empty() and column==TAIL_SPLIT_COLUMN: continue
			var a = row*(columns+1)+column
			var b = a+1
			var c = a+columns+1
			for triangle in [[a,b,c],[b,c+1,c]]:
				var center = (source_points[triangle[0]]+source_points[triangle[1]]+source_points[triangle[2]])/3.0
				if limb=="hind" and not Geometry2D.is_point_in_polygon(center,far_hind_polygon):
					continue
				if limb=="fore" and not Geometry2D.is_point_in_polygon(center,far_fore_polygon):
					continue
				if limb.is_empty() and column<TAIL_SPLIT_COLUMN:
					tail_indices.append_array(PackedInt32Array(triangle))
				else:
					indices.append_array(PackedInt32Array(triangle))
	# Draw the whole tail behind the near leg. Row-by-row triangle ordering
	# alternated tail and white sock at crossings, producing a comb pattern.
	indices = tail_indices+indices
	for bone in range(5):
		hind_rigid_indices.append(PackedInt32Array());hind_rigid_sources.append(PackedVector2Array())
		fore_rigid_indices.append(PackedInt32Array());fore_rigid_sources.append(PackedVector2Array())
	for i in range(source_points.size()):
		# Native packed-array transforms for fully rigid limb patches. Keep
		# every original vertex; joint/coat blend vertices still use the exact
		# original weighted path below. These groups are immutable rest data.
		if weights[i].y==1.0 and weights[i].x==0.0 and weights[i].z==0.0 and hind_single[i]>=0:
			var bone=hind_single[i]
			var ids=hind_rigid_indices[bone];ids.append(i);hind_rigid_indices[bone]=ids
			var points=hind_rigid_sources[bone];points.append(source_points[i]);hind_rigid_sources[bone]=points
			continue
		if weights[i].z==1.0 and weights[i].x==0.0 and weights[i].y==0.0 and fore_single[i]>=0:
			var bone=fore_single[i]
			var ids=fore_rigid_indices[bone];ids.append(i);fore_rigid_indices[bone]=ids
			var points=fore_rigid_sources[bone];points.append(source_points[i]);fore_rigid_sources[bone]=points
			continue
		if neck_weights[i]>0 or head_weights[i]>0 or tail_weights[i]>0 or weights[i].y>0 or weights[i].z>0:
			deformed_indices.append(i)
	if limb in ["","hind","fore"]:
		var rest: Dictionary = {}
		for field in REST_FIELDS: rest[field]=get(field)
		_rest_templates[limb]=rest
	_create_mesh()

func _create_mesh() -> void:
	last_deformation.clear()
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	previous_mesh137=ArrayMesh.new()
	for target in [mesh,previous_mesh137]:
		_surface137(target,arrays)

static func _surface137(target:ArrayMesh,arrays:Array)->void:
	target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_FLAG_USE_2D_VERTICES|Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
	target.custom_aabb=AABB(Vector3(-320,-330,-1),Vector3(650,440,2))

static func rest_point(source: Vector2) -> Vector2:
	return Surface.rest_point(source)

static func tail_seam_x(y: float) -> float:
	# Measured alpha corridor of the shared 1536x1024 plate; all four coats
	# have identical silhouettes. The branch only separates below the root.
	var knots = [Vector2(340,293),Vector2(420,270),Vector2(450,270),Vector2(470,276),Vector2(500,284),Vector2(550,300),Vector2(600,305),Vector2(650,290),Vector2(680,275),Vector2(750,265),Vector2(850,260),Vector2(994,240)]
	for i in range(1,knots.size()):
		if y<=knots[i].x:
			return lerpf(knots[i-1].y,knots[i].y,clampf((y-knots[i-1].x)/(knots[i].x-knots[i-1].x),0,1))
	return knots[-1].y

static func bone_point(source: Vector2, source_a: Vector2, source_b: Vector2, a: Vector2, b: Vector2, width_scale: float = COAT_WIDTH_SCALE) -> Vector2:
	var source_axis = (source_b-source_a).normalized()
	var source_side = Vector2(-source_axis.y,source_axis.x)
	var axis = (b-a).normalized()
	var side = Vector2(-axis.y,axis.x)
	var along = (source-source_a).dot(source_axis)
	var across = (source-source_a).dot(source_side)
	return a+axis*along*a.distance_to(b)/source_a.distance_to(source_b)+side*across*width_scale

static func limb_point(source: Vector2, anchors: Array, pose: Dictionary) -> Vector2:
	var transforms = _limb_transforms(anchors,pose)
	var blend = _limb_weights(source,anchors)
	var point = Vector2.ZERO
	for k in range(blend.size()):
		point += transforms[k]*source*blend[k]
	return point

static func _limb_weights(source: Vector2, anchors: Array) -> PackedFloat32Array:
	var first: Vector2 = anchors[1]-anchors[0]
	var second: Vector2 = anchors[2]-anchors[1]
	var third: Vector2 = anchors[3]-anchors[2]
	var fourth: Vector2 = anchors[4]-anchors[3]
	var a = smoothstep(.76,1.12,(source-Vector2(anchors[0])).dot(first)/first.length_squared())
	var b = smoothstep(.80,1.12,(source-Vector2(anchors[1])).dot(second)/second.length_squared())
	var c = smoothstep(.82,1.10,(source-Vector2(anchors[2])).dot(third)/third.length_squared())
	# The hoof capsule is rigid: a short blend just at the coronet band.
	var d = smoothstep(.86,1.04,(source-Vector2(anchors[3])).dot(fourth)/fourth.length_squared())
	return PackedFloat32Array([(1-a)*(1-b)*(1-c)*(1-d),a*(1-b)*(1-c)*(1-d),b*(1-c)*(1-d),c*(1-d),d])

static func _active_influences(blend: PackedFloat32Array) -> PackedInt32Array:
	# Source-space weights never change. Preserve summation order while omitting
	# zero-weight transforms; do not simplify the mesh or animate fewer joints.
	var active = PackedInt32Array()
	for index in range(blend.size()):
		if blend[index]>0.0: active.append(index)
	return active

static func _bone_transform(source_a: Vector2, source_b: Vector2, a: Vector2, b: Vector2, width: float) -> Transform2D:
	var source_axis = (source_b-source_a).normalized()
	var source_side = Vector2(-source_axis.y,source_axis.x)
	var direction = (b-a).normalized()
	var axis = direction*a.distance_to(b)/source_a.distance_to(source_b)
	var side = Vector2(-direction.y,direction.x)*width
	var x = axis*source_axis.x+side*source_side.x
	var y = axis*source_axis.y+side*source_side.y
	return Transform2D(x,y,a-x*source_a.x-y*source_a.y)

static func _limb_transforms(anchors: Array, pose: Dictionary) -> Array[Transform2D]:
	# Older pose dictionaries without a coronet split the distal vector at the
	# coronet's rest fraction, which reproduces the former rigid segment.
	var coronet: Vector2 = pose.get("coronet",Vector2(pose.ankle).lerp(pose.foot,_coronet_fraction(anchors)))
	return [_bone_transform(anchors[0],anchors[1],pose.hip,pose.proximal,SCALE),
		_bone_transform(anchors[1],anchors[2],pose.proximal,pose.knee,SCALE),
		_bone_transform(anchors[2],anchors[3],pose.knee,pose.ankle,SCALE),
		_bone_transform(anchors[3],anchors[4],pose.ankle,coronet,SCALE),
		_bone_transform(anchors[4],anchors[5],coronet,pose.foot,SCALE)]

static func _coronet_fraction(anchors: Array) -> float:
	var distal: Vector2 = anchors[5]-anchors[3]
	return clampf((Vector2(anchors[4])-Vector2(anchors[3])).dot(distal)/distal.length_squared(),0.0,1.0)

static func neck_point(source: Vector2, body_pose: Dictionary) -> Vector2:
	return Surface.neck_point(source,body_pose)

static func head_weight(source: Vector2) -> float:
	return Surface.head_weight(source)

static func head_transform(body_pose: Dictionary) -> Transform2D:
	return Surface.head_transform(body_pose)

static func muzzle_point(body_pose: Dictionary) -> Vector2:
	return neck_point(MUZZLE,body_pose)

func update(body_pose: Dictionary, hind_pose: Dictionary, fore_pose: Dictionary) -> void:
	var trace_started=preload("res://scripts/core/frame_trace099.gd").begin()
	var rigid_pose: Transform2D = Transform2D(float(body_pose.pitch),Vector2.ZERO)
	rigid_pose.origin = PIVOT+Vector2(body_pose.offset)-rigid_pose.basis_xform(PIVOT)
	if caparison!=null:cloth_pose=body_pose
	var hind: Array[Transform2D] = []
	var fore: Array[Transform2D] = []
	if limb_name!="fore":hind=_limb_transforms(HIND,hind_pose)
	if limb_name!="hind":fore=_limb_transforms(FORE,fore_pose)
	# Read pose data once per mesh, not once per neck/tail vertex. Tail bend
	# weights depend only on source coordinates and are baked in _init.
	var neck_angle: float = float(body_pose.neck)
	var neck_offset: Vector2 = Vector2(body_pose.neck_offset)
	var tail_angle: float = float(body_pose.tail)
	var neck_pivot: Vector2 = rest_point(NECK_BASE)
	var tail_pivot: Vector2 = rest_point(TAIL_ROOT)
	var head_pose: Transform2D = head_transform(body_pose)
	# Far-leg templates have zero neck/head/tail and opposite-limb weights.
	# Unrelated head motion must not invalidate an identical leg mesh.
	var deformation = [rigid_pose,hind,fore,neck_angle,neck_offset,tail_angle,head_pose] if limb_name.is_empty() else [rigid_pose,hind,fore]
	if deformation==last_deformation:
		deformation_reuses+=1
		preload("res://scripts/core/frame_trace099.gd").measure("horse_skin",trace_started)
		return
	last_deformation=deformation
	deformation_uploads+=1
	# Native packed-array transform for rigid vertices; full deformation is
	# still evaluated for every affected vertex at every displayed frame.
	vertices = rigid_pose*rest_points
	if limb_name!="fore":_update_rigid_groups(hind,hind_rigid_sources,hind_rigid_indices)
	if limb_name!="hind":_update_rigid_groups(fore,fore_rigid_sources,fore_rigid_indices)
	for i in deformed_indices:
		var source: Vector2 = source_points[i]
		var weight: Vector3 = weights[i]
		var rest: Vector2 = rest_points[i]
		var neck_weight: float = neck_weights[i]
		if neck_weight>0:
			rest = neck_pivot+(rest-neck_pivot).rotated(neck_angle*neck_weight)+neck_offset*neck_weight
		if head_weights[i]>0:
			rest = rest.lerp(head_pose*rest_points[i],head_weights[i])
		var tail_weight: float = tail_weights[i]
		if tail_weight>0:
			rest = rest.lerp(tail_pivot+(rest-tail_pivot).rotated(tail_angle*tail_bends[i]),tail_weight)
		var point: Vector2 = (rigid_pose*rest)*weight.x
		if weight.y>0.0:
			var limb: Vector2 = Vector2.ZERO
			if hind_single[i]>=0:
				limb = hind[hind_single[i]]*source
			else:
				var blend: PackedFloat32Array = hind_weights[i]
				for bone in hind_influences[i]:
					limb += (hind[bone]*source)*blend[bone]
			point += limb*weight.y
		if weight.z>0.0:
			var limb: Vector2 = Vector2.ZERO
			if fore_single[i]>=0:
				limb = fore[fore_single[i]]*source
			else:
				var blend: PackedFloat32Array = fore_weights[i]
				for bone in fore_influences[i]:
					limb += (fore[bone]*source)*blend[bone]
			point += limb*weight.z
		vertices[i] = point
	# Only the vertex buffer changes. UVs, topology, material and source bitmap
	# stay fixed; two horses do not allocate thousands of draw calls per frame.
	var next:=previous_mesh137
	previous_mesh137=mesh
	mesh=next
	mesh.surface_update_vertex_region(0,0,vertices.to_byte_array())
	preload("res://scripts/core/frame_trace099.gd").measure("horse_skin",trace_started)

func _update_rigid_groups(transforms: Array[Transform2D], sources: Array[PackedVector2Array], groups: Array[PackedInt32Array]) -> void:
	for bone in range(transforms.size()):
		if groups[bone].is_empty():continue
		var mapped: PackedVector2Array=transforms[bone]*sources[bone]
		var ids: PackedInt32Array=groups[bone]
		for index in range(ids.size()):vertices[ids[index]]=mapped[index]

static func coat_texture(key: String) -> Texture2D:
	var name = key if key=="donkey" or COAT_KEYS.has(key) else "bay"
	if _coat_cache.has(name):
		var hit=_coat_cache[name]
		_coat_cache.erase(name)
		_coat_cache[name]=hit
		return hit
	# Standard lossless import with mipmaps; the CanvasTexture only overrides
	# the filter for the coat, the rider keeps the canvas's nearest filter.
	var path = "res://assets/art/commons139/donkey.png" if name=="donkey" else COAT_DIR+name+".png"
	var source = load(path) as Texture2D
	if source==null:
		push_error("Horse coat missing: "+path)
		return null
	var texture = CanvasTexture.new()
	texture.diffuse_texture = source
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Active skins keep their own references. Do not pin the entire stable
	# after a player browses the armoury.
	if _coat_cache.size()>=2:_coat_cache.erase(_coat_cache.keys()[0])
	_coat_cache[name] = texture
	return texture

func set_coat(key: String) -> void:
	coat = coat_texture(key)

## EQUIP-066: caparison cloth painted in the same UV space as the coats
## (tools/caparison_v066.gd). The neck follows its anchor; the skirt hangs free.
const CAPARISON_DIR = "res://assets/art/caparison066/"
const CLOTH_LIMIT132 = 4
static var compact141=false

static func trim141()->void:
	_coat_cache.clear()
	_caparison_cache.clear()

static var _caparison_cache: Dictionary = {}
var caparison: Texture2D = null

static func caparison_texture(style: String, design: String) -> Texture2D:
	if style.is_empty() or style=="none":
		return null
	var name = "%s_%s" % [style,design]
	if _caparison_cache.has(name):
		# Retain recently accessed designs. Active skins own a strong
		# reference, so eviction never removes a cloth that is on screen.
		var hit:Texture2D=_caparison_cache[name]
		_caparison_cache.erase(name)
		_caparison_cache[name]=hit
		return hit
	var path = CAPARISON_DIR+name+".png"
	if not ResourceLoader.exists(path):
		return null
	while _caparison_cache.size()>=(2 if compact141 else CLOTH_LIMIT132):
		_caparison_cache.erase(_caparison_cache.keys()[0])
	var texture = CanvasTexture.new()
	texture.diffuse_texture = load(path) as Texture2D
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_caparison_cache[name] = texture
	return texture

# Cloth uses the painted plate's UVs. Only the lower skirt has slack. The
# saddle and neck are pinned; fore/hind limb skinning never drives the hem.
var cloth_uv := PackedVector2Array()
var cloth_points := PackedVector2Array()
var cloth_indices := PackedInt32Array()
var cloth_drag := 0.0
var cloth_velocity := 0.0
var cloth_weight := 1.0
var cloth_wave := 0.0
var cloth_phase := 0.0
var cloth_pose: Dictionary = {}
# UV-derived values are fixed for a given cloth grid. Preserve the original
# UV round trip, double-precision weights and operation order at the seam.
var cloth_rest136:=PackedVector2Array()
var cloth_neck136:=PackedFloat64Array()
var cloth_head136:=PackedFloat64Array()
var cloth_slack136:=PackedFloat64Array()
var cloth_phase136:=PackedFloat64Array()
var cloth_waves136:=PackedVector2Array()

func _prepare_cloth()->void:
	if not cloth_uv.is_empty():return
	for row in range(7):
		for col in range(13):
			var source := Vector2(64+col*104,8+row*111)
			cloth_uv.append(source/SOURCE_TEXTURE_SIZE)
			cloth_points.append(Vector2.ZERO)
			var point:=cloth_uv[-1]*SOURCE_TEXTURE_SIZE
			cloth_rest136.append(rest_point(point))
			cloth_neck136.append(Surface.neck_weight(point))
			cloth_head136.append(head_weight(point))
			cloth_slack136.append(smoothstep(420,640,point.y)*lerpf(1.0,.48,smoothstep(320,1130,point.x)))
			if row==0:
				cloth_phase136.append((1120-point.x)*.0055)
				cloth_waves136.append(Vector2.ZERO)
			if row<6 and col<12:
				var i := row*13+col
				cloth_indices.append_array(PackedInt32Array([i,i+1,i+13,i+1,i+14,i+13]))

func advance_cloth(delta:float, speed:float, drive:float, phase:float)->void:
	if caparison==null:return
	cloth_phase=phase
	cloth_wave=smoothstep(35.0,500.0,speed)
	var target := (7.5*cloth_wave+3.5*clampf(drive,-1,1))*cloth_weight
	var remaining := clampf(delta,0,.12)
	while remaining>.00001:
		var step := minf(remaining,1.0/120)
		cloth_velocity+=((target-cloth_drag)*76.0-cloth_velocity*13.0)*step
		cloth_drag+=cloth_velocity*step
		remaining-=step

func cloth_offset(source:Vector2)->Vector2:
	var slack := smoothstep(420,640,source.y)
	var free_end := lerpf(1.0,.48,smoothstep(320,1130,source.x))
	var ripple := sin(cloth_phase-(1120-source.x)*.0055)*cloth_wave*cloth_weight
	return slack*free_end*Vector2(-cloth_drag+1.8*ripple,-.32*cloth_drag+3.8*ripple)

func set_caparison(style: String, design: String) -> void:
	caparison = caparison_texture(style,design)
	cloth_weight = 1.2 if style=="linen" else (.68 if style=="velvet" else 1.0)
	if caparison!=null:_prepare_cloth()

func _cloth_vertices136()->void:
	var pivot:=rest_point(NECK_BASE)
	var head:=head_transform(cloth_pose)
	var neck_angle:float=cloth_pose.neck
	var neck_offset:Vector2=cloth_pose.neck_offset
	var pitch:float=cloth_pose.pitch
	var offset:Vector2=cloth_pose.offset
	# Wave phase is shared only down a column. The hem still moves at
	# every displayed pose, with independent per-vertex slack.
	for column in range(cloth_phase136.size()):
		var ripple:=sin(cloth_phase-cloth_phase136[column])*cloth_wave*cloth_weight
		cloth_waves136[column]=Vector2(-cloth_drag+1.8*ripple,-.32*cloth_drag+3.8*ripple)
	for i in range(cloth_points.size()):
		var rest:=cloth_rest136[i]
		var weight:=cloth_neck136[i]
		var local:=pivot+(rest-pivot).rotated(neck_angle*weight)+neck_offset*weight
		if cloth_head136[i]>0.0:local=local.lerp(head*rest,cloth_head136[i])
		var point:=PIVOT+(local-PIVOT).rotated(pitch)+offset
		cloth_points[i]=point+cloth_slack136[i]*cloth_waves136[i%cloth_waves136.size()]

# Dynamic 13 × 7 cloth. Keep UVs, indices, colour and every deforming
# vertex. Allocate only on a clothed horse and reuse through style changes.
func _upload_cloth137()->ArrayMesh:
	if cloth_pair137.is_empty():
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=cloth_points
		arrays[Mesh.ARRAY_TEX_UV]=cloth_uv
		arrays[Mesh.ARRAY_INDEX]=cloth_indices
		for slot in range(2):
			var target:=ArrayMesh.new()
			_surface137(target,arrays)
			cloth_pair137.append(target)
		return cloth_pair137[0]
	cloth_slot137=1-cloth_slot137
	var next:=cloth_pair137[cloth_slot137]
	next.surface_update_vertex_region(0,0,cloth_points.to_byte_array())
	return next

func draw(canvas: CanvasItem, tint: Color) -> void:
	canvas.draw_mesh(mesh,coat,Transform2D.IDENTITY,tint)
	if caparison!=null and not cloth_pose.is_empty():
		_cloth_vertices136()
		canvas.draw_mesh(_upload_cloth137(),caparison,Transform2D.IDENTITY,tint)
