extends SceneTree
## Real purchases and file round trips, with a separate old-build fixture.
const C=preload("res://scripts/core/catalogue.gd")
const M=preload("res://scripts/core/joust_match.gd")
const Sound=preload("res://scripts/visual/sound_bank.gd")
var failures=[]
var state
var folder=""
var snapshot={}
func _initialize():
	call_deferred("run")
func check(ok:bool, label:String):
	if not ok:failures.append(label)
func point(dir:String):
	state.save_path=dir+"/qa_profile.json"
	state.backup_path=dir+"/qa_backup.json"
	state.load_profile()
func run():
	state=root.get_node("GameState")
	var args=OS.get_cmdline_user_args()
	var old=""
	for arg in args:
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--legacy="):old=arg.trim_prefix("--legacy=")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	point(folder)
	if args.has("--make-legacy"):
		state.profile.coins=1234
		state.profile.renown=42
		state.profile.campaign_cleared=[1,2,3,4]
		state.profile.settings.music_volume=.37
		check(state.purchase("eng_armor_0")=="已收入军械库","legacy item")
		check(state.equip("eng_armor_0"),"legacy equip")
		check(state.profile.equipped.horse=="horse_bay" and state.profile.equipped.helmet=="helm_nasal","old starter")
		check(state.save_profile(),"old write")
	else:
		var fresh=state.profile.duplicate(true)
		snapshot["start"]=fresh.equipped
		check(fresh.equipped.horse=="horse_donkey" and fresh.equipped.armor=="tunic_linen139" and fresh.equipped.helmet=="hat_straw139","starter")
		check("horse_bay" not in fresh.owned and "helm_nasal" not in fresh.owned and "mail_basic" not in fresh.owned,"no instant bypass")
		for old_id in ["mail_basic","helm_nasal"]:
			check(state.purchase(old_id)=="旧藏装备不出售" and not state.equip(old_id) and state.profile==fresh,"free shortcut "+old_id)
		check(state.purchase("horse_bay")=="银币不足" and state.profile.coins==fresh.coins,"payment refused")
		var reward=state.award_level("first",1,1)
		check(reward.first_clear and state.profile.coins==155,"first win")
		check(state.purchase("horse_bay")=="已收入军械库" and state.profile.coins==0,"buy first horse")
		check(state.equip("horse_bay"),"equip first horse")
		state.load_profile()
		check(state.profile.equipped.horse=="horse_bay" and "mail_basic" not in state.profile.owned,"first upgrade persisted")
		check(state.award_level("first",1,1).is_empty() and state.profile.coins==0,"no replay duplication")
		state.profile.coins=1000
		var ids={}
		var counts={}
		for item in state.items:
			check(not ids.has(item.id),"duplicate "+item.id)
			ids[item.id]=true
			if not item.get("common139",false):continue
			counts[item.slot]=counts.get(item.slot,0)+1
			var coins=int(state.profile.coins)
			if item.id not in state.profile.owned:
				check(state.purchase(item.id)=="已收入军械库","purchase "+item.id)
				check(state.profile.coins==coins-int(item.price),"cost "+item.id)
			check(state.equip(item.id),"equip "+item.id)
			state.load_profile()
			check(state.profile.equipped[item.slot]==item.id,"reload "+item.id)
			var stats=state.player_stats()
			if item.slot in ["armor","helmet"]:
				check(Sound.impact_material("head" if item.slot=="helmet" else "body",stats)=="padded","metallic cloth "+item.id)
			for k in item.stats:
				check(stats[k]==item.stats[k],"stat "+k)
			check(M.Condition.load_kg(stats)>0 and M.Condition.drain_rate(stats)>0,"finite load")
		check(counts=={"helmet":4,"armor":4,"horse":1},"common counts")
		snapshot["stock"]=counts
		if not old.is_empty():
			var source=old+"/qa_profile.json"
			var legacy=JSON.parse_string(FileAccess.get_file_as_string(source))
			check(legacy is Dictionary and not legacy.has("common_start139"),"read pre-change profile")
			if legacy is Dictionary:
				var copy=folder+"/roundtrip"
				DirAccess.make_dir_recursive_absolute(copy)
				check(DirAccess.copy_absolute(source,copy+"/qa_profile.json")==OK,"copy old")
				point(copy)
				for repeat in 3:
					var data=state.profile
					for k in ["equipped","coins","renown","campaign_cleared","appearance","settings","matches","wins"]:
						check(JSON.parse_string(JSON.stringify(data[k]))==legacy[k],"old "+k)
					for id in legacy.owned:check(data.owned.count(id)==1,"legacy owned "+id)
					for id in ["tunic_linen139","hat_straw139","horse_donkey"]:check(data.owned.count(id)==1,"new owned "+id)
					check(state.save_profile(),"save converted")
					state.load_profile()
				snapshot["legacy"]=state.profile.equipped
				snapshot["coins"]=state.profile.coins
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"snapshot":snapshot}))
	file.close()
	print("WARDROBE139 ",failures)
	quit(0 if failures.is_empty() else 1)
