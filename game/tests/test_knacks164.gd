extends SceneTree
## ROUTE-164 rule cards. Headless, QA profile. Scripted riders through the
## normal control boundary: evidence about rules, not about how it feels.
const Model = preload("res://scripts/core/joust_match.gd")
const Brain = preload("res://scripts/core/opponent_ai.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Journey = preload("res://scripts/core/expedition131.gd")
const Knacks = preload("res://scripts/core/knacks164.gd")
const DT = 1.0/60.0
var state
var failures = []
var out = {}
var hard = false # QA only: blows strong enough to unseat the scripted rider

func _initialize(): call_deferred("run")
func check(ok: bool, why: String):
	if not ok and why not in failures: failures.append(why)

func rules():
	check(Journey.CARDS.size()==48 and Journey.RETIRED.size()==18,"deck size")
	for key in Knacks.CARDS: check(Journey.CARDS.has(key),"no text for "+key)
	for key in Journey.RETIRED: check(not Journey.CARDS.has(key),"still offered "+key)
	# Card groups: fixed by the seed, all six pairs appear, closed ones never do.
	var pairs = {}
	var decks = []
	for seed_value in range(240):
		var profile = state.default_profile()
		profile.journey = Journey.start("quest",Journey.KITS.keys()[seed_value%3],9000+seed_value,"2026-12-25")
		var run_state = profile.journey
		var open = Journey.groups(run_state)
		pairs[str(open)] = pairs.get(str(open),0)+1
		var held = []
		for n in range(14):
			Journey.settle(profile,1)
			var picks = Journey.offers(run_state)
			check(picks==Journey.offers(run_state),"offer moved")
			var left = Knacks.CARDS.keys().filter(func(key):return Knacks.CARDS[key] in open+["any"] and key not in run_state.cards)
			check(Knacks.CARDS.has(picks[1]) or left.is_empty() or left.all(func(key):return key==picks[0]),"no rule card in the middle")
			for key in picks: check(not Knacks.CARDS.has(key) or Knacks.CARDS[key] in open+["any"],"closed group")
			var key = picks[1]
			if Knacks.CARDS.has(key): held.append(key)
			check(Journey.decide(run_state,key) and Journey.decide(run_state,"ride"),"cannot take "+key)
			check(Journey.groups(run_state)==open,"groups moved")
			check(JSON.stringify(Journey.restore(run_state,state.items))==JSON.stringify(run_state),"resume")
			if n==5: decks.append(held.duplicate())
	check(pairs.size()==6,"pairs "+str(pairs))
	out.pairs = pairs
	# How alike are two quests after six wins, always taking the rule card?
	var shared = 0.0
	for i in range(0,decks.size()-1): shared += decks[i].filter(func(key):return key in decks[i+1]).size()/6.0
	out.shared_after_six = shared/(decks.size()-1)
	# A quest saved by c38 may hold withdrawn cards.
	var old = Journey.start("quest","long",5,"2026-12-01")
	old.wins = 3
	old.cards = ["wrist","crown","last"]
	check(Journey.restore(old,state.items)==old,"old quest lost")
	check(is_equal_approx(Journey.stats(state.items,old).lance_handling,Journey.stats(state.items,Journey.start("quest","long",5,"2026-12-01")).lance_handling*1.08),"old bonus lost")
	check(not Journey.stats(state.items,old).has("knacks164"),"plain cards counted as rules")
	units()

func rider(cards: Array) -> Dictionary:
	var m = Model.new("arena",Catalogue.stats(state.items,Journey.START).merged({"knacks164":cards},true),{},7)
	return m.fighters[0]

func strike(f: Dictionary, zone: String, number: int) -> float:
	var contact = {"zone":zone}
	return Knacks.strike(f,contact,number)

func units():
	var plain = Model.new("arena",{},{},7).fighters[0]
	check(not plain.has("knack164") and strike(plain,"head",3)==1.0 and Knacks.seat(plain,{},50.0,60.0)==50.0,"touched a plain rider")
	var f = rider(["fury","freehand","riposte"])
	check(strike(f,"body",1)==1.0,"early bonus")
	Knacks.settle(plain,f,{"zone":"shield"})
	check(is_equal_approx(strike(f,"body",2),1.0+Knacks.RIPOSTE),"riposte")
	Knacks.settle(plain,f,{"zone":"body"})
	check(is_equal_approx(strike(f,"body",2),1.0+Knacks.FURY+Knacks.RIPOSTE),"fury")
	Knacks.settle(f,plain,{"zone":"body"})
	plain.score = 2
	Knacks.watch([f,plain])
	check(is_equal_approx(strike(f,"body",2),1.0+Knacks.BEHIND),"trailing")
	f.score = 2
	Knacks.watch([f,plain])
	check(strike(f,"body",2)==1.0,"spent bonus kept")
	f = rider(["feint","focus","closer","opener"])
	check(is_equal_approx(strike(f,"head",1),1.28) and is_equal_approx(strike(f,"head",2),.94) and is_equal_approx(strike(f,"head",3),1.29),"pass order")
	f = rider(["feint","focus"])
	f.knack164.zone = "body"
	check(is_equal_approx(strike(f,"body",2),1.24) and is_equal_approx(strike(f,"head",2),1.22) and strike(f,"shield",2)==1.0,"line memory")
	f = rider(["feint","adept"])
	f.knack164.zone = "body"
	check(is_equal_approx(strike(f,"head",2),1.33),"adept")
	f = rider(["fresh","breath"])
	f.stamina = 50.0
	check(is_equal_approx(strike(f,"body",2),1.18),"fresh")
	f.stamina = 49.0
	check(strike(f,"body",2)==1.0,"tired horse")
	Knacks.settle(f,plain,{"zone":"body"})
	check(f.stamina==79.0,"breath")
	f = rider(["helm","splinter"])
	check(Knacks.points(f,{},"head",false,true,4)==6 and Knacks.points(f,{},"shield",false,false,1)==0 and Knacks.points(f,{},"head",true,false,0)==0,"points")
	f = rider(["squire","mend"])
	var full = f.stats.shield_capacity
	f.shield = full*.5
	check(Knacks.rerack(f,2)=="mend" and is_equal_approx(f.shield,full*.8),"mend")
	f.shield = 0.0
	check(Knacks.rerack(f,2)=="" and f.shield==0.0,"mended a broken shield")
	check(Knacks.rerack(f,3)=="squire" and f.shield==full and Knacks.rerack(f,3)=="","squire")
	f = rider(["shatter"])
	var blow = {"zone":"shield"}
	check(Knacks.spare(f,blow,10.0)==10.0 and not blow.has("saved164"),"charm spent on the shield")
	blow.zone = "head"
	check(Knacks.spare(f,blow,30.0)==15.0 and blow.saved164=="shatter" and Knacks.spare(f,{"zone":"head"},30.0)==30.0,"charm")
	f = rider(["oath","anchor"])
	f.lean = 0.0
	check(Knacks.seat(f,{},30.0,60.0)==30.0 and is_equal_approx(Knacks.seat(f,{},90.0,60.0),24.0) and Knacks.seat(f,{},90.0,60.0)==90.0,"oath")
	f.lean = .6
	check(is_equal_approx(Knacks.seat(f,{},50.0,60.0),41.0),"anchor")

func bout(level: Dictionary, cards: Array, seed_value: int, skill: int, tally: Dictionary) -> int:
	var stats = level.player_stats.duplicate(true)
	stats.erase("knacks164")
	if not cards.is_empty(): stats["knacks164"] = cards
	var enemy = Catalogue.stats(state.items,level.equipment)
	if hard:
		enemy.power *= 1.7
		stats.stability *= .7
	var m = Model.new("arena",stats,enemy,seed_value)
	var me = Brain.new()
	var foe = Brain.new()
	foe.configure(level.ai)
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value+431
	var ticks = 0
	while m.phase!="ended" and ticks<7200:
		me.update(m,0,skill,DT,rng)
		foe.update(m,1,1,DT,rng)
		m.step(DT)
		for event in m.drain_events():
			var text = Journey.knack_text(event,0)
			if event.type=="hit" and int(event.defender)==0:
				var bin = int(float(event.impulse_ratio)*10)
				tally.ratio[bin] = tally.ratio.get(bin,0)+1
				tally["saved"] = tally.get("saved",0)+int(event.has("saved164"))
				if event.get("saved164","")=="oath": tally["oath"] = tally.get("oath",0)+1
			if event.type=="unseat" and int(event.defender)==0:
				tally.falls += 1
				tally.fall_ratio.append(snappedf(tally.get("last_ratio",0.0),.01))
			if event.type=="hit" and int(event.defender)==0: tally["last_ratio"] = float(event.impulse_ratio)
			if event.type=="hit" and int(event.attacker)==0:
				tally.hits += 1
				var row = "%d" % m.pass_number
				if not tally.breath.has(row): tally.breath[row] = []
				tally.breath[row].append([roundi(event.mount_at_contact139),roundi(event.speed),roundi(event.impulse)])
				tally.impact += float(event.impulse)
			if text!="": tally.told[text.split("：")[0]] = tally.told.get(text.split("：")[0],0)+1
		ticks += 1
	check(m.phase=="ended","stalled")
	return 0 if int(m.result.winner)==-1 else (1 if int(m.result.winner)==0 else -1)

func run():
	state = root.get_node("GameState")
	var dir = ""
	var games = 0
	var skill = 1
	var sets = []
	var only = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): dir = arg.trim_prefix("--folder=")
		if arg.begins_with("--games="): games = int(arg.trim_prefix("--games="))
		if arg.begins_with("--skill="): skill = int(arg.trim_prefix("--skill="))
		if arg=="--hard": hard = true
		if arg.begins_with("--sets="): only = Array(arg.trim_prefix("--sets=").split(","))
	if dir=="" or DirAccess.dir_exists_absolute(dir) or not state.save_path.contains("qa_"): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	state.save_path = dir+"/qa_profile.json"
	state.backup_path = dir+"/qa_backup.json"
	rules()
	for text in only: sets.append([] if text=="none" else Array(text.split("+")))
	if sets.is_empty() and games>0:
		sets = [[]]
		for key in Knacks.CARDS: sets.append([key])
	var began = Time.get_ticks_msec()
	for cards in sets:
		var tally = {"win":0,"draw":0,"loss":0,"falls":0,"hits":0,"impact":0.0,"told":{},"ratio":{},"fall_ratio":[],"breath":{}}
		for g in range(games):
			# Same three stations, seeds and opponents for every set.
			var run_state = Journey.start("quest",Journey.KITS.keys()[g%3],700+g,"2026-12-25")
			run_state.wins = [4,8,13][int(g/3.0)%3]
			var result = bout(Journey.encounter(state.items,run_state),cards,4000+g,skill,tally)
			tally[["loss","draw","win"][result+1]] += 1
		tally.erase("last_ratio")
		var title = "none" if cards.is_empty() else "+".join(cards)
		out[title] = tally
		print("KNACK164 ",title," W%d D%d L%d falls=%d impact=%.1f told=%s" % [tally.win,tally.draw,tally.loss,tally.falls,tally.impact/maxf(1,tally.hits),str(tally.told)])
		if cards.is_empty(): print("KNACK164 ratio ",tally.ratio," falls ",tally.fall_ratio," stamina/speed/impact ",tally.breath)
	FileAccess.open(dir+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"seconds":(Time.get_ticks_msec()-began)*.001,"out":out},"\t"))
	print("KNACK164 DONE passed=",failures.is_empty()," ",failures," pairs=",out.get("pairs")," shared=",out.get("shared_after_six")," sec=",(Time.get_ticks_msec()-began)*.001)
	quit(0 if failures.is_empty() else 1)
