extends "test_games115.gd"
## Real Main matches with a deterministic, declared equipment/level matrix.
## The QA inventory is synthetic; this does not prove campaign affordability.
var loadout117={}
var level117=0
var tactics117=false
var watched117:WeakRef
var game117=0
var command_at117=-1.0
var input_samples117=[]
var ground_samples117=[]

func play(index:int) -> void:
	var state=root.get_node("GameState")
	var horses=[]
	for item in state.items:
		if item.slot=="horse":horses.append(str(item.id))
	var tier=[0,3,5][(index/horses.size())%3]
	var region=["eng","fr","de","it"][index%4]
	loadout117={"horse":horses[index%horses.size()],"armor":region+"_armor_"+str(tier),
		"helmet":region+"_helmet_"+str(tier),"shield":region+"_shield_"+str(tier),
		"lance":region+"_lance_long_"+str(tier),"caparison":"caparison_wool"}
	for id in loadout117.values():
		if Catalogue.find(state.items,id).is_empty():
			failures.append("Unknown matrix equipment: "+id);return
		if id not in state.profile.owned:state.profile.owned.append(id)
	state.profile.equipped.merge(loadout117,true)
	gear_renown=60
	level117=[1,28,68][(index/horses.size())%3]+index%horses.size()
	main.current_level=load("res://scripts/core/campaign.gd").level(state.items,level117)
	await super.play(index)

func configure_game(index:int,battle) -> void:
	battle.match_model.rng.seed=117000+index
	battle.ai_rng.seed=117431+index
	game117=index;command_at117=-1.0;input_samples117=[];ground_samples117=[]
	battle.effects.rider_landed.connect(func(speed):
		if ground_samples117.size()<16:
			var falls=[]
			for actor in battle.effects.bodies:
				falls.append({"age":actor.age,"cue_at":float(actor.ground_feedback_last_at117) if is_finite(float(actor.ground_feedback_last_at117)) else null,"count":actor.ground_feedback_count117,"contact":actor.ground_feedback_pending117.duplicate(true)})
			ground_samples117.append({"speed":speed,"phase":battle.match_model.phase,"time":battle.match_model.time_elapsed,"wall_msec":Time.get_ticks_msec(),"falls":falls}))
	if tactics117:
		battle.autoplay=false
		root.get_node("GameState").profile.settings.mouse_only=true
		watched117=weakref(battle)
		if not process_frame.is_connected(drive117):process_frame.connect(drive117)

func drive117() -> void:
	var battle=watched117.get_ref() if watched117 else null
	if not is_instance_valid(battle) or battle.is_finished:return
	var model=battle.match_model
	if model.phase!="charge":return
	var player:Dictionary=model.fighters[0];var enemy:Dictionary=model.fighters[1]
	var gap=absf(float(enemy.x)-float(player.x))
	var strategy=game117%4
	battle.mouse_held=strategy==0 or (strategy==1 and gap<1500) or (strategy==2 and gap>1500) or (strategy==3 and (model.time_elapsed<5.0 or gap<1800))
	battle.wheel_lean=.15 if strategy!=2 else -.2
	if model.time_elapsed<command_at117:return
	command_at117=model.time_elapsed+.6
	var rules=load("res://scripts/core/joust_match.gd")
	var target=rules.head_position(enemy) if strategy==0 else rules.body_position(enemy) if strategy==1 else rules.flank_position(enemy) if strategy==2 else rules.shield_position(enemy)
	battle.pointer_aim=asin(clampf((target.y-rules.hand_position(player).y)/rules.lance_length(player),-.629,.548))
	var tip_y=rules.tip_position(enemy).y;var chest_y=rules.body_position(player).y
	battle._select_guard(0 if tip_y<chest_y-30 else 2 if tip_y>chest_y+22 else 1)
	if input_samples117.size()<256:input_samples117.append({"time":model.time_elapsed,"gap":gap,"spur":battle.mouse_held,"aim_target":battle.pointer_aim,"aim_actual":player.aim,"guard_target":battle.guard_slot,"guard_actual":player.guard,"speed":player.speed,"stamina":player.stamina})

func inspect_game(index:int,battle,row:Dictionary) -> void:
	super.inspect_game(index,battle,row)
	row.ground_feedback=ground_samples117.duplicate(true)
	row.equipment=loadout117.duplicate(true)
	row.campaign_level=level117
	row.seed=117000+index
	row.opponent_equipment=battle.level.get("equipment",{}).duplicate(true)
	if tactics117:
		row.input_policy=["continuous_head","reserve_body","coast_flank","pulse_shield"][index%4]
		row.input_samples=input_samples117.duplicate(true)

func run() -> void:
	tactics117="--tactics" in OS.get_cmdline_user_args()
	await super.run()
	var path=folder+"/report.json"
	if not FileAccess.file_exists(path):return
	var source_text=FileAccess.get_file_as_string(path)
	# Keep the base report before annotating it. Undefined event times are
	# null, never +/-INF: Godot stringifies those as invalid JSON numbers.
	FileAccess.open(folder+"/report.base.json",FileAccess.WRITE).store_string(source_text)
	var parser=JSON.new()
	var parsed=parser.parse(source_text)
	if parsed!=OK or not parser.data is Dictionary:
		push_error("Live report parse failed at line "+str(parser.get_error_line())+": "+parser.get_error_message())
		quit(1);return
	var report:Dictionary=parser.data
	report.scope="Actual Main/Battle, ten horse IDs across three equipment tiers/four regions; deterministic RNG and real level AI. QA-owned equipment is a counterfactual matrix, not earned progression. Battle autoplay always spurs and aims at the head. Isolated GPU, Master muted, no OS input or human acceptance. Inherited fall/terminal gates unchanged; PNG capture intervals excluded from frame durations."
	if tactics117:
		report.scope="Actual Main/Battle with engine-set pointer/spur/lean/guard command targets; normal finite set_controls path and real AI. Four declared policies target head/body/flank/shield and vary throttle. This bypasses pointer mapping/OS input; not human reaction or campaign affordability evidence. Isolated GPU, QA-only inventory, Master muted. Inherited fall/terminal gates unchanged."
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
