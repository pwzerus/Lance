extends SceneTree

# Use the public save/load path, then verify the repertoire after the 30th win.
const Expedition = preload("res://scripts/core/expedition131.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Heraldry = preload("res://scripts/visual/heraldry.gd")
const Condition = preload("res://scripts/core/horse_condition.gd")
const Shield = preload("res://scripts/core/shield_geometry.gd")
var failures := []
var stats := {}

func check(ok: bool, message: String) -> void:
	if not ok and not failures.has(message):
		failures.append(message)

func _initialize() -> void:
	call_deferred("run")

func equipment(items: Array) -> void:
	var expected = [2.6,5.5,2.2,4.9,1.8,4.3]
	var weights = {"armor":[10,30],"helmet":[1.5,4.5],"lance":[3.5,10],"caparison":[0,7]}
	var clothes={"hat_straw139":.2,"hat_cone139":.3,"hat_hood139":.6,"hat_coif139":1.1,
		"tunic_linen139":1.0,"tunic_wool139":2.1,"tunic_leather139":4.0,"tunic_quilt139":6.8}
	var count := {}
	for item in items:
		var slot = item.slot
		count[slot] = count.get(slot,0)+1
		var mass = float(item.stats.get(slot+"_kg",-1))
		if slot=="shield":
			var named = item.id in ["shield_basic","shield_laurel","shield_sun"]
			var index = 0 if named else int(item.id.get_slice("_",2))
			check(index>=0 and index<6 and is_equal_approx(mass,expected[index]),"shield mass "+item.id)
		elif item.id in clothes:
			check(is_equal_approx(mass,clothes[item.id]),"cloth mass "+item.id)
			clothes.erase(item.id)
		elif slot in weights:
			check(mass>=weights[slot][0] and mass<=weights[slot][1],"load "+item.id)
	check(clothes.is_empty() and count.horse==11,"cloth and mount inventory")
	check(count.shield==27 and count.caparison==4,"equipment inventory")
	for style in ["linen","wool","velvet"]:
		for arms in Heraldry.ARMS:
			check(ResourceLoader.exists("res://assets/art/caparison066/%s_%s.png" % [style,arms]),"cloth "+style+arms)
	var kit = {"armor":"eng_armor_0","helmet":"eng_helmet_0","shield":"eng_shield_3","lance":"eng_lance_long_3","horse":"horse_bay"}
	var light = Catalogue.stats(items,kit)
	kit.armor="eng_armor_5"
	kit.helmet="eng_helmet_5"
	var heavy = Catalogue.stats(items,kit)
	check(Condition.seat(heavy)>Condition.seat(light),"heavy seat")
	check(Condition.agility(light)>Condition.agility(heavy),"light agility")
	check(Condition.load_speed_factor(light)>Condition.load_speed_factor(heavy),"light speed")
	var dressed=heavy.duplicate()
	dressed.merge(Catalogue.find(items,"caparison_velvet").stats,true)
	check(absf(Condition.load_kg(dressed)-Condition.load_kg(heavy)-6.5)<.01,"velvet load")
	for design in Heraldry.ARMS:
		for shape in ["kite","heater","targe"]:
			var face=PackedVector2Array()
			for point in Shield.outline(shape):
				face.append(point*.87)
			check(not Heraldry.clipped_charges(design,face,1.0).is_empty(),"glyph "+design+shape)
	stats.items=count

func daily(state) -> void:
	var day="2026-12-14"
	var start_coins=state.profile.coins
	for retry in range(3):
		state.profile.journey=Expedition.start("daily","light",321,day)
		if retry>0:
			state.award_journey("win%d"%retry,1)
			var run_state=state.profile.journey
			check(Expedition.decide(run_state,Expedition.offers(run_state)[0]),"pick")
			check(Expedition.decide(run_state,"ride"),"route")
		for life in range(3):
			var key = "loss%d-%d"%[retry,life]
			state.award_journey(key,-1)
			check(state.award_journey(key,-1).is_empty(),"duplicate session")
		state.load_profile()
		check(state.profile.journey.get("stage")=="ended","resume ended daily")
		check(state.profile.coins==start_coins+(30 if retry>0 else 0),"daily payout %d"%retry)
		check((state.profile.records131.get("paid_day","")==day)==(retry>0),"zero payout consumed day")
	stats.coins=state.profile.coins-start_coins

func endless(state) -> void:
	var profile=state.default_profile()
	profile.journey=Expedition.start("endless","stout",7654,"2026-12-14")
	var run_state=profile.journey
	var opponents={}
	var prev=""
	for n in range(1,101):
		var opponent=Expedition.encounter(state.items,run_state)
		check(opponent.number==n and opponent.boss==(n%5==0),"boss schedule")
		if n>30:
			var resume=Expedition.restore(JSON.parse_string(JSON.stringify(run_state)),state.items)
			check(not resume.is_empty(),"resume at %d"%n)
			if resume.is_empty(): break
			var replay=Expedition.encounter(state.items,resume)
			check(opponent.opponent==replay.opponent and opponent.equipment==replay.equipment,"rerolled on load")
			check(prev!=opponent.opponent,"consecutive repeat")
			opponents[opponent.opponent]=true
		prev=opponent.opponent
		Expedition.settle(profile,1)
		if run_state.stage=="pick":
			check(Expedition.decide(run_state,Expedition.offers(run_state)[0]),"endless pick")
		check(Expedition.decide(run_state,"ride"),"endless continue")
	check(opponents.size()>=12,"endless pool")
	stats.opponents=opponents.size()
	for key in ["wins","turn","silver","lives"]:
		var corrupt=run_state.duplicate(true)
		corrupt[key]+=0.5
		check(Expedition.restore(corrupt,state.items).is_empty(),"fractional "+key)
	for i in range(3): Expedition.settle(profile,-1)
	check(profile.records131.best==100 and run_state.payout==700,"cap")

func run() -> void:
	var folder=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder=arg.trim_prefix("--folder=")
	var state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	state.load_profile()
	var legacy=state.sanitize({"version":1,"owned":["mail_basic"],"equipped":{"armor":"mail_basic"},"settings":{}})
	check(legacy.equipped.get("caparison","")=="caparison_none" and "caparison_none" in legacy.owned,"legacy cloth")
	equipment(state.items)
	daily(state)
	endless(state)
	var report=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"stats":stats}))
	report.close()
	quit(0 if failures.is_empty() else 1)
