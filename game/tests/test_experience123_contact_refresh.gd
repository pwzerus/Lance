extends SceneTree
## Portable local regression of actual body extension/skin floor contacts.
## Default: production Body. --solver selects an explicit candidate for preview.
## No frozen logs, historical baseline, source-specific expected SHA, or engine run
## is required by this test. Geometry and impulse are observed at the real calls.
const Model123=preload("res://scripts/core/joust_match.gd")
const Catalogue123=preload("res://scripts/core/catalogue.gd")
const BODY123="res://scripts/visual/rider_body114.gd"
const PROBE123="res://tests/support/contact_probe123.gd"
var factories123:Dictionary={}
var captured123:Dictionary={}
var failures123:Array=[]
var rows123:Array=[]
var checks123=0
var proof123:Dictionary={}
var sources123:Dictionary={}
var mixed_calls123=0
var cuff_calls123=0
var feedback_cases123=0
var key_calls123:Dictionary={}
var current_case123=""
var selected_solver123=BODY123

func _initialize()->void:call_deferred("run")

func check123(ok:bool,label:String)->void:
	checks123+=1
	if not ok:
		var message=current_case123+": "+label
		if message not in failures123 and failures123.size()<256:failures123.append(message)

func capture_sources123(folder:String)->bool:
	var directory=DirAccess.open(folder)
	if directory==null:return false
	for child in directory.get_directories():
		if not capture_sources123(folder.path_join(child)):return false
	for name in directory.get_files():
		if name.ends_with(".gd") or name.ends_with(".json"):
			var path=folder.path_join(name);sources123[path]=FileAccess.get_sha256(path)
	return true

func verify123()->bool:
	var model_script:Script=load("res://scripts/core/joust_match.gd")
	if model_script==null or model_script!=Model123 or not model_script.can_instantiate():return false
	var mounted:Variant=model_script.get_script_constant_map().get("Mounted115")
	if not mounted is Script or mounted.resource_path!="res://scripts/core/mounted_body115.gd":return false
	var production_body:Variant=mounted.get_script_constant_map().get("Body")
	if not production_body is Script or production_body.resource_path!=BODY123:return false
	if not selected_solver123.begins_with("res://") and not selected_solver123.is_absolute_path():return false
	if selected_solver123!=selected_solver123.simplify_path() or not selected_solver123.ends_with(".gd") or not FileAccess.file_exists(selected_solver123):return false
	var selected:Script=load(selected_solver123)
	if selected==null or not selected.can_instantiate():return false
	var helper_source=FileAccess.get_file_as_string(PROBE123).replace("\r\n","\n")
	var first_line="extends \""+BODY123+"\"\n"
	if not helper_source.begins_with(first_line):return false
	var probe_script:Script
	var source=helper_source
	if selected_solver123==BODY123:
		if selected!=production_body:return false
		probe_script=load(PROBE123)
	else:
		# Identical observer source except its explicit base class. The inherited
		# solver methods themselves are neither copied nor rewritten by this test.
		source="extends "+JSON.stringify(selected_solver123)+"\n"+helper_source.substr(first_line.length())
		var dynamic_probe=GDScript.new();dynamic_probe.source_code=source
		if dynamic_probe.reload()!=OK:return false
		probe_script=dynamic_probe
	if probe_script==null or not probe_script.can_instantiate() or probe_script.get_base_script()!=selected:return false
	if not capture_sources123("res://scripts") or not capture_sources123("res://data"):return false
	for path in ["res://project.godot",get_script().resource_path,PROBE123,selected_solver123]:sources123[path]=FileAccess.get_sha256(path)
	for path in sources123:
		if str(sources123[path]).is_empty():return false
	factories123={"probe":probe_script,"raw":selected}
	proof123={"selected_solver":selected_solver123,"production_mode":selected_solver123==BODY123,"sources":sources123.duplicate(),"observer_source_sha256":source.sha256_text(),"observer_base_only_substitution":source.substr(source.find("\n")+1)==helper_source.substr(first_line.length()),"actual_capture_model":"res://scripts/core/joust_match.gd","actual_inherited_solver":selected.resource_path}
	return bool(proof123.observer_base_only_substitution)

func state123(body)->Dictionary:
	var feet:Dictionary={}
	for key in body.feet115:feet[key]=[body.feet115[key].angle,body.feet115[key].get("ground_roll117",0.0)]
	return {"x":body.x,"theta":body.theta,"pelvis_x":body.pelvis_x,"pelvis_theta":body.pelvis_theta,"p":body.p.duplicate(),"shield_theta":body.shield_theta115,"feet":feet,"shield_roll_loss":body.shield_ground_roll117,"contacts":body.contacts.duplicate(true),"feedback":body.ground_feedback117.duplicate(true),"touching":body.touching.duplicate(),"core":body.core_contact}

func material_point123(body,data:Dictionary,locator:Dictionary)->Vector2:
	if not bool(locator.skin):return body._extension_point(data,false,locator.offset)
	var ids:Vector3i=locator.ids;var weights:Vector3=locator.weights
	var finish:Vector2=body.p[data.b]
	var angle:float=(finish-Vector2(body.p[data.a])).angle()-float(data.angle0)
	var blend:float=wrapf(float(body.feet115[data.foot115].angle)-angle,-PI,PI)
	var point:Vector2=finish
	for index in range(3):
		if weights[index]==0.0:continue
		var vertex:int=ids[index]
		point+=Vector2(data.skin_offsets115[vertex]).rotated(angle+blend*float(data.skin_weights115[vertex]))*weights[index]
	return point

func locators123(data:Dictionary)->Array:
	var result:Array=[]
	if data.has("skin_offsets115"):
		for sample in data.skin_samples115:result.append({"skin":true,"ids":sample[0],"weights":sample[1]})
	else:
		for offset in data.offsets:result.append({"skin":false,"offset":offset})
	return result

func restrict_sample123(data:Dictionary,variant:String)->void:
	if variant=="full":return
	var weights:PackedFloat64Array=data.skin_weights115
	var ids=Vector3i.ZERO
	for part in range(3):
		var target:float=[0.0,.5,1.0][part]
		var error:float=INF
		for index in range(weights.size()):
			var difference:float=absf(weights[index]-target)
			if difference<error:error=difference;ids[part]=index
	if variant=="pure_zero":ids=Vector3i(ids.x,ids.x,ids.x)
	if variant=="pure_one":ids=Vector3i(ids.z,ids.z,ids.z)
	data.skin_samples115=[[ids,Vector3(.25,.25,.5)]]
	for key in ["skin_indices216","skin_barycentric216","skin_sample_ankle117","previous_skin_tick116","previous_skin_points116"]:data.erase(key)

func make123(factory:String,spec:Dictionary,depth:float,slip:float,normal_only:bool=false):
	var body=factories123[factory].new()
	body.build(captured123.duplicate(true))
	body.translate(-body.system_centre())
	var turn:float=float(spec.turn)
	body.x=body.x.rotated(turn);body.pelvis_x=body.pelvis_x.rotated(turn)
	body.theta+=turn;body.pelvis_theta+=turn;body.shield_theta115+=turn
	for index in range(body.p.size()):body.p[index]=body.p[index].rotated(turn)
	for foot in body.feet115.values():foot.angle=float(foot.angle)+turn+float(spec.get("foot_delta",0.0));foot.ground_roll117=0.0
	body.shield_roll=float(spec.get("roll",0.0))
	body.touching.resize(body.COUNT);body.touching.fill(0)
	body.motor_step115=1.0/480.0;body.age=.25
	body.collect_ground_feedback117=true
	var data:Dictionary=body.extensions[spec.key]
	if data.has("skin_offsets115"):restrict_sample123(data,str(spec.variant))
	var deepest:float=-INF
	for locator in locators123(data):deepest=maxf(deepest,material_point123(body,data,locator).y)
	body.ground=deepest-depth
	body.x_prev=body.x-Vector2(slip,0);body.pelvis_prev=body.pelvis_x-Vector2(slip,0)
	body.theta_prev=body.theta;body.pelvis_theta_prev=body.pelvis_theta;body.shield_previous115=body.shield_theta115
	for index in range(body.p.size()):body.prev[index]=body.p[index]-Vector2(slip,float(spec.get("vertical_slip",0.0)))
	for foot in body.feet115.values():foot.previous=foot.angle
	if factory=="probe":body.normal_only123=normal_only
	return body

func solve123(body,key:String)->void:
	body._extension_contact(key,{"boot_n":"near_shin","boot_f":"far_shin","head":"head","shield":"shield"}[key])

func audit123(body,key:String)->Array:
	var result:Array=[]
	for event in body.contact_events123:
		var normal:Dictionary=event.normal
		var actual_slide:float=float(event.actual_travel)
		var tangent:float=float(event.signed_multiplier)
		var sign_indicator:float=tangent*actual_slide
		var point_error:float=Vector2(event.actual_point).distance_to(event.supplied_point)
		var lever_error:float=0.0
		check123(float(normal.material.source_error)<.0005,"Observer could not locate selected actual material point")
		check123(float(normal.multiplier)>0.0,"Normal constraint is not compressive")
		check123(absf(tangent)<=float(event.limit)+.000001,"Tangential multiplier exceeded supplied budget")
		check123(float(event.limit)<=.25*float(normal.multiplier)+.000001,"Tangential budget exceeded original maximum coefficient")
		check123(Vector2(event.position_impulse).distance_to(Vector2(tangent,0))<.003,"Actual mass-weighted positional impulse differs from signed tangent")
		check123(sign_indicator<=.00001,"Friction assists actual post-normal slip")
		check123(point_error<.0001,"Friction used a stale material point")
		check123(absf(float(event.distance)+actual_slide)<.0001,"Friction ignored post-normal slip")
		if Vector2(event.supplied_foot_lever).is_finite():
			lever_error=Vector2(event.supplied_foot_lever).distance_to(event.numeric_foot_lever)
			check123(lever_error<.012,"Mixed three-vertex foot lever disagrees with angular finite difference")
		key_calls123[key]=int(key_calls123.get(key,0))+1
		check123(body.feedback_calls123.size()==1,"Actual normal contact did not emit exactly one feedback observation")
		if body.feedback_calls123.size()==1:
			var feedback:Dictionary=body.feedback_calls123[0]
			check123(Vector2(feedback.point)==Vector2(normal.point_before),"Ground feedback moved from pre-normal collision point")
			check123(Vector2(feedback.before).distance_to(Vector2(normal.old_point))<.0001,"Ground feedback changed previous material point")
		result.append({"slide_after_normal":actual_slide,"normal_multiplier":normal.multiplier,"tangent_multiplier":tangent,"budget":event.limit,"slip_sign_indicator":sign_indicator,"point_error":point_error,"foot_lever_numeric_error":lever_error,"old_slide":Vector2(normal.point_before).x-Vector2(normal.old_point).x})
	return result

func fixture123(spec:Dictionary,depth:float,requested_slip:float,reversal:bool=false)->void:
	var slip:float=requested_slip
	if reversal:
		var seed_body=make123("probe",spec,depth,0.0,true)
		solve123(seed_body,str(spec.key))
		if not seed_body.contact_events123.is_empty():slip=-.5*float(seed_body.contact_events123[0].actual_travel)
	current_case123="%s/%s/f%d/t%.2f/d%.2f/s%.6f/r%s/v%.1f"%[spec.key,spec.variant,int(captured123.facing),float(spec.turn),depth,slip,str(reversal),float(spec.get("vertical_slip",0.0))]
	var body=make123("probe",spec,depth,slip)
	var raw=make123("raw",spec,depth,slip)
	var initial:Dictionary=state123(body)
	solve123(body,str(spec.key));solve123(raw,str(spec.key))
	check123(state123(body)==state123(raw),"Observer changed actual solver contact response or feedback")
	if depth<=0.0:
		check123(state123(body)==initial,"Zero penetration or gap changed body/contact state")
		check123(body.contact_events123.is_empty() and body.feedback_calls123.is_empty(),"Zero penetration or gap produced contact/feedback")
	if str(spec.variant)=="mixed" and not body.contact_events123.is_empty():
		var data:Dictionary=body.extensions[spec.key]
		var ids:Vector3i=data.skin_samples115[0][0]
		var selected:Vector3=Vector3(data.skin_weights115[ids.x],data.skin_weights115[ids.y],data.skin_weights115[ids.z])
		check123(ids.x!=ids.y and ids.x!=ids.z and ids.y!=ids.z and selected.x<selected.y and selected.y<selected.z,"Mixed triangle did not exercise three distinct skin weights")
		mixed_calls123+=1
	if depth>0 and str(spec.key).begins_with("boot") and body.contact_events123.is_empty() and state123(body)!=initial:
		cuff_calls123+=1
	if not body.ground_feedback117.is_empty():
		feedback_cases123+=1
		check123(not body.contact_events123.is_empty(),"Unexpected impact feedback outside observed normal path")
	var events:Array=audit123(body,str(spec.key))
	rows123.append({"case":current_case123,"spec":spec,"facing":captured123.facing,"depth":depth,"slip":slip,"adaptive_reversal":reversal,"events":events,"feedback":body.ground_feedback117.duplicate(true),"observed_equals_raw":state123(body)==state123(raw)})

func run()->void:
	var report="";var seen:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		var key=argument.get_slice("=",0)
		if seen.has(key) or key not in ["--report","--solver","--test-profile"]:quit(2);return
		seen[key]=true
		if argument.begins_with("--report="):report=argument.trim_prefix("--report=").replace("\\","/")
		if argument.begins_with("--solver="):selected_solver123=argument.trim_prefix("--solver=").replace("\\","/")
	var state=root.get_node_or_null("GameState")
	if report.is_empty() or not report.is_absolute_path() or report!=report.simplify_path() or FileAccess.file_exists(report) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args() or state==null or not str(state.save_path).contains("qa_"):quit(2);return
	if not verify123():push_error("CONTACT_REFRESH123 production/candidate factory verification failed");quit(2);return
	var items=Catalogue123.load_items()
	var stats=Catalogue123.stats(items,{"armor":"eng_armor_5","helmet":"de_helmet_1","lance":"de_lance_long_1","shield":"de_shield_0","horse":"horse_bay","caparison":"caparison_none","crest":"crest_bend"})
	var specs:Array=[]
	for turn in [-.8,.8]:
		for roll in [0.0,.9]:specs.append({"key":"shield","variant":"outline","turn":turn,"roll":roll})
		specs.append({"key":"head","variant":"outline","turn":turn})
	for key in ["boot_n","boot_f"]:
		for variant in ["full","mixed"]:
			for turn in [-.8,.8]:specs.append({"key":key,"variant":variant,"turn":turn,"foot_delta":.4})
		for variant in ["pure_zero","pure_one"]:specs.append({"key":key,"variant":variant,"turn":.4,"foot_delta":-.3})
	for facing in [1,-1]:
		var model=Model123.new("war",stats,stats,123731)
		model.fighters[0].direction=facing;model.fighters[0].x=0.0
		model._ensure_body115(0)
		captured123=model.bodies115[0].captured.data.duplicate(true)
		for spec in specs:
			for depth in [-1.0,0.0,.15,1.5]:
				for slip in [-.002,0.0,.002]:fixture123(spec,depth,slip)
				if depth>0.0:fixture123(spec,depth,0.0,true)
		for key in ["shield","head","boot_n","boot_f"]:
			fixture123({"key":key,"variant":"mixed" if key.begins_with("boot") else "outline","turn":.8,"foot_delta":.4,"roll":0.0,"vertical_slip":.4},1.5,.002)
	current_case123="coverage"
	check123(rows123.size()==512,"Expected all 504 original material fixtures plus eight impact-feedback fixtures")
	check123(mixed_calls123>0,"No mixed-weight actual skin contact exercised")
	check123(cuff_calls123>0,"No upper-cuff knee-only contact exercised")
	check123(feedback_cases123>0,"No actual ground impact feedback exercised")
	for key in ["shield","head","boot_n","boot_f"]:check123(int(key_calls123.get(key,0))>0,"No actual tangent calls for "+key)
	for path in sources123:check123(FileAccess.get_sha256(str(path))==str(sources123[path]),"Source changed during run: "+str(path))
	var output=FileAccess.open(report,FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify({"schema":"experience123-contact-refresh-v1","complete":true,"passed":failures123.is_empty(),"failures":failures123,"checks":checks123,"fixtures":rows123.size(),"mixed_weight_tangent_calls":mixed_calls123,"cuff_only_contacts":cuff_calls123,"feedback_cases":feedback_cases123,"actual_tangent_calls_by_part":key_calls123,"proof":proof123,"rows":rows123,"scope":"Actual captured production body, actual inherited extension and foot-skin contact methods; both facings, outline roll, zero penetration/gap, full captured skin and three-weight material samples, adaptive slip reversals, positional friction direction/cap, independent angular finite difference, original pre-normal feedback and probe/raw state equality.","limits":"Local contact diagnostics only. Sign product is positional multiplier times actual material travel, not a claim of total energy conservation. Pure/mixed samples isolate materials from the captured mesh. No whole-body settling, rendering, fairness, performance or player acceptance."},"\t"))
	output.close();print("CONTACT_REFRESH123 fixtures=",rows123.size()," checks=",checks123," failures=",failures123.size())
	var code=0 if failures123.is_empty() else 1
	captured123.clear();factories123.clear()
	call_deferred("exit123",code)

func exit123(code:int)->void:quit(code)
