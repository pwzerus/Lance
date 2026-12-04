extends "res://tests/test_counterplay122.gd"
## Portable regression for the current production mounted scheduler. No logs,
## frozen candidate, source replacement or alternate controller is loaded.
const Contract123=preload("res://tests/support/mounted_pair_contract123.gd")
const Trace123=preload("res://scripts/core/frame_trace099.gd")
var contract123=Contract123.new()
var trace_fallback123=false
var rows123:Array=[]
var boundary123:Dictionary={}
var sources123:Dictionary={}
var examples123:Array=[]
var weak_models123:Array=[]
var missing123:Array=[]
var source_failure123=false

func run()->void:
	var args=OS.get_cmdline_user_args()
	var seen_report=false
	for arg in args:
		if arg.begins_with("--report="):
			if seen_report:quit(2);return
			seen_report=true;report_path=arg.trim_prefix("--report=")
		elif arg=="--trace-fallback":trace_fallback123=true
		elif arg not in ["--test-profile","--trace099"]:
			push_error("Portable mounted contract accepts only report/test-profile/paired Trace flags");quit(2);return
	var state=root.get_node_or_null("GameState")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or FileAccess.file_exists(report_path+".partial") or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in args:quit(2);return
	if Trace123.enabled!=trace_fallback123:
		push_error("Supply --trace099 and --trace-fallback together");quit(2);return
	collect_sources123()
	if source_failure123:finish123("source_error");return
	var plain=Model.new()
	var fields=contract123.object_fields123(plain).duplicate()
	if not plain.has_method("_advance_pair123"):missing123.append("_advance_pair123")
	for field in Contract123.SCHEDULER_FIELDS123:
		if field not in fields:missing123.append(field)
		elif typeof(plain.get(field))!=TYPE_INT:missing123.append(field+":integer_required")
	if not missing123.is_empty():
		plain=null;finish123("not_integrated");return
	contract123.configure123(plain,trace_fallback123)
	var probes=[Contract123.SerialModel.new(),Contract123.ObservedModel.new()]
	for probe in probes:
		var expected=fields.duplicate();expected.append_array(Contract123.COMMAND_FIELDS123);expected.sort()
		var actual=contract123.object_fields123(probe).duplicate();actual.sort()
		check123(actual==expected,"Observer declares unexpected state",{"actual":actual,"expected":expected})
		for field in fields:check123(contract123.difference_mp123(plain.get(field),probe.get(field),"constructor."+field).is_empty(),"Observer constructor changed production state",{"field":field})
	probes.clear();plain=null
	if not failures.is_empty():finish123("failed");return
	boundary_pair123(Catalogue.stats(state.items,equipment(state,"heavy")),Catalogue.stats(state.items,equipment(state,"light")))
	check_released123()
	if not checkpoint123():quit(2);return
	if not failures.is_empty():finish123("failed");return
	active_fixture="head_chest";active_roles=roles122(FIXTURES122.head_chest);common_lean=.66
	for kit in ["light","heavy"]:
		var stats=Catalogue.stats(state.items,equipment(state,kit))
		for side in [0,1]:
			natural123(stats,kit,int(side),side==1)
			check_released123()
			if not checkpoint123():quit(2);return
	finish123("complete")

func check123(ok:bool,message:String,context:Dictionary={})->void:
	check(ok,message)
	if not ok and examples123.size()<16:examples123.append({"message":message,"context":context})

func collect_sources123()->void:
	for path in ["res://project.godot","res://tests/test_mounted_parallel123.gd","res://tests/support/mounted_pair_contract123.gd","res://tests/test_counterplay122.gd","res://tests/test_strategy122.gd"]:
		fingerprint123(path)
	for directory in ["res://scripts","res://data"]:source_tree123(directory,0)

func fingerprint123(path:String)->void:
	if sources123.size()>=512 or not FileAccess.file_exists(path):
		source_failure123=true;check123(false,"Missing source or bounded source inventory exceeded",{"path":path});return
	var digest=FileAccess.get_sha256(path).to_lower()
	if digest.length()!=64:source_failure123=true;check123(false,"Source hash failed",{"path":path});return
	sources123[path]=digest

func source_tree123(path:String,depth:int)->void:
	if depth>8:source_failure123=true;check123(false,"Source directory depth exceeded");return
	var directory=DirAccess.open(path)
	if directory==null:source_failure123=true;check123(false,"Source directory unavailable",{"path":path});return
	var children=directory.get_directories();children.sort()
	for child in children:
		if not child.begins_with("."):source_tree123(path.path_join(child),depth+1)
	var files=directory.get_files();files.sort()
	for file in files:
		if file.get_extension() in ["gd","json"]:fingerprint123(path.path_join(file))

func track_models123(models:Array)->void:
	check123(weak_models123.size()+models.size()<=64,"Lifecycle ledger bound exceeded")
	for model in models:weak_models123.append(weakref(model))

func check_released123()->void:
	var alive=0
	for reference in weak_models123:
		if reference.get_ref()!=null:alive+=1
	check123(alive==0,"Fixture retained a Model or worker callback",{"tracked":weak_models123.size(),"alive":alive})

func strict_trace123(models:Array,controls:Array=[],old_events:Array=[],new_events:Array=[])->void:
	if not trace_fallback123:return
	if controls.size()==2:
		var control_mismatch=contract123.difference_mp123(controls[0],controls[1],"trace.controllers")
		if not control_mismatch.is_empty():contract123.note_mp2(control_mismatch,"reference","candidate","strict",INF)
	var mismatch=contract123.model_difference123(models[0],models[1])
	if not mismatch.is_empty():contract123.note_mp2(mismatch,"reference","candidate","strict",INF)
	mismatch=contract123.difference_mp123(old_events,new_events,"trace.drained_events")
	if not mismatch.is_empty():contract123.note_mp2(mismatch,old_events,new_events,"strict",INF)

func boundary_pair123(stats: Dictionary, other_stats: Dictionary) -> void:
	var checks=[];var mismatch="";var ticks=0
	# Direct pair fixtures isolate scheduler boundaries without changing production
	# collisions. Each fresh mixed-kit fixture receives the same intervention.
	var specifications=[]
	for delta in [0.0,1.0/480.0,1.0/240.0,1.0/120.0,1.0/60.0,1.0/30.0,.1]:specifications.append({"case":"delta","delta":delta})
	for mutation in ["broken_shield","unconscious","dead","transferred","reset","cache_fifo_eviction"]:specifications.append({"case":mutation,"delta":DT})
	for specification in specifications:
		var row=boundary_case123(stats,other_stats,specification)
		check_released123()
		checks.append(row);ticks+=int(row.ticks);mismatch=str(row.field)
		if not mismatch.is_empty() or not failures.is_empty():break
	check123(mismatch.is_empty() and checks.size()==13,"MP1 boundary state differs",{"field":mismatch,"checks":checks})
	boundary123={"kind":"declared_boundary_interventions","ticks":ticks,"exact":mismatch.is_empty() and checks.size()==13,"field":mismatch,"cases":checks,"scope":"Identical explicit fixture state changes; not natural gameplay outcomes. Zero/substep/coarse callback, breakage, lost consciousness, transfer, reset and full FIFO layout cache. Every fixture begins with independent heavy/light riders. No pending task may survive any call."}
func seed_full_fifo123(stats: Dictionary, other_stats: Dictionary) -> void:
	var layout=Model.Rig115.HeadFit.layout(stats)
	var oldest=str(stats.get("helmet_art",""))+"/"+str(stats.get("armor_art",""))
	var missing=str(other_stats.get("helmet_art",""))+"/"+str(other_stats.get("armor_art",""))
	Model.Rig115.HeadFit._layouts.clear()
	Model.Rig115.HeadFit._layouts[oldest]=layout
	for index in range(Model.Rig115.HeadFit.MAX_LAYOUTS-1):Model.Rig115.HeadFit._layouts["qa_mp1_unused_"+str(index)]=layout
	check123(Model.Rig115.HeadFit._layouts.size()==Model.Rig115.HeadFit.MAX_LAYOUTS and not Model.Rig115.HeadFit._layouts.has(missing),"MP1 cache fixture is not full with a missing second key")
func boundary_case123(stats: Dictionary, other_stats: Dictionary, specification: Dictionary) -> Dictionary:
	var models=[Contract123.SerialModel.new("arena",stats,other_stats,123799),Contract123.ObservedModel.new("arena",stats,other_stats,123799)]
	track_models123(models)
	var transfers=[];var mismatch="";var ticks=0
	var saved_layouts: Dictionary=Model.Rig115.HeadFit._layouts.duplicate()
	for model in models:
		model.phase="charge"
		for fighter in model.fighters:fighter.speed=0.0;fighter.boost=false
		for index in range(2):model._ensure_body115(index)
		match str(specification.case):
			"broken_shield":model.fighters[0].shield=0.0
			"unconscious":model.fighters[1].unconscious=true
			"dead":model.fighters[0].dead=true
			"transferred":
				model.bodies115[1].detached=true
				transfers.append(model.take_body115(1))
			"reset":model._reset_positions()
	if specification.case=="transferred":
		check123(transfers.size()==2 and not transfers[0].is_empty() and not transfers[1].is_empty(),"MP1 transfer fixture did not transfer")
		if transfers.size()==2:mismatch=contract123.difference_mp123(transfers[0],transfers[1],"transferred_state")
	var iterations=1 if specification.case=="cache_fifo_eviction" else 12
	for tick in range(iterations):
		if not mismatch.is_empty():break
		for which in ([0,1] if tick%2==0 else [1,0]):
			if specification.case=="cache_fifo_eviction":seed_full_fifo123(stats,other_stats)
			if which==0:
				for index in range(2):models[which]._advance_body115(index,float(specification.delta))
			else:models[which].call("_advance_pair123",float(specification.delta))
		ticks+=1;mismatch=contract123.model_difference123(models[0],models[1])
	if specification.case=="cache_fifo_eviction":
		check123(int(models[1].get("pair_dispatches123"))==0 and (int(models[1].get("pair_cache_fallbacks123"))==iterations if not trace_fallback123 else int(models[1].get("pair_trace_fallbacks123"))==iterations),"MP1 FIFO eviction failed to choose serial fallback",contract123.scheduling123(models[1]))
		Model.Rig115.HeadFit._layouts.clear()
		Model.Rig115.HeadFit._layouts.merge(saved_layouts)
	var expects_fallback=trace_fallback123 or float(specification.delta)==0.0 or specification.case in ["transferred","reset","cache_fifo_eviction"]
	check123(int(models[1].get("pair_fallbacks123"))>0 if expects_fallback else int(models[1].get("pair_dispatches123"))>0,"MP1 boundary intended scheduler not exercised",specification)
	return {"case":specification.case,"delta":specification.delta,"ticks":ticks,"field":mismatch,"scheduler":contract123.scheduling123(models[1])}

func natural123(stats:Dictionary,kit:String,side:int,swapped:bool)->void:
	contract123.reset_mp2();active_side=side
	var seed_value=123700+(1 if kit=="heavy" else 0)
	var models=[Contract123.SerialModel.new("war",stats,stats,seed_value),Contract123.ObservedModel.new("war",stats,stats,seed_value)]
	track_models123(models)
	var controls=[[new_controller(),new_controller()],[new_controller(),new_controller()]]
	var rng=RandomNumberGenerator.new();rng.seed=seed_value+122731
	var error=rng.randf_range(-5.0,5.0);var offset=rng.randf_range(0.0,cadence)
	var initialized_pass=[0,0];var phase_counts=[{},{}];var events:Array=[];var over_event_bound=false
	var terminal_ticks=0
	while contract123.mp2_tick<14400 and not (models[0].phase=="ended" and models[1].phase=="ended"):
		for which in range(2):
			var model=models[which]
			phase_counts[which][str(model.phase)]=int(phase_counts[which].get(str(model.phase),0))+1
			if model.phase=="ready" and initialized_pass[which]!=model.pass_number:
				initialized_pass[which]=model.pass_number
				# Same declared original phase/controller reset for each independent pass.
				for index in range(2):
					model.fighters[index].gait_phase=1.1 if (index==0)==swapped else 0.0
					var controller:Dictionary=controls[which][index]
					controller.history.clear();controller.next_at=model.time_elapsed+delay+offset
					controller.has_height=false;controller.guard=.43;controller.boost=false
					controller.contact_hold=false;controller.hold_snapshot={};controller.pass_resets+=1
			if model.phase!="ended":
				for index in range(2):observe(model,index,controls[which][index])
				for index in range(2):update_controller(model,index,controls[which][index],"sustained","head",error)
		for index in range(2):contract123.compare_mp2(controls[0][index],controls[1][index],"controllers["+str(index)+"]","controller")
		contract123.compare_mp2(models[0].mp2_command_arguments,models[1].mp2_command_arguments,"issued_commands")
		contract123.compare_mp2(models[0].mp2_command_counts,models[1].mp2_command_counts,"issued_command_counts")
		for which in ([0,1] if contract123.mp2_tick%2==0 else [1,0]):
			if models[which].phase=="ended":models[which].advance_terminal_pose113(DT)
			else:models[which].step(DT)
		contract123.mp2_tick+=1;contract123.compare_models_mp2(models)
		var old_events=models[0].drain_events();var new_events=models[1].drain_events()
		contract123.compare_mp2(old_events,new_events,"drained_events","event")
		strict_trace123(models,controls,old_events,new_events)
		if not old_events.is_empty() or not new_events.is_empty():
			if events.size()>=256:over_event_bound=true;break
			var old_summary=[];var new_summary=[]
			for event in old_events:old_summary.append(contract123.event_summary_mp2(event))
			for event in new_events:new_summary.append(contract123.event_summary_mp2(event))
			events.append({"tick":contract123.mp2_tick,"reference":old_summary,"candidate":new_summary})
	var complete=models[0].phase=="ended" and models[1].phase=="ended"
	if complete:
		contract123.mp2_tail=true
		for tail in range(120):
			for which in ([0,1] if tail%2==0 else [1,0]):models[which].advance_terminal_pose113(DT)
			contract123.mp2_tick+=1;terminal_ticks+=1;contract123.compare_models_mp2(models)
			var old_events=models[0].drain_events();var new_events=models[1].drain_events();contract123.compare_mp2(old_events,new_events,"terminal_events","event")
			strict_trace123(models,[],old_events,new_events)
			if not old_events.is_empty() or not new_events.is_empty():
				if events.size()>=256:over_event_bound=true;break
				var old_summary=[];var new_summary=[]
				for event in old_events:old_summary.append(contract123.event_summary_mp2(event))
				for event in new_events:new_summary.append(contract123.event_summary_mp2(event))
				events.append({"tick":contract123.mp2_tick,"terminal":true,"reference":old_summary,"candidate":new_summary})
	var complete_bounds=complete and terminal_ticks==120 and not over_event_bound
	var passed=complete_bounds and contract123.mp2_strict_count==0 and contract123.mp2_bound_count==0 and (int(models[1].get("pair_trace_fallbacks123"))>0 if trace_fallback123 else int(models[1].get("pair_dispatches123"))>0)
	rows123.append({"kit":kit,"side":side,"phase_swapped":swapped,"seed":seed_value,"ticks":contract123.mp2_tick-terminal_ticks,"terminal_ticks":terminal_ticks,"complete_full_match":complete_bounds,"passed":passed,
		"strict_violation_count":contract123.mp2_strict_count,"bound_violation_count":contract123.mp2_bound_count,"differing_observations":contract123.mp2_differences,"first_difference":contract123.mp2_first_difference.duplicate(true),"first_strict_violation":contract123.mp2_first_strict.duplicate(true),"failure_examples":contract123.mp2_examples.duplicate(true),"worst":contract123.mp2_summary.duplicate(true),
		"reference_result":models[0].result.duplicate(true),"candidate_result":models[1].result.duplicate(true),"phase_counts":phase_counts,"events":events,"event_bound_exceeded":over_event_bound,"scheduler":contract123.scheduling123(models[1]),"command_counts":[models[0].mp2_command_counts.duplicate(),models[1].mp2_command_counts.duplicate()]})
	print("MP2_FULL ",kit," side=",side," ticks=",contract123.mp2_tick," complete=",complete_bounds," strict=",contract123.mp2_strict_count," bounds=",contract123.mp2_bound_count)


func checkpoint123()->bool:
	var file=FileAccess.open(report_path+".partial",FileAccess.WRITE)
	if file==null:return false
	file.store_string(JSON.stringify({"schema":"mounted-pair-contract123-v1","complete":false,"rows":rows123,"boundary":boundary123,"failures":failures},"\t"));file.close();return true

func finish123(status:String)->void:
	check_released123()
	for path in sources123:check123(FileAccess.get_sha256(path).to_lower()==str(sources123[path]),"Source changed during regression",{"path":path})
	var complete=status=="complete" and rows123.size()==4 and boundary123.get("cases",[]).size()==13
	var passed=complete and failures.is_empty() and bool(boundary123.get("exact",false))
	for row in rows123:passed=passed and bool(row.passed)
	var report={"schema":"mounted-pair-contract123-v1","status":status,"complete":complete,"passed":passed,"trace_fallback":trace_fallback123,
		"missing_interface":missing123,"failures":failures,"examples":examples123,"first_strict_difference":contract123.mp_difference_detail123,
		"limits":Contract123.MP2_LIMITS,"rows":rows123,"boundary":boundary123,"source_hashes":sources123,
		"model_fields_checked":contract123.mp_model_fields123,"excluded_scheduler_fields":Contract123.SCHEDULER_FIELDS123,
		"observed_command_fields":Contract123.COMMAND_FIELDS123,"tracked_models":weak_models123.size(),
		"scope":"Actual current production versus same production with only pair scheduling replaced by old ordered advance_body calls. Four complete natural war matches (light/heavy, two roles), each plus 120 terminal ticks; all 13 old scheduler interventions stay bit-exact. Trace fallback additionally requires every state/event/controller bit-exact and zero jobs.",
		"numeric_contract":"Unchanged MP2 explicitly classified geometry/velocity/energy bounds. Every unclassified field, issued control, RNG, hit region, damage, shield/lance break, unseating and terminal outcome remains strict. No new physics field is automatically allowed tolerance.",
		"bounds":"At most two Models per fixture, four natural rows up to 14400 ticks plus 120 tails, 256 event batches per row, 16 violation examples, category maxima, 64 weak Models and 512 source hashes. No full-frame or full-state history.",
		"not_covered":["injected WorkerThreadPool join failure or platform worker fault","performance or stable rendered 60 FPS","GPU animation quality","actual OS input or human feel","release package","other release regressions"]}
	if not write_report(report):quit(2);return
	call_deferred("exit123",0 if passed else (2 if status=="not_integrated" or status=="source_error" else 1))

func exit123(code:int)->void:
	weak_models123.clear();contract123.mp_field_cache123.clear();contract123=null
	quit(code)
