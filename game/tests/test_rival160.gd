extends SceneTree
## RIVAL-160 rules check. Headless, QA profile, scripted riders at the normal
## control boundary. A simulation of rules, not evidence that it feels good.
const Model = preload("res://scripts/core/joust_match.gd")
const Rivals = preload("res://scripts/core/rivals160.gd")
const Campaign = preload("res://scripts/core/campaign.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
var AI = load("res://scripts/core/opponent_ai.gd")
const GUARDS = [1.0,.43,0.0]
var failures = []
var state
var out = {}

func _initialize(): call_deferred("run")
func check(ok: bool, why: String):
	if not ok: failures.append(why)

func bout(level: Dictionary, aim_line: int, guard_line: int, random_seed: int, script = null) -> Dictionary:
	var m = Model.new("arena",Catalogue.stats(state.items,{}) if level.is_empty() else Campaign.reference_kit(state.items,int(level.number)),Catalogue.stats(state.items,level.equipment),random_seed)
	var ai = (script if script else AI).new()
	ai.configure(level.ai)
	var rng = RandomNumberGenerator.new()
	rng.seed = random_seed+431
	var opening = -1.0
	var trace = 0
	var steps = 0
	while m.phase!="ended" and steps<16000:
		steps += 1
		var foe = m.fighters[1]
		var me = m.fighters[0]
		var target = [Model.head_position(foe),Model.body_position(foe),Model.flank_position(foe)][aim_line].y
		var gap = foe.x-me.x
		m.set_controls(0,Model.aim_for_height122(me,target),.2,gap<1700 and gap>0,1.0/120.0,GUARDS[guard_line])
		var d = ai.update(m,1,1,1.0/120.0,rng)
		if m.pass_number==1 and opening<0: opening = d.guard
		trace = hash([trace,d.zone,d.guard,d.lean,snappedf(d.target_y,.001)])
		m.step(1.0/120.0)
		m.drain_events()
	check(m.phase=="ended","bout did not finish %d" % int(level.number))
	var winner = int(m.result.get("winner",-1))
	return {"outcome":0 if winner==-1 else (1 if winner==0 else -1),"passes":ai.get("passes160"),"opening":opening,"trace":trace,"steps":steps}

func rules():
	var p = state.default_profile()
	check(p.rivals160.is_empty() and Rivals.waiting(p)==0,"fresh register not empty")
	var old = p.duplicate(true)
	old.erase("rivals160")
	check(state.sanitize(old).rivals160.is_empty(),"old save")
	var dirty = p.duplicate(true)
	dirty.rivals160 = {"5":{"wins":2.0,"losses":-3,"draws":"x","last":9,"aims":[0.0,1,7,2,2,2],"guards":"no"},"4":{"wins":1},"x":3}
	check(state.sanitize(dirty).rivals160=={"5":{"wins":2,"losses":0,"draws":0,"last":1,"aims":[0,1,2],"guards":[],"held":""}},"sanitize "+str(state.sanitize(dirty).rivals160))
	# RIVAL-165: level 5, then every tenth. Riders who left hand gear back.
	check(Rivals.numbers()==[5,10,20,30,40,50,60,70,80],"cadence "+str(Rivals.numbers()))
	var c38 = p.duplicate(true)
	c38.owned.append_array(["trophy161_fox","trophy161_raider"])
	c38.rivals160 = {"18":{"wins":3,"losses":1,"held":""},"27":{"wins":0,"losses":1,"held":"eng_armor_2"},"39":{"wins":0,"losses":1,"held":"eng_armor_2"},"20":{"wins":1,"held":"eng_shield_4"}}
	var moved = state.sanitize(c38)
	check(moved.rivals160.keys()==["20"] and moved.rivals160["20"].held=="eng_shield_4" and "eng_shield_4" not in moved.owned,"current rival changed")
	check(moved.owned.count("eng_armor_2")==1 and "trophy161_fox" in moved.owned and "trophy161_raider" in moved.owned,"old belongings lost")
	check(JSON.stringify(state.sanitize(moved))==JSON.stringify(moved),"moved twice")
	check(Rivals.habit([])==-1 and Rivals.habit([0,1])==-1 and Rivals.habit([2,1,2])==2 and Rivals.habit([1])==1,"habit")
	var seen = []
	for n in Rivals.numbers():
		check(not Rivals.unlocked(p,n),"locked %d" % n)
		p.campaign_cleared.append(n)
		var before = Campaign.level(state.items,n).duplicate(true)
		for wins in [0,1,2,3]:
			p.rivals160[str(n)] = {"wins":wins,"losses":0,"draws":0,"last":1,"aims":[1,1],"guards":[0,0],"held":""}
			var level = Rivals.encounter(state.items,p,n)
			for slot in level.equipment: check(Catalogue.find(state.items,level.equipment[slot]).get("slot")==slot,"kit %d %s" % [n,slot])
			check(level.mode=="arena" and level.ai.skill<=2.0 and level.ai.awareness<=2.0,"profile")
			check("head" not in level.ai.get("lesson_lines",[]) ,"struck the remembered guard %d" % n)
		check(Campaign.level(state.items,n)==before,"campaign cache changed %d" % n)
		seen.append(Campaign.level(state.items,n).opponent)
		p.rivals160.erase(str(n))
	out.names = seen
	var unique = {}
	for name_value in seen: unique[name_value] = true
	check(unique.size()==9,"names repeat")
	# Payment happens once, only on a win; the save survives a round trip.
	state.profile = p
	var purse = p.coins
	check(state.award_rival("a",5,-1,{1:{"aim":0,"guard":1}}).coins==0 and p.coins==purse,"paid a loss")
	check(state.award_rival("a",5,1,{}).is_empty() and p.rivals160["5"].wins==0,"paid twice")
	for i in range(4): state.award_rival("w%d" % i,5,1,{2:{"aim":2,"guard":-1},1:{"aim":2,"guard":0}})
	var expect = roundi(168*.25)+roundi(168*.4)+roundi(168*.6)+42
	check(p.coins==purse+expect and p.renown==1,"purse %d expected %d renown %d" % [p.coins-purse,expect,p.renown])
	check(p.rivals160["5"].aims==[2,2] and p.rivals160["5"].guards==[0],"memory order")
	check(state.award_rival("z",4,1,{}).is_empty(),"unlisted level")
	state.load_profile()
	check(state.profile.rivals160["5"]=={"wins":4,"losses":1,"draws":0,"last":1,"aims":[2,2],"guards":[0],"held":""},"round trip")

func run():
	state = root.get_node("GameState")
	var args = OS.get_cmdline_user_args()
	if not state.save_path.contains("qa_"): quit(2); return
	var dir = ""
	var picked = Rivals.numbers()
	var games = 6
	for arg in args:
		if arg.begins_with("--folder="): dir = arg.trim_prefix("--folder=")
		if arg.begins_with("--rivals="): picked = Array(arg.trim_prefix("--rivals=").split(",")).map(func(v):return int(v))
		if arg.begins_with("--games="): games = int(arg.trim_prefix("--games="))
	if dir=="" or DirAccess.dir_exists_absolute(dir): quit(2); return
	DirAccess.make_dir_recursive_absolute(dir)
	state.save_path = dir+"/qa_profile.json"
	state.backup_path = dir+"/qa_backup.json"
	rules()
	var old_ai = null
	for arg in args:
		if arg.begins_with("--old-ai="):
			old_ai = GDScript.new()
			old_ai.source_code = FileAccess.get_file_as_string(arg.trim_prefix("--old-ai="))
			check(old_ai.reload()==OK,"old AI did not compile")
	if old_ai:
		var compared = 0
		for n in picked:
			for variant in [0,2]:
				var level = Campaign.level(state.items,n)
				var a = bout(level,variant,1,9000+n)
				var b = bout(level,variant,1,9000+n,old_ai)
				check(a.trace==b.trace and a.steps==b.steps and a.outcome==b.outcome,"campaign AI changed at %d" % n)
				check(a.passes.is_empty(),"campaign rider kept a memory")
				compared += 1
		out.unchanged = compared
	else:
		for n in picked:
			var row = {}
			for aim_line in [0,1,2]:
				var tally = {"new":[0,0,0],"repeat":[0,0,0],"change":[0,0,0]}
				for g in range(games):
					var p = state.default_profile()
					p.campaign_cleared = [n]
					var first = bout(Rivals.encounter(state.items,p,n),aim_line,1,n*100+g)
					tally.new[first.outcome+1] += 1
					check(not first.passes.is_empty(),"nothing observed %d" % n)
					Rivals.remember(p,n,-1,first.passes)
					var entry = Rivals.record(p,n)
					if g==0: row["seen%d" % aim_line] = [entry.aims,entry.guards]
					var level = Rivals.encounter(state.items,p,n)
					var again = bout(level,aim_line,1,n*100+g+50)
					tally.repeat[again.outcome+1] += 1
					if Rivals.habit(entry.aims)>=0: check(is_equal_approx(again.opening,GUARDS[Rivals.habit(entry.aims)]),"did not open on memory %d" % n)
					var changed = bout(level,(aim_line+1)%3,0,n*100+g+50)
					tally.change[changed.outcome+1] += 1
				row[["head","body","flank"][aim_line]] = tally
			out[str(n)] = row
			print("RIVAL160 ",n," ",JSON.stringify(row))
	FileAccess.open(dir+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"out":out},"\t"))
	print("RIVAL160 DONE passed=",failures.is_empty()," ",failures.slice(0,12)," ",out.get("names",""))
	quit(0 if failures.is_empty() else 1)
