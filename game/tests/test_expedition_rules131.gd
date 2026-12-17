extends SceneTree
const Model = preload("res://scripts/core/joust_match.gd")
const Brain = preload("res://scripts/core/opponent_ai.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Journey = preload("res://scripts/core/expedition131.gd")
const JourneyUI = preload("res://scripts/ui/expedition_ui131.gd")
const DT = 1.0/60.0
var state
var folder = ""
var batch = 0
var seconds = 0
var failures = []
var results = []
var skill = 0
var deliberate = false
var seed_batch = 0
var started = 0
var last_progress = 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, key: String) -> void:
	if not ok and not key in failures: failures.append(key)

func audit_variants() -> void:
	var stats_by_family = {}
	for item in state.items:
		if not item.has("family"): continue
		var attributes = {}
		var fields = ["durability","power","reach","lance_handling","lance_kg","lance_type"] if item.slot=="lance" else ["shield_capacity","shield_speed","shield_kg","shield_shape","shield_class","shield_protection","shield_scale","shield_quality"]
		for key in fields: attributes[key] = item.stats.get(key)
		attributes.price = item.price
		attributes.renown = Catalogue.required_renown(item)
		if stats_by_family.has(item.family):
			check(attributes==stats_by_family[item.family],"regional gameplay delta "+item.id)
		else:
			stats_by_family[item.family] = attributes
		# Every region can be the first purchase, not just catalogue order.
		for region in Journey.Campaign.REGION_KEYS:
			var owned = [region+"_"+item.family]
			check(Catalogue.purchase_price(owned,item)==Catalogue.finish_price(item),"first region "+region)
	check(stats_by_family.size()==24,"family coverage")

func audit_limits() -> void:
	var demo = Journey.start("endless","long",715,"2026-12-12")
	demo.cards = Journey.CARDS.keys().slice(0,43)
	demo.wins = 44
	demo.stage = "pick"
	check(not Journey.decide(demo,"reroll") and demo.silver==150,"charged with too few offers")
	for key in ["wins","lives","payout","reroll"]:
		var invalid = demo.duplicate(true)
		invalid[key] = {"wins":0,"lives":0,"payout":70,"reroll":2}[key]
		check(Journey.restore(invalid,state.items).is_empty(),"accepted corrupted "+key)
	var daily = Journey.start("daily","stout",1200,"2026-12-12")
	var records = {"paid_day":"2026-12-12"}
	check(Journey.payout_for(daily,records,15)==0,"paid day forecast")
	check(Journey.payout_for(daily,{},15)==1000,"perfect forecast")
	daily.losses = 1
	check(Journey.payout_for(daily,{},15)==700,"normal forecast")
	check(Journey.payout_for(demo,{},50)==700,"endless forecast cap")
	var trade = Journey.start("quest","light",42,"2026-12-12")
	trade.stage = "road"
	trade.wins = 2
	trade.silver = 0
	var original = JSON.stringify(trade)
	check(not Journey.decide(trade,"trade") and JSON.stringify(trade)==original,"overspend")
	trade.silver = 500
	trade.cards = ["vault","bargain"]
	var offer = Journey.road(trade)[1]
	check(offer.id=="trade" and offer.cost==85,"stacked discount "+str(offer.cost))
	check(Journey.decide(trade,"trade") and trade.gear[offer.slot]==offer.item and trade.silver==500-offer.cost,"trade")
	# Actual merchant copy at entry and late gear tiers, without instantiating
	# a window, textures, rider or battle view.
	for suffix in ["1","5"]:
		for slot in ["armor","helmet","lance","shield","horse"]:
			var stem = "lance_light" if slot=="lance" else slot
			var item = "horse_courser" if slot=="horse" else "fr_"+stem+"_"+suffix
			var text = JourneyUI.trade_text(state,trade,{"slot":slot,"item":item})
			check(text.contains("→") and text.contains(Catalogue.find(state.items,item).name),"trade preview "+item)
	for key in range(100):
		var profile = state.default_profile()
		profile.journey = Journey.start("quest","light",key,"2026-12-12")
		var route = profile.journey
		Journey.settle(profile,1)
		check(Journey.decide(route,Journey.offers(route)[0]),"setup wager")
		var offer3 = Journey.road(route)[2]
		if offer3.id!="elite": continue
		var preview = route.duplicate()
		preview.elite = true
		var predicted = Journey.encounter(state.items,preview)
		check(not route.elite and Journey.decide(route,"elite"),"accept wager")
		Journey.settle(profile,-1)
		var retry = Journey.encounter(state.items,route)
		check(retry.opponent==predicted.opponent and retry.equipment==predicted.equipment and route.lives==2 and route.elite,"wager retry")
		var receipt=Journey.settle(profile,1)
		check(receipt.silver==150 and offer3.text.contains(str(receipt.silver)) and profile.coins==state.default_profile().coins,"wager purse")
		check(Journey.rank_of(Journey.offers(route)[0])>=1,"wager rarity")
		return
	check(false,"no early wager")

func transact() -> void:
	var legacy = state.default_profile()
	legacy.erase("common_start139")
	legacy.coins=520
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
	# The fault injection must reach the disk, even with a smaller new purse.
	var start_balance=state.profile.coins
	state.profile.coins=520
	var path = state.save_path
	state.save_path=folder+"/absent/qa_bad.json"
	check("存档不可写" in state.purchase("eng_shield_0"),"purchase reached storage")
	check(state.profile.coins==520 and "eng_shield_0" not in state.profile.owned,"rollback purchase")
	check(not state.journey_action("light",-1,"quest") and state.profile.journey.is_empty(),"rollback expedition")
	state.save_path=path
	state.profile.coins=start_balance
	check(state.journey_action("light",-1,"quest"),"start")
	state.award_journey("tie",0)
	check(state.profile.journey.lives==3 and state.profile.journey.wins==0,"draw")
	check(state.award_journey("tie",-1).is_empty(),"duplicate award")
	state.award_journey("one",1)
	var choices=Journey.offers(state.profile.journey)
	check(state.save_slot(1),"manual write")
	check(state.journey_action("reroll",state.profile.journey.turn),"refresh")
	for pick in Journey.offers(state.profile.journey):
		check(pick not in choices,"no repeats after paid refresh")
	check(not state.journey_action("reroll",state.profile.journey.turn),"double refresh")
	check(state.load_slot(1) and choices==Journey.offers(state.profile.journey),"manual restore")
	var snapshot=JSON.stringify(state.profile)
	state.load_profile()
	check(snapshot==JSON.stringify(state.profile),"automatic restore")
	check(state.journey_action(choices[0],state.profile.journey.turn),"select")
	check(state.journey_action("ride",state.profile.journey.turn),"road")
	for i in range(3):state.award_journey("loss"+str(i),-1)
	check(state.profile.journey.stage=="ended" and state.profile.coins==start_balance+30,"third defeat")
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
				if n<15:
					check(picks.size()==3,"three distinct rewards")
					for candidate in picks:
						var others=picks.duplicate()
						others.erase(candidate)
						check(Journey._distinct_choice(candidate,others),"dominated reward")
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
			check(profile.records131.best==52 and profile.coins==state.default_profile().coins+700,"endless record")
		else:
			check(profile.coins==state.default_profile().coins+1000 and profile.records131.get("perfect",false),"perfect reward")
		check(run_state.silver==0 and "shield_laurel" in profile.owned,"trophy and purse")
		if mode=="daily":
			profile.journey=Journey.start(mode,kit,1234+i,"2026-12-12")
			profile.journey.wins=14
			Journey.settle(profile,1)
			check(profile.coins==state.default_profile().coins+1000,"daily duplicate")
	check(seen.size()==48,"perk coverage")

# Compare a rider who plans the route with the rotating-choice baseline.
# No extra stats, hidden information, free transactions or altered outcomes.
func survival_card(expedition: Dictionary, cards: Array) -> String:
	var first = str(cards[0])
	var best = -INF
	for key in cards:
		var modifiers = Journey.CARDS[key][2]
		var value = 0.0
		for field in modifiers:
			var weight = {"armor":2.6,"helmet":2.4,"stability":1.7,"shield_capacity":.85,"endurance":.55,
				"shield_handling":.6,"speed":.7,"power":1.4,"durability":.32,"lance_handling":.7,
				"cash":.0006 if expedition.silver<140 else .0001,"discount":.22}.get(field,0.0)
			value += modifiers[field]*weight
		if key=="last" and expedition.lives>1: value*=.18
		if value>best:
			first = key
			best = value
	return first

func survival_route(expedition: Dictionary, options: Array) -> Dictionary:
	for key in ["heal","gift","trade","remount"]:
		for option in options:
			if option.id!=key or option.cost>expedition.silver: continue
			if key=="trade" and expedition.lives<3 and expedition.silver-option.cost<65: continue
			if key=="remount" and expedition.silver-option.cost<140: continue
			return option
	return options[0]

func save(done: bool) -> void:
	var file=FileAccess.open(folder+("/report.json" if done else "/heartbeat.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":done and failures.is_empty(),"failures":failures,"wall_seconds":(Time.get_ticks_msec()-started)*.001,"matches":results.size(),"rows":results,
		"skill":skill,"mode":Journey.MODES.keys()[batch%3],"seed_batch":seed_batch,"choices":"survival" if deliberate else "rotate"}))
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
	# Nine source seeds cover all mode/skill pairs. The second block reuses
	# their opponent pools and combat seeds but changes the between-fight policy.
	deliberate=batch>=22 and batch<=30
	seed_batch=batch-9 if deliberate else batch
	skill=(batch+int(batch/3.0))%3
	audit_variants()
	audit_limits()
	if batch%6==0 or seconds==0:
		transact()
		simulate()
	var profile=state.default_profile()
	var series=0
	while failures.is_empty() and Time.get_ticks_msec()-started<seconds*1000:
		if profile.journey.is_empty() or profile.journey.stage=="ended":
			var start_kit = Journey.KITS.keys()[(batch+series)%3]
			profile.journey=Journey.start(Journey.MODES.keys()[batch%3],start_kit,23131+seed_batch*1000+series,"2026-12-12")
			series+=1
		var expedition=profile.journey
		var level=Journey.encounter(state.items,expedition)
		var opposing=Catalogue.stats(state.items,level.equipment)
		var seed_value=30000+seed_batch*1000+results.size()
		var model=Model.new("arena",level.player_stats,opposing,seed_value)
		var player=Brain.new()
		var opponent=Brain.new()
		opponent.configure(level.ai)
		var rng=RandomNumberGenerator.new()
		rng.seed=seed_value+431
		var ticks=0
		while model.phase!="ended" and ticks<7200:
			player.update(model,0,skill,DT,rng)
			opponent.update(model,1,1,DT,rng)
			model.step(DT)
			model.drain_events()
			ticks+=1
		check(model.phase=="ended","stalled battle")
		var outcome=int(model.result.get("winner",-1))
		var previous_lives=expedition.lives
		var previous_coins=profile.coins
		Journey.settle(profile,1 if outcome==0 else (-1 if outcome==1 else 0))
		check(expedition.lives==previous_lives-int(outcome==1),"life delta")
		check(expedition.wins==level.number-1+int(outcome==0),"victory delta")
		check(profile.coins-previous_coins==expedition.payout,"payout mismatch")
		var entry=[expedition.kit,level.number,outcome,expedition.lives,expedition.payout,ticks,series,"",""]
		results.append(entry)
		if expedition.stage=="pick":
			var choices=Journey.offers(expedition)
			entry[7]=survival_card(expedition,choices) if deliberate else choices[(batch+series+results.size())%choices.size()]
			check(Journey.decide(expedition,entry[7]),"choice")
		if expedition.stage=="road":
			var options=Journey.road(expedition)
			var route=survival_route(expedition,options) if deliberate else options[(batch+results.size())%3]
			entry[8]=route.id
			if not Journey.decide(expedition,route.id):
				entry[8]="ride"
				check(Journey.decide(expedition,"ride"),"fallback")
		check(JSON.stringify(Journey.restore(expedition,state.items))==JSON.stringify(expedition),"resume after combat")
		if Time.get_ticks_msec()-last_progress>20000:
			save(false)
			last_progress=Time.get_ticks_msec()
		await process_frame
	save(true)
	quit(0 if failures.is_empty() else 1)
