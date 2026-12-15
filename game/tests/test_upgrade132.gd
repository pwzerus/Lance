extends SceneTree
## Run this external driver with the old PCK first, then with the new one.
## Both processes write only to a new directory under the QA evidence root.
const OWNED=["eng_lance_long_0","de_lance_long_0","fr_lance_long_0","fr_shield_1","it_shield_1"]
const CREDIT=2*87+133
var state
var folder=""
var source=""
var failures=[]
var checked=0

func _initialize()->void:
	call_deferred("run")

func check(ok:bool,what:String)->void:
	checked+=1
	if not ok:failures.append(what)

func legacy()->void:
	state.profile=state.default_profile()
	state.profile.coins=10000
	state.profile.renown=110
	state.profile.campaign_cleared=range(1,25)
	state.profile.settings.free_difficulty=2
	state.profile.settings.mouse_only=true
	state.profile.appearance.beard=2
	state.profile.appearance.skin=3
	check(not state.profile.has("finishes131"),"requires a pre-expedition save writer")
	for item in OWNED:
		state.purchase(item)
		check(item in state.profile.owned and state.equip(item),"old purchase "+item)
		if item==OWNED[0]:
			check(state.save_slot(1),"old first slot")
		if item==OWNED[2]:
			check(state.save_slot(2),"old second slot")
	check(state.profile.coins==9245,"old price")
	check(state.save_slot(3) and state.save_slot(3),"old third slot and backup")
	check(state.save_profile() and state.save_profile(),"old automatic and backup")

func check_latest(context:String)->void:
	var p=state.profile
	check(p.coins==9245+CREDIT,context+" credit")
	check(p.get("finishes131",false)==true and p.get("journey",null)=={},context+" migration marker")
	check(p.equipped.shield=="it_shield_1" and p.equipped.lance=="fr_lance_long_0",context+" selected finishes")
	check(p.appearance.beard==2 and p.appearance.skin==3,context+" face")
	check(p.settings.free_difficulty==2 and p.settings.mouse_only,context+" controls")
	check(state.campaign_frontier()==25 and p.renown==110,context+" frontier")
	for item in OWNED:check(p.owned.count(item)==1,context+" "+item)

func spoil_copy(path:String)->bool:
	if path.get_base_dir()!=folder or not path.get_file().begins_with("qa_"):return false
	var file=FileAccess.open(path,FileAccess.WRITE)
	if file==null:return false
	file.store_string("{")
	file.close()
	return true

func upgrade()->void:
	for target in [state.save_path,state.backup_path,state.slot_path(1),state.slot_path(2),state.slot_path(3),state.slot_path(3)+".backup"]:
		var from=source.path_join(target.get_file())
		if not FileAccess.file_exists(from) or DirAccess.copy_absolute(from,target)!=OK:
			check(false,"missing old copy "+target.get_file())
			return
	state.load_profile()
	check_latest("automatic")
	for i in range(3):
		check(state.save_profile(),"save after upgrade")
		state.load_profile()
		check_latest("repeat "+str(i))
	for slot in [1,2,3,3]:
		check(state.load_slot(slot),"read original slot "+str(slot))
		check(state.profile.coins==[9875,9625+174,9245+CREDIT][slot-1],"per-slot credit "+str(slot))
		if slot==3:check_latest("last slot")
	check(spoil_copy(state.save_path),"prepare damaged copy")
	state.load_profile()
	check(not state.load_notice.is_empty() and not state.recovery_required,"valid auto backup")
	check_latest("auto backup")
	check(spoil_copy(state.backup_path) and spoil_copy(state.slot_path(3)),"prepare manual recovery")
	state.load_profile()
	check(state.recovery_required and state.read_slot(3).get("recovered",false),"find slot backup")
	check(state.load_slot(3) and not state.recovery_required,"manual recovery")
	check(state.recovery_archives.size()==2,"preserve damaged copies")
	check_latest("manual backup")
	state.load_profile()
	check_latest("after recovery")
	var prior=state.profile.coins
	state.purchase("it_lance_long_0")
	check(state.profile.coins==prior-38,"finish cost after migration")
	check(state.journey_action("light",-1,"endless"),"expedition after migration")
	var run_state=state.profile.journey.duplicate(true)
	check(state.save_slot(1) and state.load_slot(1),"new manual slot round trip")
	check(run_state==state.profile.journey and state.profile.coins==prior-38,"expedition continuity")

func run()->void:
	var args=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=").replace("\\","/").simplify_path()
		if arg.begins_with("--legacy-from="):source=arg.trim_prefix("--legacy-from=").replace("\\","/").simplify_path()
	state=root.get_node("GameState")
	if not args.has("--test-profile") or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():
		quit(2)
		return
	if not folder.is_absolute_path() or not folder.get_file().begins_with("core132-") or DirAccess.dir_exists_absolute(folder):
		quit(2)
		return
	if not source.is_empty() and (source.get_base_dir()!=folder.get_base_dir() or not source.get_file().begins_with("core132-legacy")):
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(folder)!=OK:
		quit(2)
		return
	state.save_path=folder+"/qa_profile.json"
	state.backup_path=folder+"/qa_backup.json"
	if source.is_empty():legacy()
	else:upgrade()
	var report=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	report.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"checks":checked,
		"build":ProjectSettings.get_setting("application/config/version"),"coins":state.profile.coins}))
	report.close()
	quit(0 if failures.is_empty() else 1)
