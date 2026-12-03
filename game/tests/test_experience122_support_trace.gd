extends "res://tests/test_experience122_counter_guard.gd"
## Bounded observer only. Keep the inherited factory, controller and simulation.
## No extra body initialization, support solve, muscle setter or RNG draw.
const SUPPORT_LIMIT122 = 1400
const SUPPORT_ROWS122 = 4
const SUPPORT_STATE122 = ["x","direction","lane_y","aim","guard","lean","aim_rate","guard_rate","lean_velocity","arm","seat_strain","unsteady","fidget","injury","speed","stamina","gait_phase","motion_drive","seat_support","seat_offset","seat_velocity","mount_velocity_y","hp","shield","aim_velocity","sway","sway_velocity","balance"]
const SUPPORT_FLAGS122 = ["boost","gait_moving","acted","broken","ko","dead","unconscious","unseated"]
var support_stream122: FileAccess
var support_file122 = ""
var support_frames_written122 = 0
var support_write_failed122 = false
var support_row_meta122: Dictionary = {}
var support_tick122 = 0
var support_row122 = 0
var support_hit122 = false
var support_truncated122 = false
var support_hit_time122 = -1.0
var support_joint_names122: Array = []

func run() -> void:
	var supplied_report = ""
	var report_arguments = 0
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			report_arguments+=1; supplied_report=argument.trim_prefix("--report=")
	check(report_arguments==1 and not supplied_report.is_empty(),"Support observer requires one report path")
	if not supplied_report.is_empty():
		for index in range(1,SUPPORT_ROWS122+1):
			check(not FileAccess.file_exists(support_filename122(supplied_report,index)),"Preserve existing support sidecar")
	if not failures.is_empty():print(failures);quit(2);return
	await super.run()
	# Parsing/manifest failure may return before any row. A normally completed
	# row closes its own stream before the parent's periodic report checkpoint.
	if support_stream122!=null:
		support_stream122.flush(); support_stream122.close(); support_stream122=null

func support_filename122(report: String, index: int) -> String:
	return report.get_basename()+"-support-row-%02d.jsonl" % index

func plan122() -> Dictionary:
	var plan = super.plan122()
	check(int(plan.planned_trials)<=SUPPORT_ROWS122,"Support observer plan exceeds four rows")
	return plan

func simulate(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	support_row122+=1
	support_frames_written122=0; support_write_failed122=false; support_tick122=0; support_hit122=false
	support_truncated122=false; support_hit_time122=-1.0; support_joint_names122=[]
	check(support_row122<=SUPPORT_ROWS122,"Support observer allows at most four rows; use one seed and one configuration")
	support_file122=support_filename122(report_path,support_row122)
	support_row_meta122={"row":support_row122,"seed":seed_value,"side":side,"phase_swapped":swapped,
		"configuration":active_fixture,"policy":policy,"target":target}
	if support_row122<=SUPPORT_ROWS122 and not FileAccess.file_exists(support_file122):
		support_stream122=FileAccess.open(support_file122,FileAccess.WRITE)
	else:support_stream122=null
	check(support_stream122!=null,"Cannot create unique support row sidecar")
	var row = super.simulate(stats,seed_value,side,swapped,policy,target)
	var byte_count = 0
	if support_stream122!=null:
		support_stream122.flush()
		if support_stream122.get_error()!=OK:support_write_failed122=true
		byte_count=support_stream122.get_position()
		support_stream122.close(); support_stream122=null
	row.support_trace122={"file":support_file122,"format":"compact_jsonl_per_row_v2","frames":support_frames_written122,
		"first_line":1 if support_frames_written122>0 else 0,"last_line":support_frames_written122,
		"bytes":byte_count,"sha256":FileAccess.get_sha256(support_file122) if FileAccess.file_exists(support_file122) else "",
		"identity":support_row_meta122.duplicate(),"joint_names":support_joint_names122,"write_failed":support_write_failed122,
		"first_hit_observed":support_hit122,"first_hit_time":support_hit_time122,
		"truncated":support_truncated122,"post_step_limit":SUPPORT_LIMIT122,
		"post_steps_recorded":maxi(0,support_frames_written122-1)}
	check(not support_write_failed122 and byte_count>0,"Support sidecar write failed")
	check(not support_truncated122,"Support observer reached its bound before the first contact")
	check(support_hit122,"Support observer did not see a natural first hit")
	return row

func store_support_frame122(frame: Dictionary) -> void:
	if support_stream122==null or support_write_failed122:return
	frame.identity=support_row_meta122
	frame.line=support_frames_written122+1
	# Serialize and release one compact frame. Never retain a complete row's
	# trace or format all support frames inside the pretty parent report.
	support_stream122.store_line(JSON.stringify(frame))
	if support_stream122.get_error()!=OK:
		support_write_failed122=true; return
	support_frames_written122+=1
	if support_frames_written122%120==0:
		support_stream122.flush()
		if support_stream122.get_error()!=OK:support_write_failed122=true

func new_match122(stats: Dictionary, seed_value: int) -> JoustMatch:
	var model = super.new_match122(stats,seed_value)
	if support_row122<=SUPPORT_ROWS122:
		# The model has not taken its first step. Bodies may not exist yet;
		# deliberately do not create them just to make a fuller initial record.
		store_support_frame122(support_frame122(model,0.0,[],"model_created"))
	return model

func collect_events(model: JoustMatch, side: int, elapsed: float, events: Array, first_contacts: Dictionary) -> void:
	var before = events.size()
	super.collect_events(model,side,elapsed,events,first_contacts)
	support_tick122+=1
	if support_row122>SUPPORT_ROWS122 or support_hit122:return
	var hits: Array = []
	for index in range(before,events.size()):
		if events[index].get("type","")=="hit":hits.append(index)
	if support_tick122<=SUPPORT_LIMIT122:
		store_support_frame122(support_frame122(model,elapsed,hits,"post_step"))
	else:support_truncated122=true
	if not hits.is_empty():
		support_hit122=true; support_hit_time122=elapsed

func support_frame122(model: JoustMatch, elapsed: float, hits: Array, moment: String) -> Dictionary:
	var bodies: Array = []
	for index in range(2):bodies.append(support_fighter122(model,index))
	return {"tick":support_tick122,"time":elapsed,"model_time":model.time_elapsed,
		"phase":model.phase,"moment":moment,"hit_event_indices":hits,"fighters":bodies}

func vector_pair122(value: Vector2) -> Array:
	return [value.x,value.y]

func support_fighter122(model: JoustMatch, index: int) -> Dictionary:
	var fighter: Dictionary = model.fighters[index]
	var values: Array = []; var flags: Array = []
	for key in SUPPORT_STATE122:values.append(float(fighter.get(key,0.0)))
	for key in SUPPORT_FLAGS122:flags.append(bool(fighter.get(key,false)))
	var record = {"index":index,"state":values,"flags":flags,"body_initialized":false}
	var mounted = model.bodies115[index]
	if mounted==null or mounted.body==null:return record
	var body = mounted.body
	record.body_initialized=true
	record.body={"age":body.age,"theta":body.theta,"omega":body.omega,
		"pelvis_theta":body.pelvis_theta,"pelvis_omega":body.pelvis_omega,
		"torso":vector_pair122(body.x),"torso_velocity":vector_pair122(body.v),
		"pelvis":vector_pair122(body.pelvis_x),"pelvis_velocity":vector_pair122(body.pelvis_v),
		"down0":vector_pair122(body.down0),"pelvis_down0":vector_pair122(body.pelvis_down0),
		"down":vector_pair122(body.down_axis()),"hip_down":vector_pair122(body.hip_down_axis()),
		"spine_flex":body.spine_flex(),"neck_angle":body.neck_angle(),
		"tone":body.tone,"conscious":body.conscious,"shield_theta":body.shield_theta115,
		"shield_omega":body.shield_omega115,"points":[],"point_velocities":[]}
	for point in body.p:record.body.points.append(vector_pair122(point))
	for velocity in body.vel:record.body.point_velocities.append(vector_pair122(velocity))
	var joints: Array = []; var names: Array = []
	for joint in body.fast_joints115:
		names.append(joint.name)
		# Read-only flex() uses the same registered joint geometry. target115
		# is the actual cached clamp used by the last completed Body.step.
		joints.append([bool(joint.active_target115),float(body.targets.get(joint.name,0.0)),
			float(joint.target115),float(joint.strength115),float(body.flex(joint.name)),
			float(joint.lo),float(joint.hi),float(joint.active_torque116)])
	if support_joint_names122.is_empty():support_joint_names122=names
	else:check(names==support_joint_names122,"Joint order changed within support trace")
	record.joints=joints
	record.spine={"requested":float(body.targets.get("spine",0.0)),
		"clamped_target":clampf(float(body.targets.get("spine",0.0)),body.spine_range.x,body.spine_range.y),
		"active":body.tone>0.0 and body.targets.has("spine"),
		"tone":float(body.targets.get("spine_tone",1.0))*float(body.tone),
		"torque_budget":float(body.motor_torque115.get("spine",0.0))}
	record.mounted={"age":mounted.age,"impact_age":mounted.impact_age,
		"detached":mounted.detached,"unsupported_time":mounted.unsupported_time,
		"accumulator":mounted.accumulator,"shaft_aim":mounted.shaft_aim,
		"wrist_compensation":mounted.wrist_compensation120,"pending_count":mounted.pending.size(),
		"support_contacts_in_tick":body.support_contacts115.keys()}
	var targets: Dictionary = mounted.simulated_targets
	if not targets.is_empty():
		var frame: Transform2D = targets.pose.torso_transform
		record.desired={"torso_origin":vector_pair122(frame.origin),"torso_down":vector_pair122(frame.y),
			"lean":float(targets.get("lean",0.0)),"guard":float(targets.get("guard",0.0)),
			"aim":float(targets.get("aim",0.0)),"gait_pitch":float(targets.get("gait_pitch",0.0)),
			"arms":[],"legs":[]}
		for side in ["left","right"]:
			var arm: Dictionary=targets.pose[side]
			record.desired.arms.append([vector_pair122(arm.shoulder),vector_pair122(arm.elbow),vector_pair122(arm.hand)])
		for side in ["near","far"]:
			var leg: Dictionary=targets.legs[side]
			record.desired.legs.append([vector_pair122(leg.hip),vector_pair122(leg.knee),vector_pair122(leg.ankle),vector_pair122(leg.stirrup)])
	var support: Dictionary = mounted.last_support
	if not support.is_empty():
		var saddle: Vector2 = support.saddle
		var pelvis_angle = float(support.get("pelvis_angle",0.0))
		var hip_axis: Vector2 = body.hip_down_axis()
		record.support={"saddle":vector_pair122(saddle),"saddle_previous":vector_pair122(support.saddle_previous),
			"pelvis_minus_saddle":vector_pair122(body.pelvis_x-saddle),
			"pelvis_angle_target":pelvis_angle,"pelvis_axis_error":wrapf(hip_axis.angle()-PI*.5-pelvis_angle,-PI,PI),
			"brace_torque_budget":float(support.get("brace_torque",0.0)),
			"upright":hip_axis.dot(Vector2.DOWN)>.25,"width":float(support.width),
			"seat_points_post_step":[],"feet_post_step":[]}
		for local in support.seat_points:
			var point: Vector2 = body.pelvis_x+Vector2(local).rotated(float(body.pelvis_theta))
			var dx = point.x-saddle.x
			var depth = (point.y-saddle.y+.024*(dx*dx-121.0))/sqrt(1.0+pow(.048*dx,2))
			record.support.seat_points_post_step.append([vector_pair122(point),dx,depth,absf(dx)<=float(support.width),depth>0.0 and depth<=22.0])
		for side in ["near","far"]:
			var ankle: Vector2 = body.p[body.ANKLE_N if side=="near" else body.ANKLE_F]
			var knee: Vector2 = body.p[body.KNEE_N if side=="near" else body.KNEE_F]
			var iron: Vector2 = support.feet[side]
			record.support.feet_post_step.append([vector_pair122(iron),ankle.x-iron.x,ankle.y-iron.y,(ankle-knee).normalized().y])
	return record

func write_report(report: Dictionary) -> bool:
	report.support_observer122={"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_support_trace.gd"),
		"mounted_sha256":FileAccess.get_sha256("res://scripts/core/mounted_body115.gd"),
		"body_sha256":FileAccess.get_sha256("res://scripts/visual/rider_body114.gd"),
		"state_columns":SUPPORT_STATE122,"flag_columns":SUPPORT_FLAGS122,
		"joint_columns":["active","requested","clamped_target","strength","actual_flex","lo","hi","torque_budget"],
		"point_order":["elbow_l","hand_l","elbow_r","hand_r","knee_near","ankle_near","knee_far","ankle_far","head"],
		"arms_order":["left","right"],"arm_point_order":["shoulder","elbow","hand"],
		"legs_order":["near","far"],"leg_point_order":["hip","knee","ankle","stirrup"],
		"seat_point_columns":["world_point","dx","signed_depth","inside_width","depth_in_contact_range"],
		"foot_columns":["iron","ankle_dx","ankle_depth","shin_down_y"],
		"rows_limit":SUPPORT_ROWS122,"post_step_limit":SUPPORT_LIMIT122,
		"storage":"One unique compact JSONL file per simulated row, each frame written immediately and flushed every120lines. Row stream is flushed/closed/hashed before the parent report checkpoint. Final report contains descriptors, not full support frames. Existing sidecars are never overwritten; partial failed-run files remain evidence.",
		"scope":"Read-only observer from model creation and every completed original 120Hz step through the first natural hit. No body initialization, muscle setters, force application, extra controls or RNG. Parent simulation and close trace stay unchanged. Model-created bodies may not exist yet; the first body sample is explicitly post-step, not a fabricated capture-time pose.",
		"support_limit":"support_contacts_in_tick accumulates contacts across all solver substeps/sweeps in the last tick. Post-step seat depths and axis errors are pure geometric observations, NOT the penetration or applied torque at an earlier solve. brace_torque_budget is the configured finite cap; actual per-sweep torque is not stored by production. No claim of measured work or energy conservation."}
	return super.write_report(report)
