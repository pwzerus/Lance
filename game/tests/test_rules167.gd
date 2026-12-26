extends SceneTree
## LEVEL-167. Bouts 81 to 200 and their house rules. Headless, QA profile.
## Scripted riders through the normal control boundary: evidence that a rule
## does what its text says, not that the bout is fun.
##   --folder=DIR  --levels=81,90  --games=2  --skill=1
const Model = preload("res://scripts/core/joust_match.gd")
const Brain = preload("res://scripts/core/opponent_ai.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Campaign = preload("res://scripts/core/campaign.gd")
const Rules = preload("res://scripts/core/rules167.gd")
const Rivals = preload("res://scripts/core/rivals160.gd")
const DT = 1.0/60.0
const KITS = [
	{"armor":"eng_armor_5","helmet":"eng_helmet_5","shield":"eng_shield_5","lance":"eng_lance_long_5","horse":"horse_e4"},
	{"armor":"fr_armor_4","helmet":"fr_helmet_5","shield":"fr_shield_4","lance":"fr_lance_light_5","horse":"horse_courser"},
	{"armor":"de_armor_5","helmet":"de_helmet_5","shield":"de_shield_5","lance":"de_lance_stout_5","horse":"horse_steady"}]
var state
var failures = []
var out = {}

func _initialize(): call_deferred("run")
func check(ok: bool, why: String):
	if not ok and why not in failures: failures.append(why)

func data():
	var levels = Campaign.levels(state.items)
	var names = {}
	var total = 0
	for level in levels:
		var n = int(level.number)
		names[level.opponent] = true
		total += int(level.reward_coins)
		check(level.has("rules167")==(n>80),"rule presence %d" % n)
		check(n<=80 or level.reward_coins==(1368 if n%10==0 else 1068),"purse %d" % n)
		if n>80:
			check(level.rules167.all(func(key):return Rules.RULES.has(key)),"unknown rule %d" % n)
			check(level.mode=="arena" or not Rules.scored(level.rules167),"war bout ignores its rule %d" % n)
			check(level.ai.skill>=1.1 and level.ai.skill<1.93 and level.ai.awareness<1.89,"profile %d" % n)
			check(level.quality==5,"kit quality %d" % n)
			check("两轮" not in level.hint or not ("single" in level.rules167 or "long" in level.rules167),"advice counts passes wrongly %d" % n)
	check(names.size()==200,"names repeat %d" % names.size())
	check(Campaign.CHAPTERS.size()==20 and Campaign.LATE_BOSSES.size()==12 and Campaign.LATE_RULES.size()==11 and Campaign.FINAL_RULES.size()==10,"chapter tables")
	for n in range(90,201,10): check(Rivals.RIVALS.has(n) and not Rivals.trophy(state.items,n).is_empty(),"rival %d" % n)
	for row in [[[200],false],[range(1,200),false],[range(1,200)+[199],false],[range(1,81),false],[range(1,201),true]]:
		check(Campaign.all_complete({"campaign_cleared":row[0]})==row[1],"finale for %d clears" % row[0].size())
	# An old save with all 80 clears opens 81 and keeps its record.
	var p = state.default_profile()
	p.campaign_cleared = range(1,81)
	var kept = state.sanitize(p)
	check(kept.campaign_cleared==range(1,81),"old clears lost")
	state.profile = kept
	check(state.campaign_frontier()==81 and state.campaign_unlocked(81) and not state.campaign_unlocked(82),"81 not open")
	out.coins = total

func rules():
	var plain = Catalogue.stats(state.items,KITS[0])
	var before = JSON.stringify(plain)
	for key in Rules.RULES:
		var fitted = Rules.fit(plain,[key])
		check(JSON.stringify(plain)==before,"kit changed by "+key)
		var changed = fitted.keys().filter(func(field):return str(fitted[field])!=str(plain.get(field)))
		check(changed==({"thin":["shield_capacity"],"swift":["speed"],"heavy":["power"],"tired":["endurance"]}.get(key,[])),"%s changed %s" % [key,changed])
		var m = Model.new("arena",fitted,fitted,7)
		Rules.begin(m,[key])
		check(m.max_passes167=={"single":1,"long":5}.get(key,3) and m.shield_scores167==(key!="openline") and int(m.fighters[1].score)==(2 if key=="behind" else 0) and int(m.fighters[0].score)==0,"begin "+key)
	var m = Model.new("arena",plain,plain,7)
	Rules.begin(m,[])
	check(m.max_passes167==3 and m.shield_scores167,"plain bout changed")

func bout(level: Dictionary, kit: Dictionary, seed_value: int, skill: int, tally: Dictionary):
	var keys: Array = level.get("rules167",[])
	var m = Model.new(level.mode,Rules.fit(Catalogue.stats(state.items,kit),keys),Rules.fit(Catalogue.stats(state.items,level.equipment),keys),seed_value)
	Rules.begin(m,keys)
	var me = Brain.new()
	var foe = Brain.new()
	foe.configure(level.ai)
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_value+431
	var ticks = 0
	var scored = [0,2 if "behind" in keys else 0]
	while m.phase!="ended" and ticks<12000:
		me.update(m,0,skill,DT,rng)
		foe.update(m,1,1,DT,rng)
		m.step(DT)
		ticks += 1
		for event in m.drain_events():
			if event.type!="hit": continue
			tally.hits += 1
			scored[int(event.attacker)] += int(event.points)
			if event.zone=="shield":
				tally.shield += 1
				if "openline" in keys: check(int(event.points)==0,"a shield hit scored on %d" % level.number)
				if event.shield_broke: tally.broke[int(event.defender)] += 1
	check(m.phase=="ended","stalled on %d" % level.number)
	check(int(m.result.passes)<=m.max_passes167 and (m.result.reason=="terminal" or int(m.result.passes)==m.max_passes167),"passes on %d" % level.number)
	check(int(m.result.player_score)==scored[0] and int(m.result.enemy_score)==scored[1],"score sheet on %d" % level.number)
	tally.passes += int(m.result.passes)
	tally.seconds += ticks*DT
	tally[["win","loss"][int(m.result.winner)] if int(m.result.winner)>=0 else "draw"] += 1
	if m.result.player_unseated: tally.falls[0] += 1
	if m.result.enemy_unseated: tally.falls[1] += 1

func run():
	state = root.get_node("GameState")
	var dir = ""
	var games = 2
	var skill = 1
	var numbers = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): dir = arg.trim_prefix("--folder=")
		if arg.begins_with("--games="): games = int(arg.trim_prefix("--games="))
		if arg.begins_with("--skill="): skill = int(arg.trim_prefix("--skill="))
		if arg.begins_with("--levels="): numbers = Array(arg.trim_prefix("--levels=").split(",")).map(func(text):return int(text))
	if dir=="" or DirAccess.dir_exists_absolute(dir) or not state.save_path.contains("qa_"): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	state.save_path = dir+"/qa_profile.json"
	state.backup_path = dir+"/qa_backup.json"
	data()
	rules()
	var began = Time.get_ticks_msec()
	for number in numbers:
		var level = Campaign.level(state.items,number)
		var tally = {"win":0,"draw":0,"loss":0,"passes":0,"hits":0,"shield":0,"broke":[0,0],"falls":[0,0],"seconds":0.0}
		for g in range(games): bout(level,KITS[g%3],6000+number*7+g,skill,tally)
		out[str(number)] = tally
		print("RULES167 level ",number," ",level.get("rules167",[])," ",level.mode," ",tally)
	FileAccess.open(dir+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"games":games,"skill":skill,"seconds":(Time.get_ticks_msec()-began)*.001,"out":out},"\t"))
	print("RULES167 DONE passed=",failures.is_empty()," ",failures," coins=",out.coins," sec=",(Time.get_ticks_msec()-began)*.001)
	quit(0 if failures.is_empty() else 1)
