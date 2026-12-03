extends "res://tests/test_strategy122.gd"
## Separate protocol: target/guard counterplay. The original throttle screen
## remains unchanged. These are paired rule simulations, never human win rates.
const MAX_BATCH_TRIALS122 = 16
const FIXTURES122 = {
	"head_chest":{"trial_target":"head","reference_target":"head","trial_guard":"adaptive","reference_guard":"chest"},
	"body_chest":{"trial_target":"body","reference_target":"head","trial_guard":"adaptive","reference_guard":"chest"},
	"head_head":{"trial_target":"head","reference_target":"head","trial_guard":"adaptive","reference_guard":"head"},
	"body_head":{"trial_target":"body","reference_target":"head","trial_guard":"adaptive","reference_guard":"head"},
	"head_adaptive":{"trial_target":"head","reference_target":"head","trial_guard":"adaptive","reference_guard":"adaptive"},
	"body_adaptive":{"trial_target":"body","reference_target":"head","trial_guard":"adaptive","reference_guard":"adaptive"},
	"flank_chest":{"trial_target":"flank","reference_target":"head","trial_guard":"adaptive","reference_guard":"chest"},
	"flank_head":{"trial_target":"flank","reference_target":"head","trial_guard":"adaptive","reference_guard":"head"},
	"flank_adaptive":{"trial_target":"flank","reference_target":"head","trial_guard":"adaptive","reference_guard":"adaptive"},
	"head_vs_body":{"trial_target":"head","reference_target":"body","trial_guard":"adaptive","reference_guard":"adaptive"},
	"body_vs_body":{"trial_target":"body","reference_target":"body","trial_guard":"adaptive","reference_guard":"adaptive"},
	"head_vs_flank":{"trial_target":"head","reference_target":"flank","trial_guard":"adaptive","reference_guard":"adaptive"},
	"flank_vs_flank":{"trial_target":"flank","reference_target":"flank","trial_guard":"adaptive","reference_guard":"adaptive"}}
var configuration_ids: Array[String] = ["head_chest"]
var trial_policy = "sustained"
var common_lean = .66
var selected_shield122 = "baseline"
var active_side = 0
var active_fixture = ""
var active_roles: Dictionary = {}
var explicit_fixture = {"trial_target":"head","reference_target":"head","trial_guard":"adaptive","reference_guard":"chest"}

func observe(model: JoustMatch, index: int, controller: Dictionary) -> void:
	super.observe(model,index,controller)
	# The lower opening is the production flank anchor used by journey122,
	# not the chest centre. Add it to the SAME delayed observation, never read
	# a live flank position from the command function or after contact hold.
	if not bool(controller.contact_hold):
		controller.history[-1].flank=Model.flank_position(model.fighters[1-index]).y

func shield_for_seed122(seed_value: int) -> String:
	if selected_shield122=="paired": return "light" if posmod(seed_value,2)==0 else "heavy"
	return selected_shield122

func equipment_key122(kit: String, shield: String) -> String:
	return kit if shield=="baseline" else kit+"/shield="+shield

func update_controller(model: JoustMatch, index: int, controller: Dictionary, policy: String, target: String, error: float) -> void:
	var selection: Dictionary = active_roles["trial" if index==active_side else "reference"]
	policy=str(selection.policy); target=str(selection.target)
	var selected_guard = str(selection.guard)
	var own: Dictionary = model.fighters[index]
	var history: Array = controller.history
	var seen: Dictionary = history[0]
	var age = model.time_elapsed-float(seen.time)
	if model.time_elapsed+0.000001>=float(controller.next_at) and age+0.000001>=delay:
		controller.next_at=model.time_elapsed+cadence
		if not bool(controller.contact_hold):
			controller.height=float(seen[target])+error; controller.has_height=true
			if selected_guard=="chest": controller.guard=.43
			elif selected_guard=="head": controller.guard=1.0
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
	model.set_controls(index,aim,common_lean,bool(controller.boost),DT,float(controller.guard))

func function_source122(path: String, name: String) -> String:
	var text = FileAccess.get_file_as_string(path).replace("\r\n","\n")
	var start = text.find("\nfunc "+name+"(")
	if start<0: return ""
	start+=1
	var finish = text.find("\nfunc ",start+1)
	return text.substr(start,finish-start if finish>=0 else -1).strip_edges()

func verify_controller_copy122() -> bool:
	# Fail if the shared finite controller changes without being reviewed here.
	# Only role parameter selection and the shared lean argument may differ.
	var expected = function_source122("res://tests/test_strategy122.gd","update_controller")
	if expected.is_empty(): return false
	expected=expected.replace("\tvar own: Dictionary = model.fighters[index]",
		"\tvar selection: Dictionary = active_roles[\"trial\" if index==active_side else \"reference\"]\n\tpolicy=str(selection.policy); target=str(selection.target)\n\tvar selected_guard = str(selection.guard)\n\tvar own: Dictionary = model.fighters[index]")
	expected=expected.replace("guard_mode==","selected_guard==")
	expected=expected.replace("model.set_controls(index,aim,0.0,","model.set_controls(index,aim,common_lean,")
	return expected==function_source122("res://tests/test_counterplay122.gd","update_controller")

func metrics(f: Dictionary) -> Dictionary:
	var result = super.metrics(f)
	result.lean=float(f.lean)
	result.lean_velocity=float(f.get("lean_velocity",0.0))
	result.unsteady=float(f.get("unsteady",0.0))
	return result

func collect_events(model: JoustMatch, side: int, elapsed: float, events: Array, first_contacts: Dictionary) -> void:
	var start = events.size()
	super.collect_events(model,side,elapsed,events,first_contacts)
	for index in range(start,events.size()):
		var event: Dictionary = events[index]
		if event.get("type","")!="hit": continue
		var attack_role = "trial" if int(event.attacker)==side else "reference"
		var defense_role = "trial" if int(event.defender)==side else "reference"
		event.requested_target=active_roles[attack_role].target
		event.defender_guard_policy=active_roles[defense_role].guard
		event.requested_common_lean=common_lean
		# zone/contact_geometry/shield_region are the untouched natural sweep.

func simulate(stats: Dictionary, seed_value: int, side: int, swapped: bool, policy: String, target: String) -> Dictionary:
	active_side=side
	var row = super.simulate(stats,seed_value,side,swapped,policy,target)
	row.configuration=active_fixture
	row.trial_intent=active_roles.trial.duplicate(true)
	row.reference_intent=active_roles.reference.duplicate(true)
	row.guard_mode="per_role"
	row.lean=common_lean
	row.protocol="counterplay122_v2"
	return row

func roles122(config: Dictionary) -> Dictionary:
	return {"trial":{"target":config.trial_target,"guard":config.trial_guard,"policy":trial_policy,"lean":common_lean},
		"reference":{"target":config.reference_target,"guard":config.reference_guard,"policy":reference,"lean":common_lean}}

func kits_for_seed122(seed_value: int) -> Array:
	if selected_kit=="both": return ["light","heavy"]
	if selected_kit=="paired": return ["light" if posmod(seed_value,2)==0 else "heavy"]
	return [selected_kit]

func phases_for_seed122(seed_value: int) -> Array:
	if phase_pairs=="both": return [false,true]
	# Cross two independent bits instead of tying kit and gait to seed parity.
	# Four seeds: light/original, heavy/swapped, light/swapped, heavy/original.
	return [(posmod(seed_value,2)==1)!=(posmod(floori(float(seed_value)/2.0),2)==1)]

func plan122() -> Dictionary:
	var result = {"trials_per_configuration":0,"seed_kit_groups_per_configuration":0,
		"role_pairs_per_configuration":0,"kit_groups":{"light":0,"heavy":0},
		"shield_groups":{"baseline":0,"light":0,"heavy":0},
		"phase_role_pairs":[0,0],"kit_phase_role_pairs":{"light":[0,0],"heavy":[0,0]},
		"shield_phase_role_pairs":{"baseline":[0,0],"light":[0,0],"heavy":[0,0]}}
	for seed_value in range(first_seed,first_seed+cases):
		for kit in kits_for_seed122(seed_value):
			var shield = shield_for_seed122(seed_value)
			result.seed_kit_groups_per_configuration+=1
			result.kit_groups[kit]+=1
			result.shield_groups[shield]+=1
			for swapped in phases_for_seed122(seed_value):
				result.role_pairs_per_configuration+=1
				result.trials_per_configuration+=2
				result.phase_role_pairs[1 if swapped else 0]+=1
				result.kit_phase_role_pairs[kit][1 if swapped else 0]+=1
				result.shield_phase_role_pairs[shield][1 if swapped else 0]+=1
	result.planned_trials=int(result.trials_per_configuration)*configuration_ids.size()
	result.configurations=configuration_ids.size()
	result.unique_seeds=cases
	return result

func empty_role_summary122() -> Dictionary:
	return {"recorded_hits":0,"no_recorded_hit_trials":0,"actual_hit_zones":{},"actual_shield_regions":{},
		"solid_hits":0,"glances":0,"damage_inflicted":0.0,"shield_loss_inflicted":0.0,
		"impulses":[],"contact_speeds":[],"actual_lean_at_own_contact":[],"arm_at_own_contact":[],
		"minimum_stamina":[],"minimum_support":[],"unseated":0,"dead":0,"ko":0,"broken":0}

func counter_summary122(rows: Array) -> Dictionary:
	var summary: Dictionary = {}
	for row in rows:
		var key = str(row.configuration)+"/"+str(row.kit)+"/shield="+str(row.shield_fixture)+"/lean="+str(row.lean)
		if not summary.has(key):
			summary[key]={"trials":0,"unique_seeds":[],"side_counts":[0,0],"phase_counts":[0,0],
				"full_matches":0,"complete_passes":0,"wins":0,"losses":0,"draws":0,"undecided":0,"timeouts":0,
				"trial":empty_role_summary122(),"reference":empty_role_summary122(),
				"trial_intent":row.trial_intent,"reference_intent":row.reference_intent,
				"shield_fixture":row.shield_fixture,"shield_item":row.shield_item}
		var group: Dictionary = summary[key]
		group.trials+=1
		if int(row.seed) not in group.unique_seeds: group.unique_seeds.append(int(row.seed))
		group.side_counts[int(row.side)]+=1; group.phase_counts[1 if bool(row.phase_swapped) else 0]+=1
		if bool(row.full_match_complete): group.full_matches+=1
		if bool(row.complete_pass): group.complete_passes+=1
		if bool(row.timeout): group.timeouts+=1
		elif not bool(row.full_match_complete): group.undecided+=1
		elif int(row.winner)==0: group.wins+=1
		elif int(row.winner)==1: group.losses+=1
		else: group.draws+=1
		for role in ["trial","reference"]:
			var data: Dictionary = group[role]
			var own_hits = 0
			for event in row.events:
				if event.get("type","")!="hit" or bool(event.trial_attack)!=(role=="trial"): continue
				own_hits+=1; data.recorded_hits+=1
				var zone = str(event.get("zone","unknown"))
				data.actual_hit_zones[zone]=int(data.actual_hit_zones.get(zone,0))+1
				if zone=="shield":
					var region = str(event.get("shield_region","unknown"))
					data.actual_shield_regions[region]=int(data.actual_shield_regions.get(region,0))+1
				if bool(event.get("glanced",false)): data.glances+=1
				else: data.solid_hits+=1
				data.damage_inflicted+=maxf(0.0,float(event.get("defender_hp_before",0.0))-float(event.get("defender_hp_after",0.0)))
				data.shield_loss_inflicted+=maxf(0.0,float(event.get("shield_before",0.0))-float(event.get("shield_after",0.0)))
				data.impulses.append(float(event.get("impulse",0.0)))
				data.contact_speeds.append(float(event.get("speed",0.0)))
				data.actual_lean_at_own_contact.append(float(event[role].lean))
				data.arm_at_own_contact.append(float(event[role].arm))
			if own_hits==0: data.no_recorded_hit_trials+=1
			data.minimum_stamina.append(float(row[role+"_min_stamina"]))
			var support = 1.0
			for pass_record in row.per_pass.values(): support=minf(support,float(pass_record[role].minimum_support))
			data.minimum_support.append(support)
			for flag in ["unseated","dead","ko","broken"]:
				if bool(row[role][flag]): data[flag]+=1
	return summary

func run() -> void:
	# The new protocol defaults to one natural pass and deliberate shared
	# support, not the original throttle protocol's neutral posture.
	first_pass_screen=true; phase_pairs="crossed"; selected_kit="paired"
	var has_explicit = false; var named_configurations = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): report_path=arg.trim_prefix("--report=")
		if arg.begins_with("--first-seed="): first_seed=int(arg.trim_prefix("--first-seed="))
		if arg.begins_with("--cases="): cases=clampi(int(arg.trim_prefix("--cases=")),1,50)
		if arg.begins_with("--configurations="):
			named_configurations=true; configuration_ids.clear()
			for value in arg.trim_prefix("--configurations=").split(","):
				if value not in configuration_ids: configuration_ids.append(value)
		if arg.begins_with("--trial-policy="): trial_policy=arg.trim_prefix("--trial-policy=")
		if arg.begins_with("--reference-policy="): reference=arg.trim_prefix("--reference-policy=")
		if arg.begins_with("--mode="): mode=arg.trim_prefix("--mode=")
		if arg.begins_with("--kit="): selected_kit=arg.trim_prefix("--kit=")
		if arg.begins_with("--shield="): selected_shield122=arg.trim_prefix("--shield=")
		if arg.begins_with("--lean="): common_lean=float(arg.trim_prefix("--lean="))
		if arg.begins_with("--after-contact="): after_contact=arg.trim_prefix("--after-contact=")
		if arg=="--full-match": first_pass_screen=false
		if arg=="--first-pass-screen": first_pass_screen=true
		if arg.begins_with("--phase-pairs="): phase_pairs=arg.trim_prefix("--phase-pairs=")
		if arg.begins_with("--cadence="): cadence=clampf(float(arg.trim_prefix("--cadence=")),.10,1.0)
		if arg.begins_with("--delay="): delay=clampf(float(arg.trim_prefix("--delay=")),.10,1.0)
		if arg.begins_with("--threshold="): threshold=clampf(float(arg.trim_prefix("--threshold=")),600.0,3000.0)
		if arg.begins_with("--max-seconds="): max_seconds=clampf(float(arg.trim_prefix("--max-seconds=")),20.0,120.0)
		for key in ["trial_target","reference_target","trial_guard","reference_guard"]:
			var prefix = "--"+key.replace("_","-")+"="
			if arg.begins_with(prefix): explicit_fixture[key]=arg.trim_prefix(prefix); has_explicit=true
	var state = root.get_node("GameState")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "qa_" in state.save_path:
		quit(2); return
	if has_explicit:
		check(not named_configurations or configuration_ids==["explicit"],"Explicit roles cannot silently override a named fixture")
		configuration_ids=["explicit"]
	check(not configuration_ids.is_empty(),"No counterplay configuration selected")
	check(mode in ["arena","war"],"Unknown match mode")
	check(trial_policy in STRATEGIES and reference in STRATEGIES,"Unknown throttle policy")
	check(selected_kit in ["light","heavy","paired","both"],"Unknown kit selection")
	check(selected_shield122 in ["baseline","light","heavy","paired"],"Unknown shield selection")
	check(not (selected_kit=="paired" and selected_shield122=="paired"),"Do not couple paired armour with paired shields; use fixed --kit=light or heavy for the shield matrix")
	check(phase_pairs in ["crossed","both"],"Counterplay phase selection must be crossed or both")
	check(after_contact in ["hold","track"],"Unknown post-contact input rule")
	check(is_finite(common_lean) and common_lean>=0.0 and common_lean<=1.0,"Shared lean must be finite and between 0 and 1")
	var controller_copy_valid = verify_controller_copy122()
	check(controller_copy_valid,"Counterplay controller differs beyond explicit role selection and shared lean")
	var configurations: Dictionary = {}
	for name in configuration_ids:
		check(name=="explicit" or FIXTURES122.has(name),"Unknown fixture: "+name)
		if name!="explicit" and not FIXTURES122.has(name): continue
		var config: Dictionary = explicit_fixture.duplicate(true) if name=="explicit" else FIXTURES122[name].duplicate(true)
		for role in ["trial","reference"]:
			check(str(config[role+"_target"]) in TARGETS+["flank"],"Unknown target for "+role)
			check(str(config[role+"_guard"]) in ["adaptive","chest","head"],"Unknown guard for "+role)
		configurations[name]=roles122(config)
	if not failures.is_empty():
		write_report({"protocol":"counterplay122_v2","complete":false,"passed":false,"failures":failures,"rows":[]})
		quit(1); return
	var plan = plan122()
	check(int(plan.planned_trials)<=MAX_BATCH_TRIALS122,"Batch exceeds 16 trials; split seeds/configurations without changing absolute seeds")
	var kits: Dictionary = {}
	var shield_variants: Array = ["light","heavy"] if selected_shield122=="paired" else [selected_shield122]
	for kit in ["light","heavy"]:
		for shield in shield_variants:
			var equipped = equipment(state,kit)
			if shield!="baseline": equipped.shield="de_shield_0" if shield=="light" else "de_shield_1"
			for slot in equipped: check(not Catalogue.find(state.items,str(equipped[slot])).is_empty(),"Unknown fixture equipment: "+str(equipped[slot]))
			kits[equipment_key122(kit,shield)]={"equipped":equipped,"stats":Catalogue.stats(state.items,equipped),"armour_kit":kit,"shield_fixture":shield}
	for shield in shield_variants:
		check(Model.Condition.worn_kg(kits[equipment_key122("heavy",shield)].stats)>Model.Condition.worn_kg(kits[equipment_key122("light",shield)].stats),"Heavy armour fixture does not weigh more under the same shield")
	if selected_shield122=="paired":
		var light_shield: Dictionary = kits[equipment_key122("light","light")].stats
		var heavy_shield: Dictionary = kits[equipment_key122("light","heavy")].stats
		check(str(light_shield.shield_shape)==str(heavy_shield.shield_shape),"Shield comparison must keep catalogue silhouette family")
		for key in ["shield_kg","shield_scale","shield_capacity"]:
			check(float(heavy_shield[key])>float(light_shield[key]),"Catalogue heavy shield lacks expected load/coverage difference: "+key)
		check(float(heavy_shield.shield_speed)<float(light_shield.shield_speed),"Catalogue heavy shield must retain its slower finite handling")
	var sources: Dictionary = {}
	for path in ["res://tests/test_counterplay122.gd","res://tests/test_strategy122.gd","res://scripts/core/joust_match.gd","res://scripts/core/mounted_body115.gd","res://scripts/core/rider_rig115.gd","res://scripts/visual/rider_body114.gd","res://scripts/core/shield_geometry.gd","res://scripts/core/catalogue.gd","res://scripts/core/horse_condition.gd","res://scripts/core/rider_condition.gd","res://scripts/visual/horse_gait.gd","res://data/equipment.json","res://data/equipment_expansion.json","res://data/equipment_weights_v066.json","res://data/helmet_vision_v090.json","res://data/history_v051_de_it.json"]:
		sources[path]=FileAccess.get_sha256(path)
	var report = {"protocol":"counterplay122_v2","scope":"Natural production sweeps and shared articulated bodies. Paired role assignments, equal equipment, observation delay and cadence. No injected contacts, altered damage or manufactured winners; not AI, rendered, OS-input or human-play evidence.",
		"configurations":configurations,"mode":mode,"lean":common_lean,"cadence":cadence,"observation_delay":delay,"after_contact":after_contact,
		"support_scope":"The main matrix requests shared lean=.66 through finite set_controls from ready onward. Lean=0 or 1 is an explicit separate condition, not evidence for globally optimal support.",
		"held_world_height":true,"aim_error_pixels":"Same seeded uniform [-5,+5] for both roles, side assignments and configurations.",
		"command_clock":"Same seeded [0,cadence] offset; both roles observe before either is updated. No per-frame live enemy tracking.",
		"first_seed":first_seed,"seed_count":cases,"kit_selection":selected_kit,"shield_selection":selected_shield122,"phase_pairs":phase_pairs,"kits":kits,"plan":plan,
		"pairing":"New main plan: fixed light armour, shield=paired, phase-pairs=crossed. Absolute seed parity selects catalogue light/heavy shield; gait uses XOR of parity and the next bit. Fifty seeds from122000 give25 paired seeds per shield and25 of each gait phase, with12/13 gait split per shield. Both physical sides use identical gear/gait per pair. Legacy shield=baseline keeps shield_basic and the prior armour-selection semantics. Actual counts in plan are authoritative.",
		"shield_scope":"baseline=shield_basic; light=de_shield_0; heavy=de_shield_1. Both riders equip the same selected catalogue shield including actual mass, scale, capacity, handling, protection and load-speed effects; no manual stat normalization. New main comparison fixes armour so shield load is not bundled with an armour upgrade.",
		"target_scope":"head/body/shield legacy targets remain. flank is the actual Model.flank_position used by journey122 for a high-guard lower opening, observed through the same delayed history. body means chest centre and must not be relabelled abdomen/flank.",
		"sampling_scope":"Two sides and two gait legs of a seed are paired observations, not independent samples. Kit=both is a crossed smoke/reciprocal condition. Per-kit/per-phase counts in plan are authoritative for each batch.",
		"first_pass_screen":first_pass_screen,"max_seconds":max_seconds,"switch_gap":threshold,
		"stop_rule":"Natural first turn or ended plus unchanged 1s terminal body tail; unfinished matches retain winner=-2 and the production raw result." if first_pass_screen else "Complete production match plus unchanged 1s terminal body tail.",
		"contact_scope":"Requested target is labelled separately from actual zone/contact_geometry/shield_region. A shield hit can still load the rider; no_recorded_hit is not automatically a player aim miss. Unseat last_hit impulse is attribution, not the sum of all external and weapon-reaction loads.",
		"identity_scope":"Exact original absolute event/result identity only when throttle, target, guard and lean are identical for both roles; unequal intents are not expected to be invariant under role relabelling.",
		"source_sha256":sources,"controller_copy_valid":controller_copy_valid,"rows":[],"summary":{},"same_policy_checks":[],"failures":failures,"complete":false}
	if not write_report(report): quit(2); return
	if not failures.is_empty(): quit(1); return
	var started = Time.get_ticks_usec()
	for name in configuration_ids:
		active_fixture=name; active_roles=configurations[name].duplicate(true)
		for seed_value in range(first_seed,first_seed+cases):
			for kit in kits_for_seed122(seed_value):
				var shield = shield_for_seed122(seed_value)
				var equipment_key = equipment_key122(kit,shield)
				var identity_rows: Dictionary = {}
				for side in range(2):
					for swapped in phases_for_seed122(seed_value):
						var row = simulate(kits[equipment_key].stats,seed_value,side,swapped,trial_policy,str(active_roles.trial.target))
						row.kit=kit; row.shield_fixture=shield; row.shield_item=kits[equipment_key].equipped.shield; report.rows.append(row)
						if active_roles.trial==active_roles.reference:
							if side==0: identity_rows[str(swapped)]=row
							else:
								var identity = check_identity(identity_rows[str(swapped)],row)
								identity.configuration=name; identity.shield_fixture=shield; identity.shield_item=kits[equipment_key].equipped.shield
								report.same_policy_checks.append(identity)
						report.summary=counter_summary122(report.rows)
						report.wall_seconds=(Time.get_ticks_usec()-started)/1000000.0
						if not write_report(report): quit(2); return
						print("COUNTERPLAY122 ",mode," ",name," ",seed_value," ",kit," shield=",shield," side=",side," phase=",swapped," lean=",common_lean," winner=",row.winner," wall_s=",snappedf(float(row.wall_seconds),.01))
						await process_frame
	report.complete=true; report.passed=failures.is_empty()
	report.wall_seconds=(Time.get_ticks_usec()-started)/1000000.0
	if not write_report(report): quit(2); return
	quit(0 if failures.is_empty() else 1)
