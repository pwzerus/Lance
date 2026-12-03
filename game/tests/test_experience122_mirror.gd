extends "res://tests/test_strategy122.gd"
## Read-only tracing of the unchanged formal controller and production model.
## Facing-local differences are observations, not symmetry/fairness assertions.
const TRACE_ROWS122 = 2400
const TRACE_BYTES122 = 24 * 1024 * 1024
const POST_CONTACT122 = .25
const CANDIDATE_MANIFEST122 = "E:/GALUMU/docs/development/logs/experience122-mirror-candidates/manifest.json"
var candidate_manifest122 = CANDIDATE_MANIFEST122
var solver_path122 = ""
var solver_script122: Script
var solver_label122 = "A_production"
var solver_checks122: Dictionary = {}
var trace_file122: FileAccess
var trace_path122 = ""
var trace_count122 = 0
var trace_bytes122 = 0
var trace_dropped122 = 0
var first_contact122 = -1.0
var first_differences122: Dictionary = {}
var command_states122: Array = [{},{}]

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--solver="):solver_path122=argument.trim_prefix("--solver=")
		if argument.begins_with("--input="):candidate_manifest122=argument.trim_prefix("--input=")
	if not solver_path122.is_empty():
		solver_checks122=verify_candidates122()
		if not failures.is_empty():print(failures);quit(2);return
		solver_script122=load(solver_path122) as Script
		if solver_script122==null:print("Could not load candidate Model");quit(2);return
	# The default seed is an actual same-policy single-winner formal case.
	strategies=["sustained"]
	reference="sustained"
	selected_target="shield"
	selected_kit="balanced"
	first_seed=122000
	cases=1
	first_pass_screen=true
	phase_pairs="both"
	await super.run()

func function_source122(path: String, name: String) -> String:
	var text=FileAccess.get_file_as_string(path).replace("\r\n","\n")
	var start=text.find("\nfunc "+name+"(")
	if start<0:return ""
	start+=1
	var finish=text.find("\nfunc ",start+1)
	return text.substr(start,finish-start if finish>=0 else -1).strip_edges()

func verify_candidates122() -> Dictionary:
	check(candidate_manifest122==candidate_manifest122.simplify_path() and candidate_manifest122.begins_with("E:/GALUMU/docs/development/logs/experience122-"),"Candidate manifest outside task scope")
	if not failures.is_empty():return {}
	var manifest: Variant=JSON.parse_string(FileAccess.get_file_as_string(candidate_manifest122))
	check(manifest is Dictionary,"Candidate manifest is missing/invalid")
	if not manifest is Dictionary:return {}
	var checks={"manifest_path":candidate_manifest122,"manifest_sha256":FileAccess.get_sha256(candidate_manifest122),"source_sha256":{},"candidate_files":{},"factory_body_equal":false}
	for path in manifest.sources:
		var actual=FileAccess.get_sha256("E:/GALUMU/"+str(path)).to_lower()
		checks.source_sha256[path]=actual
		check(actual==str(manifest.sources[path]).to_lower(),"Candidate baseline changed: "+str(path))
	var chosen: Dictionary={}
	for label in manifest.candidates:
		var candidate: Dictionary=manifest.candidates[label]
		if str(candidate.model_path)==solver_path122:chosen=candidate;solver_label122=str(label)
		for key in candidate.files:
			var item: Dictionary=candidate.files[key]
			check(str(item.path)==str(item.path).simplify_path() and str(item.path).begins_with("E:/GALUMU/docs/development/logs/experience122-"),"Candidate dependency outside task scope")
			var actual=FileAccess.get_sha256(str(item.path)).to_lower()
			checks.candidate_files[item.path]=actual
			check(actual==str(item.sha256).to_lower(),"Candidate file changed: "+str(item.path))
	check(not chosen.is_empty() and checks.candidate_files.has(solver_path122),"Solver is not a registered candidate")
	var expected=function_source122("res://tests/test_strategy122.gd","simulate")
	expected=expected.replace("func simulate(","func simulate_factory122(")
	expected=expected.replace("var model = Model.new(mode,stats,stats,seed_value)","var model = new_match122(stats,seed_value)")
	checks.factory_body_equal=not expected.is_empty() and expected==function_source122("res://tests/test_experience122_mirror.gd","simulate_factory122")
	check(bool(checks.factory_body_equal),"Candidate simulation differs beyond its Model factory")
	checks.chosen=chosen
	return checks

func new_match122(stats: Dictionary, seed_value: int) -> JoustMatch:
	return solver_script122.new(mode,stats,stats,seed_value)

func write_report(report: Dictionary) -> bool:
	report.mirror_probe122={"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_mirror.gd"),
		"base_driver_sha256":FileAccess.get_sha256("res://tests/test_strategy122.gd"),
		"solver":solver_label122,"solver_path":solver_path122,"solver_checks":solver_checks122,
		"scope":"A uses the unchanged production Model. Explicit B/C/D log-only causal ablations use a text-checked simulation with only the factory replaced. Delayed controls, 120Hz stepping, natural contacts and outcomes are unchanged. Both gait assignments and all ablations are diagnostic, not additions to the formal matrix.",
		"not_a_fairness_assertion":"Changing trial side only relabels the same world for identical policies. Candidate shoulder/rest geometry is registered consistently at creation and at each target update; it is not a teleport of an existing body. No mass, force, control, RNG, damage or joint-limit formula is changed. Derived initial flex/lo/hi may change with geometry and are recorded.",
		"trace_scope":"One initial pre-control state, then every natural post-step state through first contact plus 0.25 simulation seconds. The complete first-pass result and terminal body events remain in the inherited row. No per-tick data are accumulated in memory.",
		"limits":{"rows_per_trial":TRACE_ROWS122,"bytes_per_trial":TRACE_BYTES122,"post_contact_seconds":POST_CONTACT122},
		"performance":"Trace writing adds CPU/IO overhead. Wall time is not a game performance benchmark."}
	return super.write_report(report)

func simulate(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	trace_count122=0;trace_bytes122=0;trace_dropped122=0;first_contact122=-1.0
	first_differences122={};command_states122=[{},{}]
	trace_path122=report_path.get_base_dir().path_join("mirror122_%d_side%d_phase%d_%s_%s.ndjson" % [seed_value,side,int(swapped),policy,target])
	check(not FileAccess.file_exists(trace_path122),"Mirror trace already exists: "+trace_path122)
	trace_file122=null if FileAccess.file_exists(trace_path122) else FileAccess.open(trace_path122,FileAccess.WRITE)
	check(trace_file122!=null,"Could not create new mirror trace: "+trace_path122)
	var row: Dictionary=simulate_factory122(stats,seed_value,side,swapped,policy,target) if solver_script122!=null else super.simulate(stats,seed_value,side,swapped,policy,target)
	if trace_file122!=null:
		trace_file122.flush()
		check(trace_file122.get_error()==OK,"Mirror trace write failed")
		trace_file122.close();trace_file122=null
	check(trace_dropped122==0,"Mirror trace hit its bounded row/byte budget")
	row.mirror_trace122={"path":trace_path122,"sha256":FileAccess.get_sha256(trace_path122) if FileAccess.file_exists(trace_path122) else "",
		"solver":solver_label122,
		"rows":trace_count122,"bytes":trace_bytes122,"dropped_rows":trace_dropped122,"first_contact_seconds":first_contact122,
		"first_precontact_anchor_differences":first_differences122,
		"difference_scope":"Compare own-facing x and lane-subtracted y for body/head/hand/shield centres. Nonzero differences are expected from gait and projected anatomy and are not asserted to be bugs. Tip additionally records target-lane coordinates; own-lane tip y includes deliberate cross-lane depth.",
		"recording_complete":trace_dropped122==0 and trace_count122>0}
	return row

func observe(model: JoustMatch, index: int, controller: Dictionary) -> void:
	if index==0 and trace_count122==0:
		record122(model,model.time_elapsed,"initial_before_controls",[])
	super.observe(model,index,controller)

func update_controller(model: JoustMatch, index: int, controller: Dictionary, policy: String, target: String, error: float) -> void:
	var before_count=int(controller.count)
	var seen: Dictionary=controller.history[0].duplicate(true) if not controller.history.is_empty() else {}
	super.update_controller(model,index,controller,policy,target,error)
	var latest: Dictionary=controller.commands[-1].duplicate(true) if not controller.commands.is_empty() else {}
	var decision_observation: Dictionary=seen if int(controller.count)!=before_count else command_states122[index].get("observation_used_for_last_decision",{})
	command_states122[index]={"policy":policy,"target":target,"latest_command":latest,
		"observation_used_for_last_decision":decision_observation,
		"height":controller.height,"has_height":controller.has_height,"guard":controller.guard,
		"count":controller.count,"contact_hold":controller.contact_hold,"next_at":controller.next_at}

func collect_events(model: JoustMatch, side: int, elapsed: float, events: Array, first_contacts: Dictionary) -> void:
	var start=events.size()
	super.collect_events(model,side,elapsed,events,first_contacts)
	var emitted: Array=[]
	for index in range(start,events.size()):
		emitted.append(index)
		if first_contact122<0.0 and events[index].get("type","")=="hit":first_contact122=elapsed
	if first_contact122<0.0 or elapsed<=first_contact122+POST_CONTACT122+DT*.5:
		record122(model,elapsed,"post_step",emitted)

func json_value122(value: Variant) -> Variant:
	if value is Vector2:return [value.x,value.y]
	if value is Transform2D:return {"x":json_value122(value.x),"y":json_value122(value.y),"origin":json_value122(value.origin)}
	if value is Dictionary:
		var result: Dictionary={}
		for key in value:result[str(key)]=json_value122(value[key])
		return result
	if value is Array or value is PackedVector2Array:
		var result: Array=[]
		for item in value:result.append(json_value122(item))
		return result
	return value

func local122(point: Vector2, fighter: Dictionary) -> Vector2:
	return Vector2((point.x-float(fighter.x))*int(fighter.direction),point.y-float(fighter.get("lane_y",0.0)))

func fighter122(model: JoustMatch, index: int) -> Dictionary:
	var f: Dictionary=model.fighters[index]
	var pose: Dictionary=f.get("_body_pose115",{})
	var shield_frame: Transform2D=Model.shield_transform(f)
	var anchors={"body":Model.body_position(f),"head":Model.head_position(f),"flank":Model.flank_position(f),
		"hand":Model.hand_position(f),"tip":Model.tip_position(f),"shield":Model.shield_position(f),"shield_grip":Model.shield_grip(f)}
	var locals: Dictionary={}
	for key in anchors:locals[key]=local122(anchors[key],f)
	var result={"side":index,"direction":int(f.direction),"x":f.x,"lane_y":f.get("lane_y",0.0),
		"gait_phase":f.get("gait_phase",0.0),"speed":f.speed,"acceleration":f.get("acceleration",0.0),
		"mount_velocity_y":f.get("mount_velocity_y",0.0),"stamina":f.stamina,"arm":f.get("arm",100.0),
		"aim":f.aim,"guard":f.guard,"lean":f.lean,"boost":f.boost,"acted":f.acted,"broken":f.broken,
		"shield_remaining":f.shield,"hp":f.hp,"seat_support":f.get("seat_support",1.0),"seat_strain":f.get("seat_strain",0.0),
		"unseated":f.get("unseated",false),"anchors":anchors,"facing_local_anchors":locals,
		"tip_in_target_lane":Vector2((Vector2(anchors.tip).x-float(f.x))*int(f.direction),Vector2(anchors.tip).y-float(model.fighters[1-index].get("lane_y",0.0))),
		"shaft_aim":Model.lance_angle(f),"render_angle":Model.lance_render_angle(f),"render_length":Model.lance_render_length(f),
		"projection_aim":pose.get("lance_projection_aim122",f.aim),"depth_slope":-2.0*float(f.get("lane_y",0.0))/Model.lance_input_length122(f),
		"shield_angle":Model.shield_angle(f),"shield_transform":shield_frame,
		"shield_polygon":Model.Shield.world_polygon(anchors.shield,Model.shield_angle(f),int(f.direction),str(f.stats.get("shield_shape","kite")),float(f.stats.get("shield_scale",1.0))) if float(f.shield)>0.0 else PackedVector2Array(),
		"controller":command_states122[index].duplicate(true)}
	var mounted=model.bodies115[index]
	if mounted!=null and mounted.body!=null:
		var body=mounted.body
		var targets: Dictionary=mounted.simulated_targets
		var target_pose: Dictionary=targets.get("pose",{})
		var capture_pose: Dictionary=mounted.captured.get("pose",{})
		var limbs: Dictionary={}
		for side in ["left","right"]:
			var shoulder: Vector2=body.anchor("shoulder_l" if side=="left" else "shoulder_r")
			var elbow: Vector2=body.p[body.ELBOW_L if side=="left" else body.ELBOW_R]
			var hand: Vector2=body.p[body.HAND_L if side=="left" else body.HAND_R]
			var captured: Dictionary=capture_pose.get(side,{})
			limbs[side]={"actual":{"shoulder":shoulder,"elbow":elbow,"hand":hand},"target":target_pose.get(side,{}),
				"shoulder_hand_distance":shoulder.distance_to(hand),
				"captured_shoulder_hand_distance":Vector2(captured.get("shoulder",Vector2.ZERO)).distance_to(Vector2(captured.get("hand",Vector2.ZERO))),
				"captured_projection":captured.get("projection",1.0),
				"captured_upper_length":Vector2(captured.get("shoulder",Vector2.ZERO)).distance_to(Vector2(captured.get("elbow",Vector2.ZERO))),
				"captured_lower_length":Vector2(captured.get("elbow",Vector2.ZERO)).distance_to(Vector2(captured.get("hand",Vector2.ZERO))),
				"current_upper_length":shoulder.distance_to(elbow),"current_lower_length":elbow.distance_to(hand)}
		var registered_joints: Array=[]
		for joint in body.joints:
			registered_joints.append({"name":joint.name,"kind":joint.kind,"captured":joint.get("captured",0.0),
				"lo":joint.lo,"hi":joint.hi,"base_lo":joint.get("base_lo",joint.lo),"base_hi":joint.get("base_hi",joint.hi)})
		var compiled_joints: Array=[]
		for joint in body.fast_joints115:
			compiled_joints.append({"name":joint.name,"lo":joint.lo,"hi":joint.hi,"active":joint.active_target115,
				"target":joint.target115,"strength":joint.strength115,"maximum_rate":joint.maximum_rate})
		result.physical={"torso_theta":body.theta,"pelvis_theta":body.pelvis_theta,"pelvis":body.pelvis_x,
			"registered_joints":registered_joints,"compiled_joints":compiled_joints,
			"pelvis_velocity":body.pelvis_v,"body_down":body.down0.rotated(body.theta),"arms":limbs,
			"knees":[body.p[body.KNEE_N],body.p[body.KNEE_F]],"ankles":[body.p[body.ANKLE_N],body.p[body.ANKLE_F]],
			"target_legs":targets.get("legs",{}),"target_torso":target_pose.get("torso_transform",Transform2D.IDENTITY),
			"support_contacts":body.support_contacts115.duplicate(true),"support_targets":mounted.last_support.duplicate(true),
			"muscle_targets":body.targets.duplicate(true),"muscle_tone":body.tone,"conscious":body.conscious,
			"unsupported_time":mounted.unsupported_time,"impact_age":mounted.impact_age,"detached":mounted.detached,
			"wrist_compensation":mounted.wrist_compensation120,"lance_clearance":mounted.lance_clearance122,
			"shield_theta":body.shield_theta115,"shield_rest_reference":body.shield_rest_reference122,
			"pending":mounted.pending.duplicate(true),"last_hit_zone":mounted.last_hit.get("zone","")}
	return result

func record122(model: JoustMatch, elapsed: float, stage: String, emitted: Array) -> void:
	if trace_file122==null:return
	if trace_count122>=TRACE_ROWS122:
		trace_dropped122+=1;return
	var fighters: Array=[fighter122(model,0),fighter122(model,1)]
	var differences: Dictionary={}
	for key in ["body","head","hand","shield","shield_grip"]:
		var difference: Vector2=Vector2(fighters[1].facing_local_anchors[key])-Vector2(fighters[0].facing_local_anchors[key])
		differences[key]=difference
		if first_contact122<0.0 and difference.length()>.01 and not first_differences122.has(key):
			first_differences122[key]={"time":elapsed,"stage":stage,"side1_minus_side0_local":difference,
				"phases":[fighters[0].gait_phase,fighters[1].gait_phase],"guard":[fighters[0].guard,fighters[1].guard]}
	var row={"sequence":trace_count122,"time":elapsed,"model_time":model.time_elapsed,"phase":model.phase,
		"pass":model.pass_number,"stage":stage,"event_indices":emitted,"fighters":fighters,
		"side1_minus_side0_local":differences,"first_contact_seconds":first_contact122}
	var line=JSON.stringify(json_value122(row))+"\n"
	var size=line.to_utf8_buffer().size()
	if trace_bytes122+size>TRACE_BYTES122:
		trace_dropped122+=1;return
	trace_file122.store_string(line);trace_count122+=1;trace_bytes122+=size
	if trace_count122%120==0:trace_file122.flush()

func simulate_factory122(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	var wall_started = Time.get_ticks_usec()
	var model = new_match122(stats,seed_value)
	var controls = [new_controller(),new_controller()]
	var events: Array = []; var first_contacts: Dictionary = {}; var samples: Array = []
	var pass_tracking: Dictionary = {}
	var initialized_pass = 0; var tick = 0; var sample_at = 0.0
	var min_stamina = [100.0,100.0]; var max_speed = [0.0,0.0]; var boost_seconds = [0.0,0.0]
	var initial_phases: Array = []
	# Use a separate fixture RNG: different seeds sample bounded cursor error
	# and decision-clock phase without consuming combat's breakage RNG. Both
	# roles, both sides and all four throttle policies get identical draws.
	var input_rng = RandomNumberGenerator.new(); input_rng.seed=seed_value+122731
	var error = input_rng.randf_range(-5.0,5.0)
	var command_offset = input_rng.randf_range(0.0,cadence)
	while tick<ceili(max_seconds/DT) and model.phase!="ended":
		# This is the sole condition intervention: swap the initial gait
		# phases before each ready period. Subsequent movement, injuries,
		# energy, contacts and outcomes remain production simulation state.
		if model.phase=="ready" and initialized_pass!=model.pass_number:
			initialized_pass=model.pass_number
			pass_tracking[str(initialized_pass)]={"start_time":model.time_elapsed,"end_time":model.time_elapsed,
				"complete_pass":false,"minimum_stamina":[100.0,100.0],"minimum_support":[1.0,1.0],"maximum_speed":[0.0,0.0],
				"start":[metrics(model.fighters[0]),metrics(model.fighters[1])],"end":[],"event_indices":[],"sample_indices":[],"body_decisions":[]}
			for index in range(2):
				model.fighters[index].gait_phase=1.1 if (index==0)==swapped else 0.0
				controls[index].history.clear(); controls[index].next_at=model.time_elapsed+delay+command_offset
				controls[index].has_height=false; controls[index].guard=.43; controls[index].boost=false
				controls[index].contact_hold=false; controls[index].hold_snapshot={}
				controls[index].pass_resets+=1
			initial_phases.append({"pass":model.pass_number,"left":model.fighters[0].gait_phase,"right":model.fighters[1].gait_phase})
		for index in range(2): observe(model,index,controls[index])
		for index in range(2):
			update_controller(model,index,controls[index],policy if index==side else reference,target,error)
			if model.phase=="charge" and bool(model.fighters[index].boost): boost_seconds[index]+=DT
		model.step(DT); tick+=1
		collect_events(model,side,model.time_elapsed,events,first_contacts)
		for index in range(2):
			var f: Dictionary = model.fighters[index]
			min_stamina[index]=minf(float(min_stamina[index]),float(f.stamina))
			max_speed[index]=maxf(float(max_speed[index]),float(f.speed))
			var pass_record: Dictionary = pass_tracking[str(initialized_pass)]
			pass_record.minimum_stamina[index]=minf(float(pass_record.minimum_stamina[index]),float(f.stamina))
			pass_record.minimum_support[index]=minf(float(pass_record.minimum_support[index]),float(f.get("seat_support",1.0)))
			pass_record.maximum_speed[index]=maxf(float(pass_record.maximum_speed[index]),float(f.speed))
		if model.time_elapsed+0.000001>=sample_at:
			sample_at=model.time_elapsed+.5
			var sample = {"time":model.time_elapsed,"pass":model.pass_number,"phase":model.phase,
				"gap":absf(float(model.fighters[0].x)-float(model.fighters[1].x)),
				"trial":metrics(model.fighters[side]),"reference":metrics(model.fighters[1-side])}
			samples.append(sample)
			for role in ["trial","reference"]:
				for key in ["speed","stamina","arm","hp","shield","durability","support","stability","aim","guard"]:
					check(is_finite(float(sample[role][key])),"Non-finite state: "+str([seed_value,side,swapped,policy,role,key]))
		if model.phase in ["turn","ended"]:
			var completed_pass: Dictionary = pass_tracking[str(initialized_pass)]
			if not bool(completed_pass.complete_pass):
				completed_pass.complete_pass=true; completed_pass.end_time=model.time_elapsed
				completed_pass.end=[metrics(model.fighters[0]),metrics(model.fighters[1])]
		if first_pass_screen and model.phase=="turn" and model.pass_number==2: break
	var full_match_complete = model.phase=="ended"
	var complete_pass = full_match_complete or (model.phase=="turn" and model.pass_number>1)
	var complete = full_match_complete or (first_pass_screen and complete_pass)
	if full_match_complete:
		# A terminal hit may detach the shared body a few ticks later. Retain
		# those natural events without editing the already-decided outcome.
		for tail in range(120):
			model.advance_terminal_pose113(DT)
			collect_events(model,side,model.time_elapsed+(tail+1)*DT,events,first_contacts)
			for index in range(2):
				var terminal_record: Dictionary = pass_tracking[str(initialized_pass)]
				terminal_record.minimum_support[index]=minf(float(terminal_record.minimum_support[index]),float(model.fighters[index].get("seat_support",1.0)))
		pass_tracking[str(initialized_pass)].end=[metrics(model.fighters[0]),metrics(model.fighters[1])]
	elif not complete: check(false,"Natural trial timed out: "+str([seed_value,side,swapped,policy,target]))
	for index in range(2):
		check(int(controls[index].count)>0,"Controller never issued a delayed command")
		check(float(controls[index].age_min)+0.000001>=delay,"Controller read a newer enemy observation than allowed")
		check(int(controls[index].history_peak)<=ceili(delay/DT)+3,"Observation history exceeded its bounded window")
		controls[index].erase("history")
	return {"seed":seed_value,"side":side,"phase_swapped":swapped,"strategy":policy,"target":target,
		"aim_error_pixels":error,"command_start_offset":command_offset,
		"mode":mode,"guard_mode":guard_mode,"after_contact":after_contact,"first_pass_screen":first_pass_screen,
		"phase_pairs":phase_pairs,
		"complete":complete,"complete_pass":complete_pass,"full_match_complete":full_match_complete,"timeout":not complete,"ticks":tick,"seconds":model.time_elapsed,
		"terminal_tail_seconds":1.0 if full_match_complete else 0.0,
		"wall_seconds":(Time.get_ticks_usec()-wall_started)/1000000.0,
		"winner":(-1 if int(model.result.get("winner",-1))==-1 else (0 if int(model.result.winner)==side else 1)) if full_match_complete else -2,
		"result":model.result.duplicate(true),"events":events,"first_contacts":first_contacts,"samples":samples,
		"per_pass":pass_evidence(pass_tracking,events,samples,side),
		"initial_phases":initial_phases,"trial_controller":controls[side],"reference_controller":controls[1-side],
		"trial":metrics(model.fighters[side]),"reference":metrics(model.fighters[1-side]),
		"trial_min_stamina":min_stamina[side],"reference_min_stamina":min_stamina[1-side],
		"trial_max_speed":max_speed[side],"reference_max_speed":max_speed[1-side],
		"trial_boost_seconds":boost_seconds[side],"reference_boost_seconds":boost_seconds[1-side]}
