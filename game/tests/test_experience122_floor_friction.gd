extends SceneTree
## Actual floor functions; probes observe calls or suppress only their tangent.
const X122="E:/GALUMU/docs/development/logs/experience122-mirror-candidates/X/"
var factories122:Dictionary={}
var failures122:Array=[]
var rows122:Array=[]
var checks122=0
var old_assisting122=0
var report122=""
var proof122:Dictionary={}

func _initialize()->void:call_deferred("run")

func check122(condition:bool,message:String)->void:
	checks122+=1
	if not condition and message not in failures122:failures122.append(message)

func verify122()->bool:
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(X122+"manifest.json"))
	if not manifest is Dictionary:return false
	for relative in manifest.get("sources",{}):
		if not str(relative).begins_with("game/") or str(relative)!=str(relative).simplify_path():return false
		if FileAccess.get_sha256("E:/GALUMU/"+str(relative))!=str(manifest.sources[relative]):return false
	var files:Dictionary={}
	for entry in manifest.get("candidates",{}).values():
		if str(entry.get("model_path",""))!=X122+"match_X.gd":return false
		for file in entry.get("files",{}).values():files[str(file.path)]=str(file.sha256)
	for path in manifest.get("probe_files",{}):files[path]=manifest.probe_files[path]
	for path in files:
		if not str(path).begins_with(X122) or str(path)!=str(path).simplify_path():return false
		if FileAccess.get_sha256(path)!=str(files[path]):return false
	var reference=str(manifest.source_proof.U_body_path)
	if FileAccess.get_sha256(reference)!=str(manifest.source_proof.U_body_sha256):return false
	var source=FileAccess.get_file_as_string(X122+"body_X.gd")
	var first="\t\tr=local.rotated(theta)\n\t\tpoint=x+r+Vector2(0,lift)\n"
	var second="\t\tr=local.rotated(pelvis_theta)\n\t\tpoint=pelvis_x+r+Vector2(0,lift)\n"
	if source.count(first)!=1 or source.count(second)!=1:return false
	if source.replace(first,"").replace(second,"")!=FileAccess.get_file_as_string(reference):return false
	factories122={"old":load(X122+"probe_reference122.gd"),"fixed":load(X122+"probe_candidate122.gd"),"raw_old":load(reference),"raw_fixed":load(X122+"body_X.gd")}
	for script in factories122.values():
		if script==null or not script.can_instantiate():return false
	proof122={"manifest_sha256":FileAccess.get_sha256(X122+"manifest.json"),"files":files,"reference_sha256":FileAccess.get_sha256(reference),"sources":manifest.sources,"only_two_refresh_blocks":true}
	return true

func make122(key:String,pelvic:bool,locals:Array,position:Vector2,angle:float,slip:float,normal_only:bool=false):
	var body=factories122[key].new()
	body.ground=0.0;body.torso_reach=2000.0
	body.x=position;body.x_prev=position-Vector2(slip,0);body.theta=angle;body.theta_prev=angle
	body.mass=40.0;body.inertia=45000.0
	body.pelvis_x=position;body.pelvis_prev=position-Vector2(slip,0);body.pelvis_theta=angle;body.pelvis_theta_prev=angle
	body.pelvis_mass=18.0;body.pelvis_inertia=4182.0
	body.anchors={"shoulder_l":Vector2(0,-1000),"shoulder_r":Vector2(0,-1000)}
	body.pelvis_anchors={"hip_n":Vector2(0,-1000),"hip_f":Vector2(0,-1000)}
	if pelvic:body.pelvis_corners=PackedVector2Array(locals)
	else:body.corners=PackedVector2Array(locals)
	if not key.begins_with("raw_"):
		body.probe_locals122=locals;body.probe_normal_only122=normal_only
	return body

func solve122(body,pelvic:bool)->void:
	if pelvic:body._solve_pelvis_contacts115()
	else:body._solve_torso_contacts()

func state122(body,pelvic:bool)->Array:
	return [body.pelvis_x if pelvic else body.x,body.pelvis_theta if pelvic else body.theta,body.contacts,body.core_contact,body.torso_contact,body.chest_contact115,body.pelvis_contact115]

func audit122(body,pelvic:bool,fixed:bool)->Array:
	var output:Array=[]
	var mass:float=body.pelvis_mass if pelvic else body.mass
	var inertia:float=body.pelvis_inertia if pelvic else body.inertia
	for event in body.probe_events122:
		check122(float(event.source_error)<.0001,"Probe did not identify the actual normal contact")
		var local:Vector2=event.local
		var before:Vector2=Vector2(event.previous_position)+local.rotated(float(event.previous_angle))
		var lever=local.rotated(float(event.normal_angle_after))
		var point:Vector2=Vector2(event.normal_position_after)+lever
		var travel=point.x-before.x
		var normal=(Vector2(event.normal_position_after)-Vector2(event.normal_position_before)).dot(Vector2.UP)*mass
		var delta:Vector2=Vector2(event.tangent_position_after)-Vector2(event.tangent_position_before)
		var tangent=delta.x*mass
		var indicator=tangent*travel
		check122(normal>0.0,"Recorded floor normal is not compressive")
		check122(absf(delta.y)<.00001,"Tangential solve translated in the normal direction")
		check122(absf(tangent)<=.25*normal+.0002,"Floor friction exceeded the unchanged Coulomb budget")
		if fixed:
			check122(indicator<=.00002,"Candidate friction assists actual post-normal slip")
			var actual_turn=float(event.tangent_angle_after)-float(event.tangent_angle_before)
			check122(absf(actual_turn-lever.cross(Vector2.RIGHT)*tangent/inertia)<.0000001,"Candidate friction uses a stale contact lever")
		elif indicator>.00002:old_assisting122+=1
		output.append({"local":local,"actual_post_normal_travel":travel,"normal_multiplier":normal,"tangent_multiplier":tangent,"slip_sign_indicator":indicator})
	return output

func fixture122(pelvic:bool,facing:int,local_x:float,angle:float,depth:float,slip:float,two_points:bool,reverse:bool)->Dictionary:
	angle*=facing;slip*=facing
	var locals:Array=[Vector2(local_x*facing,10)]
	if two_points:locals=[Vector2(-11*facing,10),Vector2(11*facing,10)]
	if reverse:locals.reverse()
	var minimum_y=INF
	for local in locals:minimum_y=minf(minimum_y,Vector2(local).rotated(angle).y)
	var position=Vector2(0,depth-minimum_y)
	var old=make122("old",pelvic,locals,position,angle,slip)
	var fixed=make122("fixed",pelvic,locals,position,angle,slip)
	var normal_old=make122("old",pelvic,locals,position,angle,slip,true)
	var normal_fixed=make122("fixed",pelvic,locals,position,angle,slip,true)
	var raw_old=make122("raw_old",pelvic,locals,position,angle,slip)
	var raw_fixed=make122("raw_fixed",pelvic,locals,position,angle,slip)
	for body in [old,fixed,normal_old,normal_fixed,raw_old,raw_fixed]:solve122(body,pelvic)
	check122(state122(old,pelvic)==state122(raw_old,pelvic),"Reference probe changed actual floor solve")
	check122(state122(fixed,pelvic)==state122(raw_fixed,pelvic),"Candidate probe changed actual floor solve")
	check122(state122(normal_old,pelvic)==state122(normal_fixed,pelvic),"Candidate changed normal-only solve or contact eligibility")
	if not two_points and depth<=0.0:
		check122(fixed.probe_events122.is_empty() and old.probe_events122.is_empty(),"Nonpenetrating contact produced a constraint")
		check122(state122(fixed,pelvic)[0]==position and state122(fixed,pelvic)[1]==angle,"Nonpenetrating contact moved the body")
	if not two_points and local_x==0.0 and angle==0.0:
		check122(state122(old,pelvic)==state122(fixed,pelvic),"Unturned normal at r.x=0 changed")
	var old_events=audit122(old,pelvic,false)
	var fixed_events=audit122(fixed,pelvic,true)
	return {"pelvic":pelvic,"facing":facing,"local_x":local_x,"angle":angle,"depth":depth,"slip":slip,"two_points":two_points,"reverse":reverse,"old":old_events,"fixed":fixed_events,"position":state122(fixed,pelvic)[0],"rotation":state122(fixed,pelvic)[1]}

func pair122(pelvic:bool,local_x:float,angle:float,depth:float,slip:float,two_points:bool,reverse:bool)->void:
	var left=fixture122(pelvic,1,local_x,angle,depth,slip,two_points,reverse)
	var right=fixture122(pelvic,-1,local_x,angle,depth,slip,two_points,reverse)
	check122(absf(Vector2(left.position).x+Vector2(right.position).x)<.0001 and absf(Vector2(left.position).y-Vector2(right.position).y)<.0001 and absf(float(left.rotation)+float(right.rotation))<.000001,"Floor contact is not reflection symmetric")
	rows122.append(left);rows122.append(right)

func run()->void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):report122=argument.trim_prefix("--report=")
	var state=root.get_node_or_null("GameState")
	if report122.is_empty() or FileAccess.file_exists(report122) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args() or state==null or not str(state.save_path).contains("qa_"):quit(2);return
	if not verify122():push_error("FLOOR_FRICTION122 invalid frozen X manifest");quit(2);return
	for pelvic in [false,true]:
		for local_x in [-11.0,0.0,11.0]:
			for angle in [-.3,0.0,.4]:
				for depth in [-1.0,0.0,.1,1.5]:
					# Exact zero-depth requires exact representable contact geometry.
					if depth==0.0 and angle!=0.0:continue
					for slip in [-.002,0.0,.002]:pair122(pelvic,local_x,angle,depth,slip,false,false)
		for angle in [-.3,0.0,.4]:
			for depth in [.1,1.5]:
				for slip in [-.002,0.0,.002]:
					for reverse in [false,true]:pair122(pelvic,11.0,angle,depth,slip,true,reverse)
	check122(old_assisting122>0,"Fixtures did not reproduce old post-normal assisting friction")
	var output=FileAccess.open(report122,FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify({"passed":failures122.is_empty(),"failures":failures122,"checks":checks122,"fixtures":rows122.size(),"old_assisting_cases":old_assisting122,"proof":proof122,"rows":rows122,"scope":"Real inherited U/X floor functions. Push-call probes are checked against uninstrumented bodies. Actual post-normal displacement and incremental body motion check sign, budget and lever; normal-only controls retain point order. No modified normals, friction coefficients, tissue or forced poses.","limits":"Local position-constraint diagnostics, not natural settling, gameplay, energy conservation, GPU motion or human acceptance. Both two-point orders tested individually; no claim that finite sequential solves are order independent."},"\t"))
	output.close();print("FLOOR_FRICTION122 fixtures=",rows122.size()," checks=",checks122," old_assisting=",old_assisting122," failures=",failures122);quit(0 if failures122.is_empty() else 1)
