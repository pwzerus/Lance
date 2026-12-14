extends "res://tests/test_expedition_rules131.gd"

# Paired diagnostic. Use the normal card and merchant decisions to construct
# late kits. Only the thirteenth fight runs through the match model here.
func late_profile(kit: String, variant: int, policy: int) -> Dictionary:
	var profile = state.default_profile()
	var trial = 11000+300*policy+100*Journey.KITS.keys().find(kit)
	for i in range(100):
		profile.journey=Journey.start("quest",kit,trial+i,"2026-12-12")
		profile.journey.wins=12
		if Journey.rng_for(profile.journey,7).randi_range(0,2)==variant: break
	var journey = profile.journey
	journey.wins=0
	for step in range(12):
		Journey.settle(profile,1)
		var cards=Journey.offers(journey)
		var card=survival_card(journey,cards) if policy==1 else cards[(step+variant)%3]
		check(Journey.decide(journey,card),"card")
		var options=Journey.road(journey)
		var route=survival_route(journey,options) if policy==1 else options[(step+variant)%2]
		if not Journey.decide(journey,route.id): check(Journey.decide(journey,"ride"),"road")
	check(not journey.elite and journey.wins==12,"gate setup")
	return journey

func fight_gate(level: Dictionary, ai: Dictionary, seed_value: int) -> int:
	var enemy=Catalogue.stats(state.items,level.equipment)
	var model=Model.new("arena",level.player_stats.duplicate(true),enemy,seed_value)
	var player=Brain.new()
	var opponent=Brain.new()
	opponent.configure(ai)
	var rng=RandomNumberGenerator.new()
	rng.seed=seed_value+431
	for tick in range(7200):
		player.update(model,0,1,DT,rng)
		opponent.update(model,1,1,DT,rng)
		model.step(DT)
		model.drain_events()
		if model.phase=="ended": return model.result.winner
	check(false,"gate stall")
	return -2

func write_pairs(done: bool) -> void:
	var file=FileAccess.open(folder+("/report.json" if done else "/heartbeat.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":done and failures.is_empty() and results.size()==18,
		"failures":failures,"wall_seconds":(Time.get_ticks_msec()-started)*.001,
		"pairs":results.size(),"matches":2*results.size(),"rows":results}))
	file.close()

func run() -> void:
	state=root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder=arg.trim_prefix("--folder=")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	started=Time.get_ticks_msec()
	skill=1
	for variant in range(3):
		for policy in range(2):
			for kit in Journey.KITS:
				var journey=late_profile(kit,variant,policy)
				var level=Journey.encounter(state.items,journey)
				var original=Journey.Campaign.level(state.items,41+variant)
				check(level.opponent==original.opponent and level.equipment==original.equipment,"opponent changed")
				var ai=original.ai.duplicate(true)
				var seed_value=77040+results.size()
				var first=fight_gate(level,ai,seed_value)
				ai.attack_lesson="change_once"
				ai.lesson_lines=["body","flank","head"]
				ai.lesson_offset=variant
				ai.feint=false
				var second=fight_gate(level,ai,seed_value)
				results.append([kit,level.opponent,policy,seed_value,first,second])
				write_pairs(false)
				await process_frame
	write_pairs(true)
	quit(0 if failures.is_empty() else 1)
