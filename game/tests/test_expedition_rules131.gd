extends SceneTree
const Model = preload("res://scripts/core/joust_match.gd")
const Brain = preload("res://scripts/core/opponent_ai.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Journey = preload("res://scripts/core/expedition131.gd")
const DT = 1.0/60.0
var state
var folder = ""
var batch = 0
var seconds = 0
var failures = []
var results = []
var started = 0
var last_progress = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, key: String) -> void:
	if not ok and not key in failures: failures.append(key)

func transact() -> void:
	var legacy = state.default_profile()
	legacy.erase("finishes131")
	legacy.owned.append_array(["eng_lance_long_0","de_lance_long_0","fr_lance_long_0","fr_shield_1","it_shield_1"])
	legacy.equipped.shield = "it_shield_1"
	state.profile = state.sanitize(legacy)
	check(state.profile.coins==520+87*2+133,"migration")
	check(state.sanitize(state.profile).coins==state.profile.coins,"migration repeated")
	check(state.profile.equipped.shield=="it_shield_1","lost equipped finish")
	state.profile=state.default_profile()
	state.profile.renown=999
	state.profile.coins=200000
	var families={}
	for item in state.items:
		if not item.has("family"): continue
		var cost = Catalogue.finish_price(item) if families.has(item.family) else int(item.price)
		var before = state.profile.coins
		state.purchase(item.id)
		state.purchase(item.id)
		check(before-state.profile.coins==cost and state.equip(item.id),"wrong price "+item.id)
		families[item.family]=true
	check(families.size()==24,"family count")
	state.purchase("shield_laurel")
	check("shield_laurel" not in state.profile.owned,"bought trophy")
	state.load_profile()
	check(state.profile.owned.size()==103,"missing purchases after reload")
	state.profile = state.default_profile()
	var path = state.save_path
	state.save_path=folder+"/absent/qa_bad.json"
	state.purchase("eng_shield_0")
	check(state.profile.coins==520 and "eng_shield_0" not in state.profile.owned,"rollback purchase")
	check(not state.journey_action("light",-1,"quest") and state.profile.journey.is_empty(),"rollback expedition")
	state.save_path=path
	check(state.journey_action("light",-1,"quest"),"start")
	state.award_journey("tie",0)
	check(state.profile.journey.lives==3 and state.profile.journey.wins==0,"draw")
	check(state.award_journey("tie",-1).is_empty(),"duplicate award")
	state.award_journey("one",1)
	var choices=Journey.offers(state.profile.journey)
	check(state.save_slot(1),"manual write")
	check(state.journey_action("reroll",state.profile.journey.turn),"refresh")
	check(not state.journey_action("reroll",state.profile.journey.turn),"double refresh")
	check(state.load_slot(1) and choices==Journey.offers(state.profile.journey),"manual restore")
	var snapshot=JSON.stringify(state.profile)
	state.load_profile()
	check(snapshot==JSON.stringify(state.profile),"automatic restore")
	check(state.journey_action(choices[0],state.profile.journey.turn),"select")
	check(state.journey_action("ride",state.profile.journey.turn),"road")
	for i in range(3):state.award_journey("loss"+str(i),-1)
	check(state.profile.journey.stage=="ended" and state.profile.coins==550,"third defeat")
	check(state.award_journey("extra",1).is_empty(),"postgame award")
	check(state.profile.matches==0 and state.profile.campaign_cleared.is_empty(),"normal campaign modified")

func simulate() -> void:
	var seen={}
	for i in range(120):
		var mode=Journey.MODES.keys()[i%3]
		var kit=Journey.KITS.keys()[int(i/3.0)%3]
		var profile=state.default_profile()
		profile.journey=Journey.start(mode,kit,1234+i,"2026-12-12")
		var run_state=profile.journey
		for n in range(52 if mode=="endless" else 15):
			var level=Journey.encounter(state.items,run_state)
			check(level.boss==((n+1)%5==0),"boss schedule")
			check(level.player_stats.speed<=1.35 and level.player_stats.power<=1.65,"limits")
			Journey.settle(profile,1)
			if run_state.stage=="ended":break
			if run_state.stage=="pick":
				var picks=Journey.offers(run_state)
				if picks.is_empty():
					failures.append("empty choices")
					return
				var card=picks[(i+n)%picks.size()]
				seen[card]=true
				check(Journey.decide(run_state,card),"valid card")
				check(not Journey.decide(run_state,card),"repeat pick")
			var options=Journey.road(run_state)
			for option in options:
				if option.has("item"):check(not Catalogue.find(state.items,option.item).is_empty(),"unknown "+option.item)
			if not Journey.decide(run_state,options[(n+i)%3].id):check(Journey.decide(run_state,"ride"),"free path")
			if n%5==0:check(JSON.stringify(Journey.restore(run_state,state.items))==JSON.stringify(run_state),"resume")
		if mode=="endless":
			for loss in range(3):Journey.settle(profile,-1)
			check(profile.records131.best==52 and profile.coins==1220,"endless record")
		else:
			check(profile.coins==1520 and profile.records131.get("perfect",false),"perfect reward")
		check(run_state.silver==0 and "shield_laurel" in profile.owned,"trophy and purse")
		if mode=="daily":
			profile.journey=Journey.start(mode,kit,1234+i,"2026-12-12")
			profile.journey.wins=14
			Journey.settle(profile,1)
			check(profile.coins==1520,"daily duplicate")
	check(seen.size()==48,"perk coverage")

func save(done: bool) -> void:
	var file=FileAccess.open(folder+("/report.json" if done else "/heartbeat.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":done and failures.is_empty(),"failures":failures,"wall_seconds":(Time.get_ticks_msec()-started)*.001,"matches":results.size(),"rows":results}))
	file.close()

func run() -> void:
	state=root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--batch="):batch=int(arg.trim_prefix("--batch="))
		if arg.begins_with("--seconds="):seconds=clampi(int(arg.trim_prefix("--seconds=")),0,540)
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	started=Time.get_ticks_msec()
	if batch%6==0 or seconds==0:
		transact()
		simulate()
	var profile=state.default_profile()
	var series=0
	while failures.is_empty() and Time.get_ticks_msec()-started<seconds*1000:
		if profile.journey.is_empty() or profile.journey.stage=="ended":
			var start_kit = Journey.KITS.keys()[(batch+series)%3]
			profile.journey=Journey.start(Journey.MODES.keys()[batch%3],start_kit,23131+batch*1000+series,"2026-12-12")
			series+=1
		var expedition=profile.journey
		var level=Journey.encounter(state.items,expedition)
		var opposing=Catalogue.stats(state.items,level.equipment)
		var seed_value=30000+batch*1000+results.size()
		var model=Model.new("arena",level.player_stats,opposing,seed_value)
		var player=Brain.new()
		var opponent=Brain.new()
		opponent.configure(level.ai)
		var rng=RandomNumberGenerator.new()
		rng.seed=seed_value+431
		var ticks=0
		while model.phase!="ended" and ticks<7200:
			player.update(model,0,batch%3,DT,rng)
			opponent.update(model,1,1,DT,rng)
			model.step(DT)
			model.drain_events()
			ticks+=1
		check(model.phase=="ended","stalled battle")
		var outcome=int(model.result.get("winner",-1))
		Journey.settle(profile,1 if outcome==0 else (-1 if outcome==1 else 0))
		results.append([expedition.kit,level.number,outcome,expedition.lives,expedition.payout,ticks])
		if expedition.stage=="pick":
			var choices=Journey.offers(expedition)
			check(Journey.decide(expedition,choices[(batch+series+results.size())%choices.size()]),"choice")
		if expedition.stage=="road":
			var route=Journey.road(expedition)[(batch+results.size())%3]
			if not Journey.decide(expedition,route.id):check(Journey.decide(expedition,"ride"),"fallback")
		check(JSON.stringify(Journey.restore(expedition,state.items))==JSON.stringify(expedition),"resume after combat")
		if Time.get_ticks_msec()-last_progress>20000:
			save(false)
			last_progress=Time.get_ticks_msec()
		await process_frame
	save(true)
	quit(0 if failures.is_empty() else 1)
