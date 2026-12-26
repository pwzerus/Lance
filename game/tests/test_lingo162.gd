extends SceneTree
## UI-162 English coverage without rendering. Feeds the display layer every
## sentence the rules and pages can build, and lists any Chinese left over.
const Lingo = preload("res://scripts/core/lingo162.gd")
const Report = preload("res://scripts/ui/combat_report.gd")
const Status = preload("res://scripts/ui/combat_status098.gd")
const Feedback = preload("res://scripts/core/contact_feedback.gd")
const Cues = preload("res://scripts/visual/combat_cues.gd")
const Rivals = preload("res://scripts/core/rivals160.gd")
const Campaign = preload("res://scripts/core/campaign.gd")
const Journey = preload("res://scripts/core/expedition131.gd")
const Compare = preload("res://scripts/ui/equipment_comparison.gd")
var left: Dictionary = {}
var glued: Dictionary = {}
var tried = 0

func say(value) -> void:
	if value is Dictionary:
		for key in value: say(value[key])
	elif value is Array or value is PackedStringArray:
		for entry in value: say(entry)
	elif value is String and not value.is_empty():
		tried += 1
		var answer = Lingo._book._resolve(value,0)
		if Lingo._has_han(str(answer[0]).replace("中文","")): left[value] = answer[0]
		elif answer[1]==2: glued[value] = answer[0]

func _init() -> void: run.call_deferred()

func run() -> void:
	var state = root.get_node("GameState")
	var folder = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder = arg.trim_prefix("--folder=")
	Lingo.apply("en")
	Lingo.auditing = true
	var book = JSON.parse_string(FileAccess.get_file_as_string(Lingo.DATA))
	for key in book: if not str(key).contains("%"): say(str(key))
	for item in state.items:
		for field in ["name","description","quality_name","historical_window","region"]: say(str(item.get(field,"")))
		say(Rivals.short_name(item))
		say(str(item.name).split(" · ")[-1])
		say(str(item.name).trim_prefix(str(item.region)).trim_prefix(" · ").strip_edges())
		var compared = Compare.summarize(state.items,state.profile.equipped,item)
		say(compared.lines)
	for level in Campaign.levels(state.items):
		say("第 %d 关 · %s" % [level.number,level.opponent])
		say("%s · %s" % [level.archetype_name,"实战" if level.mode=="war" else "竞技场"])
		say("%s，来自%s" % [level.archetype_name,level.region])
		say(Campaign.ai_label(level.ai))
		if level.has("rules167"):
			say("本关规矩："+Campaign.Rules.text(level.rules167)); say(Campaign.Rules.notice(level.rules167))
		say("对策："+str(level.hint))
		say("对策："+str(level.hint).replace("按住 W","滚轮向上"))
	for chapter in range(Campaign.CHAPTERS.size()):
		say(Campaign.chapter_note(chapter)); say("第 %d 章：%s" % [chapter+1,Campaign.CHAPTERS[chapter]]); say(Campaign.CHAPTERS[chapter]+"优胜")
	for turn in ["首轮","次轮","三轮","四轮","五轮","末轮"]: say("你出枪  "+turn); say("对手出枪  "+turn)
	for limit in [1,3,5]: say("%02d/%02d · 比分 %d : %d" % [1,limit,0,2]); say("PASS  %02d / %02d" % [1,limit])
	for spec in Rivals.Spoils.RETIRED.values(): say(spec.name)
	for n in Rivals.numbers():
		say(Rivals.RIVALS[n].title); say(Rivals.RIVALS[n].habit); say(Rivals.trophy(state.items,n).name); say(Rivals.Spoils.TROPHIES[n].trait)
		say("夺得「%s」 · 银币 +%d · 声望 +1　交手 %d 胜 %d 负 %d 平" % [Rivals.trophy(state.items,n).name,40,2,1,0])
	for aims in [[],[0,0,1],[1,1,2],[2,2],[0,1,2]]:
		for guards in [[],[0,0,1],[1,1],[2,2,0],[0,1,2]]:
			var entry = {"wins":1,"losses":0,"draws":0,"aims":aims,"guards":guards,"held":""}
			say(Rivals.memory_text(entry,true)); say(Rivals.memory_text(entry)); say(Rivals.advice(entry)); say(Rivals.callout(entry))
	for card in Journey.CARDS.values()+Journey.RETIRED.values(): say("%s　%s" % [card[0],card[1]])
	for key in Journey.Knacks.CARDS:
		say("就绪："+Journey._titles([key])); say("就绪："+Journey._titles([key,"adept","riposte"]))
		for share in [0.0,.24,1.05]: say(Journey.knack_text({"type":"hit","attacker":0,"defender":1,"knacks164":[key,"splinter"],"knack_share164":share},0))
	for event in [{"type":"knack","key":"mend","fighter":0},{"type":"knack","key":"squire","fighter":0},{"type":"hit","attacker":1,"defender":0,"saved164":"oath"},{"type":"hit","attacker":1,"defender":0,"saved164":"shatter"}]: say(Journey.knack_text(event,0))
	for number in [5,10]: say("首次通关 +%d 银币 +%d 声望　·　击败后成为宿敌" % [number*100,1])
	say("通过第 %d 关，第一位宿敌就会登场。" % 5)
	for item in state.items:
		var short = Rivals.short_name(item)
		say("「%s」被他拿走　交手 0 胜 2 负 0 平" % short)
		say("中途离场算认输：「%s」被他拿走。" % short)
		say("抢跑的轻骑 · 赌「%s」" % short)
	say(Journey.CARDS.values()); say(Journey.KITS.values()); say(Journey.MODES.values()); say(Journey.RANKS)
	for zone in ["head","body","flank","shield"]:
		for reason in ["impact","balance","health","unconscious","slip","seat"]:
			for flags in range(64):
				var hit = {"type":"hit","pass":1+flags%3,"attacker":flags%2,"defender":1-flags%2,"zone":zone,"ko_reason":reason,"dead":flags&2>0,"unseated":flags&4>0,"ko":flags&6>0,"glanced":flags&8>0,"broke":flags&16>0,"shield_broke":flags&32>0,"damage":50.0 if flags&8 else 8.0,"points":flags%4,"impulse":40.0,"balance_left":30.0,"unsteady":.4 if flags&16 else 0.0,"support":.6,"defender_hp_after":70.0 if flags&32 else 20.0,"attaint":flags&4>0,"shield_region":["center","face","rim"][flags%3],"speed":600.0,"drive":1.0}
				say(Status.contact_text(hit)); say(Status.score_text(hit)); say(Cues.contact_name(hit)); say(Feedback.explanation(hit)); say(Feedback.shield_text(hit))
				var end = hit.duplicate()
				end.type = "unseat"
				var events = [hit,end] if hit.ko else [hit]
				for mode in ["arena","war"]:
					say(Report.summarize(events,mode)); say(Report.summarize(events,mode,true)); say(Report.review_cause120(events,mode))
					say(Report.next_action(events,flags&1>0,{"passes":3,"winner":flags%3-1,"player_score":flags%5,"enemy_score":flags%4,"reason":"terminal" if hit.ko else "score","player_unseated":false}))
	var passed = left.is_empty()
	if folder!="":
		DirAccess.make_dir_recursive_absolute(folder)
		FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":passed,"tried":tried,"left":left,"glued":glued,"missing":Lingo.missing},"\t"))
	print("LINGO162 passed=",passed," tried=",tried," untranslated=",left.size()," glued=",glued.size())
	quit(0 if passed else 1)
