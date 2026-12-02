extends SceneTree
## Natural production sweeps; bounded input proxies are not human win rates.
const Model=preload("res://scripts/core/joust_match.gd")
const Brain=preload("res://scripts/core/opponent_ai.gd")
const Catalogue=preload("res://scripts/core/catalogue.gd")
const DT=1.0/120.0
var failures=[]
var height_carry120=false
var free_tiers120=false
var mode120="arena"
var pulse120=0.0
var brace120=0.0
var guard120=-1.0
var no_recoil120=false
func _initialize()->void:call_deferred("run")
func simulate(stats:Dictionary,enemy_stats:Dictionary,seed_value:int,side:int,difficulty:int,strategy:String,cadence:float,delay:float)->Dictionary:
	var model=Model.new(mode120,stats if side==0 else enemy_stats,enemy_stats if side==0 else stats,seed_value)
	var brain=Brain.new();var rng=RandomNumberGenerator.new();rng.seed=seed_value+431
	if free_tiers120:brain.configure(load("res://scripts/core/free_duel120.gd").PROFILES[difficulty])
	var observations=[];var hits=[];var history=[];var aim=-.08;var guard=.43;var clock=0.0;var pass_id=0
	var current_target="head";var chosen_height=0.0;var have_height=false;var min_support=1.0
	for tick in range(120*60):
		var player:Dictionary=model.fighters[side];var enemy:Dictionary=model.fighters[1-side]
		if pass_id!=model.pass_number:
			pass_id=model.pass_number;observations.clear();clock=0.0
		observations.append({"time":model.time_elapsed,"head":Model.head_position(enemy).y,"body":Model.body_position(enemy).y,"flank":Model.flank_position(enemy).y,"shield":Model.shield_position(enemy).y,"guard":enemy.guard,"tip":Model.tip_position(enemy).y})
		while observations.size()>1 and float(observations[1].time)<=model.time_elapsed-delay:observations.pop_front()
		clock-=DT
		if clock<=0 and model.time_elapsed-float(observations[0].time)>=delay:
			clock=cadence
			var seen:Dictionary=observations[0]
			current_target="flank" if strategy=="opening" and float(seen.guard)>.55 else "head"
			if strategy in ["body","shield"]:current_target=strategy
			var error=0.0 if cadence<.02 else (-5.0 if seed_value%2==0 else 5.0)
			chosen_height=float(seen[current_target])+error;have_height=true
			aim=asin(clampf((float(seen[current_target])+error-Model.hand_position(player).y)/Model.lance_length(player),-.629,.548))
			guard=1.0 if float(seen.tip)<Model.body_position(player).y-30 else (0.0 if float(seen.tip)>Model.body_position(player).y+22 else .43)
		if height_carry120 and have_height:aim=asin(clampf((chosen_height-Model.hand_position(player).y)/Model.lance_length(player),-.629,.548))
		model.set_controls(side,aim,brace120,true,DT,guard if guard120<0 else guard120)
		if model.phase=="charge":brain.update(model,1-side,difficulty,DT,rng)
		if absf(player.x-enemy.x)<600 and model.phase=="charge":
			history.append({"t":model.time_elapsed,"gap":absf(player.x-enemy.x),"target":current_target,"tip":Model.tip_position(player),"head":Model.head_position(enemy),"body":Model.body_position(enemy),"shield":Model.shield_position(enemy),"hand":Model.hand_position(player),"aim":player.aim,"shaft":float(player.get("_body_pose115",{}).get("lance_aim",player.aim)),"requested":aim,"support":player.get("seat_support",1),"stability":player.lance_stability})
			if history.size()>40:history.pop_front()
		model.step(DT)
		# Experimental changes are confined to this diagnostic. Compare pulse
		# shape at identical impulse integral, or isolate outgoing recoil.
		for physical in model.bodies115:
			if physical==null:continue
			for pending in physical.pending:
				if pending.get("experiment120",false):continue
				pending.experiment120=true
				if no_recoil120 and pending.part=="lance":pending.impulse=Vector2.ZERO
				if pulse120>0 and pending.part=="shield":
					pending.impulse*=Model.Mounted115.CONTACT_TIME/pulse120
					pending.remaining=pulse120
		min_support=minf(min_support,float(player.get("seat_support",1)))
		for event in model.drain_events():
			if event.get("type","") not in ["hit","unseat"]:continue
			var item=event.duplicate(true)
			item.pass_id=pass_id;item.time=model.time_elapsed;item.player_attack=int(item.get("attacker",-1))==side
			item.player_hp=player.hp;item.enemy_hp=enemy.hp
			item.player_shield=player.shield;item.enemy_shield=enemy.shield
			item.player_durability=player.durability;item.enemy_durability=enemy.durability
			item.player_aim=player.aim;item.enemy_aim=enemy.aim;item.aim_requested=aim;item.target=current_target
			if item.player_attack and item.type=="hit":item.approach=history.duplicate(true)
			hits.append(item)
		if model.phase=="ended":
			if model.has_method("advance_terminal_pose113"):
				for tail in range(120):
					model.advance_terminal_pose113(DT)
					for event in model.drain_events():
						if event.get("type","")=="unseat":hits.append(event.duplicate(true))
			return {"side":side,"difficulty":difficulty,"seed":seed_value,"strategy":strategy,"cadence":cadence,"delay":delay,"winner":-1 if model.result.winner==-1 else (0 if model.result.winner==side else 1),"result":model.result,"hits":hits,"seconds":model.time_elapsed,"player_hp":player.hp,"enemy_hp":enemy.hp,"player_shield":player.shield,"enemy_shield":enemy.shield,"player_broken":player.broken,"enemy_broken":enemy.broken,"min_support":min_support}
	failures.append("timeout "+str([side,difficulty,seed_value,strategy]))
	return {"timeout":true,"side":side,"difficulty":difficulty,"seed":seed_value,"strategy":strategy}
func run()->void:
	var path="";var cases=2;var seed_base=12001;var strategy="head";var cadence=.30;var delay=.25;var era=0;var difficulties=[0,1,2];var kit="starter"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
		if arg.begins_with("--cases="):cases=clampi(int(arg.trim_prefix("--cases=")),1,8)
		if arg.begins_with("--seed-base="):seed_base=int(arg.trim_prefix("--seed-base="))
		if arg.begins_with("--strategy="):strategy=arg.trim_prefix("--strategy=")
		if arg.begins_with("--cadence="):cadence=clampf(float(arg.trim_prefix("--cadence=")),DT,1)
		if arg.begins_with("--delay="):delay=clampf(float(arg.trim_prefix("--delay=")),0,1)
		if arg.begins_with("--era="):era=clampi(int(arg.trim_prefix("--era=")),0,4)
		if arg.begins_with("--kit="):kit=arg.trim_prefix("--kit=")
		if arg=="--height-carry":height_carry120=true
		if arg=="--free-tiers":free_tiers120=true
		if arg.begins_with("--mode="):mode120=arg.trim_prefix("--mode=")
		if arg=="--no-recoil":no_recoil120=true
		if arg.begins_with("--pulse="):pulse120=clampf(float(arg.trim_prefix("--pulse=")),.045,.20)
		if arg.begins_with("--lean="):brace120=clampf(float(arg.trim_prefix("--lean=")),-1,1)
		if arg.begins_with("--guard="):guard120=clampf(float(arg.trim_prefix("--guard=")),0,1)
		if arg.begins_with("--difficulties="):
			difficulties=[]
			for value in arg.trim_prefix("--difficulties=").split(","):difficulties.append(clampi(int(value),0,3))
	var state=root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or not "qa_" in state.save_path or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or strategy not in ["head","body","shield","opening"] or mode120 not in ["arena","war"]:quit(2);return
	var equipment=state.default_profile().equipped.duplicate()
	if kit=="reported":equipment.merge({"armor":"de_armor_0","helmet":"fr_helmet_1","horse":"horse_cob","lance":"lance_long","shield":"shield_basic"},true)
	var stats=Catalogue.stats(state.items,equipment)
	var enemy=Catalogue.opponent_stats(state.items,era)
	var report={"scope":"Natural arena/war sweeps at 120Hz, delayed fixed-cadence input proxy; BOTH sides. No injected contacts, no human play or visual evidence.","strategy":strategy,"era":era,"equipment":equipment,"kit":kit,"player_stats":stats,"enemy_stats":enemy,"rows":[],"failures":failures}
	report.mode=mode120
	report.height_carry=height_carry120
	report.free_tiers=free_tiers120
	report.experimental_pulse=pulse120;report.lean=brace120;report.fixed_guard=guard120;report.experimental_no_recoil=no_recoil120
	for difficulty in difficulties:
		if free_tiers120:
			var profile=state.default_profile();profile.equipped=equipment;profile.renown=165;profile.settings.free_difficulty=difficulty
			enemy=load("res://scripts/core/free_duel120.gd").opponent_stats(state.items,profile)
		for n in range(cases):
			for side in range(2):
				var row=simulate(stats,enemy,seed_base+n,side,difficulty,strategy,cadence,delay)
				row.enemy_stats=enemy
				report.rows.append(row)
				FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
				print("FEEL120 ",difficulty," ",side," ",n," winner=",row.get("winner",-9)," hits=",row.get("hits",[]).size())
	report.passed=failures.is_empty();report.complete=true
	# Preserve typed contact geometry for a separate read-only UI render audit.
	FileAccess.open(path+".var",FileAccess.WRITE).store_var(report)
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	quit(0 if failures.is_empty() else 1)
