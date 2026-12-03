extends SceneTree
## Actual support-function comparison; no integration or natural-game claim.
const Reference122=preload("res://scripts/visual/rider_body114.gd")
const S122="E:/GALUMU/docs/development/logs/experience122-mirror-candidates/S/"
var candidate122:Script
var failures122:Array=[]
var records122:Array=[]
var checks122=0
var old_assisting122=0
var report_path122=""
var proof122:Dictionary={}

func _initialize()->void:call_deferred("run")

func check122(condition:bool,message:String)->void:
	checks122+=1
	if not condition and message not in failures122:failures122.append(message)

func verify122()->bool:
	var path=S122+"manifest.json"
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not manifest is Dictionary:return false
	for relative in manifest.get("sources",{}):
		if not str(relative).begins_with("game/") or str(relative)!=str(relative).simplify_path():return false
		if FileAccess.get_sha256("E:/GALUMU/"+str(relative))!=str(manifest.sources[relative]):return false
	var registered:Dictionary={}
	for entry in manifest.get("candidates",{}).values():
		if str(entry.get("model_path",""))!=S122+"match_S.gd":return false
		for file in entry.get("files",{}).values():
			var source=str(file.get("path",""))
			if not source.begins_with(S122) or source!=source.simplify_path():return false
			if FileAccess.get_sha256(source)!=str(file.get("sha256","")):return false
			registered[source]=str(file.sha256)
	if not registered.has(S122+"body_S.gd"):return false
	candidate122=load(S122+"body_S.gd") as Script
	proof122={"manifest_sha256":FileAccess.get_sha256(path),"candidate_files":registered,"sources":manifest.sources}
	return candidate122!=null and candidate122.can_instantiate()

func make122(factory:Script,position:Vector2,angle:float,axis:Vector2,slip:float):
	var body=factory.new()
	body.pelvis_x=position;body.pelvis_prev=position-axis*slip
	body.pelvis_theta=angle;body.pelvis_theta_prev=angle
	body.pelvis_mass=18.0;body.pelvis_inertia=4500.0
	return body

func point122(body,local:Vector2)->Vector2:return body.pelvis_x+local.rotated(body.pelvis_theta)

func fixture122(facing:int,local_x:float,angle:float,dx:float,depth:float,slip:float,curved:bool)->Dictionary:
	var local=Vector2(local_x*facing,10.0)
	angle*=facing;dx*=facing;slip*=facing
	var curvature=.024 if curved else 0.0
	var normal=Vector2(-2.0*curvature*dx,-1).normalized()
	var tangent=Vector2(-normal.y,normal.x)
	var point=Vector2(dx,-curvature*(dx*dx-121.0)+depth*sqrt(1.0+pow(2.0*curvature*dx,2)))
	var position=point-local.rotated(angle)
	var before=point-tangent*slip
	var tag="saddle" if curved else "flat_fixture"
	var normal_only=make122(Reference122,position,angle,tangent,slip)
	var normal_candidate=make122(candidate122,position,angle,tangent,slip)
	var old=make122(Reference122,position,angle,tangent,slip)
	var fixed=make122(candidate122,position,angle,tangent,slip)
	normal_only._support_rigid115(true,local,Vector2.ZERO,Vector2.ZERO,31.0,0.0,tag)
	normal_candidate._support_rigid115(true,local,Vector2.ZERO,Vector2.ZERO,31.0,0.0,tag)
	old._support_rigid115(true,local,Vector2.ZERO,Vector2.ZERO,31.0,.95,tag)
	fixed._support_rigid115(true,local,Vector2.ZERO,Vector2.ZERO,31.0,.95,tag)
	check122(normal_only.pelvis_x==normal_candidate.pelvis_x and normal_only.pelvis_theta==normal_candidate.pelvis_theta,"Candidate changed the normal projection")
	check122(normal_only.support_contacts115==normal_candidate.support_contacts115 and old.support_contacts115==fixed.support_contacts115,"Candidate changed contact eligibility")
	var actual_travel=(point122(normal_only,local)-before).dot(tangent)
	var old_impulse=(old.pelvis_x-normal_only.pelvis_x)*old.pelvis_mass
	var fixed_impulse=(fixed.pelvis_x-normal_only.pelvis_x)*fixed.pelvis_mass
	var normal_impulse=(normal_only.pelvis_x-position).dot(normal)*normal_only.pelvis_mass
	var tangent_impulse=fixed_impulse.dot(tangent)
	var work_indicator=tangent_impulse*actual_travel
	var old_work_indicator=old_impulse.dot(tangent)*actual_travel
	check122(work_indicator<=.00001,"Sequential friction assisted the post-normal slip")
	check122(absf(tangent_impulse)<=.95*normal_impulse+.00003,"Candidate exceeded the existing Coulomb budget")
	check122(absf(fixed_impulse.dot(normal))<.00003,"Candidate tangential projection added normal translation")
	var lever=local.rotated(normal_only.pelvis_theta)
	var expected_turn=lever.cross(tangent)*tangent_impulse/fixed.pelvis_inertia
	check122(absf((fixed.pelvis_theta-normal_only.pelvis_theta)-expected_turn)<.0000001,"Friction rotation did not use the post-normal lever")
	if old_work_indicator>.00001:old_assisting122+=1
	if depth<0.0:
		check122(fixed.pelvis_x==position and fixed.pelvis_theta==angle and fixed.support_contacts115.is_empty(),"Gap produced attraction or friction")
		check122(fixed.pelvis_x==old.pelvis_x and fixed.pelvis_theta==old.pelvis_theta,"No-contact branch changed")
	return {"facing":facing,"local_x":local_x,"angle":angle,"dx":dx,"depth":depth,"slip":slip,"curved":curved,
		"post_normal_travel":actual_travel,"old_slip_multiplier":old_work_indicator,"new_slip_multiplier":work_indicator,
		"normal_multiplier":normal_impulse,"tangent_multiplier":tangent_impulse,
		"pelvis":[fixed.pelvis_x.x,fixed.pelvis_x.y],"pelvis_theta":fixed.pelvis_theta}

func run()->void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):report_path122=argument.trim_prefix("--report=")
	var state=root.get_node_or_null("GameState")
	if report_path122.is_empty() or FileAccess.file_exists(report_path122) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args() or state==null or not str(state.save_path).contains("qa_"):quit(2);return
	if not verify122():push_error("SUPPORT_FRICTION122 invalid frozen S manifest");quit(2);return
	for curved in [false,true]:
		for local_x in [-11.0,11.0]:
			for angle in [-.3,0.0,.4]:
				for dx in [-13.0,0.0,13.0]:
					for depth in [-1.0,.1,1.5]:
						for slip in [-.002,0.0,.002]:
							var pair:Array=[]
							for facing in [1,-1]:
								var record=fixture122(facing,local_x,angle,dx,depth,slip,curved)
								pair.append(record);records122.append(record)
							check122(absf(float(pair[0].pelvis[0])+float(pair[1].pelvis[0]))<.0001 and absf(float(pair[0].pelvis[1])-float(pair[1].pelvis[1]))<.0001 and absf(float(pair[0].pelvis_theta)+float(pair[1].pelvis_theta))<.000001,"Contact fixture differs under reflection")
	check122(old_assisting122>0,"Fixture did not reproduce any old post-normal friction sign error")
	var output=FileAccess.open(report_path122,FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify({"passed":failures122.is_empty(),"failures":failures122,"checks":checks122,"fixtures":records122.size(),"old_assisting_cases":old_assisting122,"proof":proof122,"rows":records122,
		"scope":"Real original/candidate support functions, normal-only control, reflected curved/flat contacts, unchanged finite friction cone and no-contact branch. Sign check uses actual post-normal point displacement and actual incremental rigid translation/rotation; not copied candidate formula.",
		"limits":"Isolated local contact operation, not natural gameplay, stability, energy-conservation, continuous motion or visual acceptance. Multipliers are position-constraint quantities, not measured work/energy."},"\t"))
	output.close();print("SUPPORT_FRICTION122 fixtures=",records122.size()," checks=",checks122," old_assisting=",old_assisting122," failures=",failures122);quit(0 if failures122.is_empty() else 1)
