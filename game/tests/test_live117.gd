extends "test_games115.gd"
## Real Main matches with a deterministic, declared equipment/level matrix.
## The QA inventory is synthetic; this does not prove campaign affordability.
var loadout117={}
var level117=0

func play(index:int) -> void:
	var state=root.get_node("GameState")
	var horses=[]
	for item in state.items:
		if item.slot=="horse":horses.append(str(item.id))
	var tier=[0,3,5][(index/horses.size())%3]
	var region=["eng","fr","de","it"][index%4]
	loadout117={"horse":horses[index%horses.size()],"armor":region+"_armor_"+str(tier),
		"helmet":region+"_helmet_"+str(tier),"shield":region+"_shield_"+str(tier),
		"lance":region+"_lance_long_"+str(tier),"caparison":"caparison_wool"}
	for id in loadout117.values():
		if Catalogue.find(state.items,id).is_empty():
			failures.append("Unknown matrix equipment: "+id);return
		if id not in state.profile.owned:state.profile.owned.append(id)
	state.profile.equipped.merge(loadout117,true)
	gear_renown=60
	level117=[1,28,68][(index/horses.size())%3]+index%horses.size()
	main.current_level=load("res://scripts/core/campaign.gd").level(state.items,level117)
	await super.play(index)

func configure_game(index:int,battle) -> void:
	battle.match_model.rng.seed=117000+index
	battle.ai_rng.seed=117431+index

func inspect_game(index:int,battle,row:Dictionary) -> void:
	super.inspect_game(index,battle,row)
	row.equipment=loadout117.duplicate(true)
	row.campaign_level=level117
	row.seed=117000+index
	row.opponent_equipment=battle.level.get("equipment",{}).duplicate(true)

func run() -> void:
	await super.run()
	var path=folder+"/report.json"
	if not FileAccess.file_exists(path):return
	var report=JSON.parse_string(FileAccess.get_file_as_string(path))
	report.scope="Actual Main/Battle, ten horse IDs across three equipment tiers/four regions; deterministic RNG and real level AI. QA-owned equipment is a counterfactual matrix, not earned progression. Battle autoplay always spurs and aims at the head. Isolated GPU, Master muted, no OS input or human acceptance. Inherited fall/terminal gates unchanged; PNG capture intervals excluded from frame durations."
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
