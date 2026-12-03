extends SceneTree
## Analytic target-frame diagnostic using real capture, muscle request and joint bounds.
## Independent synthetic bodies only: no integration, match outcome or visual claim.
const Model122=preload("res://scripts/core/joust_match.gd")
const Catalogue122=preload("res://scripts/core/catalogue.gd")
const TOLERANCE122=.00002
const EXPECTED_FIXTURES122=32
var report_path122=""
var model_path122=""
var manifest_path122=""
var mounted_factory122:Script
var proof122:Dictionary={}
var failures122:Array=[]
var rows122:Array=[]
var checks122=0

func _initialize()->void:call_deferred("run")

func check122(condition:bool,message:String)->void:
	checks122+=1
	if not condition and message not in failures122:failures122.append(message)

func source122(path:String)->Dictionary:
	return {"path":path,"sha256":FileAccess.get_sha256(path)}

func safe_candidate122(path:String)->bool:
	return path==path.simplify_path() and path.begins_with("E:/GALUMU/docs/development/logs/experience122-") and FileAccess.file_exists(path)

func verify_manifest122()->bool:
	if not safe_candidate122(model_path122) or not safe_candidate122(manifest_path122):return false
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(manifest_path122))
	if not manifest is Dictionary:return false
	var chosen:Dictionary={}
	var matches=0
	for relative in manifest.get("sources",{}):
		if str(relative)!=str(relative).simplify_path() or not str(relative).begins_with("game/"):return false
		if FileAccess.get_sha256("E:/GALUMU/"+str(relative))!=str(manifest.sources[relative]).to_lower():return false
	for entry in manifest.get("candidates",{}).values():
		if str(entry.get("model_path",""))==model_path122:chosen=entry;matches+=1
	if matches!=1:return false
	var checked:Dictionary={}
	for entry in chosen.get("files",{}).values():
		var path=str(entry.get("path",""))
		if not safe_candidate122(path):return false
		var sha=FileAccess.get_sha256(path)
		if sha.is_empty() or sha!=str(entry.get("sha256","")).to_lower():return false
		checked[path]=sha
	if not checked.has(model_path122):return false
	var model_script=load(model_path122) as Script
	if model_script==null:return false
	mounted_factory122=model_script.get_script_constant_map().get("MountedN122") as Script
	if mounted_factory122==null or not mounted_factory122.can_instantiate() or not checked.has(mounted_factory122.resource_path):return false
	proof122={"manifest":source122(manifest_path122),"sources":manifest.sources,"candidate_files":checked,"mounted":source122(mounted_factory122.resource_path)}
	return true

func run()->void:
	var arguments:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		for key in ["report","solver","input"]:
			if argument.begins_with("--"+key+"="):
				if arguments.has(key):push_error("HIP_TARGET122 duplicate argument");quit(2);return
				arguments[key]=argument.trim_prefix("--"+key+"=")
	report_path122=str(arguments.get("report",""));model_path122=str(arguments.get("solver",""));manifest_path122=str(arguments.get("input",""))
	var state=root.get_node_or_null("GameState")
	if report_path122.is_empty() or FileAccess.file_exists(report_path122) or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not verify_manifest122():push_error("HIP_TARGET122 invalid explicit candidate manifest");quit(2);return
	var kits={
		"starter":{"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"},
		"heavy":{"armor":"de_armor_5","helmet":"de_helmet_5","lance":"de_lance_stout_5","shield":"de_shield_5","horse":"horse_steady","caparison":"caparison_none","crest":"crest_bend"}}
	for kit in kits:
		for slot in kits[kit]:
			var item=Catalogue122.find(state.items,str(kits[kit][slot]))
			if item.is_empty() or str(item.get("slot",""))!=str(slot):check122(false,"Missing kit item");finish122();return
		var stats=Catalogue122.stats(state.items,kits[kit])
		for lean in [-1.0,0.0,.66,1.0]:
			for speed in [0.0,420.0]:
				for facing in [1,-1]:fixture122(str(kit),stats,lean,speed,facing)
	finish122()

func fixture122(kit:String,stats:Dictionary,lean:float,speed:float,facing:int)->void:
	var model=Model122.new("arena",stats,stats,122933)
	var value:Dictionary=model.fighters[0 if facing==1 else 1].duplicate(true)
	value.erase("_body_pose115")
	value.x=0.0;value.prev_x=0.0;value.lane_y=32.0*facing
	value.lean=lean;value.aim=-.08;value.guard=.43;value.guard_target=.43
	value.speed=speed;value.gait_phase=.7;value.gait_moving=speed>0.0
	value.pose_clock113=0.0;value.motion_drive=.25 if speed>0.0 else 0.0
	var targets:Dictionary=Model122.physical_targets115(value)
	var reference=Model122.Mounted115.new()
	var candidate=mounted_factory122.new()
	reference.initialize(value,targets);candidate.initialize(value,targets)
	reference._muscles(value,targets);candidate._muscles(value,targets)
	var support:Dictionary=reference._support(targets,targets,value)
	var desired_hip=float(support.pelvis_angle)
	check122(absf(desired_hip-lean*.14*facing)<TOLERANCE122,"Unexpected production pelvis request")
	check122(reference.body.motor_torque115==candidate.body.motor_torque115,"Candidate changed motor limits")
	check122(reference.body.targets.size()==candidate.body.targets.size(),"Candidate changed target schema")
	for key in reference.body.targets:
		if key not in ["near_hip","far_hip"]:check122(reference.body.targets[key]==candidate.body.targets.get(key),"Non-hip muscle request changed: "+str(key))
	# A third real Body supplies the exact joint-angle reader. We author an
	# isolated geometric fixture at the intended pelvis angle with original
	# world-space thigh/shin directions; this is NOT a simulated riding pose.
	var probe=Model122.Mounted115.Body.new()
	probe.build(reference.captured.data.duplicate(true))
	check122(probe.pelvis_down0.distance_to(Vector2.DOWN)<TOLERANCE122,"Capture pelvis axis was not upright")
	probe.pelvis_theta=desired_hip
	var joints:Dictionary={}
	for side in ["near","far"]:
		var leg:Dictionary=targets.legs[side]
		var upper=Vector2(leg.knee)-Vector2(leg.hip)
		var lower=Vector2(leg.ankle)-Vector2(leg.knee)
		var knee:int=probe.KNEE_N if side=="near" else probe.KNEE_F
		var ankle:int=probe.ANKLE_N if side=="near" else probe.ANKLE_F
		probe.p[knee]=probe.anchor("hip_n" if side=="near" else "hip_f")+upper
		probe.p[ankle]=probe.p[knee]+lower
		var name=side+"_hip"
		var expected=probe.flex(name)
		var baseline=float(reference.body.targets[name])
		var fixed=float(candidate.body.targets[name])
		var old_error=wrapf(baseline-expected,-PI,PI)
		var new_error=wrapf(fixed-expected,-PI,PI)
		check122(absf(old_error+lean*.14)<TOLERANCE122,"Baseline error is not the omitted pelvis reference")
		check122(absf(new_error)<TOLERANCE122,"Candidate hip request misses intended world thigh")
		if lean==0.0:check122(baseline==fixed,"Zero-lean request changed")
		var registered:Dictionary={}
		for joint in candidate.body.joints:
			if str(joint.name)==name:registered=joint;break
		check122(not registered.is_empty(),"Missing actual hip joint")
		if registered.is_empty():continue
		var limited=float(candidate.body.target_flex(registered))
		check122(absf(wrapf(limited-fixed,-PI,PI))<TOLERANCE122,"Candidate target is outside existing anatomical limits")
		check122(absf(wrapf(probe.flex(side+"_knee")-float(candidate.body.targets[side+"_knee"]),-PI,PI))<TOLERANCE122,"Fixture changed knee relative geometry")
		joints[side]={"expected_from_actual_body_reader":expected,"baseline_requested":baseline,"candidate_requested":fixed,"baseline_error":old_error,"candidate_error":new_error,"limited_candidate":limited,"lo":registered.lo,"hi":registered.hi,"muscle_tone":candidate.body.targets[name+"_tone"]}
	rows122.append({"kit":kit,"lean":lean,"speed":speed,"facing":facing,"desired_hip_world":desired_hip,"joints":joints})

func finish122()->void:
	check122(rows122.size()==EXPECTED_FIXTURES122,"Not all hip fixtures completed")
	var output=FileAccess.open(report_path122,FileAccess.WRITE)
	if output==null:push_error("HIP_TARGET122 cannot write report");quit(2);return
	output.store_string(JSON.stringify({"passed":failures122.is_empty(),"failures":failures122,"checks":checks122,"completed_fixtures":rows122.size(),"expected_fixtures":EXPECTED_FIXTURES122,"rows":rows122,"provenance":proof122,
		"sources":[source122("res://tests/test_experience122_hip_target.gd"),source122("res://scripts/core/mounted_body115.gd"),source122("res://scripts/visual/rider_body114.gd"),source122("res://scripts/core/rider_rig115.gd")],
		"scope":"Analytic target registration using actual independent Mounted._muscles, Body.flex and real registered joint limits; 2 kits x4 leans x2 speeds x2 facings. No Body.step, opponent, natural posture, hit outcome, GPU or human acceptance. Baseline mismatch is expected and measured, not an intentionally failed regression."},"\t"))
	output.close();print("HIP_TARGET122 fixtures=",rows122.size()," failures=",failures122)
	quit(0 if failures122.is_empty() else 1)
