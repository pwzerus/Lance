extends RefCounted
## PERF-136. Once the last queued hit has been delivered, a detached rider's
## next tick depends only on its own body and a flat track. Compute those
## same ticks on private state. Only the fixed clock can consume a tick.
## No Node, event, mutable presentation buffer or save is handed to the job.
const Body=preload("res://scripts/visual/rider_body114.gd")
const STEP=1.0/120.0
const CAPACITY=8
const BURST=2
# All public moving values, including contact history and velocity state
# for an exact return to ordinary solving after a second dismount. Compiled
# joints and broad-phase scratch belong to the solver that created them.
const LIVE=[
	"age","grounded_age","x","x_prev","v","theta","theta_prev","omega",
	"pelvis_x","pelvis_prev","pelvis_v","pelvis_theta","pelvis_theta_prev","pelvis_omega",
	"shield_roll","shield_theta115","shield_previous115","shield_omega115",
	"shield_strap_previous115","shield_ground_roll117","core_contact","torso_contact",
	"pelvis_contact115","chest_contact115","trunk_drift","trunk_spin","trunk_speed",
	"trunk_turn","last_x","last_theta","has_last","thudded","motor_step115",
	"mounted_torso_control122","thigh_normal_impulse123","thigh_normal_vector123",
	"trunk_impulse123","trunk_vector123","trunk_separating_reference126","trunk_separating_edge126"
]
const BUFFERS=[
	"p","prev","vel","touching","feet115","contacts","latest_ground_contact123",
	"ground_feedback117","support_contacts115","previous_flex115"
]

# Main-thread side. A job has a finite length and never waits for the scene.
var ready:Array=[]
var task:=-1
var submitted:=0
var joined:=0
var consumed:=0
var high_water:=0
var failed:=false
var waits_us:=0

# Private to the producer between dispatch and join.
var solver:Body
var batch:Array=[]
var age:=0.0
var grounded:=false
var ground_age:=0.0
var resting:=0.0
var base_angle:=0.0
var awake:=false
var direction:=1
var toppled:=false
var zone:=""

static func muscles(body,conscious114:bool,facing:int,is_toppled:bool,location:String,t:float)->void:
	# Protective reflex while airborne (reach toward the floor behind/below,
	# tuck the chin and knees), then let go once the body is down. An
	# unconscious or dead rider has no reflex at all.
	var relaxed = {"left_elbow":.30,"right_elbow":.30,"near_hip":.20,"far_hip":.20,"near_knee":.35,"far_knee":.35,"neck":0.0}
	if not conscious114:
		body.set_muscles(0.0,relaxed)
		return
	var reach = Vector2(.25,1.0) if is_toppled else Vector2(-.55,1.0)
	var down = body.down_axis()
	var shoulder = wrapf(body.af(down)-atan2(reach.y,reach.x),-PI,PI)
	# In the air the rider keeps his riding seat shape (as unhorsed jousters
	# do) and only reaches back with the arms. Tucking the knees lowered the
	# inertia, and straightening the legs counter-rotated the trunk; either
	# turned the fall into a head-down somersault (phys114-articulation01-03).
	var brace = {"left_upper":shoulder,"right_upper":shoulder,"left_elbow":.35,"right_elbow":.35,
		"near_hip":body.captured("near_hip"),"far_hip":body.captured("far_hip"),
		"near_knee":body.captured("near_knee"),"far_knee":body.captured("far_knee"),"neck":.22*facing,
		"left_elbow_tone":.6,"right_elbow_tone":.6,"near_hip_tone":.5,"far_hip_tone":.5,"near_knee_tone":.5,"far_knee_tone":.5}
	var stunned = .55 if location=="head" else 1.0
	if body.grounded_age<0.0:
		# Airborne: the seat shape is held loosely and the arms are left to
		# their own inertia. A hard backward arm reach pitched the trunk back by
		# reaction and added to the somersault (phys114-trace01/02).
		var air = brace.duplicate()
		air.erase("left_upper")
		air.erase("right_upper")
		# Chin tuck is a finite neck motor, only for a conscious
		# rider falling onto the back. Leave contact to the solver.
		var back=smoothstep(.60,.95,down.x*facing)*smoothstep(.04,.18,t)
		air.neck=lerpf(.22,.32,back)*facing
		body.set_muscles(smoothstep(.06,.16,t)*.22*stunned,air)
		return
	var settle = smoothstep(0.0,.40,body.grounded_age)
	var blended = relaxed.duplicate()
	for key in brace:
		if relaxed.has(key) and not key.ends_with("_tone"):
			blended[key] = lerpf(float(brace[key]),float(relaxed[key]),settle)
		elif not relaxed.has(key):
			blended[key] = brace[key]
	if settle>=1.0:
		blended.erase("left_upper")
		blended.erase("right_upper")
	# Legs go limp on landing. Actively straightening them while lying on the
	# back pushed the trunk into a backward roll onto the helmet
	# (phys114-articulation12); gravity lowers them instead.
	for key in ["near_hip","far_hip","near_knee","far_knee"]:
		blended.erase(key)
	# On the floor the reflex lets go completely: a residual tone would keep
	# pressing limbs against the ground and the body would never come to rest.
	var release_time116:float=.06 if location=="head" else .18
	var tone = .38*exp(-body.grounded_age/release_time116)*stunned
	body.set_muscles(tone if tone>.01 else 0.0,blended)

static func rest(body,dt:float,angle:float,resting114:float,ground_time:float)->float:
	# Energy loss of armour and body on the floor, but only once the TRUNK
	# lies on it: a body balanced on its helmet with the legs up is not at
	# rest and must be free to topple (the first damping froze it there).
	var lying = absf(wrapf(angle,-PI,PI))
	var flat = smoothstep(.75,1.10,lying)*(1.0-smoothstep(2.05,2.40,lying))
	resting114 = minf(resting114+dt,2.0) if body.torso_contact and flat>0.0 else maxf(0.0,resting114-2.0*dt)
	# Dissipation needs trunk contact. A time-only whole-body damper was
	# slowing an unsupported chest in mid-collapse merely because a boot
	# touched down earlier, extending awkward squats for several seconds.
	var late = smoothstep(2.6,3.2,ground_time) if resting114>0.0 else 0.0
	body.rest = maxf(smoothstep(.15,.8,resting114)*flat,late)
	body.rest_all = resting114>1.2
	return resting114

# Deep-copy even packed arrays nested in geometry dictionaries. The regular
# solver updates these in place when it compiles contact patches.
static func private_value(value:Variant)->Variant:
	if value is Dictionary or value is Array:
		var copy=value.duplicate()
		if value is Dictionary:
			for key in value:copy[key]=private_value(value[key])
		else:
			for i in range(value.size()):copy[i]=private_value(value[i])
		return copy
	if typeof(value)>=TYPE_PACKED_BYTE_ARRAY:return value.duplicate()
	return value

func begin(rider)->void:
	solver=Body.new()
	for field in solver.get_property_list():
		if not (int(field.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE):continue
		if field.name in ["fast_bones115","fast_joints115","posterior_pairs115"]:continue
		solver.set(field.name,private_value(rider.body.get(field.name)))
	solver.compile_joints115()
	age=rider.age
	grounded=rider.grounded
	ground_age=rider.ground_age
	resting=rider.resting114
	base_angle=rider.initial_pose.torso_transform.get_rotation()
	awake=rider.conscious114
	direction=int(rider.fighter.direction)
	toppled=rider.toppled
	zone=rider.zone
	pump()

func _produce(length:int)->void:
	for _i in range(length):
		age+=STEP
		muscles(solver,awake,direction,toppled,zone,age)
		# Node2D stores the displayed torso angle as a real_t.
		var theta:float=Vector2(solver.theta,0).x
		resting=rest(solver,STEP,theta+base_angle,resting,ground_age)
		solver.collect_ground_feedback117=true
		solver.step(STEP)
		if grounded:ground_age+=STEP
		if not solver.contacts.is_empty():grounded=true
		var state:Array=[age,solver.rest,solver.tone]
		for key in LIVE:state.append(solver.get(key))
		for key in BUFFERS:
			var values=solver.get(key)
			state.append(values.duplicate(true) if values is Dictionary else values.duplicate())
		batch.append(state)

func _finish()->void:
	if task<0:return
	var at:=Time.get_ticks_usec()
	var status:=WorkerThreadPool.wait_for_task_completion(task)
	waits_us+=Time.get_ticks_usec()-at
	task=-1
	joined+=1
	if status!=OK or batch.size()!=BURST:
		failed=true
		return
	ready.append_array(batch)
	high_water=maxi(high_water,ready.size())
	batch.clear()

func pump()->void:
	if task>=0 and WorkerThreadPool.is_task_completed(task):_finish()
	if task>=0 or failed or ready.size()+BURST>CAPACITY:return
	task=WorkerThreadPool.add_task(_produce.bind(BURST),false,"Detached rider")
	if task<0:failed=true
	else:submitted+=1

# Called after the ordinary prepare step. A disagreement discards the private
# future, so the caller can solve the prepared, authoritative body directly.
func take(body:Body,expected_age:float)->bool:
	if ready.is_empty():_finish()
	if failed or ready.is_empty():return false
	var state:Array=ready.pop_front()
	# A platform exp() may differ by its last double-precision bit on the
	# worker. This tolerance applies to the precondition only. The paired
	# regression still compares the resulting body and every pose exactly.
	if state[0]!=expected_age or state[1]!=body.rest or absf(state[2]-body.tone)>1e-13:
		failed=true
		return false
	var index:=3
	for key in LIVE:
		body.set(key,state[index])
		index+=1
	for key in BUFFERS:
		body.set(key,state[index])
		index+=1
	consumed+=1
	pump()
	return true

func close()->void:
	_finish()
	ready.clear()
