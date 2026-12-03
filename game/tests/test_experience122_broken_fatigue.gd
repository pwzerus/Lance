extends SceneTree
## Controlled input-cost pairs and optional real-step gait observations.
## External mount motion is prescribed only in controlled cases. No control
## state (aim, arm, stability or outcome) is overwritten after initialization.
const Model=preload("res://scripts/core/joust_match.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const Condition=preload("res://scripts/core/horse_condition.gd")
const DT=1.0/120.0
const CONTROL_TICKS=144
var failures:Array[String]=[]
var rows:Array=[]
var natural_rows:Array=[]
var trace:FileAccess
var trace_rows=0
var report_path=""
var natural=false
var natural_only=false
var natural_seconds=6.0
var equipment:Array=[]

func _initialize()->void:call_deferred("run")
func check(ok:bool,message:String)->void:
	if not ok and message not in failures:failures.append(message)

func record(value:Dictionary)->void:
	trace.store_line(JSON.stringify(value))
	trace_rows+=1

func choose_equipment(items:Array,equipped:Dictionary)->void:
	var candidates:Array=[]
	for item in items:
		if item.get("slot","")!="lance":continue
		var loadout=equipped.duplicate(true)
		loadout.lance=item.id
		var stats=Catalogue.stats(items,loadout)
		candidates.append({"id":str(item.id),"reach":float(stats.reach),"stats":stats})
	candidates.sort_custom(func(a,b):return float(a.reach)<float(b.reach) if float(a.reach)!=float(b.reach) else str(a.id)<str(b.id))
	check(candidates.size()>=2,"Catalogue has insufficient actual lance fixtures")
	if candidates.size()<2:return
	equipment=[candidates[0],candidates[-1]]
	check(float(equipment[0].reach)<float(equipment[1].reach),"Short and long actual equipment must differ in reach")

func control_observation(model:Model,side:int,requested:float,boost:bool)->Dictionary:
	var fighter:Dictionary=model.fighters[side]
	var previous=float(fighter.aim)
	var previous_arm=float(fighter.arm)
	var previous_stability=float(fighter.lance_stability)
	var mount_velocity=float(fighter.mount_velocity_y)
	model.set_controls(side,requested,0.0,boost,DT,0.0)
	var signed_turn=(float(fighter.aim)-previous)/DT
	var actual_length=Model.lance_length(fighter)
	var input_length=float(fighter.stats.reach)
	var physical_compensation=mount_velocity/maxf(40.0,cos(float(fighter.aim))*actual_length)
	var input_compensation=mount_velocity/maxf(40.0,cos(float(fighter.aim))*input_length)
	# These two formula columns are diagnostics, not an assertion about which
	# production branch ran. Observed arm/stability and pair equality decide.
	var physical_movement=minf(absf(signed_turn),absf(signed_turn+physical_compensation))
	var input_movement=minf(absf(signed_turn),absf(signed_turn+input_compensation))
	var bound=2.2*float(fighter.stats.get("lance_handling",1.0))*Condition.agility(fighter.stats)*DT
	check(absf(float(fighter.aim)-previous)<=bound+.000001,"Finite input motor exceeded its ordinary upper angular-speed bound")
	check(absf(actual_length-(66.0 if fighter.broken else input_length))<.000001,"Input compensation changed physical intact/stub length")
	return {"requested":requested,"actual":fighter.aim,"previous":previous,"signed_turn":signed_turn,
		"mount_velocity_y":mount_velocity,"physical_length":actual_length,"input_reference_length":input_length,
		"physical_length_compensation":physical_compensation,"input_length_compensation":input_compensation,
		"physical_length_movement":physical_movement,"input_length_movement":input_movement,
		"arm":fighter.arm,"arm_change":float(fighter.arm)-previous_arm,"stability":fighter.lance_stability,
		"stability_change":float(fighter.lance_stability)-previous_stability,"aim_rate":fighter.aim_rate,
		"arm_rest_delay":fighter.arm_rest_delay,"broken":fighter.broken}

func mount_speed(pattern:String,time:float)->float:
	match pattern:
		"rise80":return 80.0
		"fall80":return -80.0
		"wave80":return 80.0*sin(TAU*time)
	return 0.0

func controlled_pair(gear:Dictionary,side:int,policy:String,pattern:String)->void:
	var pair:Array=[]
	for broken in [false,true]:
		var model=Model.new("war",gear.stats,gear.stats,12280)
		var fighter:Dictionary=model.fighters[side]
		# Paired test initialization: same kit/initial controls, cruising speed;
		# fracture is the sole control-relevant difference. No body solver here.
		fighter.speed=380.0
		fighter.broken=broken
		pair.append(model)
	var reference:Dictionary=pair[0].fighters[side]
	var lane=float(reference.lane_y)
	var offset=sin(float(reference.aim))*float(gear.reach)
	var fixed_height=Model.hand_position(reference).y+offset
	var displacement=0.0
	var maximum_arm_gap=0.0
	var maximum_stability_gap=0.0
	var maximum_request_gap=0.0
	var maximum_angle_gap=0.0
	var minimum_arm=100.0
	var minimum_stability=1.0
	var correction_ticks=0
	var reference_cost=0.0
	var broken_cost=0.0
	for tick in range(CONTROL_TICKS):
		var time=float(tick+1)*DT
		var velocity=mount_speed(pattern,time)
		displacement+=velocity*DT
		var observations:Array=[]
		for index in range(pair.size()):
			var model:Model=pair[index]
			var fighter:Dictionary=model.fighters[side]
			# A prescribed external vertical support, identical in both pairs.
			# lane_y supplies the actual hand height to the production helper.
			# This kinematic fixture is not labelled natural gait or collision.
			fighter.lane_y=lane+displacement
			fighter.mount_velocity_y=velocity
			var hand=Model.hand_position(fighter)
			var height=fixed_height if policy=="world" else hand.y+offset
			if policy=="manual":height=hand.y+float(gear.reach)*.45*sin(time*12.0)
			var requested=Model.aim_for_height122(fighter,height)
			var observed=control_observation(model,side,requested,false)
			observed.merge({"group":"controlled","lance":gear.id,"side":side,"direction":fighter.direction,
				"policy":policy,"pattern":pattern,"tick":tick,"time":time,"hand_y":hand.y,"target_height":height})
			observations.append(observed);record(observed)
			minimum_arm=minf(minimum_arm,float(observed.arm))
			minimum_stability=minf(minimum_stability,float(observed.stability))
		maximum_arm_gap=maxf(maximum_arm_gap,absf(float(observations[0].arm)-float(observations[1].arm)))
		maximum_stability_gap=maxf(maximum_stability_gap,absf(float(observations[0].stability)-float(observations[1].stability)))
		maximum_request_gap=maxf(maximum_request_gap,absf(float(observations[0].requested)-float(observations[1].requested)))
		maximum_angle_gap=maxf(maximum_angle_gap,absf(float(observations[0].actual)-float(observations[1].actual)))
		if float(observations[1].physical_length_movement)>.25 and float(observations[1].input_length_movement)<=.25:correction_ticks+=1
		reference_cost+=maxf(0.0,-float(observations[0].arm_change))
		broken_cost+=maxf(0.0,-float(observations[1].arm_change))
	var label="%s side=%d %s/%s" % [gear.id,side,policy,pattern]
	check(maximum_request_gap<.000001,"Identical external mount/height requested different angles: "+label)
	check(maximum_angle_gap<.000001,"Same finite requested input diverged between intact/stub: "+label)
	check(maximum_arm_gap<.000001,"Fracture reclassified support compensation as arm work: "+label)
	check(maximum_stability_gap<.000001,"Fracture reclassified support compensation as lance instability: "+label)
	if policy=="manual":
		check(minimum_arm<95.0 and minimum_stability<.65,"Intentional rapid aiming no longer costs arm/stability: "+label)
	rows.append({"lance":gear.id,"reach":gear.reach,"direction":reference.direction,"policy":policy,"pattern":pattern,
		"ticks":CONTROL_TICKS,"max_arm_gap":maximum_arm_gap,"max_stability_gap":maximum_stability_gap,
		"max_request_gap":maximum_request_gap,"max_angle_gap":maximum_angle_gap,"minimum_arm":minimum_arm,
		"minimum_stability":minimum_stability,"reference_work_cost":reference_cost,"broken_work_cost":broken_cost,
		"ticks_physical_cost_but_input_free":correction_ticks})

func natural_observation(gear:Dictionary,side:int,broken:bool,policy:String)->void:
	var model=Model.new("war",gear.stats,gear.stats,12281)
	# Only the starting separation and fracture state are authored. Both
	# horses/bodies then use real model.step; no acted/KO/speed/pose injection.
	for index in range(2):
		model.fighters[index].x=-10000.0 if index==0 else 10000.0
		model._cache_pose(model.fighters[index])
	var fighter:Dictionary=model.fighters[side]
	fighter.broken=broken
	model._cache_pose(fighter)
	model._ensure_body115(side)
	var reference_saddle=Model.mount_origin(fighter).y
	var fixed_height=Model.hand_position(fighter).y+sin(float(fighter.aim))*float(gear.reach)
	var count=int(round(natural_seconds/DT))
	var charge_ticks=0
	var candidate_ticks=0
	var actual_drain_ticks=0
	var drain_on_candidate=0.0
	var maximum_velocity=0.0
	var minimum_arm=100.0
	var total_cost=0.0
	var events_seen:Array=[]
	var end_reason="completed"
	var completed_ticks=0
	for tick in range(count):
		var height=fixed_height
		if policy=="saddle":height+=Model.mount_origin(fighter).y-reference_saddle
		var requested=Model.aim_for_height122(fighter,height)
		var observed=control_observation(model,side,requested,true)
		model.set_controls(1-side,-.08,0.0,true,DT,0.0)
		var phase_before=model.phase
		model.step(DT)
		var events=model.drain_events()
		for event in events:
			if event.get("type","") in ["hit","unseat"]:events_seen.append({"tick":tick,"event":event})
		observed.merge({"group":"natural","lance":gear.id,"side":side,"direction":fighter.direction,"policy":policy,
			"tick":tick,"time":float(tick+1)*DT,"phase_before":phase_before,"phase_after":model.phase,
			"speed_after_step":fighter.speed,"gait_phase_after_step":fighter.gait_phase,"support_after_step":fighter.seat_support,
			"arm_after_step":fighter.arm,"target_height":height,"hand_y_after_step":Model.hand_position(fighter).y})
		record(observed);completed_ticks+=1
		if phase_before=="charge":
			charge_ticks+=1
			var candidate=float(observed.physical_length_movement)>.25 and float(observed.input_length_movement)<=.25
			if candidate:candidate_ticks+=1
			var cost=maxf(0.0,-float(observed.arm_change))
			if cost>0.000001:actual_drain_ticks+=1
			if candidate:drain_on_candidate+=cost
			total_cost+=cost
			maximum_velocity=maxf(maximum_velocity,absf(float(observed.mount_velocity_y)))
			minimum_arm=minf(minimum_arm,float(observed.arm))
		if model.phase=="ended":end_reason="model_ended";break
	check(events_seen.is_empty(),"Natural separated gait produced a hit/unseat: "+str([gear.id,side,broken,policy]))
	check(completed_ticks==count and charge_ticks>0,"Natural gait observation did not complete its requested charge window: "+str([gear.id,side,broken,policy]))
	if broken:
		check(drain_on_candidate<.000001,"Real gait paid arm work only attributed to the short-stub compensation: "+str([gear.id,side,policy]))
	natural_rows.append({"lance":gear.id,"direction":fighter.direction,"broken":broken,"policy":policy,"ticks":completed_ticks,
		"charge_ticks":charge_ticks,"end_reason":end_reason,"events":events_seen,"max_mount_speed":maximum_velocity,
		"minimum_arm":minimum_arm,"total_control_work":total_cost,"actual_drain_ticks":actual_drain_ticks,
		"ticks_physical_cost_but_input_free":candidate_ticks,"actual_work_on_candidate_ticks":drain_on_candidate,
		"scope":"Real isolated model.step gait with finite controls and initial long separation. No fabricated hit, AI contest, render or human feel claim."})

func run()->void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="):report_path=argument.trim_prefix("--report=")
		if argument=="--natural":natural=true
		if argument=="--natural-only":natural=true;natural_only=true
		if argument.begins_with("--natural-seconds="):natural_seconds=argument.trim_prefix("--natural-seconds=").to_float()
	var state=root.get_node("GameState")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or FileAccess.file_exists(report_path+".ticks.jsonl") or not "--test-profile" in OS.get_cmdline_user_args() or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or natural_seconds<4.0 or natural_seconds>8.0:
		quit(2);return
	trace=FileAccess.open(report_path+".ticks.jsonl",FileAccess.WRITE)
	if trace==null:quit(2);return
	choose_equipment(state.items,state.default_profile().equipped)
	if equipment.size()==2:
		for gear in equipment:
			for side in range(2):
				if not natural_only:
					for policy in ["world","saddle"]:
						for pattern in ["zero","rise80","fall80","wave80"]:controlled_pair(gear,side,policy,pattern)
					controlled_pair(gear,side,"manual","zero")
				if natural:
					for policy in ["world","saddle"]:
						for broken in [false,true]:natural_observation(gear,side,broken,policy)
	trace.flush();trace.close()
	check(rows.size()==(0 if natural_only else 36),"Required controlled matrix did not complete")
	check(natural_rows.size()==(16 if natural else 0),"Required optional natural matrix did not complete")
	var expected_ticks=rows.size()*CONTROL_TICKS*2
	for row in natural_rows:expected_ticks+=int(row.ticks)
	check(trace_rows==expected_ticks,"Per-tick trace omitted observations")
	var output=FileAccess.open(report_path,FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"natural_rows":natural_rows,
		"trace_file":report_path+".ticks.jsonl","trace_rows":trace_rows,"natural_requested":natural,"natural_seconds":natural_seconds,
		"scope":"Synthetic paired set_controls regression uses real easing and height helper, identical authored support motion and actual shortest/longest catalogue equipment; no aim/arm/stability overwrites after initialization. Optional natural step observations are separate evidence, not player input, rendering or human play."},"\t"))
	output.close()
	print("BROKEN_FATIGUE122 rows=",rows.size()," natural=",natural_rows.size()," failures=",failures)
	quit(0 if failures.is_empty() else 1)
