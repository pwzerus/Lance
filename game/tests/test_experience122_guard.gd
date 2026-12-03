extends SceneTree
## Guard limits must not depend on the guard at which the shared body was
## constructed. Controlled real Model stepping, no combat or win-rate claim.
const Model = preload("res://scripts/core/joust_match.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const DT = 1.0/120.0
var path = ""
var initials: Array = [0.0,.5,1.0]
var facings: Array = [1,-1]
var paces: Array = ["stationary","gallop"]
var stage_seconds = 2.5
var solver_path = ""
var solver_script: Script
var failures: Array[String] = []
var report: Dictionary = {}

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	if not value and message not in failures: failures.append(message)

func write_report() -> void:
	var file = FileAccess.open(path,FileAccess.WRITE)
	if file!=null: file.store_string(JSON.stringify(report,"\t")); file.close()

func step_guard(model: JoustMatch, index: int, guard: float, gallop: bool) -> void:
	model.set_controls(index,-.08,0.0,gallop,DT,guard)
	model.set_controls(1-index,-.68,0.0,false,DT,.5)
	model.step(DT)
	for event in model.drain_events():
		check(event.get("type","")!="hit","Separated guard probe received a combat hit")

func observation(model: JoustMatch, index: int) -> Dictionary:
	var f: Dictionary = model.fighters[index]
	var rider = model.bodies115[index]
	var body = rider.body
	var desired = Model.physical_targets115(f)
	var wanted: Transform2D = Model.Rig115.shield_pose_transform(desired.pose,f)
	var frame: Transform2D = Model.shield_transform(f)
	var desired_angle = atan2(wanted.x.y,wanted.x.x*int(f.direction))
	var actual_angle = Model.shield_angle(f)
	var arm_turn = wrapf((body.p[body.HAND_L]-body.p[body.ELBOW_L]).angle()-float(body.extensions.shield.angle0),-PI,PI)
	var relative = wrapf(body.shield_theta115-arm_turn,-PI,PI)
	var target: float = body.targets.get("shield_relative",0.0)
	var rest_reference: float = body.shield_rest_reference122
	var joint_diagnostics: Dictionary = {}
	for joint in body.joints:
		if str(joint.name) not in ["left_upper","left_elbow","near_hip","near_knee","far_hip","far_knee"]: continue
		joint_diagnostics[joint.name]={"actual":body.flex(joint.name),"requested":body.targets.get(joint.name,0.0),
			"limited_target":body.target_flex(joint) if body.targets.has(joint.name) else null,"lo":joint.lo,"hi":joint.hi,
			"tone":body.targets.get(str(joint.name)+"_tone",1.0),"captured":joint.captured}
	var outline = PackedVector2Array()
	for point in Model.Shield.polygon(str(f.stats.get("shield_shape","kite")),float(f.stats.get("shield_scale",1.0))): outline.append(frame*point)
	var coverage: Dictionary = {}
	for zone in ["head","body","flank"]:
		var center = Model.head_position(f) if zone=="head" else Model.body_position(f) if zone=="body" else Model.flank_position(f)
		coverage[zone]=Model.Shield.segment_fraction(center+Vector2(160*int(f.direction),0),center,outline)>=0.0
	return {"time":model.time_elapsed,"phase":model.phase,"guard":f.guard,"speed":f.speed,
		"desired_face_angle":desired_angle,"actual_face_angle":actual_angle,
		"face_error":absf(wrapf(actual_angle-desired_angle,-PI,PI)),
		"position_error":frame.origin.distance_to(wanted.origin),"coverage":coverage,
		"desired_relative":target,"actual_relative":relative,"legacy_clamped_target":clampf(target,-1.95,1.95),
		"rest_reference":rest_reference,"desired_anatomical_relative":wrapf(target-rest_reference,-PI,PI),
		"actual_anatomical_relative":wrapf(relative-rest_reference,-PI,PI),
		"captured_forearm_angle":body.extensions.shield.angle0,"actual_forearm_turn":arm_turn,
		"desired_forearm_angle":(Vector2(desired.pose.left.hand)-Vector2(desired.pose.left.elbow)).angle(),
		"captured_projection":rider.captured.pose.left.projection,"desired_projection":desired.pose.left.projection,
		"captured_upper_length":body.bones[0][2],"captured_lower_length":body.bones[1][2],
		"arm":f.get("arm",100.0),"stamina":f.stamina,"fidget":f.get("fidget",0.0),
		"unsteady":f.get("unsteady",0.0),"guard_rate":f.get("guard_rate",0.0),
		"seat_strain":f.get("seat_strain",0.0),"muscle_tone":body.tone,"left_joints":joint_diagnostics,
		"body_theta":body.theta,"body_down":body.down_axis(),"pelvis_theta":body.pelvis_theta,"pelvis_down":body.hip_down_axis(),
		"spine_actual":body.spine_flex(),"spine_target":body.targets.get("spine",0.0),"spine_tone":body.targets.get("spine_tone",1.0),
		"body_position":body.x,"pelvis_position":body.pelvis_x,"body_velocity":body.v,"pelvis_velocity":body.pelvis_v,
		"body_omega":body.omega,"pelvis_omega":body.pelvis_omega,
		"desired_torso_origin":Transform2D(desired.pose.torso_transform).origin,"desired_torso_down":Transform2D(desired.pose.torso_transform).y,
		"captured_torso_down":Transform2D(rider.captured.pose.torso_transform).y,
		"physical_support_contacts":body.support_contacts115.duplicate(true),"saddle":rider.last_support.get("saddle",Vector2.ZERO),
		"brace_torque":rider.last_support.get("brace_torque",0.0),"pelvis_target":rider.last_support.get("pelvis_angle",0.0),
		"actual_shoulder":body.anchor("shoulder_l"),"actual_elbow":body.p[body.ELBOW_L],"actual_hand":body.p[body.HAND_L],
		"desired_shoulder":desired.pose.left.shoulder,"desired_elbow":desired.pose.left.elbow,"desired_hand":desired.pose.left.hand,
		"support":f.get("seat_support",1.0),"unseated":f.get("unseated",false),
		"shield_frame_x":frame.x,"shield_frame_y":frame.y,"shield_center":frame.origin}

func simulate(stats: Dictionary, initial: float, facing: int, pace: String) -> Dictionary:
	var index = 0 if facing==1 else 1
	var model = Model.new("arena",stats,stats,122141)
	# Prevent contact/end-of-pass while testing guard sequences. The opponent
	# remains a production body, but far outside this <=15s probe's travel.
	model.fighters[1-index].x=60000.0 if index==0 else -60000.0
	model._cache_pose(model.fighters[1-index])
	var f: Dictionary = model.fighters[index]
	f.guard=initial; f.guard_target=initial
	# Stationary is an explicitly held ready phase; gallop uses the ordinary
	# 2.6s countdown followed by natural throttle acceleration. No forced speed.
	if pace=="stationary": model.phase_time=100.0
	model._ensure_body115(index)
	if solver_script!=null:
		model.bodies115[index].body=load("res://tests/test_solver_pair115.gd").clone_body115(model.bodies115[index].body,solver_script)
	var old_data: Dictionary = model.bodies115[index].captured.data.duplicate(true)
	old_data.erase("shield_rest_reference122")
	var legacy = Model.Mounted115.Body.new(); legacy.build(old_data)
	check(legacy.shield_rest_reference122==0.0,"Legacy capture acquired a new shield-rest reference")
	var initial_state = observation(model,index)
	for tick in range(600): step_guard(model,index,initial,pace=="gallop")
	var stages: Array = []
	for target in [0.0,.5,1.0,0.0]:
		var samples: Array = []
		var maximum_step = 0.0
		var prior_angle: float = Model.shield_angle(f)
		var tail_error = 0.0
		for tick in range(ceili(stage_seconds/DT)):
			step_guard(model,index,target,pace=="gallop")
			var angle: float = Model.shield_angle(f)
			maximum_step=maxf(maximum_step,absf(wrapf(angle-prior_angle,-PI,PI)))
			prior_angle=angle
			if tick%12==0 or tick==ceili(stage_seconds/DT)-1:
				var sample = observation(model,index); samples.append(sample)
				if tick>=ceili((stage_seconds-.30)/DT): tail_error=maxf(tail_error,float(sample.face_error))
			if model.phase=="ended": break
		var last = observation(model,index)
		var label = str([initial,facing,pace,target,stages.size()])
		check(not bool(last.unseated),"Ordinary guard sequence ejected rider: "+label)
		check(model.phase!="ended","Separated guard sequence ended before completion: "+label)
		check(maximum_step<=.15,"Shield snapped during finite guard transition: "+label)
		# Preserve the previous guard115 bound while exposing the much larger
		# startup-dependent error. Raw angles permit a stricter later review.
		check(tail_error<=deg_to_rad(40.0),"Legal guard cannot maintain protective face after settling: "+label)
		check(absf(float(last.guard)-target)<.03,"Guard input did not reach requested level: "+label)
		if target==1.0: check(bool(last.coverage.head),"High guard leaves current head line uncovered: "+label)
		stages.append({"target":target,"maximum_angle_step":maximum_step,"tail_maximum_face_error":tail_error,"final":last,"samples":samples})
		if model.phase=="ended": break
	return {"initial_guard":initial,"facing":facing,"pace":pace,"initial":initial_state,"stages":stages,
		"scope":"No injected contact; original shared body initialized at this explicit guard, then production finite controls/physics. Stationary holds ready; gallop accelerates naturally. Opponent is separated to isolate guard constraints."}

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="): path=argument.trim_prefix("--report=")
		if argument.begins_with("--initials="):
			initials=[]
			for value in argument.trim_prefix("--initials=").split(","): initials.append(clampf(float(value),0.0,1.0))
		if argument.begins_with("--facings="):
			facings=[]
			for value in argument.trim_prefix("--facings=").split(","): facings.append(1 if int(value)>=0 else -1)
		if argument.begins_with("--paces="):
			paces=[]
			for value in argument.trim_prefix("--paces=").split(","): paces.append(value)
		if argument.begins_with("--stage-seconds="): stage_seconds=clampf(float(argument.trim_prefix("--stage-seconds=")),1.5,4.0)
		if argument.begins_with("--solver="): solver_path=argument.trim_prefix("--solver=")
	var state = root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "qa_" in state.save_path:
		quit(2); return
	if initials.is_empty() or facings.is_empty() or paces.is_empty(): quit(2); return
	if not solver_path.is_empty():
		if not FileAccess.file_exists(solver_path): quit(2); return
		solver_script=load(solver_path)
		if solver_script==null: quit(2); return
	for pace in paces:
		if pace not in ["stationary","gallop"]: quit(2); return
	var equipment: Dictionary = state.default_profile().equipped.duplicate(true)
	equipment.merge({"armor":"de_armor_0","helmet":"de_helmet_0","horse":"horse_bay","lance":"lance_ash","shield":"shield_basic"},true)
	equipment.erase("caparison")
	var stats = Catalogue.stats(state.items,equipment)
	report={"equipment":equipment,"initials":initials,"facings":facings,"paces":paces,"stage_seconds":stage_seconds,"solver":solver_path if not solver_path.is_empty() else "production",
		"rows":[],"failures":failures,"complete":false,"scope":"Body-initialization guard-range regression. Actual Model finite controls/shared-body physics; no natural combat, rendering, user input or balance conclusion."}
	write_report()
	for initial in initials:
		for facing in facings:
			for pace in paces:
				var row = simulate(stats,float(initial),int(facing),str(pace))
				report.rows.append(row); write_report()
				print("GUARD122 initial=",initial," facing=",facing," pace=",pace," failures=",failures.size())
				await process_frame
	report.complete=true; report.passed=failures.is_empty(); write_report()
	quit(0 if failures.is_empty() else 1)
