extends "test_rival_scene160.gd"
## UI-162 tour of every page in one language, rendered on an isolated desktop.
## Text checks are measured; readability still needs a person to look.
const Lingo = preload("res://scripts/core/lingo162.gd")
const OutfitUI = preload("res://scripts/ui/outfitter143.gd")
var english = false
var only = ""
var overlaps: Array = []
var spills: Array = []
var texts: Dictionary = {}

func nodes(node: Node, kind: String) -> Array:
	return node.find_children("*",kind,true,false).filter(func(n):return n.is_visible_in_tree())

func audit_page(tag: String) -> void:
	var area = main.screen if not (main.page=="battle" and is_instance_valid(main.battle) and not main.result_visible) else main.battle.hud
	var labels = nodes(area,"Label")
	for label in labels:
		if label.text.is_empty(): continue
		texts[label.text] = Lingo.say(label.text)
		var font = label.get_theme_font("font")
		var longest = 0.0
		if label.autowrap_mode==TextServer.AUTOWRAP_OFF and not label.clip_text and label.text_overrun_behavior==TextServer.OVERRUN_NO_TRIMMING:
			longest = font.get_multiline_string_size(Lingo.say(label.text),HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
		var host = label.get_parent()
		if host is Panel and host.size.x>60:
			var box = Rect2(label.position,Vector2(maxf(longest,1.0),label.size.y))
			if box.end.x>host.size.x-4 or box.end.y>host.size.y+3: spills.append([tag,label.text.left(40),str(box),str(host.size)])
		elif longest>0 and label.get_global_rect().position.x+longest>1440: spills.append([tag,label.text.left(40),"screen"])
	for button in nodes(area,"Button"):
		if button.text.is_empty(): continue
		texts[button.text] = Lingo.say(button.text)
		var style = button.get_theme_stylebox("normal")
		var wide = button.get_theme_font("font").get_string_size(Lingo.say(button.text),HORIZONTAL_ALIGNMENT_LEFT,-1,button.get_theme_font_size("font_size")).x
		if wide>button.size.x-style.get_margin(SIDE_LEFT)-style.get_margin(SIDE_RIGHT)+4: spills.append([tag,"button "+button.text,wide,button.size.x])
	for i in range(labels.size()):
		for j in range(i+1,labels.size()):
			var a = labels[i]
			var b = labels[j]
			if a.text.strip_edges().is_empty() or b.text.strip_edges().is_empty() or a.get_parent()!=b.get_parent(): continue
			var shared = a.get_global_rect().intersection(b.get_global_rect())
			if shared.size.x>4 and shared.size.y>7: overlaps.append([tag,a.text.left(30),b.text.left(30),str(shared.size)])

func look(tag: String, wait: float = .45) -> void:
	if only!="" and not tag.begins_with(only): return
	await create_timer(wait).timeout
	audit_page(tag)
	await capture(tag)

func ready_to_charge() -> void:
	var began = Time.get_ticks_msec()
	while Time.get_ticks_msec()-began<15000:
		await process_frame
		if is_instance_valid(main.battle) and main.battle.presentation_ready and main.battle.match_model.phase=="charge": return
	check(false,"charge never began")

func run():
	state = root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder = arg.trim_prefix("--folder=")
		if arg=="--english": english = true
		if arg.begins_with("--only="): only = arg.trim_prefix("--only=")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()=="headless": quit(2); return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path = folder+"/qa_profile.json"
	state.backup_path = folder+"/qa_backup.json"
	state.load_profile()
	state.profile.settings.combat_brief_v044 = true
	state.profile.settings.language = "en" if english else "zh"
	state.profile.coins = 900
	state.profile.renown = 60
	for id in ["eng_armor_2","fr_lance_long_2"]: state.profile.owned.append(id)
	for n in range(1,22): state.profile.campaign_cleared.append(n)
	Lingo.auditing = true
	AudioServer.set_bus_mute(0,true)
	root.size = Vector2i(1440,810)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await create_timer(.8).timeout
	check(Lingo.english==english,"language did not follow the profile")
	await look("home")
	main.show_levels(); await look("levels")
	main.show_match_setup(); await look("setup")
	main._begin_match("arena")
	state.profile.settings.combat_brief_v044 = false
	main._close_battle(); main.show_match_setup(); main._begin_match("arena"); await look("brief")
	state.profile.settings.combat_brief_v044 = true
	main.show_practice_setup(); await look("practice")
	main.show_saves(); await look("saves")
	main.show_help(false); await look("help")
	main.show_help(true); await look("credits")
	main.show_history(); await look("history")
	main.show_settings(); await look("settings")
	main.show_sound_settings(); await look("sound")
	main.show_character(); await look("character")
	main.show_rivals160(4); await look("rivals")
	main.show_journey(); await look("quest")
	main.show_outfit143("padded"); await look("fitting")
	for slot in ["armor","helmet","shield","lance","horse","crest","caparison"]:
		main.selected_slot = slot
		main.selected_item = {}
		main.show_armory()
		await look("armory_"+slot,.6)
	main.choose_journey("light",-1); await look("quest_ready")
	main.show_home()
	main.current_level = {}
	main._start_match("arena")
	await ready_to_charge()
	await create_timer(1.0).timeout
	await look("battle",.1)
	main.battle._toggle_pause(); await look("pause",.3)
	main.battle._toggle_pause()
	main._on_match_finished({"winner":0,"player_score":5,"enemy_score":2,"passes":3,"reason":"score","player_hp":90,"enemy_hp":60})
	main.battle.is_finished = true
	# Declared early, so close the two-lane view a real finish leaves behind.
	main.battle.set_process(false)
	main.battle.charge_split.picture.get_parent().visible = false
	await look("result",.6)
	# Switching must keep the profile and repaint the page at once.
	main._close_battle(); main.show_home()
	var before = JSON.stringify(state.profile.owned)+str(state.profile.coins)
	main.toggle_language162()
	await process_frame
	check(Lingo.english!=english and before==JSON.stringify(state.profile.owned)+str(state.profile.coins),"switch changed progress")
	main.toggle_language162()
	await process_frame
	check(Lingo.english==english,"switch back")
	var han: Array = []
	if english:
		for key in texts:
			if Lingo._has_han(texts[key].replace("中文","")): han.append([key,texts[key]])
		check(han.size()==0,"untranslated text %d" % han.size())
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"overlaps":overlaps,"spills":spills,"han":han,"glued":Lingo.audit,"texts":texts},"\t"))
	print("TOUR162 passed=",failures.is_empty()," ",failures," overlaps=",overlaps.size()," spills=",spills.size()," glued=",Lingo.audit.size())
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
