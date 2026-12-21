extends SceneTree
## Real height/direct-control entry, original natural step, original mounted/body factories.
## Tests command reachability and finite response; actual shaft tracking is reported, not assumed.
const Model123=preload("res://scripts/core/joust_match.gd")
const Catalogue123=preload("res://scripts/core/catalogue.gd")
const C0123="E:/GALUMU/docs/development/logs/experience123-fairness/C0/"
const DT123=1.0/120.0
const TICKS123=480
const PHYSICAL_LIMITS123=Vector2(-.68,.58)
const CASES123=[
	{"id":"upper_height","elevation":-.68,"entry":"height","broken":false},
	{"id":"lower_height","elevation":.58,"entry":"height","broken":false},
	{"id":"inner_up","elevation":-.25,"entry":"height","broken":false},
	{"id":"inner_level","elevation":0.0,"entry":"height","broken":false},
	{"id":"inner_down","elevation":.25,"entry":"height","broken":false},
	{"id":"outside_up","elevation":-.90,"entry":"height","broken":false},
	{"id":"outside_down","elevation":.90,"entry":"height","broken":false},
	{"id":"upper_direct","elevation":-.68,"entry":"direct","broken":false},
	{"id":"lower_direct","elevation":.58,"entry":"direct","broken":false},
	{"id":"upper_broken","elevation":-.68,"entry":"height","broken":true},
	{"id":"lower_broken","elevation":.58,"entry":"height","broken":true}]
var report123=""
var manifest123=C0123+"manifest.json"
var factories123:Dictionary={}
var proof123:Dictionary={}
var failures123:Array=[]
var rows123:Array=[]
var catalogue123:Array=[]
var checks123=0
var old_misses123=0

func _initialize()->void:call_deferred("run")

func check123(condition:bool,message:String)->void:
	checks123+=1
	if not condition and message not in failures123:failures123.append(message)

func normalized123(value:String)->String:return value.replace("\r\n","\n")

func candidate_path123(path:String)->bool:
	return path==path.simplify_path() and path.begins_with(C0123) and FileAccess.file_exists(path)

func verify123()->bool:
	if not candidate_path123(manifest123):return false
	var manifest:Variant=JSON.parse_string(FileAccess.get_file_as_string(manifest123))
	if not manifest is Dictionary:return false
	var checked:Dictionary={}
	for relative in manifest.get("sources",{}):
		if not str(relative).begins_with("game/") or str(relative)!=str(relative).simplify_path():return false
		if FileAccess.get_sha256("E:/GALUMU/"+str(relative))!=str(manifest.sources[relative]):return false
	var entries:Dictionary=manifest.get("candidates",{})
	if entries.size()!=1:return false
	var entry:Dictionary=entries.values()[0]
	if str(entry.get("model_path",""))!=C0123+"match_C0.gd":return false
	for file in entry.get("files",{}).values():
		var path=str(file.get("path",""))
		if not candidate_path123(path):return false
		var sha=FileAccess.get_sha256(path)
		if sha.is_empty() or sha!=str(file.get("sha256","")):return false
		checked[path]=sha
	if not checked.has(C0123+"match_C0.gd") or not checked.has(C0123+"source-proof.json"):return false
	var source_proof:Variant=JSON.parse_string(FileAccess.get_file_as_string(C0123+"source-proof.json"))
	if not source_proof is Dictionary or source_proof.get("baseline_path")!="game/scripts/core/joust_match.gd":return false
	if FileAccess.get_sha256("res://scripts/core/joust_match.gd")!=str(source_proof.get("baseline_sha256","")):return false
	var transformed=normalized123(FileAccess.get_file_as_string("res://scripts/core/joust_match.gd"))
	var transformations:Array=source_proof.get("transformations",[])
	if transformations.size()!=4:return false
	for transform in transformations:
		var before=str(transform.get("before",""))
		if before.is_empty() or transformed.count(before)!=1:return false
		transformed=transformed.replace(before,str(transform.get("after","")))
	if transformed!=normalized123(FileAccess.get_file_as_string(C0123+"match_C0.gd")):return false
	factories123={"old":Model123,"candidate":load(C0123+"match_C0.gd")}
	for factory in factories123.values():
		if factory==null or not factory.can_instantiate():return false
		var mounted:Variant=factory.get_script_constant_map().get("Mounted115")
		if not mounted is Script or mounted.resource_path!="res://scripts/core/mounted_body115.gd":return false
		var body:Variant=mounted.get_script_constant_map().get("Body")
		if not body is Script or body.resource_path!="res://scripts/visual/rider_body114.gd":return false
	proof123={"manifest_path":manifest123,"manifest_sha256":FileAccess.get_sha256(manifest123),"sources":manifest.sources,
		"files":checked,"source_transformations":transformations,"only_two_input_gates_and_pure_helpers":true,
		"mounted_path":"res://scripts/core/mounted_body115.gd","body_path":"res://scripts/visual/rider_body114.gd"}
	return true

func depth123(fighter:Dictionary)->float:
	return -2.0*float(fighter.lane_y)/maxf(1.0,float(fighter.stats.reach))

func command_physical123(fighter:Dictionary)->float:
	# Read the actual command via the production shaft projection,
	# rather than comparing a helper against a duplicate inverse implementation.
	var sample=fighter.duplicate()
	sample.erase("_body_pose115")
	var ray:Vector2=Model123.lance_projected_vector120(sample,float(sample.aim))
	return Vector2(ray.x,ray.y-depth123(sample)*(66.0 if sample.broken else float(sample.stats.reach))).angle()

func actual_ray123(factory,fighter:Dictionary)->Dictionary:
	var delta:Vector2=(factory.tip_position(fighter)-factory.hand_position(fighter))*Vector2(int(fighter.direction),1)
	var physical=Vector2(delta.x,delta.y-depth123(fighter)*(66.0 if fighter.broken else float(fighter.stats.reach)))
	return {"angle":physical.angle(),"length":physical.length(),"shaft_aim":factory.lance_angle(fighter)}

func fixture123(key:String,config:Dictionary,stats:Dictionary)->Dictionary:
	var factory=factories123[key]
	var model=factory.new("war",stats,stats,123501)
	# Initial equipment state only. Never seed or overwrite aim, rates, body,
	# phases, positions, fatigue, acted flags or terminal state in the loop.
	for fighter in model.fighters: fighter.broken=bool(config.broken)
	var final:Array=[]
	var samples:Array=[]
	var max_command_rate=[0.0,0.0]
	var max_shaft_rate=[0.0,0.0]
	var seen_charge=false
	var natural_events:Array=[]
	var input_requests:Array=[]
	var minimum_arm=[100.0,100.0]
	var minimum_stability=[1.0,1.0]
	var started=Time.get_ticks_usec()
	for tick in range(TICKS123):
		var previous_shafts:Array=[]
		var requests:Array=[]
		for side in range(2):
			var f:Dictionary=model.fighters[side]
			previous_shafts.append(float(factory.lance_angle(f)))
			var elevation=float(config.elevation)
			# Since the lane projection change, lane depth is a fixed displacement per length,
			# independent of pitch, including a proportional stub.
			var vertical=sin(elevation)+depth123(f)
			# Outside-height probes deliberately request unreachable pixels on
			# the near lane. Send the raw height to the input gate. Only the
			# two prescribed physical stops must be representable on both lanes.
			var endpoint=clampf(elevation,PHYSICAL_LIMITS123.x,PHYSICAL_LIMITS123.y)
			check123(absf(sin(endpoint)+depth123(f))<1.0,"Unrepresentable fixture stop: "+str(config.id))
			if absf(vertical)>=1.0:check123(config.entry=="height" and elevation!=endpoint,"Unexpected saturation: "+str(config.id))
			var hand:Vector2=factory.hand_position(f)
			var height=hand.y+float(f.stats.reach)*vertical
			var requested=asin(clampf(vertical,-1.0,1.0))
			var command=float(factory.aim_for_height122(f,height)) if str(config.entry)=="height" else requested
			var old_aim=float(f.aim)
			var old_guard=float(f.guard)
			model.set_controls(side,command,0.0,false,DT123,.43)
			var command_rate=absf(float(f.aim)-old_aim)/DT123
			max_command_rate[side]=maxf(float(max_command_rate[side]),command_rate)
			check123(command_rate<=6.0002,"Command teleported: "+str([key,config.id,side]))
			check123(absf(float(f.guard)-old_guard)<=6.0002*DT123,"Guard teleported: "+str([key,config.id,side]))
			requests.append({"height":height,"raw_command":requested,"entry_command":command})
		model.step(DT123)
		seen_charge=seen_charge or model.phase=="charge"
		for event in model.drain_events():
			var observed:Dictionary=event.duplicate(true)
			observed.tick=tick+1;observed.time=model.time_elapsed
			natural_events.append(observed)
			check123(event.get("type","")!="hit","Range fixture unexpectedly reached contact: "+str([key,config.id]))
		var pair:Array=[]
		for side in range(2):
			var f:Dictionary=model.fighters[side]
			var ray=actual_ray123(factory,f)
			var shaft_rate=absf(wrapf(float(ray.shaft_aim)-float(previous_shafts[side]),-PI,PI))/DT123
			max_shaft_rate[side]=maxf(float(max_shaft_rate[side]),shaft_rate)
			check123(shaft_rate<=6.001,"Stored shaft motor jumped: "+str([key,config.id,side]))
			check123(absf(float(ray.length)-(66.0 if bool(config.broken) else float(f.stats.reach)))<.003,"Physical shaft length changed: "+str([key,config.id,side]))
			for name in ["aim","aim_rate","guard","arm","lance_stability","speed","hp","stamina"]:
				check123(is_finite(float(f[name])),"Non-finite control state: "+str([key,config.id,side,name]))
			check123(is_finite(float(ray.angle)) and is_finite(float(ray.length)),"Non-finite actual ray")
			check123(float(f.arm)>=0 and float(f.arm)<=100.0001,"Arm fatigue outside original budget")
			check123(float(f.lance_stability)>=.1199 and float(f.lance_stability)<=1.0001,"Lance stability outside original budget")
			check123(model.bodies115[side]!=null and model.bodies115[side].get_script().resource_path==proof123.mounted_path,"Candidate substituted mounted body")
			check123(model.bodies115[side].body.get_script().resource_path==proof123.body_path,"Candidate substituted physical body")
			minimum_arm[side]=minf(float(minimum_arm[side]),float(f.arm))
			minimum_stability[side]=minf(float(minimum_stability[side]),float(f.lance_stability))
			pair.append({"side":side,"lane_y":f.lane_y,"direction":f.direction,"request":requests[side],"aim":f.aim,"aim_rate":f.aim_rate,
				"command_physical":command_physical123(f),"actual_ray":ray,"arm":f.arm,"stability":f.lance_stability,
				"guard":f.guard,"speed":f.speed,"ko":f.ko,"unseated":f.get("unseated",false),"seat_support":f.seat_support})
		if tick%12==0 or tick==TICKS123-1:samples.append({"tick":tick+1,"time":model.time_elapsed,"phase":model.phase,"fighters":pair})
		final=pair
		input_requests=requests
	var wanted=clampf(float(config.elevation),PHYSICAL_LIMITS123.x,PHYSICAL_LIMITS123.y)
	for side in range(2):
		var error=wrapf(float(final[side].command_physical)-wanted,-PI,PI)
		final[side].target_error=error
		if key=="candidate":check123(absf(error)<.002,"Candidate cannot reach common physical target: "+str([config.id,side,error]))
		elif absf(error)>=.002:old_misses123+=1
	check123(seen_charge and model.time_elapsed>=TICKS123*DT123-.0001,"Natural ready-to-charge flow stopped: "+str([key,config.id]))
	if key=="candidate":check123(absf(float(final[0].command_physical)-float(final[1].command_physical))<.002,"Physical command differs by lane: "+str(config.id))
	return {"implementation":key,"fixture":config,"expected_physical":wanted,"ticks":TICKS123,"time":model.time_elapsed,
		"seen_charge":seen_charge,"phase":model.phase,"final":final,"max_command_rate":max_command_rate,"max_stored_shaft_rate":max_shaft_rate,
		"minimum_arm":minimum_arm,"minimum_stability":minimum_stability,"samples":samples,"events":natural_events,
		"last_requests":input_requests,"wall_seconds":(Time.get_ticks_usec()-started)/1000000.0}

func catalogue_mapping123(items:Array)->void:
	var factory=factories123.candidate
	for item in items:
		if str(item.get("slot",""))!="lance":continue
		var reach=float(item.get("stats",{}).get("reach",247.0))
		for lane in [32.0,-32.0]:
			var f={"lane_y":lane,"stats":{"reach":reach}}
			var bounds:Vector2=factory.aim_command_limits123(f)
			var depth=-2.0*lane/reach
			check123(bounds.x<bounds.y,"Equipment produced inverted input limits: "+str(item.id))
			for target in [PHYSICAL_LIMITS123.x,0.0,PHYSICAL_LIMITS123.y]:
				var vertical=sin(target)+depth
				check123(absf(vertical)<1.0 and cos(target)>0,"Equipment projection cannot encode physical interval: "+str(item.id))
			catalogue123.append({"lance":item.id,"reach":reach,"lane_y":lane,"command_limits":[bounds.x,bounds.y]})
	check123(catalogue123.size()>=12,"Catalogue mapping did not cover real equipment")

func run()->void:
	var arguments:Dictionary={}
	for argument in OS.get_cmdline_user_args():
		for key in ["report","input"]:
			if argument.begins_with("--"+key+"="):
				if arguments.has(key):push_error("AIM_LIMITS123 duplicate argument");quit(2);return
				arguments[key]=argument.trim_prefix("--"+key+"=").replace("\\","/")
	report123=str(arguments.get("report",""));manifest123=str(arguments.get("input",manifest123))
	var state=root.get_node_or_null("GameState")
	if report123.is_empty() or not report123.begins_with("E:/GALUMU/docs/development/logs/") or report123!=report123.simplify_path() or FileAccess.file_exists(report123):quit(2);return
	if state==null or not str(state.save_path).contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not verify123():push_error("AIM_LIMITS123 frozen source/manifest verification failed");quit(2);return
	var kit={"armor":"de_armor_0","helmet":"fr_helmet_1","lance":"lance_long","shield":"shield_basic","horse":"horse_cob","caparison":"caparison_none","crest":"crest_bend"}
	for slot in kit:
		var item=Catalogue123.find(state.items,str(kit[slot]))
		if item.is_empty() or str(item.get("slot",""))!=str(slot):push_error("AIM_LIMITS123 missing fixture equipment");quit(2);return
	var stats=Catalogue123.stats(state.items,kit)
	catalogue_mapping123(state.items)
	var results:Dictionary={}
	for config in CASES123:
		for key in ["old","candidate"]:
			var row=fixture123(key,config,stats)
			rows123.append(row);results[key+"/"+str(config.id)]=row
			print("AIM_LIMITS123 ",key," ",config.id," complete; failures=",failures123.size())
			await process_frame
	check123(absf(float(results["old/upper_height"].final[0].target_error))>.10,"Old upper-side limit was not reproduced")
	check123(absf(float(results["old/lower_height"].final[1].target_error))>.10,"Old lower-side limit was not reproduced")
	check123(old_misses123>=4,"Old endpoint failures did not reproduce across real entry paths")
	for key in ["old","candidate"]:
		for edge in ["upper","lower"]:
			var full:Dictionary=results[key+"/"+edge+"_height"]
			var broken:Dictionary=results[key+"/"+edge+"_broken"]
			for side in range(2):
				for field in ["aim","aim_rate","arm","stability"]:
					check123(absf(float(full.final[side][field])-float(broken.final[side][field]))<.0001,"Fracture changed control response: "+str([key,edge,side,field]))
	var output=FileAccess.open(report123,FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify({"passed":failures123.is_empty(),"failures":failures123,"checks":checks123,"proof":proof123,
		"script_sha256":FileAccess.get_sha256(get_script().resource_path),"fixtures":rows123.size(),"sides_per_fixture":2,"old_target_misses":old_misses123,
		"physical_limits":[PHYSICAL_LIMITS123.x,PHYSICAL_LIMITS123.y],"rows":rows123,"catalogue_mapping":catalogue123,
		"scope":"Protected headless natural ready/charge step plus actual height/direct set_controls entry. Both physical bodies active. No direct aim assignment, synthetic contact, forced outcome or player-input/GPU claim. Endpoint assertions concern commanded physical direction; actual shaft response is separately retained, not equated to command."},"\t"))
	output.close()
	print("AIM_LIMITS123 ","PASS" if failures123.is_empty() else "FAIL",": fixtures=",rows123.size()," old_target_misses=",old_misses123)
	quit(0 if failures123.is_empty() else 1)
