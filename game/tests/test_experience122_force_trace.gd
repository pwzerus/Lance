extends "res://tests/test_experience122_support_trace.gd"
## Streams the marked, observation-only O solver's CURRENT tick records.
## Parent controller, factory proof, full result and first-hit stopping stay intact.
var force_records122=0
var force_body_steps122=0
var force_dropped122=0
var force_peak122=0
var force_body_hashes122:Dictionary={}

func run()->void:
	var selected=""
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--solver="):selected=argument.trim_prefix("--solver=")
	check(selected in ["E:/GALUMU/docs/development/logs/experience122-force-observer/O/model_E.gd","E:/GALUMU/docs/development/logs/experience122-force-observer/O/model_L.gd"],"Force trace requires a declared O observer model")
	if not failures.is_empty():print(failures);quit(2);return
	await super.run()

func simulate(stats:Dictionary,seed_value:int,side:int,swapped:bool,policy:String,target:String)->Dictionary:
	force_records122=0;force_body_steps122=0;force_dropped122=0;force_peak122=0
	var row=super.simulate(stats,seed_value,side,swapped,policy,target)
	check(force_records122>0,"No bounded solver observation was recorded")
	check(force_dropped122==0,"Solver observer record bound was exceeded")
	row.force_trace122={"records":force_records122,"observed_body_steps":force_body_steps122,
		"dropped":force_dropped122,"peak_records_per_body_step":force_peak122,
		"windows_body_age":[[2.70,3.10],[6.90,7.60]],"record_limit_per_body_step":512,
		"storage":"Within the same streamed support JSONL frames, fighters[index].force_solver122.records. No separate full-history solver array."}
	return row

func support_fighter122(model:JoustMatch,index:int)->Dictionary:
	var result=super.support_fighter122(model,index)
	if not bool(result.body_initialized):return result
	var body=model.bodies115[index].body
	var records:Variant=body.get("observer_records122")
	check(records is Array,"Selected solver has no explicit observer fields")
	if not records is Array:return result
	var dropped=int(body.get("observer_dropped122"))
	force_dropped122+=dropped
	force_peak122=maxi(force_peak122,records.size())
	if not records.is_empty():
		force_records122+=records.size();force_body_steps122+=1
		var script_path:String=body.get_script().resource_path
		if not force_body_hashes122.has(script_path):force_body_hashes122[script_path]=FileAccess.get_sha256(script_path)
		# The inherited caller serializes this one frame synchronously before
		# the next Model.step; Body replaces its array at the next step start.
		result.force_solver122={"body_age":body.age,"model_time":model.time_elapsed,
			"h":float(body.get("observer_h122")),"dt":float(body.get("observer_dt122")),
			"dropped":dropped,"body_script_sha256":force_body_hashes122[script_path],"records":records}
	return result

func write_report(report:Dictionary)->bool:
	report.force_observer122={"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_force_trace.gd"),
		"support_driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_support_trace.gd"),
		"windows_body_age":[[2.70,3.10],[6.90,7.60]],"record_limit_per_body_step":512,
		"scope":"Read-only marked hooks, no modified force expressions. Per-sweep root/hip stages, actual seat/iron corrections, brace gate/request/applied correction and hip/spine motor requests. Compare full natural outcomes AND original support fields to E/L controls before causal interpretation.",
		"units":"Seat normal/tangent multiplier is a POSITION constraint multiplier in kg*px; its angle increment is radians. Hip/spine cap is a POSITION multiplier in kg*px^2 derived from torque*h*motor_h. Brace torque is kg*px^2/s^2 with actual angle increment recorded. Do not label position multipliers as measured momentum/impact energy. Relative rates use current constrained trajectory over h, not stale stored angular velocity.",
		"contact_scope":"fresh_seat_contacts counts successful seat projections in this exact mounted-contact call; latched_saddle is original whole-tick cumulative flag. Hooks preserve both semantics and do not change the gate.",
		"timing_scope":"Windows use actual Body.age. Each sidecar retains model_time and body_age, including first-hit cutoff. Observer allocation/serialization overhead is excluded from performance conclusions. No GPU or human-play claim."}
	return super.write_report(report)
