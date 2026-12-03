extends SceneTree
## Real spine-solver probes on independent captured bodies. No full-body step,
## authored riding outcome, GPU claim or duplicate implementation of the PD formula.
const Model122=preload("res://scripts/core/joust_match.gd")
const Catalogue122=preload("res://scripts/core/catalogue.gd")
const BASE122="E:/GALUMU/docs/development/logs/experience122-mirror-candidates/P/"
const MANIFEST_SHA122="009b53feb8c8ba28539cd0a543ba692529678b335bea19df7947fcc76372bc1e"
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
	if solver!=BASE122+"match_P.gd" or manifest_path!=BASE122+"manifest.json":return false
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
	var mounted_script=model_script.get_script_constant_map().get("MountedP122") as Script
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
				if args.has(key):push_error("SPINE_PD122 duplicate argument");quit(2);return
				args[key]=argument.trim_prefix("--"+key+"=")
	report_path122=str(args.get("report",""))
	var state=root.get_node_or_null("GameState")
	if report_path122.is_empty() or FileAccess.file_exists(report_path122) or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not verify122(str(args.get("solver","")),str(args.get("input",""))):push_error("SPINE_PD122 frozen candidate proof failed");quit(2);return
	var kit={"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"}
	for slot in kit:
		var item=Catalogue122.find(state.items,str(kit[slot]))
		if item.is_empty() or str(item.get("slot",""))!=str(slot):check122(false,"Missing real capture equipment");finish122();return
	var stats=Catalogue122.stats(state.items,kit)
	var model=Model122.new("arena",stats,stats,122972)
	for facing in [1,-1]:
		var rider=Model122.Mounted115.new()
		var fighter:Dictionary=model.fighters[0 if facing==1 else 1].duplicate(true)
		rider.initialize(fighter,Model122.physical_targets115(fighter))
		capture122=rider.captured.data.duplicate(true)
		for strength in [.25,1.0]:
			for h in [1.0/240.0,1.0/120.0]:
				for sweeps in [2,5]:
					var motor_h:float=h/sweeps
					for direction in [1.0,-1.0]:
						for rate in [0.0,.35*direction,-.35*direction]:
							probe122("response",facing,strength,h,motor_h,.012*direction,rate,8000000.0)
						probe122("rate_brake",facing,strength,h,motor_h,0.0,.35*direction,8000000.0)
						probe122("torque_cap",facing,strength,h,motor_h,.12*direction,0.0,20000.0)
						probe122("speed_cap",facing,strength,h,motor_h,.3*direction,0.0,8000000.0)
	finish122()

func make_body122(candidate:bool,mounted:bool,strength:float,error:float,torque:float):
	var body=candidate_body122.new() if candidate else Model122.Mounted115.Body.new()
	body.build(capture122.duplicate(true))
	# Isolate the real relative spine constraint inside its passive-free range.
	# Preserve captured inertias and facing; no contact or body step is invoked.
	body.pelvis_theta=0.0
	body.theta=body.facing*.2-wrapf(body.down0.angle()-body.pelvis_down0.angle(),-PI,PI)
	body.tone=strength
	body.targets={"spine":body.spine_flex()+error,"spine_tone":1.0}
	body.motor_torque115.spine=torque
	if candidate:body.mounted_control122=mounted
	return body

func execute122(candidate:bool,mounted:bool,strength:float,h:float,motor_h:float,error:float,rate:float,torque:float)->Dictionary:
	var body=make_body122(candidate,mounted,strength,error,torque)
	var initial_flex:float=body.spine_flex()
	var old_theta:float=body.theta;var old_pelvis:float=body.pelvis_theta
	var old_x:Vector2=body.x;var old_hip_x:Vector2=body.pelvis_x
	var old_points:PackedVector2Array=body.p.duplicate()
	var previous:float=initial_flex-rate*h
	body._spine_constraint115(h,previous,motor_h)
	var chest:float=body.theta-old_theta;var hip:float=body.pelvis_theta-old_pelvis
	var delta:float=body.facing*(chest-hip)
	check122(body.x==old_x and body.pelvis_x==old_hip_x and body.p==old_points,"Spine motor moved unrelated linear/particle coordinates")
	check122(absf(chest*body.inertia+hip*body.pelvis_inertia)<.0000001,"Spine angular reaction is not reciprocal")
	check122(body.spine_flex()>-.32 and body.spine_flex()<.68,"Probe entered passive tissue range")
	check122(absf(wrapf(body.spine_flex()-previous,-PI,PI))<=body.SPINE_RATE115*h+EPS122,"Original substep spine speed bound exceeded")
	# These fixture velocities leave the final passive speed clamp inactive;
	# the measured reciprocal multiplier must remain within the active cap.
	var multiplier:float=absf(chest*body.inertia)
	check122(multiplier<=torque*h*motor_h*strength+.000001,"Original active torque budget exceeded")
	return {"theta":body.theta,"pelvis_theta":body.pelvis_theta,"delta":delta,"rate":rate,
		"inertia":body.inertia,"pelvis_inertia":body.pelvis_inertia,"multiplier":multiplier,
		"actual_relative_rate":(body.spine_flex()-previous)/h,"initial_flex":initial_flex}

func probe122(kind:String,facing:int,strength:float,h:float,motor_h:float,error:float,rate:float,torque:float)->void:
	var baseline=execute122(false,false,strength,h,motor_h,error,rate,torque)
	var candidate=execute122(true,true,strength,h,motor_h,error,rate,torque)
	var free=execute122(true,false,strength,h,motor_h,error,rate,torque)
	check122(free.theta==baseline.theta and free.pelvis_theta==baseline.pelvis_theta,"Free-body spine result changed")
	if rate==0.0:
		check122(absf(candidate.delta-baseline.delta)<EPS122,"Mounted zero-rate response changed")
	elif error==0.0:
		check122(absf(baseline.delta)<EPS122,"Baseline unexpected position response with zero error")
		check122(candidate.delta*rate<0.0,"At-target nonzero relative motion is not braked")
	elif rate*error>0.0:
		check122((candidate.delta-baseline.delta)*signf(error)<-EPS122,"Closing motion did not reduce the old position correction")
	else:
		check122((candidate.delta-baseline.delta)*signf(error)>EPS122,"Opening motion did not add bounded corrective response")
	if kind=="torque_cap":
		check122(absf(candidate.multiplier-torque*h*motor_h*strength)<.000001,"Torque fixture did not reach the original finite budget")
	if kind=="speed_cap":
		var cap=minf(Model122.Mounted115.Body.SPINE_RATE115*motor_h,torque*h*motor_h*strength*(1.0/candidate.inertia+1.0/candidate.pelvis_inertia))
		check122(absf(absf(candidate.delta)-cap)<EPS122,"Large-error fixture did not reach the tighter original speed/torque cap")
	rows122.append({"kind":kind,"facing":facing,"strength":strength,"h":h,"motor_h":motor_h,"error":error,"rate":rate,"torque":torque,"baseline":baseline,"candidate":candidate,"free":free})

func finish122()->void:
	check122(rows122.size()==192,"Not all 192 real-solver probes completed")
	var report={"passed":failures122.is_empty(),"checks":checks122,"failures":failures122,"rows":rows122,
		"completed":rows122.size(),"provenance":proof122,"driver_sha256":FileAccess.get_sha256("res://tests/test_experience122_spine_pd.gd"),
		"scope":"Isolated real production/candidate _spine_constraint115 calls on independently built capture bodies. Both facings, two strengths, two physical step sizes and two sweep shares. Zero-rate baseline equivalence, approach/retreat/at-target braking, reciprocal angular correction, original torque/rate caps, and unchanged free-body results. No copied PD formula, full Body.step, riding stability, natural outcomes, visuals or human feel claim."}
	var file=FileAccess.open(report_path122,FileAccess.WRITE)
	if file==null:push_error("SPINE_PD122 cannot save report");quit(2);return
	file.store_string(JSON.stringify(report,"\t"));file.close()
	print("SPINE_PD122 rows=",rows122.size()," failures=",failures122)
	quit(0 if failures122.is_empty() else 1)
