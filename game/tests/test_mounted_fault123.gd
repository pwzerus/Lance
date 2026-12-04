extends "res://tests/test_strategy122.gd"
## Safe fault injection for the current production pair scheduler. A reported
## wait failure is injected ONLY AFTER the real worker has successfully joined.
## Simulated faults do not kill the QA process. An unexpected real join failure
## retains production self-termination; a genuinely lost worker is not covered.
const Contract123=preload("res://tests/support/mounted_pair_contract123.gd")
const Trace123=preload("res://scripts/core/frame_trace099.gd")
const HOOKS123=["_advance_pair123","_start_pair_task123","_wait_pair_task123","_stop_pair123","_publish_pair123"]
const CASES123=["normal","start_rejected","entry_counts","entry_active","wait_invalid","wait_busy","completed_mismatch"]

class FrozenState123:
	extends RefCounted
	# Capture values, never retain bodies, Models or worker Callables in evidence.
	var nodes123=0
	var valid123=true
	func freeze123(value:Variant,depth:int=0)->Variant:
		nodes123+=1
		if depth>40 or nodes123>250000:
			valid123=false;return "capture_bound_exceeded"
		if value is Array:
			var result:Array=[]
			for child in value:result.append(freeze123(child,depth+1))
			return result
		if value is Dictionary:
			var result:Array=["dictionary"]
			for key in value:result.append([freeze123(key,depth+1),freeze123(value[key],depth+1)])
			return result
		if value is Object:
			if value==null:return null
			if value is RandomNumberGenerator:return ["rng",value.seed,value.state]
			if value is Script:return ["script",value.resource_path]
			var result:Array=["object",value.get_class()]
			var fields=0
			for property in value.get_property_list():
				if int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:
					fields+=1;result.append([str(property.name),freeze123(value.get(property.name),depth+1)])
			if fields==0:result.append(value.get_instance_id())
			return result
		if typeof(value) in [TYPE_CALLABLE,TYPE_SIGNAL]:
			valid123=false;return "unexpected_callable_or_signal"
		return value
	func capture123(model:Object,fields:Array)->PackedByteArray:
		var result:Array=[]
		for field in fields:result.append([field,freeze123(model.get(field))])
		return var_to_bytes(result)

class FaultModel123:
	extends "res://scripts/core/joust_match.gd"
	var qa_fault123="normal"
	var qa_fields123:Array=[]
	var qa_pair_calls123=0
	var qa_pair_result123=false
	var qa_starts123=0
	var qa_waits123=0
	var qa_real_waits123:Array=[]
	var qa_task_ids123:Array=[]
	var qa_published123:Array=[]
	var qa_detects123=0
	var qa_applied123=0
	var qa_finishes123=0
	var qa_stops123:Array=[]
	var qa_stop_state123=PackedByteArray()
	var qa_snapshot_valid123=false
	var qa_entry_clock123=0.0
	var qa_safe_join123=false
	var qa_native_failure123=false
	func _advance_pair123(delta:float)->bool:
		qa_pair_calls123+=1;qa_entry_clock123=time_elapsed
		qa_pair_result123=super._advance_pair123(delta)
		return qa_pair_result123
	func _start_pair_task123(rider,value:Dictionary,targets:Dictionary,delta:float)->int:
		qa_starts123+=1
		if qa_fault123=="start_rejected":return -1
		var task_id:int=super._start_pair_task123(rider,value,targets,delta)
		qa_task_ids123.append(task_id)
		return task_id
	func _wait_pair_task123(task_id:int)->int:
		qa_waits123+=1
		var actual:int=super._wait_pair_task123(task_id)
		qa_real_waits123.append(actual)
		qa_safe_join123=actual==OK
		# Never inject an error while a live task may still own these instances.
		if actual!=OK:return actual
		if qa_fault123=="wait_invalid":return ERR_INVALID_PARAMETER
		if qa_fault123=="wait_busy":return ERR_BUSY
		if qa_fault123=="completed_mismatch":pair_completed123-=1
		return OK
	func _stop_pair123(message:String,dispatched:bool)->void:
		if dispatched and not qa_task_ids123.is_empty() and not qa_safe_join123:
			# A real platform failure is not a simulated safe error. Retain the
			# production termination boundary for this protected QA child only.
			qa_native_failure123=true
			super._stop_pair123(message,true)
			return
		# Sole test replacement for the production process-fatal boundary.
		# New tasks have already completed their real wait. entry_active alone
		# supplies a synthetic stale ID without ever starting that alleged job.
		pair_wait_errors123+=1
		qa_stops123.append({"message":message,"dispatched":dispatched,"real_join_complete":qa_safe_join123})
		var frozen=FrozenState123.new()
		qa_stop_state123=frozen.capture123(self,qa_fields123)
		qa_snapshot_valid123=frozen.valid123
	func _publish_pair123(index:int)->void:
		qa_published123.append(index)
		super._publish_pair123(index)
	func _detect_contact(index:int,delta:float)->Dictionary:
		qa_detects123+=1
		return super._detect_contact(index,delta)
	func _apply_contact(contact:Dictionary)->void:
		qa_applied123+=1
		super._apply_contact(contact)
	func _finish(reason:String)->void:
		qa_finishes123+=1
		super._finish(reason)

var contract123=Contract123.new()
var rows123:Array=[]
var sources123:Dictionary={}
var missing123:Array=[]
var weak_models123:Array=[]
var fields123:Array=[]
var source_failed123=false
var checks123=0
var unsafe_model123=null

func require123(ok:bool,message:String)->void:
	checks123+=1;check(ok,message)

func run()->void:
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--report=") and report_path.is_empty():report_path=arg.trim_prefix("--report=")
		elif arg!="--test-profile":push_error("Fault regression accepts only report and test-profile");quit(2);return
	var state=root.get_node_or_null("GameState")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or FileAccess.file_exists(report_path+".partial") or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in args or Trace123.enabled:
		push_error("Fault regression requires protected isolated QA, a fresh report and Trace disabled");quit(2);return
	for path in ["res://project.godot","res://tests/test_mounted_fault123.gd","res://tests/test_strategy122.gd","res://tests/support/mounted_pair_contract123.gd"]:fingerprint123(path)
	for path in ["res://scripts","res://data"]:source_tree123(path,0)
	if source_failed123:finish123("source_error");return
	var plain=Model.new()
	fields123=contract123.object_fields123(plain).duplicate()
	for method in HOOKS123:
		if not plain.has_method(method):missing123.append(method)
	for field in Contract123.SCHEDULER_FIELDS123:
		if field not in fields123:missing123.append(field)
		elif typeof(plain.get(field))!=TYPE_INT:missing123.append(field+":integer_required")
	plain=null
	if not missing123.is_empty():finish123("not_integrated");return
	var stats=Catalogue.stats(state.items,equipment(state,"heavy"))
	for fault in CASES123:
		run_case123(str(fault),stats)
		if unsafe_model123!=null:return
		check_released123()
	require123(rows123.size()==CASES123.size(),"All seven registered faults/baseline fixtures completed")
	finish123("complete")

func run_case123(fault:String,stats:Dictionary)->void:
	var model=FaultModel123.new("war",stats,stats,123631)
	weak_models123.append(weakref(model))
	model.qa_fault123=fault;model.qa_fields123=fields123.duplicate()
	model.phase="charge";model.phase_time=0.0
	# Real production capture and both actual mounted Bodies; only fault hooks
	# differ. Wide separation avoids an unrelated impact before this boundary.
	for fighter in model.fighters:
		fighter.speed=210.0;fighter.boost=true;fighter.gait_moving=true
	for index in range(2):model._ensure_body115(index)
	if fault=="entry_counts":model.pair_dispatches123=1
	if fault=="entry_active":model.pair_active_task123=123456
	var start_clock=float(model.time_elapsed)
	model.step(DT)
	if model.qa_native_failure123:
		# OS.kill normally cannot return on success. If termination itself
		# fails, do not inspect or release a possibly worker-owned Model. The
		# mandatory external memory/time guard terminates this QA child.
		unsafe_model123=model
		write_report({"schema":"mounted-fault123-v1","status":"unsafe_native_join","complete":false,"passed":false,"case":fault,"real_wait_results":model.qa_real_waits123.duplicate(),"source_hashes":sources123,"scope":"Unexpected real join failure; no body snapshot, disposal, further fixture or pass claim. Production self-termination was invoked; external protected timeout remains the final boundary."})
		return
	var frozen=FrozenState123.new()
	var ended=frozen.capture123(model,fields123)
	require123(frozen.valid123,fault+": bounded complete production state capture")
	require123(model.qa_pair_calls123==1,fault+": entered actual pair path exactly once")
	var failed=fault!="normal"
	var dispatched=fault in ["normal","wait_invalid","wait_busy","completed_mismatch"]
	require123(model.qa_starts123==(1 if dispatched or fault=="start_rejected" else 0),fault+": dispatch entry count")
	require123(model.qa_waits123==(1 if dispatched else 0),fault+": one real wait per actual task")
	require123(model.qa_real_waits123==([OK] if dispatched else []),fault+": every actual task successfully joined before injection")
	require123(model.qa_task_ids123.size()==(1 if dispatched else 0),fault+": real task ID accounting")
	if dispatched:require123(int(model.qa_task_ids123[0])>=0,fault+": valid real task ID")
	require123(model.qa_pair_result123==(not failed),fault+": explicit pair result")
	require123(model.qa_applied123==0 and model.qa_finishes123==0 and model.result.is_empty(),fault+": no unrelated hit or outcome")
	var post_error_stable=true
	var after_stop_stable=true
	if failed:
		require123(model.qa_stops123.size()==1 and model.pair_wait_errors123==1,fault+": one persistent error")
		if model.qa_stops123.size()==1:
			require123(bool(model.qa_stops123[0].dispatched)==(dispatched or fault=="entry_active"),fault+": fatal/native-task boundary classified correctly")
			require123(not str(model.qa_stops123[0].message).is_empty(),fault+": actionable stop reason")
		require123(model.qa_published123.is_empty() and model.qa_detects123==0,fault+": no publication or contact evaluation after failure")
		require123(model.qa_snapshot_valid123,fault+": stop snapshot fully captured")
		after_stop_stable=ended==model.qa_stop_state123
		require123(after_stop_stable,fault+": no production mutation after stop boundary")
		if dispatched:
			require123(model.pair_active_task123==int(model.qa_task_ids123[0]),fault+": failed task identity preserved")
		else:
			require123(model.pair_active_task123==(123456 if fault=="entry_active" else -1),fault+": no synthetic task identity from undispatched rejection")
		var hook_counts=[model.qa_pair_calls123,model.qa_starts123,model.qa_waits123,model.qa_detects123,model.qa_applied123,model.qa_finishes123,model.qa_stops123.size(),model.qa_published123.size()]
		for delta in [DT,1.0/60.0,1.0/30.0]:
			model.step(delta)
			var next=FrozenState123.new();var now=next.capture123(model,fields123)
			post_error_stable=post_error_stable and next.valid123 and now==ended
			require123(next.valid123 and now==ended,fault+": later step preserves every production field and body exactly")
			require123(hook_counts==[model.qa_pair_calls123,model.qa_starts123,model.qa_waits123,model.qa_detects123,model.qa_applied123,model.qa_finishes123,model.qa_stops123.size(),model.qa_published123.size()],fault+": later step does not reenter callbacks")
	else:
		require123(model.qa_published123==[0,1] and model.qa_detects123==2,"normal: ordered publication then ordinary contact checks")
		require123(model.qa_stops123.is_empty() and contract123.scheduler_valid123(model),"normal: completed balanced scheduler without error")
	require123(model.events.is_empty() and model.phase=="charge",fault+": no result, turn or extra event after scheduler boundary")
	rows123.append({"case":fault,"dispatched":dispatched,"pair_result":model.qa_pair_result123,"real_wait_results":model.qa_real_waits123.duplicate(),"task_ids":model.qa_task_ids123.duplicate(),"published":model.qa_published123.duplicate(),"contact_checks":model.qa_detects123,"applied_contacts":model.qa_applied123,"finishes":model.qa_finishes123,"stops":model.qa_stops123.duplicate(true),"scheduler":contract123.scheduling123(model),"clock_before_step":start_clock,"clock_at_pair_entry":model.qa_entry_clock123,"clock_after_step":model.time_elapsed,"stop_to_return_exact":after_stop_stable,"future_steps_exact":post_error_stable,"snapshot_nodes":frozen.nodes123,"snapshot_bytes":ended.size()})
	model=null

func check_released123()->void:
	var alive=0
	for reference in weak_models123:
		if reference.get_ref()!=null:alive+=1
	require123(alive==0,"Completed QA fixtures release Model and worker callbacks")

func fingerprint123(path:String)->void:
	if sources123.size()>=512 or not FileAccess.file_exists(path):
		source_failed123=true;require123(false,"Missing or excessive source inventory: "+path);return
	var digest=FileAccess.get_sha256(path).to_lower()
	if digest.length()!=64:source_failed123=true;require123(false,"Cannot fingerprint: "+path);return
	sources123[path]=digest

func source_tree123(path:String,depth:int)->void:
	if depth>8:source_failed123=true;require123(false,"Source directory bound exceeded");return
	var directory=DirAccess.open(path)
	if directory==null:source_failed123=true;require123(false,"Missing source directory: "+path);return
	var children=directory.get_directories();children.sort()
	for child in children:
		if not child.begins_with("."):source_tree123(path.path_join(child),depth+1)
	var files=directory.get_files();files.sort()
	for file in files:
		if file.get_extension() in ["gd","json"]:fingerprint123(path.path_join(file))

func finish123(status:String)->void:
	check_released123()
	for path in sources123:require123(FileAccess.get_sha256(path).to_lower()==str(sources123[path]),"Source changed during regression: "+path)
	var complete=status=="complete" and rows123.size()==CASES123.size()
	var passed=complete and failures.is_empty()
	var report={"schema":"mounted-fault123-v1","status":status,"complete":complete,"passed":passed,"checks":checks123,"failures":failures,"missing_interface":missing123,"rows":rows123,"source_hashes":sources123,"production_fields":fields123,"tracked_models":weak_models123.size(),"scope":"Actual production step and pair hooks with seven bounded fixtures. Wait errors and completion mismatch are injected only after a successful real join. Production stop is overridden to record instead of terminate the QA process. Assert no mutation after the stop boundary, no publication/contact/result, and exact freeze across three subsequent steps. Does not roll back finite horse/clock/body work completed before the failure.","not_covered":["genuinely lost, blocked or faulted native worker","production OS.kill execution or process crash recovery","worker starvation or platform wait timeout","visual quality, human input, frame rate or game balance"]}
	if not write_report(report):quit(2);return
	contract123.mp_field_cache123.clear();contract123=null;weak_models123.clear()
	quit(0 if passed else (2 if status in ["source_error","not_integrated"] else 1))
