extends "res://tests/test_experience123_aim_limits.gd"
## Portable production regression. The original fixture/480-step loop is inherited.
## Overrides the candidate-only verifier/run: no C0 folder, historical report,
## absolute repository path or release-specific source hash is required/read.

func verify123()->bool:
	var production_script:Script=load("res://scripts/core/joust_match.gd")
	if production_script==null or production_script!=Model123 or not production_script.can_instantiate():return false
	if production_script.resource_path!="res://scripts/core/joust_match.gd":return false
	var methods:Dictionary={}
	for method in production_script.get_script_method_list():methods[str(method.name)]=true
	for name in ["step","set_controls","aim_for_height122","aim_command_limits123"]:
		if not methods.has(name):return false
	var mounted:Variant=production_script.get_script_constant_map().get("Mounted115")
	if not mounted is Script or mounted.resource_path!="res://scripts/core/mounted_body115.gd" or not mounted.can_instantiate():return false
	var body:Variant=mounted.get_script_constant_map().get("Body")
	if not body is Script or body.resource_path!="res://scripts/visual/rider_body114.gd" or not body.can_instantiate():return false
	# Evidence records current files; these are observations, not pinned hashes.
	var sources:Dictionary={}
	for path in ["res://scripts/core/joust_match.gd","res://scripts/core/lance_load152.gd","res://scripts/core/mounted_body115.gd","res://scripts/visual/rider_body114.gd",
		"res://scripts/core/catalogue.gd","res://scripts/core/rider_rig115.gd","res://scripts/core/horse_condition.gd",
		"res://scripts/core/rider_condition.gd","res://scripts/core/shield_geometry.gd","res://scripts/visual/horse_gait.gd",
		"res://tests/test_experience123_aim_limits.gd",get_script().resource_path]:
		var sha=FileAccess.get_sha256(path)
		if sha.is_empty():return false
		sources[path]=sha
	factories123={"candidate":production_script}
	proof123={"mode":"portable_production_rules","actual_model_path":production_script.resource_path,
		"mounted_path":mounted.resource_path,"body_path":body.resource_path,"current_sources":sources,
		"source_hashes_are_observed_not_release_pins":true,"historical_evidence_required":false,
		"scope":"Current repository production Model/Mounted/Body. No frozen candidate or historical log is loaded."}
	return true

func run()->void:
	var found_report=false
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):
			if found_report:push_error("AIM_RULES123 duplicate report argument");quit(2);return
			found_report=true
			report123=argument.trim_prefix("--report=").replace("\\","/")
		elif argument.begins_with("--input=") or argument.begins_with("--solver="):
			push_error("AIM_RULES123 uses production only; candidate arguments are unsupported");quit(2);return
	var state=root.get_node_or_null("GameState")
	if not found_report or report123.is_empty() or not report123.is_absolute_path() or report123!=report123.simplify_path() or FileAccess.file_exists(report123):quit(2);return
	if state==null or not str(state.save_path).contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not verify123():push_error("AIM_RULES123 production factory/API verification failed");quit(2);return
	var kit={"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"}
	for slot in kit:
		var item=Catalogue123.find(state.items,str(kit[slot]))
		if item.is_empty() or str(item.get("slot",""))!=str(slot):push_error("AIM_RULES123 missing fixture equipment");quit(2);return
	var stats=Catalogue123.stats(state.items,kit)
	catalogue_mapping123(state.items)
	var results:Dictionary={}
	for config in CASES123:
		var row=fixture123("candidate",config,stats)
		rows123.append(row);results[str(config.id)]=row
		print("AIM_RULES123 ",config.id," complete; failures=",failures123.size())
		await process_frame
	check123(rows123.size()==11 and results.size()==11,"Production control fixture set incomplete")
	for edge in ["upper","lower"]:
		var full:Dictionary=results[edge+"_height"]
		var broken:Dictionary=results[edge+"_broken"]
		for side in range(2):
			for field in ["aim","aim_rate","arm","stability"]:
				check123(absf(float(full.final[side][field])-float(broken.final[side][field]))<.0001,"Fracture changed control response: "+str([edge,side,field]))
	var output=FileAccess.open(report123,FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify({"passed":failures123.is_empty(),"failures":failures123,"checks":checks123,"proof":proof123,
		"script_sha256":FileAccess.get_sha256(get_script().resource_path),"fixtures":rows123.size(),"sides_per_fixture":2,
		"ticks_per_fixture":TICKS123,"physical_limits":[PHYSICAL_LIMITS123.x,PHYSICAL_LIMITS123.y],"equipment":kit,"stats":stats,
		"rows":rows123,"catalogue_mapping":catalogue123,"catalogue_mapping_rows":catalogue123.size(),
		"scope":"Portable protected headless regression of current production. Eleven original natural 480-step runs, two riders each: actual height/direct input, common physical limits, finite gun/shield movement, full/stub response, natural countdown and catalogue mapping. No historical files, candidate substitution, direct aim assignment, GPU, OS input, human or whole-game fairness claim. Catalogue rows are equipment mappings, not matches."},"\t"))
	output.close()
	print("AIM_RULES123 ","PASS" if failures123.is_empty() else "FAIL",": natural fixtures=",rows123.size()," equipment mappings=",catalogue123.size())
	quit(0 if failures123.is_empty() else 1)
