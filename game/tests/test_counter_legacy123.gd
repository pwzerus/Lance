extends "res://tests/test_strategy122.gd"
## Integrated C14 replication of the unchanged E1 sustained/sustained screen.
## Only provenance and absolute-side summaries are added. Parent simulation,
## delayed controllers, seeded mapping, assertions and terminal tail are inherited.
const FIRST_SEED123=122000
const TOTAL_PAIRS123=50
const MAX_PAIRS_PER_BATCH123=8
const BASELINE_COMMIT123="b3f27a865c3dcffc6a877f90af44257bfbc2e0f0"
const PINNED_NORMALIZED123={
	"res://tests/test_strategy122.gd":"45e0f44657b2aadedde7de774d60196649a22e7a736f2c726f5344bb236bebab",
	"res://scripts/core/joust_match.gd":"cc70a9dd37d7c4c2ab4d2c7237075d6390b27c6dd531e73cb36c2ebdbaaaf4c9",
	"res://scripts/core/mounted_body115.gd":"5a010fc69b611c5f9b0ba31560381ba3b8b78b5ea7c6baa48bbea84fd427c607",
	"res://scripts/visual/rider_body114.gd":"ff28432851b315168f2375782a578a7ee41e23d34b288f52dc08ebb903db1fac",
	"res://scripts/core/rider_rig115.gd":"3ab9dfc5b3a8da46b8e9f390a721833a703165a192a322c77226ee21eb2d82c6",
	"res://scripts/visual/fallen_rider.gd":"9ed80399ca34d43a439caa92842f577da426a2d5da48f81eb32e2535b6614be6"}
const REQUIRED_TEXT123={"strategies":"sustained","reference-policy":"sustained","mode":"war",
	"target":"balanced","kit":"balanced","guard":"adaptive","after-contact":"hold","phase-pairs":"alternating"}
const REQUIRED_NUMBER123={"cadence":.30,"delay":.25,"threshold":1500.0,"max-seconds":90.0}
var source_capture123:Dictionary={}
var batch_first123=0
var batch_pairs123=0

func _initialize()->void:
	if not verify_entry123():
		push_error("COUNTER123 source, factory or bounded E1 protocol verification failed")
		quit(2);return
	call_deferred("run")

func collect_sources123(folder:String,paths:Array[String])->bool:
	var directory=DirAccess.open(folder)
	if directory==null:return false
	var files=directory.get_files();files.sort()
	for name in files:
		if name.get_extension() in ["gd","json"]:paths.append(folder.path_join(name))
	var directories=directory.get_directories();directories.sort()
	for name in directories:
		if not collect_sources123(folder.path_join(name),paths):return false
	return true

func capture_sources123()->Dictionary:
	var paths:Array[String]=["res://project.godot","res://tests/test_strategy122.gd",get_script().resource_path]
	if not collect_sources123("res://scripts",paths) or not collect_sources123("res://data",paths):return {}
	paths.sort()
	var result:Dictionary={}
	for path in paths:
		var sha=FileAccess.get_sha256(path)
		if sha.is_empty():return {}
		result[path]=sha
	return result

func verify_entry123()->bool:
	var args:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		if argument in ["--test-profile","--first-pass-screen"]:
			if args.has(argument):return false
			args[argument]=true;continue
		if not argument.begins_with("--") or not "=" in argument:return false
		var split=argument.find("=")
		var key=argument.substr(2,split-2)
		if args.has(key):return false
		if key not in ["report","first-seed","cases"] and not REQUIRED_TEXT123.has(key) and not REQUIRED_NUMBER123.has(key):return false
		args[key]=argument.substr(split+1)
	for required in ["--test-profile","--first-pass-screen","report","first-seed","cases"]:
		if not args.has(required):return false
	for key in REQUIRED_TEXT123:
		if args.get(key)!=REQUIRED_TEXT123[key]:return false
	for key in REQUIRED_NUMBER123:
		if not args.has(key) or not str(args[key]).is_valid_float():return false
		if float(args[key])!=float(REQUIRED_NUMBER123[key]):return false
	if not str(args["first-seed"]).is_valid_int() or not str(args.cases).is_valid_int():return false
	batch_first123=int(args["first-seed"]);batch_pairs123=int(args.cases)
	if batch_pairs123<1 or batch_pairs123>MAX_PAIRS_PER_BATCH123:return false
	if batch_first123<FIRST_SEED123 or batch_first123+batch_pairs123>FIRST_SEED123+TOTAL_PAIRS123:return false
	var path=str(args.report).replace("\\","/")
	if not path.is_absolute_path() or path!=path.simplify_path() or FileAccess.file_exists(path):return false
	# File content is frozen independently of platform line endings. Actual raw
	# hashes of every production script/data file are also captured for batch joins.
	for resource in PINNED_NORMALIZED123:
		if FileAccess.get_file_as_string(resource).replace("\r\n","\n").sha256_text()!=PINNED_NORMALIZED123[resource]:return false
	var formal:Script=load("res://scripts/core/joust_match.gd")
	if formal==null or formal!=Model or not formal.can_instantiate():return false
	var mounted:Variant=formal.get_script_constant_map().get("Mounted115")
	if not mounted is Script or mounted.resource_path!="res://scripts/core/mounted_body115.gd" or not mounted.can_instantiate():return false
	var body:Variant=mounted.get_script_constant_map().get("Body")
	if not body is Script or body.resource_path!="res://scripts/visual/rider_body114.gd" or not body.can_instantiate():return false
	source_capture123=capture_sources123()
	return not source_capture123.is_empty()

func outcome_bins123()->Dictionary:
	return {"side0_wins":0,"side1_wins":0,"draws":0,"undecided":0,"timeouts":0,"physical_configs":0}

func add_outcome123(bins:Dictionary,row:Dictionary)->void:
	bins.physical_configs+=1
	if bool(row.timeout):bins.timeouts+=1
	if not bool(row.full_match_complete):bins.undecided+=1;return
	match int(row.result.get("winner",-2)):
		0:bins.side0_wins+=1
		1:bins.side1_wins+=1
		-1:bins.draws+=1
		_:check(false,"COUNTER123 terminal result has no absolute winner")

func contact_bins123()->Dictionary:
	return {"recorded_hits":0,"no_hit_configs":0,"solid_hits":0,"glances":0,"actual_zones":{},"shield_regions":{},
		"damage_inflicted":0.0,"shield_loss_inflicted":0.0,"first_hit_emit_times":[]}

func absolute_summary123(rows:Array)->Dictionary:
	var groups:Dictionary={}
	for row in rows:
		var key=str(row.seed)
		if not groups.has(key):groups[key]={}
		check(not groups[key].has(str(row.side)),"COUNTER123 duplicate seed/role record: "+key)
		groups[key][str(row.side)]=row
	var result={"role_records":rows.size(),"completed_physical_pairs":0,"pending_seeds":[],"absolute_outcomes":outcome_bins123(),
		"by_requested_target":{},"by_armour":{},"by_gait":{},"contacts_by_absolute_side":[contact_bins123(),contact_bins123()],
		"first_hit_order":{"side0_first":0,"side1_first":0,"same_emission_tick":0,"neither":0},"pairs":[],
		"interpretation":"Two role records with identical policies represent one physical configuration. Absolute winner comes only from natural result.winner. Nonterminal first-pass results remain undecided. Identity verifies labels, not fairness. Requested head/body/shield differs from actual hit zone. Event emission timing is not sub-tick contact time. No post-hoc fairness threshold."}
	var keys=groups.keys();keys.sort()
	for key in keys:
		var pair:Dictionary=groups[key]
		if not pair.has("0") or not pair.has("1"):result.pending_seeds.append(int(key));continue
		var left:Dictionary=pair["0"];var right:Dictionary=pair["1"]
		var identity=left.result==right.result and absolute_events(left)==absolute_events(right)
		check(identity,"COUNTER123 absolute-side summary encountered unequal same-policy pair: "+key)
		for field in ["phase_swapped","target","kit","aim_error_pixels","command_start_offset","complete","complete_pass","full_match_complete","timeout","initial_phases"]:
			check(left[field]==right[field],"COUNTER123 pairing field mismatch: "+key+"/"+field)
		result.completed_physical_pairs+=1
		add_outcome123(result.absolute_outcomes,left)
		for grouping in [["by_requested_target",str(left.target)],["by_armour",str(left.kit)],["by_gait","swapped" if bool(left.phase_swapped) else "original"]]:
			if not result[grouping[0]].has(grouping[1]):result[grouping[0]][grouping[1]]=outcome_bins123()
			add_outcome123(result[grouping[0]][grouping[1]],left)
		var first:Array=[{},{}]
		for event in left.events:
			if str(event.get("type",""))!="hit":continue
			var attacker=int(event.get("attacker",-1))
			check(attacker in [0,1],"COUNTER123 natural hit lacks absolute attacker")
			if attacker not in [0,1]:continue
			var data:Dictionary=result.contacts_by_absolute_side[attacker]
			data.recorded_hits+=1
			var zone=str(event.get("zone","unknown"))
			data.actual_zones[zone]=int(data.actual_zones.get(zone,0))+1
			if zone=="shield":
				var region=str(event.get("shield_region","unknown"))
				data.shield_regions[region]=int(data.shield_regions.get(region,0))+1
			if bool(event.get("glanced",false)):data.glances+=1
			else:data.solid_hits+=1
			data.damage_inflicted+=maxf(0.0,float(event.get("defender_hp_before",0.0))-float(event.get("defender_hp_after",0.0)))
			data.shield_loss_inflicted+=maxf(0.0,float(event.get("shield_before",0.0))-float(event.get("shield_after",0.0)))
			if first[attacker].is_empty():
				first[attacker]={"emission_time":event.simulation_time,"zone":zone,"shield_region":event.get("shield_region",""),
					"glanced":event.get("glanced",false),"impulse":event.get("impulse",0.0),"speed":event.get("speed",0.0)}
				data.first_hit_emit_times.append(float(event.simulation_time))
		for side in range(2):
			if first[side].is_empty():result.contacts_by_absolute_side[side].no_hit_configs+=1
		var first_order="neither"
		if not first[0].is_empty() and not first[1].is_empty():
			var delta=float(first[0].emission_time)-float(first[1].emission_time)
			first_order="same_emission_tick" if delta==0.0 else "side0_first" if delta<0.0 else "side1_first"
		elif not first[0].is_empty():first_order="side0_first"
		elif not first[1].is_empty():first_order="side1_first"
		result.first_hit_order[first_order]+=1
		result.pairs.append({"seed":left.seed,"requested_target":left.target,"kit":left.kit,"phase_swapped":left.phase_swapped,
			"same_policy_identity":identity,"complete":left.complete,"full_match_complete":left.full_match_complete,"timeout":left.timeout,
			"absolute_winner":int(left.result.get("winner",-2)) if bool(left.full_match_complete) else -2,
			"natural_result":left.result.duplicate(true),"first_actual_hits":first,"first_hit_order":first_order,
			"side0_final":left.trial.duplicate(true),"side1_final":left.reference.duplicate(true)})
	return result

func write_report(report:Dictionary)->bool:
	report.source_sha256=source_capture123
	report.replication123={"protocol":"experience123_e1_sustained_replication_c14_legacy_v2","baseline_commit":BASELINE_COMMIT123,
		"source_pins_normalized":PINNED_NORMALIZED123,"formal_model":"res://scripts/core/joust_match.gd",
		"formal_mounted":"res://scripts/core/mounted_body115.gd","formal_body":"res://scripts/visual/rider_body114.gd",
		"registered_first_seed":FIRST_SEED123,"registered_last_seed":FIRST_SEED123+TOTAL_PAIRS123-1,"registered_unique_pairs":TOTAL_PAIRS123,
		"batch_first_seed":batch_first123,"batch_pairs":batch_pairs123,"max_batch_trials":MAX_PAIRS_PER_BATCH123*2,
		"scope":"Unchanged inherited EXPERIENCE122 strategy run/controller/simulation. E1 sustained/sustained only; balanced targets/armour and alternating gait. Adds provenance and deduplicated absolute-side summaries; no candidate, AI, rendered, OS-input, human or overall counterplay acceptance claim."}
	report.absolute_fairness123=absolute_summary123(report.get("rows",[]))
	if bool(report.get("complete",false)):
		var final_sources=capture_sources123()
		report.source_sha256_after=final_sources
		check(not final_sources.is_empty() and final_sources==source_capture123,"COUNTER123 source changed during batch")
		check(report.rows.size()==batch_pairs123*2,"COUNTER123 incomplete role record count")
		check(report.same_policy_checks.size()==batch_pairs123,"COUNTER123 incomplete original identity checks")
		check(report.absolute_fairness123.completed_physical_pairs==batch_pairs123 and report.absolute_fairness123.pending_seeds.is_empty(),"COUNTER123 incomplete physical pairs")
		report.passed=failures.is_empty()
	return super.write_report(report)
