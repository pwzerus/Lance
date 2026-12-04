extends "res://tests/test_experience123_contact_refresh.gd"
## Portable boot-contact subset plus true support/current-endpoint semantics.
## Rigid head/shield extension friction is deliberately outside this fix's scope.
var support_rows123:Array=[]

func support_body123():
	var body=factories123.raw.new();body.build(captured123.duplicate(true));body.translate(-body.system_centre())
	body.touching.resize(body.COUNT);body.touching.fill(0);body.contacts.clear();body.age=2.0
	body.chest_contact115=false;body.pelvis_contact115=false;body.core_contact=false
	body.latest_ground_contact123.clear()
	return body

func support_pose123(body)->PackedByteArray:
	var feet=[]
	for key in body.feet115:feet.append([key,body.feet115[key].angle])
	return var_to_bytes([body.x,body.theta,body.pelvis_x,body.pelvis_theta,body.p,body.shield_theta115,feet])

func support_velocity123(body)->PackedByteArray:
	var feet=[]
	for key in body.feet115:feet.append([key,body.feet115[key].omega])
	return var_to_bytes([body.v,body.omega,body.pelvis_v,body.pelvis_omega,body.vel,body.shield_omega115,feet])

func support_energy123(body)->float:
	var result:float=.5*body.mass*body.v.length_squared()+.5*body.inertia*body.omega*body.omega+.5*body.pelvis_mass*body.pelvis_v.length_squared()+.5*body.pelvis_inertia*body.pelvis_omega*body.pelvis_omega
	for i in range(body.COUNT):result+=.5*body.vel[i].length_squared()/body.inv_mass[i]
	result+=.5*body.shield_inertia115*body.shield_omega115*body.shield_omega115
	for foot in body.feet115.values():result+=.5*float(foot.inertia)*float(foot.omega)*float(foot.omega)
	return result

func support_matrix123(pivot:String,part:String,fresh:bool,h:float,direction:float)->void:
	current_case123="support/%s/%s/fresh%s/f%d/h%.6f"%[pivot,part,str(fresh),int(captured123.facing),h]
	var body=support_body123();body.motor_step115=h
	body.chest_contact115=pivot=="chest";body.pelvis_contact115=pivot=="pelvis"
	if pivot!="none":body.contacts[pivot]=body.age
	if part!="none":
		body.contacts[part]=body.age if fresh else body.age-h
		body.latest_ground_contact123[part]=body.age if fresh else body.age-h
	var supported=pivot in ["chest","pelvis","head","left_shoulder","right_shoulder"]
	check123(body._gravity_pivot_supported123()==supported,"Only actual trunk/head/shoulder support qualifies")
	var actual=[]
	for i in [0,1,2,3]:actual.append(body._arm_gravity_free123(body.fast_joints115[i]))
	var expected=[not (fresh and part in ["left_elbow","left_hand"]),not (fresh and part=="left_hand"),not (fresh and part in ["right_elbow","right_hand"]),not (fresh and part=="right_hand")]
	check123(actual==expected,"Current endpoint excludes exactly its constrained arm mode")
	check123(body._ground_contact_now123("shield")==(fresh and part=="shield"),"Shield eligibility uses its own current contact")
	body.v=Vector2(3,-2)*direction;body.pelvis_v=Vector2(-2,1)*direction;body.omega=.3*direction;body.pelvis_omega=-.2*direction
	for i in range(body.COUNT):body.vel[i]=Vector2(10.0+i*7.0,-20.0+i*3.0)*direction
	body.shield_omega115=2.0*direction
	for foot in body.feet115.values():foot.omega=.4*direction
	var pose=support_pose123(body);var energy=support_energy123(body);var momentum:Vector2=body.linear_momentum();var angular:float=body.angular_momentum(Vector2.ZERO)
	body._damp_joints(h)
	var le:float=body.linear_momentum().distance_to(momentum);var ae:float=absf(body.angular_momentum(Vector2.ZERO)-angular);var gain=support_energy123(body)-energy
	check123(support_pose123(body)==pose,"Support damping does not move any body/particle/shield/boot pose")
	check123(le<.003 and ae<.1,"Support damping preserves internal linear/angular momentum")
	check123(gain<=maxf(.02,energy*.000001),"Support damping does not add total kinetic energy")
	body.v=Vector2.ZERO;body.omega=0.0;body.pelvis_v=Vector2.ZERO;body.pelvis_omega=0.0;body.vel.fill(Vector2.ZERO);body.shield_omega115=0.0
	for foot in body.feet115.values():foot.omega=0.0
	var quiet=support_velocity123(body);body._damp_joints(h)
	check123(support_velocity123(body)==quiet,"Support adds no force at zero motion")
	support_rows123.append({"kind":"eligibility","pivot":pivot,"part":part,"fresh":fresh,"facing":body.facing,"mass":body.mass,"h":h,"direction":direction,"linear_error":le,"angular_error":ae,"energy_change":gain})

func actual_contact123(body,part:String,place_floor:bool)->void:
	if part in ["head","shield"]:
		if place_floor:
			var lowest=-INF
			for offset in body.extensions[part].offsets:lowest=maxf(lowest,body._extension_point(body.extensions[part],false,offset).y)
			body.ground=lowest-.1
		body._extension_contact(part,part)
	else:
		var index:int=body.PARTICLE_NAMES.find(part)
		if place_floor:body.ground=body.p[index].y+float(body.radius[index])-.1
		body._point_contact(index,body.radius[index],part)

func continuous_contact123(part:String,h:float)->void:
	current_case123="continuous/%s/f%d/h%.6f"%[part,int(captured123.facing),h]
	var body=support_body123();body.motor_step115=h;var first=body.age+h
	for step in range(4):
		body.age+=h;actual_contact123(body,part,true)
		check123(body._ground_contact_now123(part),"All four actual repeated substep contacts remain current")
		check123(float(body.contacts.get(part,-1))==first,"Repeated contact preserves original first-touch history")
		check123(float(body.latest_ground_contact123.get(part,-1))==body.age,"Every actual contact refreshes independent current timestamp")
	for step in range(2):
		body.age+=h;body.ground+=1000.0;actual_contact123(body,part,false)
		check123(not body._ground_contact_now123(part),"Actual lift-off expires endpoint contact despite retained first touch")
	body.age+=h;actual_contact123(body,part,true)
	check123(body._ground_contact_now123(part),"Actual re-contact restores current timestamp")
	check123(float(body.contacts.get(part,-1))==first,"Re-contact does not rewrite the original first-touch history")
	support_rows123.append({"kind":"continuous","part":part,"h":h,"facing":body.facing,"mass":body.mass,"first":first,"last":body.latest_ground_contact123.get(part,-1)})

func actual_pivots123()->void:
	current_case123="actual_head_pivot/f%d"%int(captured123.facing)
	var body=support_body123();body.motor_step115=1.0/480.0;actual_contact123(body,"head",true)
	check123(body.contacts.has("head") and body.core_contact and not body.chest_contact115 and not body.pelvis_contact115,"Actual head normal supports the body without false chest/pelvis contact")
	check123(body._gravity_pivot_supported123(),"Actual head-only support enables existing gravity damping")

func run()->void:
	var report="";var expected_sha="";var seen:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		var key=argument.get_slice("=",0)
		if seen.has(key) or key not in ["--report","--solver","--body-sha","--test-profile"]:quit(2);return
		seen[key]=true
		if argument.begins_with("--report="):report=argument.trim_prefix("--report=").replace("\\","/")
		if argument.begins_with("--solver="):selected_solver123=argument.trim_prefix("--solver=").replace("\\","/")
		if argument.begins_with("--body-sha="):expected_sha=argument.trim_prefix("--body-sha=")
	var state=root.get_node_or_null("GameState")
	if report.is_empty() or not report.is_absolute_path() or report!=report.simplify_path() or FileAccess.file_exists(report) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args() or state==null or not str(state.save_path).contains("qa_"):quit(2);return
	if selected_solver123!=BODY123 and (expected_sha.length()!=64 or FileAccess.get_sha256(selected_solver123)!=expected_sha):quit(2);return
	if not expected_sha.is_empty() and FileAccess.get_sha256(selected_solver123)!=expected_sha:quit(2);return
	if not verify123():push_error("BODY_SUPPORT123 factory verification failed");quit(2);return
	sources123["res://tests/test_experience123_contact_refresh.gd"]=FileAccess.get_sha256("res://tests/test_experience123_contact_refresh.gd")
	proof123.sources=sources123.duplicate()
	var items=Catalogue123.load_items()
	var kit={"armor":"eng_armor_5","helmet":"de_helmet_1","lance":"de_lance_long_1","shield":"de_shield_0","horse":"horse_bay","caparison":"caparison_none","crest":"crest_bend"}
	var stats=Catalogue123.stats(items,kit);var specs=[]
	# These are exactly the boot fixtures from the original 512-contact matrix.
	for key in ["boot_n","boot_f"]:
		for variant in ["full","mixed"]:
			for turn in [-.8,.8]:specs.append({"key":key,"variant":variant,"turn":turn,"foot_delta":.4})
		for variant in ["pure_zero","pure_one"]:specs.append({"key":key,"variant":variant,"turn":.4,"foot_delta":-.3})
	for facing in [1,-1]:
		var model=Model123.new("war",stats,stats,123731);model.fighters[0].direction=facing;model.fighters[0].x=0.0
		model._ensure_body115(0);captured123=model.bodies115[0].captured.data.duplicate(true)
		for spec in specs:
			for depth in [-1.0,0.0,.15,1.5]:
				for slip in [-.002,0.0,.002]:fixture123(spec,depth,slip)
				if depth>0.0:fixture123(spec,depth,0.0,true)
		for key in ["boot_n","boot_f"]:fixture123({"key":key,"variant":"mixed","turn":.8,"foot_delta":.4,"roll":0.0,"vertical_slip":.4},1.5,.002)
	current_case123="boot_coverage"
	check123(rows123.size()==340,"All 340 original boot fixtures are retained")
	check123(mixed_calls123>0 and cuff_calls123>0 and feedback_cases123>0,"Actual mixed skin, upper cuff and impact feedback are covered")
	for key in ["boot_n","boot_f"]:check123(int(key_calls123.get(key,0))>0,"Actual tangent calls missing for "+key)
	var sample=factories123.raw.new()
	var support_available=sample.has_method("_ground_contact_now123") and sample.has_method("_arm_gravity_free123") and sample.has_method("_gravity_pivot_supported123")
	current_case123="support_coverage";check123(support_available,"Required real support/current-endpoint semantics are absent")
	if support_available:
		for armor in ["it_armor_0","eng_armor_5"]:
			kit.armor=armor;stats=Catalogue123.stats(items,kit)
			for facing in [1,-1]:
				var model=Model123.new("war",stats,stats,123456);model.fighters[0].direction=facing;model.fighters[0].x=0.0
				model._ensure_body115(0);captured123=model.bodies115[0].captured.data.duplicate(true)
				for h in [1.0/480.0,1.0/120.0]:
					for pivot in ["none","near_shin","chest","pelvis","head","left_shoulder","right_shoulder"]:
						for part in ["none","left_elbow","left_hand","right_elbow","right_hand","shield","near_shin"]:
							for fresh in [false,true]:
								for direction in [-1.0,1.0]:support_matrix123(pivot,part,fresh,h,direction)
					for part in ["left_elbow","left_hand","right_elbow","right_hand","shield"]:continuous_contact123(part,h)
				actual_pivots123()
	current_case123="source_stability"
	for path in sources123:check123(FileAccess.get_sha256(str(path))==str(sources123[path]),"Source changed during run: "+str(path))
	FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"schema":"body-support123-v1","complete":true,"passed":failures123.is_empty(),"failures":failures123,"checks":checks123,"boot_fixtures":rows123.size(),"support_fixtures":support_rows123.size(),"mixed_weight_tangent_calls":mixed_calls123,"cuff_only_contacts":cuff_calls123,"feedback_cases":feedback_cases123,"actual_tangent_calls_by_part":key_calls123,"proof":proof123,"boot_rows":rows123,"support_rows":support_rows123,"scope":"Original portable contact observer and all 340 boot-subset fixtures; real head support, fresh/stale endpoint eligibility, repeated four-substep ground/lift-off/re-contact, internal full-damping energy/momentum/no-pose/quiet checks. Production default; explicit candidate SHA required.","limits":"Rigid head/shield extension friction is not fixed or accepted by this test. Head contact here checks support recognition only. No whole-body settling, rendering, fairness, performance or player acceptance."},"\t"))
	print("BODY_SUPPORT123 boots=",rows123.size()," support=",support_rows123.size()," checks=",checks123," failures=",failures123.size())
	quit(0 if failures123.is_empty() else 1)
