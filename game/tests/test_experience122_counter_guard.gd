extends "res://tests/test_counterplay_trace122.gd"
## Isolated causal comparison. Formal drivers and the e1 plan stay untouched.
var guard_solver_path122 = "production"
var guard_manifest_path122 = ""
var guard_factory122: Script = Model
var guard_proof122: Dictionary = {}

func run() -> void:
	var solver_arguments = 0
	var manifest_arguments = 0
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--solver="):
			solver_arguments+=1; guard_solver_path122=argument.trim_prefix("--solver=")
		if argument.begins_with("--input="):
			manifest_arguments+=1; guard_manifest_path122=argument.trim_prefix("--input=")
	check(solver_arguments<=1 and manifest_arguments<=1,"Duplicate diagnostic solver/manifest")
	verify_simulation_copies122()
	if guard_solver_path122!="production":
		check(manifest_arguments==1,"Candidate requires an explicit manifest")
		verify_guard_candidate122()
	else:
		check(manifest_arguments==0,"Production comparison must not carry a candidate manifest")
	if not failures.is_empty():print(failures);quit(2);return
	await super.run()

func verify_simulation_copies122() -> void:
	var own_path="res://tests/test_experience122_counter_guard.gd"
	var expected=function_source122("res://tests/test_strategy122.gd","simulate")
	expected=expected.replace("func simulate(","func simulate_factory122(")
	expected=expected.replace("var model = Model.new(mode,stats,stats,seed_value)","var model = new_match122(stats,seed_value)")
	check(not expected.is_empty() and expected==function_source122(own_path,"simulate_factory122"),"Simulation differs beyond selected Model factory")
	var roles=function_source122("res://tests/test_counterplay122.gd","simulate")
	roles=roles.replace("func simulate(","func simulate_roles122(").replace("super.simulate(","simulate_factory122(")
	check(not roles.is_empty() and roles==function_source122(own_path,"simulate_roles122"),"Counterplay role wrapper differs")
	var trace=function_source122("res://tests/test_counterplay_trace122.gd","simulate")
	trace=trace.replace("func simulate(","func simulate_trace122(").replace("super.simulate(","simulate_roles122(")
	trace=trace.replace("the unchanged production match","the selected actual match (production or declared H)")
	check(not trace.is_empty() and trace==function_source122(own_path,"simulate_trace122"),"Close-trace wrapper differs")
	guard_proof122.factory_body_equal=not expected.is_empty() and expected==function_source122(own_path,"simulate_factory122")
	guard_proof122.roles_wrapper_equal=not roles.is_empty() and roles==function_source122(own_path,"simulate_roles122")
	guard_proof122.trace_wrapper_equal=not trace.is_empty() and trace==function_source122(own_path,"simulate_trace122")

func safe_guard_path122(value: String) -> bool:
	return value==value.simplify_path() and value.begins_with("E:/GALUMU/docs/development/logs/experience122-") and FileAccess.file_exists(value)

func verify_guard_candidate122() -> void:
	check(safe_guard_path122(guard_solver_path122) and safe_guard_path122(guard_manifest_path122),"Diagnostic candidate is outside the registered logs scope")
	if not failures.is_empty():return
	var manifest: Variant=JSON.parse_string(FileAccess.get_file_as_string(guard_manifest_path122))
	check(manifest is Dictionary,"Missing/invalid diagnostic manifest")
	if not manifest is Dictionary:return
	guard_proof122.manifest_path=guard_manifest_path122
	guard_proof122.manifest_sha256=FileAccess.get_sha256(guard_manifest_path122)
	guard_proof122.sources={}; guard_proof122.candidate_files={}
	for relative in manifest.get("sources",{}):
		check(str(relative)==str(relative).simplify_path() and str(relative).begins_with("game/"),"Unexpected baseline source path")
		var actual=FileAccess.get_sha256("E:/GALUMU/"+str(relative))
		check(actual==str(manifest.sources[relative]).to_lower(),"Diagnostic baseline changed: "+str(relative))
		guard_proof122.sources[relative]=actual
	var matches=0
	for label in manifest.get("candidates",{}):
		var entry: Dictionary=manifest.candidates[label]
		if str(entry.get("model_path",""))!=guard_solver_path122:continue
		matches+=1; guard_proof122.label=label
		for name in entry.get("files",{}):
			var file: Dictionary=entry.files[name]
			var path=str(file.get("path",""))
			check(safe_guard_path122(path),"Unsafe candidate dependency")
			var actual=FileAccess.get_sha256(path)
			check(actual==str(file.get("sha256","")).to_lower(),"Candidate dependency changed")
			guard_proof122.candidate_files[path]=actual
	check(matches==1 and guard_proof122.candidate_files.has(guard_solver_path122),"Model is not uniquely registered")
	if not failures.is_empty():return
	guard_factory122=load(guard_solver_path122) as Script
	check(guard_factory122!=null and guard_factory122.can_instantiate(),"Could not load candidate Model")

func new_match122(stats: Dictionary, seed_value: int) -> JoustMatch:
	return guard_factory122.new(mode,stats,stats,seed_value)

func write_report(report: Dictionary) -> bool:
	report.h_guard_probe122={"solver":guard_solver_path122,"solver_sha256":FileAccess.get_sha256(guard_factory122.resource_path),
		"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_counter_guard.gd"),
		"strategy_sha256":FileAccess.get_sha256("res://tests/test_strategy122.gd"),
		"counter_sha256":FileAccess.get_sha256("res://tests/test_counterplay122.gd"),
		"trace_sha256":FileAccess.get_sha256("res://tests/test_counterplay_trace122.gd"),"proof":guard_proof122,
		"scope":"Independent production/H diagnostic. Selected Model factory is the only simulation change. Actual contacts, deflection, falls and -2 undecided results are retained. Not part of the frozen formal600 or evidence of human strategy balance."}
	return super.write_report(report)

func simulate(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	return simulate_trace122(stats,seed_value,side,swapped,policy,target)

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

func simulate_roles122(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	active_side=side
	var row = simulate_factory122(stats,seed_value,side,swapped,policy,target)
	row.configuration=active_fixture
	row.trial_intent=active_roles.trial.duplicate(true)
	row.reference_intent=active_roles.reference.duplicate(true)
	row.guard_mode="per_role"
	row.lean=common_lean
	row.protocol="counterplay122_v2"
	return row

func simulate_trace122(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	close_trace122=[]; previous_kinematics122=[]; trace_started122=false; trace_dropped122=0
	var row = simulate_roles122(stats,seed_value,side,swapped,policy,target)
	row.close_trace={"source_sha256":FileAccess.get_sha256("res://tests/test_counterplay_trace122.gd"),
		"frames":close_trace122,"dropped_frames":trace_dropped122,"limit":TRACE_LIMIT122,"start_gap":TRACE_GAP122,
		"scope":"Post-step 120Hz state from the selected actual match (production or declared H). Trace starts when gap<=900. Original hit events remain authoritative, including first-contact geometry. No extra control calls, injury, force, state rewinds or RNG draws.",
		"replay_scope":"Pure production swept_lance/Shield.sweep on consecutive post-step snapshots for non-hit, still-eligible attackers whose own shaft and target shield did not fracture. Steps with a natural own hit use the original event rather than reconstructing a changed fracture/clearance endpoint. Terminal or acted snapshots do not create attacks.",
		"force_scope":"pending.impulse is the ORIGINAL full vector impulse, already multiplied by IMPULSE_SCALE; pending.remaining is undelivered duration in seconds. Remaining vector impulse is impulse*remaining/CONTACT_TIME (.045s). Never sum the repeated original vector across frames. last_hit is attribution only; scalar impulse is not energy."}
	return row
