extends SceneTree
## Delayed, fallible inputs at each free tier. Optionally change one slot
## of the observed heavy-shield loadout while keeping the same seed sequence.
## Real controls, AI, hits, damage, saddle release and results. No rendering,
## forced outcomes, post-hit overrides, or extrapolation to human win rates.
const Model=preload("res://scripts/core/joust_match.gd")
const Free=preload("res://scripts/core/free_duel120.gd")
const AI=preload("res://scripts/core/opponent_ai.gd")
const Campaign=preload("res://scripts/core/campaign.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const DT=1.0/120.0
var rows=[]
var failures=[]
var path=""
var selected_mode="arena"
var first=0
var count=4
var state
var start_ms=0
var reference_line=""
var free_kit="starter"
var revert_slot=""
const KIT_SLOTS=["armor","helmet","lance","shield","horse","caparison"]

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var tiers=[0,1,2,3]
	var levels=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg.begins_with("--mode="):selected_mode=arg.trim_prefix("--mode=")
		if arg.begins_with("--gear="):reference_line=arg.trim_prefix("--gear=")
		if arg.begins_with("--kit="):free_kit=arg.trim_prefix("--kit=")
		if arg.begins_with("--revert-slot="):revert_slot=arg.trim_prefix("--revert-slot=")
		if arg.begins_with("--first="):first=int(arg.trim_prefix("--first="))
		if arg.begins_with("--count="):count=clampi(int(arg.trim_prefix("--count=")),1,24)
		if arg.begins_with("--tiers="):
			tiers=[]
			for n in arg.trim_prefix("--tiers=").split(","):tiers.append(clampi(int(n),0,3))
		if arg.begins_with("--levels="):
			for n in arg.trim_prefix("--levels=").split(","):levels.append(clampi(int(n),1,80))
	state=root.get_node("GameState")
	if not revert_slot.is_empty() and (free_kit!="french_light" or revert_slot not in KIT_SLOTS):
		quit(2)
		return
	if free_kit not in ["starter","french_light","italian_plate"] or (free_kit!="starter" and not levels.is_empty()):
		quit(2)
		return
	if path.is_empty() or FileAccess.file_exists(path) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or selected_mode not in ["arena","war"] or reference_line not in ["","light","heavy"] or (not reference_line.is_empty() and levels.is_empty()):
		quit(2)
		return
	start_ms=Time.get_ticks_msec()
	for n in range(first,first+count):
		for option in (tiers if levels.is_empty() else levels):
			var row=play(n,option,not levels.is_empty())
			rows.append(row)
			if not write(false):quit(2);return
			await process_frame
	if rows.is_empty():failures.append("no rounds")
	if not write(true):quit(2);return
	quit(0 if failures.is_empty() else 1)

func write(done:bool)->bool:
	var f=FileAccess.open(path,FileAccess.WRITE)
	if f==null:return false
	f.store_string(JSON.stringify({"complete":done,"passed":done and failures.is_empty(),"failures":failures,"rows":rows,
		"seconds":(Time.get_ticks_msec()-start_ms)*.001}))
	f.close()
	return true

func player_line132(n:int)->String:
	return ["head","body","opening"][posmod(n,3)]

func choose_line136(strategy:String,pass_id:int,seen:Array)->String:
	if strategy=="switch":return "head" if pass_id==1 else "flank"
	if strategy=="opening":return "flank" if seen[3]>.55 else "head"
	return strategy

# PERF-137: allow a single control to vary within identical seeded trials.
func follows_guard137(assisted:bool)->bool:
	return assisted

func campaign_ai137(profile:Dictionary)->Dictionary:
	return profile

func make_match137(mode,player,enemy,random_seed):
	return Model.new(mode,player,enemy,random_seed)

func play(n:int,option:int,campaign:bool)->Dictionary:
	var started=Time.get_ticks_msec()
	var profile=state.default_profile()
	var ai=AI.new()
	var mode=selected_mode
	var enemy_kit:Dictionary
	var full_era=-1
	var enemy_era=-1
	if campaign:
		var level=Campaign.level(state.items,option)
		enemy_kit=Catalogue.stats(state.items,level.equipment)
		ai.configure(campaign_ai137(level.ai))
		mode=level.mode
	else:
		# Match the observed release-run outlier, now with delayed aim,
		# chest/low targets and guard changes rather than perfect tracking.
		if free_kit=="french_light":
			profile.renown=16
			profile.region=1
			profile.equipped.merge({"armor":"fr_armor_1","helmet":"fr_helmet_1","shield":"fr_shield_1",
				"lance":"fr_lance_long_1","horse":"horse_cob","caparison":"caparison_linen"},true)
		elif free_kit=="italian_plate":
			profile.renown=60
			profile.region=3
			profile.equipped.merge({"armor":"it_armor_5","helmet":"it_helmet_5","shield":"it_shield_5",
				"lance":"it_lance_long_5","horse":"horse_courser","caparison":"caparison_velvet"},true)
		profile.settings.free_difficulty=option
		full_era=Free.opponent_era(state.items,profile)
		if not revert_slot.is_empty():
			var original = profile.equipped[revert_slot]
			profile.equipped[revert_slot]=state.default_profile().equipped[revert_slot]
			if original==profile.equipped[revert_slot] or Catalogue.find(state.items,original).is_empty():
				failures.append("invalid comparison slot "+revert_slot)
		# Do not lock or replace the opponent manually. Flag changes to
		# matchmaking in the report so they are not counted as pure gear effects.
		enemy_era=Free.opponent_era(state.items,profile)
		enemy_kit=Free.opponent_stats(state.items,profile)
		ai.configure(Free.ai_profile(profile))
	var seed_value=132000+n
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value+431
	var player_kit=Catalogue.stats(state.items,profile.equipped) if reference_line.is_empty() else Campaign.reference_kit(state.items,option,reference_line)
	var m=make_match137(mode,player_kit,enemy_kit,seed_value)
	var player:Dictionary=m.fighters[0]
	var enemy:Dictionary=m.fighters[1]
	var strategy=player_line132(n)
	var assisted=posmod(n,6)>=3
	var cadence=30 if assisted else 48
	var delay=26 if assisted else 42
	var history=[]
	var next_tick=0
	var pass_id=-1
	var height=0.0
	var chosen=false
	var guard=.43
	var selected=""
	var actions=[]
	var hits=[]
	for tick in range(90*120):
		if m.phase=="ended":break
		if pass_id!=m.pass_number:
			history.clear()
			pass_id=m.pass_number
			next_tick=tick+delay
			chosen=false
			guard=.43
		# The observer sees only delayed visible positions. A steady hand
		# keeps its last world line until the next deliberate change.
		history.append([Model.head_position(enemy).y,Model.body_position(enemy).y,Model.flank_position(enemy).y,enemy.guard,Model.tip_position(enemy).y,absf(player.x-enemy.x)])
		if history.size()>delay+1:history.pop_front()
		if tick>=next_tick and not player.acted:
			var seen=history[0]
			selected=choose_line136(strategy,pass_id,seen)
			var offset=(5.0 if assisted else 11.0)*(1 if posmod(n,12)<6 else -1)
			height=seen[["head","body","flank"].find(selected)]+offset
			chosen=true
			if follows_guard137(assisted):
				var diff=seen[4]-Model.body_position(player).y
				guard=1.0 if diff< -30.0 else (0.0 if diff>22.0 else .43)
			next_tick=tick+cadence
		m.set_controls(0,Model.aim_for_height122(player,height) if chosen else -.08,.24 if assisted else 0.0,true,DT,guard)
		ai.update(m,1,profile.settings.difficulty,DT,rng)
		if m.phase=="charge" and absf(player.x-enemy.x)<620 and actions.size()<pass_id:
			actions.append({"pass":pass_id,"chosen":selected,"ai":ai.zone,"ai_guard":enemy.guard,"guard":guard,"ai_acted":enemy.acted})
		m.step(DT)
		record(m,pass_id,hits)
	if m.phase!="ended":failures.append("incomplete "+str([option,n]))
	else:
		for tick in range(120):
			m.advance_terminal_pose113(DT)
			record(m,pass_id,hits)
	var winner=int(m.result.get("winner",-2))
	if winner not in [-1,0,1]:failures.append("invalid result "+str([option,n]))
	if not campaign and option<2:
		for hit in hits:
			if hit.type=="hit" and hit.side==1 and hit.pass_id not in Free.PROFILES[option].attack_passes:
				failures.append("early AI attack "+str([option,n,hit.pass_id]))
	return {"seed":seed_value,"option":option,"campaign":campaign,"mode":mode,"gear":reference_line,"kit":free_kit,"winner":winner,"passes":m.pass_number,
		"reverted":revert_slot,"full_kit_opponent_era":full_era,"opponent_era":enemy_era,"opponent_shield_capacity":enemy_kit.shield_capacity,
		"strategy":strategy,"responsive":assisted,"unseated":[player.get("unseated",false),enemy.get("unseated",false)],"hp":[player.hp,enemy.hp],
		"shield":[player.shield,enemy.shield],"hits":hits,"actions":actions,"seconds":(Time.get_ticks_msec()-started)*.001}

func record(m,pass_id:int,hits:Array)->void:
	for e in m.drain_events():
		if e.type not in ["hit","unseat"]:continue
		hits.append({"side":e.get("attacker",-1),"type":e.type,"pass_id":pass_id,"zone":e.zone,"damage":e.get("damage",0),
			"points":e.get("points",0),"glance":e.get("glanced",false),"broke":e.get("broke",false),"shield_broke":e.get("shield_broke",false)})
