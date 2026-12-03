extends SceneTree
## Natural matched-kit combat, with equal delayed observation and command
## cadence for BOTH controllers. This is a policy diagnostic, not a human
## win-rate estimate or a replacement for visual/real-input acceptance.
const Model = preload("res://scripts/core/joust_match.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const DT = 1.0/120.0
const STRATEGIES = ["cruise","sustained","late","early_release"]
const TARGETS = ["head","body","shield"]
var failures: Array[String] = []
var report_path = ""
var first_seed = 122000
var cases = 1
var strategies: Array[String] = ["cruise"]
var reference = "sustained"
var mode = "war"
var selected_target = "balanced"
var selected_kit = "balanced"
var guard_mode = "adaptive"
var after_contact = "hold"
var first_pass_screen = false
var phase_pairs = "both"
var cadence = .30
var delay = .25
var threshold = 1500.0
var max_seconds = 90.0

func _initialize() -> void: call_deferred("run")

func check(condition: bool, message: String) -> void:
	if not condition and message not in failures: failures.append(message)

func write_report(report: Dictionary) -> bool:
	var file = FileAccess.open(report_path,FileAccess.WRITE)
	if file==null: return false
	file.store_string(JSON.stringify(report,"\t")); file.close()
	return true

func equipment(state: Node, kit: String) -> Dictionary:
	var result: Dictionary = state.default_profile().equipped.duplicate(true)
	# Keep mount, weapon and shield identical between light/heavy strata so
	# their armour-weight cost is not confounded with a different horse/lance.
	result.merge({"armor":"de_armor_5" if kit=="heavy" else "de_armor_0",
		"helmet":"de_helmet_5" if kit=="heavy" else "de_helmet_0",
		"horse":"horse_bay","lance":"lance_ash","shield":"shield_basic"},true)
	result.erase("caparison")
	return result

func new_controller() -> Dictionary:
	return {"history":[],"next_at":0.0,"height":0.0,"has_height":false,
		"guard":.43,"boost":false,"count":0,"age_min":INF,"age_max":0.0,
		"history_peak":0,"commands":[],"pass_resets":0,"contact_hold":false,
		"hold_snapshot":{},"hold_entries":[],"pose_observations":0,"gap_only_observations":0}

func observe(model: JoustMatch, index: int, controller: Dictionary) -> void:
	var own: Dictionary = model.fighters[index]
	var enemy: Dictionary = model.fighters[1-index]
	var history: Array = controller.history
	if after_contact=="hold" and bool(own.acted) and not bool(controller.contact_hold):
		# Hold only after THIS rider has spent the attack. Receiving a blow
		# must not confiscate an opponent's still-available attack adjustment.
		controller.contact_hold=true
		controller.hold_snapshot={"height":controller.height,"has_height":controller.has_height,"guard":controller.guard}
		controller.hold_entries.append({"time":model.time_elapsed,"pass":model.pass_number,
			"height":controller.height,"guard":controller.guard,"broken":bool(own.broken)})
	var observation = {"time":model.time_elapsed,"gap":absf(float(own.x)-float(enemy.x))}
	if not bool(controller.contact_hold):
		observation.merge({"head":Model.head_position(enemy).y,"body":Model.body_position(enemy).y,
			"shield":Model.shield_position(enemy).y,"tip":Model.tip_position(enemy).y,"own_body":Model.body_position(own).y})
		controller.pose_observations+=1
	else:
		# The throttle policy still sees the same delayed distance. No enemy
		# head/body/shield/tip pose is read after the held contact.
		controller.gap_only_observations+=1
	history.append(observation)
	while history.size()>1 and float(history[1].time)<=model.time_elapsed-delay:
		history.pop_front()
	controller.history_peak=maxi(int(controller.history_peak),history.size())

func update_controller(model: JoustMatch, index: int, controller: Dictionary, policy: String, target: String, error: float) -> void:
	var own: Dictionary = model.fighters[index]
	var history: Array = controller.history
	var seen: Dictionary = history[0]
	var age = model.time_elapsed-float(seen.time)
	if model.time_elapsed+0.000001>=float(controller.next_at) and age+0.000001>=delay:
		controller.next_at=model.time_elapsed+cadence
		if not bool(controller.contact_hold):
			controller.height=float(seen[target])+error; controller.has_height=true
			if guard_mode=="chest": controller.guard=.43
			elif guard_mode=="head": controller.guard=1.0
			else: controller.guard=1.0 if float(seen.tip)<float(seen.own_body)-30.0 else (0.0 if float(seen.tip)>float(seen.own_body)+22.0 else .43)
		else:
			check({"height":controller.height,"has_height":controller.has_height,"guard":controller.guard}==controller.hold_snapshot,
				"Held contact changed its cursor or guard: "+str([index,model.pass_number]))
		match policy:
			"cruise": controller.boost=false
			"sustained": controller.boost=true
			"late": controller.boost=float(seen.gap)<threshold
			"early_release": controller.boost=float(seen.gap)>=threshold
		controller.count+=1
		controller.age_min=minf(float(controller.age_min),age)
		controller.age_max=maxf(float(controller.age_max),age)
		# Keep the most recent commands for diagnosis without accumulating a
		# per-physics-tick transcript across hundreds of full matches.
		controller.commands.append({"at":model.time_elapsed,"observed_at":seen.time,
			"gap":seen.gap,"height":controller.height,"guard":controller.guard,
			"boost":controller.boost,"pass":model.pass_number,"contact_hold":controller.contact_hold})
		if controller.commands.size()>16: controller.commands.pop_front()
	var aim = -.08
	if bool(controller.has_height):
		# A stationary mouse/cursor holds a world height. Recompute only the
		# rider's OWN hand compensation; enemy coordinates stay delayed/frozen
		# until the next command. There is no perfect per-tick target tracking.
		aim=Model.aim_for_height122(own,float(controller.height))
	model.set_controls(index,aim,0.0,bool(controller.boost),DT,float(controller.guard))

func metrics(f: Dictionary) -> Dictionary:
	return {"speed":float(f.speed),"stamina":float(f.stamina),"arm":float(f.get("arm",100.0)),
		"hp":float(f.hp),"shield":float(f.shield),"durability":float(f.durability),
		"support":float(f.get("seat_support",1.0)),"stability":float(f.lance_stability),
		"boost":bool(f.boost),"aim":float(f.aim),"guard":float(f.guard),
		"head_load":float(f.get("head_load",0.0)),"score":int(f.get("score",0)),
		"broken":bool(f.broken),"dead":bool(f.dead),"ko":bool(f.ko),
		"unseated":bool(f.get("unseated",false)),"unconscious":bool(f.get("unconscious",false))}

func collect_events(model: JoustMatch, side: int, elapsed: float, events: Array, first_contacts: Dictionary) -> void:
	for source in model.drain_events():
		# Retain every naturally emitted contact/end/turn/break/unseat event;
		# never infer a hit from a requested target, or manufacture a knockout.
		var event: Dictionary = source.duplicate(true)
		event.simulation_time=elapsed; event.pass_id=model.pass_number; event.phase=model.phase
		event.trial=metrics(model.fighters[side]); event.reference=metrics(model.fighters[1-side])
		if event.has("attacker"): event.trial_attack=int(event.attacker)==side
		if event.has("defender"): event.trial_defender=int(event.defender)==side
		events.append(event)
		if event.get("type","")=="hit" and not first_contacts.has(str(model.pass_number)):
			first_contacts[str(model.pass_number)]={"time":elapsed,"zone":event.get("zone",""),
				"trial":event.trial.duplicate(true),"reference":event.reference.duplicate(true)}

func simulate(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	var wall_started = Time.get_ticks_usec()
	var model = Model.new(mode,stats,stats,seed_value)
	var controls = [new_controller(),new_controller()]
	var events: Array = []; var first_contacts: Dictionary = {}; var samples: Array = []
	var pass_tracking: Dictionary = {}
	var initialized_pass = 0; var tick = 0; var sample_at = 0.0
	var min_stamina = [100.0,100.0]; var max_speed = [0.0,0.0]; var boost_seconds = [0.0,0.0]
	var initial_phases: Array = []
	# Use a separate fixture RNG: different seeds sample bounded cursor error
	# and decision-clock phase without consuming combat's breakage RNG. Both
	# roles, both sides and all four throttle policies get identical draws.
	var input_rng = RandomNumberGenerator.new(); input_rng.seed=seed_value+122731
	var error = input_rng.randf_range(-5.0,5.0)
	var command_offset = input_rng.randf_range(0.0,cadence)
	while tick<ceili(max_seconds/DT) and model.phase!="ended":
		# This is the sole condition intervention: swap the initial gait
		# phases before each ready period. Subsequent movement, injuries,
		# energy, contacts and outcomes remain production simulation state.
		if model.phase=="ready" and initialized_pass!=model.pass_number:
			initialized_pass=model.pass_number
			pass_tracking[str(initialized_pass)]={"start_time":model.time_elapsed,"end_time":model.time_elapsed,
				"complete_pass":false,"minimum_stamina":[100.0,100.0],"minimum_support":[1.0,1.0],"maximum_speed":[0.0,0.0],
				"start":[metrics(model.fighters[0]),metrics(model.fighters[1])],"end":[],"event_indices":[],"sample_indices":[],"body_decisions":[]}
			for index in range(2):
				model.fighters[index].gait_phase=1.1 if (index==0)==swapped else 0.0
				controls[index].history.clear(); controls[index].next_at=model.time_elapsed+delay+command_offset
				controls[index].has_height=false; controls[index].guard=.43; controls[index].boost=false
				controls[index].contact_hold=false; controls[index].hold_snapshot={}
				controls[index].pass_resets+=1
			initial_phases.append({"pass":model.pass_number,"left":model.fighters[0].gait_phase,"right":model.fighters[1].gait_phase})
		for index in range(2): observe(model,index,controls[index])
		for index in range(2):
			update_controller(model,index,controls[index],policy if index==side else reference,target,error)
			if model.phase=="charge" and bool(model.fighters[index].boost): boost_seconds[index]+=DT
		model.step(DT); tick+=1
		collect_events(model,side,model.time_elapsed,events,first_contacts)
		for index in range(2):
			var f: Dictionary = model.fighters[index]
			min_stamina[index]=minf(float(min_stamina[index]),float(f.stamina))
			max_speed[index]=maxf(float(max_speed[index]),float(f.speed))
			var pass_record: Dictionary = pass_tracking[str(initialized_pass)]
			pass_record.minimum_stamina[index]=minf(float(pass_record.minimum_stamina[index]),float(f.stamina))
			pass_record.minimum_support[index]=minf(float(pass_record.minimum_support[index]),float(f.get("seat_support",1.0)))
			pass_record.maximum_speed[index]=maxf(float(pass_record.maximum_speed[index]),float(f.speed))
		if model.time_elapsed+0.000001>=sample_at:
			sample_at=model.time_elapsed+.5
			var sample = {"time":model.time_elapsed,"pass":model.pass_number,"phase":model.phase,
				"gap":absf(float(model.fighters[0].x)-float(model.fighters[1].x)),
				"trial":metrics(model.fighters[side]),"reference":metrics(model.fighters[1-side])}
			samples.append(sample)
			for role in ["trial","reference"]:
				for key in ["speed","stamina","arm","hp","shield","durability","support","stability","aim","guard"]:
					check(is_finite(float(sample[role][key])),"Non-finite state: "+str([seed_value,side,swapped,policy,role,key]))
		if model.phase in ["turn","ended"]:
			var completed_pass: Dictionary = pass_tracking[str(initialized_pass)]
			if not bool(completed_pass.complete_pass):
				completed_pass.complete_pass=true; completed_pass.end_time=model.time_elapsed
				completed_pass.end=[metrics(model.fighters[0]),metrics(model.fighters[1])]
		if first_pass_screen and model.phase=="turn" and model.pass_number==2: break
	var full_match_complete = model.phase=="ended"
	var complete_pass = full_match_complete or (model.phase=="turn" and model.pass_number>1)
	var complete = full_match_complete or (first_pass_screen and complete_pass)
	if full_match_complete:
		# A terminal hit may detach the shared body a few ticks later. Retain
		# those natural events without editing the already-decided outcome.
		for tail in range(120):
			model.advance_terminal_pose113(DT)
			collect_events(model,side,model.time_elapsed+(tail+1)*DT,events,first_contacts)
			for index in range(2):
				var terminal_record: Dictionary = pass_tracking[str(initialized_pass)]
				terminal_record.minimum_support[index]=minf(float(terminal_record.minimum_support[index]),float(model.fighters[index].get("seat_support",1.0)))
		pass_tracking[str(initialized_pass)].end=[metrics(model.fighters[0]),metrics(model.fighters[1])]
	elif not complete: check(false,"Natural trial timed out: "+str([seed_value,side,swapped,policy,target]))
	for index in range(2):
		check(int(controls[index].count)>0,"Controller never issued a delayed command")
		check(float(controls[index].age_min)+0.000001>=delay,"Controller read a newer enemy observation than allowed")
		check(int(controls[index].history_peak)<=ceili(delay/DT)+3,"Observation history exceeded its bounded window")
		controls[index].erase("history")
	return {"seed":seed_value,"side":side,"phase_swapped":swapped,"strategy":policy,"target":target,
		"aim_error_pixels":error,"command_start_offset":command_offset,
		"mode":mode,"guard_mode":guard_mode,"after_contact":after_contact,"first_pass_screen":first_pass_screen,
		"phase_pairs":phase_pairs,
		"complete":complete,"complete_pass":complete_pass,"full_match_complete":full_match_complete,"timeout":not complete,"ticks":tick,"seconds":model.time_elapsed,
		"terminal_tail_seconds":1.0 if full_match_complete else 0.0,
		"wall_seconds":(Time.get_ticks_usec()-wall_started)/1000000.0,
		"winner":(-1 if int(model.result.get("winner",-1))==-1 else (0 if int(model.result.winner)==side else 1)) if full_match_complete else -2,
		"result":model.result.duplicate(true),"events":events,"first_contacts":first_contacts,"samples":samples,
		"per_pass":pass_evidence(pass_tracking,events,samples,side),
		"initial_phases":initial_phases,"trial_controller":controls[side],"reference_controller":controls[1-side],
		"trial":metrics(model.fighters[side]),"reference":metrics(model.fighters[1-side]),
		"trial_min_stamina":min_stamina[side],"reference_min_stamina":min_stamina[1-side],
		"trial_max_speed":max_speed[side],"reference_max_speed":max_speed[1-side],
		"trial_boost_seconds":boost_seconds[side],"reference_boost_seconds":boost_seconds[1-side]}

func pass_evidence(tracking: Dictionary, events: Array, samples: Array, side: int) -> Dictionary:
	for index in range(events.size()):
		var event: Dictionary = events[index]
		var pass_id = int(event.pass_id)-(1 if event.get("phase","")=="turn" else 0)
		if not tracking.has(str(pass_id)): continue
		var record: Dictionary = tracking[str(pass_id)]
		record.event_indices.append(index)
		if event.get("type","")=="unseat":
			record.body_decisions.append({"event_index":index,"defender":event.defender,"reason":event.get("ko_reason",""),
				"source":event.get("source",""),"zone":event.get("zone",""),"hp":event.get("defender_hp_after",0.0),"support":event.get("seat_support",0.0)})
	for index in range(samples.size()):
		var sample: Dictionary = samples[index]
		var pass_id = int(sample.pass)-(1 if sample.phase=="turn" else 0)
		if tracking.has(str(pass_id)): tracking[str(pass_id)].sample_indices.append(index)
	var result: Dictionary = {}
	for key in tracking:
		var raw: Dictionary = tracking[key]
		var record: Dictionary = {"complete_pass":raw.complete_pass,"start_time":raw.start_time,"end_time":raw.end_time,
			"event_indices":raw.event_indices,"sample_indices":raw.sample_indices,"body_decisions":raw.body_decisions,
			"extrema_scope":"Every 120Hz simulation tick; sample_indices identify the retained 0.5s motion samples."}
		for role in ["trial","reference"]:
			var index = side if role=="trial" else 1-side
			record[role]={"start":raw.start[index],"end":raw.end[index] if not raw.end.is_empty() else {},
				"minimum_stamina":raw.minimum_stamina[index],"minimum_support":raw.minimum_support[index],"maximum_speed":raw.maximum_speed[index]}
		result[key]=record
	return result

func summarize(rows: Array) -> Dictionary:
	var summary: Dictionary = {}
	for row in rows:
		var key = str(row.strategy)+"/"+str(row.target)+"/"+str(row.kit)
		if not summary.has(key):
			summary[key]={"trials":0,"full_matches":0,"complete_passes":0,"seeds":[],"wins":0,"losses":0,"draws":0,"undecided":0,"timeouts":0,
				"side_counts":[0,0],"phase_counts":[0,0],"hit_zones":{},"solid_hits":0,"glances":0,
				"trial_unseated":0,"reference_unseated":0,"first_contact_speed":[],"first_contact_stamina":[]}
		var group: Dictionary = summary[key]
		group.trials+=1
		if bool(row.full_match_complete): group.full_matches+=1
		if bool(row.complete_pass): group.complete_passes+=1
		if int(row.seed) not in group.seeds: group.seeds.append(int(row.seed))
		group.side_counts[int(row.side)]+=1; group.phase_counts[1 if bool(row.phase_swapped) else 0]+=1
		if bool(row.timeout): group.timeouts+=1
		elif not bool(row.full_match_complete): group.undecided+=1
		elif int(row.winner)==0: group.wins+=1
		elif int(row.winner)==1: group.losses+=1
		else: group.draws+=1
		if bool(row.trial.unseated): group.trial_unseated+=1
		if bool(row.reference.unseated): group.reference_unseated+=1
		for event in row.events:
			if event.get("type","")!="hit" or not bool(event.get("trial_attack",false)): continue
			var zone = str(event.get("zone","unknown"))
			group.hit_zones[zone]=int(group.hit_zones.get(zone,0))+1
			if bool(event.get("glanced",false)): group.glances+=1
			else: group.solid_hits+=1
		if row.first_contacts.has("1"):
			group.first_contact_speed.append(float(row.first_contacts["1"].trial.speed))
			group.first_contact_stamina.append(float(row.first_contacts["1"].trial.stamina))
	return summary

func absolute_events(row: Dictionary) -> Array:
	var result: Array = []
	for source in row.events:
		var event: Dictionary = source.duplicate(true)
		for key in ["trial","reference","trial_attack","trial_defender"]: event.erase(key)
		result.append(event)
	return result

func check_identity(left: Dictionary, right: Dictionary) -> Dictionary:
	# With identical policies, changing only which index is CALLED trial
	# must not change any absolute production result or event. Comparison is
	# exact, including Vector2 geometry, breakage, damage and event ordering.
	var left_events = absolute_events(left); var right_events = absolute_events(right)
	var result_equal: bool = left.result==right.result
	var events_equal: bool = left_events==right_events
	var first_mismatch = -1
	for index in range(mini(left_events.size(),right_events.size())):
		if left_events[index]!=right_events[index]: first_mismatch=index; break
	if first_mismatch<0 and left_events.size()!=right_events.size(): first_mismatch=mini(left_events.size(),right_events.size())
	var complete: bool = bool(left.complete) and bool(right.complete)
	var label = str([left.seed,left.phase_swapped,left.strategy,left.target,left.kit])
	check(complete,"Same-policy identity has incomplete matches: "+label)
	check(result_equal,"Same-policy raw result changed with trial label: "+label)
	check(events_equal,"Same-policy absolute events changed with trial label: "+label+" at event "+str(first_mismatch))
	var result: Dictionary = {"seed":left.seed,"phase_swapped":left.phase_swapped,
		"strategy":left.strategy,"target":left.target,"kit":left.kit,"mode":mode,
		"complete":complete,"raw_result_equal":result_equal,"absolute_events_equal":events_equal,
		"left_event_count":left_events.size(),"right_event_count":right_events.size(),
		"first_event_mismatch":first_mismatch,"passed":complete and result_equal and events_equal}
	if not result_equal: result.raw_results=[left.result.duplicate(true),right.result.duplicate(true)]
	if first_mismatch>=0:
		result.mismatched_events=[left_events[first_mismatch] if first_mismatch<left_events.size() else {},right_events[first_mismatch] if first_mismatch<right_events.size() else {}]
	return result

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): report_path=arg.trim_prefix("--report=")
		if arg.begins_with("--first-seed="): first_seed=int(arg.trim_prefix("--first-seed="))
		if arg.begins_with("--cases="): cases=clampi(int(arg.trim_prefix("--cases=")),1,50)
		if arg.begins_with("--strategies="):
			strategies.clear()
			for value in arg.trim_prefix("--strategies=").split(","):
				if value not in strategies: strategies.append(value)
		if arg.begins_with("--reference-policy="): reference=arg.trim_prefix("--reference-policy=")
		if arg.begins_with("--mode="): mode=arg.trim_prefix("--mode=")
		if arg.begins_with("--target="): selected_target=arg.trim_prefix("--target=")
		if arg.begins_with("--kit="): selected_kit=arg.trim_prefix("--kit=")
		if arg.begins_with("--guard="): guard_mode=arg.trim_prefix("--guard=")
		if arg.begins_with("--after-contact="): after_contact=arg.trim_prefix("--after-contact=")
		if arg=="--first-pass-screen": first_pass_screen=true
		if arg.begins_with("--phase-pairs="): phase_pairs=arg.trim_prefix("--phase-pairs=")
		if arg.begins_with("--cadence="): cadence=clampf(float(arg.trim_prefix("--cadence=")),.10,1.0)
		if arg.begins_with("--delay="): delay=clampf(float(arg.trim_prefix("--delay=")),.10,1.0)
		if arg.begins_with("--threshold="): threshold=clampf(float(arg.trim_prefix("--threshold=")),600.0,3000.0)
		if arg.begins_with("--max-seconds="): max_seconds=clampf(float(arg.trim_prefix("--max-seconds=")),20.0,120.0)
	var state = root.get_node("GameState")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "qa_" in state.save_path:
		quit(2); return
	if strategies.is_empty() or reference not in STRATEGIES or mode not in ["arena","war"] or selected_target not in TARGETS+["balanced"] or selected_kit not in ["light","heavy","balanced"]:
		quit(2); return
	if guard_mode not in ["adaptive","chest","head"] or after_contact not in ["track","hold"] or phase_pairs not in ["both","alternating"]:
		quit(2); return
	for policy in strategies:
		if policy not in STRATEGIES: quit(2); return
	var started = Time.get_ticks_usec()
	var kits: Dictionary = {}
	for kit in ["light","heavy"]:
		var equipped = equipment(state,kit)
		for slot in equipped: check(not Catalogue.find(state.items,str(equipped[slot])).is_empty(),"Unknown fixture equipment: "+str(equipped[slot]))
		kits[kit]={"equipped":equipped,"stats":Catalogue.stats(state.items,equipped)}
	check(Model.Condition.worn_kg(kits.heavy.stats)>Model.Condition.worn_kg(kits.light.stats),"Heavy fixture does not weigh more than light fixture")
	var trials_per_seed = 4 if phase_pairs=="both" else 2
	var phase_seed_counts = [0,0]
	for seed_value in range(first_seed,first_seed+cases):
		if phase_pairs=="both":
			phase_seed_counts[0]+=1; phase_seed_counts[1]+=1
		else: phase_seed_counts[posmod(seed_value,2)]+=1
	var report: Dictionary = {"scope":"Production natural sweeps and articulated bodies; equal delayed fixed-cadence controllers; matched kits. Each selected gait assignment is paired across both control sides. No injected hits, damage, fatigue, KO, AI or human win-rate claim; no rendered/OS-input evidence.",
		"mode":mode,"reference_policy":reference,"strategies":strategies,"cadence":cadence,"observation_delay":delay,
		"held_world_height":true,"aim_error_pixels":"seeded uniform [-5,+5]; same for both roles/crossed legs/policies", "lean":0.0,
		"command_start_offset":"seeded [0,cadence]; both roles share phase; cadence itself stays fixed",
		"switch_gap":threshold,"max_seconds":max_seconds,"first_seed":first_seed,"seed_count":cases,
		"target_selection":selected_target,"kit_selection":selected_kit,"kits":kits,"guard_mode":guard_mode,
		"after_contact":after_contact,"contact_hold_rule":"After own production acted=true, freeze observed cursor height and guard until next ready period; observe only delayed gap for unchanged throttle policy, and compensate the own current hand to retain world height.",
		"first_pass_screen":first_pass_screen,"stop_rule":"First natural turn or ended; ended always advances the natural 1s terminal body tail. Nonterminal one-pass trials keep raw result and winner=-2 (undecided); no score-created win." if first_pass_screen else "Complete production match plus natural 1s terminal body tail.",
		"phase_pairs":phase_pairs,"trials_per_seed_per_strategy":trials_per_seed,"planned_phase_seed_counts":phase_seed_counts,
		"phase_selection":"Both original/swapped phases per seed, each played on both control sides (four trials)." if phase_pairs=="both" else "One phase per seed: even=original, odd=swapped, each played on both control sides (two trials). Fifty consecutive seeds contain 25 of each phase; batching retains absolute-seed parity.",
		"distribution":"Balanced target=seed mod 3; kit=floor((seed mod 6)/3). 50 seed groups per strategy are NOT 50 per target/kit stratum. Same seed may be deterministic apart from combat RNG; do not treat paired/crossed legs as independent samples.",
		"same_policy_identity_scope":"For policy==reference only: same seed and gait phase, compare side0/side1 raw result and exact event stream after removing trial/reference labels. This proves driver label invariance, not near/far combat fairness.",
		"planned_trials":cases*strategies.size()*trials_per_seed,"rows":[],"summary":{},"same_policy_checks":[],"failures":failures,"complete":false}
	if not write_report(report): quit(2); return
	if not failures.is_empty(): quit(1); return
	for seed_value in range(first_seed,first_seed+cases):
		var stratum = posmod(seed_value,6)
		var target = str(TARGETS[stratum%3]) if selected_target=="balanced" else selected_target
		var kit = ("light" if stratum<3 else "heavy") if selected_kit=="balanced" else selected_kit
		var phases: Array = [false,true] if phase_pairs=="both" else [posmod(seed_value,2)==1]
		for policy in strategies:
			var identity_rows: Dictionary = {}
			for side in range(2):
				for swapped in phases:
					var row = simulate(kits[kit].stats,seed_value,side,swapped,policy,target)
					row.kit=kit; report.rows.append(row)
					if policy==reference:
						if side==0: identity_rows[str(swapped)]=row
						else: report.same_policy_checks.append(check_identity(identity_rows[str(swapped)],row))
					report.summary=summarize(report.rows)
					report.wall_seconds=(Time.get_ticks_usec()-started)/1000000.0
					if not write_report(report): quit(2); return
					print("STRATEGY122 ",mode," ",policy," ",seed_value," ",target," ",kit," side=",side," phase=",swapped," winner=",row.winner," wall_s=",snappedf(float(row.wall_seconds),.01))
					await process_frame
	report.complete=true; report.passed=failures.is_empty()
	report.wall_seconds=(Time.get_ticks_usec()-started)/1000000.0
	if not write_report(report): quit(2); return
	quit(0 if failures.is_empty() else 1)
