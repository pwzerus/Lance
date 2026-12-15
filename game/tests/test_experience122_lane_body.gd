extends SceneTree
## Synthetic lane/arm registration test. No natural match, visual or balance claim.
## The earlier 54-pair arm test deliberately removes lane depth; this complements it.
const Model122=preload("res://scripts/core/joust_match.gd")
const Catalogue122=preload("res://scripts/core/catalogue.gd")
const EXPECTED_PAIRS122=60
const POSITION_TOLERANCE122=.002
const ANGLE_TOLERANCE122=.0002
const DT122=1.0/120.0
var report_path122=""
var solver_path122="res://scripts/core/joust_match.gd"
var manifest_path122=""
var factory122:Script=Model122
var mounted_path122="res://scripts/core/mounted_body115.gd"
var body_path122="res://scripts/visual/rider_body114.gd"
var proof122:Dictionary={}
var failures122:Array=[]
var rows122:Array=[]
var intact122:Dictionary={}
var checks122=0

func _initialize()->void:call_deferred("run")

func check122(value:bool,message:String)->void:
	checks122+=1
	if not value and message not in failures122:failures122.append(message)

func vector122(value:Vector2)->Array:return [value.x,value.y]

func source122(path:String)->Dictionary:
	return {"path":path,"sha256":FileAccess.get_sha256(path)}

func safe_candidate122(path:String)->bool:
	return path==path.simplify_path() and path.begins_with("E:/GALUMU/docs/development/logs/experience122-") and FileAccess.file_exists(path)

func verify_manifest122()->bool:
	if not safe_candidate122(solver_path122) or not safe_candidate122(manifest_path122):return false
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(manifest_path122))
	if not manifest is Dictionary:return false
	var matches=0
	var checked:Dictionary={}
	for relative in manifest.get("sources",{}):
		if str(relative)!=str(relative).simplify_path() or not str(relative).begins_with("game/"):return false
		if FileAccess.get_sha256("E:/GALUMU/"+str(relative))!=str(manifest.sources[relative]).to_lower():return false
	for label in manifest.get("candidates",{}):
		var entry:Dictionary=manifest.candidates[label]
		if str(entry.get("model_path",""))!=solver_path122:continue
		matches+=1;proof122.label=label
		for item in entry.get("files",{}).values():
			var path=str(item.get("path",""))
			if not safe_candidate122(path):return false
			var sha=FileAccess.get_sha256(path)
			if sha.is_empty() or sha!=str(item.get("sha256","")).to_lower():return false
			checked[path]=sha
	if matches!=1 or not checked.has(solver_path122):return false
	proof122.manifest_path=manifest_path122;proof122.manifest_sha256=FileAccess.get_sha256(manifest_path122)
	proof122.files=checked;proof122.sources=manifest.sources
	return true

func run()->void:
	var arguments:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		for key in ["report","solver","input"]:
			if argument.begins_with("--"+key+"="):
				if arguments.has(key):push_error("LANE_GEOMETRY122 duplicate argument");quit(2);return
				arguments[key]=argument.trim_prefix("--"+key+"=")
	report_path122=str(arguments.get("report",""));solver_path122=str(arguments.get("solver",solver_path122));manifest_path122=str(arguments.get("input",""))
	var state=root.get_node_or_null("GameState")
	if report_path122.is_empty() or FileAccess.file_exists(report_path122) or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if solver_path122!="res://scripts/core/joust_match.gd":
		if not verify_manifest122():push_error("LANE_GEOMETRY122 invalid candidate manifest");quit(2);return
		factory122=load(solver_path122) as Script
	elif not manifest_path122.is_empty():push_error("LANE_GEOMETRY122 production must not use candidate manifest");quit(2);return
	if factory122==null or not factory122.can_instantiate():push_error("LANE_GEOMETRY122 missing model");quit(2);return
	# Resolve the declared whole-body chain without weakening geometry/rate gates.
	var matches=0
	for key in factory122.get_script_constant_map():
		var value:Variant=factory122.get_script_constant_map()[key]
		if not str(key).begins_with("Mounted") or not value is Script:continue
		if not proof122.get("files",{}).has(value.resource_path):continue
		matches+=1;mounted_path122=value.resource_path
		var body_script:Variant=value.get_script_constant_map().get("Body")
		if not body_script is Script or not proof122.files.has(body_script.resource_path):push_error("LANE_GEOMETRY122 unregistered body dependency");quit(2);return
		body_path122=body_script.resource_path
	if matches>1 or (solver_path122!="res://scripts/core/joust_match.gd" and matches!=1):push_error("LANE_GEOMETRY122 requires one registered mounted factory");quit(2);return
	proof122.expected_mounted_path=mounted_path122;proof122.expected_body_path=body_path122
	var kits={
		"starter":{"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"},
		"heavy":{"armor":"de_armor_5","helmet":"de_helmet_5","lance":"de_lance_stout_5","shield":"de_shield_5","horse":"horse_steady","caparison":"caparison_none","crest":"crest_bend"}}
	for kit in kits:
		for slot in kits[kit]:
			var item=Catalogue122.find(state.items,str(kits[kit][slot]))
			if item.is_empty() or str(item.get("slot",""))!=str(slot):check122(false,"Missing kit item");finish122();return
		var stats=Catalogue122.stats(state.items,kits[kit])
		for lean in [-1.0,0.0,.66]:
			for elevation in [-.30,-.15,0.0,.15,.25]:
				for broken in [false,true]:pair122(str(kit),stats,lean,elevation,broken)
	finish122()

func command122(elevation:float,depth:float)->float:
	# Forward encoding supplies DIFFERENT screen aims for the SAME physical ray.
	var vertical=sin(elevation)+depth
	check122(absf(vertical)<1.0,"Fixture physical ray cannot project")
	var command=asin(clampf(vertical,-1.0,1.0))
	check122(command>=asin(sin(-.68)+depth) and command<=asin(sin(.58)+depth),"Fixture screen command outside production limits")
	return command

func normalize_pose122(pose:Dictionary,facing:int)->Dictionary:
	var inverse:Transform2D=Transform2D(pose.torso_transform).affine_inverse()
	var result:Dictionary={}
	for anatomical in ["left","right"]:
		result[anatomical]={}
		for key in ["shoulder","elbow","hand"]:result[anatomical][key]=vector122((inverse*Vector2(pose[anatomical][key]))*Vector2(facing,1))
	return result

func pose_error122(a:Dictionary,b:Dictionary,anatomical:String)->float:
	var result=0.0
	for key in ["shoulder","elbow","hand"]:
		result=maxf(result,Vector2(a[anatomical][key][0],a[anatomical][key][1]).distance_to(Vector2(b[anatomical][key][0],b[anatomical][key][1])))
	return result

func ray122(fighter:Dictionary,elevation:float,command:float)->Dictionary:
	var depth=-2.0*float(fighter.lane_y)/maxf(1.0,float(fighter.stats.reach))
	# Explicit command ray isolates projection from the physical arm's subsequent recoil.
	var sample=fighter.duplicate();sample.erase("_body_pose115");sample.aim=command
	var projected:Vector2=Model122.lance_projected_vector120(sample,command)
	var expected_length=66.0 if bool(fighter.broken) else float(fighter.stats.reach)
	var physical=Vector2(projected.x,projected.y-depth*expected_length)
	check122(absf(wrapf(physical.angle()-elevation,-PI,PI))<ANGLE_TOLERANCE122,"Projection changed physical ray elevation")
	check122(absf(physical.length()-expected_length)<POSITION_TOLERANCE122,"Projection changed physical ray length")
	return {"command":command,"depth":depth,"projected":vector122(projected),"physical":vector122(physical),"physical_angle":physical.angle(),"physical_length":physical.length(),"expected_length":expected_length}

func pair122(kit:String,stats:Dictionary,lean:float,elevation:float,broken:bool)->void:
	var model=factory122.new("arena",stats,stats,122751)
	var observations:Array=[]
	var speed=0.0 if rows122.size()%4<2 else 420.0
	for side in range(2):
		var f:Dictionary=model.fighters[side]
		var facing=int(f.direction)
		f.x=0.0;f.prev_x=0.0;f.lane_y=32.0*facing
		f.lean=lean;f.guard=.43;f.guard_target=.43;f.broken=broken
		f.speed=speed;f.gait_phase=.7;f.gait_moving=speed>0.0;f.pose_clock113=0.0;f.motion_drive=.25 if speed>0.0 else 0.0
		var depth=-2.0*float(f.lane_y)/maxf(1.0,float(stats.reach))
		f.aim=command122(elevation,depth)
		model._ensure_body115(side)
		var mounted=model.bodies115[side]
		if mounted==null or mounted.body==null:check122(false,"Selected model failed to initialize body");return
		var body=mounted.body
		check122(mounted.get_script().resource_path==mounted_path122,"Selected model used an unexpected mounted-body implementation")
		check122(body.get_script().resource_path==body_path122,"Selected model used an unexpected physical body implementation")
		var initial=normalize_pose122(mounted.previous_targets.pose,body.facing)
		for anatomical in ["left","right"]:
			var target_arm:Dictionary=mounted.previous_targets.pose[anatomical]
			var elbow_index=body.ELBOW_L if anatomical=="left" else body.ELBOW_R
			var hand_index=body.HAND_L if anatomical=="left" else body.HAND_R
			check122(Vector2(target_arm.elbow).distance_to(body.p[elbow_index])<POSITION_TOLERANCE122 and Vector2(target_arm.hand).distance_to(body.p[hand_index])<POSITION_TOLERANCE122,"Initial capture differs from selected anatomical target")
			check122(Vector2(target_arm.shoulder).distance_to(body.anchor("shoulder_l" if anatomical=="left" else "shoulder_r"))<POSITION_TOLERANCE122,"Initial shoulder capture differs from selected target")
		var registered=[]
		for index in range(4):registered.append(body.bones[index][2])
		var observed={"side":side,"facing":facing,"lane_y":f.lane_y,"initial_target":initial,"registered_arm_lengths":registered,
			"initial_ray":ray122(f,elevation,float(f.aim)),"dynamic_targets":[],"actual_shaft":[]}
		var previous_shaft=float(mounted.shaft_aim)
		for tick in range(12):
			# Continuous small target ramp. Does not solve combat or force a desired body pose.
			var next_elevation=elevation+.02*float(tick+1)/12.0
			f.aim=command122(next_elevation,depth)
			f.gait_phase=.7+TAU*Model122.Gait.frequency(speed)*float(tick+1)*DT122 if speed>0.0 else .7
			f.pose_clock113=float(tick+1)*DT122
			f.x=speed*facing*float(tick+1)*DT122
			model._advance_body115(side,DT122)
			observed.dynamic_targets.append(normalize_pose122(mounted.previous_targets.pose,body.facing))
			for index in range(4):check122(body.bones[index][2]==registered[index],"Dynamic targets recaptured bone lengths")
			var shaft=float(mounted.shaft_aim)
			check122(absf(wrapf(shaft-previous_shaft,-PI,PI))<=6.0*DT122+.00001,"Physical shaft exceeded its original finite rate")
			previous_shaft=shaft
			var snapshot:Dictionary=mounted.snapshot
			check122(Vector2(snapshot.hand).distance_to(Vector2(snapshot.pose.right.hand))<POSITION_TOLERANCE122,"Snapshot lance hand detached")
			check122(Model122.hand_position(f).distance_to(Vector2(snapshot.hand))<POSITION_TOLERANCE122,"Production collision hand differs from selected shared body")
			var actual_vector:Vector2=Model122.lance_projected_vector120(f,Model122.lance_angle(f))
			var actual_physical=Vector2(actual_vector.x,actual_vector.y-depth*(66.0 if broken else float(stats.reach)))
			var tip=Model122.tip_position(f)
			check122(tip.distance_to(Vector2(snapshot.hand)+actual_vector*Vector2(facing,1))<POSITION_TOLERANCE122,"Projected tip differs from shared hand and shaft")
			check122(absf(actual_physical.length()-(66.0 if broken else float(stats.reach)))<POSITION_TOLERANCE122,"Actual shaft changed physical length")
			check122(is_finite(actual_physical.x) and is_finite(actual_physical.y),"Non-finite actual shaft")
			observed.actual_shaft.append({"tick":tick+1,"command":f.aim,"shaft_aim":Model122.lance_angle(f),"physical_elevation":actual_physical.angle(),"physical_length":actual_physical.length(),"hand":vector122(snapshot.hand),"tip":vector122(tip)})
		observations.append(observed)
	var errors={"initial_left":pose_error122(observations[0].initial_target,observations[1].initial_target,"left"),"initial_right":pose_error122(observations[0].initial_target,observations[1].initial_target,"right"),"dynamic_left":0.0,"dynamic_right":0.0}
	for tick in range(12):
		for anatomical in ["left","right"]:errors["dynamic_"+anatomical]=maxf(float(errors["dynamic_"+anatomical]),pose_error122(observations[0].dynamic_targets[tick],observations[1].dynamic_targets[tick],anatomical))
	var symmetric=true
	for value in errors.values():symmetric=symmetric and float(value)<=POSITION_TOLERANCE122
	check122(symmetric,"Lane depth changed anatomical target: "+str([kit,lean,elevation,broken]))
	var key=str([kit,lean,elevation])
	var broken_error=0.0
	if broken:
		check122(intact122.has(key),"Broken trial lost intact comparator")
		if intact122.has(key):
			for side in range(2):
				for anatomical in ["left","right"]:
					broken_error=maxf(broken_error,pose_error122(observations[side].initial_target,intact122[key][side].initial_target,anatomical))
					for tick in range(12):broken_error=maxf(broken_error,pose_error122(observations[side].dynamic_targets[tick],intact122[key][side].dynamic_targets[tick],anatomical))
		check122(broken_error<=POSITION_TOLERANCE122,"Fracture changed full-reference grip target")
	else:intact122[key]=observations
	rows122.append({"kit":kit,"lean":lean,"physical_elevation":elevation,"broken":broken,"speed":speed,"guard":.43,"fighters":observations,"mirror_errors":errors,"symmetric":symmetric,"intact_vs_broken_target_error":broken_error})

func finish122()->void:
	check122(rows122.size()==EXPECTED_PAIRS122,"Required 60 paired fixtures were not all completed")
	var asymmetric=0
	for row in rows122:
		if not row.symmetric:asymmetric+=1
	var output=FileAccess.open(report_path122,FileAccess.WRITE)
	if output==null:push_error("LANE_GEOMETRY122 cannot create report");quit(2);return
	output.store_string(JSON.stringify({"passed":failures122.is_empty(),"failures":failures122,"checks":checks122,"expected_pairs":EXPECTED_PAIRS122,"completed_pairs":rows122.size(),"asymmetric_pairs":asymmetric,
		"position_tolerance":POSITION_TOLERANCE122,"angle_tolerance":ANGLE_TOLERANCE122,"rows":rows122,"candidate_provenance":proof122,
		"sources":[source122(solver_path122),source122("res://tests/test_experience122_lane_body.gd"),source122("res://scripts/core/joust_match.gd"),source122("res://scripts/core/rider_rig115.gd"),source122("res://scripts/core/mounted_body115.gd"),source122("res://scripts/visual/rider_body114.gd")],
		"scope":"Synthetic protected engine geometry: real +/-32 lanes, deliberately different legal screen commands representing one physical elevation; 2 kits x 3 lean x 5 elevation x intact/broken =60 pairs. Initial capture and12 subsequent target dispatches; no natural opponent, contact, outcome, GPU or human acceptance. Input ramp directly seeds geometry, not a claim to test user control easing.",
		"dynamic_limit":"Actual solved poses and shaft directions are recorded but not required to mirror: remaining saddle order and finite response are independent. Required symmetry concerns anatomical control targets; actual shaft length/rate and shared hand/tip consistency remain mandatory.",
		"old_gate":"Existing54 arm pairs with lane_y=0 remain separate and unchanged. E is expected to fail this real-lane target gate; failure is preserved rather than relabeled pass."},"\t"))
	output.close();print("LANE_GEOMETRY122 pairs=",rows122.size()," asymmetric=",asymmetric," failures=",failures122)
	quit(0 if failures122.is_empty() else 1)
