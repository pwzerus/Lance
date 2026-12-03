extends SceneTree
## Rigid whole-body rotation observability on real captured bodies. No full-body step,
## authored riding outcome, GPU claim or duplicate implementation of the PD formula.
const Model122=preload("res://scripts/core/joust_match.gd")
const Catalogue122=preload("res://scripts/core/catalogue.gd")
const BASE122="E:/GALUMU/docs/development/logs/experience122-mirror-candidates/U/"
const MANIFEST_SHA122="72ac7bd944707cc0b6267610b91f7919719b2a6e19e492b0253a513edbc8d74f"
const EPS122=.0000004
var candidate_body122:Script
var capture122:Dictionary={}
var report_path122=""
var proof122:Dictionary={}
var rows122:Array=[]
var failures122:Array=[]
var checks122=0

func _initialize()->void:call_deferred("run")

func check122(value:bool,message:String)->void:
	checks122+=1
	if not value and message not in failures122:failures122.append(message)

func verify122(solver:String,manifest_path:String)->bool:
	if solver!=BASE122+"match_U.gd" or manifest_path!=BASE122+"manifest.json":return false
	if FileAccess.get_sha256(manifest_path)!=MANIFEST_SHA122:return false
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(manifest_path))
	if not manifest is Dictionary:return false
	var files:Dictionary={};var matches=0
	for relative in manifest.get("sources",{}):
		if str(relative)!=str(relative).simplify_path() or not str(relative).begins_with("game/"):return false
		if FileAccess.get_sha256("E:/GALUMU/"+str(relative))!=str(manifest.sources[relative]).to_lower():return false
	for entry in manifest.get("candidates",{}).values():
		if str(entry.get("model_path",""))!=solver:continue
		matches+=1
		for file in entry.get("files",{}).values():
			var path=str(file.get("path",""))
			if path!=path.simplify_path() or not path.begins_with(BASE122):return false
			var actual=FileAccess.get_sha256(path)
			if actual.is_empty() or actual!=str(file.get("sha256","")).to_lower():return false
			files[path]=actual
	if matches!=1 or not files.has(solver):return false
	var model_script=load(solver) as Script
	if model_script==null:return false
	var mounted_script=model_script.get_script_constant_map().get("MountedU122") as Script
	if mounted_script==null or not files.has(mounted_script.resource_path):return false
	candidate_body122=mounted_script.get_script_constant_map().get("Body") as Script
	if candidate_body122==null or not candidate_body122.can_instantiate() or not files.has(candidate_body122.resource_path):return false
	proof122={"manifest_path":manifest_path,"manifest_sha256":MANIFEST_SHA122,"sources":manifest.sources,"candidate_files":files}
	return true

func run()->void:
	var args:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		for key in ["report","solver","input"]:
			if argument.begins_with("--"+key+"="):
				if args.has(key):push_error("TORSO_SENSE122 duplicate argument");quit(2);return
				args[key]=argument.trim_prefix("--"+key+"=")
	report_path122=str(args.get("report",""))
	var state=root.get_node_or_null("GameState")
	if report_path122.is_empty() or FileAccess.file_exists(report_path122) or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not verify122(str(args.get("solver","")),str(args.get("input",""))):push_error("TORSO_SENSE122 frozen proof failed");quit(2);return
	var kit={"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"}
	var stats=Catalogue122.stats(state.items,kit)
	var model=Model122.new("arena",stats,stats,122974)
	for facing in [1,-1]:
		var mounted=Model122.Mounted115.new()
		var fighter:Dictionary=model.fighters[0 if facing==1 else 1].duplicate(true)
		mounted.initialize(fighter,Model122.physical_targets115(fighter))
		capture122=mounted.captured.data.duplicate(true)
		for strength in [.25,1.0]:
			for h in [1.0/240.0,1.0/120.0]:
				for sweeps in [2,5]:
					for turn in [-.18,0.0,.18]:probe122(facing,strength,h,h/sweeps,turn)
	finish122()

func centre122(body)->Vector2:
	var total:float=body.mass+body.pelvis_mass
	var centre:Vector2=body.x*body.mass+body.pelvis_x*body.pelvis_mass
	for i in range(body.p.size()):
		total+=1.0/body.inv_mass[i];centre+=body.p[i]/body.inv_mass[i]
	return centre/total

func execute122(mode:String,strength:float,h:float,motor_h:float,turn:float)->Dictionary:
	var body=Model122.Mounted115.Body.new() if mode=="baseline" else candidate_body122.new()
	body.build(capture122.duplicate(true))
	var world_goal:float=body.down_axis().angle()
	var relative_goal:float=body.spine_flex()
	var joint_before:Array=[]
	for joint in body.fast_joints115:joint_before.append(body.flex(joint.name))
	# Recentre the entire captured body, then rotate BOTH rigid roots and all
	# particles by the same angle. No isolated bending of a limb or spine.
	var centre:Vector2=centre122(body)
	body.x=(body.x-centre).rotated(turn);body.pelvis_x=(body.pelvis_x-centre).rotated(turn)
	body.theta+=turn;body.pelvis_theta+=turn
	for i in range(body.p.size()):body.p[i]=(body.p[i]-centre).rotated(turn)
	body.shield_theta115+=turn
	for key in body.feet115:body.feet115[key].angle=float(body.feet115[key].angle)+turn
	body.x_prev=body.x;body.pelvis_prev=body.pelvis_x;body.theta_prev=body.theta;body.pelvis_theta_prev=body.pelvis_theta
	body.prev=body.p.duplicate()
	var actual:float=body.spine_flex()
	check122(absf(wrapf(actual-relative_goal,-PI,PI))<.000002,"Rigid rotation changed relative spine shape")
	for index in range(body.fast_joints115.size()):
		check122(absf(wrapf(body.flex(body.fast_joints115[index].name)-joint_before[index],-PI,PI))<.000003,"Rigid rotation changed relative limb shape")
	check122(actual>-.30 and actual<.66,"Capture outside passive-free spine envelope")
	body.tone=strength;body.targets={"spine":relative_goal,"spine_tone":1.0,"torso_world_angle122":world_goal}
	if mode!="baseline":body.mounted_torso_control122=mode!="free"
	if mode=="missing":body.targets.erase("torso_world_angle122")
	if mode=="unconscious":body.conscious=false
	var old_x:Vector2=body.x;var old_hip_x:Vector2=body.pelvis_x;var old_p:PackedVector2Array=body.p.duplicate()
	var old_theta:float=body.theta;var old_hip:float=body.pelvis_theta;var old_com:Vector2=centre122(body)
	body._spine_constraint115(h,actual,motor_h)
	var chest_delta:float=body.theta-old_theta;var hip_delta:float=body.pelvis_theta-old_hip
	check122(body.x==old_x and body.pelvis_x==old_hip_x and body.p==old_p,"Attitude feedback translated body or particles")
	check122(centre122(body)==old_com,"Attitude feedback changed modelled centre of mass")
	check122(absf(body.inertia*chest_delta+body.pelvis_inertia*hip_delta)<.0000001,"Attitude feedback applied net external angular correction")
	check122(absf(chest_delta*body.inertia)<=float(body.motor_torque115.spine)*h*motor_h*strength+.000001,"Original finite torque budget exceeded")
	check122(absf(body.spine_flex()-actual)<=body.SPINE_RATE115*motor_h+EPS122,"Original active spine speed cap exceeded")
	return {"mode":mode,"theta":body.theta,"pelvis_theta":body.pelvis_theta,"chest_delta":chest_delta,"hip_delta":hip_delta,
		"relative_before":actual,"relative_after":body.spine_flex(),"old_world_error":wrapf(world_goal-(body.down_axis().angle()-chest_delta),-PI,PI),
		"new_world_error":wrapf(world_goal-body.down_axis().angle(),-PI,PI),"torque_cap":body.motor_torque115.spine}

func probe122(facing:int,strength:float,h:float,motor_h:float,turn:float)->void:
	var baseline=execute122("baseline",strength,h,motor_h,turn)
	var candidate=execute122("mounted",strength,h,motor_h,turn)
	var controls:Array=[]
	for mode in ["free","missing","unconscious"]:
		var control=execute122(mode,strength,h,motor_h,turn)
		check122(control.theta==baseline.theta and control.pelvis_theta==baseline.pelvis_theta,"Inactive/free branch differs from original")
		controls.append(control)
	check122(absf(baseline.chest_delta)<EPS122 and absf(baseline.hip_delta)<EPS122,"Original relative pose motor detected rigid whole-body turn")
	if turn==0.0:
		check122(absf(candidate.chest_delta)<EPS122 and absf(candidate.hip_delta)<EPS122,"Aligned captured body acquired a new turn")
	else:
		check122(candidate.chest_delta*turn<0.0,"Mounted torso feedback did not oppose actual torso tilt")
		check122(candidate.hip_delta*turn>0.0,"Pelvis did not receive the opposing internal reaction")
		check122(absf(candidate.new_world_error)<absf(candidate.old_world_error),"Finite local torque did not reduce torso error")
	rows122.append({"facing":facing,"strength":strength,"h":h,"motor_h":motor_h,"rigid_world_turn":turn,"baseline":baseline,"candidate":candidate,"controls":controls})

func finish122()->void:
	check122(rows122.size()==48,"Not all 48 whole-body rotation fixtures completed")
	var file=FileAccess.open(report_path122,FileAccess.WRITE)
	if file==null:push_error("TORSO_SENSE122 cannot save report");quit(2);return
	file.store_string(JSON.stringify({"passed":failures122.is_empty(),"failures":failures122,"checks":checks122,"rows":rows122,"completed":rows122.size(),"provenance":proof122,
		"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_torso_sensing.gd"),
		"scope":"48 independent real-capture rigid-rotation fixtures: both facings, strengths, h and sweep shares. All relative joint shapes unchanged; legacy spine does not sense overall turn, U produces finite reciprocal chest/pelvis response. Mass positions unchanged, inertia-weighted angular correction cancels to first order, original force/rate bounds retained. Free/missing/unconscious branches equal legacy. No full Body.step, external support simulation, balance recovery or visual/feel claim."},"\t"))
	file.close();print("TORSO_SENSE122 rows=",rows122.size()," failures=",failures122)
	quit(0 if failures122.is_empty() else 1)

