extends SceneTree
## Real limb-joint solver probes on independent captured bodies. No full-body step,
## authored riding outcome, GPU claim or duplicate implementation of the PD formula.
const Model122=preload("res://scripts/core/joust_match.gd")
const Catalogue122=preload("res://scripts/core/catalogue.gd")
const BASE122="E:/GALUMU/docs/development/logs/experience122-mirror-candidates/R/"
const MANIFEST_SHA122="cc765a542715b7281a6b70dec4251e2e91e8d6f10243862510fa665d4969a062"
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
	if solver!=BASE122+"match_R.gd" or manifest_path!=BASE122+"manifest.json":return false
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
	var mounted_script=model_script.get_script_constant_map().get("MountedR122") as Script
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
				if args.has(key):push_error("JOINT_PD122 duplicate argument");quit(2);return
				args[key]=argument.trim_prefix("--"+key+"=")
	report_path122=str(args.get("report",""))
	var state=root.get_node_or_null("GameState")
	if report_path122.is_empty() or FileAccess.file_exists(report_path122) or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not verify122(str(args.get("solver","")),str(args.get("input",""))):push_error("JOINT_PD122 frozen candidate proof failed");quit(2);return
	var kit={"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"}
	var stats=Catalogue122.stats(state.items,kit)
	var model=Model122.new("arena",stats,stats,122973)
	for facing in [1,-1]:
		var rider=Model122.Mounted115.new()
		var fighter:Dictionary=model.fighters[0 if facing==1 else 1].duplicate(true)
		rider.initialize(fighter,Model122.physical_targets115(fighter))
		capture122=rider.captured.data.duplicate(true)
		for index in range(8):
			for strength in [.25,1.0]:
				for h in [1.0/240.0,1.0/120.0]:
					for sweeps in [2,5]:
						for rate in [0.0,.35,-.35]:probe122(index,strength,h,h/sweeps,.012,rate,false)
			probe122(index,1.0,1.0/240.0,1.0/480.0,.012,.35,true)
	finish122()

func execute122(candidate:bool,mounted:bool,index:int,strength:float,h:float,motor_h:float,error:float,rate:float,zero_cap:bool)->Dictionary:
	var body=candidate_body122.new() if candidate else Model122.Mounted115.Body.new()
	body.build(capture122.duplicate(true))
	var offset:Vector2=body.x
	body.x-=offset;body.pelvis_x-=offset
	for i in range(body.p.size()):body.p[i]-=offset
	var joint=body.fast_joints115[index]
	var anchor:Vector2=body._joint_anchor115(joint)
	var pivot:Vector2=anchor if joint.rooted else body.p[joint.parent]
	var reference:Vector2=(body.hip_down_axis() if joint.pelvic else body.down_axis()) if joint.rooted else body.p[joint.parent]-anchor
	var length:float=(body.p[joint.child]-pivot).length()
	var sense:float=1.0 if joint.kind=="knee" else -1.0
	body.p[joint.child]=pivot+reference.normalized().rotated(sense*body.facing*.7)*length
	body.prev=body.p.duplicate();body.x_prev=body.x;body.pelvis_prev=body.pelvis_x
	body.theta_prev=body.theta;body.pelvis_theta_prev=body.pelvis_theta
	body.prev[joint.child]=pivot+(body.p[joint.child]-pivot).rotated(-sense*body.facing*rate*h)
	var initial:float=body.flex(joint.name)
	joint.active_target115=true;joint.target115=initial+error;joint.strength115=strength
	if zero_cap:joint.active_torque116=0.0
	body.motor_step115=h
	if candidate:body.mounted_control122=mounted
	# Independent reader of the actual previous geometry, using production
	# Body.flex rather than reproducing the candidate's prev-angle helper.
	var old=Model122.Mounted115.Body.new()
	old.build(capture122.duplicate(true));old.p=body.prev.duplicate()
	old.x=body.x_prev;old.pelvis_x=body.pelvis_prev;old.theta=body.theta_prev;old.pelvis_theta=body.pelvis_theta_prev
	var measured_rate:float=wrapf(initial-old.flex(joint.name),-PI,PI)/h
	if candidate:check122(absf(body._previous_flex122(joint)-old.flex(joint.name))<.000001,"Previous-angle helper differs from real production geometry")
	var before_x:Vector2=body.x;var before_pelvis:Vector2=body.pelvis_x
	var before_theta:float=body.theta;var before_hip:float=body.pelvis_theta
	var before_p:PackedVector2Array=body.p.duplicate()
	body._solve_joint(joint,motor_h)
	var delta:float=wrapf(body.flex(joint.name)-initial,-PI,PI)
	var root_position:Vector2=before_pelvis if joint.pelvic else before_x
	var root_delta:Vector2=body.pelvis_x-before_pelvis if joint.pelvic else body.x-before_x
	var mass:float=body.pelvis_mass if joint.pelvic else body.mass
	var moment:float=body.pelvis_inertia if joint.pelvic else body.inertia
	var angle_delta:float=body.pelvis_theta-before_hip if joint.pelvic else body.theta-before_theta
	var linear:Vector2=root_delta*mass
	var angular:float=angle_delta*moment
	for i in range(body.p.size()):
		var impulse:Vector2=(body.p[i]-before_p[i])/body.inv_mass[i]
		linear+=impulse;angular+=(before_p[i]-root_position).cross(impulse)
	check122(linear.length()<.003,"Joint correction has non-reciprocal linear reaction")
	check122(absf(angular)<.06,"Joint correction has non-reciprocal angular reaction")
	check122(initial>joint.soft_start116 and initial<joint.soft_end116,"Fixture is not passive-free")
	if zero_cap:check122(body.x==before_x and body.pelvis_x==before_pelvis and body.theta==before_theta and body.pelvis_theta==before_hip and body.p==before_p,"Zero finite muscle budget still moved the body")
	return {"joint":joint.name,"kind":joint.kind,"facing":body.facing,"delta":delta,"rate":measured_rate,"theta":body.theta,"pelvis_theta":body.pelvis_theta,
		"x":body.x,"pelvis":body.pelvis_x,"points":body.p,"linear_residual":linear.length(),"angular_residual":angular,"torque_cap":joint.active_torque116}

func probe122(index:int,strength:float,h:float,motor_h:float,error:float,rate:float,zero_cap:bool)->void:
	var baseline=execute122(false,false,index,strength,h,motor_h,error,rate,zero_cap)
	var candidate=execute122(true,true,index,strength,h,motor_h,error,rate,zero_cap)
	var free=execute122(true,false,index,strength,h,motor_h,error,rate,zero_cap)
	for key in ["theta","pelvis_theta","x","pelvis","points"]:check122(free[key]==baseline[key],"Free-body joint result changed: "+str(key))
	if not zero_cap:
		if rate==0.0:check122(absf(candidate.delta-baseline.delta)<.000002,"Zero-rate joint response changed")
		elif rate>0.0:check122(candidate.delta<baseline.delta-.000002,"Closing joint motion did not brake old correction")
		else:check122(candidate.delta>baseline.delta+.000002,"Opening joint motion did not increase bounded correction")
	for result in [baseline,candidate,free]:
		result.erase("points");result.erase("x");result.erase("pelvis")
	rows122.append({"index":index,"strength":strength,"h":h,"motor_h":motor_h,"error":error,"requested_rate":rate,"zero_cap":zero_cap,"baseline":baseline,"candidate":candidate,"free":free})

func finish122()->void:
	check122(rows122.size()==400,"Not all 400 real-joint probes completed")
	var report={"passed":failures122.is_empty(),"checks":checks122,"failures":failures122,"rows":rows122,"completed":rows122.size(),"provenance":proof122,
		"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_joint_pd.gd"),
		"scope":"Independent captured bodies, actual _solve_joint on all eight registered shoulder/elbow/hip/knee joints. Both facings, two strengths, two h sizes and two sweep shares; zero-rate equivalence, approach/retreat braking, real previous-geometry reader, finite zero-budget stop, reciprocal linear/angular reaction and exact free-body results. No full-body integration or visual/feel claim."}
	var file=FileAccess.open(report_path122,FileAccess.WRITE)
	if file==null:push_error("JOINT_PD122 cannot save report");quit(2);return
	file.store_string(JSON.stringify(report,"\t"));file.close()
	print("JOINT_PD122 rows=",rows122.size()," failures=",failures122)
	quit(0 if failures122.is_empty() else 1)

