extends SceneTree
const Kits=preload("res://scripts/core/outfit143.gd")
var failures: Array=[]
var cases=0

func _initialize():
	call_deferred("run")

func check(ok:bool, label:String):
	cases+=1
	if not ok:failures.append(label)

func run():
	var state=root.get_node("GameState")
	var folder=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/starter.json"
	state.backup_path=folder+"/starter-backup.json"
	state.profile=state.default_profile()
	state.save_profile()
	var initial=state.profile.duplicate(true)
	check(Kits.quote(state.items,state.profile,"anything").is_empty(),"unknown route")
	check(not state.order_outfit143("padded",155).is_empty() and state.profile==initial,"insufficient funds")
	state.award_level("first143",1,1)
	var earned=state.profile.duplicate(true)
	check(earned.coins==155,"first purse")
	check(Kits.starter_option(state.items,initial)=="","no unpayable suggestion")
	check(Kits.starter_option(state.items,earned)=="padded","first set")
	var partial_kit=earned.duplicate(true)
	partial_kit.owned.append("hat_cone139")
	partial_kit.coins-=20
	check(Kits.starter_option(state.items,partial_kit)=="light","complete owned hat")
	check(Kits.quote(state.items,partial_kit,"light").price==40,"only missing wool")
	for key in ["ride","padded","light","leather"]:
		var offer=Kits.quote(state.items,state.profile,key)
		check(not offer.is_empty() and not offer.same,"offer "+key)
		check(offer.price=={"ride":155,"padded":155,"light":60,"leather":110}[key],"price "+key)
		check(not state.order_outfit143(key,0).is_empty() and state.profile==earned,"forged quote "+key)
	var saved_path=state.save_path
	state.save_path=folder+"/no_parent/cannot_create.json"
	check(not state.order_outfit143("padded",155).is_empty(),"write failure detected")
	check(state.profile==earned and not state.profile_save_pending,"restore all fields")
	state.save_path=saved_path
	state.load_profile()
	check(state.profile.coins==155 and "hat_coif139" not in state.profile.owned,"rollback persisted")
	state.profile_save_pending=true
	check(not state.order_outfit143("ride",155).is_empty(),"pending save guard")
	state.profile_save_pending=false
	check(state.purchase("hat_coif139")=="已收入军械库","single purchase")
	var partial=Kits.quote(state.items,state.profile,"padded")
	check(partial.price==90 and partial.missing==["tunic_quilt139"],"partial credit")
	check(not state.order_outfit143("padded",155).is_empty(),"stale quote")
	check(state.order_outfit143("padded",90)=="","purchase all")
	check(not state.order_outfit143("padded",90).is_empty(),"duplicate blocked")
	state.load_profile()
	check(state.profile.coins==0 and state.profile.equipped.armor=="tunic_quilt139" and state.profile.equipped.helmet=="hat_coif139","persisted two slots")
	check(state.profile.equipped.horse=="horse_donkey" and state.profile.owned.count("hat_coif139")==1,"preserve other slots")
	check(state.equip("hat_straw139"),"change hat")
	check(state.order_outfit143("padded",0)=="" and state.profile.coins==0,"free re-equip")
	check(state.save_slot(2),"slot")
	state.profile=state.default_profile()
	check(state.load_slot(2) and state.profile.coins==0 and state.profile.equipped.helmet=="hat_coif139","slot roundtrip")
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"cases":cases,"failures":failures}))
	print("ORDER143 ",cases," ",failures)
	quit(0 if failures.is_empty() else 1)
