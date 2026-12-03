extends SceneTree
## Isolated GPU UI flows. Real Main controls and save/load, with engine button
## signals; not OS clicks, full-course completion or a novice playtest.
const Queue122=preload("res://scripts/ui/build_queue.gd")
var folder=""
var state
var main
var failures: Array=[]
var captures: Array=[]
var actions: Array=[]
var evidence: Array=[]
var completed: Array=[]
var legacy: Dictionary={}
var checks=0

func _initialize() -> void:call_deferred("run")
func check(ok: bool, message: String) -> bool:
	checks+=1
	if not ok and message not in failures:failures.append(message)
	return ok

func integer_array_equal122(actual: Variant, expected: Array) -> bool:
	# JSON decodes numbers as float, whereas a new/sanitized profile uses int.
	# Compare numeric values without truncating fractions or accepting strings.
	if not actual is Array or actual.size()!=expected.size():return false
	for index in range(expected.size()):
		var value=actual[index]
		if not (value is int or value is float) or not is_finite(float(value)):return false
		if float(value)!=floor(float(value)) or float(value)!=float(expected[index]):return false
	return true

func find_button(node: Node, caption: String) -> Button:
	if node is Button and node.text==caption and node.is_visible_in_tree():return node
	for child in node.get_children():
		var found=find_button(child,caption)
		if found!=null:return found
	return null

func texts(node: Node, visible_only: bool=true) -> Array:
	var result: Array=[]
	if (not visible_only or not node is CanvasItem or node.is_visible_in_tree()) and (node is Label or node is Button):
		if not str(node.text).is_empty():result.append(str(node.text))
	for child in node.get_children():result.append_array(texts(child,visible_only))
	return result

func contains_text(node: Node, part: String) -> bool:
	for line in texts(node):
		if part in line:return true
	return false

func pending_jobs122(node: Node) -> int:
	var count=node.jobs.size() if node is Queue122 else 0
	for child in node.get_children():count+=pending_jobs122(child)
	return count

func panel_scroll122(comparison: bool) -> ScrollContainer:
	# Rebuilding a selected item queues old children for deletion; Godot can
	# rename their replacements temporarily. Find the active displayed content,
	# not a brittle child name that happened to exist on the first selection.
	for child in main.info_panel.get_children():
		if not child is ScrollContainer or child.is_queued_for_deletion():continue
		var is_comparison=false
		for line in texts(child,false):
			if line=="当前已装备" or str(line).begins_with("对比："):is_comparison=true
		if is_comparison==comparison:return child
	return null

func press(node: Node, caption: String) -> bool:
	var button=find_button(node,caption)
	if not check(button!=null,"Missing visible button: "+caption):return false
	if not check(not button.disabled,"Required button is disabled: "+caption):return false
	if button.toggle_mode:button.button_pressed=true
	actions.append({"button":caption,"page":str(main.page),"method":"engine Button.pressed signal, not OS input"})
	button.pressed.emit()
	return true

func until122(condition: Callable, description: String, limit: float=12.0) -> bool:
	var deadline=Time.get_ticks_msec()+int(limit*1000)
	while Time.get_ticks_msec()<deadline:
		await process_frame
		if condition.call():return true
	return check(false,"Timed out waiting for "+description)

func capture122(name_value: String, node: Node) -> void:
	if not check(captures.size()<10,"UI screenshot budget exceeded"):return
	await process_frame
	await RenderingServer.frame_post_draw
	var picture=root.get_texture().get_image()
	var colors={}
	for y in range(9):
		for x in range(16):
			var px=mini(picture.get_width()-1,32+int(float(x)*picture.get_width()/16.0))
			var py=mini(picture.get_height()-1,24+int(float(y)*picture.get_height()/9.0))
			colors[picture.get_pixel(px,py).to_rgba32()]=true
	check(colors.size()>12,"Framebuffer appears blank or incomplete: "+name_value)
	check(picture.save_png(folder+"/"+name_value+".png")==OK,"Screenshot could not be saved: "+name_value)
	captures.append(name_value+".png")
	evidence.append({"image":name_value+".png","page":main.page,"active_widget_text":texts(node),"sampled_colors":colors.size(),"text_limit":"Text of active widgets includes scroll content; screenshot determines which lines are inside the current clip."})
	picture=null

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--folder="):folder=argument.trim_prefix("--folder=")
	state=root.get_node_or_null("GameState")
	if state==null or folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or DisplayServer.get_name()=="headless":
		quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	state.save_path=folder+"/qa_legacy_profile.json"
	state.backup_path=folder+"/qa_legacy_backup.json"
	legacy=state.default_profile()
	legacy.coins=1234;legacy.renown=12;legacy.campaign_cleared=[1,2,3]
	legacy.settings.guided_practice_v087=true
	legacy.settings.erase("guided_combat_v122")
	legacy.settings.sound=false;legacy.settings.mouse_only=true;legacy.settings.detailed_combat=false
	for item in state.items:
		if item.slot=="crest" and item.id not in legacy.owned:
			legacy.owned.append(item.id);legacy.equipped.crest=item.id;break
	# An actual legacy-format file is loaded through production sanitization.
	var output=FileAccess.open(state.save_path,FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify(legacy));output.close()
	state.load_profile()
	if not check(state.profile.settings.guided_practice_v087 and not state.profile.settings.guided_combat_v122,"Legacy file did not preserve completion while requiring the revised combat lesson"):
		await finish122();return
	root.size=Vector2i(1280,720)
	AudioServer.set_bus_mute(0,true)
	# Main references GameState; load only after the autoload is available.
	var scene=load("res://scenes/main.tscn")
	if not check(scene!=null,"Main scene could not load"):await finish122();return
	main=scene.instantiate()
	if not check(is_instance_valid(main),"Main scene could not instantiate"):await finish122();return
	root.add_child(main);current_scene=main
	main.set_process(false)
	await exercise122()
	await finish122()

func exercise122() -> void:
	if not await until122(func():return main.page=="home" and find_button(main.screen,"军械库")!=null,"home controls"):return
	check(contains_text(main.screen,"补练实击与格挡"),"Legacy home page does not advertise the missing combat refresher")
	await capture122("01_legacy_home",main.screen);completed.append("home")
	if not press(main.screen,"军械库"):return
	if not await until122(func():return is_instance_valid(main.info_panel) and main.info_panel.get_meta("details_ready",false),"initial armory details"):return
	if not await armory122("armor","胸甲","02_armor_compare"):return
	if not press(main.info_panel,"详细数值与史料"):return
	if not await until122(func():return contains_text(main.info_panel,"防护值用于同类比较") and contains_text(main.info_panel,"考据：") and panel_scroll122(false)!=null and pending_jobs122(panel_scroll122(false))==0,"armor provenance and balance copy"):return
	check(panel_scroll122(true)!=null and not panel_scroll122(true).visible and panel_scroll122(false).visible,"Details tab did not replace the comparison view")
	check(contains_text(main.info_panel,"腿甲花纹只作装饰，不增加防护值。"),"Armor details omit the decorative-only leg protection rule")
	await capture122("03_armor_details_top",main.info_panel)
	panel_scroll122(false).scroll_vertical=10000
	await capture122("04_armor_details_bottom",main.info_panel)
	completed.append("armor")
	if not await armory122("shield","盾牌","05_shield_compare"):return
	check(contains_text(main.screen,"盾纹随盾牌固定"),"Shield UI still suggests the family crest changes its shield face")
	completed.append("shield")
	if not await armory122("horse","坐骑","06_horse_compare"):return
	check(contains_text(main.info_panel,"速度") or contains_text(main.info_panel,"稳定"),"Horse comparison has no visible tradeoff description")
	completed.append("horse")
	if not press(main.screen,"返回营地"):return
	if not press(main.screen,"练习场"):return
	if not await until122(func():return find_button(main.screen,"补练实击与格挡")!=null,"legacy practice choices"):return
	check(find_button(main.screen,"从头重练八项")!=null,"Legacy player cannot choose the complete eight-step course")
	check(contains_text(main.screen,"旧练习记录已保留"),"Practice setup does not explain retained legacy progress")
	await capture122("07_legacy_practice_choices",main.screen)
	if not press(main.screen,"补练实击与格挡"):return
	if not await battle_ready122():return
	check(main.active_guide.first_step==5 and main.active_guide.step==5,"Refresher did not start with the three contact/combat lessons")
	check(contains_text(main.battle.hud,"专项 1/3"),"Actual refresher HUD does not show three-step progress")
	check(not contains_text(main.battle.hud,"练习 6/8"),"Legacy refresher still presents itself as step six of eight")
	await capture122("08_refresher_first_step",main.battle.hud)
	completed.append("refresher")
	if not await leave_battle122():return
	if not press(main.screen,"练习场"):return
	if not press(main.screen,"从头重练八项"):return
	if not await battle_ready122():return
	check(main.active_guide.first_step==0 and main.active_guide.step==0,"Full-course button reused the partial refresher")
	check(contains_text(main.battle.hud,"练习 1/8"),"Actual full-course HUD does not begin at one of eight")
	await capture122("09_full_course_first_step",main.battle.hud)
	completed.append("full")
	await leave_battle122()

func armory122(slot: String, caption: String, shot: String) -> bool:
	if not press(main.screen,caption):return false
	if not await until122(func():return main.selected_slot==slot and not main.armory_cards.is_empty(),"armory slot "+slot):return false
	var chosen:Dictionary={}
	for item in state.items:
		if item.slot==slot and not bool(item.get("legacy",false)) and main.armory_cards.has(item.id):chosen=item;break
	if not check(not chosen.is_empty(),"No actual catalogue card available for "+slot):return false
	var card:Button=main.armory_cards[chosen.id]
	main.armory_scroll.ensure_control_visible(card)
	await process_frame
	if not check(card.is_visible_in_tree() and not card.disabled,"Chosen armory card is not interactive"):return false
	card.button_pressed=true
	actions.append({"card":chosen.id,"method":"engine card.pressed signal"})
	card.pressed.emit()
	if not await until122(func():return contains_text(main.info_panel,str(chosen.name)) and (contains_text(main.info_panel,"对比：") or contains_text(main.info_panel,"当前已装备")) and panel_scroll122(true)!=null and pending_jobs122(panel_scroll122(true))==0,"selected item comparison"):return false
	check(main.selected_item.id==chosen.id,"Card activated a different catalogue item")
	check(panel_scroll122(true).visible and panel_scroll122(false)!=null and not panel_scroll122(false).visible,"Item details did not default to the readable tradeoff view")
	await capture122(shot,main.info_panel)
	return true

func battle_ready122() -> bool:
	if not check(is_instance_valid(main.battle),"Practice button did not create a Battle"):return false
	var battle=main.battle
	if root.focus_exited.is_connected(battle._on_focus_lost):root.focus_exited.disconnect(battle._on_focus_lost)
	if not await until122(func():return is_instance_valid(battle) and battle.presentation_ready,"practice presentation",20.0):return false
	await process_frame
	return true

func leave_battle122() -> bool:
	var battle=main.battle
	battle._toggle_pause()
	await process_frame
	if not press(battle.pause_panel,"返回营地"):return false
	return await until122(func():return main.page=="home" and not is_instance_valid(main.battle),"practice return to camp")

func finish122() -> void:
	check(completed==["home","armor","shield","horse","refresher","full"],"Required UI flow did not finish")
	check(captures.size()==9,"Required UI evidence frames are incomplete")
	if is_instance_valid(main):main._close_battle()
	check(state.profile.settings.guided_practice_v087 and not state.profile.settings.guided_combat_v122,"Merely entering a lesson granted or erased completion")
	check(state.profile.owned==legacy.owned and state.profile.equipped==legacy.equipped and state.profile.coins==legacy.coins and state.profile.campaign_cleared==legacy.campaign_cleared,"Browsing/refresher entry changed old inventory, money or campaign progress")
	check(state.save_profile(),"Could not save the isolated legacy profile after UI navigation")
	var saved=state._read_save(state.save_path)
	check(not saved.is_empty() and bool(saved.get("settings",{}).get("guided_practice_v087",false)) and not bool(saved.get("settings",{}).get("guided_combat_v122",false)),"Saved completion flags disagree with the uncompleted refresher")
	var raw_campaign=saved.get("campaign_cleared",[])
	var campaign_types: Array=[]
	if raw_campaign is Array:
		for value in raw_campaign:campaign_types.append(type_string(typeof(value)))
	var persistence={"owned_equal":saved.get("owned",[])==legacy.owned,
		"equipped_equal":saved.get("equipped",{})==legacy.equipped,
		"raw_campaign_variant_equal":raw_campaign==legacy.campaign_cleared,
		"campaign_values_equal":integer_array_equal122(raw_campaign,legacy.campaign_cleared),
		"campaign_json_types":campaign_types,"saved_campaign":raw_campaign,"expected_campaign":legacy.campaign_cleared}
	check(persistence.owned_equal,"Saved old collection changed")
	check(persistence.equipped_equal,"Saved old equipment selection changed")
	check(persistence.campaign_values_equal,"Saved old campaign numbers changed")
	# Also traverse the actual player load/sanitize path, rather than letting
	# the comparison helper alone decide whether progress survived.
	state.load_profile()
	check(state.profile.owned==legacy.owned and state.profile.equipped==legacy.equipped and state.profile.campaign_cleared==legacy.campaign_cleared and state.profile.coins==legacy.coins,"Production reload changed old collection, equipment, campaign or money")
	check(state.profile.settings.guided_practice_v087 and not state.profile.settings.guided_combat_v122,"Production reload changed tutorial completion markers")
	if is_instance_valid(main):
		main.set_meta("qa_shutdown_started",true)
		if main.sounds:main.sounds.set_enabled(false);main.sounds.stop_all()
		for frame in range(12):await process_frame
		main.queue_free()
		await process_frame;await process_frame
	var output=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	if output==null:quit(2);return
	output.store_string(JSON.stringify({"passed":failures.is_empty(),"checks":checks,"failures":failures,"completed":completed,"images":captures,"actions":actions,"ui":evidence,
		"saved_flags":saved.get("settings",{}),"persistence":persistence,"qa_save":state.save_path,
		"scope":"Actual Main/Battle rendered on isolated GPU, engine UI button signals and production legacy save/load. Nine bounded stills: armor comparison/provenance, shield and horse tradeoffs, old-course choices, three-step refresher and optional full-eight start. No purchases, rewards, contacts or completion are fabricated; no OS input, human readability, full tutorial or motion-quality claim."},"\t"))
	output.close()
	print("UI122 failures=",failures)
	quit(0 if failures.is_empty() else 1)
