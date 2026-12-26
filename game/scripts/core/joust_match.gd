class_name JoustMatch
extends RefCounted
const HorseSurface113 = preload("res://scripts/core/horse_surface.gd")

const Load152=preload("res://scripts/core/lance_load152.gd")
const Knacks164=preload("res://scripts/core/knacks164.gd")
const MAX_PASSES = 3
# EQUIP-069: post-armour damage a body/helm strike needs to score in full.
# Estimated from balance068 hit data: helm hits on light kit average ~24-29,
# on top plate ~19; 17 turns roughly a third of hits on heavy plate into touches.
const ATTAINT_DAMAGE = 17.0
# RULE-076 gameplay thresholds, not measurements of real injury probability.
const WAR_HEAD_DAMAGE = 50.0
const WAR_HEAD_SPEED = 820.0
const WAR_HEAD_INCIDENCE = .82
const WAR_HEAD_STABILITY = .80
# Cumulative in-match trauma is a gameplay severity budget, not medical data.
# An intact helmet may save the first blow; it is not immunity to repeated
# clean, supported head strikes. Glances and shield hits do not fill it.
const WAR_HEAD_LOAD_LIMIT = 60.0
## FEEL-093 (user: "almost never an unhorsing, everything is blocked or the
## armour is too strong"). Combat constants in one table so the balance test
## can replay the old values on the same seeds. A square strike on the shield
## now carries real momentum into the rider (historically the shield was the
## target and the usual way to unhorse), armour removes a smaller share of a
## blow, base damage is higher and the seat gives way sooner.
const TUNING_V092 = {"damage":19.0,"armor_effect":1.0,"shield_impulse":.28,"shield_glance_impulse":.16,
	"shield_rider_damage":.09,"shield_glance_damage":.035,"balance_loss":.82,"head_balance_loss":.50,"ko_threshold":96.0}
const TUNING_V097 = {"damage":23.0,"armor_effect":.75,"shield_impulse":.70,"shield_glance_impulse":.22,
	"shield_rider_damage":.12,"shield_glance_damage":.04,"balance_loss":1.25,"head_balance_loss":.95,"ko_threshold":58.0}
# REQ-098: fixed-condition targets are game balance, not real injury rates.
const TUNING = {"damage":52.0,"armor_effect":.60,"impulse":70.0,"full_closing_speed":960.0,
	"speed_exponent":.95,"shield_damage":100.0,"shield_impulse":1.0,"shield_glance_impulse":.30,
	"shield_rider_damage":.10,"shield_glance_damage":.02,"balance_loss":1.20,"head_balance_loss":.95,
	"ko_threshold":64.0,"continuous_shield":true}
static var tuning: Dictionary = TUNING
## FEEL-094 (user: "flailing about should make the seat unsteady and a fall
## more likely, and show it in the motion"). Every abrupt change of the
## rider's own motion - lean, lance swing, shield swing, spurring/checking -
## builds "fidget" (velocity changes beyond a free allowance, so one deliberate
## move costs almost nothing but repeated jerks stack). It fades with a ~.8 s
## half-life. Unsteadiness (0..1) lowers the seat's unhorse threshold, raises
## the balance lost to a hit, and drives a visible loose-seat sway that the
## hit anchors share (the body you see wobbling is the body that gets hit).
const FIDGET_FREE = {"lean":3.0,"aim":6.0,"guard":10.0}
const FIDGET_WEIGHT = {"lean":1.6,"aim":1.5,"guard":.6,"drive":1.4}
const FIDGET_DECAY = .9
const UNSTEADY_RANGE = Vector2(4.0,13.0)
const UNSTEADY_THRESHOLD_LOSS = .40
const UNSTEADY_BALANCE_GAIN = .70
## QA A/B only (like `tuning`): 0 switches the whole FEEL-094 seat model off
## (no fidget, no sway kicks) so benches can replay the same seeds without it.
static var unsteady_scale: float = 1.0
# FEEL-097 presentation reactions (never read by hit anchors, damage or KO).
# Leg and horse kicks grow faster than linearly with loading, so a light touch
# barely stirs them while a full strike throws the feet and checks the horse.
const NECK_RANGE = Vector2(-.36,.18)
const HEAD_WHIP = 9.0
const LEG_KICK = {"head":11.0,"body":15.0,"flank":17.0,"shield":8.0}
const HORSE_KICK = 13.0
const START_X = 2200.0
const EXIT_X = 850.0
# PACE-159: a pass ends once the riders are clear of EACH OTHER. The former
# fixed line at each end made a fast horse canter on alone, up to six extra
# seconds, until a slow opponent met off-centre had also crossed the middle.
const CLEAR_GAP159 = 1200.0
const FULL_GAP159 = EXIT_X*2.0
const TROT_SPEED = 210.0
const GALLOP_SPEED = 480.0
const SURGE_SPEED = 515.0
const SPUR_DURATION = 0.0 # Compatibility only; urging now follows the physical hold.
const ACCELERATION = 405.0
const COAST_DECELERATION = 220.0
const START_ACCELERATION = 180.0
const ACCELERATION_SLEW = 1120.0
const GROUND_Y = 0.0
const HIP = Vector2(-18, -168)
const Gait = preload("res://scripts/visual/horse_gait.gd")
const Shield = preload("res://scripts/core/shield_geometry.gd")
const Feedback = preload("res://scripts/core/contact_feedback.gd")
const Condition = preload("res://scripts/core/horse_condition.gd")
const RiderCondition = preload("res://scripts/core/rider_condition.gd")
const Mounted115 = preload("res://scripts/core/mounted_body115.gd")
const Rig115 = preload("res://scripts/core/rider_rig115.gd")
const PairTrace123=preload("res://scripts/core/frame_trace099.gd")
var pair_dispatches123=0
var pair_waits123=0
var pair_completed123=0
var pair_fallbacks123=0
var pair_trace_fallbacks123=0
var pair_cache_fallbacks123=0
var pair_wait_errors123=0
var pair_active_task123=-1

func _advance_pair123(delta: float) -> bool:
	if pair_wait_errors123>0:return false
	if OS.get_thread_caller_id()!=OS.get_main_thread_id():
		_stop_pair123("Mounted update must run on the main thread",false)
		return false
	if pair_active_task123!=-1 or pair_dispatches123!=pair_waits123 or pair_dispatches123!=pair_completed123:
		_stop_pair123("Mounted update has an unfinished task",pair_active_task123>=0)
		return false
	# No worker is dispatched when the opt-in shared trace dictionaries are active.
	# No task can outlive this synchronous call or overlap reset/transfer/contacts.
	var eligible=not PairTrace123.enabled and delta>0.0 and fighters.size()==2 and bodies115.size()==2
	if eligible:
		for index in range(2):
			var rider=bodies115[index]
			if not bool(fighters[index].get("physics115",false)) or rider==null or rider.body==null or rider.detached or rider.transferred or bool(fighters[index].get("unseated",false)):
				eligible=false
	if eligible:
		var keys123: Array=[]
		for index in range(2):
			for stats in [fighters[index].stats,bodies115[index].captured.stats]:
				var key:=str(stats.get("helmet_art",""))+"/"+str(stats.get("armor_art",""))
				if not Rig115.HeadFit._layouts.has(key):Rig115.HeadFit.layout(stats)
				keys123.append(key)
		# FIFO hits do not refresh age. A later miss can evict an earlier hit
		# when the 64-entry cache is full. Check ALL keys after prewarming.
		# Decide serial fallback before any target/velocity input is changed.
		for key in keys123:
			if not Rig115.HeadFit._layouts.has(key):eligible=false
		if not eligible:pair_cache_fallbacks123+=1
	if not eligible:
		pair_fallbacks123+=1
		if PairTrace123.enabled:pair_trace_fallbacks123+=1
		for index in range(fighters.size()):_advance_body115(index,delta)
		return true
	# Both target builders stay on the main thread. Once side 0 has its
	# own targets, that body can solve while side 1 samples its own gait.
	# Neither publishes before the join, so contact order stays identical.
	var first_targets=_pair_target135(0,delta)
	var task_id=_start_pair_task123(bodies115[0],fighters[0],first_targets,delta)
	if task_id<0:
		_stop_pair123("Mounted task could not be started",false)
		return false
	pair_active_task123=task_id
	pair_dispatches123+=1
	bodies115[1].advance(fighters[1],_pair_target135(1,delta),delta)
	var waited=_wait_pair_task123(task_id)
	pair_waits123+=1
	if waited!=OK or pair_completed123!=pair_dispatches123:
		_stop_pair123("Mounted task join failed: code=%d task=%d dispatched=%d completed=%d"%[waited,task_id,pair_dispatches123,pair_completed123],true)
		return false
	pair_active_task123=-1
	# Publish only after both bodies have completed; contacts remain ordered 0/1.
	for index in range(2):_publish_pair123(index)
	return true

func _pair_target135(index:int,delta:float)->Dictionary:
	var f:Dictionary=fighters[index]
	var rider=bodies115[index]
	var targets=physical_targets115(f,rider.in_stride134())
	if delta>0.0:
		f.mount_velocity_y=(Vector2(targets.pose.torso_transform.origin).y-Vector2(rider.previous_targets.pose.torso_transform.origin).y)/delta
	return targets

func _start_pair_task123(rider, value: Dictionary, targets: Dictionary, delta: float) -> int:
	return WorkerThreadPool.add_task(_worker_pair123.bind(rider,value,targets,delta),false,"Mounted bodies")

func _wait_pair_task123(task_id: int) -> int:
	return WorkerThreadPool.wait_for_task_completion(task_id)

func _stop_pair123(message: String, dispatched: bool) -> void:
	pair_wait_errors123+=1
	push_error(message)
	# Do not publish, repeat the step, award a result or save after this fault.
	# An unjoined job may still own the model: ordinary scene disposal is unsafe.
	# Terminate only this game process on that unrecoverable scheduler failure.
	if dispatched:OS.kill(OS.get_process_id())

func _worker_pair123(rider, value: Dictionary, targets: Dictionary, delta: float) -> void:
	rider.advance(value,targets,delta)
	pair_completed123+=1

func _publish_pair123(index: int) -> void:
	var f: Dictionary=fighters[index]
	var rider=bodies115[index]
	# Publish a world body at detachment, before any consumer sees an
	# unseat event. This also covers simulations with no visual taker.
	if rider.detached and rider.in_stride134():
		rider.release_to_world134(physical_targets115(f))
	f._body_pose115=rider.snapshot
	var offset:Vector2=rider.snapshot.seat_offset
	f.seat_offset=offset.x*int(f.direction)
	f.seat_velocity=rider.body.pelvis_v.x*rider.body.facing-float(f.speed)
	# A small shift inside the seat is supported, not a permanent warning.
	# The old horizontal-only gauge could still show 57% after a rider had
	# lifted completely clear of both saddle and irons.
	var lateral115=1.0-smoothstep(8.0,34.0,absf(offset.x))
	var vertical115=1.0-smoothstep(6.0,24.0,absf(offset.y))
	f.seat_support=0.0 if rider.detached else minf(lateral115,vertical115)
	# Local frame, sampled after the fixed solver on both worker paths.
	# A horse's vertical bob or a key tap alone cannot remove support.
	var rear_speed=-rider.body.omega*rider.body.facing
	var rear_tilt=rider.body.down_axis().x*rider.body.facing
	var yielding=smoothstep(.045,.18,rear_tilt)*smoothstep(.30,1.0,rear_speed)
	var extending=smoothstep(.12,.40,-float(f.lean))*smoothstep(.45,1.95,-float(f.lean_velocity))
	f["rear_motion153"]=yielding*extending
	# Only the warning has hysteresis. It never keeps a penalty alive.
	var risk=maxf(float(f.rear_motion153),maxf(float(f.unsteady),1.0-float(f.seat_support)))
	var old=int(f.get("seat_warning153",0))
	f["seat_warning153"]=2 if risk>(.54 if old==2 else .70) else (1 if risk>(.19 if old>0 else .32) else 0)
	if rider.detached and not bool(f.unseated):
		f.unseated=true;f.ko=true;f.acted=true;f.boost=false
		f.seat_exit_pending=true
		f.seat_exit_reason="impact" if rider.impact_unrecovered else "slip" if bool(f.unconscious) else "seat"

var single_defence153=false
var mode = "arena"
var phase = "ready"
var phase_time = 2.6
var ride_rate159: Array[float] = [0.0,0.0]
var pass_number = 1
# LEVEL-167 house rules. Bouts 1 to 80 keep these defaults.
var max_passes167 = MAX_PASSES
var shield_scores167 = true
var pace155=preload("res://scripts/core/pace_ledger155.gd").new()
var fighters: Array = []
var bodies115: Array = [null,null]
var events: Array = []
var result: Dictionary = {}
var rng = RandomNumberGenerator.new()
var time_elapsed = 0.0
# The presentation layer supplies this flag from its real-time hitstop clock.
var time_effect_active = false

func _init(match_mode: String = "arena", player_stats: Dictionary = {}, opponent_stats: Dictionary = {}, seed_value: int = 12345) -> void:
	mode = match_mode
	rng.seed = seed_value
	fighters = [_make_fighter(-START_X, 1, player_stats), _make_fighter(START_X, -1, opponent_stats)]
	_reset_positions()

func _make_fighter(x: float, direction: int, stats: Dictionary) -> Dictionary:
	var fighter = {"x": x, "prev_x": x, "direction": direction, "speed": TROT_SPEED, "stamina": 100.0,
		"hp": 100.0, "head_load": 0.0, "shield": float(stats.get("shield_capacity",78.0)), "lean": 0.0, "aim": -0.08, "boost": false,
		"broken": false, "durability": float(stats.get("durability", 100.0)), "acted": false,
		"ko": false, "dead": false, "stats": stats.duplicate(true), "prev_tip": Vector2.ZERO,
		"prev_head": Vector2.ZERO, "prev_body": Vector2.ZERO, "prev_shield": Vector2.ZERO,
		"prev_hand": Vector2.ZERO, "prev_aim": -0.08, "prev_length": 247.0,
		"surge": 0.0, "last_hit": "", "damage_total": 0.0, "wounds": [], "score": 0, "arm": 100.0, "guard_arm": 100.0, "guard_rest_delay": 0.0, "aim_rate": 0.0, "guard_rate": 0.0,
		"balance":100.0,"lean_velocity":0.0,"prev_flank":Vector2.ZERO,
		"guard":0.0,"guard_target":0.0,"lance_stability":.85,"aim_velocity":0.0,
		"reaction_angle":0.0,"reaction_angular_velocity":0.0,"reaction_shift":0.0,"reaction_shift_velocity":0.0,
		"reaction_neck":0.0,"reaction_neck_velocity":0.0,"arm_rest_delay":0.0,
		"shield_compression":0.0,"shield_compression_velocity":0.0,"lance_compression":0.0,"lance_compression_velocity":0.0,
		"shield_twist":0.0,"shield_twist_velocity":0.0,"guard_stun":0.0,
		"gait_phase":0.0,"gait_moving":false,"acceleration":0.0,"accel_command":0.0,"motion_drive":0.0,"motion_drive_velocity":0.0,"seat_drive":0.0,"seat_drive_velocity":0.0,"mount_velocity_y":0.0,"lane_y":32.0 if direction==1 else -32.0,
		"fidget":0.0,"unsteady":0.0,"sway":0.0,"sway_velocity":0.0,
		"reaction_legs":0.0,"reaction_legs_velocity":0.0,"reaction_horse":0.0,"reaction_horse_velocity":0.0}
	RiderCondition.initialize(fighter)
	fighter.physics115=true
	# Both lanes carry the lance at the same physical elevation; aim is projected.
	var depth:float=-2.0*float(fighter.lane_y)/lance_input_length122(fighter)
	fighter.aim=asin(clampf(sin(-.08)+depth,-1.0,1.0))
	Knacks164.begin(fighter)
	return fighter

func _reset_positions() -> void:
	Knacks164.watch(fighters)
	bodies115=[null,null]
	for f in fighters:f.erase("_body_pose115")
	for i in range(2):
		var fighter = fighters[i]
		fighter.x = -START_X if i == 0 else START_X
		fighter.prev_x = fighter.x
		fighter.direction = 1 if i == 0 else -1
		fighter.speed = 0.0
		fighter.acceleration = 0.0
		fighter.accel_command = 0.0
		fighter.stride156 = 0.0
		fighter.redirect157=false
		fighter.motion_drive = 0.0
		fighter.motion_drive_velocity = 0.0
		fighter.seat_drive = 0.0
		fighter.seat_drive_velocity = 0.0
		fighter.mount_velocity_y = 0.0
		fighter.aim_rate=0.0
		fighter.aim_velocity=0.0
		fighter.support152=0.0
		fighter.balance = minf(100.0,float(fighter.balance)+8.0)
		fighter.acted = false
		fighter.surge = 0.0
		fighter.boost = false
		# Slot and lane are presentation choices. Equal mounts start on
		# the same lead, then evolve independently with speed and fatigue.
		fighter.gait_phase=0.0
		fighter.gait_moving = false
		fighter.reaction_neck = 0.0
		fighter.reaction_neck_velocity = 0.0
		fighter.arm_rest_delay = 0.0
		fighter.guard_rest_delay = 0.0
		fighter.guard_stun = 0.0
		for key in ["seat_offset","seat_velocity","seat_escape_time","seat_strain"]: fighter[key]=0.0
		fighter.seat_support=1.0
		fighter["rear_motion153"]=0.0
		fighter["seat_warning153"]=0
		for key in ["reaction_angle","reaction_angular_velocity","reaction_shift","reaction_shift_velocity","shield_compression","shield_compression_velocity","lance_compression","lance_compression_velocity","shield_twist","shield_twist_velocity","fidget","unsteady","sway","sway_velocity","reaction_legs","reaction_legs_velocity","reaction_horse","reaction_horse_velocity"]:
			fighter[key] = 0.0
		if mode == "arena":
			fighter.broken = false
			fighter.durability = float(fighter.stats.get("durability", 100.0))
		var renewed164 = Knacks164.rerack(fighter,pass_number)
		if renewed164!="": events.append({"type":"knack","key":renewed164,"fighter":i})
		_cache_pose(fighter)

static func pose_angle(fighter: Dictionary) -> float:
	if fighter.has("_body_pose115"):return float(fighter._body_pose115.angle)
	var active = float(fighter.lean)*(deg_to_rad(25.0) if float(fighter.lean)>=0 else deg_to_rad(45.0))+gait_pose(fighter).rider_pitch+float(fighter.get("reaction_angle",0.0))+float(fighter.get("sway",0.0))+float(fighter.get("injury_pose",0.0))
	var slump = float(fighter.get("slump",0.0))
	if slump<=0: return active
	var angle = lerpf(active,1.15+gait_pose(fighter).rider_pitch*.30,slump)
	return minf(angle,slump_contact_angle113(fighter))

static func slump_contact_angle113(fighter: Dictionary) -> float:
	# The jaw/helmet rests against the moving crest. Solve the same torso
	# angle used by the hands, head target and fallen-pose capture, not a
	# separate sprite correction. No art textures enter the rule model.
	var phase = float(fighter.get("gait_phase",0.0))
	var speed = float(fighter.get("speed",0.0))
	var moving = bool(fighter.get("gait_moving",false))
	var drive = float(fighter.get("motion_drive",0.0))
	var key = [phase,speed,moving,drive,seat_inertia(fighter),float(fighter.get("pose_clock113",0.0)),float(fighter.get("unsteady",0.0)),float(fighter.get("reaction_horse",0.0)),float(fighter.stats.get("stability",1.0)),float(fighter.get("stamina",100.0)),float(fighter.get("reaction_shift",0.0)),float(fighter.get("seat_offset",0.0)),seat_lift(fighter)]
	if fighter.get("_slump_contact_key113")==key: return float(fighter._slump_contact_value113)
	var body = Gait.visual(gait_pose(fighter),phase,speed,moving,drive,seat_inertia(fighter),float(fighter.get("pose_clock113",0.0)),float(fighter.get("unsteady",0.0)),float(fighter.get("reaction_horse",0.0)))
	var points = HorseSurface113.crest_points(body)
	var origin = HIP+saddle_offset(fighter)+Vector2(float(fighter.get("reaction_shift",0.0))+float(fighter.get("seat_offset",0.0)),-seat_lift(fighter))
	var low = .35
	var high = 1.20
	for iteration in range(12):
		var angle = (low+high)*.5
		var head = origin+Vector2(sin(angle)*111.0,-cos(angle)*111.0)
		# A compact head capsule excludes plumes and loose mail. Positive gap
		# means the head can continue falling; contact preserves the neck chain.
		var gap = HorseSurface113.crest_height(points,head.x)-head.y-19.0
		if gap>=0: low=angle
		else: high=angle
	fighter._slump_contact_key113=key
	fighter._slump_contact_value113=low
	return low

static func rider_origin(fighter: Dictionary) -> Vector2:
	if fighter.has("_body_pose115"):return fighter._body_pose115.rider_origin
	return mount_origin(fighter)+(HIP+Vector2(float(fighter.get("reaction_shift",0.0))+float(fighter.get("seat_offset",0.0)),-seat_lift(fighter)))*Vector2(int(fighter.direction),1)

static func seat_lift(fighter: Dictionary) -> float:
	# FEEL-094: an unsteady rider no longer sits the stride; the seat bounces
	# out of the saddle once per stride. Zero for a steady rider.
	var unsteady = float(fighter.get("unsteady",0.0))
	var support_lift = smoothstep(.20,.90,1.0-float(fighter.get("seat_support",1.0)))*6.0
	if unsteady<=0.0 or not bool(fighter.get("gait_moving",false)):
		return support_lift
	# Enter and leave saddle contact at zero vertical speed. Clipping a
	# plain sine left a velocity jump at each half-stride boundary, making
	# loose-seat motion look like a repeated hard tug. Keep one lift, its
	# original 9px peak, and the same unsteadiness/balance consequences.
	var lift = maxf(0.0,sin(float(fighter.get("gait_phase",0.0))+.4))
	return unsteady*9.0*lift*lift*smoothstep(0.0,120.0,float(fighter.get("speed",0.0)))+support_lift

static func add_fidget(fighter: Dictionary, amount: float) -> void:
	# Heavier riders sit deeper (Condition.seat .90-1.12), so the same jerk
	# unsettles them a little less.
	fighter.fidget = float(fighter.get("fidget",0.0))+amount*unsteady_scale/Condition.seat(fighter.stats)

static func advance_unsteady(fighter: Dictionary, delta: float, riding: bool) -> void:
	var dt_total = clampf(delta,0.0,.25)
	fighter.fidget = float(fighter.get("fidget",0.0))*exp(-FIDGET_DECAY*dt_total)
	var unsteady = smoothstep(UNSTEADY_RANGE.x,UNSTEADY_RANGE.y,float(fighter.fidget))
	fighter.unsteady = unsteady
	# The legacy balance budget retains a floor. Physical saddle support is
	# separate below: sustained violent motion can now slide past its edge.
	if riding and unsteady>.55 and float(fighter.balance)>25.0:
		var pace = smoothstep(TROT_SPEED,GALLOP_SPEED,float(fighter.speed))
		fighter.balance = maxf(25.0,float(fighter.balance)-(unsteady-.55)*5.0*pace*dt_total)
	# Loose-seat sway: torso pitch driven out of step with the horse's stride
	# (the rider bounces against the gait instead of with it), plus the kicks
	# set_controls adds from abrupt lean/lance changes. Spring ~1.3 Hz.
	var moving = bool(fighter.get("gait_moving",false))
	var phase = float(fighter.get("gait_phase",0.0))
	var target = unsteady*(.13*sin(phase+.9) if moving else .03*sin(phase*.5))
	var remaining = dt_total
	while remaining>.000001:
		var dt = minf(remaining,1.0/120.0)
		var sway = float(fighter.get("sway",0.0))
		var velocity = float(fighter.get("sway_velocity",0.0))
		velocity += (70.0*(target-sway)-6.0*velocity)*dt
		var next = clampf(sway+velocity*dt,-.17,.17)
		if absf(next)>=.17: velocity = 0.0
		fighter.sway = next
		fighter.sway_velocity = velocity
		remaining -= dt
	RiderCondition.advance_support(fighter,delta,riding)

static func gait_pose(fighter: Dictionary) -> Dictionary:
	# Fatigue only lowers neck/head carriage; it never moves the saddle, rider
	# pitch or any hit anchor.
	# CORE-106: head/body/weapon sweeps and drawing request this same pose
	# many times without changing its inputs. Retain ONE exact result per
	# fighter; no frame keys, quantization or growing global history. QA and
	# contacts can change state within a frame and still get a fresh pose.
	var key = [float(fighter.get("gait_phase",0.0)),float(fighter.get("speed",0.0)),bool(fighter.get("gait_moving",false)),float(fighter.stats.get("stability",1.0)),float(fighter.get("motion_drive",0.0)),Condition.fatigue(float(fighter.get("stamina",100.0))),seat_inertia(fighter)]
	if fighter.get("_gait_pose_key")==key:
		return fighter._gait_pose_value
	var pose = Gait.body(key[0],key[1],key[2],key[3],key[4],key[5],key[6])
	# All entries are value types. A caller needing artistic edits duplicates
	# the dictionary (Gait.visual already does), preserving shared anchors.
	pose.make_read_only()
	fighter._gait_pose_key = key
	fighter._gait_pose_value = pose
	return pose

static func seat_inertia(fighter: Dictionary) -> float:
	# ANIM-091: how far the horse's drive has run ahead of the rider's seat.
	return float(fighter.get("motion_drive",0.0))-float(fighter.get("seat_drive",fighter.get("motion_drive",0.0)))

static func advance_drive(fighter: Dictionary, target: float, delta: float) -> void:
	# CORE-106: actual acceleration still changes speed immediately. The
	# horse's weight transfer follows continuously instead of a move_toward
	# ramp whose velocity stops dead at cruising speed. Analytic critically
	# damped response (16 rad/s), no additional oscillation or random shake.
	if delta<=0.0: return
	var dt = minf(delta,.25)
	var wanted = clampf(target,-1.0,1.0)
	var offset = float(fighter.get("motion_drive",0.0))-wanted
	var velocity = float(fighter.get("motion_drive_velocity",0.0))
	var decay = exp(-16.0*dt)
	var follow = velocity+16.0*offset
	fighter.motion_drive = wanted+(offset+follow*dt)*decay
	fighter.motion_drive_velocity = (velocity-16.0*follow*dt)*decay

static func advance_seat(fighter: Dictionary, delta: float) -> void:
	# The seat follows the horse's drive through a damped spring (about 9 rad/s,
	# damping .55): a spurred launch throws the rider back for ~.2s, a sudden
	# check pitches him forward, then he settles. Fixed small steps.
	var remaining = clampf(delta,0.0,.25)
	while remaining>.000001:
		var dt = minf(remaining,1.0/120.0)
		var seat = float(fighter.get("seat_drive",0.0))
		var velocity = float(fighter.get("seat_drive_velocity",0.0))
		velocity += (81.0*(float(fighter.get("motion_drive",0.0))-seat)-9.9*velocity)*dt
		fighter.seat_drive = seat+velocity*dt
		fighter.seat_drive_velocity = velocity
		remaining -= dt

static func release_drive_pose(fighter: Dictionary, delta: float) -> void:
	# The completed pass rides out at its retained speed. It has no continued
	# acceleration, so release launch/braking posture smoothly instead of
	# freezing the last weight-transfer and rider spring for the whole exit.
	advance_drive(fighter,0.0,delta)
	advance_seat(fighter,delta)

static func saddle_offset(fighter: Dictionary) -> Vector2:
	var pose = gait_pose(fighter)
	return pose.offset+pose.rider_offset

static func mount_origin(fighter: Dictionary) -> Vector2:
	return Vector2(float(fighter.x),float(fighter.get("lane_y",0.0)))+saddle_offset(fighter)*Vector2(int(fighter.direction),1)

static func body_position(fighter: Dictionary) -> Vector2:
	if fighter.has("_body_pose115"):return fighter._body_pose115.body
	var angle = pose_angle(fighter)
	return rider_origin(fighter)+Vector2(sin(angle)*44.0*int(fighter.direction),-cos(angle)*44.0)

static func head_position(fighter: Dictionary) -> Vector2:
	if fighter.has("_body_pose115"):return fighter._body_pose115.head
	var angle = pose_angle(fighter)
	return rider_origin(fighter)+Vector2(sin(angle)*111.0*int(fighter.direction),-cos(angle)*111.0)

static func hand_position(fighter: Dictionary) -> Vector2:
	if fighter.has("_body_pose115"):return fighter._body_pose115.hand
	return _hand_at135(fighter,pose_angle(fighter),rider_origin(fighter))

static func _hand_at135(fighter:Dictionary,angle:float,origin:Vector2)->Vector2:
	var ray = Vector2(cos(float(fighter.aim))*int(fighter.direction),sin(float(fighter.aim)))
	# ANIM-105: lifting a couched lance also lifts its grip/forearm. Follow the
	# actual eased aim, never the input target, so the arm cannot teleport.
	# A short arc preserves the couched shoulder and neutral grip while the
	# same anchor continues to drive the visible hand, lance and swept hits.
	var depth = -2.0*float(fighter.get("lane_y",0.0))/maxf(1.0,float(fighter.stats.get("reach",247.0)))
	var relative_aim = physical_aim134(float(fighter.aim),depth)-angle
	var neutral = -.08
	var grip = Vector2(48,-53)+18.0*Vector2(cos(relative_aim)-cos(neutral),sin(relative_aim)-sin(neutral))
	return origin+grip.rotated(angle)*Vector2(int(fighter.direction),1)-ray*float(fighter.get("lance_compression",0.0))

static func shield_position(fighter: Dictionary) -> Vector2:
	if fighter.has("_body_pose115"):return fighter._body_pose115.shield_center
	return _shield_at135(fighter,pose_angle(fighter),rider_origin(fighter))

static func _shield_at135(fighter:Dictionary,angle:float,origin:Vector2)->Vector2:
	# Forward bracing raises the left-chest shield; leaning back withdraws
	# the head, but exposes the abdomen and compromises saddle stability.
	var guard = float(fighter.get("guard",0.0))
	# Centre the chest guard above the belt. Preserve the high and low
	# end stops and blend through them on the actual arm, not an input flag.
	var height = lerpf(-4.0,-109.0,guard)-10.5*smoothstep(0,.43,guard)*(1.0-smoothstep(.43,1,guard))
	var local = Vector2(lerpf(50,Rig115.SHIELD_MIDDLE_X,smoothstep(0,.43,guard))-float(fighter.get("shield_compression",0.0)),height)
	# The shield turns around its handle, not independently of the left hand.
	var grip = Vector2(-10,4)
	local += grip-grip.rotated(float(fighter.get("shield_twist",0.0)))
	return origin+local.rotated(angle)*Vector2(int(fighter.direction),1)

static func shield_angle(fighter: Dictionary) -> float:
	if fighter.has("_body_pose115"):
		var frame:Transform2D=fighter._body_pose115.shield_transform
		return atan2(frame.x.y,frame.x.x*int(fighter.direction))
	return pose_angle(fighter)+float(fighter.get("shield_twist",0.0))

static func shield_transform(fighter: Dictionary) -> Transform2D:
	if fighter.has("_body_pose115"):return fighter._body_pose115.shield_transform
	return Transform2D(Vector2(int(fighter.direction),0),Vector2.DOWN,shield_position(fighter))*Transform2D(shield_angle(fighter),Vector2.ZERO)

static func shield_grip(fighter: Dictionary) -> Vector2:
	if fighter.has("_body_pose115"):return fighter._body_pose115.shield_grip
	return shield_transform(fighter)*Vector2(-10,4)

static func reaction_strength(event: Dictionary) -> float:
	# Presentation loading, separate from injury: a solid shield transfers
	# little damage but must visibly take the arriving lance's momentum.
	if event.get("zone","")=="shield":return Feedback.shield_loading(event)
	var transfer = .48 if bool(event.get("glanced",false)) else .75
	return clampf(maxf(float(event.get("impulse",0.0))/85.0,clampf(float(event.get("speed",0.0))/900.0,0,1)*transfer),0,1)

static func advance_reaction(fighter: Dictionary, delta: float) -> void:
	# Same constrained spring pose drives visible shoulders, grips AND targets.
	# Impacts add velocity only, never a new position or a free aim command.
	RiderCondition.advance_pose(fighter,delta)
	if bool(fighter.get("physics115",false)):
		var remaining115=clampf(delta,0.0,.25)
		while remaining115>.000001:
			var h115=minf(remaining115,1.0/120.0)
			Load152.relax(fighter,h115)
			var position115=float(fighter.get("reaction_horse",0.0))
			var velocity115=float(fighter.get("reaction_horse_velocity",0.0))
			velocity115+=(-55.0*position115-8.5*velocity115)*h115
			fighter.reaction_horse=clampf(position115+velocity115*h115,-.5,1.4)
			fighter.reaction_horse_velocity=velocity115
			remaining115-=h115
		return
	var remaining = maxf(0.0,minf(delta,.25))
	while remaining>.000001:
		var dt = minf(remaining,1.0/120.0)
		var trunk_hit = str(fighter.get("last_hit","")) in ["body","flank"]
		var shield_hit = str(fighter.get("last_hit",""))=="shield"
		# A committed hit carries the torso through a visible loss of posture;
		# shoulders/grips/targets still use this one continuously integrated pose.
		for config in [["reaction_angle","reaction_angular_velocity",52.0 if trunk_hit else (72.0 if shield_hit else 105.0),10.0 if trunk_hit else (14.0 if shield_hit else 12.0),-.68 if trunk_hit else -.48,.58 if trunk_hit else .34],
			["reaction_shift","reaction_shift_velocity",250.0,20.0,-13.0,3.0],
			["shield_compression","shield_compression_velocity",330.0,24.0,-3.0,24.0],
			["shield_twist","shield_twist_velocity",150.0,14.0,-.32,.32],
			["lance_compression","lance_compression_velocity",360.0,24.0,-2.0,12.0],
			# FEEL-097 presentation only (no hit anchor reads these): legs thrown
			# out of the stirrups, and the horse knocked back onto its haunches.
			["reaction_legs","reaction_legs_velocity",70.0,7.5,-.60,1.50],
			["reaction_horse","reaction_horse_velocity",55.0,8.5,-.50,1.40]]:
			var position_key = str(config[0])
			var velocity_key = str(config[1])
			var displacement = float(fighter.get(position_key,0.0))
			var velocity = float(fighter.get(velocity_key,0.0))
			velocity += (-float(config[2])*displacement-float(config[3])*velocity)*dt
			var next = clampf(displacement+velocity*dt,float(config[4]),float(config[5]))
			if next==float(config[4]) and velocity<0.0 or next==float(config[5]) and velocity>0.0:
				velocity = 0.0
			fighter[position_key] = next
			fighter[velocity_key] = velocity
		# Head orientation lags a torso blow, then returns through the neck.
		# Its centre stays on the shared head collision anchor.
		var neck_target = clampf(-float(fighter.reaction_angle)*.45,-.18,.18) if trunk_hit or shield_hit else 0.0
		fighter.reaction_neck_velocity = float(fighter.get("reaction_neck_velocity",0.0))+(45.0*(neck_target-float(fighter.get("reaction_neck",0.0)))-8.0*float(fighter.get("reaction_neck_velocity",0.0)))*dt
		# FEEL-097: a helm strike whips the head back further than a torso blow
		# carries it forward. It still turns about the head target's centre.
		var neck = clampf(float(fighter.get("reaction_neck",0.0))+float(fighter.reaction_neck_velocity)*dt,NECK_RANGE.x,NECK_RANGE.y)
		if neck==NECK_RANGE.x and float(fighter.reaction_neck_velocity)<0.0 or neck==NECK_RANGE.y and float(fighter.reaction_neck_velocity)>0.0:
			fighter.reaction_neck_velocity = 0.0
		fighter.reaction_neck = neck
		remaining -= dt

static func flank_position(fighter: Dictionary) -> Vector2:
	if fighter.has("_body_pose115"):return fighter._body_pose115.flank
	return body_position(fighter)+Vector2(-6.0*int(fighter.direction),34.0)

# Head and chest circles leave 13 px of bare neck between them. A small one
# there stops a level point from passing through the throat unnoticed; it is
# scored as an oblique hit on the top of the chest, never as a head blow.
const NECK_RADIUS163 = 12.0
static func neck_between163(chest:Vector2,head:Vector2)->Vector2:
	return chest.lerp(head,.545)

static func lance_length(fighter: Dictionary) -> float:
	return 66.0 if fighter.broken else float(fighter.stats.get("reach", 247.0))

static func lance_input_length122(fighter: Dictionary) -> float:
	return maxf(1.0,float(fighter.stats.get("reach",247.0)))

# EXPERIENCE-123 candidate: anatomical limits are physical elevation, not lane-dependent screen angle.
# Both input gates share the pure forward projection; no hand/tip/body sampling here.
static func physical_aim134(command:float,depth:float)->float:
	return asin(clampf(sin(command)-depth,-1.0,1.0))

static func aim_height_limits123(fighter: Dictionary) -> Vector2:
	var depth=-2.0*float(fighter.get("lane_y",0.0))/lance_input_length122(fighter)
	return Vector2(clampf(sin(-.68)+depth,-1.0,1.0),clampf(sin(.58)+depth,-1.0,1.0))

static func aim_command_limits123(fighter: Dictionary) -> Vector2:
	var limits=aim_height_limits123(fighter)
	return Vector2(asin(limits.x),asin(limits.y))

static func aim_for_height122(fighter: Dictionary, height: float) -> float:
	# Cursor height describes a chosen line, not a request to extend a broken
	# stub to the enemy. Keep input sensitivity across a fracture; changing
	# reach from the full shaft to 66 made a stationary cursor abruptly demand
	# a large arm movement. Collision and drawing still use lance_length.
	var reference_length=lance_input_length122(fighter)
	var limits=aim_height_limits123(fighter)
	# Read hand and pointer heights on the same subpixel grid. A far
	# lane translation otherwise changes the last float32 bit and can
	# feed a different target back to the arm on every tracking update.
	var rise=snappedf(height,1.0/64.0)-snappedf(hand_position(fighter).y,1.0/64.0)
	return asin(clampf(rise/reference_length,limits.x,limits.y))

static func lance_angle(fighter: Dictionary) -> float:
	return float(fighter._body_pose115.get("lance_aim",fighter.aim)) if fighter.has("_body_pose115") else float(fighter.aim)

static func lance_projected_vector120(fighter:Dictionary, angle:float)->Vector2:
	# The lanes are drawing depth, not different elevations. A near rider
	# must not lose horizontal reach merely by pointing into the far lane.
	# The depth offset scales along the shaft, so a broken stub is collinear.
	var length=lance_length(fighter)
	var depth=-2.0*float(fighter.get("lane_y",0.0))/maxf(1.0,float(fighter.stats.get("reach",247.0)))
	# Project the full tip to the opposite lane. Multiplying lane depth
	# by cos(pitch) makes the same world target require different arm
	# motion on either side. Scale depth only by the surviving length.
	# Invert the fixed projection for the commanded height, then
	# let the physical wrist rotate continuously in that plane. Taking a
	# positive square root of reach would flip a recoiling shaft at vertical.
	var commanded=float(fighter.get("_body_pose115",{}).get("lance_projection_aim122",fighter.get("aim",angle)))
	var physical=physical_aim134(commanded,depth)+(angle-commanded)
	return Vector2(cos(physical),sin(physical)+depth)*length

static func lance_render_angle(fighter:Dictionary)->float:
	var angle=lance_angle(fighter)
	return angle if fighter.has("lance_render_length120") else lance_projected_vector120(fighter,angle).angle()

static func lance_render_length(fighter:Dictionary)->float:
	return float(fighter.lance_render_length120) if fighter.has("lance_render_length120") else lance_projected_vector120(fighter,lance_angle(fighter)).length()

static func tip_position(fighter: Dictionary) -> Vector2:
	var vector=Vector2.from_angle(lance_angle(fighter))*float(fighter.lance_render_length120) if fighter.has("lance_render_length120") else lance_projected_vector120(fighter,lance_angle(fighter))
	return hand_position(fighter)+vector*Vector2(int(fighter.direction),1)

func _cache_pose(fighter: Dictionary) -> void:
	fighter.prev_x = fighter.x
	fighter.prev_hand = hand_position(fighter)
	# Same immutable sampling instant: reuse the hand/body already evaluated.
	# No cross-tick cache and no reduced physics rate or sweep resolution.
	fighter.prev_aim = lance_render_angle(fighter)
	fighter.prev_length = lance_render_length(fighter)
	fighter.prev_tip = fighter.prev_hand + Vector2(cos(float(fighter.prev_aim))*int(fighter.direction),sin(float(fighter.prev_aim)))*float(fighter.prev_length)
	fighter.prev_body = body_position(fighter)
	fighter.prev_head = head_position(fighter)
	fighter.prev_shield = shield_position(fighter)
	fighter.prev_shield_angle = shield_angle(fighter)
	fighter.prev_flank = flank_position(fighter)

func set_controls(index: int, aim: float, lean: float, boost: bool, delta: float, guard: float = -1.0) -> void:
	# A paused/frozen update may sample input but cannot advance a pose. The
	# near-target convergence tolerances must not move a limb without time.
	if delta<=0.0: return
	var fighter = fighters[index]
	if bool(fighter.get("ko",false)) or bool(fighter.get("dead",false)): return
	var distance = absf(float(fighters[0].x)-float(fighters[1].x))
	# Remaining reaction time, not a fixed distance, determines the close pass.
	# Releasing the spur buys adjustment time at the cost of one's own drive.
	var closing_speed = maxf(1.0,float(fighters[0].speed)+float(fighters[1].speed))
	var contact_time = maxf(0.0,distance-lance_length(fighter)-40.0)/closing_speed
	var committed = phase=="charge" and contact_time<.85 and float(fighters[0].x)<float(fighters[1].x)
	var pace_load = smoothstep(TROT_SPEED,GALLOP_SPEED,float(fighter.speed))
	var previous_aim = float(fighter.aim)
	var previous_rates = Vector3(float(fighter.get("aim_rate",0.0)),float(fighter.get("guard_rate",0.0)),float(fighter.get("lean_velocity",0.0)))
	# EQUIP-066: armour weight slows lance redirection, guard moves and the
	# recovery of lance support (light kit = quicker hands, heavy = slower).
	var agility = Condition.agility(fighter.stats)*RiderCondition.control_factor(fighter)
	# A shield feint must not slow the other wrist or drag lance aim.
	var arm_factor = Condition.arm_factor(float(fighter.get("arm",100.0)))
	# EQUIP-068 (user request): the lance and shield ease in and out like the
	# lean, instead of starting and stopping at full speed in one frame.
	var aim_max = (.95 if committed else 2.2)*lerpf(1.0,.75,pace_load)*float(fighter.stats.get("lance_handling",1.0))*agility*arm_factor
	var limits=aim_command_limits123(fighter)
	# Ease the actual arm rotation, not the lane-dependent screen angle.
	# Matched movements must cost the same stamina and reach the same
	# physical elevation together. UI and drawing still use projected aim.
	var depth=-2.0*float(fighter.get("lane_y",0.0))/lance_input_length122(fighter)
	var before=snappedf(physical_aim134(previous_aim,depth),.000001)
	var requested=snappedf(physical_aim134(clampf(aim,limits.x,limits.y),depth),.00001)
	var aim_motion=Load152.pitch(fighter,before,requested,aim_max,delta)
	fighter.aim=asin(clampf(sin(aim_motion.x)+depth,-1,1))
	fighter.aim_rate=aim_motion.y
	fighter.aim_velocity=absf(aim_motion.x-before)/maxf(delta,.00001)
	var movement = float(fighter.aim_velocity)
	# Holding a relative angle OR compensating for the horse's vertical
	# travel is a stable carry. Only the remaining intentional redirection
	# pays the feint cost; otherwise the stronger gait punishes bracing.
	var signed_turn=(aim_motion.x-before)/maxf(delta,.00001)
	# Use the same height-to-angle reference as input after a fracture. A
	# short physical stub does not turn normal saddle compensation into a feint.
	var mount_compensation = float(fighter.get("mount_velocity_y",0.0))/maxf(40,cos(aim_motion.x)*lance_input_length122(fighter))
	movement = minf(movement,absf(signed_turn+mount_compensation))
	# Small corrections are free. Large late redirects sacrifice the support
	# behind the lance; the player keeps control instead of hitting an input lock.
	fighter.redirect157=movement>.24
	if movement>.24:
		fighter.lance_stability = maxf(.12,float(fighter.lance_stability)-(movement-.24)*delta*1.9)
	else:
		fighter.lance_stability = minf(1.0,float(fighter.lance_stability)+delta*.72*agility)
	# Charge for actual travel, including partial reversals. Target spam,
	# a stationary guard and a lost shield cost nothing.
	var previous_guard = float(fighter.guard)
	fighter.guard_stun = maxf(0.0,float(fighter.get("guard_stun",0.0))-delta)
	var reserve = float(fighter.get("guard_arm",100.0))
	if float(fighter.shield)>0:
		if guard>=0: fighter.guard_target = clampf(guard,0,1)
		var speed_limit = 2.8*lerpf(1.0,.85,pace_load)*float(fighter.stats.get("shield_handling",1.0))*agility
		speed_limit *= Condition.guard_factor(reserve)*(.55 if fighter.guard_stun>0 else 1.0)
		var motion = eased(previous_guard,float(fighter.guard_target),float(fighter.get("guard_rate",0.0)),speed_limit,delta)
		fighter.guard = motion.x
		fighter.guard_rate = motion.y
	else:
		fighter.guard_rate = 0.0
	var guard_speed = absf(float(fighter.guard)-previous_guard)/maxf(delta,.00001)
	var guard_rate = Condition.arm_rate(fighter.stats,0.0,guard_speed)
	var rest = maxf(0.0,float(fighter.get("guard_rest_delay",0.0))-delta)
	if guard_rate<0:
		rest = Condition.GUARD_REST_DELAY
	elif rest>0:
		guard_rate = 0.0
	fighter.guard_rest_delay = rest
	fighter.guard_arm = clampf(reserve+guard_rate*delta,0.0,100.0)
	var arm_rate = Condition.arm_rate(fighter.stats,movement,0.0)
	if arm_rate<0:
		fighter.arm_rest_delay = .40
	else:
		fighter.arm_rest_delay = maxf(0.0,float(fighter.get("arm_rest_delay",0.0))-delta)
		if fighter.arm_rest_delay>0: arm_rate=0.0
	fighter.arm = clampf(float(fighter.get("arm",100.0))+arm_rate*delta,0.0,100.0)
	var difference = clampf(lean,-1,1)-float(fighter.lean)
	# EQUIP-067 (user approved): lean switches faster, 1.6->2.3/s top speed and
	# 6->9/s^2 build-up; still eased in and out, never an instant snap.
	var target_velocity = clampf(difference*5.5,-2.3,2.3)
	fighter.lean_velocity = move_toward(float(fighter.lean_velocity),target_velocity,delta*9.0)
	if absf(difference)<minf(.004,2.3*delta) and absf(float(fighter.lean_velocity))<.06:
		fighter.lean = clampf(lean,-1,1)
		fighter.lean_velocity = 0.0
	else:
		fighter.lean = clampf(float(fighter.lean)+float(fighter.lean_velocity)*delta,-1,1)
	fighter.boost = boost
	# FEEL-094: abrupt changes of lance, shield and lean build fidget; the
	# allowance (FIDGET_FREE, per s^2) leaves smooth deliberate moves nearly free.
	var step_time = maxf(delta,.00001)
	var aim_jerk = float(fighter.aim_rate)-previous_rates.x
	var lean_jerk = float(fighter.lean_velocity)-previous_rates.z
	var jolt = FIDGET_WEIGHT.aim*maxf(0.0,absf(aim_jerk)-FIDGET_FREE.aim*step_time)
	jolt += FIDGET_WEIGHT.guard*maxf(0.0,absf(float(fighter.guard_rate)-previous_rates.y)-FIDGET_FREE.guard*step_time)
	var reversal_load = smoothstep(.35,1.5,absf(previous_rates.z)) if previous_rates.z*difference<0.0 else 0.0
	jolt += lerpf(.15,1.0,reversal_load)*FIDGET_WEIGHT.lean*maxf(0.0,absf(lean_jerk)-FIDGET_FREE.lean*step_time)
	if jolt>0.0:
		add_fidget(fighter,jolt*lerpf(.7,1.25,pace_load))
	# Throwing the weight forward leaves the torso behind for a moment;
	# dropping the lance pulls it forward. Velocity kicks on the sway spring.
	fighter.sway_velocity = float(fighter.get("sway_velocity",0.0))+(-.16*lean_jerk+.05*aim_jerk*(1.0+float(fighter.get("unsteady",0.0))))*unsteady_scale
	fighter.seat_velocity = float(fighter.get("seat_velocity",0.0))+(-lean_jerk*lerpf(4.0,9.0,reversal_load)+aim_jerk*2.5)*pace_load

## Shield guard follower. Lance pitch uses the separate arm torque model.
## desired speed shrinks near the target (ease-out) and speed changes at a
## limited rate (ease-in). Returns Vector2(new value, new velocity).
static func eased(value: float, target: float, velocity: float, max_speed: float, delta: float) -> Vector2:
	if delta<=0.0: return Vector2(value,velocity)
	var difference = target-value
	# equip068-arm01: gain 9 made a full sweep ~80% slower than the old linear
	# motion; 16/14 keeps the ease while staying close to the old response.
	var desired = clampf(difference*16.0,-max_speed,max_speed)
	velocity = move_toward(velocity,desired,maxf(.5,max_speed*14.0)*delta)
	var next = value+velocity*delta
	if signf(target-next)!=signf(difference) or (absf(target-next)<.0015 and absf(velocity)<.04 and absf(difference)<=max_speed*delta):
		return Vector2(target,0.0)
	return Vector2(next,velocity)

func step(delta: float) -> void:
	if pair_wait_errors123>0:return
	# Capture the initial body at the beginning of this interval. Capturing it
	# after the first horse movement supplied zero support velocity for that
	# whole interval, enough to eject a new full-speed fixture at 30Hz.
	for index in range(fighters.size()):_ensure_body115(index)
	for fighter in fighters:
		advance_reaction(fighter,delta)
		advance_unsteady(fighter,delta,phase=="charge")
	_consume_seat_exits113()
	if phase == "ended":
		for index in range(fighters.size()):_advance_body115(index,delta)
		_consume_seat_exits113()
		return
	if bool(fighters[0].ko) or bool(fighters[1].ko):
		_finish("terminal")
		return
	time_elapsed += delta
	if phase == "ready" or phase == "turn":
		phase_time -= delta
		if phase_time <= 0.0:
			if phase == "turn":
				_reset_positions()
				phase = "ready"
				phase_time = 1.7
				events.append({"type": "rerack", "pass": pass_number})
			else:
				phase = "charge"
				events.append({"type": "charge"})
		for fighter in fighters:
			# HORSE-065: the horse gets its breath back between passes, partly.
			fighter.stamina = minf(100.0,float(fighter.stamina)+Condition.rest_rate(fighter.stats)*delta)
			fighter.arm = minf(100.0,float(fighter.get("arm",100.0))+Condition.ARM_REST*delta)
			if float(fighter.get("guard_rest_delay",0.0))<=0:
				fighter.guard_arm = minf(100.0,float(fighter.get("guard_arm",100.0))+Condition.ARM_REST*delta)
			# The inactive turn phase still shows the horses riding out.
			# No contacts are evaluated here; reracking resets all anchors.
			fighter.gait_moving = phase=="turn" and float(fighter.speed)>.5
			if fighter.gait_moving:
				release_drive_pose(fighter,delta)
				fighter.x += int(fighter.direction)*float(fighter.speed)*delta
				fighter.gait_phase += delta*TAU*Gait.frequency(float(fighter.speed))
		# The two poses are independent here as in charge. Publish together
		# before taking either sweep snapshot, including the ready->charge tick.
		if not _advance_pair123(delta):return
		for fighter in fighters:_cache_pose(fighter)
		_consume_seat_exits113()
		return
	if pace155.tracks[0].is_empty() or pace155.tracks[0].back().number!=pass_number:
		pace155.begin(pass_number,fighters)
	for rider_index155 in fighters.size():
		var fighter:Dictionary=fighters[rider_index155]
		var old_mount_hand = hand_position(fighter) if not bool(fighter.get("physics115",false)) else Vector2.ZERO
		# HORSE-065: load (rider, armour, helmet, shield, lance) against the
		# horse's capacity sets drain, recovery and a small speed factor. A tired
		# horse can still be urged, but its gallop ceiling sinks toward a canter
		# instead of the old hard stop at 1% stamina.
		var multiplier = float(fighter.stats.get("speed", 1.0))*Condition.load_speed_factor(fighter.stats)
		var accelerating = bool(fighter.boost)
		var stamina_rate = -Condition.urged_rate(fighter.stats,float(fighter.speed),GALLOP_SPEED*multiplier,TROT_SPEED*multiplier) if accelerating else Condition.recovery_rate(fighter.stats,float(fighter.speed),GALLOP_SPEED*multiplier,TROT_SPEED*multiplier)
		fighter.stamina = clampf(float(fighter.stamina)+stamina_rate*delta,0.0,100.0)
		ride_rate159[rider_index155] = stamina_rate
		fighter.stride156=Condition.stride_next(float(fighter.stride156),float(fighter.speed),GALLOP_SPEED*multiplier,delta)
		var ceiling = minf(Condition.gallop_ceiling(float(fighter.stamina)),Condition.stride_ceiling(fighter.stride156))
		var target_speed = (maxf(GALLOP_SPEED*ceiling,TROT_SPEED) if accelerating else TROT_SPEED) * multiplier
		if float(fighter.surge) > 0.0 and not time_effect_active:
			if accelerating:
				target_speed = SURGE_SPEED * multiplier * ceiling
			fighter.surge = maxf(0.0, float(fighter.surge) - delta)
		var difference = target_speed-float(fighter.speed)
		var accel_factor = Condition.acceleration_factor(fighter.stats,float(fighter.stamina))
		var desired_acceleration = (ACCELERATION*accel_factor if accelerating else START_ACCELERATION) if difference>0 else -COAST_DECELERATION
		if absf(difference)<.001:
			desired_acceleration = 0
		fighter.accel_command = move_toward(float(fighter.get("accel_command",0.0)),desired_acceleration,ACCELERATION_SLEW*delta)
		# Releasing the spur starts deceleration on this tick, even during a
		# rising acceleration envelope. The horse still coasts with inertia.
		if difference<0 and float(fighter.accel_command)>0:
			fighter.accel_command = -COAST_DECELERATION*.45
		elif difference>0 and float(fighter.accel_command)<0:
			fighter.accel_command = ACCELERATION*.28
		var old_speed = float(fighter.speed)
		fighter.speed = move_toward(old_speed,target_speed,absf(float(fighter.accel_command))*delta)
		pace155.tick(rider_index155,fighter,delta)
		fighter.acceleration = (float(fighter.speed)-old_speed)/maxf(.00001,delta)
		var old_drive = float(fighter.get("motion_drive",0.0))
		advance_drive(fighter,float(fighter.acceleration)/ACCELERATION,delta)
		# FEEL-094: pumping the spur on and off jerks the seat as well.
		add_fidget(fighter,FIDGET_WEIGHT.drive*absf(float(fighter.motion_drive)-old_drive))
		advance_seat(fighter,delta)
		fighter.x += int(fighter.direction) * float(fighter.speed) * delta
		fighter.gait_moving = true
		fighter.gait_phase += delta*TAU*Gait.frequency(float(fighter.speed))
		if not bool(fighter.get("physics115",false)):
			fighter.mount_velocity_y = (hand_position(fighter).y-old_mount_hand.y)/maxf(.00001,delta)
	if not _advance_pair123(delta):return
	_consume_seat_exits113()
	# Gather both candidates BEFORE applying either result, preserving simultaneous hits.
	var contacts: Array = []
	for i in range(2):
		if not fighters[i].acted:
			var contact = _detect_contact(i, delta)
			if not contact.is_empty():
				contacts.append(contact)
	if not contacts.is_empty():
		pace155.mark(fighters,"接触")
		pace155.record157(contacts,fighters)
	elif fighters[0].x>=fighters[1].x:pace155.mark(fighters,"交错")
	# Both strikes were already committed before this batch landed. Newly
	# received injury cannot retroactively weaken the second enumerated hit.
	# Existing injuries still affect strength; later physics steps recapture it.
	if not contacts.is_empty(): Knacks164.watch(fighters)
	for contact in contacts:
		contact["attacker_strength113"] = RiderCondition.strength_factor(fighters[int(contact.attacker)])
		contact["knack164"] = Knacks164.strike(fighters[int(contact.attacker)],contact,pass_number)
	for contact in contacts:
		_apply_contact(contact)
	for fighter in fighters:
		_cache_pose(fighter)
	if fighters[0].ko or fighters[1].ko or fighters[0].dead or fighters[1].dead:
		_finish("terminal")
	elif ride_out_done159():
		if single_defence153 or pass_number >= max_passes167:
			_finish("hp")
		else:
			_credit_ride_out159()
			pass_number += 1
			phase = "turn"
			phase_time = 1.6
			events.append({"type": "turn", "pass": pass_number})

func ride_out_done159() -> bool:
	var gap = float(fighters[0].x)-float(fighters[1].x)
	# The single-lance drill keeps its longer look at the saddle recovering.
	if gap>=FULL_GAP159: return true
	if gap<CLEAR_GAP159 or single_defence153: return false
	# Never cut away from a rider who is still sliding or slumping: the fall
	# may yet decide this pass. FULL_GAP still bounds the wait.
	for fighter in fighters:
		if int(fighter.get("seat_warning153",0))>0 or float(fighter.get("slump",0.0))>0.0: return false
	return true

func _credit_ride_out159() -> void:
	# Pay out the breath (or the spurring) of the ground no longer shown. The
	# time is exactly what both riders needed to pass the former end lines, so
	# a shorter wait changes neither horse's reserve for the next pass.
	var seconds = 0.0
	for fighter in fighters:
		var left = EXIT_X-float(fighter.x)*int(fighter.direction)
		seconds = maxf(seconds,left/maxf(60.0,float(fighter.speed)))
	seconds = minf(seconds,12.0)
	for i in range(2):
		var fighter = fighters[i]
		fighter.stamina = clampf(float(fighter.stamina)+ride_rate159[i]*seconds,0.0,100.0)
		var arm = Condition.arm_rate(fighter.stats,0.0,0.0)*seconds
		fighter.arm = minf(100.0,float(fighter.get("arm",100.0))+arm)
		fighter.guard_arm = minf(100.0,float(fighter.get("guard_arm",100.0))+arm)

static func swept_circle(old_tip: Vector2, new_tip: Vector2, old_center: Vector2, new_center: Vector2, radius: float) -> float:
	var start = old_tip - old_center
	var end = new_tip - new_center
	if start.length_squared() <= radius * radius:
		return 0.0
	return Geometry2D.segment_intersects_circle(start, end, Vector2.ZERO, radius)

static func swept_lance(old_hand: Vector2, new_hand: Vector2, old_angle: float, new_angle: float, old_length: float, new_length: float, direction: int, old_center: Vector2, new_center: Vector2, radius: float, delta: float) -> Dictionary:
	# Subdivide the rotational arc as well as sweeping relative translation.
	# At normal 120 Hz the angular step is <0.038 rad. Eight-pixel arc chords
	# also cover deliberately exaggerated test poses and longer shop lances.
	var angle_delta = new_angle - old_angle
	var segments = maxi(1, ceili(absf(angle_delta) * maxf(old_length,new_length) / 8.0))
	var previous = old_hand + Vector2(cos(old_angle)*direction,sin(old_angle))*old_length
	var arc_margin = maxf(old_length,new_length)*(1.0-cos(absf(angle_delta)/segments*.5))
	for segment in range(segments):
		var t0 = float(segment)/segments
		var t1 = float(segment+1)/segments
		var angle = lerpf(old_angle,new_angle,t1)
		var current = old_hand.lerp(new_hand,t1) + Vector2(cos(angle)*direction,sin(angle))*lerpf(old_length,new_length,t1)
		# Sagitta bounds the curved path outside each linear sweep chord.
		var fraction = swept_circle(previous,current,old_center.lerp(new_center,t0),old_center.lerp(new_center,t1),radius+maxf(.01,arc_margin))
		if fraction >= 0.0:
			return {"fraction":lerpf(t0,t1,fraction),"point":previous.lerp(current,fraction),
				"velocity":(current-previous)/maxf(delta/segments,0.000001)}
		previous = current
	return {}

func _detect_contact(index: int, delta: float) -> Dictionary:
	var attacker = fighters[index]
	var defender = fighters[1 - index]
	# Once well past a target, a lance pointing forward cannot hit backwards.
	if (float(defender.x) - float(attacker.x)) * int(attacker.direction) < -115.0:
		return {}
	var current_hand = hand_position(attacker)
	var rendered_angle=lance_render_angle(attacker)
	var rendered_length=lance_render_length(attacker)
	# Enclose the entire rotating shaft by its maximum reach around both
	# hand endpoints. All target centres move linearly during the exact sweep.
	var reach := maxf(rendered_length,float(attacker.prev_length))+maxf(60.0*float(defender.stats.get("shield_scale",1.0)),30.0)+1.0
	if int(attacker.direction)>0:
		var nearest := minf(minf(head_position(defender).x,defender.prev_head.x),minf(body_position(defender).x,defender.prev_body.x))
		nearest=minf(nearest,minf(flank_position(defender).x,defender.prev_flank.x))
		nearest=minf(nearest,minf(shield_position(defender).x,defender.prev_shield.x))
		if maxf(current_hand.x,attacker.prev_hand.x)+reach<nearest:return {}
	else:
		var nearest := maxf(maxf(head_position(defender).x,defender.prev_head.x),maxf(body_position(defender).x,defender.prev_body.x))
		nearest=maxf(nearest,maxf(flank_position(defender).x,defender.prev_flank.x))
		nearest=maxf(nearest,maxf(shield_position(defender).x,defender.prev_shield.x))
		if minf(current_hand.x,attacker.prev_hand.x)-reach>nearest:return {}
	var current_shield_angle = shield_angle(defender)
	var targets = [
		{"zone": "head", "center": head_position(defender), "old": defender.prev_head, "radius": 24.0},
		{"zone": "body", "center": body_position(defender), "old": defender.prev_body, "radius": 30.0},
		{"zone":"flank","center":flank_position(defender),"old":defender.prev_flank,"radius":22.0},
		{"zone":"body","center":neck_between163(body_position(defender),head_position(defender)),"old":neck_between163(defender.prev_body,defender.prev_head),"radius":NECK_RADIUS163}]
	if float(defender.shield) > 0.0:
		# The circle is only a cheap broad phase; the shared outline resolves contact.
		targets.append({"zone": "shield", "center": shield_position(defender), "old": defender.prev_shield, "radius": 60.0*float(defender.stats.get("shield_scale",1.0))})
	var earliest = 2.0
	var found: Dictionary = {}
	var sweep: Dictionary = {}
	for target in targets:
		var candidate = swept_lance(attacker.prev_hand,current_hand,attacker.prev_aim,rendered_angle,attacker.prev_length,rendered_length,int(attacker.direction),target.old,target.center,target.radius,delta)
		if target.zone=="shield" and not candidate.is_empty():
			candidate = Shield.sweep(attacker.prev_hand,current_hand,attacker.prev_aim,rendered_angle,attacker.prev_length,rendered_length,int(attacker.direction),target.old,target.center,float(defender.get("prev_shield_angle",current_shield_angle)),current_shield_angle,int(defender.direction),str(defender.stats.get("shield_shape","kite")),delta,float(defender.stats.get("shield_scale",1.0)))
		if not candidate.is_empty() and float(candidate.fraction) < earliest:
			earliest = candidate.fraction
			found = target
			sweep = candidate
	if found.is_empty():
		return {}
	var tip_velocity = Vector2(sweep.velocity)
	var target_velocity = (Vector2(found.center) - Vector2(found.old)) / maxf(delta, 0.0001)
	# lane_y is drawing depth, not a hill the near rider must climb. Remove
	# that projected lane offset from elevation for axial force only. Keep
	# the visible shaft/sweep/contact point untouched, so aiming stays exact.
	var visual_angle = lerpf(float(attacker.prev_aim),rendered_angle,float(sweep.fraction))
	var depth_slope=-2.0*float(attacker.get("lane_y",0.0))/maxf(1.0,float(attacker.stats.get("reach",247.0)))
	var visual_length=lerpf(float(attacker.prev_length),rendered_length,float(sweep.fraction))
	var elevation=atan2(sin(visual_angle)*visual_length-depth_slope*lance_length(attacker),cos(visual_angle)*visual_length)
	var shaft = Vector2(cos(elevation)*int(attacker.direction),sin(elevation))
	# Rotation contributes to the swept hit and incidence below. Its velocity
	# is perpendicular to the real shaft, so it cannot create axial thrust.
	var hand_velocity = (current_hand-Vector2(attacker.prev_hand))/maxf(delta,0.0001)
	var relative_speed = clampf((hand_velocity-target_velocity).dot(shaft),30.0,1050.0)
	var event = {"attacker": index, "defender": 1 - index, "zone": found.zone, "speed": relative_speed,
		"position": sweep.point, "type": "hit", "combat_elevation":elevation,"shaft_alignment":clampf(cos(elevation),.4,1.0),
		# Presentation-only pre-impact motion. Capture before either simultaneous
		# contact changes a rider; fracture pieces must not use a fixed toss.
		"break_hand_velocity":hand_velocity,
		"break_angular_velocity":angle_difference(float(attacker.prev_aim),rendered_angle)*int(attacker.direction)/maxf(delta,.0001)}
	# Bounded, presentation-only evidence captured at the real sweep fraction.
	# A review must show the FIRST contact, not a later spear/sprite overlap.
	var at=float(sweep.fraction)
	event.contact_geometry={"point":Vector2(sweep.point),"head":Vector2(defender.prev_head).lerp(head_position(defender),at),
		"body":Vector2(defender.prev_body).lerp(body_position(defender),at),"flank":Vector2(defender.prev_flank).lerp(flank_position(defender),at),
		"tip_before":Vector2(attacker.prev_tip),"tip_after":tip_position(attacker),"incoming":tip_velocity-target_velocity,
		"attacker_direction":int(attacker.direction),"shield":Shield.world_polygon(Vector2(defender.prev_shield).lerp(shield_position(defender),at),lerpf(float(defender.get("prev_shield_angle",current_shield_angle)),current_shield_angle,at),int(defender.direction),str(defender.stats.get("shield_shape","kite")),float(defender.stats.get("shield_scale",1.0))) if float(defender.shield)>0.0 else PackedVector2Array()}
	if found.zone=="shield":
		# Reconstruct the exact local ray used for shield-region classification.
		# The outline entry by itself always looks like an edge strike.
		var face_angle=lerpf(float(defender.get("prev_shield_angle",current_shield_angle)),current_shield_angle,at)
		event.contact_geometry["shield_axis154"]=Vector2(sweep.local_incoming).rotated(face_angle)*Vector2(defender.direction,1)
		event.contact_local = sweep.contact_local
		event.merge(Shield.contact_region(sweep.contact_local,sweep.local_incoming,str(defender.stats.get("shield_shape","kite")),float(defender.stats.get("shield_scale",1.0))))
	elif found.zone in ["body","flank"]:
		# The two broad body circles overlap near the belt. Contact time and
		# position MUST stay on the earliest sweep, but the lip of the larger
		# chest circle is not an anatomical edge. Resolve the load on the
		# moving trunk axis, with round ends above the chest/below the belt.
		var chest:Vector2=event.contact_geometry.body
		var waist:Vector2=event.contact_geometry.flank
		var along=waist-chest
		var u=clampf((Vector2(sweep.point)-chest).dot(along)/maxf(.001,along.length_squared()),0,1)
		var normal=Vector2(sweep.point)-chest.lerp(waist,u)
		if along.length_squared()>1.0:
			event.zone="flank" if u>=.50 else "body"
			event.trunk_progress133=u
		var incoming=tip_velocity-target_velocity
		event.trunk_incidence133=clampf(-incoming.normalized().dot(normal.normalized()),0,1)
	elif found.zone=="head":
		# Outward normal at the actual entry point, with target translation at
		# the same sweep fraction. Do not use screen position or merely aim height.
		var center_at_contact = Vector2(found.old).lerp(found.center,float(sweep.fraction))
		var normal = Vector2(sweep.point)-center_at_contact
		var incoming = tip_velocity-target_velocity
		event.head_incidence = clampf(-incoming.normalized().dot(normal.normalized()),0,1) if normal.length_squared()>.0001 and incoming.length_squared()>.0001 else 0.0
	return event

func _apply_contact(contact: Dictionary) -> void:
	_ensure_body115(int(contact.attacker))
	_ensure_body115(int(contact.defender))
	var attacker = fighters[int(contact.attacker)]
	var defender = fighters[int(contact.defender)]
	# Snapshot effort at contact. The horse can recover on the run-out,
	# and knockback can move the shield after the strike has resolved.
	contact["mount_at_contact139"]=float(attacker.stamina)
	contact["guard_arm_at_contact139"]=float(defender.get("guard_arm",100.0))
	contact["guard_moving139"]=float(defender.shield)>0 and absf(float(defender.get("guard_rate",0)))>.1
	contact["defender_hp_before"]=float(defender.hp)
	contact["shield_before"]=float(defender.shield)
	contact["lance_durability_before"]=float(attacker.durability)
	contact["attacker_lance_broken_before"]=bool(attacker.broken)
	attacker.acted = true
	var speed = float(contact.speed)
	var support = lerpf(.38,1.0,float(attacker.get("lance_stability",1.0)))
	var power = float(attacker.stats.get("power",1.0))*(.66 if attacker.broken else 1.0)*(1.0+maxf(float(attacker.lean),0)*.08-maxf(-float(attacker.lean),0)*.28)*support
	power *= Condition.drive(float(attacker.speed),GALLOP_SPEED)
	power *= float(contact.get("attacker_strength113",RiderCondition.strength_factor(attacker)))
	power *= float(contact.get("knack164",1.0))
	contact["drive"] = Condition.drive(float(attacker.speed),GALLOP_SPEED)
	var alignment = clampf(float(contact.get("shaft_alignment",cos(lance_angle(attacker)))), 0.4, 1.0)
	var impulse = speed * 0.085 * power * alignment
	var damage = float(tuning.damage) * pow(speed / 620.0, 1.25) * power * alignment
	var energy = pow(speed/float(tuning.get("full_closing_speed",960.0)),float(tuning.get("speed_exponent",.95)))*power*alignment
	var continuous = bool(tuning.get("continuous_shield",false))
	if continuous:
		impulse = float(tuning.impulse)*energy
		damage = float(tuning.damage)*energy
	var armor_effect = float(tuning.armor_effect)
	var zone = str(contact.zone)
	if zone=="shield" and not contact.has("shield_region"):
		var inverse = shield_transform(defender).affine_inverse()
		contact.contact_local = inverse*Vector2(contact.position)
		var incoming = Vector2(cos(lance_angle(attacker))*int(attacker.direction),sin(lance_angle(attacker)))
		contact.merge(Shield.contact_region(contact.contact_local,inverse.basis_xform(incoming),str(defender.stats.get("shield_shape","kite")),float(defender.stats.get("shield_scale",1.0))))
	var glanced = false
	var head_outcome = ""
	var head_angle_factor = 1.0
	var unarmoured_head_damage = 0.0
	var shield_before = float(defender.shield)
	var shield_cost134=0.0
	if zone == "head":
		unarmoured_head_damage = damage*1.38*1.32
		if continuous:
			# The old nasal helm stays at 85. Below it, a straw brim and
			# a padded coif now have distinct protection without shifting iron.
			var helmet = clampf(float(defender.stats.get("helmet",.08)),0,.44)
			var protected_damage = lerpf(85.0,70.0,clampf((helmet-.08)/.36,0,1))
			damage = (protected_damage+maxf(.08-helmet,0)*112.5)*energy
			impulse *= .95
		else:
			damage *= 1.38 * (1.0 - float(defender.stats.get("helmet", 0.08))*armor_effect)
			impulse *= .86
		if mode=="war" or continuous:
			# Missing geometry can never award a new critical hit. Legacy synthetic
			# events keep their former damage, but actual sweeps always supply it.
			var incidence = clampf(float(contact.get("head_incidence",1.0)),0,1)
			head_angle_factor = lerpf(.22,1.0,smoothstep(.55,.90,incidence)) if continuous else lerpf(.20,1.0,incidence*incidence)
			glanced = incidence<.60
			damage *= head_angle_factor
			impulse *= lerpf(.25,1.0,smoothstep(.60,.90,incidence)) if continuous else lerpf(.25,1.0,incidence)
			head_outcome = "glance" if glanced else "solid"
	elif zone in ["body","flank"]:
		damage *= 1.0 - float(defender.stats.get("armor", 0.10))*armor_effect
		impulse *= 1.28 if zone=="flank" else 1.18
		# Reward a committed, square contact only. A late swing, a broken
		# shaft or a fast opponent alone cannot supply a full charge.
		if continuous and not attacker.broken and contact.has("trunk_incidence133"):
			var square=smoothstep(.52,.94,float(contact.trunk_incidence133))
			var rush=smoothstep(.52,.94,float(attacker.speed)/GALLOP_SPEED)*smoothstep(.42,.85,speed/float(tuning.full_closing_speed))
			var committed_line = square*smoothstep(.45,.92,support)*alignment
			var load133 = rush*committed_line
			contact["direct_load133"]=load133
			# A clean open line is worth damage before full gallop. Glances,
			# first contact on a shield and a broken shaft get no such gain.
			# Never convert extra HP damage directly into a seat exit.
			var drive = smoothstep(.10,.60,float(attacker.speed)/GALLOP_SPEED)
			var approach = smoothstep(.10,.61,speed/float(tuning.full_closing_speed))
			var exposed = committed_line*drive*approach
			contact["exposed_load139"] = exposed
			# Square, committed hits compress thin clothing. The added injury
			# disappears at mail. The seat impulse and all shield paths are separate.
			var clothing := float(defender.stats.get("armor",.10))
			if clothing < .10 and not glanced:
				var gap := clampf((.10-clothing)/.09,0.0,1.0)
				damage *= 1.0+.068*gap*exposed
			damage *= 1.0+load133*(.30 if zone=="flank" else .21)+exposed*.40
			# An oblique hit near the lower rim can still hurt. Its lateral
			# deflection does less work against the saddle than a square
			# impact. Preserve the full-speed centre without a random KO roll.
			var seated_line = smoothstep(.70,.96,float(contact.trunk_incidence133))
			impulse *= (1.0+load133*(.12 if zone=="flank" else .045)+.018*exposed)*lerpf(.76,1.0,seated_line)
	else:
		if continuous:
			var transfer = shield_transfer(float(contact.get("eccentricity",0.0)),float(contact.get("combat_elevation",lance_angle(attacker))),shield_angle(defender))
			var protection: Dictionary = defender.stats.get("shield_protection",{"leak":.10,"absorb":0.0})
			var factor = float(transfer.factor)
			glanced = factor<.55
			var raw_damage = float(tuning.shield_damage)*energy
			shield_cost134=raw_damage*lerpf(.30,1.0,factor)
			defender.shield=maxf(0.0,shield_before-shield_cost134)
			damage = raw_damage*float(protection.get("leak",.10))*pow(factor,1.5)
			impulse *= factor*(1.0-clampf(float(protection.get("absorb",0.0)),0,.15))
			contact.merge({"shield_transfer":factor,"position_factor":transfer.position,"angle_factor":transfer.angle,"shield_angle_difference":transfer.deviation})
			if glanced:
				defender.guard_stun = maxf(float(defender.get("guard_stun",0.0)),.20)
				attacker.lance_stability = maxf(.20,float(attacker.lance_stability)-.18*(1.0-factor))
				# Deflection injects velocity; the shaft never teleports to a new aim.
				attacker.aim_rate = clampf(float(attacker.get("aim_rate",0.0))+float(contact.get("lever",0.0))*.65,-.9,.9)
		else:
			var angle_difference = absf(float(contact.get("combat_elevation",lance_angle(attacker))) - float(defender.lean) * 0.38)
			glanced = angle_difference > 0.16 or absf(float(defender.lean))>.35
			defender.shield = maxf(0.0, float(defender.shield) - damage * (0.7 if glanced else 1.15))
			damage *= float(tuning.shield_glance_damage) if glanced else float(tuning.shield_rider_damage)
			impulse *= float(tuning.shield_glance_impulse) if glanced else float(tuning.shield_impulse)
	damage = Knacks164.spare(defender,contact,damage)
	if mode == "war" and zone != "shield":
		damage *= 1.32
	if mode=="war" and zone=="head":
		var committed = contact.has("head_incidence") and float(contact.head_incidence)>=WAR_HEAD_INCIDENCE and speed>=WAR_HEAD_SPEED and float(attacker.get("lance_stability",1.0))>=WAR_HEAD_STABILITY and not attacker.broken
		contact["head_severity"] = damage
		var load_before = float(defender.get("head_load",0.0))
		var load_quality = 0.0
		if contact.has("head_incidence") and not attacker.broken:
			# Continuous transfer avoids an all-or-nothing injury jump for a
			# one-pixel change near the edge or a tiny change in arm stability.
			load_quality = smoothstep(.60,.90,float(contact.head_incidence))*smoothstep(.45,.80,float(attacker.get("lance_stability",1.0)))
		var load_added = (damage+impulse*.40)*load_quality
		defender.head_load = load_before+load_added
		contact["head_load_before"] = load_before
		contact["head_load_added"] = load_added
		contact["head_load"] = defender.head_load
		contact["head_reason"] = "glance" if glanced else ("broken" if attacker.broken else ("unsteady" if float(attacker.get("lance_stability",1.0))<.65 else ("low_speed" if speed<600.0 else "solid")))
		if committed and damage>=WAR_HEAD_DAMAGE:
			head_outcome = "fatal"
			damage = maxf(damage,float(defender.hp))
		elif load_before>0.0 and load_added>=12.0 and float(defender.head_load)>=WAR_HEAD_LOAD_LIMIT:
			head_outcome = "cumulative_fatal"
			damage = maxf(damage,float(defender.hp))
		elif committed and unarmoured_head_damage*head_angle_factor>=WAR_HEAD_DAMAGE and damage<WAR_HEAD_DAMAGE:
			head_outcome = "helmet_block"
		contact["head_outcome"] = head_outcome
	defender.hp = maxf(0.0, float(defender.hp) - damage)
	attacker.damage_total += damage
	defender.last_hit = zone
	if zone != "shield" and damage > 11.0:
		defender.wounds.append({"zone":zone,"severity":damage})
	var brace = 1.0+maxf(float(defender.lean),0)*.14-maxf(-float(defender.lean),0)*.14
	# EQUIP-066: a heavier armoured rider sits more firmly (more inertia).
	var seat = Condition.seat(defender.stats)
	# FEEL-094: a rider caught mid-flail has a weaker seat and loses more balance.
	var unsteady = float(defender.get("unsteady",0.0))
	var threshold = float(tuning.ko_threshold) * float(defender.stats.get("stability", 1.0))*brace*seat*(1.0-UNSTEADY_THRESHOLD_LOSS*unsteady)
	threshold *= RiderCondition.support_factor(defender)
	if continuous:
		# A nearly stationary mount cannot carry the rider through the same
		# impulse. At full gallop the table's neutral-seat thresholds stay exact.
		threshold *= lerpf(.88,1.0,smoothstep(.30,1.0,float(defender.speed)/GALLOP_SPEED))
	var seat_impulse = impulse
	if continuous and zone=="shield":
		# Resolve the supported and unsupported parts of the SAME impact.
		# A shield failing in the last instant has already carried most of it.
		var blocked=clampf(shield_before/maxf(.001,shield_cost134),0,1)
		var overload=smoothstep(1.0,1.65,impulse/maxf(1.0,threshold))
		# Worn shields and a yielding guard pass more of a direct load to
		# the seat. Deflections and a well-braced fresh block remain useful.
		var wear=1.0-clampf(shield_before/maxf(1.0,float(defender.stats.get("shield_capacity",95.0))),0,1)
		var brace_loss=1.0-smoothstep(.02,.48,float(defender.lean))
		var pressure=smoothstep(.60,1.0,float(contact.get("shield_transfer",0.0)))*smoothstep(.44,.96,impulse/maxf(1.0,threshold))
		var carry=.42+pressure*(.09*brace_loss+.24*wear)
		# Fatigue matters here only while the shield is still moving.
		# A tired but planted guard retains its absorption. One pressure
		# budget (max, not product) avoids taxing a reversal twice.
		var moving_guard=smoothstep(.18,1.05,absf(float(defender.guard_rate)))
		var tired_guard=1.0-smoothstep(12.0,62.0,float(defender.guard_arm))
		var direct=smoothstep(.50,.95,float(contact.get("shield_transfer",0.0)))
		var guard_loss=.20*moving_guard*tired_guard*direct
		# Only a high axial load can carry a moving rider through the guard.
		# Use solved trunk motion AND continuing lean, so a deliberate return
		# to centre pays no stale fidget cost from this channel.
		var momentum=float(defender.get("rear_motion153",0.0))*direct*smoothstep(30.0,55.0,impulse)
		var support_loss=maxf(guard_loss,.94*momentum)
		contact["rear_load153"]=momentum
		contact["guard_loss153"]=guard_loss
		contact["support_stress153"]=support_loss
		var transfer_to_seat=lerpf(carry,1.0,maxf(overload,maxf(.55*unsteady,support_loss)))
		seat_impulse*=lerpf(1.0,transfer_to_seat,blocked)
		contact["shield_supported134"]=blocked
	seat_impulse = Knacks164.seat(defender,contact,seat_impulse,threshold)
	contact["seat_impulse"] = seat_impulse
	defender.balance = maxf(0.0,float(defender.balance)-seat_impulse*(float(tuning.head_balance_loss) if zone=="head" else float(tuning.balance_loss))/seat*(1.0+UNSTEADY_BALANCE_GAIN*unsteady))
	contact["unsteady"] = unsteady
	contact["ko_threshold"] = threshold
	contact["impulse_ratio"] = seat_impulse/maxf(.001,threshold)
	var condition = RiderCondition.apply_hit(defender,contact,damage,seat_impulse,threshold,mode)
	contact.merge(condition,true)
	var ko_reason = str(condition.ko_reason)
	var stress = speed * 0.062 * (1.15 if zone == "shield" else 0.8)
	attacker.durability = maxf(0.0, float(attacker.durability) - stress)
	var break_probability = break_chance(mode, impulse, float(attacker.stats.get("durability", 100.0)))
	var broke_now = not attacker.broken and (float(attacker.durability) <= 0.0 or rng.randf() < break_probability)
	var old_tip = tip_position(attacker)
	var old_hand = hand_position(attacker)
	var old_reach = lance_render_length(attacker)
	var stub_reach=old_reach*66.0/maxf(66.0,lance_length(attacker))
	if broke_now:
		attacker.broken = true
	contact.merge({"defender_hp_after":float(defender.hp),"shield_after":float(defender.shield),"lance_durability_after":float(attacker.durability),"break_probability":break_probability})
	# EQUIP-067 tournament score (arena), after historical score cheques:
	# a clean shield strike 1, body/flank 2, helm 3, +1 for breaking the
	# lance on the strike; a glancing blow scores nothing. Unhorsing still ends
	# the match at once. Before, three passes with no fall were decided by a
	# few points of hidden health, which read as random.
	var points = 0
	var attaint = false
	if not glanced:
		points = {"shield":1,"body":2,"flank":2,"head":3}.get(zone,0)
		# EQUIP-069 (user approved): armour earns its keep in the score. A body
		# or helm strike counts in full only if enough force gets through the
		# armour (an "attaint"); a weaker one is a mere touch worth 1. Before,
		# scores ignored armour, so heavy kit kept only its costs in the arena
		# and light kit won 66% at equal skill (balance068-v0427-m1).
		if zone!="shield":
			attaint = damage>=ATTAINT_DAMAGE
			if not attaint:
				points = 1
		if broke_now:
			points += 1
	if zone=="shield" and not shield_scores167: points = 0
	points = Knacks164.points(attacker,contact,zone,glanced,broke_now,points)
	attacker.score = int(attacker.get("score",0))+points
	attacker.surge = 0.20
	defender.surge = 0.20
	contact.merge({"damage": damage, "impulse": impulse, "glanced": glanced, "broke": broke_now, "points": points, "attaint": attaint, "dead": defender.dead, "ko": defender.ko,"ko_reason":ko_reason,"support":support,"balance_left":defender.balance,"shield_broke":shield_before>0 and float(defender.shield)<=0,
		"break_tip":old_tip,"break_hand":old_hand,"break_reach":old_reach,"break_stub_reach":stub_reach,"break_angle":lance_render_angle(attacker),"break_direction":attacker.direction,
		# FEEL-097: ground speeds for the presentation of momentum (camera kick,
		# fall trajectory, horse jolt). Read only by visuals; no rule uses them.
		"attacker_speed":float(attacker.speed),"defender_speed":float(defender.speed),
		"defender_ground_y":float(defender.get("lane_y",0.0))+Gait.GROUND,
		"attacker_direction":int(attacker.direction),"defender_direction":int(defender.direction)})
	Knacks164.settle(attacker,defender,contact)
	var loading = reaction_strength(contact)
	if bool(defender.get("physics115",false)):
		var physical_hit=contact.duplicate(true)
		var through_seat = smoothstep(.65,1.45,seat_impulse/maxf(1.0,threshold))
		var fraction=lerpf(.42,1.0,through_seat)
		if zone=="shield":
			fraction=maxf(fraction,float(contact.get("rear_load153",0.0)))
		if zone in ["body","flank"]:
			fraction=lerpf(fraction,1.0,.73*float(contact.get("direct_load133",0.0)))
		# At an intermediate pace the torso absorbs more of the load
		# before the pelvis loses support. Keep full gallop, HP, sound
		# and camera weight intact. No change for blocks or head contact.
		if zone=="body" and contact.has("exposed_load139"):
			var carry = smoothstep(.77,.92,float(attacker.speed)/GALLOP_SPEED)
			fraction *= lerpf(.88,1.0,carry)
		physical_hit.impulse=seat_impulse*fraction
		contact["body_load133"]=physical_hit.impulse
		physical_hit.direction=int(attacker.direction)
		var elevation115=float(contact.get("combat_elevation",lance_angle(attacker)))
		var force_axis115=Vector2(cos(elevation115)*int(attacker.direction),sin(elevation115))
		physical_hit.impulse_axis115=force_axis115
		bodies115[int(contact.defender)].queue_hit(physical_hit)
		# The hand receives the opposite shaft reaction. The remaining load is
		# absorbed by shaft flex/fracture and the mounted supports; the two
		# riders must not both receive the old fixed upward presentation kick.
		var reaction=impulse*(.12 if broke_now else .22)
		var brace_share=Load152.share(attacker,elevation115)
		Load152.absorb(attacker,reaction,brace_share)
		contact["stock_impulse152"]=reaction*brace_share
		contact["grip_impulse152"]=reaction*(1.0-brace_share)
		var reaction_hit={"zone":"lance","position":hand_position(attacker),"impulse":reaction,"brace_share152":brace_share,"direction":int(defender.direction),"impulse_axis115":-force_axis115,"source":"weapon_reaction"}
		bodies115[int(contact.attacker)].queue_hit(reaction_hit)
		# Preserve the first-hit shaft pose for the break event above, then
		# carry an intact spent point clear through the same physical angle.
		var clearance=contact.duplicate(false)
		clearance.clearance_height122=Vector2(contact.position).y-shield_position(defender).y
		bodies115[int(contact.attacker)].begin_lance_clearance122(clearance,float(attacker.aim))
	else:
		var angular_kick = -11.2 if zone=="head" else (9.0 if zone=="flank" else (-8.4 if zone=="shield" else -10.0))
		defender.reaction_angular_velocity = clampf(float(defender.get("reaction_angular_velocity",0.0))+angular_kick*loading,-12.0 if zone=="body" else -10.0,9.0 if zone=="flank" else 5.5)
		defender.reaction_shift_velocity = maxf(-170.0,float(defender.get("reaction_shift_velocity",0.0))-145.0*loading)
		if zone=="shield":
			var eccentricity = float(contact.get("eccentricity",0.0))
			var shield_motion = clampf(sqrt(3.0/maxf(1.0,float(defender.stats.get("shield_kg",3.0)))),.72,1.30)
			defender.shield_compression_velocity = minf(760.0,float(defender.get("shield_compression_velocity",0.0))+690.0*loading*lerpf(1.0,.62,eccentricity)*shield_motion)
			# Edge torque remains visible even when little force reaches the torso.
			# Only velocity changes here; the same handle-constrained spring moves it.
			var twist_loading=maxf(loading,clampf(float(contact.get("speed",0))/900.0,0,1)*.65*eccentricity)
			defender.shield_twist_velocity = clampf(float(defender.get("shield_twist_velocity",0.0))+10.5*twist_loading*float(contact.get("lever",0.0))*shield_motion,-10.0,10.0)
		attacker.lance_compression_velocity = minf(360.0,float(attacker.get("lance_compression_velocity",0.0))+320.0*loading)
	_kick_presentation(attacker,defender,zone,loading)
	events.append(contact)

static func shield_transfer(eccentricity: float, elevation: float, shield_pose: float) -> Dictionary:
	# Both angles are in each rider's facing-local coordinates. The incoming
	# shaft is mirrored at the opposing rider, hence the sum, not subtraction.
	var deviation = absf(wrapf(elevation+shield_pose,-PI,PI))
	var position = lerpf(1.0,.30,smoothstep(1.0/3.0,1.0,clampf(eccentricity,0,1)))
	var angle = lerpf(1.0,.30,smoothstep(deg_to_rad(15.0),deg_to_rad(40.0),deviation))
	return {"position":position,"angle":angle,"factor":position*angle,"deviation":deviation}

static func absorbs(own_speed: float) -> float:
	# A galloping horse carries momentum through the blow; one at a walk or
	# standing is shoved back onto its haunches by the same impulse.
	return lerpf(1.55,.70,smoothstep(0.0,GALLOP_SPEED,own_speed))

func _kick_presentation(attacker: Dictionary, defender: Dictionary, zone: String, loading: float) -> void:
	# FEEL-097: presentation springs only; geometry, damage and KO are already
	# settled above. Both riders take the same impulse (the attacker through
	# his lance rest), but the slower horse is the one visibly knocked back.
	if zone=="head" and not bool(defender.get("physics115",false)):
		defender.reaction_neck_velocity = float(defender.get("reaction_neck_velocity",0.0))-HEAD_WHIP*loading
	var heavy = pow(loading,1.6)
	if not bool(defender.get("physics115",false)):defender.reaction_legs_velocity = minf(16.0,float(defender.get("reaction_legs_velocity",0.0))+float(LEG_KICK.get(zone,8.0))*heavy)
	defender.reaction_horse_velocity = minf(14.0,float(defender.get("reaction_horse_velocity",0.0))+HORSE_KICK*pow(loading,1.3)*absorbs(float(defender.speed))*(.7 if zone=="shield" else 1.0))
	attacker.reaction_horse_velocity = minf(14.0,float(attacker.get("reaction_horse_velocity",0.0))+HORSE_KICK*.55*pow(loading,1.3)*absorbs(float(attacker.speed)))
	if not bool(attacker.get("physics115",false)):attacker.reaction_legs_velocity = minf(16.0,float(attacker.get("reaction_legs_velocity",0.0))+2.5*heavy)

static func break_chance(match_mode: String, impulse: float, durability: float = 100.0) -> float:
	var quality = clampf(100.0 / maxf(durability, 60.0), 0.55, 1.5)
	return clampf(((0.48 + impulse * 0.0030) if match_mode == "arena" else (0.055 + impulse * 0.0011)) * quality, 0.02, 0.94)

func advance_terminal_pose113(delta: float) -> void:
	for fighter in fighters:
		if bool(fighter.get("physics115",false)):
			fighter.x+=float(fighter.speed)*int(fighter.direction)*delta
			fighter.gait_moving=float(fighter.speed)>.5
			if fighter.gait_moving:fighter.gait_phase+=delta*TAU*Gait.frequency(float(fighter.speed))
		advance_reaction(fighter,delta)
		release_drive_pose(fighter,delta)
		advance_unsteady(fighter,delta,false)
	if bodies115.size()==2 and bodies115[0]!=null and bodies115[1]!=null and not bodies115[0].transferred and not bodies115[1].transferred and OS.get_thread_caller_id()==OS.get_main_thread_id():
		if not _advance_pair123(delta):return
	else:
		for index in range(fighters.size()):_advance_body115(index,delta)
	_consume_seat_exits113()

static func physical_targets115(fighter: Dictionary, in_stride_frame:bool=false) -> Dictionary:
	# A shallow value view supplies desired controls without reading the solved
	# pose back into its own motor. Never mutate the live fighter while sampling.
	var desired=fighter.duplicate()
	desired.erase("_body_pose115")
	desired.physics115=false
	if in_stride_frame:
		# Solve at the same origin and orientation in both lanes. In a
		# position-based solver, a lane offset changes float32 rounding
		# and the velocity reconstructed at every substep.
		var depth=-2.0*float(desired.lane_y)/lance_input_length122(desired)
		var elevation=physical_aim134(float(desired.aim),depth)
		desired.aim=snappedf(elevation,.000001)
		desired.x*=desired.direction
		desired.lane_y=0.0
		desired.direction=1
	for key in ["reaction_angle","reaction_shift","reaction_neck","reaction_legs","shield_compression","shield_twist","lance_compression","seat_offset","seat_velocity","slump","sway"]:desired[key]=0.0
	desired.seat_support=1.0
	desired.unsteady=0.0
	var gait=gait_pose(desired)
	var visual=Gait.visual(gait,float(desired.get("gait_phase",0.0)),float(desired.speed),bool(desired.get("gait_moving",false)),float(desired.get("motion_drive",0.0)),seat_inertia(desired),float(desired.get("pose_clock113",0.0)),0.0,float(desired.get("reaction_horse",0.0)))
	var facing=int(desired.direction)
	var world=Vector2(float(desired.x),float(desired.get("lane_y",0.0)))
	var saddle=HIP+Vector2(visual.offset)
	var origin=world+saddle*Vector2(facing,1)
	# These anchors use one identical stride sample. Retain the original
	# addition order, including the offset to the visible saddle.
	# The neutral target above always has zero sway, slump, lift and shift.
	# Reuse the same unrounded gait sample and preserve vector addition order.
	var mirror=Vector2(facing,1)
	var old_origin=world+(Vector2(gait.offset)+Vector2(gait.rider_offset))*mirror+HIP*mirror
	var shift=origin-old_origin
	var angle=float(desired.lean)*(deg_to_rad(25.0) if float(desired.lean)>=0 else deg_to_rad(45.0))+float(gait.rider_pitch)+float(desired.get("injury_pose",0.0))
	var hand=_hand_at135(desired,angle,old_origin)
	# A loaded lift brings the forearm up. Keep the grip on the same
	# physical chain that generates the swept tip for both riders.
	hand.y-=float(fighter.get("support152",0.0))*2.5
	var center=_shield_at135(desired,angle,old_origin)
	var shield_frame=Transform2D(Vector2(facing,0),Vector2.DOWN,center)*Transform2D(angle,Vector2.ZERO)
	var pose=Rig115.arms(desired,Transform2D(angle*facing,origin),hand+shift,shield_frame*Vector2(-10,4)+shift,center+shift)
	var legs=Rig115.world_legs(desired,Rig115.seated_legs(desired,visual,saddle,saddle,seat_inertia(desired),0.0,true))
	var crest=PackedVector2Array()
	for point in HorseSurface113.crest_points(visual):crest.append(world+point*Vector2(facing,1))
	return {"pose":pose,"legs":legs,"gait_pitch":float(gait.rider_pitch),"crest":crest,
		"lean":float(desired.lean),"guard":float(desired.guard),"aim":float(fighter.aim)}

func _ensure_body115(index: int) -> void:
	if not bool(fighters[index].get("physics115",false)):return
	if bodies115[index]!=null:return
	var rider=Mounted115.new()
	var f:Dictionary=fighters[index]
	rider.initialize_lane134(f,physical_targets115(f,true),physical_targets115(f))
	bodies115[index]=rider
	fighters[index]._body_pose115=rider.snapshot

func _advance_body115(index: int, delta: float) -> void:
	var f:Dictionary=fighters[index]
	if not bool(f.get("physics115",false)):return
	_ensure_body115(index)
	var rider=bodies115[index]
	if rider.transferred:return
	var targets=physical_targets115(f,rider.in_stride134())
	# The solved hand belongs to the previous fixed tick at this point. Reading
	# it twice around horse movement returned zero and disabled deliberate
	# compensation for the stride. Measure the actual moving saddle instead.
	if delta>0.0:
		f.mount_velocity_y=(Vector2(targets.pose.torso_transform.origin).y-Vector2(rider.previous_targets.pose.torso_transform.origin).y)/delta
	rider.advance(f,targets,delta)
	_publish_pair123(index)

func take_body115(index: int) -> Dictionary:
	if index<0 or index>=bodies115.size() or bodies115[index]==null:return {}
	var rider=bodies115[index]
	if rider.detached and rider.in_stride134():
		rider.release_to_world134(physical_targets115(fighters[index]))
	return rider.take_body()

func _consume_seat_exits113() -> void:
	for index in range(fighters.size()):
		var f: Dictionary = fighters[index]
		if not bool(f.get("seat_exit_pending",false)): continue
		f.seat_exit_pending=false
		var reason = str(f.get("seat_exit_reason","seat"))
		var direction = int(signf(float(f.get("seat_velocity",-1.0))))*int(f.direction)
		if direction==0: direction=-int(f.direction)
		var physical=bodies115[index] if bool(f.get("physics115",false)) else null
		var last_hit:Dictionary=physical.last_hit if physical!=null and reason=="impact" else {}
		events.append({"type":"unseat","zone":last_hit.get("zone","seat"),"attacker":last_hit.get("attacker",-1),"defender":index,"position":rider_origin(f),"speed":f.speed,
			"rear_load153":last_hit.get("rear_load153",0.0),"guard_loss153":last_hit.get("guard_loss153",0.0),
			"damage":0.0,"impulse":last_hit.get("impulse",0.0),"points":0,"broke":false,"attaint":false,"ko":true,"dead":f.dead,"unseated":true,
			"ko_reason":reason,"defender_speed":f.speed,"attacker_speed":0.0,"direction":direction,"balance_left":f.balance,
			"unconscious":f.unconscious,"shield_broke":last_hit.get("shield_broke",false),"source":last_hit.get("source","contact"),
			"defender_hp_after":float(f.hp),"seat_support":float(f.seat_support),"unsteady":float(f.get("unsteady",0.0))})
		if not result.is_empty(): result["player_unseated" if index==0 else "enemy_unseated"]=true
	if not result.is_empty() and str(result.get("reason",""))=="terminal":
		# The same committed exchange can remove the second rider's physical
		# support a few steps later. Do not award the first fall's provisional
		# winner when both bodies have now been incapacitated.
		var out_a=bool(fighters[0].ko) or bool(fighters[0].dead)
		var out_b=bool(fighters[1].ko) or bool(fighters[1].dead)
		result.winner=(1 if out_a else 0) if out_a!=out_b else -1

func _finish(reason: String) -> void:
	phase = "ended"
	var out_a = bool(fighters[0].ko) or bool(fighters[0].dead)
	var out_b = bool(fighters[1].ko) or bool(fighters[1].dead)
	var winner = -1
	if reason == "terminal":
		if out_a != out_b:
			winner = 1 if out_a else 0
	else:
		var score_a = int(fighters[0].get("score",0))
		var score_b = int(fighters[1].get("score",0))
		if mode=="arena" and score_a!=score_b:
			# Tournament: the score sheet decides; health only breaks a tie.
			winner = 0 if score_a>score_b else 1
			reason = "score"
		else:
			var difference = float(fighters[0].hp) - float(fighters[1].hp)
			if absf(difference) > 0.01:
				winner = 0 if difference > 0.0 else 1
	result = {"pace155":pace155.tracks.duplicate(true),"winner": winner, "reason": reason, "passes": pass_number, "pass_limit167": max_passes167, "mode": mode,
		"player_hp": fighters[0].hp, "enemy_hp": fighters[1].hp, "player_dead": fighters[0].dead, "enemy_dead": fighters[1].dead,
		"player_unseated":fighters[0].get("unseated",false),"enemy_unseated":fighters[1].get("unseated",false),
		"player_unconscious":fighters[0].get("unconscious",false),"enemy_unconscious":fighters[1].get("unconscious",false),
		"player_score": int(fighters[0].get("score",0)), "enemy_score": int(fighters[1].get("score",0))}
	events.append({"type": "end", "result": result.duplicate(true)})

func drain_events() -> Array:
	var pending = events
	events = []
	return pending
