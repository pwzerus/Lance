extends "test_experience122_solver.gd"
## Finite, exact-state timing observer. Only root runs it under memory protection.
const MODEL123=preload("res://scripts/core/joust_match.gd")
const CATALOGUE123=preload("res://scripts/core/catalogue.gd")
const DIRECTORY123="E:/GALUMU/docs/development/logs/experience123-c14-profile/"
const CAMPAIGN123=preload("res://scripts/core/campaign.gd")
const SHARED_IDS123=[18,35,49,53,108,113]
const DT123=1.0/120.0
const TICKS123=720
var manifest123:Dictionary={}
var rows123:Array=[]
var sources123:Dictionary={}
var manifest_path123=""
var reference123:Script
var candidate123:Script
var body_fields123:Array=[]

func run()->void:
	var arguments:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		for key in ["report","input"]:
			if argument.begins_with("--"+key+"="):
				if arguments.has(key):push_error("PROFILE123 duplicate argument");quit(2);return
				arguments[key]=argument.trim_prefix("--"+key+"=")
		if argument in ["--measure-only","--trace099"]:push_error("PROFILE123 disallows relaxed checks or extra tracing");quit(2);return
	report_path=str(arguments.get("report",""));manifest_path123=str(arguments.get("input",""))
	var state=root.get_node_or_null("GameState")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or FileAccess.file_exists(report_path+".partial") or state==null or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not verify123():push_error("PROFILE123 manifest or stripping proof differs");quit(2);return
	reference123=load(str(manifest123.reference.path));candidate123=load(str(manifest123.candidate.path))
	if reference123==null or candidate123==null or not reference123.can_instantiate() or not candidate123.can_instantiate():quit(2);return
	var probe=reference123.new()
	for property in probe.get_property_list():
		if int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE:body_fields123.append(str(property.name))
	for id in SHARED_IDS123:
		shared_case123(int(id),state.items)
		if not checkpoint123():quit(2);return
		if not failures.is_empty():finish123();return
	var kits={
		"starter":{"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"},
		"heavy":{"armor":"de_armor_5","helmet":"de_helmet_5","lance":"de_lance_stout_5","shield":"de_shield_5","horse":"horse_steady","caparison":"caparison_none","crest":"crest_bend"}}
	for kit in kits:
		for slot in kits[kit]:
			var item=CATALOGUE123.find(state.items,str(kits[kit][slot]))
			if item.is_empty() or str(item.get("slot",""))!=str(slot):check(false,"PROFILE123 missing kit item",{"kit":kit,"slot":slot});finish123();return
		mounted123(str(kit),CATALOGUE123.stats(state.items,kits[kit]))
		if not checkpoint123():quit(2);return
		if not failures.is_empty():finish123();return
	finish123()

func verify123()->bool:
	if manifest_path123!=DIRECTORY123+"manifest.json":return false
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(manifest_path123))
	if not parsed is Dictionary:return false
	manifest123=parsed
	sources123[manifest_path123]=FileAccess.get_sha256(manifest_path123).to_lower()
	if manifest123.get("schema","")!="experience123-current-group-profile-v1":return false
	if str(manifest123.reference.path)!=DIRECTORY123+"reference_body.gd" or str(manifest123.candidate.path)!=DIRECTORY123+"profile_body.gd":return false
	if str(manifest123.driver.path)!="res://tests/test_body_groups_current123.gd" or str(manifest123.production_body.path)!="res://scripts/visual/rider_body114.gd":return false
	for source in [manifest123.reference,manifest123.candidate,manifest123.driver,manifest123.production_body]+manifest123.dependencies:
		if FileAccess.get_sha256(str(source.path)).to_lower()!=str(source.sha256):return false
		sources123[str(source.path)]=str(source.sha256)
	for source in manifest123.sources:
		var path="E:/GALUMU/"+str(source.path)
		if FileAccess.get_sha256(path).to_lower()!=str(source.sha256):return false
		sources123[path]=str(source.sha256)
	for source in manifest123.frozen_sources:
		if FileAccess.get_sha256(str(source.path)).to_lower()!=str(source.sha256) or FileAccess.get_sha256(str(source.production_path)).to_lower()!=str(source.sha256):return false
		sources123[str(source.path)]=str(source.sha256)
	var stripped=FileAccess.get_file_as_string(str(manifest123.candidate.path))
	for replacement in manifest123.instrumentation_replacements:
		if stripped.count(str(replacement.observed))!=1:return false
		stripped=stripped.replace(str(replacement.observed),str(replacement.original))
	for block in manifest123.instrumentation_blocks:
		if stripped.count(str(block))!=1:return false
		stripped=stripped.replace(str(block),"")
	if stripped!=FileAccess.get_file_as_string(str(manifest123.reference.path)) or stripped.sha256_text()!=str(manifest123.stripped_sha256):return false
	return str(manifest123.stripped_sha256)==str(manifest123.production_body.sha256)

func equal123(a:Variant,b:Variant,depth:int=0)->bool:
	if depth>32 or typeof(a)!=typeof(b):return false
	if a is Array:
		if a.size()!=b.size():return false
		for index in range(a.size()):
			if not equal123(a[index],b[index],depth+1):return false
		return true
	if a is Dictionary:
		if a.size()!=b.size() or a.keys()!=b.keys():return false
		for key in a:
			if not equal123(a[key],b[key],depth+1):return false
		return true
	if a is Object:
		if a==null or b==null:return a==b
		if a is Node2D:
			if not b is Node2D or a.transform!=b.transform or a.visible!=b.visible or a.z_index!=b.z_index:return false
		if a is RigidBody2D:
			for key in ["linear_velocity","angular_velocity","mass","gravity_scale","linear_damp","angular_damp","collision_layer","collision_mask","continuous_cd","freeze","sleeping"]:
				if a.get(key)!=b.get(key):return false
		var fields=0
		for property in a.get_property_list():
			if not (int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE):continue
			fields+=1
			if not equal123(a.get(property.name),b.get(property.name),depth+1):return false
		return fields>0 or a is Node2D or a==b
	return a==b

func body_difference123(a,b)->String:
	for key in body_fields123:
		if not equal123(a.get(key),b.get(key)):return "body."+str(key)
	return ""

func actor_difference123(a,b)->String:
	var mismatch=body_difference123(a.body,b.body)
	if not mismatch.is_empty():return mismatch
	if a.transform!=b.transform:return "actor.transform"
	for property in a.get_property_list():
		if not (int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE) or str(property.name)=="body":continue
		if not equal123(a.get(property.name),b.get(property.name)):return "actor."+str(property.name)
	return ""

func shared_source123(id:int,items:Array,script:Script)->Dictionary:
	# Verbatim setup values and RNG order from test_physical_fuzz115.
	var rng=RandomNumberGenerator.new();rng.seed=115400+id
	var level=CAMPAIGN123.level(items,1+(id*17)%80)
	var stats=CATALOGUE123.stats(items,level.equipment)
	var model=MODEL123.new("war",stats,stats,115400+id)
	var f:Dictionary=model.fighters[0];var facing=1 if id%2==0 else -1
	f.x=1000.0 if id%4<2 else -1000.0;f.lane_y=32.0 if facing>0 else -32.0;f.direction=facing
	f.speed=rng.randf_range(180,460);f.gait_moving=true;f.gait_phase=rng.randf_range(0,TAU)
	f.lean=rng.randf_range(-1,1);f.guard=rng.randf_range(0,1);f.aim=rng.randf_range(-.6,.5)
	var zone=["head","body","flank","shield"][id%4]
	var force=rng.randf_range(45,125)
	model._ensure_body115(0)
	model.bodies115[0].body=Clone117.clone_body115(model.bodies115[0].body,script)
	return {"model":model,"fighter":f,"zone":zone,"force":force,"facing":facing,"level":level.number,"equipment":level.equipment}

func point_for_current123(body, zone:String, edge:bool)->Vector2:
	if zone=="head":return body.p[Body117.HEAD]+Vector2(18,-10)
	if zone=="flank":return body.pelvis_x+Vector2(15,-12)
	if zone=="shield":return body.p[Body117.HAND_L]+Vector2(0,-42 if edge else 0)
	return body.x+Vector2(22,-7)

func shared_case123(id:int,items:Array)->void:
	var stage=Node2D.new();root.add_child(stage)
	var pair=[shared_source123(id,items,reference123),shared_source123(id,items,candidate123)]
	var actors:Array=[null,null];var event_rows:Array=[[],[]];var impulses:Array=[{},{}]
	var cpu=PackedInt64Array([0,0]);var setup_cpu=PackedInt64Array([0,0])
	var detach=PackedFloat64Array([-1.0,-1.0]);var settled_at=PackedFloat64Array([-1.0,-1.0])
	var transfer_error=0.0;var first_mismatch=-1;var checked=0;var completed=false
	var mismatch=mounted_difference123(pair[0].model.bodies115[0],pair[1].model.bodies115[0])
	if mismatch.is_empty() and not equal123(pair[0].fighter,pair[1].fighter):mismatch="initial_fighter"
	if not mismatch.is_empty():first_mismatch=0
	if mismatch.is_empty():
		for tick in range(900):
			for index in ([0,1] if tick%2==0 else [1,0]):
				var item:Dictionary=pair[index];var model=item.model;var f:Dictionary=item.fighter
				if tick==144 and actors[index]==null:
					var physical=model.bodies115[0]
					impulses[index]={"zone":item.zone,"position":point_for_current123(physical.body,item.zone,id%3==0),"direction":-int(item.facing),"impulse":item.force,"defender_speed":f.speed,"ko_reason":"impact"}
					physical.queue_hit(impulses[index])
					if id%3==0:f.unconscious=true;f.ko=true
				f.x+=float(f.speed)*int(item.facing)/120.0
				f.gait_phase+=TAU*MODEL123.Gait.frequency(float(f.speed))/120.0
				if actors[index]==null:
					var at=Time.get_ticks_usec()
					model._advance_body115(0,DT123)
					cpu[index]+=Time.get_ticks_usec()-at
					var physical=model.bodies115[0]
					if physical.detached:
						detach[index]=(tick+1)/120.0
						var same_body=physical.body;var points=same_body.p.duplicate();var velocities=same_body.vel.duplicate()
						at=Time.get_ticks_usec()
						var payload=model.take_body115(0)
						var actor=Fallen.new();stage.add_child(actor);actor.setup(f,impulses[index],null,payload)
						actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
						setup_cpu[index]+=Time.get_ticks_usec()-at
						actors[index]=actor;connect_events122(actor,event_rows[index])
						if actor.body!=same_body:check(false,"CURRENT_GROUPS body identity changed",{"id":id,"side":index})
						for pindex in range(Body117.COUNT):transfer_error=maxf(transfer_error,maxf(points[pindex].distance_to(actor.body.p[pindex]),velocities[pindex].distance_to(actor.body.vel[pindex])))
				else:
					var at=Time.get_ticks_usec();actors[index].advance(DT123);cpu[index]+=Time.get_ticks_usec()-at
			checked+=1
			if (actors[0]==null)!=(actors[1]==null):mismatch="detach_state"
			elif actors[0]!=null:mismatch=actor_difference123(actors[0],actors[1])
			else:mismatch=mounted_difference123(pair[0].model.bodies115[0],pair[1].model.bodies115[0])
			if mismatch.is_empty() and not equal123(pair[0].fighter,pair[1].fighter):mismatch="fighter"
			if mismatch.is_empty() and not equal123(pair[0].model.events,pair[1].model.events):mismatch="model.events"
			if mismatch.is_empty() and not equal123(event_rows[0],event_rows[1]):mismatch="actor.events"
			if mismatch.is_empty() and not equal123(impulses[0],impulses[1]):mismatch="queued_hit"
			if not mismatch.is_empty():first_mismatch=tick+1;break
			# Preserve the original fixture's first-settled / six-second stop.
			if actors[0]!=null:
				if actors[0].settled:
					settled_at[0]=actors[0].age;settled_at[1]=actors[1].age;completed=true;break
				if actors[0].age>=6.0:completed=true;break
			if tick==899:completed=true
	var exact=mismatch.is_empty() and completed and failures.is_empty()
	check(exact,"CURRENT_GROUPS full shared fixture state and events exact",{"id":id,"field":mismatch,"tick":first_mismatch})
	check(transfer_error==0.0,"CURRENT_GROUPS no transfer position or velocity change",{"id":id,"error":transfer_error})
	var profiled=actors[1].body if actors[1]!=null else pair[1].model.bodies115[0].body
	rows123.append({"kind":"shared_original_fuzz_fixture","id":id,"level":pair[0].level,"equipment":pair[0].equipment,"zone":pair[0].zone,"facing":pair[0].facing,
		"exact":exact,"complete_original_stop":completed,"ticks_checked":checked,"first_mismatch":first_mismatch,"field":mismatch,"detach_times":Array(detach),"settled_at":Array(settled_at),"transfer_error":transfer_error,
		"unconscious":pair[0].fighter.unconscious,"final_gap":actors[0].support_gap() if actors[0]!=null else null,"unsupported_leg":actors[0]._unsupported_leg115() if actors[0]!=null else null,
		"advance_cpu_us":{"reference":int(cpu[0]),"instrumented":int(cpu[1]),"instrumentation_delta":int(cpu[1]-cpu[0]),"ratio":float(cpu[1])/maxi(1,cpu[0])},
		"transfer_setup_cpu_us":{"reference":int(setup_cpu[0]),"instrumented":int(setup_cpu[1])},"original_events":event_rows[0],"instrumented_events":event_rows[1],"profile":profiled.profile_summary123(),
		"scope":"Original physical_fuzz115 IDs, exact RNG/setup/input/impulse/transfer/first-settled stop. Outcome recorded, never reclassified as natural or accepted."})
	stage.free()

func mounted_difference123(a,b)->String:
	var mismatch=body_difference123(a.body,b.body)
	if not mismatch.is_empty():return mismatch
	for property in a.get_property_list():
		if not (int(property.usage)&PROPERTY_USAGE_SCRIPT_VARIABLE) or str(property.name)=="body":continue
		if not equal123(a.get(property.name),b.get(property.name)):return "mounted."+str(property.name)
	return ""

func mounted123(kit:String,stats:Dictionary)->void:
	var source=MODEL123.new("arena",stats,stats,123001)
	var sides:Array=[];var all_exact=true
	for side in range(2):
		var value:Dictionary=source.fighters[side].duplicate(true)
		value.erase("_body_pose115")
		value.x=0.0;value.prev_x=0.0;value.speed=0.0;value.gait_phase=.7
		value.gait_moving=false;value.lean=0.0;value.aim=-.08;value.guard=.43;value.guard_target=.43
		var targets:Dictionary=MODEL123.physical_targets115(value)
		var old=MODEL123.Mounted115.new();var measured=MODEL123.Mounted115.new()
		old.initialize(value.duplicate(true),targets.duplicate(true));measured.initialize(value.duplicate(true),targets.duplicate(true))
		old.body=Clone117.clone_body115(old.body,reference123);measured.body=Clone117.clone_body115(measured.body,candidate123)
		var mismatch=mounted_difference123(old,measured)
		var checked=0;var first_mismatch=-1 if mismatch.is_empty() else 0
		var cpu=PackedInt64Array([0,0])
		if mismatch.is_empty():
			for tick in range(TICKS123):
				var elapsed=(tick+1)*DT123
				value.prev_x=value.x
				value.speed=430.0*smoothstep(0.0,2.0,elapsed)*(1.0-smoothstep(4.0,6.0,elapsed))
				value.x=float(value.x)+float(value.speed)*int(value.direction)*DT123
				value.gait_phase=float(value.gait_phase)+DT123*lerpf(2.0,9.0,float(value.speed)/430.0)
				value.gait_moving=float(value.speed)>0.0;value.motion_drive=float(value.speed)/430.0
				value.pose_clock113=elapsed;value.lean=.35*sin(elapsed*.7)
				targets=MODEL123.physical_targets115(value)
				# Independent input containers; cloning/comparison excluded from timed spans.
				var old_value=value.duplicate(true);var new_value=value.duplicate(true)
				var old_targets=targets.duplicate(true);var new_targets=targets.duplicate(true)
				for index in ([0,1] if tick%2==0 else [1,0]):
					var at=Time.get_ticks_usec()
					(old if index==0 else measured).advance(old_value if index==0 else new_value,old_targets if index==0 else new_targets,DT123)
					cpu[index]+=Time.get_ticks_usec()-at
				checked+=1;mismatch=mounted_difference123(old,measured)
				if mismatch.is_empty() and (not equal123(old_value,new_value) or not equal123(old_targets,new_targets)):mismatch="input_mutation"
				if not mismatch.is_empty():first_mismatch=tick+1;break
		var exact=mismatch.is_empty() and checked==TICKS123;all_exact=all_exact and exact
		check(exact,"PROFILE123 mounted every original state and snapshot is exact",{"kit":kit,"side":side,"field":mismatch,"tick":first_mismatch})
		sides.append({"side":side,"facing":int(value.direction),"ticks_checked":checked,"exact":exact,"field":mismatch,"first_mismatch":first_mismatch,
			"advance_cpu_us":{"reference":int(cpu[0]),"instrumented":int(cpu[1]),"instrumentation_delta":int(cpu[1]-cpu[0]),"ratio":float(cpu[1])/maxi(1,cpu[0])},
			"detached":old.detached,"profile":measured.body.profile_summary123()})
	rows123.append({"kind":"mounted_controlled_input","kit":kit,"exact":all_exact,"sides":sides,
		"scope":"Both facings, prescribed finite smooth speed/lean targets through original Mounted.initialize/advance. Any natural loss of saddle remains. This is a stage-cost fixture, not full-match control or animation acceptance."})

func checkpoint123()->bool:
	var output=FileAccess.open(report_path+".partial",FileAccess.WRITE)
	if output==null:return false
	output.store_string(JSON.stringify({"complete":false,"rows":rows123,"failures":failures},"\t"));output.close()
	return true

func finish123()->void:
	for path in sources123:
		check(FileAccess.get_sha256(str(path)).to_lower()==str(sources123[path]),"PROFILE123 immutable source changed",{"path":path})
	check(rows123.size()==8,"PROFILE123 requires six complete shared fixtures and two mounted rows",{"actual":rows123.size()})
	var output=FileAccess.open(report_path,FileAccess.WRITE)
	if output==null:push_error("PROFILE123 report write failed");quit(2);return
	output.store_string(JSON.stringify({"schema":"experience123-current-group-profile-v1","complete":true,"passed":failures.is_empty(),"failures":failures,"rows":rows123,
		"manifest":{"path":manifest_path123,"sha256":FileAccess.get_sha256(manifest_path123)},"source_hashes":sources123,"body_fields_checked":body_fields123,
		"exact_scope":"All original Body script fields, including compiled Bone/Joint properties and derived caches, each 120Hz tick. All original actor script fields, visual node script fields and emitted events; native Node2D transforms and lance RigidBody2D release fields; all Mounted script fields except its body reference, compared separately. Only new profile counters excluded.",
		"timing_nesting":manifest123.timing_nesting,"fixture_stop":"Original first-settled or age6s stop retained; no fixed pose, forced continuation or quality assertion.",
		"timing_scope":"Alternating same-process advance wall-clock spans exclude input cloning and equality checks. Instrumented subgroup totals include their local timer overhead; parent total inclusive; sample work is outside step_total but inside advance. No performance gain claim.",
		"memory_bound":"Eight rows; six paired shared fixtures max900ticks and four paired mounted bodies max720ticks; fixed78counter slots and <=32samples per measured body; report only at case boundaries; no full frame history.",
		"not_covered":["rendered FPS","GPU time","whole-match controls","worker dispatch/wait","player feel","original128fuzz acceptance"]},"\t"))
	output.close();quit(0 if failures.is_empty() else 1)
