extends RefCounted
const THIGH_SAMPLES123=[.35,.65,1.0]
var thigh_hull123:=PackedVector2Array()
var chest_max_y135:float
var chest_radius135:float
var trunk_separating_reference126 := 0
var trunk_separating_edge126 := -1
var thigh_normals123:=PackedVector2Array()
var thigh_length123:float=0.0
var trunk_hull123:=PackedVector2Array()
var trunk_normals123:=PackedVector2Array()
var trunk_length123:float=0.0
var trunk_impulse123:float=0.0
var trunk_vector123=Vector2.ZERO
var thigh_normal_impulse123:float=0.0
var thigh_normal_vector123=Vector2.ZERO
var latest_ground_contact123:Dictionary={}
var skin_vertices216:=PackedVector2Array()
var mounted_torso_control122=false
## PHYS-114 body extended by PHYS-115 to riding and loss of saddle support.
## Chest and pelvis are rigid bodies joined at the waist; nine mass points
## form head/arm/leg chains. Finite muscles, passive coupled tissue, joint
## limits and unilateral contacts govern motion. The strapped shield has
## its own angular inertia. Boots and helmet rotate with their bone chains.
##
## Fixed 120 game-Hz; two riding or four free-body PBD substeps. Rendering and hit anchors read
## this same body. Drawing restores exact captured bone lengths without
## replacing the underlying state. Contact/strain-rate projection is a
## numerical approximation, not fully energy-conserving XPBD or a medical
## model. Production riding bodies disable the legacy airborne guide; there
## is no random pose, imposed final posture or timed freeze in that path.

const GRAVITY = 900.0
const SkinRig115 = preload("res://scripts/core/rider_rig115.gd")
const SUBSTEPS = 2
# A reflex can swing a limb fast, but not faster than a person can: the
# first uncapped muscle closed a 2 rad error at ~45 rad/s and flung arms.
const MUSCLE_MAX_SPEED = 7.0
const FRICTION = .25
const SHIELD_FRICTION = .22
const SHIELD_ROLL_MAX = 1.50
const SHIELD_ROLL_RATE = 2.6
const SHIELD_STRAP_SOFT117 = 1.45
var shield_ground_roll117:float=0.0
const LANDING_THUD = .35
const EXTENSION_PUSH = 2.5
const AIR_DRAG = .12
const JOINT_DAMPING = 2.6
const MUSCLE_RATE = 55.0
const MAX_SPEED = 1500.0
# Passive angular resistance bounds strain rate; applied to physical joints,
# not only to a smoothed rendering pose. Units: radians per game second.
const JOINT_RATE115 = {"shoulder":5.5,"elbow":5.5,"hip":5.0,"knee":6.0}
# Combined chest-to-pelvis flexion is broader than the commanded riding lean.
# The old .90 stop held a relaxed chest above the floor on folded legs.
# 1.15 rad is a game-scale combined-trunk envelope; finite passive resistance
# still starts at .68 and active control targets/rates remain unchanged.
const SPINE_RANGE115 = Vector2(-.55,1.15)
const SPINE_RATE115 = 3.5

# Immutable joint registration is compiled once. Public dictionaries remain
# available to geometry/QA readers; the hot solver avoids string-key lookup
# in every one of its contact iterations.
class Bone115:
	var rooted: bool
	var pelvic: bool
	var a: int
	var b: int
	var local: Vector2
	var length: float

class Joint115:
	var name: String
	var kind: String
	var kind_code116:int
	var child: int
	var parent: int
	var rooted: bool
	var pelvic: bool
	var local: Vector2
	var lo: float
	var hi: float
	var maximum_rate: float
	var active_target115: bool
	var target115: float
	var strength115: float
	var soft_end116:float
	var soft_start116:float
	var stiffness116:float
	var torque116:float
	var active_torque116:float

enum {ELBOW_L, HAND_L, ELBOW_R, HAND_R, KNEE_N, ANKLE_N, KNEE_F, ANKLE_F, HEAD, COUNT}
const HINGE_AXES115 = [Vector2.RIGHT,Vector2.DOWN]
const FLOOR_PARTICLES115 = [ELBOW_L,HAND_L,ELBOW_R,HAND_R,KNEE_N,KNEE_F]
const Load152=preload("res://scripts/core/lance_load152.gd")
const SHOULDER_ANCHORS115 = ["shoulder_l","shoulder_r"]
const SHOULDER_PARTS115 = ["left_shoulder","right_shoulder"]
const PARTICLE_NAMES = ["left_elbow","left_hand","right_elbow","right_hand","near_thigh","near_shin","far_thigh","far_shin","head"]

# Anatomical ranges in the rider's facing frame (radians). See _flex().
# Overhead reach includes the shoulder blade (about 186 deg); at 175 deg an arm
# thrown overhead was held off the floor by the stop with its shield raised.
const RANGES = {"shoulder":Vector2(-1.20,3.25),"elbow":Vector2(0.0,2.60),"hip":Vector2(-.45,2.15),"knee":Vector2(0.0,2.60)}

var facing: int = 1
var ground: float = 0.0
var age: float = 0.0
# Rigid torso.
var x: Vector2 = Vector2.ZERO
var x_prev: Vector2 = Vector2.ZERO
var v: Vector2 = Vector2.ZERO
var theta: float = 0.0
var theta_prev: float = 0.0
var omega: float = 0.0
var mass: float = 40.0
var inertia: float = 45000.0
var down0: Vector2 = Vector2.DOWN
var corners: PackedVector2Array = PackedVector2Array()
var anchors: Dictionary = {}
# A separate pelvis shares a waist hinge with the chest. A rigid chest/hip
# block could balance a limp body on folded knees through its hip stop.
var pelvis_x: Vector2 = Vector2.ZERO
var pelvis_prev: Vector2 = Vector2.ZERO
var pelvis_v: Vector2 = Vector2.ZERO
var pelvis_theta: float = 0.0
var pelvis_theta_prev: float = 0.0
var pelvis_omega: float = 0.0
var pelvis_mass: float = 18.0
var pelvis_inertia: float = 4500.0
var pelvis_down0: Vector2 = Vector2.DOWN
var pelvis_anchors: Dictionary = {}
var pelvis_corners: PackedVector2Array = PackedVector2Array()
var pelvis_initial: Vector2 = Vector2.ZERO
var waist_chest: Vector2 = Vector2.ZERO
var waist_pelvis: Vector2 = Vector2.ZERO
var spine_range: Vector2 = SPINE_RANGE115
var spine_captured: float = 0.0
# Mass points.
var p: PackedVector2Array = PackedVector2Array()
var prev: PackedVector2Array = PackedVector2Array()
var vel: PackedVector2Array = PackedVector2Array()
var inv_mass: PackedFloat32Array = PackedFloat32Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var bones: Array = []
var fast_bones115: Array[Bone115] = []
var joints: Array = []
var fast_joints115: Array[Joint115] = []
var previous_flex115 := PackedFloat32Array()
var posterior_pairs115: Array = []
var neck0: float = 0.0
var neck_limit: float = .34
# Rigid extensions: [segment start, segment end, offset from end, angle0].
var extensions: Dictionary = {}
# Muscles.
var conscious: bool = true
var tone: float = 0.0
var targets: Dictionary = {}
var brace_direction: Vector2 = Vector2(-.45,1.0)
var grounded_age: float = -1.0
# Contact bookkeeping (per completed step).
var contacts: Dictionary = {}
var collect_ground_feedback117 = false
var ground_feedback117: Dictionary = {}
var core_contact: bool = false
var torso_contact: bool = false
var chest_contact115: bool = false
var pelvis_contact115: bool = false
var touching: PackedByteArray = PackedByteArray()
var shield_roll: float = 0.0
# The shield has rotational inertia about its hand strap. In 2.5D the
# projected forearm can turn while the forearm/wrist adjusts the shield face.
# Locking the face rigidly to the projected forearm inverted a low guard.
var shield_theta115: float = 0.0
var shield_previous115: float = 0.0
var shield_strap_previous115: float = 0.0
# Neutral strap relation in capture coordinates. Older stored bodies omit
# this field and retain their original zero reference and trajectories.
var shield_rest_reference122: float = 0.0
var shield_omega115: float = 0.0
var shield_inertia115: float = 3000.0
var shield_mass115: float = 3.0
var shield_centre115: Vector2 = Vector2.ZERO
var feet115: Dictionary = {}
var thudded: bool = false
var trunk_speed: float = 0.0
var trunk_turn: float = 0.0
var trunk_drift: Vector2 = Vector2.ZERO
var trunk_spin: float = 0.0
var last_x: Vector2 = Vector2.ZERO
var last_theta: float = 0.0
var has_last: bool = false
var guide_angle: float = 0.0
var guide_strength: float = 0.0
var rear_release155:float=-1.0
var rear_load155:float=0.0
var shield_axis0: Vector2 = Vector2.RIGHT
var torso_reach: float = 0.0
# 0..1 extra energy loss once a body lies on the floor (armour, cloth and
# flesh absorb; the fall must come to rest rather than rock for seconds).
var rest: float = 0.0
# Legacy diagnostic field, retained for old snapshots. Floor dissipation
# now affects only the actual contacting body/limb, never every loose part.
var rest_all: bool = false
# Floor contact couples the waist, two legs and the strapped shield. Five
# sweeps left enough residual to prop the trunk on a straight arm or make a
# resting pelvis creep sideways. Forward/backward sweeps carry endpoint
# contacts back to the trunk; ten resolves these chains without changing
# the two-sweep mounted/airborne budget.
var contact_iterations115: int = 10
# Optional riding contacts. Values only: the solver never retains its owner.
var support_contacts115: Dictionary = {}
# Also bounds compatibility captures and standalone bodies. An empty map
# made their reflex motors effectively infinite while mounted bodies had
# finite muscle torque, producing different landings from the same anatomy.
var motor_torque115: Dictionary = {"shoulder":1800000.0,"elbow":1500000.0,"hip":3500000.0,"knee":2400000.0,"spine":8000000.0,"neck":450000.0}
var motor_step115: float = 0.0
var chest_initial123: Vector2 = Vector2.ZERO

static func wrap_angle(angle: float) -> float:
	return wrapf(angle,-PI,PI)

func af(vector: Vector2) -> float:
	# Angle in the facing frame, where the rider faces +x and y points down.
	return atan2(vector.y,vector.x*facing)

func anchor(name: String) -> Vector2:
	if pelvis_anchors.has(name):
		return pelvis_x+Vector2(pelvis_anchors[name]).rotated(pelvis_theta)
	return x+Vector2(anchors[name]).rotated(theta)

func anchor_previous(name: String) -> Vector2:
	if pelvis_anchors.has(name):
		return pelvis_prev+Vector2(pelvis_anchors[name]).rotated(pelvis_theta_prev)
	return x_prev+Vector2(anchors[name]).rotated(theta_prev)

func anchor_velocity(name: String) -> Vector2:
	var r: Vector2 =anchor(name)-(pelvis_x if pelvis_anchors.has(name) else x)
	return (pelvis_v if pelvis_anchors.has(name) else v)+Vector2(-r.y,r.x)*(pelvis_omega if pelvis_anchors.has(name) else omega)

func hip_down_axis() -> Vector2:
	return pelvis_down0.rotated(pelvis_theta)

func spine_flex() -> float:
	return facing*wrapf(down0.rotated(theta).angle()-pelvis_down0.rotated(pelvis_theta).angle(),-PI,PI)

func down_axis() -> Vector2:
	return down0.rotated(theta)

func end_position(end) -> Vector2:
	return anchor(end) if end is String else p[end]

## Build from world-space capture data. Every point must be in world space.
func build(data: Dictionary) -> void:
	facing = int(data.facing)
	shield_rest_reference122=float(data.get("shield_rest_reference122",0.0))
	ground = float(data.ground)
	mass = float(data.torso_mass)
	x = data.com
	x_prev = x
	v = data.com_velocity
	omega = float(data.angular_velocity)
	theta = 0.0
	theta_prev = 0.0
	down0 = Vector2(data.down).normalized()
	var size: Vector2 = data.get("torso_size",Vector2(76,88))
	inertia = mass*(size.x*size.x+size.y*size.y)/12.0
	corners = PackedVector2Array()
	for point in data.corners:
		corners.append(Vector2(point)-x)
	for name in data.anchors:
		anchors[name] = Vector2(data.anchors[name])-x
	pelvis_x=(Vector2(data.anchors.hip_n)+Vector2(data.anchors.hip_f))*.5
	pelvis_initial=pelvis_x
	pelvis_prev=pelvis_x
	pelvis_theta=0.0
	pelvis_theta_prev=0.0
	pelvis_mass=float(data.get("pelvis_mass",18.0))
	mass=mass-pelvis_mass
	assert(mass>0.0,"MASS123 capture must leave positive chest mass")
	inertia=mass*(size.x*size.x+size.y*size.y*.60)/12.0
	pelvis_inertia=pelvis_mass*(42.0*42.0+32.0*32.0)/12.0
	pelvis_down0=Vector2(data.get("pelvis_down",Vector2.DOWN)).normalized()
	pelvis_omega=omega
	var pelvis_arm: Vector2 =pelvis_x-x
	pelvis_v=v+Vector2(-pelvis_arm.y,pelvis_arm.x)*omega
	for name in ["hip_n","hip_f"]:
		pelvis_anchors[name]=Vector2(data.anchors[name])-pelvis_x
	var waist: Vector2 =Vector2(data.get("waist",pelvis_x-down0*25.0))
	waist_chest=waist-x
	waist_pelvis=waist-pelvis_x
	spine_captured=spine_flex()
	spine_range=Vector2(minf(SPINE_RANGE115.x,spine_captured-.02),maxf(SPINE_RANGE115.y,spine_captured+.02))
	# The source's lower outline belongs to the pelvis, not the chest plate.
	var upper_corners: PackedVector2Array =PackedVector2Array()
	for corner in corners:
		var world: Vector2 =x+corner
		if (world-waist).dot(down0)>0.0:
			pelvis_corners.append(world-pelvis_x)
		else:
			upper_corners.append(corner)
	corners=upper_corners
	# The capture describes the aggregate chest+pelvis, not the chest alone.
	# Preserve its COM, rigid velocity field and total inertia while splitting.
	# Rebase local registration only; all captured world points stay in place.
	var compound_com123:Vector2=data.com
	var compound_v123:Vector2=data.com_velocity
	var pelvis_offset123:Vector2=pelvis_x-compound_com123
	var chest_offset123:Vector2=-pelvis_offset123*pelvis_mass/mass
	x=compound_com123+chest_offset123
	x_prev=x
	chest_initial123=x
	v=compound_v123+Vector2(-chest_offset123.y,chest_offset123.x)*omega
	inertia=float(data.torso_mass)*(size.x*size.x+size.y*size.y)/12.0-pelvis_inertia-mass*chest_offset123.length_squared()-pelvis_mass*pelvis_offset123.length_squared()
	assert(inertia>0.0,"MASS123 compound inertia cannot support this split")
	for name in anchors:anchors[name]=Vector2(anchors[name])-chest_offset123
	for index in range(corners.size()):corners[index]-=chest_offset123
	waist_chest-=chest_offset123
	p = PackedVector2Array(data.points)
	prev = p.duplicate()
	vel = PackedVector2Array(data.velocities)
	inv_mass = PackedFloat32Array()
	for m in data.masses:
		inv_mass.append(1.0/maxf(.1,float(m)))
	radius = PackedFloat32Array(data.radii)
	bones = [["shoulder_l",ELBOW_L],[ELBOW_L,HAND_L],["shoulder_r",ELBOW_R],[ELBOW_R,HAND_R],
		["hip_n",KNEE_N],[KNEE_N,ANKLE_N],["hip_f",KNEE_F],[KNEE_F,ANKLE_F],["neck",HEAD]]
	for bone in bones:
		bone.append(end_position(bone[0]).distance_to(p[bone[1]]))
	joints = [
		{"name":"left_upper","kind":"shoulder","pivot":"shoulder_l","child":ELBOW_L,"chain":[ELBOW_L,HAND_L]},
		{"name":"left_elbow","kind":"elbow","from":"shoulder_l","pivot":ELBOW_L,"child":HAND_L,"chain":[HAND_L]},
		{"name":"right_upper","kind":"shoulder","pivot":"shoulder_r","child":ELBOW_R,"chain":[ELBOW_R,HAND_R]},
		{"name":"right_elbow","kind":"elbow","from":"shoulder_r","pivot":ELBOW_R,"child":HAND_R,"chain":[HAND_R]},
		{"name":"near_hip","kind":"hip","pivot":"hip_n","child":KNEE_N,"chain":[KNEE_N,ANKLE_N]},
		{"name":"near_knee","kind":"knee","from":"hip_n","pivot":KNEE_N,"child":ANKLE_N,"chain":[ANKLE_N]},
		{"name":"far_hip","kind":"hip","pivot":"hip_f","child":KNEE_F,"chain":[KNEE_F,ANKLE_F]},
		{"name":"far_knee","kind":"knee","from":"hip_f","pivot":KNEE_F,"child":ANKLE_F,"chain":[ANKLE_F]}]
	for joint in joints:
		var captured: float = _flex(joint)
		var limits: Vector2 = RANGES[joint.kind]
		# A captured riding pose slightly outside the textbook range is kept
		# reachable; the body must not snap on its first step.
		joint.lo = minf(limits.x,captured-.02)
		joint.hi = maxf(limits.y,captured+.02)
		joint.base_lo = joint.lo
		joint.base_hi = joint.hi
		joint.captured = captured
	compile_joints115()
	neck0 = (p[HEAD]-anchor("neck")).angle()
	neck_limit = float(data.get("neck_limit",.34))
	for key in ["boot_n","boot_f","shield","head"]:
		if not data.has(key): continue
		var segment: Array = {"boot_n":[KNEE_N,ANKLE_N],"boot_f":[KNEE_F,ANKLE_F],"shield":[ELBOW_L,HAND_L],"head":["neck",HEAD]}[key]
		var start: Vector2 = end_position(segment[0])
		var finish: Vector2 = p[segment[1]]
		var offsets: PackedVector2Array = PackedVector2Array()
		var reach: float = 0.0
		for point in data[key]:
			offsets.append(Vector2(point)-finish)
			reach = maxf(reach,(Vector2(point)-finish).length())
		extensions[key] = {"a":segment[0],"b":segment[1],"offsets":offsets,"angle0":(finish-start).angle(),"reach":reach,"roll":key=="shield",
			"basis_x":data.get("shield_basis_x",Vector2.RIGHT),"basis_y":data.get("shield_basis_y",Vector2.DOWN)}
	torso_reach = 0.0
	for point in corners: torso_reach = maxf(torso_reach,point.length())
	for name in anchors: torso_reach = maxf(torso_reach,Vector2(anchors[name]).length()+9.0)
	conscious = bool(data.get("conscious",true))
	brace_direction = data.get("brace_direction",brace_direction)
	configure_shield115(float(data.get("shield_mass",3.0)))
	configure_feet115()
	_prepare_thigh_contact123()
	_prepare_trunk_contact123()

func configure_feet115() -> void:
	feet115.clear()
	for key in ["boot_n","boot_f"]:
		if not extensions.has(key):continue
		var data:Dictionary=extensions[key]
		var axis:Vector2=p[data.b]-p[data.a]
		data.foot115=key;data.axis115=axis.normalized();data.length115=axis.length()
		data.foot_weights115=PackedFloat64Array()
		var centre=Vector2.ZERO;var radius_squared=0.0;var total=0.0
		for index in range(data.offsets.size()):
			var point:Vector2=data.offsets[index]
			var weight=foot_weight115(data,point)
			data.foot_weights115.append(weight)
			# Refining the ankle contact curve must not alter equipment mass.
			if index<10:centre+=point*weight;radius_squared+=point.length_squared()*weight;total+=weight
		feet115[key]={"angle":0.0,"previous":0.0,"omega":0.0,"relative_previous":0.0,
			"inertia":maxf(100.0,1.2*radius_squared/maxf(total,1.0)*.55),"centre":centre/maxf(total,1.0)}
		SkinRig115.ensure_boot_skin115()
		data.skin_offsets115=PackedVector2Array()
		data.erase("broad132")
		data.skin_weights115=PackedFloat64Array()
		for source in SkinRig115._boot_skin_sources115:
			var offset:Vector2=SkinRig115.leg_patch_point113(source,Vector2(823,748),Vector2(804,862),p[data.a],p[data.b],SkinRig115.boot_scale151(source.y)*facing)-p[data.b]
			data.skin_offsets115.append(offset)
			data.skin_weights115.append(foot_weight115(data,offset))
			data.reach=maxf(float(data.reach),offset.length())
		data.skin_samples115=SkinRig115._boot_skin_samples115

static func foot_weight115(data: Dictionary, offset: Vector2) -> float:
	return smoothstep(-.18,0.0,offset.dot(Vector2(data.axis115))/float(data.length115))

func foot_relative115(key: String) -> float:
	if not feet115.has(key):return 0.0
	var data:Dictionary=extensions[key]
	return wrap_angle(float(feet115[key].angle)-(p[data.b]-p[data.a]).angle()+float(data.angle0))

func _foot_impulse115(key: String, change: float, limit: float = INF, damping: float = -1.0) -> void:
	var data:Dictionary=extensions[key];var foot:Dictionary=feet115[key]
	var bone:Vector2=p[data.b]-p[data.a]
	var gradient:Vector2=Vector2(-bone.y,bone.x)/maxf(bone.length_squared(),.001)
	var weight:float=1.0/float(foot.inertia)+gradient.length_squared()*(inv_mass[data.a]+inv_mass[data.b])
	var impulse:float=clampf(change/weight,-limit,limit)
	if damping>=0.0:
		var rate:float=float(foot.omega)-gradient.dot(vel[data.b]-vel[data.a])
		impulse=-rate*(1.0-damping)/weight
		foot.omega+=impulse/float(foot.inertia)
		vel[data.b]=vel[data.b]-gradient*impulse*inv_mass[data.b]
		vel[data.a]=vel[data.a]+gradient*impulse*inv_mass[data.a]
	else:
		foot.angle+=impulse/float(foot.inertia)
		p[data.b]=p[data.b]-gradient*impulse*inv_mass[data.b]
		p[data.a]=p[data.a]+gradient*impulse*inv_mass[data.a]

func _ankles115(h: float) -> void:
	for key in feet115:
		var relative:float=foot_relative115(key)*facing
		var wanted:float=clampf(relative,-.50,.65)
		if wanted!=relative:
			_foot_impulse115(key,(wanted-relative)*facing)
		elif tone>0.0:
			_foot_impulse115(key,clampf(-relative,-5.0*h,5.0*h)*facing,18000.0*tone*motor_step115*h)
		var change:float=wrap_angle(foot_relative115(key)-float(feet115[key].relative_previous))
		var maximum:float=8.0*motor_step115
		if absf(change)>maximum:_foot_impulse115(key,clampf(change,-maximum,maximum)-change)

func compile_joints115() -> void:
	fast_bones115.clear()
	for source in bones:
		var bone=Bone115.new()
		bone.rooted=source[0] is String
		bone.a=-1 if bone.rooted else int(source[0]);bone.b=int(source[1])
		bone.length=float(source[2])
		if bone.rooted:
			bone.pelvic=pelvis_anchors.has(source[0])
			bone.local=pelvis_anchors[source[0]] if bone.pelvic else anchors[source[0]]
		fast_bones115.append(bone)
	fast_joints115.clear()
	for source in joints:
		var joint=Joint115.new()
		joint.name=source.name; joint.kind=source.kind; joint.child=int(source.child)
		joint.kind_code116=int({"shoulder":0,"elbow":1,"hip":2,"knee":3}[joint.kind])
		joint.rooted=source.pivot is String
		joint.parent=-1 if joint.rooted else int(source.pivot)
		joint.pelvic=joint.kind in ["hip","knee"]
		var anchor_name: String=source.pivot if joint.rooted else source["from"]
		joint.local=pelvis_anchors[anchor_name] if joint.pelvic else anchors[anchor_name]
		joint.lo=float(source.lo);joint.hi=float(source.hi)
		joint.maximum_rate=float(JOINT_RATE115[joint.kind])
		joint.soft_end116=1.75 if joint.kind=="hip" else 2.10 if joint.kind=="knee" else 2.65 if joint.kind=="shoulder" else 2.15
		joint.soft_start116=.25 if joint.kind=="elbow" else .08 if joint.kind=="knee" else -INF
		joint.stiffness116=8000000.0 if joint.kind=="hip" else 18000000.0 if joint.kind=="shoulder" else 1600000.0
		joint.torque116=1800000.0 if joint.kind=="hip" else 1200000.0 if joint.kind=="shoulder" else 400000.0
		joint.active_torque116=float(motor_torque115.get(joint.kind,INF))
		fast_joints115.append(joint)
	posterior_pairs115=[[fast_joints115[4],fast_joints115[5]],[fast_joints115[6],fast_joints115[7]]]

func configure_shield115(value_mass: float) -> void:
	shield_mass115=maxf(.2,value_mass)
	shield_centre115=Vector2.ZERO
	var radius_squared: float =0.0
	if extensions.has("shield"):
		# The break path replaces offsets/basis on this object.
		extensions.shield.erase("roll_x117")
		extensions.shield.erase("roll_y117")
		var outline:PackedVector2Array=extensions.shield.offsets
		for point in outline:
			shield_centre115+=point
			radius_squared+=point.length_squared()
		if not outline.is_empty():
			shield_centre115/=outline.size()
			radius_squared/=outline.size()
	# Area inertia is smaller than the boundary's mean squared distance.
	shield_inertia115=maxf(150.0,shield_mass115*radius_squared*.55)

## Flexion of a joint in the facing frame. Positive = anatomical flexion.
func _flex(joint: Dictionary) -> float:
	match str(joint.kind):
		"shoulder","hip":
			return wrap_angle(af(hip_down_axis() if joint.kind=="hip" else down_axis())-af(p[joint.child]-anchor(joint.pivot)))
		"elbow":
			return wrap_angle(af(p[joint.pivot]-anchor(joint["from"]))-af(p[joint.child]-p[joint.pivot]))
		_:
			return wrap_angle(af(p[joint.child]-p[joint.pivot])-af(p[joint.pivot]-anchor(joint["from"])))

func _joint_anchor115(joint: Joint115) -> Vector2:
	return pelvis_x+joint.local.rotated(pelvis_theta) if joint.pelvic else x+joint.local.rotated(theta)

func _fast_flex115(joint: Joint115) -> float:
	# Same atan2/subtraction/wrap arithmetic as af()/wrap_angle(), inlined
	# inside the solver to avoid hundreds of interpreted calls per body tick.
	var base:Vector2=pelvis_x+joint.local.rotated(pelvis_theta) if joint.pelvic else x+joint.local.rotated(theta)
	var upper:Vector2
	var lower:Vector2
	if joint.rooted:
		upper=pelvis_down0.rotated(pelvis_theta) if joint.pelvic else down0.rotated(theta)
		lower=p[joint.child]-base
	else:
		upper=p[joint.parent]-base
		lower=p[joint.child]-p[joint.parent]
	var upper_angle:float=atan2(upper.y,upper.x*facing)
	var lower_angle:float=atan2(lower.y,lower.x*facing)
	return wrapf(lower_angle-upper_angle if joint.kind_code116==3 else upper_angle-lower_angle,-PI,PI)

func flex(name: String) -> float:
	for joint in joints:
		if joint.name==name: return _flex(joint)
	return 0.0

func captured(name: String) -> float:
	for joint in joints:
		if joint.name==name: return float(joint.captured)
	return 0.0

func neck_angle() -> float:
	return wrap_angle((p[HEAD]-anchor("neck")).angle()-theta-neck0)

static func _in_range(value: float, lo: float) -> float:
	# Unwrap into [lo, lo+TAU) so a range never routes through its gap.
	return lo+fposmod(value-lo,TAU)

func range_flex(joint: Dictionary) -> float:
	# Flexion on the same turn as the joint range (a shoulder range is wider
	# than pi, so a wrapped value can read 2 pi away from its true place).
	return _in_range(_flex(joint),float(joint.lo))

func target_flex(joint: Dictionary) -> float:
	# Muscle target on the same turn as the range; a target in the gap goes to
	# the nearer stop. A plain clamp of a wrapped target sent a shoulder target
	# of -2.4 to the far stop (-1.2) instead of its equal 3.9 near hi 3.25.
	var lo: float = float(joint.lo)
	var hi: float = float(joint.hi)
	var target: float = _in_range(float(targets[joint.name]),lo)
	if target>hi: target = hi if target-hi<=lo+TAU-target else lo
	return target

func _fast_target115(joint: Joint115) -> float:
	# Muscle target on the same turn as the range; a target in the gap goes to
	# the nearer stop. A plain clamp of a wrapped target sent a shoulder target
	# of -2.4 to the far stop (-1.2) instead of its equal 3.9 near hi 3.25.
	var lo: float = float(joint.lo)
	var hi: float = float(joint.hi)
	var target: float = _in_range(float(targets[joint.name]),lo)
	if target>hi: target = hi if target-hi<=lo+TAU-target else lo
	return target


func _world_turn(joint: Dictionary, flex_change: float) -> float:
	# World rotation of the CHILD bone that changes flexion by flex_change.
	return flex_change*facing*(1.0 if joint.kind=="knee" else -1.0)

func _rotate_chain(chain: Array, pivot: Vector2, angle: float) -> void:
	for index in chain:
		p[index] = pivot+(p[index]-pivot).rotated(angle)

func _project_angle115(joint: Joint115, change: float, damping_keep: float = -1.0, limit: float = INF, spring_h:float=0.0, stiffness:float=0.0) -> void:
	# Angle-constraint Jacobians distribute the correction to every incident
	# mass and the trunk anchor. The former rotate-chain heuristic moved the
	# parent about a different pivot, then globally counter-rotated the body;
	# contact corrections therefore became large opposite limb velocities.
	# Internal gradient impulses have zero net force and net torque (to the
	# solver's first-order position accuracy), without whole-body after-fixes.
	if change == 0.0 and damping_keep < 0.0: return
	var child: int = joint.child
	var root_gradient: Vector2 = Vector2.ZERO
	var parent_gradient: Vector2 = Vector2.ZERO
	var child_gradient: Vector2 = Vector2.ZERO
	var theta_gradient: float = 0.0
	var parent: int = -1
	var pelvic: bool = joint.pelvic
	var root_x: Vector2 = pelvis_x if pelvic else x
	var root_mass: float = pelvis_mass if pelvic else mass
	var root_inertia: float = pelvis_inertia if pelvic else inertia
	if joint.rooted:
		var pivot: Vector2 = pelvis_x+joint.local.rotated(pelvis_theta) if joint.pelvic else x+joint.local.rotated(theta)
		var arm: Vector2 = p[child]-pivot
		child_gradient = -facing*Vector2(-arm.y,arm.x)/maxf(arm.length_squared(),.001)
		root_gradient = -child_gradient
		var r: Vector2 = pivot-root_x
		theta_gradient = facing+root_gradient.dot(Vector2(-r.y,r.x))
	else:
		parent = joint.parent
		var pivot: Vector2 = pelvis_x+joint.local.rotated(pelvis_theta) if joint.pelvic else x+joint.local.rotated(theta)
		var upper: Vector2 = p[parent]-pivot
		var lower: Vector2 = p[child]-p[parent]
		var sense: float = float(facing)*(1.0 if joint.kind_code116==1 else -1.0)
		root_gradient = -sense*Vector2(-upper.y,upper.x)/maxf(upper.length_squared(),.001)
		child_gradient = -sense*Vector2(-lower.y,lower.x)/maxf(lower.length_squared(),.001)
		parent_gradient = -root_gradient-child_gradient
		var r: Vector2 = pivot-root_x
		theta_gradient = root_gradient.dot(Vector2(-r.y,r.x))
	# Only velocity dissipation uses the same-arm rigid-length tangent space.
	if damping_keep>=0.0 and joint.kind_code116<=1 and not joint.pelvic:
		if _project_arm_velocity123(joint,root_gradient,parent_gradient,child_gradient,theta_gradient,damping_keep,limit,spring_h,stiffness):return
	var weight: float = root_gradient.length_squared()/root_mass+theta_gradient*theta_gradient/root_inertia+child_gradient.length_squared()*inv_mass[child]
	if parent>=0: weight+=parent_gradient.length_squared()*inv_mass[parent]
	if weight<.000000001: return
	if spring_h>0.0 and stiffness>0.0:damping_keep=minf(damping_keep,exp(-2.0*sqrt(stiffness*weight)*spring_h))
	var impulse: float = clampf(change/weight,-limit,limit)
	if damping_keep>=0.0:
		var rate: float = root_gradient.dot(pelvis_v if pelvic else v)+theta_gradient*(pelvis_omega if pelvic else omega)+child_gradient.dot(vel[child])
		if parent>=0: rate+=parent_gradient.dot(vel[parent])
		impulse = clampf(-rate*(1.0-damping_keep)/weight,-limit,limit)
		if pelvic:
			pelvis_v+=root_gradient*impulse/pelvis_mass
			pelvis_omega+=theta_gradient*impulse/pelvis_inertia
		else:
			v+=root_gradient*impulse/mass
			omega+=theta_gradient*impulse/inertia
		vel[child] = vel[child]+child_gradient*impulse*inv_mass[child]
		if parent>=0: vel[parent]=vel[parent]+parent_gradient*impulse*inv_mass[parent]
	else:
		if pelvic:
			pelvis_x+=root_gradient*impulse/pelvis_mass
			pelvis_theta+=theta_gradient*impulse/pelvis_inertia
		else:
			x+=root_gradient*impulse/mass
			theta+=theta_gradient*impulse/inertia
		p[child] = p[child]+child_gradient*impulse*inv_mass[child]
		if parent>=0: p[parent]=p[parent]+parent_gradient*impulse*inv_mass[parent]

func _turn_joint(joint: Joint115, flex_change: float, _stop: bool = false) -> void:
	_project_angle115(joint,flex_change)

func _project_arm_velocity123(joint: Joint115, root_gradient: Vector2, parent_gradient: Vector2, child_gradient: Vector2, theta_gradient: float, damping_keep: float, limit: float, spring_h: float, stiffness: float) -> bool:
	# A contains the two actual same-arm length Jacobians. Project the angular
	# impulse covector, not velocities after damping: Jc=J-A^T(AM^-1A^T)^-1AM^-1J.
	# Chest translation and rotation remain finite mobile degrees of freedom.
	var elbow:int=joint.child if joint.rooted else joint.parent
	var hand:int=HAND_L if elbow==ELBOW_L else HAND_R
	if elbow not in [ELBOW_L,ELBOW_R] or joint.pelvic:return false
	var pivot:Vector2=x+joint.local.rotated(theta)
	var upper:Vector2=p[elbow]-pivot
	var lower:Vector2=p[hand]-p[elbow]
	if upper.length_squared()<.001 or lower.length_squared()<.001:return false
	var r:Vector2=pivot-x
	var ux:float=upper.x;var uy:float=upper.y
	var lx:float=lower.x;var ly:float=lower.y
	var im:float=1.0/mass;var ii:float=1.0/inertia
	var ie:float=inv_mass[elbow];var ih:float=inv_mass[hand]
	var turn:float=-(float(r.x)*uy-float(r.y)*ux)
	var g11:float=(ux*ux+uy*uy)*(im+ie)+turn*turn*ii
	var g12:float=-(ux*lx+uy*ly)*ie
	var g22:float=(lx*lx+ly*ly)*(ie+ih)
	var scale:float=g11*g22
	var determinant:float=scale-g12*g12
	# Explicit binary64 determinant-resolution rejection, not a diagonal ridge.
	# A rejection writes nothing and leaves the caller's original operator intact.
	if not is_finite(scale) or not is_finite(determinant) or scale<=0.0 or determinant<=64.0*0.0000000000000002220446049250313*scale:return false
	var eg:Vector2=child_gradient if joint.rooted else parent_gradient
	var hg:Vector2=Vector2.ZERO if joint.rooted else child_gradient
	var rhs1:float=-(ux*float(root_gradient.x)+uy*float(root_gradient.y))*im+turn*theta_gradient*ii+(ux*float(eg.x)+uy*float(eg.y))*ie
	var rhs2:float=-(lx*float(eg.x)+ly*float(eg.y))*ie+(lx*float(hg.x)+ly*float(hg.y))*ih
	var alpha:float=(rhs1*g22-rhs2*g12)/determinant
	var beta:float=(rhs2*g11-rhs1*g12)/determinant
	var rg:Vector2=Vector2(float(root_gradient.x)+ux*alpha,float(root_gradient.y)+uy*alpha)
	eg=Vector2(float(eg.x)-ux*alpha+lx*beta,float(eg.y)-uy*alpha+ly*beta)
	hg=Vector2(float(hg.x)-lx*beta,float(hg.y)-ly*beta)
	var tg:float=theta_gradient-turn*alpha
	# Use these same stored covectors for mobility, rate and every reaction.
	var weight:float=(float(rg.x)*rg.x+float(rg.y)*rg.y)*im+tg*tg*ii+(float(eg.x)*eg.x+float(eg.y)*eg.y)*ie+(float(hg.x)*hg.x+float(hg.y)*hg.y)*ih
	if not is_finite(weight) or weight<.000000001:return false
	if spring_h>0.0 and stiffness>0.0:damping_keep=minf(damping_keep,exp(-2.0*sqrt(stiffness*weight)*spring_h))
	var rate:float=float(rg.x)*v.x+float(rg.y)*v.y+tg*omega+float(eg.x)*vel[elbow].x+float(eg.y)*vel[elbow].y+float(hg.x)*vel[hand].x+float(hg.y)*vel[hand].y
	var impulse:float=clampf(-rate*(1.0-damping_keep)/weight,-limit,limit)
	v+=rg*impulse*im;omega+=tg*impulse*ii
	vel[elbow]=vel[elbow]+eg*impulse*ie
	vel[hand]=vel[hand]+hg*impulse*ih
	return true

func _solve_joint(joint: Joint115, h: float) -> void:
	var value: float = _in_range(_fast_flex115(joint),float(joint.lo))
	if value>float(joint.hi):
		# Outside the anatomical range: return to the nearer stop.
		var to_hi: float = value-float(joint.hi)
		var to_lo: float = float(joint.lo)+TAU-value
		_turn_joint(joint,-to_hi if to_hi<=to_lo else to_lo,true)
		value=float(joint.hi) if to_hi<=to_lo else float(joint.lo)
	# Passive terminal compression in hip, knee, elbow and raised shoulder. A perfectly
	# free hinge followed by an infinitely hard end-stop can lock a folded leg
	# above the body. This bounded elastic torque releases stored compression;
	# it is not the former straightening motor acting through the whole range.
	var soft_end:float=joint.soft_end116
	var coupled_hip123:bool=false
	# An elbow also has finite tissue volume before its hard flexion stop.
	# Without it, a limp loaded forearm remained fully folded at 2.6 rad,
	# balancing its raised upper arm until the entire chain slowly toppled.
	# The bounded terminal spring permits folding; it is not a straight-arm
	# target and uses the same reciprocal Jacobian as the other joint limits.
	if joint.kind_code116==2:
		# A deeply folded knee brings the lower leg against the thigh; its
		# passive compression is coupled to hip flexion. Independent stops
		# held an unloaded folded leg above the floor (full-match case 200/2).
		# This finite local resistance has no world-space or timed pose target.
		var knee_flex:float=_fast_flex115(fast_joints115[5 if joint.child==KNEE_N else 7])
		soft_end-=.10*smoothstep(2.2,2.55,knee_flex)
		if knee_flex>2.2:
			# One existing compression potential, now with its full hip/knee gradient.
			_deep_hip_compression123(joint,h)
			coupled_hip123=true
	if value>soft_end and not coupled_hip123:
		var stiffness:float=joint.stiffness116
		var torque: float =minf(joint.torque116,stiffness*pow(value-soft_end,2))
		_project_angle115(joint,soft_end-value,-1.0,torque*motor_step115*h)
	# Passive terminal extension resistance in the elbow/knee capsule. A
	# perfectly straight, freely hinged limb with an infinitely hard stop
	# acts as a rigid prop under compression; a relaxed joint yields slightly.
	var soft_start:float=joint.soft_start116
	if value<soft_start:
		var torque:float=minf(1200000.0,80000000.0*pow(soft_start-value,2))
		_project_angle115(joint,soft_start-value,-1.0,torque*motor_step115*h)
	# Once the seat has taken the landing load, an unconscious rider
	# cannot lock a grounded glove under the shoulder like a crutch.
	# Let the compressed hinge buckle. Apply a reciprocal angular
	# impulse only while loaded, never a world-space trunk rotation.
	if joint.kind_code116==1 and not conscious and not mounted_torso_control122 and grounded_age>.14 and pelvis_contact115 and not chest_contact115:
		var loaded=contacts.has(PARTICLE_NAMES[joint.child]) or (joint.child==HAND_L and contacts.has("shield"))
		if loaded and value<1.6:
			var extension=smoothstep(.0,.65,down_axis().y)*smoothstep(.14,.68,grounded_age)
			var yield_torque=760000.0*extension*(1.0-smoothstep(.9,1.6,value))
			if yield_torque>0.0:_project_angle115(joint,4.0*h,-1.0,yield_torque*motor_step115*h)
	if joint.kind_code116==0 and value<-.90:
		var torque:float=minf(1200000.0,18000000.0*pow(-.90-value,2))
		_project_angle115(joint,-.90-value,-1.0,torque*motor_step115*h)
	# Limp limbs have damping and anatomical end stops, not a straightening
	# motor. The old broad 'soft range' extended a knee under body weight,
	# lifting an unconscious chest back up after it had reached the floor.
	if not joint.active_target115:return
	var target: float = joint.target115
	var strength: float = joint.strength115
	var cap: float = MUSCLE_MAX_SPEED*h
	var limit:float=joint.active_torque116*motor_step115*h*strength
	_project_angle115(joint,clampf((target-value)*(1.0-exp(-MUSCLE_RATE*strength*h)),-cap,cap),-1.0,limit)

func _deep_hip_compression123(hip:Joint115,h:float,damp:bool=false)->void:
	# C = hip - soft_end + .1*S(knee). Its full derivative includes .1*S'(knee).
	# Re-read both current angles after any hard-limit projection. This replaces,
	# rather than supplements, the original compression force and its one cap.
	var knee:Joint115=fast_joints115[5 if hip.child==KNEE_N else 7]
	var knee_flex:float=_fast_flex115(knee)
	if knee_flex<=2.2:return
	var t:float=clampf((knee_flex-2.2)/.35,0.0,1.0)
	var shift:float=.10*t*t*(3.0-2.0*t)
	var knee_ratio:float=.10*6.0*t*(1.0-t)/.35
	var strain:float=maxf(0.0,_fast_flex115(hip)-hip.soft_end116+shift)
	if strain<=0.0:return
	var pivot:Vector2=_joint_anchor115(hip)
	var upper:Vector2=p[hip.child]-pivot;var lower:Vector2=p[knee.child]-p[hip.child]
	var root_g:Vector2=(1.0+knee_ratio)*facing*Vector2(-upper.y,upper.x)/maxf(upper.length_squared(),.001)
	var ankle_g:Vector2=knee_ratio*facing*Vector2(-lower.y,lower.x)/maxf(lower.length_squared(),.001)
	var knee_g:Vector2=-root_g-ankle_g
	var turn:float=facing+(pivot-pelvis_x).cross(root_g)
	var weight:float=root_g.length_squared()/pelvis_mass+turn*turn/pelvis_inertia+knee_g.length_squared()*inv_mass[hip.child]+ankle_g.length_squared()*inv_mass[knee.child]
	if weight<.000000001:return
	if damp:
		var rate:float=root_g.dot(pelvis_v)+turn*pelvis_omega+knee_g.dot(vel[hip.child])+ankle_g.dot(vel[knee.child])
		# Material tangent along C, not the full configuration-space Hessian.
		# Ordinary joint drag remains separate, as for other biarticular tissues.
		var tangent:float=2.0*hip.stiffness116*strain if hip.stiffness116*strain*strain<hip.torque116 else 0.0
		var impulse:float=-rate*(1.0-exp(-2.0*sqrt(tangent*weight)*h))/weight
		pelvis_v+=root_g*impulse/pelvis_mass;pelvis_omega+=turn*impulse/pelvis_inertia
		vel[hip.child]=vel[hip.child]+knee_g*impulse*inv_mass[hip.child]
		vel[knee.child]=vel[knee.child]+ankle_g*impulse*inv_mass[knee.child]
	else:
		var impulse:float=maxf(-strain/weight,-minf(hip.torque116,hip.stiffness116*strain*strain)*motor_step115*h)
		pelvis_x+=root_g*impulse/pelvis_mass;pelvis_theta+=turn*impulse/pelvis_inertia
		p[hip.child]=p[hip.child]+knee_g*impulse*inv_mass[hip.child]
		p[knee.child]=p[knee.child]+ankle_g*impulse*inv_mass[knee.child]

func _joint_rates115(previous: PackedFloat32Array, h: float) -> void:
	var yield_ratio:float=1.12 if not mounted_torso_control122 and not conscious else 1.0
	for index in range(fast_joints115.size()):
		var joint: Joint115 = fast_joints115[index]
		var change: float =wrap_angle(_fast_flex115(joint)-previous[index])
		# Loss of bracing frees a little passive limb travel on impact.
		# This cannot speed up a mounted input or the neck/spine.
		var maximum:float=joint.maximum_rate*h*yield_ratio
		if absf(change)>maximum:
			_project_angle115(joint,clampf(change,-maximum,maximum)-change)

func _rear_slack136()->float:
	# With a supported trunk, a straight leg loads the rear of the hip
	# earlier. Bending the knee gives slack through the same two-joint law.
	return .75 if not mounted_torso_control122 and _gravity_pivot_supported123() else 1.30

func _posterior_tissue115(h: float) -> void:
	var slack:=_rear_slack136()
	for pair in posterior_pairs115:_leg_tissue117(pair,1.0,-.70,slack,2000000.0,h)

func _front_slack136()->float:
	# Once the upper body has a load path to the ground, passive resistance
	# across a flexed knee and extended hip shares that load. No target pose.
	return 2.0 if not mounted_torso_control122 and _gravity_pivot_supported123() else 2.15

func _anterior_tissue115(h: float) -> void:
	var slack:=_front_slack136()
	for pair in posterior_pairs115:_leg_tissue117(pair,-.70,1.0,slack,1800000.0,h)

func _leg_tissue117(pair:Array,hip_ratio:float,knee_ratio:float,slack:float,cap:float,h:float,damp:bool=false) -> void:
	# One tissue crosses both joints. Its shared Jacobian transfers reaction
	# through the pelvis, knee and ankle rather than solving two independent
	# angle errors. Internal damping acts on the same strain velocity.
	var hip:Joint115=pair[0];var knee:Joint115=pair[1]
	var strain:float=maxf(0.0,hip_ratio*_fast_flex115(hip)+knee_ratio*_fast_flex115(knee)-slack)
	if strain<=0.0:return
	var pivot:Vector2=_joint_anchor115(hip)
	var upper:Vector2=p[hip.child]-pivot;var lower:Vector2=p[knee.child]-p[hip.child]
	var root_g:Vector2=(hip_ratio+knee_ratio)*facing*Vector2(-upper.y,upper.x)/maxf(upper.length_squared(),.001)
	var ankle_g:Vector2=knee_ratio*facing*Vector2(-lower.y,lower.x)/maxf(lower.length_squared(),.001)
	var knee_g:Vector2=-root_g-ankle_g
	var turn:float=hip_ratio*facing+(pivot-pelvis_x).cross(root_g)
	var weight:float=root_g.length_squared()/pelvis_mass+turn*turn/pelvis_inertia+knee_g.length_squared()*inv_mass[hip.child]+ankle_g.length_squared()*inv_mass[knee.child]
	if damp:
		var rate:float=root_g.dot(pelvis_v)+turn*pelvis_omega+knee_g.dot(vel[hip.child])+ankle_g.dot(vel[knee.child])
		# The existing capped elastic force is locally constant above its cap.
		# Use its actual tangent for critical damping; ordinary joint drag remains.
		var stiffness:float=16000000.0*strain if 8000000.0*strain*strain<cap else 0.0
		var impulse:float=-rate*(1.0-exp(-2.0*sqrt(stiffness*weight)*h))/weight
		pelvis_v+=root_g*impulse/pelvis_mass;pelvis_omega+=turn*impulse/pelvis_inertia
		vel[hip.child]=vel[hip.child]+knee_g*impulse*inv_mass[hip.child]
		vel[knee.child]=vel[knee.child]+ankle_g*impulse*inv_mass[knee.child]
	else:
		var impulse:float=maxf(-strain/weight,-minf(cap,8000000.0*strain*strain)*motor_step115*h)
		pelvis_x+=root_g*impulse/pelvis_mass;pelvis_theta+=turn*impulse/pelvis_inertia
		p[hip.child]=p[hip.child]+knee_g*impulse*inv_mass[hip.child]
		p[knee.child]=p[knee.child]+ankle_g*impulse*inv_mass[knee.child]

func _shield_joint115(h: float) -> void:
	if not extensions.has("shield"):return
	var bone: Vector2 = p[HAND_L]-p[ELBOW_L]
	var turn: float =wrapf(bone.angle()-float(extensions.shield.angle0),-PI,PI)
	var relative: float =wrapf(shield_theta115-turn-shield_rest_reference122,-PI,PI)
	# Passive wrist/strap compression transmits load before the hard stop.
	# This local elastic response has no world-space resting pose.
	# This is projected forearm/wrist travel, not wrist flexion alone. The
	# former .75 soft stop overpowered the finite guard motor at the legal
	# low-guard target (-1.85), tilting only the distant shield by 41 degrees.
	# Preserve the hard range and motor/rate limits; start passive terminal
	# compression nearer that range instead of strengthening the rider.
	var strain115:float=maxf(0.0,absf(relative)-SHIELD_STRAP_SOFT117)
	if strain115>0.0:
		var torque115:float=minf(1200000.0,4000000.0*strain115*strain115)
		_project_shield115(-signf(relative)*strain115,torque115*motor_step115*h)
	var wanted: float =clampf(relative,-1.95,1.95)
	var hard_limit: bool =not is_equal_approx(wanted,relative)
	if hard_limit or (tone>0.0 and targets.has("shield_relative")):
		if not hard_limit:
			var target_relative: float = float(targets.shield_relative)
			# Preserve legacy zero-reference arithmetic exactly for old captures.
			if shield_rest_reference122!=0.0: target_relative=wrapf(target_relative-shield_rest_reference122,-PI,PI)
			wanted=clampf(target_relative,-1.95,1.95)
		var change: float =wrapf(wanted-relative,-PI,PI)
		if not hard_limit:change=clampf(change*(1.0-exp(-38.0*tone*h)),-5.5*h,5.5*h)
		_project_shield115(change,INF if hard_limit else 600000.0*tone*motor_step115*h)
	# The strap/wrist has finite strain rate even when muscles are limp.
	# A velocity clamp alone cannot limit a contact's positional correction.
	# Share this reaction with the forearm instead of rotating only the art.
	turn=(p[HAND_L]-p[ELBOW_L]).angle()-float(extensions.shield.angle0)
	var change: float =wrapf(shield_theta115-turn-shield_strap_previous115,-PI,PI)
	var maximum: float =5.5*motor_step115
	if absf(change)>maximum:_project_shield115(clampf(change,-maximum,maximum)-change)

func _project_shield115(change: float, limit: float = INF) -> void:
	if change==0.0:return
	var bone:Vector2=p[HAND_L]-p[ELBOW_L]
	var gradient: Vector2 =Vector2(-bone.y,bone.x)/maxf(bone.length_squared(),.001)
	var weight: float =1.0/shield_inertia115+gradient.length_squared()*(inv_mass[HAND_L]+inv_mass[ELBOW_L])
	var impulse: float =clampf(change/weight,-limit,limit)
	shield_theta115+=impulse/shield_inertia115
	p[HAND_L]=p[HAND_L]-gradient*impulse*inv_mass[HAND_L]
	p[ELBOW_L]=p[ELBOW_L]+gradient*impulse*inv_mass[ELBOW_L]

func _solve_neck(h: float) -> void:
	var neck: Vector2 = anchor("neck")
	var angle: float = neck_angle()
	var change: float = 0.0
	var hard_limit: bool =absf(angle)>neck_limit
	if absf(angle)>neck_limit:
		change = signf(angle)*neck_limit-angle
	elif tone>0.0 and targets.has("neck"):
		var cap: float = MUSCLE_MAX_SPEED*h
		change = clampf((clampf(float(targets.neck),-neck_limit,neck_limit)-angle)*(1.0-exp(-MUSCLE_RATE*tone*h)),-cap,cap)
	if change==0.0: return
	var arm: Vector2 = p[HEAD]-neck
	var g: Vector2 = Vector2(-arm.y,arm.x)/maxf(arm.length_squared(),.001)
	var root_gradient: Vector2 = -g
	var r: Vector2 = neck-x
	var theta_gradient: float = -1.0+root_gradient.dot(Vector2(-r.y,r.x))
	var weight: float = root_gradient.length_squared()/mass+theta_gradient*theta_gradient/inertia+g.length_squared()*inv_mass[HEAD]
	var impulse: float = change/maxf(weight,.000000001)
	if not hard_limit:
		var limit: float =float(motor_torque115.get("neck",450000.0))*tone*motor_step115*h
		impulse=clampf(impulse,-limit,limit)
	x += root_gradient*impulse/mass
	theta += theta_gradient*impulse/inertia
	p[HEAD] = p[HEAD]+g*impulse*inv_mass[HEAD]

func _root_impulse115(pelvic: bool, linear: Vector2, angular: float, impulse: float, velocity: bool) -> void:
	if pelvic:
		if velocity:
			pelvis_v+=linear*impulse/pelvis_mass
			pelvis_omega+=angular*impulse/pelvis_inertia
		else:
			pelvis_x+=linear*impulse/pelvis_mass
			pelvis_theta+=angular*impulse/pelvis_inertia
	else:
		if velocity:
			v+=linear*impulse/mass
			omega+=angular*impulse/inertia
		else:
			x+=linear*impulse/mass
			theta+=angular*impulse/inertia

func _anchor_weight115(name: String, axis: Vector2) -> float:
	var pelvic: bool =pelvis_anchors.has(name)
	var r: Vector2 =anchor(name)-(pelvis_x if pelvic else x)
	return 1.0/(pelvis_mass if pelvic else mass)+pow(r.cross(axis),2)/(pelvis_inertia if pelvic else inertia)

func _anchor_push115(name: String, impulse: Vector2) -> void:
	var pelvic: bool =pelvis_anchors.has(name)
	var r: Vector2 =anchor(name)-(pelvis_x if pelvic else x)
	_root_impulse115(pelvic,impulse,r.cross(impulse),1.0,false)

func _waist_hinge115() -> void:
	for axis in HINGE_AXES115:
		var chest_r: Vector2 = waist_chest.rotated(theta)
		var hip_r: Vector2 = waist_pelvis.rotated(pelvis_theta)
		var error: float =(pelvis_x+hip_r-x-chest_r).dot(axis)
		var wa: float =1.0/mass+pow(chest_r.cross(axis),2)/inertia
		var wb: float =1.0/pelvis_mass+pow(hip_r.cross(axis),2)/pelvis_inertia
		var impulse: Vector2 = axis*(-error/(wa+wb))
		x+=-impulse/mass
		theta+=chest_r.cross(-impulse)/inertia
		pelvis_x+=impulse*1.0/pelvis_mass
		pelvis_theta+=hip_r.cross(impulse)*1.0/pelvis_inertia

func _spine_angle115(change: float, limit: float = INF) -> void:
	if change == 0.0: return
	var impulse: float =clampf(change/(1.0/inertia+1.0/pelvis_inertia),-limit,limit)
	theta+=facing*impulse/inertia
	pelvis_theta-=facing*impulse/pelvis_inertia

func _spine_constraint115(h: float, previous: float, motor_h: float) -> void:
	var flexion: float =spine_flex()
	var target: float =clampf(flexion,spine_range.x,spine_range.y)
	if not is_equal_approx(target,flexion):
		_spine_angle115(target-flexion)
	elif tone>0.0 and targets.has("spine"):
		var wanted: float =clampf(float(targets.spine),spine_range.x,spine_range.y)
		# Original U mounted-only world target; finite reciprocal motor unchanged.
		if mounted_torso_control122 and conscious and targets.has("torso_world_angle122"):
			wanted=clampf(facing*wrap_angle(float(targets.torso_world_angle122)-hip_down_axis().angle()),spine_range.x,spine_range.y)
		var strength: float =tone*float(targets.get("spine_tone",1.0))
		_spine_angle115(clampf((wanted-flexion)*(1.0-exp(-MUSCLE_RATE*strength*motor_h)),-SPINE_RATE115*motor_h,SPINE_RATE115*motor_h),float(motor_torque115.get("spine",INF))*h*motor_h*strength)
	var compressed: float =maxf(0.0,spine_flex()-.68)
	# FEEL-120: a grounded pelvis loads the folded trunk. Finite reciprocal
	# resistance keeps the torso from propping a leg against the hard stop.
	# Free-flight response, joint ranges and the rest criteria stay unchanged.
	var supported_gain120=4.0 if pelvis_contact115 else 1.0
	if compressed>0.0:_spine_angle115(-compressed,minf(300000.0,3000000.0*compressed*compressed)*supported_gain120*h*motor_h)
	# The front of the trunk resists terminal extension too. The previous
	# one-sided tissue could rock repeatedly against the backward hard stop,
	# with the pelvis and elbows grounded. Keep a finite coupled torque;
	# neither the legal range nor a world-space resting posture is changed.
	var extended:float=maxf(0.0,-.32-spine_flex())
	if extended>0.0:_spine_angle115(extended,minf(300000.0,3000000.0*extended*extended)*h*motor_h)
	var change: float =wrap_angle(spine_flex()-previous)
	_spine_angle115(clampf(change,-SPINE_RATE115*h,SPINE_RATE115*h)-change)

func _rigid_weight(r: Vector2, n: Vector2) -> float:
	var arm = r.cross(n)
	return 1.0/mass+arm*arm/inertia

func _rigid_push(r: Vector2, impulse: Vector2) -> void:
	x += impulse/mass
	theta += r.cross(impulse)/inertia

func _solve_bone(bone: Bone115) -> void:
	var a: int = bone.a
	var b: int = bone.b
	var start: Vector2 = ((pelvis_x+bone.local.rotated(pelvis_theta)) if bone.pelvic else (x+bone.local.rotated(theta))) if bone.rooted else p[a]
	var finish: Vector2 = p[b]
	var delta: Vector2 = finish-start
	var length: float = delta.length()
	if length<.0001: return
	var n: Vector2 = delta/length
	var error: float = length-bone.length
	var wb: float = inv_mass[b]
	if bone.rooted:
		# The root does not move between reading this anchor and applying the
		# correction. Reuse its lever instead of recomputing three rotations.
		var pelvic: bool = bone.pelvic
		var r: Vector2 = start-(pelvis_x if pelvic else x)
		var wa: float = 1.0/(pelvis_mass if pelvic else mass)+pow(r.cross(n),2)/(pelvis_inertia if pelvic else inertia)
		var s: float = error/(wa+wb)
		p[b] = finish-n*s*wb
		var impulse: Vector2 = n*s
		if pelvic:
			pelvis_x+=impulse*1.0/pelvis_mass
			pelvis_theta+=r.cross(impulse)*1.0/pelvis_inertia
		else:
			x+=impulse*1.0/mass
			theta+=r.cross(impulse)*1.0/inertia
	else:
		var wa: float = inv_mass[a]
		var s: float = error/(wa+wb)
		p[b] = finish-n*s*wb
		p[a] = start+n*s*wa

func _record(part: String) -> void:
	latest_ground_contact123[part]=age
	if not contacts.has(part): contacts[part] = age

func _ground_feedback117(part: String, point: Vector2, before: Vector2, effective_mass: float) -> void:
	# Observation only: this never changes a contact, velocity or rest test.
	# Normal approach excludes fast horizontal sliding. Effective mass comes
	# from the same contact Jacobian; energy is a game-scale audio/VFX proxy.
	var speed=maxf(0.0,(point.y-before.y)/maxf(motor_step115,.000001))
	if speed<90.0:return
	var energy=.5*maxf(0.0,effective_mass)*speed*speed
	if not is_finite(energy) or energy<=float(ground_feedback117.get("energy",0.0)):return
	ground_feedback117={"energy":energy,"speed":speed,"mass":effective_mass,"part":part,"point":point}

func system_centre() -> Vector2:
	var total: float = mass+pelvis_mass
	var sum: Vector2 = x*mass+pelvis_x*pelvis_mass
	for i in range(COUNT):
		var m: float = 1.0/inv_mass[i]
		sum += p[i]*m
		total += m
	return sum/total

func _total_inertia(centre: Vector2) -> float:
	var total: float = inertia+mass*(x-centre).length_squared()+pelvis_inertia+pelvis_mass*(pelvis_x-centre).length_squared()+shield_inertia115
	for foot in feet115.values():total+=float(foot.inertia)
	for i in range(COUNT):
		total += (p[i]-centre).length_squared()/inv_mass[i]
	return maxf(total,1.0)

## Convert the live mounted body from forward-local space to its world
## lane once at release. No reconstruction, reset, or recapture of motion.
func place_in_lane134(t:Transform2D)->void:
	var basis=Transform2D(t.x,t.y,Vector2.ZERO)
	facing=int(t.x.x)
	ground+=t.origin.y
	x=t*x
	x_prev=t*x_prev
	chest_initial123=t*chest_initial123
	pelvis_x=t*pelvis_x
	pelvis_prev=t*pelvis_prev
	pelvis_initial=t*pelvis_initial
	last_x=t*last_x
	p=t*p
	prev=t*prev
	if facing==1:return
	vel=basis*vel
	v.x=-v.x
	pelvis_v.x=-pelvis_v.x
	down0.x=-down0.x
	pelvis_down0.x=-pelvis_down0.x
	waist_chest.x=-waist_chest.x
	waist_pelvis.x=-waist_pelvis.x
	brace_direction.x=-brace_direction.x
	trunk_drift.x=-trunk_drift.x
	shield_axis0.x=-shield_axis0.x
	shield_centre115.x=-shield_centre115.x
	for key in ["theta","theta_prev","omega","pelvis_theta","pelvis_theta_prev","pelvis_omega",
			"shield_theta115","shield_previous115","shield_strap_previous115","shield_rest_reference122",
			"shield_omega115","last_theta","guide_angle","trunk_spin"]:
		set(key,-float(get(key)))
	neck0=wrap_angle(PI-neck0)
	corners=basis*corners
	pelvis_corners=basis*pelvis_corners
	for map in [anchors,pelvis_anchors]:
		for key in map:map[key]=basis*Vector2(map[key])
	# The hot solver stores copies of root offsets. Reflect these too,
	# or the first airborne constraint pulls the limb to the opposite hip.
	for bone in fast_bones115:
		if bone.rooted:bone.local=basis*bone.local
	for joint in fast_joints115:joint.local=basis*joint.local
	for key in extensions:
		var e:Dictionary=extensions[key]
		e.angle0=wrap_angle(PI-float(e.angle0))
		e.offsets=basis*e.offsets
		e.basis_x=basis*e.basis_x
		e.basis_y=basis*e.basis_y
		if e.has("axis115"):e.axis115=basis*e.axis115
		if e.has("skin_offsets115"):e.skin_offsets115=basis*e.skin_offsets115
		e.erase("broad132")
	for key in feet115:
		var foot:Dictionary=feet115[key]
		foot.centre=basis*foot.centre
		for field in ["angle","previous","omega","relative_previous"]:foot[field]=-float(foot[field])
	_prepare_thigh_contact123()
	_prepare_trunk_contact123()

func translate(offset: Vector2) -> void:
	# Positional correction of the whole body without changing any velocity.
	x += offset
	x_prev += offset
	pelvis_x+=offset
	pelvis_prev+=offset
	for i in range(COUNT):
		p[i] = p[i]+offset
		prev[i] = prev[i]+offset

func _solve_torso_contacts() -> void:
	if x.y+torso_reach<ground: return
	for index in range(corners.size()+2):
		# Chest outline and shoulders. Pelvis contacts use its separate inertia.
		var lift: float = 0.0
		var local: Vector2
		if index<corners.size():
			local = corners[index]
		else:
			var name: String = SHOULDER_ANCHORS115[index-corners.size()]
			local = anchors[name]
			lift = 9.0 if name.begins_with("shoulder") else 8.0
		var r: Vector2 = local.rotated(theta)
		var point: Vector2 = x+r+Vector2(0,lift)
		var depth: float = point.y-ground
		if depth<=0.0: continue
		var before: Vector2 = x_prev+local.rotated(theta_prev)+Vector2(0,lift)
		var n: Vector2 = Vector2.UP
		var normal: float = depth/_rigid_weight(r,n)
		if collect_ground_feedback117:_ground_feedback117(("chest" if local.y<-40.0 else "pelvis") if index<corners.size() else SHOULDER_PARTS115[index-corners.size()],point,before,normal/depth)
		_rigid_push(r,n*normal)
		r=local.rotated(theta)
		point=x+r+Vector2(0,lift)
		var w_t: float = _rigid_weight(r,Vector2.RIGHT)
		var tangent: float = clampf(-(point.x-before.x)/w_t,-FRICTION*normal,FRICTION*normal)
		_rigid_push(r,Vector2(tangent,0))
		if index<corners.size():
			core_contact = true
			torso_contact = true
			chest_contact115=true
			_record("chest" if local.y<-40.0 else "pelvis")
		else:
			_record(SHOULDER_PARTS115[index-corners.size()])

func _solve_pelvis_contacts115() -> void:
	if pelvis_x.y+60.0<ground: return
	for index in range(pelvis_corners.size()+2):
		var local: Vector2
		var lift: float =0.0
		if index<pelvis_corners.size():
			local=pelvis_corners[index]
		else:
			local=pelvis_anchors["hip_n" if index==pelvis_corners.size() else "hip_f"]
			lift=8.0
		var r: Vector2 = local.rotated(pelvis_theta)
		var point: Vector2 = pelvis_x+r+Vector2(0,lift)
		var depth: float =point.y-ground
		if depth<=0.0: continue
		var before: Vector2 =pelvis_prev+local.rotated(pelvis_theta_prev)+Vector2(0,lift)
		var normal: float =depth/(1.0/pelvis_mass+r.x*r.x/pelvis_inertia)
		if collect_ground_feedback117:_ground_feedback117("pelvis",point,before,normal/depth)
		_root_impulse115(true,Vector2.UP,r.cross(Vector2.UP),normal,false)
		r=local.rotated(pelvis_theta)
		point=pelvis_x+r+Vector2(0,lift)
		var tangent: float =clampf(-(point.x-before.x)/(1.0/pelvis_mass+r.y*r.y/pelvis_inertia),-FRICTION*normal,FRICTION*normal)
		_root_impulse115(true,Vector2.RIGHT,r.cross(Vector2.RIGHT),tangent,false)
		core_contact=true
		torso_contact=true
		pelvis_contact115=true
		_record("pelvis")

func _point_contact(index: int, lift: float, part: String) -> void:
	# Packed arrays return copies; always write a whole element back.
	var q: Vector2 = p[index]
	var depth: float = q.y+lift-ground
	if depth<=0.0: return
	if collect_ground_feedback117:_ground_feedback117(part,q+Vector2(0,lift),prev[index]+Vector2(0,lift),1.0/inv_mass[index])
	q.y -= depth
	# Relaxed gloves slide instead of forming a rigid third support. A
	# conscious rider can brace on a hand until weight reaches the pelvis;
	# any remaining arm tone still resists the slide. Knees are unchanged.
	var grip132:float=FRICTION
	if not mounted_torso_control122 and (not conscious or pelvis_contact115) and index<=HAND_R:
		var passive132:float=0.05 if index==HAND_R or index==HAND_L else 0.11
		# A limp sleeve or glove cannot keep propping up the elbow once
		# the chest itself carries the load. Retain finite sliding friction.
		if not conscious and chest_contact115:passive132=.03
		grip132=lerpf(passive132,FRICTION,clampf(tone*4.0,0.0,1.0))
	q.x -= clampf(q.x-prev[index].x,-grip132*depth,grip132*depth)
	p[index] = q
	touching[index] = 1
	_record(part)

func _extension_point(data: Dictionary, previous: bool, offset: Vector2) -> Vector2:
	var start: Vector2 = end_position(data.a)
	var finish: Vector2 = p[data.b]
	if previous:
		start = anchor_previous(data.a) if data.a is String else prev[data.a]
		finish = prev[data.b]
	if data.get("roll",false) and shield_roll>0.0:
		# Rolling flat about the forearm shortens the face along the shield's
		# own long (y) axis; its x axis keeps following the forearm exactly.
		var bx: Vector2 = data.basis_x
		var by: Vector2 = data.basis_y
		var det: float = bx.cross(by)
		if absf(det)>.0001:
			var a = offset.cross(by)/det
			var b = bx.cross(offset)/det
			offset = bx*a+by*b*cos(shield_roll)
	var turn: float =(shield_previous115 if previous else shield_theta115) if bool(data.get("roll",false)) else (finish-start).angle()-float(data.angle0)
	if data.has("foot115"):
		var foot:Dictionary=feet115[data.foot115]
		turn+=wrap_angle(float(foot.previous if previous else foot.angle)-turn)*foot_weight115(data,offset)
	return finish+offset.rotated(turn)

func _extension_contact(key: String, part: String) -> void:
	if not extensions.has(key): return
	var data: Dictionary = extensions[key]
	var finish: Vector2 = p[data.b]
	if finish.y+float(data.reach)<ground: return
	if data.has("skin_offsets115"):
		_foot_skin_contact115(data,part)
		return
	var start: Vector2 = end_position(data.a)
	var deepest: float = 0.0
	var point: Vector2 = Vector2.ZERO
	var chosen: Vector2 = Vector2.ZERO
	var chosen_weight:float=0.0
	var rolling: bool = bool(data.get("roll",false))
	var turn: float = shield_theta115 if rolling else (finish-start).angle()-float(data.angle0)
	var bx: Vector2 = data.basis_x
	var by: Vector2 = data.basis_y
	var det: float = bx.cross(by)
	var roll_cos: float = cos(shield_roll)
	var roll_x=PackedVector2Array();var roll_y=PackedVector2Array()
	if rolling and absf(det)>.0001:
		if not data.has("roll_x117"):
			for offset in data.offsets:
				roll_x.append(bx*(Vector2(offset).cross(by)/det))
				roll_y.append(by*(bx.cross(Vector2(offset))/det))
			data.roll_x117=roll_x;data.roll_y117=roll_y
		else:
			roll_x=data.roll_x117;roll_y=data.roll_y117
	var has_foot:bool=data.has("foot115")
	if has_foot and not data.has("foot_weights115"):
		data.foot_weights115=PackedFloat64Array()
		for offset in data.offsets:data.foot_weights115.append(foot_weight115(data,offset))
	var foot_delta:float=wrap_angle(float(feet115[data.foot115].angle)-turn) if has_foot else 0.0
	var offsets:PackedVector2Array=data.offsets
	var support_left116:float=INF
	var support_right116:float=-INF
	for index in range(offsets.size()):
		var original:Vector2=offsets[index]
		var offset: Vector2 = original
		if rolling and shield_roll>0.0 and absf(det)>.0001:
			offset=roll_x[index]+roll_y[index]*roll_cos
		var weight:float=float(data.foot_weights115[index]) if has_foot else 0.0
		var angle:float=turn+foot_delta*weight if has_foot else turn
		var q: Vector2 = finish+offset.rotated(angle)
		if rolling and q.y>=ground-.15:
			support_left116=minf(support_left116,q.x);support_right116=maxf(support_right116,q.x)
		if q.y-ground>deepest:
			deepest = q.y-ground
			point = q
			chosen = original
			chosen_weight=weight
	if deepest<=0.0: return
	# A long lever (shield rim, helmet edge) turned its whole limb by up to
	# 0.5 rad in one step on first contact (shield105). Resolve a deep entry
	# over a few substeps instead; the drawn outline is kept on the floor by
	# FallenRider's final positional correction.
	deepest = minf(deepest,EXTENSION_PUSH)
	_record(part)
	# The outline's friction is already distributed through its Jacobian.
	# A boot touching the floor does not mean its elevated knee is touching,
	# nor does a shield rim place the elbow on the floor. Extra rest damping
	# belongs only to actual joint-disc/chest/pelvis contact.
	# Friction acts on the actual contact point's travel this substep.
	var previous_point: Vector2 = _extension_point(data,true,chosen)
	var travel: float = point.x-previous_point.x
	# A rim sits OFF the forearm/shin line. Its contact Jacobian must include
	# that rotational lever; barycentric weights along the line alone gave
	# the shield an incorrect impulse and flung the arm at first contact.
	var normal_impulse: float = _push_extension115(data,point,Vector2.UP,deepest,INF,chosen_weight)
	if collect_ground_feedback117:_ground_feedback117(part,point,previous_point,normal_impulse/deepest)
	# F1: friction follows this material point after the normal projection.
	point = _extension_point(data,false,chosen)
	travel = point.x-previous_point.x
	var grip:float=SHIELD_FRICTION if key=="shield" else FRICTION
	if key=="shield" and not conscious and not mounted_torso_control122:grip=.10
	_push_extension115(data,point,Vector2.RIGHT,-travel,grip*normal_impulse,chosen_weight)
	if rolling and support_right116>support_left116:
		# A shield lying across a finite patch of dirt is not a frictionless
		# point bearing. Bound rolling resistance by the actual normal load
		# and the projected contact patch. Apply the loss after velocity
		# reconstruction, retaining the normal correction that tips the shield.
		var patch:float=minf(8.0,(support_right116-support_left116)*.5)
		shield_ground_roll117+=normal_impulse*patch/shield_inertia115
	if key=="head": core_contact=true

func _foot_skin_contact115(data: Dictionary, part: String) -> void:
	# Immutable mesh data is unpacked once, not looked up for every sample.
	# Reuse a bounded vertex buffer; keep all samples and arithmetic order.
	var offsets:PackedVector2Array=data.skin_offsets115
	var vertex_weights:PackedFloat64Array=data.skin_weights115
	if not data.has("skin_indices216"):
		var compiled_ids:Array[Vector3i]=[]
		var compiled_weights=PackedVector3Array()
		for item in data.skin_samples115:
			compiled_ids.append(item[0]);compiled_weights.append(item[1])
		data.skin_indices216=compiled_ids;data.skin_barycentric216=compiled_weights
	var indices:Array[Vector3i]=data.skin_indices216
	var barycentric:PackedVector3Array=data.skin_barycentric216
	var sample_ankle:PackedFloat64Array
	if not data.has("skin_sample_ankle117"):
		sample_ankle=PackedFloat64Array()
		for index in range(indices.size()):
			var ids:Vector3i=indices[index];var w:Vector3=barycentric[index]
			sample_ankle.append(vertex_weights[ids.x]*w.x+vertex_weights[ids.y]*w.y+vertex_weights[ids.z]*w.z)
		data.skin_sample_ankle117=sample_ankle
	else:sample_ankle=data.skin_sample_ankle117
	var finish:Vector2=p[data.b]
	var turn:float=(finish-p[data.a]).angle()-float(data.angle0)
	var delta:float=wrap_angle(float(feet115[data.foot115].angle)-turn)
	# Keep a local certificate for the samples far above the floor. A vertex
	# at radius r moves at most r*(|dTurn|+|dDelta|) while its weight is
	# within [0,1]. Barycentric magnitudes are accounted for below.
	# A stale certificate only triggers a full scan, never a held contact.
	var height:float=finish.y-ground
	var cache:Dictionary=data.get("broad132",{})
	var refresh:bool=cache.is_empty()
	if not refresh:
		var travel:float=absf(height-cache.height)+cache.radius*(absf(turn-cache.turn)+absf(delta-cache.delta))
		# The support patch includes points 0.15 px above ground. Leave
		# another 0.05 px for roundoff on local (camera-independent) Y.
		refresh=travel>1.30 or absf(finish.y)>65536.0 or absf(ground)>65536.0
	var selected_ids:PackedInt32Array
	var active_vertices:PackedInt32Array
	skin_vertices216.resize(offsets.size())
	if refresh:
		if cache.is_empty():
			var radius132:=0.0
			for index in range(indices.size()):
				var v132:Vector3i=indices[index]
				var w132:Vector3=barycentric[index]
				radius132=maxf(radius132,absf(w132.x)*offsets[v132.x].length()+absf(w132.y)*offsets[v132.y].length()+absf(w132.z)*offsets[v132.z].length())
			cache={"radius":radius132+.01}
			data.broad132=cache
		cache.height=height
		cache.turn=turn
		cache.delta=delta
		for index in range(offsets.size()):
			skin_vertices216[index]=offsets[index].rotated(turn+delta*vertex_weights[index])
	else:
		selected_ids=cache.samples
		if selected_ids.is_empty():return
		active_vertices=cache.vertices
		for index in active_vertices:
			skin_vertices216[index]=offsets[index].rotated(turn+delta*vertex_weights[index])
	var depth=0.0;var selected=-1;var point=Vector2.ZERO
	var support_left:float=INF;var support_right:float=-INF;var selected_weight:float=0.0
	var scan_count:int=indices.size() if refresh else selected_ids.size()
	for i132 in range(scan_count):
		var index:int=i132 if refresh else selected_ids[i132]
		var ids:Vector3i=indices[index];var w:Vector3=barycentric[index]
		var candidate:Vector2=finish
		if w.x!=0.0:candidate+=skin_vertices216[ids.x]*w.x
		if w.y!=0.0:candidate+=skin_vertices216[ids.y]*w.y
		if w.z!=0.0:candidate+=skin_vertices216[ids.z]*w.z
		if refresh and candidate.y>=ground-1.50:
			selected_ids.append(index)
			if w.x!=0.0 and not active_vertices.has(ids.x):active_vertices.append(ids.x)
			if w.y!=0.0 and not active_vertices.has(ids.y):active_vertices.append(ids.y)
			if w.z!=0.0 and not active_vertices.has(ids.z):active_vertices.append(ids.z)
		var ankle_weight:float=sample_ankle[index]
		if ankle_weight>.5 and candidate.y>=ground-.15:
			support_left=minf(support_left,candidate.x);support_right=maxf(support_right,candidate.x)
		if candidate.y-ground>depth:
			depth=candidate.y-ground;selected=index;point=candidate;selected_weight=ankle_weight
	if refresh:
		cache.samples=selected_ids
		cache.vertices=active_vertices
	if selected<0:return
	var shin:Vector2=finish-p[data.a]
	var cuff_fraction:float=(point-p[data.a]).dot(shin)/maxf(shin.length_squared(),.001)
	if cuff_fraction<.12:
		# A cuff contact uses the same knee correction, without the sole's
		# unused lever/previous-point work. All skin samples remain evaluated.
		_record(part)
		var compression:float=minf(depth,EXTENSION_PUSH)
		var knee:Vector2=p[data.a]
		knee.y-=compression
		knee.x-=clampf(knee.x-prev[data.a].x,-FRICTION*compression,FRICTION*compression)
		p[data.a]=knee;touching[data.a]=1
		return
	var ids:Vector3i=indices[selected];var weights:Vector3=barycentric[selected]
	var foot_lever:Vector2=(skin_vertices216[ids.x]*vertex_weights[ids.x])*weights.x+(skin_vertices216[ids.y]*vertex_weights[ids.y])*weights.y+(skin_vertices216[ids.z]*vertex_weights[ids.z])*weights.z
	if float(data.get("previous_skin_tick116",-1.0))!=age:
		data.previous_skin_tick116=age
		if not data.has("previous_skin_points116"):data.previous_skin_points116={}
		else:data.previous_skin_points116.clear()
	var previous_points:Dictionary=data.previous_skin_points116
	var old_point=Vector2.ZERO
	for index in range(3):
		if weights[index]!=0.0:
			var vertex:int=ids[index]
			if not previous_points.has(vertex):previous_points[vertex]=_extension_point(data,true,offsets[vertex])
			old_point+=Vector2(previous_points[vertex])*weights[index]
	_record(part)
	var impulse=_push_extension115(data,point,Vector2.UP,minf(depth,EXTENSION_PUSH),INF,0.0,foot_lever)
	if collect_ground_feedback117:_ground_feedback117(part,point,old_point,impulse/minf(depth,EXTENSION_PUSH))
	# F1: refresh only the selected triangle after the normal projection.
	finish=p[data.b]
	turn=(finish-p[data.a]).angle()-float(data.angle0)
	delta=wrap_angle(float(feet115[data.foot115].angle)-turn)
	var contact_a123:Vector2=offsets[ids.x].rotated(turn+delta*vertex_weights[ids.x])
	var contact_b123:Vector2=offsets[ids.y].rotated(turn+delta*vertex_weights[ids.y])
	var contact_c123:Vector2=offsets[ids.z].rotated(turn+delta*vertex_weights[ids.z])
	point=finish
	if weights.x!=0.0:point+=contact_a123*weights.x
	if weights.y!=0.0:point+=contact_b123*weights.y
	if weights.z!=0.0:point+=contact_c123*weights.z
	foot_lever=(contact_a123*vertex_weights[ids.x])*weights.x+(contact_b123*vertex_weights[ids.y])*weights.y+(contact_c123*vertex_weights[ids.z])*weights.z
	var tangent_travel:float=old_point.x-point.x
	# A leather boot already sliding on the surface has lower traction than
	# a planted sole. Keep static support and a normal-load-limited impulse;
	# smoothly blend kinetic loss instead of locking a falling shin in place.
	var slip_speed:float=absf(tangent_travel)/maxf(motor_step115,.000001)
	# Bounded static / sliding / viscous response. The low-speed breakaway
	# drops smoothly; faster soil/cloth drag returns toward the old cap.
	# These are game-unit material coefficients, not measured leather data.
	var boot_grip:float=minf(FRICTION,.18+(FRICTION-.18)*exp(-pow(slip_speed/5.0,2))+.0007*slip_speed)
	if not conscious and not mounted_torso_control122:
		# A limp boot skids under glancing load. Full sole traction
		# returns as the trunk takes weight and the slide dies out.
		boot_grip*=lerpf(.5,1.0,smoothstep(0.0,1.0,rest))
	_push_extension115(data,point,Vector2.RIGHT,tangent_travel,boot_grip*impulse,0.0,foot_lever)
	if selected_weight>.5 and support_right>support_left:
		# The sole's finite contact patch resists rolling, just as the shield
		# patch does. The cap comes from the actual normal correction, so an
		# airborne foot or a boot cuff cannot brake the ankle through this path.
		var foot:Dictionary=feet115[data.foot115]
		var patch:float=minf(6.0,(support_right-support_left)*.5)
		var resistance:float=impulse*patch/float(foot.inertia)
		# Retain the normal contact correction. Removing it here made a boot
		# into a prop; rolling loss belongs to the outgoing angular velocity.
		foot.ground_roll117=float(foot.get("ground_roll117",0.0))+resistance

func _push_extension115(data: Dictionary, point: Vector2, axis: Vector2, distance: float, limit: float = INF, foot_weight: float = 0.0, skin_foot_lever: Vector2 = Vector2(INF,INF)) -> float:
	var start: Vector2 = end_position(data.a)
	var finish: Vector2 = p[data.b]
	var bone: Vector2 = finish-start
	var lever: Vector2 = point-finish
	if bool(data.get("roll",false)):
		# A rim force turns the shield and pushes its actual hand; the finite
		# strap joint transmits that torque onward to the forearm and shoulder.
		var angular: float =lever.cross(axis)
		var weight115: float =inv_mass[data.b]+angular*angular/shield_inertia115
		var impulse115: float =clampf(distance/maxf(weight115,.000000001),-limit,limit)
		p[data.b]=p[data.b]+axis*impulse115*inv_mass[data.b]
		shield_theta115+=angular*impulse115/shield_inertia115
		return absf(impulse115)
	var angle_gradient: Vector2 = Vector2(-bone.y,bone.x)/maxf(bone.length_squared(),.001)
	var foot_lever:Vector2=lever*foot_weight if not skin_foot_lever.is_finite() else skin_foot_lever
	var shin_lever:Vector2=lever-foot_lever
	var g_a: Vector2 = -angle_gradient*Vector2(-shin_lever.y,shin_lever.x).dot(axis)
	var g_b: Vector2 = axis-g_a
	var theta_gradient: float = 0.0
	var weight: float = g_b.length_squared()*inv_mass[data.b]
	var foot_gradient:float=foot_lever.cross(axis)
	if data.has("foot115"):weight+=foot_gradient*foot_gradient/float(feet115[data.foot115].inertia)
	if data.a is String:
		var r: Vector2 = start-x
		theta_gradient=g_a.dot(Vector2(-r.y,r.x))
		weight+=g_a.length_squared()/mass+theta_gradient*theta_gradient/inertia
	else:
		weight+=g_a.length_squared()*inv_mass[data.a]
	var impulse: float =clampf(distance/maxf(weight,.000000001),-limit,limit)
	p[data.b]=p[data.b]+g_b*impulse*inv_mass[data.b]
	if data.has("foot115"):feet115[data.foot115].angle+=foot_gradient*impulse/float(feet115[data.foot115].inertia)
	if data.a is String:
		x+=g_a*impulse/mass
		theta+=theta_gradient*impulse/inertia
	else:
		p[data.a]=p[data.a]+g_a*impulse*inv_mass[data.a]
	return absf(impulse)

func angular_momentum(centre: Vector2) -> float:
	var total: float = inertia*omega+mass*(x-centre).cross(v)+pelvis_inertia*pelvis_omega+pelvis_mass*(pelvis_x-centre).cross(pelvis_v)+shield_inertia115*shield_omega115
	for i in range(COUNT):
		total += (p[i]-centre).cross(vel[i])/inv_mass[i]
	for foot in feet115.values():total+=float(foot.inertia)*float(foot.omega)
	return total

func _landing_thud() -> void:
	# The first time the trunk meets the floor, armour, padding and flesh
	# deform and dissipate part of the tumble: an inelastic impact.
	# Keep most follow-through: the previous 80% bulk spin loss arrested the
	# tumble on the seat/arms. Contact friction and local tissue damping finish
	# the landing; this bounded impact loss does not choose a final pose.
	thudded = true
	var centre: Vector2 = system_centre()
	_change_spin155(centre,-LANDING_THUD*angular_momentum(centre)/_total_inertia(centre))

# On a rearward shield catch or high hit, boot and saddle drag
# briefly oppose backward roll as the rider comes free. Only the excess
# bulk rotation is damped. Retain COM velocity and all relative joint
# rates, including stock recoil. No target pose or ground assistance.
func _clear_saddle155(h:float)->void:
	var elapsed=age-rear_release155
	if elapsed<0.0 or elapsed>=.155 or grounded_age>=0.0:return
	var centre=system_centre()
	var rate=-facing*angular_momentum(centre)/_total_inertia(centre)
	# Once the torso passes horizontal, less spare rotation is
	# needed. Preserve the weaker, upright seat exits unchanged.
	var back=smoothstep(.65,.95,down_axis().x*facing)
	# Dampen only while the helmet has little clearance above the
	# ribcage. The mass distribution changes with each loadout.
	var exposed=back*smoothstep(-20.0,-6.0,p[HEAD].y-x.y)
	var allowance=lerpf(1.05,.24,back)-.14*exposed
	if rate<=allowance:return
	var weight=rear_load155*(1.0-smoothstep(.055,.155,elapsed))
	_change_spin155(centre,facing*(rate-allowance)*(1.0-exp(-(24.0+9.0*exposed)*weight*h)))

func _change_spin155(centre:Vector2,correction:float)->void:
	omega += correction
	pelvis_omega+=correction
	shield_omega115+=correction
	for foot in feet115.values():foot.omega+=correction
	pelvis_v+=Vector2(-(pelvis_x-centre).y,(pelvis_x-centre).x)*correction
	v += Vector2(-(x-centre).y,(x-centre).x)*correction
	for i in range(COUNT):
		vel[i] = vel[i]+Vector2(-(p[i]-centre).y,(p[i]-centre).x)*correction

func _shield_rolls(h: float) -> void:
	# The shield is strapped ACROSS the forearm, so with the forearm on the
	# floor its face stood upright beside the body like a raised guard
	# (phys114-articulation05/06). A real shield then rolls about the forearm
	# and falls flat; that turn is out of this plane, so it is kept as a roll
	# angle: the face is foreshortened across the forearm (drawing and floor
	# outline alike) and can no longer prop the arm up. It never rolls back.
	# Once the rider lies on the floor a limp arm no longer holds its shield up
	# edge-on, so it also rolls flat after a moment without rim contact (a far
	# arm folded against its stops held a raised shield, articulation08).
	if shield_roll>=SHIELD_ROLL_MAX: return
	if contacts.has("shield") or (grounded_age>.5 and tone<.08):
		shield_roll = minf(SHIELD_ROLL_MAX,shield_roll+SHIELD_ROLL_RATE*h)

func shield_scale_across() -> float:
	return cos(shield_roll)

func _to_flat() -> float:
	# Turn that lays the trunk flat on the nearer side. Near upright the side
	# is the guide's (back/side landing), so the guide and a giving prop agree;
	# opposite targets held a kneeling rider upright between them for seconds
	# (phys114-trace07).
	var down: Vector2 = down_axis()
	var a = wrap_angle(-down.angle())
	var b = wrap_angle(PI-down.angle())
	var nearer: float = a if absf(a)<=absf(b) else b
	if absf(down.x)<.35 and guide_strength>0.0:
		var want: float = signf(wrap_angle(guide_angle-theta))
		if signf(nearer)!=want: return b if nearer==a else a
	return nearer

func linear_momentum() -> Vector2:
	var total: Vector2 = v*mass+pelvis_v*pelvis_mass
	for i in range(COUNT):
		total += vel[i]/inv_mass[i]
	return total

func total_mass() -> float:
	var total: float = mass+pelvis_mass
	for i in range(COUNT):
		total += 1.0/inv_mass[i]
	return total

func _ground_contact_now123(part:String)->bool:
	# contacts retains FIRST contact in the whole step. This separate stamp
	# is refreshed by EVERY real contact, so repeated contact remains current.
	return latest_ground_contact123.has(part) and float(latest_ground_contact123[part])==age

func _arm_gravity_free123(joint:Joint115)->bool:
	# A grounded endpoint is constrained, not a freely hanging pendulum.
	# Terminal tissue damping and ordinary contact/friction remain separate.
	if joint.kind_code116==0:
		var hand=HAND_L if joint.child==ELBOW_L else HAND_R
		return not _ground_contact_now123(PARTICLE_NAMES[joint.child]) and not _ground_contact_now123(PARTICLE_NAMES[hand])
	return not _ground_contact_now123(PARTICLE_NAMES[joint.child])

func _gravity_pivot_supported123()->bool:
	# A head or rigid shoulder contact can carry the trunk through the neck/
	# chest even when the chest/pelvis hull itself has not touched the floor.
	# Only actual, latched ground contacts qualify. This enables the existing
	# finite reciprocal gravity-pendulum damping; it adds no force or target.
	return chest_contact115 or pelvis_contact115 or contacts.has("head") or contacts.has("left_shoulder") or contacts.has("right_shoulder")

func _damp_joints(h: float) -> void:
	# Apply dissipative internal angular impulses through the same Jacobian
	# as the joint limit. Contact need not borrow a global momentum correction.
	# Dissipate relative joint motion when the actual trunk is supported.
	# Finite equal/opposite impulses preserve momentum; airborne limbs retain
	# their ordinary damping, and no world-space final pose is selected.
	var keep: float = exp(-JOINT_DAMPING*h)
	for joint in fast_joints115:
		var angle:float=_in_range(_fast_flex115(joint),joint.lo)
		if angle>joint.hi and joint.lo+TAU-angle<angle-joint.hi:angle-=TAU
		# Match dissipation to the local compressed tissue's tangent stiffness.
		# Extra damping on every limb just because the pelvis touched dirt
		# delayed hanging legs and arms instead of letting gravity finish them.
		var stiffness:float=0.0
		var coupled_hip123:bool=joint.kind_code116==2 and _fast_flex115(fast_joints115[5 if joint.child==KNEE_N else 7])>2.2
		if angle>joint.soft_end116 and not coupled_hip123:stiffness+=2.0*joint.stiffness116*(angle-joint.soft_end116)
		if angle<joint.soft_start116:stiffness+=160000000.0*(joint.soft_start116-angle)
		if joint.kind_code116==0 and angle<-.90:stiffness+=36000000.0*(-.90-angle)
		# With the trunk supported, a hanging arm is a gravity pendulum.
		# Dampen its stable downward arc, not an arm still falling from above.
		# This is relative joint damping, not a world-space pose or pin.
		if _gravity_pivot_supported123() and joint.kind_code116<=1 and _arm_gravity_free123(joint):
			var shoulder:Vector2=_joint_anchor115(joint)
			if joint.kind_code116==0:
				var hand:int=HAND_L if joint.child==ELBOW_L else HAND_R
				stiffness+=.36*GRAVITY*maxf(0.0,(p[joint.child].y-shoulder.y)/inv_mass[joint.child]+(p[hand].y-shoulder.y)/inv_mass[hand])
			else:stiffness+=.36*GRAVITY*maxf(0.0,p[joint.child].y-p[joint.parent].y)/inv_mass[joint.child]
		_project_angle115(joint,0.0,keep,INF,h,stiffness)
		# Ordinary hip drag remains; only the deep compression damping changes direction.
		if coupled_hip123:_deep_hip_compression123(joint,h,true)
		if (joint.kind_code116==0 or joint.kind_code116==1) and not contacts.is_empty():
			# Bounded passive arm friction removes low-speed tail swing.
			# It opposes only existing relative velocity; never sets a pose.
			_project_angle115(joint,0.0,0.0,1500.0*h)
	# Match the two terminal tissue springs with relative, equal/opposite
	# damping. Inside the soft range only the established passive drag acts.
	var spine_weight:float=1.0/inertia+1.0/pelvis_inertia
	# Only the loaded forward-fold response changes. Reducing extension
	# damping too made an angled shield fall oscillate longer (angle100/35).
	# This damps relative angular velocity; it never chooses a resting pose.
	var spine_keep:float=minf(keep,exp(-(1.8 if pelvis_contact115 and spine_flex()>.68 else 2.0)*sqrt(6000000.0*(maxf(0.0,spine_flex()-.68)*(4.0 if pelvis_contact115 else 1.0)+maxf(0.0,-.32-spine_flex()))*spine_weight)*h))
	var impulse: float =-(omega-pelvis_omega)*(1.0-spine_keep)/spine_weight
	omega+=impulse/inertia
	pelvis_omega-=impulse/pelvis_inertia
	var bone: Vector2 = p[HAND_L]-p[ELBOW_L]
	var gradient: Vector2 =Vector2(-bone.y,bone.x)/maxf(bone.length_squared(),.001)
	var rate: float =shield_omega115-gradient.dot(vel[HAND_L]-vel[ELBOW_L])
	var weight: float =1.0/shield_inertia115+gradient.length_squared()*(inv_mass[HAND_L]+inv_mass[ELBOW_L])
	# Local strap/wrist damping transfers equal and opposite angular impulse;
	# it does not brake the unsupported shoulder or choose a resting angle.
	var relative:float=wrap_angle(shield_theta115-bone.angle()+float(extensions.shield.angle0)-shield_rest_reference122) if extensions.has("shield") else 0.0
	var compression:float=maxf(0.0,absf(relative)-SHIELD_STRAP_SOFT117)
	var shield_stiffness117:float=8000000.0*compression
	if _gravity_pivot_supported123() and extensions.has("shield") and not _ground_contact_now123("shield"):
		# Once the trunk is supported, a shield hanging below its hand is a
		# gravity pendulum too. Its independent wrist degree of freedom was
		# missing the mass-aware dissipation already used by the arm chain,
		# leaving several seconds of shield swing after the person lay still.
		# Damp relative strap motion, with equal/opposite limb impulse; an
		# elevated shield remains free to tip and no world angle is targeted.
		var hanging:float=maxf(0.0,(_extension_point(extensions.shield,false,shield_centre115)-p[HAND_L]).y)
		shield_stiffness117+=.70*shield_mass115*GRAVITY*hanging
	var damping:float=maxf(JOINT_DAMPING,2.0*sqrt(shield_stiffness117*weight))
	var strap_impulse: float =-rate*(1.0-exp(-damping*h))/weight
	if contacts.has("left_hand") or contacts.has("shield"):
		# Ground-supported grip/strap friction is finite and reciprocal. It
		# opposes only residual angular speed, including a shield on a hand
		# while the trunk is still carried by limbs rather than on the floor.
		var remaining_rate:float=rate+strap_impulse*weight
		var strap_drag:float=SHIELD_FRICTION*shield_mass115*GRAVITY*8.0*h
		strap_impulse+=clampf(-remaining_rate/weight,-strap_drag,strap_drag)
	shield_omega115+=strap_impulse/shield_inertia115
	vel[HAND_L]=vel[HAND_L]-gradient*strap_impulse*inv_mass[HAND_L]
	vel[ELBOW_L]=vel[ELBOW_L]+gradient*strap_impulse*inv_mass[ELBOW_L]
	for key in feet115:_foot_impulse115(key,0.0,INF,keep)
	var rear_slack:=_rear_slack136()
	var front_slack:=_front_slack136()
	for pair in posterior_pairs115:
		_leg_tissue117(pair,1.0,-.70,rear_slack,2000000.0,h,true)
		_leg_tissue117(pair,-.70,1.0,front_slack,1800000.0,h,true)
	_split_tissue132(h,true)
	_fold_resistance136(h,true)
	_abdominal_contact116(h,true)
	_trunk_contact123(h,true)
	_damp_neck116(h)

func set_muscles(value_tone: float, value_targets: Dictionary) -> void:
	tone = value_tone
	targets = value_targets

func step(dt: float, support: Dictionary = {}) -> void:
	mounted_torso_control122=not support.is_empty()
	# Free/fallen limbs have a tightly coupled floor/boot/waist contact graph.
	# Four smaller predictions resolve it better than two large predictions
	# with ten repeated sweeps. Riding retains its established two substeps.
	var substeps115: int=4 if support.is_empty() else SUBSTEPS
	var h: float = dt/substeps115
	motor_step115=h
	# Fixed-step targets do not change within the constraint sweeps.
	for joint in fast_joints115:
		joint.active_target115=tone>0.0 and targets.has(joint.name)
		joint.active_torque116=float(motor_torque115.get(joint.kind,INF))
		if joint.active_target115:
			joint.target115=_fast_target115(joint)
			joint.strength115=float(targets.get(joint.name+"_tone",1.0))*tone
	support_contacts115.clear()
	contacts.clear()
	latest_ground_contact123.clear()
	ground_feedback117.clear()
	core_contact = false
	torso_contact = false
	chest_contact115=false
	pelvis_contact115=false
	touching.resize(COUNT)
	touching.fill(0)
	# Measure the physical trajectory; rendering-only floor correction never
	# writes back into these positions.
	var step_x: Vector2 = last_x if has_last else x
	var step_theta: float = last_theta if has_last else theta
	for substep in range(substeps115):
		thigh_normal_impulse123=0.0
		thigh_normal_vector123=Vector2.ZERO
		trunk_impulse123=0.0
		trunk_vector123=Vector2.ZERO
		age += h
		if rear_release155>=0.0 and age<rear_release155+.155:_clear_saddle155(h)
		var previous_spine115: float =spine_flex()
		if previous_flex115.size()!=fast_joints115.size():previous_flex115.resize(fast_joints115.size())
		for index in range(fast_joints115.size()):previous_flex115[index]=_fast_flex115(fast_joints115[index])
		# Predict.
		x_prev = x
		theta_prev = theta
		pelvis_prev=pelvis_x
		pelvis_theta_prev=pelvis_theta
		shield_previous115=shield_theta115
		shield_ground_roll117=0.0
		shield_strap_previous115=shield_theta115-(p[HAND_L]-p[ELBOW_L]).angle()+float(extensions.shield.angle0) if extensions.has("shield") else 0.0
		for key in feet115:
			var foot:Dictionary=feet115[key]
			foot.previous=foot.angle;foot.relative_previous=foot_relative115(key);foot.ground_roll117=0.0
			foot.omega+=1.2*GRAVITY*Vector2(foot.centre).rotated(float(foot.angle)).x/float(foot.inertia)*h
			foot.angle+=float(foot.omega)*h
		v.y += GRAVITY*h
		pelvis_v.y+=GRAVITY*h
		if guide_strength>0.0 and (grounded_age<0.0 or (grounded_age<2.5 and absf(down_axis().y)>.5)):
			# DEV-113's weak airborne orientation bias (3, 1.1): the trunk heads
			# for a back/side landing instead of head first or seated. While the
			# trunk is still upright it lasts up to 1.5 s after landing: a rider
			# landing on his feet or seat otherwise stayed standing or sitting.
			# On the floor it heads for the nearer flat side instead of the
			# airborne target, which could lie across upright (trace07).
			var error: float = wrap_angle(guide_angle-theta) if grounded_age<0.0 else _to_flat()
			omega += (guide_strength*3.0*error-guide_strength*1.1*omega)*h
		x += v*h
		theta += omega*h
		pelvis_x+=pelvis_v*h
		pelvis_theta+=pelvis_omega*h
		# Use the same rolled/foreshortened mass lever as the contact skin.
		if extensions.has("shield"):
			shield_omega115+=shield_mass115*GRAVITY*(_extension_point(extensions.shield,false,shield_centre115)-p[HAND_L]).x/shield_inertia115*h
		shield_theta115+=shield_omega115*h
		for i in range(COUNT):
			prev[i] = p[i]
			vel[i] = vel[i]+Vector2(0,GRAVITY*h)
			p[i] = p[i]+vel[i]*h
		# Contact is the LAST constraint of each sweep. A final bone pass used
		# to put boots below the floor again; the renderer then lifted the whole
		# person by ~1.5px each tick, a hidden anti-gravity support at the foot.
		var iterations: int =maxi(3,ceili(contact_iterations115*.5)) if grounded_age>=0.0 and support.is_empty() else contact_iterations115 if grounded_age>=0.0 else 2
		for sweep in range(iterations):
			for bone in fast_bones115: _solve_bone(bone)
			_waist_hinge115()
			for joint in fast_joints115: _solve_joint(joint,h/iterations)
			_posterior_tissue115(h/iterations)
			_anterior_tissue115(h/iterations)
			_split_tissue132(h/iterations)
			_fold_resistance136(h/iterations)
			_abdominal_contact116(h/iterations)
			_trunk_contact123(h/iterations)
			_shield_joint115(h/iterations)
			_ankles115(h/iterations)
			_spine_constraint115(h,previous_spine115,h/iterations)
			_solve_neck(h/iterations)
			_joint_rates115(previous_flex115,h)
			for index in range(fast_bones115.size()-1,-1,-1): _solve_bone(fast_bones115[index])
			_waist_hinge115()
			if not support.is_empty(): _mounted_contacts115(support,h,float(substep+1)/substeps115,h/iterations)
			_solve_torso_contacts()
			_solve_pelvis_contacts115()
			for i in FLOOR_PARTICLES115:
				_point_contact(i,radius[i],PARTICLE_NAMES[i])
			_extension_contact("boot_n","near_shin")
			_extension_contact("boot_f","far_shin")
			_extension_contact("shield","shield")
			_extension_contact("head","head")
		_shield_rolls(h)
		# Derive velocities.
		var drag: float = 1.0-AIR_DRAG*h
		v = ((x-x_prev)/h*drag).limit_length(MAX_SPEED)
		omega = clampf(wrap_angle(theta-theta_prev)/h*drag,-14.0,14.0)
		pelvis_v=((pelvis_x-pelvis_prev)/h*drag).limit_length(MAX_SPEED)
		pelvis_omega=clampf(wrap_angle(pelvis_theta-pelvis_theta_prev)/h*drag,-14.0,14.0)
		shield_omega115=clampf(wrap_angle(shield_theta115-shield_previous115)/h*drag,-14.0,14.0)
		shield_omega115-=clampf(shield_omega115,-shield_ground_roll117/h,shield_ground_roll117/h)
		for foot in feet115.values():
			foot.omega=clampf(wrap_angle(float(foot.angle)-float(foot.previous))/h*drag,-14.0,14.0)
			var roll_loss:float=float(foot.get("ground_roll117",0.0))/h
			foot.omega-=clampf(float(foot.omega),-roll_loss,roll_loss)
		for i in range(COUNT):
			vel[i] = ((p[i]-prev[i])/h*drag).limit_length(MAX_SPEED)
		# A torque acts on velocities, so after they are derived from positions
		# (applied before, it was overwritten and never acted: body14-16).
		if support.is_empty():_damp_joints(h)
	if not support.is_empty():_damp_joints(dt)
	# Trunk or helmet: riders often land on head and shoulders first.
	if core_contact and not thudded:
		_landing_thud()
	if rest>0.0:
		# Only the trunk and parts lying on the floor lose energy this way; a
		# limb still dropping must finish its fall (a global damping froze a
		# shield arm in the air, phys114-articulation02).
		var keep: float = exp(-8.0*rest*dt)
		if chest_contact115:
			v = _floor_rest_velocity117(v,keep,dt)
			omega *= keep
		if pelvis_contact115:
			pelvis_v=_floor_rest_velocity117(pelvis_v,keep,dt)
			pelvis_omega*=keep
		# Shield contact already supplies load-dependent rolling resistance
		# and reciprocal strap damping. An extra whole-shield brake here also
		# slowed the still-falling hand, extending the final collapse.
		for i in range(COUNT):
			if touching[i]: vel[i] = _floor_rest_velocity117(vel[i],keep,dt)
	if grounded_age<0.0 and not contacts.is_empty(): grounded_age = 0.0
	elif grounded_age>=0.0: grounded_age += dt
	# Measured trunk motion (smoothed over ~0.15 s). The derived velocity of a
	# trunk braced on a leg carries 40-90 px/s of solver residue while it does
	# not move at all, which kept the props rule from ever acting
	# (phys114-trace06).
	# Signed averages: a still trunk jitters by a fraction of a pixel each step,
	# which an averaged speed read as 45 px/s of motion (phys114-trace08).
	var blend: float = 1.0-exp(-dt/.15)
	trunk_drift = trunk_drift.lerp((x-step_x)/dt,blend)
	trunk_spin = lerpf(trunk_spin,wrap_angle(theta-step_theta)/dt,blend)
	trunk_speed = trunk_drift.length()
	trunk_turn = absf(trunk_spin)
	last_x = x
	last_theta = theta
	has_last = true

func _floor_rest_velocity117(value:Vector2,keep:float,dt:float) -> Vector2:
	# The positional contacts already provide load-limited Coulomb friction.
	# Additional cloth/soil settling drag must not grow without bound with
	# speed: exp(-8*t) used to remove ~58 px/s in one tick at 900 px/s,
	# swallowing the high-energy slide. Bound this EXTRA tangent resistance
	# by a gravity-scale acceleration. Low-speed settling and normal/angular
	# dissipation retain their previous response; no pose or stop time is set.
	var tangent_limit:float=FRICTION*GRAVITY*rest*dt
	return Vector2(value.x-clampf(value.x*(1.0-keep),-tangent_limit,tangent_limit),value.y*keep)

func display_points() -> PackedVector2Array:
	# The drawn skeleton: solver directions, but EXACT bone lengths and joint
	# ranges, so a sub-pixel contact residual is never shown as a stretched
	# bone or an over-bent knee. Physics state itself is untouched.
	var solved: PackedVector2Array = p
	p = p.duplicate()
	for bone in bones:
		var start: Vector2 = end_position(bone[0])
		var direction: Vector2 = p[bone[1]]-start
		if direction.length_squared()>.000001:
			var moved: Vector2 = start+direction.normalized()*float(bone[2])
			var shift: Vector2 = moved-p[bone[1]]
			p[bone[1]] = moved
			# Carry the rest of the chain with its parent joint.
			for other in bones:
				if other[0] is int and int(other[0])==bone[1]: p[other[1]] = p[other[1]]+shift
	for joint in joints:
		var value: float = _in_range(_flex(joint),float(joint.lo))
		if value>float(joint.hi):
			var to_hi: float = value-float(joint.hi)
			var to_lo: float = float(joint.lo)+TAU-value
			_rotate_chain(joint.chain,end_position(joint.pivot),_world_turn(joint,-to_hi if to_hi<=to_lo else to_lo))
	var angle: float = neck_angle()
	if absf(angle)>neck_limit:
		var neck: Vector2 = anchor("neck")
		p[HEAD] = neck+(p[HEAD]-neck).rotated(signf(angle)*neck_limit-angle)
	var result: PackedVector2Array = p
	p = solved
	return result

func motion() -> float:
	# Largest speed of any part, including the rim of the spinning torso.
	var fastest: float = maxf(v.length()+absf(omega)*60.0,pelvis_v.length()+absf(pelvis_omega)*30.0)
	for i in range(COUNT):
		fastest = maxf(fastest,vel[i].length())
	return fastest

func point_velocity(index: int) -> Vector2:
	return vel[index]

func segment_spin(a, b: int) -> float:
	var start: Vector2 = end_position(a)
	var start_velocity: Vector2 = anchor_velocity(a) if a is String else vel[a]
	var r: Vector2 = p[b]-start
	return r.cross(vel[b]-start_velocity)/maxf(r.length_squared(),1.0)

func apply_impulse115(part: String, point: Vector2, impulse: Vector2, brace_share:=0.0) -> void:
	# External impulse at the actual contact. In particular a shield-edge hit
	# contributes its lever torque, instead of translating the hand alone.
	if part=="shield" and extensions.has(part):
		vel[HAND_L]=vel[HAND_L]+impulse*inv_mass[HAND_L]
		shield_omega115+=(point-p[HAND_L]).cross(impulse)/shield_inertia115
	elif part=="head" and extensions.has(part):
		var data: Dictionary=extensions[part]
		_impulse_segment115(data.a,data.b,point,impulse)
	elif part=="lance":
		# Two contact points on one shaft. Transfer the supported share
		# to the upper arm and the residual couple to the torso so the
		# original net impulse and torque about the rider are preserved.
		var stock=impulse*clampf(brace_share,0.0,1.0)
		if stock.length_squared()>0.0:
			var pocket=end_position("shoulder_r").lerp(p[ELBOW_R],Load152.REST)
			_impulse_segment115("shoulder_r",ELBOW_R,pocket,stock)
			omega+=(point-pocket).cross(stock)/inertia
		_impulse_segment115(ELBOW_R,HAND_R,point,impulse-stock)
	elif part=="flank":
		# A low hit loads both sides of the waist joint. Apply the two
		# shares at the same contact point to preserve net force and torque.
		var upper=impulse*.36
		pelvis_v+=(impulse-upper)/pelvis_mass
		pelvis_omega+=(point-pelvis_x).cross(impulse-upper)/pelvis_inertia
		v+=upper/mass
		omega+=(point-x).cross(upper)/inertia
	else:
		v+=impulse/mass
		omega+=(point-x).cross(impulse)/inertia

func _impulse_segment115(a, b: int, point: Vector2, impulse: Vector2) -> void:
	var start: Vector2 = end_position(a)
	var axis: Vector2 = p[b]-start
	var gradient: Vector2 =Vector2(-axis.y,axis.x)/maxf(axis.length_squared(),.001)
	var first: Vector2 =-gradient*(point-p[b]).cross(impulse)
	vel[b]=vel[b]+(impulse-first)*inv_mass[b]
	if a is String:
		var pelvic: bool =pelvis_anchors.has(a)
		_root_impulse115(pelvic,first,(start-(pelvis_x if pelvic else x)).cross(first),1.0,true)
	else:
		vel[a]=vel[a]+first*inv_mass[a]

func _support_rigid115(pelvic: bool, local: Vector2, current: Vector2, previous: Vector2, half_width: float, friction: float, tag: String) -> void:
	var angle: float =pelvis_theta if pelvic else theta
	var r: Vector2 =local.rotated(angle)
	var point: Vector2 =(pelvis_x if pelvic else x)+r
	if absf(point.x-current.x)>half_width: return
	# Finite curved saddle, with a shallow seat and rising pommel/cantle.
	# Its normal carries the rider inward; an infinite centre spring would
	# keep a struck pelvis attached even after it clears the saddle rim.
	var dx: float =point.x-current.x
	var curvature: float =.024 if tag=="saddle" else 0.0
	var normal_axis: Vector2 =Vector2(-2.0*curvature*dx,-1).normalized()
	var depth: float =(point.y-current.y+curvature*(dx*dx-121.0))/sqrt(1.0+pow(2.0*curvature*dx,2))
	if depth<=0.0 or depth>22.0: return
	var m: float = pelvis_mass if pelvic else mass
	var moment: float = pelvis_inertia if pelvic else inertia
	var normal: float =depth/(1.0/m+pow(r.cross(normal_axis),2)/moment)
	_root_impulse115(pelvic,normal_axis,r.cross(normal_axis),normal,false)
	var before: Vector2 =(pelvis_prev if pelvic else x_prev)+local.rotated(pelvis_theta_prev if pelvic else theta_prev)
	var axis: Vector2 =Vector2(-normal_axis.y,normal_axis.x)
	var travel: float =(point-before-current+previous).dot(axis)
	var tangent: float =clampf(-travel/(1.0/m+pow(r.cross(axis),2)/moment),-friction*normal,friction*normal)
	_root_impulse115(pelvic,axis,r.cross(axis),tangent,false)
	support_contacts115[tag]=true

func seat_facing134()->bool:
	# Beyond 60 degrees the side of the pelvis faces the horse. A
	# single rotated hip corner can no longer act as a full saddle.
	return hip_down_axis().dot(Vector2.DOWN)>.50

func _mounted_contacts115(support: Dictionary, h: float, alpha: float, motor_h: float) -> void:
	var saddle_before: Vector2=support.saddle_previous
	var saddle_now: Vector2=support.saddle
	var saddle: Vector2 =saddle_before.lerp(saddle_now,alpha)
	var old: Vector2 =saddle_before.lerp(saddle_now,maxf(0.0,alpha-1.0/SUBSTEPS))
	var upright: bool =seat_facing134()
	if upright:
		for local in support.seat_points:
			_support_rigid115(true,local,saddle,old,float(support.width),float(support.friction),"saddle")
	# Conscious thigh/seat bracing applies a bounded torque against the horse,
	# only while the finite saddle is actually carrying the pelvis. It cannot
	# orient a free body in midair or hold the rider through an arbitrarily hard hit.
	if support_contacts115.has("saddle") and float(support.get("brace_torque",0.0))>0.0:
		var turn: float =wrap_angle(hip_down_axis().angle()-PI*.5-float(support.get("pelvis_angle",0.0)))
		# Use the current constrained trajectory, not the previous substep's
		# angular rate. Share the finite torque budget between solver sweeps;
		# implicit damping avoids repeatedly amplifying a corrective impulse.
		var angular_rate:float=wrap_angle(pelvis_theta-pelvis_theta_prev)/h
		var brace_step:float=h*motor_h/pelvis_inertia
		var response:float=1.0+16000000.0*brace_step+1300000.0*brace_step/h
		var torque:float=clampf((-16000000.0*turn-1300000.0*angular_rate)/response,-float(support.brace_torque),float(support.brace_torque))
		pelvis_theta+=torque*brace_step
	# A conscious rider can squeeze the saddle between the thighs while
	# briefly out of the seat during suspension. Resist only excess pitch;
	# the hips can still translate and lose contact, without a vertical pull.
	if upright and absf(pelvis_x.x-saddle.x)<26.0 and absf(pelvis_x.y-saddle.y+10.0)<18.0:
		var grip:float=float(support.get("thigh_grip132",0.0))
		if grip>0.0:
			var turn:float=wrap_angle(hip_down_axis().angle()-PI*.5-float(support.get("pelvis_angle",0.0)))
			var excess:float=absf(turn)-.22
			if excess>0.0:
				var outward:float=signf(turn)
				var rate:float=outward*wrap_angle(pelvis_theta-pelvis_theta_prev)/h
				var brace_step:float=h*motor_h/pelvis_inertia
				var limit:float=5200000.0*grip
				var k:float=32000000.0
				var c:float=2.0*sqrt(k*pelvis_inertia)
				var response:float=1.0+k*brace_step+c*brace_step/h
				var torque:float=clampf((k*excess+c*rate)/response,0.0,limit)
				pelvis_theta-=outward*torque*brace_step
	for side in ["near","far"]:
		var index: int =ANKLE_N if side=="near" else ANKLE_F
		var knee: int =KNEE_N if side=="near" else KNEE_F
		if (p[index]-p[knee]).normalized().y<.25:continue
		var iron_before: Vector2=support.feet_previous[side]
		var iron: Vector2=iron_before.lerp(support.feet[side],alpha)
		var point: Vector2=p[index]
		var depth: float =point.y-iron.y
		if absf(point.x-iron.x)<float(support.get("iron_width",14.0)) and depth>0.0 and depth<12.0:
			p[index]=Vector2(point.x,point.y-depth)
			var travel: float =point.x-prev[index].x-(iron.x-iron_before.lerp(support.feet[side],maxf(0.0,alpha-1.0/SUBSTEPS)).x)
			p[index]=p[index]-Vector2(clampf(travel,-depth*.65,depth*.65),0)
			support_contacts115[side]=true
	# A loose rein has a finite grip. It is not a fixed hand attachment, and
	# becomes ineffective once the wrist is pulled outside its slack range.
	if bool(support.get("rein_grip",false)):
		var rein: Vector2=Vector2(support.rein_previous).lerp(support.rein,alpha)
		var delta: Vector2 =p[HAND_L]-rein
		var length: float = delta.length()
		var slack: float =float(support.rein_length)
		if length>slack and length<slack+20.0:
			var pull: float =minf((length-slack)/inv_mass[HAND_L],float(support.rein_force)*h*h/2.0)
			p[HAND_L]=p[HAND_L]-delta/length*pull*inv_mass[HAND_L]
			support_contacts115.rein=true
	# Horse neck contact supports a limp chest/head. This contact belongs to
	# the mounted phase only; a detached rider cannot be scooped up again.
	if support.has("crest"):
		for index in range(support.crest.size()-1):
			var a: Vector2=support.crest[index]
			var b: Vector2=support.crest[index+1]
			if absf(b.x-a.x)<.01: continue
			for part in ["chest"]:
				var point: Vector2 =x
				var fraction: float =(point.x-a.x)/(b.x-a.x)
				if fraction<0.0 or fraction>1.0: continue
				var floor_y: float =lerpf(a.y,b.y,fraction)-13.0
				var depth: float =point.y-floor_y
				if depth<=0.0 or depth>20.0: continue
				x.y-=depth
				support_contacts115[part]=true
			if not extensions.has("head"):continue
			var head:Dictionary=extensions.head
			# The captured radius encloses EVERY helmet/jaw vertex at any
			# angle. Skip only segments which cannot possibly touch that disk.
			# Previously all 20-35 outline points were transformed against
			# every crest segment even with an upright rider well above it.
			var head_centre:Vector2=p[HEAD]
			var reach:float=float(head.reach)+.01
			if head_centre.y+reach<minf(a.y,b.y) or head_centre.x+reach<minf(a.x,b.x) or head_centre.x-reach>maxf(a.x,b.x):continue
			var deepest: float =0.0
			var contact: Vector2 =Vector2.ZERO
			var head_turn:float=(head_centre-end_position(head.a)).angle()-float(head.angle0)
			for offset in head.offsets:
				var point: Vector2 =head_centre+Vector2(offset).rotated(head_turn)
				var fraction: float =(point.x-a.x)/(b.x-a.x)
				if fraction<0.0 or fraction>1.0:continue
				var depth: float =point.y-lerpf(a.y,b.y,fraction)
				if depth>deepest and depth<24.0:deepest=depth;contact=point
			if deepest>0.0:
				# The jaw/shell contact turns the head about its neck and passes
				# force into the trunk; it does not pin the skull's centre upward.
				_push_extension115(head,contact,Vector2.UP,minf(deepest,EXTENSION_PUSH))
				support_contacts115.head=true


func _prepare_thigh_contact123()->void:
	# Exact retained chest collision outline, not an expanded torso-centre
	# capsule or an initial-distance envelope. Cache the four-sided hull.
	thigh_hull123=Geometry2D.convex_hull(corners)
	if thigh_hull123.size()>1 and thigh_hull123[0].is_equal_approx(thigh_hull123[-1]):thigh_hull123.resize(thigh_hull123.size()-1)
	var signed_area=0.0
	for index in range(thigh_hull123.size()):signed_area+=thigh_hull123[index].cross(thigh_hull123[(index+1)%thigh_hull123.size()])
	if signed_area<0.0:thigh_hull123.reverse()
	# Immutable in chest-local space for the lifetime of this capture.
	chest_max_y135=-INF
	var radius2:=0.0
	for vertex in thigh_hull123:
		chest_max_y135=maxf(chest_max_y135,vertex.y)
		radius2=maxf(radius2,vertex.length_squared())
	chest_radius135=sqrt(radius2)
	thigh_normals123.clear()
	for index in range(thigh_hull123.size()):
		var edge=thigh_hull123[(index+1)%thigh_hull123.size()]-thigh_hull123[index]
		thigh_normals123.append(Vector2(edge.y,-edge.x).normalized())
	thigh_length123=float(bones[4][2])
	assert(thigh_length123>0.0 and thigh_hull123.size()>=3,"T1 requires the captured chest and near-thigh geometry")

func _chest_sample123(world:Vector2)->Dictionary:
	var local=(world-x).rotated(-theta)
	var max_plane=-INF;var plane_index=-1
	var closest=Vector2.ZERO;var closest2=INF
	for index in range(thigh_hull123.size()):
		var a:Vector2=thigh_hull123[index];var b:Vector2=thigh_hull123[(index+1)%thigh_hull123.size()]
		var edge=b-a
		var separation=(local-a).dot(thigh_normals123[index])
		if separation>max_plane:max_plane=separation;plane_index=index
		var nearest=a+edge*clampf((local-a).dot(edge)/maxf(edge.length_squared(),.000001),0.0,1.0)
		var distance2=local.distance_squared_to(nearest)
		if distance2<closest2:closest2=distance2;closest=nearest
	var distance=max_plane
	var normal:Vector2=thigh_normals123[plane_index]
	if max_plane>0.0:
		distance=sqrt(closest2)
		if distance>.000001:normal=(local-closest)/distance
	else:
		closest=local-normal*distance
	return {"distance":distance,"normal":normal.rotated(theta),"surface":x+closest.rotated(theta)}

func _thigh_geometry123()->Dictionary:
	# Only the near leg shares this plane. The far leg's projected overlap
	# is not a physical collision. One deepest sample shares one force budget.
	if thigh_hull123.is_empty():return {}
	var hip:Vector2=anchor("hip_n");var knee:Vector2=p[KNEE_N]
	# Conservative capsule/circle rejection only. The exact sampled surface
	# remains unchanged whenever contact is possible; no reduced sampling.
	# The three sample centres are collinear. If even the uppermost
	# projection of the sampled segment is below the local armour bounds,
	# no sample can reach any edge. Keep a margin for float32 rounding.
	var lower_limit:=chest_max_y135+float(radius[KNEE_N])+1.0
	var first:=hip.lerp(knee,THIGH_SAMPLES123[0])
	if minf((first-x).rotated(-theta).y,(knee-x).rotated(-theta).y)>lower_limit:return {}
	var axis:=knee-hip
	var broad_fraction:=clampf((x-hip).dot(axis)/maxf(axis.length_squared(),.000001),0.0,1.0)
	var bound:=chest_radius135+float(radius[KNEE_N])+1.0
	if x.distance_squared_to(hip+axis*broad_fraction)>bound*bound:return {}
	var result:Dictionary={};var deepest=0.0
	for fraction in THIGH_SAMPLES123:
		var point=hip.lerp(knee,float(fraction))
		var sample=_chest_sample123(point)
		var depth=float(radius[KNEE_N])-float(sample.distance)
		if depth>deepest:
			deepest=depth
			result={"point":point,"surface":sample.surface,"normal":sample.normal,"fraction":float(fraction),"depth":depth,"hip":hip}
	return result

func _thigh_jacobian123(contact:Dictionary)->Dictionary:
	var n:Vector2=contact.normal;var fraction=float(contact.fraction)
	var chest_g=-n
	# For a rotating face, use Q (or its projection along n) for the lever.
	# This includes the face-normal rotation term in the signed distance.
	var chest_turn=-(Vector2(contact.point)-x).cross(n)
	var pelvis_g=n*(1.0-fraction)
	var pelvis_turn=(Vector2(contact.hip)-pelvis_x).cross(pelvis_g)
	var knee_g=n*fraction
	var weight=chest_g.length_squared()/mass+chest_turn*chest_turn/inertia+pelvis_g.length_squared()/pelvis_mass+pelvis_turn*pelvis_turn/pelvis_inertia+knee_g.length_squared()*inv_mass[KNEE_N]
	return {"chest":chest_g,"chest_turn":chest_turn,"pelvis":pelvis_g,"pelvis_turn":pelvis_turn,"knee":knee_g,"weight":weight}

func _abdominal_contact116(h: float, damp:bool=false) -> void:
	var contact=_thigh_geometry123()
	if contact.is_empty():return
	var j=_thigh_jacobian123(contact)
	var depth=float(contact.depth);var weight=float(j.weight)
	if weight<.000000001:return
	# Convert the existing angular law using the captured thigh length L:
	# U=k_angle*(depth/L)^3/3, hence F=k_angle*depth^2/L^3.
	# This is a bounded game-scale contact approximation, not tissue data.
	var stiffness=75000000.0/pow(thigh_length123,3)
	var force_cap=3000000.0/thigh_length123
	var force=minf(force_cap,stiffness*depth*depth)
	var impulse=0.0
	if damp:
		var rate=Vector2(j.chest).dot(v)+float(j.chest_turn)*omega+Vector2(j.pelvis).dot(pelvis_v)+float(j.pelvis_turn)*pelvis_omega+Vector2(j.knee).dot(vel[KNEE_N])
		# Use the actual tangent of the capped elastic law. At the force cap
		# the potential is locally linear; do not invent an infinite stiffness.
		var tangent=2.0*stiffness*depth if stiffness*depth*depth<force_cap else 0.0
		var desired=-rate*(1.0-exp(-2.0*sqrt(tangent*weight)*h))/weight
		# Damping opposes motion without creating a tensile/adhesive contact.
		# Elastic and damping impulses share one substep normal-load budget.
		var opening_budget=maxf(0.0,Vector2(contact.normal).dot(thigh_normal_vector123))
		var remaining=maxf(0.0,force_cap*motor_step115-thigh_normal_impulse123)
		impulse=clampf(desired,-opening_budget,remaining)
		v+=Vector2(j.chest)*impulse/mass;omega+=float(j.chest_turn)*impulse/inertia
		pelvis_v+=Vector2(j.pelvis)*impulse/pelvis_mass;pelvis_omega+=float(j.pelvis_turn)*impulse/pelvis_inertia
		vel[KNEE_N]=vel[KNEE_N]+Vector2(j.knee)*impulse*inv_mass[KNEE_N]
	else:
		var remaining=maxf(0.0,force_cap*motor_step115-thigh_normal_impulse123)
		impulse=minf(depth/weight,minf(force*motor_step115*h,remaining*motor_step115))
		x+=Vector2(j.chest)*impulse/mass;theta+=float(j.chest_turn)*impulse/inertia
		pelvis_x+=Vector2(j.pelvis)*impulse/pelvis_mass;pelvis_theta+=float(j.pelvis_turn)*impulse/pelvis_inertia
		p[KNEE_N]=p[KNEE_N]+Vector2(j.knee)*impulse*inv_mass[KNEE_N]
		var normal_impulse=impulse/maxf(motor_step115,.000001)
		thigh_normal_impulse123+=normal_impulse
		thigh_normal_vector123+=Vector2(contact.normal)*normal_impulse


func _prepare_trunk_contact123()->void:
	trunk_separating_edge126 = -1
	# Keep the existing hard outlines. The renderer blends the intervening
	# y=-45..-8 abdomen: do not fill that bridge with two rigid cut faces.
	trunk_hull123=Geometry2D.convex_hull(pelvis_corners)
	if trunk_hull123.size()>1 and trunk_hull123[0].is_equal_approx(trunk_hull123[-1]):trunk_hull123.resize(trunk_hull123.size()-1)
	var area=0.0
	for i in range(trunk_hull123.size()):area+=trunk_hull123[i].cross(trunk_hull123[(i+1)%trunk_hull123.size()])
	if area<0.0:trunk_hull123.reverse()
	trunk_normals123.clear()
	for i in range(trunk_hull123.size()):
		var edge=trunk_hull123[(i+1)%trunk_hull123.size()]-trunk_hull123[i]
		trunk_normals123.append(Vector2(edge.y,-edge.x).normalized())
	# Fixed captured length of this trunk segment, not a per-pose force knob.
	# d/L converts the existing finite abdominal angular material to strain.
	trunk_length123=waist_pelvis.length()
	assert(trunk_length123>0.0 and trunk_hull123.size()>=3,"T3 requires captured hard pelvis geometry and waist length")

func _trunk_geometry123()->Dictionary:
	# Convex SAT over both sets of faces. A nonnegative separating face
	# means no contact, including edge/edge crossings without an inside
	# vertex. The deepest incident vertex defines the local gap derivative.
	var chest_frame:=Transform2D(theta,x);var hip_frame:=Transform2D(pelvis_theta,pelvis_x)
	var chest:PackedVector2Array=chest_frame*thigh_hull123
	var hip:PackedVector2Array=hip_frame*trunk_hull123
	# Successive solver sweeps commonly separate on the same face. Test it
	# against the new vertices. On overlap the original ordering (including
	# ties between contact features) still decides the exact constraint.
	if trunk_separating_edge126>=0:
		var chest_face:=trunk_separating_reference126==0
		var incident:=hip if chest_face else chest
		var point:=chest[trunk_separating_edge126] if chest_face else hip[trunk_separating_edge126]
		var normal:=chest_frame.basis_xform(thigh_normals123[trunk_separating_edge126]) if chest_face else hip_frame.basis_xform(trunk_normals123[trunk_separating_edge126])
		var separated:=true
		for vertex in incident:
			if (vertex-point).dot(normal)<0:
				separated=false
				break
		if separated:return {}
	var result:Dictionary={};var best=-INF
	for reference in range(2):
		var vertices:PackedVector2Array=chest if reference==0 else hip
		var incident:PackedVector2Array=hip if reference==0 else chest
		var normals:PackedVector2Array=thigh_normals123 if reference==0 else trunk_normals123
		var frame:Transform2D=chest_frame if reference==0 else hip_frame
		for edge in range(vertices.size()):
			var n:=frame.basis_xform(normals[edge]);var separation:=INF;var vertex:=-1
			for i in range(incident.size()):
				var gap:=(incident[i]-vertices[edge]).dot(n)
				if gap<separation:separation=gap;vertex=i
			if separation>=0.0:
				trunk_separating_reference126=reference
				trunk_separating_edge126=edge
				return {}
			if separation>best:
				best=separation
				result={"depth":-separation,"normal":n,"point":incident[vertex],"reference":reference,"edge":edge,"vertex":vertex}
	return result

func _trunk_gap123(reference:int,edge:int,vertex:int)->float:
	# Expose the actual selected feature for independent gradient probes.
	if reference==0:
		var q=pelvis_x+trunk_hull123[vertex].rotated(pelvis_theta)
		return (q-x-thigh_hull123[edge].rotated(theta)).dot(thigh_normals123[edge].rotated(theta))
	var q=x+thigh_hull123[vertex].rotated(theta)
	return (q-pelvis_x-trunk_hull123[edge].rotated(pelvis_theta)).dot(trunk_normals123[edge].rotated(pelvis_theta))

func _trunk_jacobian123(contact:Dictionary)->Dictionary:
	var n:Vector2=contact.normal;var q:Vector2=contact.point
	var chest_g=-n if int(contact.reference)==0 else n
	var hip_g=-chest_g
	# Signed SAT gap includes the rotating reference face normal. Applying
	# both reactions at Q keeps force and torque reciprocal, even deep in
	# overlap; this is a local separating-axis potential, not a full manifold.
	var chest_turn=(q-x).cross(chest_g);var hip_turn=(q-pelvis_x).cross(hip_g)
	var weight=1.0/mass+chest_turn*chest_turn/inertia+1.0/pelvis_mass+hip_turn*hip_turn/pelvis_inertia
	return {"chest":chest_g,"chest_turn":chest_turn,"pelvis":hip_g,"pelvis_turn":hip_turn,"weight":weight}

func _trunk_contact123(h:float,damp:bool=false)->void:
	var contact=_trunk_geometry123()
	if contact.is_empty():return
	var j=_trunk_jacobian123(contact);var depth=float(contact.depth);var weight=float(j.weight)
	var stiffness=75000000.0/pow(trunk_length123,3);var force_cap=3000000.0/trunk_length123
	var force=minf(force_cap,stiffness*depth*depth);var impulse=0.0
	if damp:
		var rate=Vector2(j.chest).dot(v)+float(j.chest_turn)*omega+Vector2(j.pelvis).dot(pelvis_v)+float(j.pelvis_turn)*pelvis_omega
		var tangent=2.0*stiffness*depth if stiffness*depth*depth<force_cap else 0.0
		var desired=-rate*(1.0-exp(-2.0*sqrt(tangent*weight)*h))/weight
		var opening=maxf(0.0,Vector2(j.pelvis).dot(trunk_vector123))
		var remaining=maxf(0.0,force_cap*motor_step115-trunk_impulse123)
		impulse=clampf(desired,-opening,remaining)
		v+=Vector2(j.chest)*impulse/mass;omega+=float(j.chest_turn)*impulse/inertia
		pelvis_v+=Vector2(j.pelvis)*impulse/pelvis_mass;pelvis_omega+=float(j.pelvis_turn)*impulse/pelvis_inertia
	else:
		var remaining=maxf(0.0,force_cap*motor_step115-trunk_impulse123)
		impulse=minf(depth/weight,minf(force*motor_step115*h,remaining*motor_step115))
		x+=Vector2(j.chest)*impulse/mass;theta+=float(j.chest_turn)*impulse/inertia
		pelvis_x+=Vector2(j.pelvis)*impulse/pelvis_mass;pelvis_theta+=float(j.pelvis_turn)*impulse/pelvis_inertia
		var applied=impulse/maxf(motor_step115,.000001)
		trunk_impulse123+=applied;trunk_vector123+=Vector2(j.pelvis)*applied

func _damp_neck116(h:float) -> void:
	# The head hinge needs the same finite, reciprocal relative damping as
	# the limb joints. Never pin the helmet or brake the whole body.
	var neck:Vector2=anchor("neck")
	var arm:Vector2=p[HEAD]-neck
	var g:Vector2=Vector2(-arm.y,arm.x)/maxf(arm.length_squared(),.001)
	var root_g:Vector2=-g
	var turn:float=-1.0+(neck-x).cross(root_g)
	var weight:float=root_g.length_squared()/mass+turn*turn/inertia+g.length_squared()*inv_mass[HEAD]
	var rate:float=root_g.dot(v)+turn*omega+g.dot(vel[HEAD])
	var impulse:float=-rate*(1.0-exp(-8.0*h))/weight
	v+=root_g*impulse/mass
	omega+=turn*impulse/inertia
	vel[HEAD]=vel[HEAD]+g*impulse*inv_mass[HEAD]

# Leg separation loads passive tissue across the pelvis. Compare relative
# flexion only. There is no target inclination or world-space rest pose.
func _split_tissue132(dt:float,damp:bool=false)->void:
	# In flight an awake rider can still deliberately separate the legs.
	# Once loaded on the pelvis (or limp), extreme separation loads both
	# hips, even when the far thigh is outside the frontal armour hull.
	if mounted_torso_control122:return
	# A planted pair of shins can carry the whole load even if the pelvis
	# itself is off the ground. Resist the split only while supported.
	var both_shins:=contacts.has("near_shin") and contacts.has("far_shin")
	if conscious and not pelvis_contact115 and not both_shins:return
	var near_hip:Joint115=fast_joints115[4]
	var far_hip:Joint115=fast_joints115[6]
	var flex_gap:float=_fast_flex115(near_hip)-_fast_flex115(far_hip)
	var strain:float=absf(flex_gap)-(1.00 if both_shins else 1.15)
	if strain<=0.0:return
	var root_n:Vector2=_joint_anchor115(near_hip)
	var root_f:Vector2=_joint_anchor115(far_hip)
	var a:Vector2=p[KNEE_N]-root_n
	var b:Vector2=p[KNEE_F]-root_f
	var side:float=facing*signf(flex_gap)
	var gn:Vector2=side*Vector2(a.y,-a.x)/maxf(a.length_squared(),.001)
	var gf:Vector2=side*Vector2(-b.y,b.x)/maxf(b.length_squared(),.001)
	var gp:Vector2=-gn-gf
	var spin:float=-(root_n-pelvis_x).cross(gn)-(root_f-pelvis_x).cross(gf)
	var w:float=gn.length_squared()*inv_mass[KNEE_N]+gf.length_squared()*inv_mass[KNEE_F]+gp.length_squared()/pelvis_mass+spin*spin/pelvis_inertia
	if w<.000000001:return
	var k:float=3000000.0
	var cap:float=1800000.0
	if damp:
		var rate:float=gn.dot(vel[KNEE_N])+gf.dot(vel[KNEE_F])+gp.dot(pelvis_v)+spin*pelvis_omega
		var tangent:float=2.0*k*strain if k*strain*strain<cap else 0.0
		var impulse:float=-rate*(1.0-exp(-2.0*sqrt(tangent*w)*dt))/w
		vel[KNEE_N]=vel[KNEE_N]+gn*impulse*inv_mass[KNEE_N]
		vel[KNEE_F]=vel[KNEE_F]+gf*impulse*inv_mass[KNEE_F]
		pelvis_v+=gp*impulse/pelvis_mass
		pelvis_omega+=spin*impulse/pelvis_inertia
	else:
		var impulse:float=-minf(strain/w,minf(cap,k*strain*strain)*dt*motor_step115)
		p[KNEE_N]=p[KNEE_N]+gn*impulse*inv_mass[KNEE_N]
		p[KNEE_F]=p[KNEE_F]+gf*impulse*inv_mass[KNEE_F]
		pelvis_x+=gp*impulse/pelvis_mass
		pelvis_theta+=spin*impulse/pelvis_inertia

# The thigh and the trunk can each be inside their separate limits while
# together folding the leg through the abdomen. Resist total compression
# across both joints, without steering the body toward the floor. The two
# pelvis-angle terms cancel; the hip still has its offset from the pelvis.
func _fold_resistance136(dt:float, damp:bool=false)->void:
	if mounted_torso_control122 or not (contacts.has("head") or chest_contact115 or pelvis_contact115):return
	var flexion:=spine_flex()
	if flexion<-.20:return
	for index in [4,6]:
		var hip:Joint115=fast_joints115[index]
		var depth:=flexion+_fast_flex115(hip)-1.80
		if depth<=0.0:continue
		var pivot:=_joint_anchor115(hip)
		var axis:=p[hip.child]-pivot
		var g:=Vector2(axis.y,-axis.x)*facing/maxf(axis.length_squared(),.001)
		var turn:=-(pivot-pelvis_x).cross(g)
		var weight:=1.0/inertia+turn*turn/pelvis_inertia+g.length_squared()*(1.0/pelvis_mass+inv_mass[hip.child])
		var k:=28000000.0
		var cap:=4800000.0
		if damp:
			var rate:=facing*omega+turn*pelvis_omega+g.dot(vel[hip.child]-pelvis_v)
			var tangent:=2.0*k*depth if k*depth*depth<cap else 0.0
			var impulse:float=-rate*(1.0-exp(-2.0*sqrt(tangent*weight)*dt))/weight
			omega+=facing*impulse/inertia
			pelvis_v-=g*impulse/pelvis_mass
			pelvis_omega+=turn*impulse/pelvis_inertia
			vel[hip.child]+=g*impulse*inv_mass[hip.child]
		else:
			var impulse:=maxf(-depth/weight,-minf(cap,k*depth*depth)*motor_step115*dt)
			theta+=facing*impulse/inertia
			pelvis_x-=g*impulse/pelvis_mass
			pelvis_theta+=turn*impulse/pelvis_inertia
			p[hip.child]+=g*impulse*inv_mass[hip.child]
			flexion=spine_flex()
