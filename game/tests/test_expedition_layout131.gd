extends SceneTree

# Font metrics / Control layout only. This deliberately skips character
# previews and cannot replace the isolated render test.
const Journey = preload("res://scripts/core/expedition131.gd")
const Page = preload("res://scripts/ui/expedition_ui131.gd")
var screen: Control
var failures = []
var pages = 0
var risks = 0

func _initialize() -> void:
	call_deferred("run")

func fight_journey() -> void:
	pass

func choose_journey(_key: String,_turn: int) -> void:
	pass

func _add_preview(_pos: Vector2,_scale: float,_stats: Dictionary) -> void:
	pass

func check_page() -> void:
	await process_frame
	await process_frame
	pages+=1
	for panel in screen.get_children():
		if not panel is Panel: continue
		var prior=[]
		for control in panel.get_children():
			if not (control is Label or control is Button): continue
			if control.text.contains("高风险"): risks+=1
			var rect=control.get_rect()
			if rect.size.y<=0 or rect.end.y>panel.size.y+1 or rect.end.x>panel.size.x+1:
				failures.append("bounds: "+control.text)
			for other in prior:
				if rect.intersects(other.get_rect()):
					failures.append(other.text+" / "+control.text)
			prior.append(control)
	for child in screen.get_children(): child.queue_free()
	await process_frame

func run() -> void:
	var folder=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): folder=arg.trim_prefix("--folder=")
	var state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or DisplayServer.get_name()!="headless":
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	screen=Control.new()
	screen.size=Vector2(1440,810)
	root.add_child(screen)
	for mode in Journey.MODES:
		state.profile=state.default_profile()
		if mode=="daily": state.profile.records131.paid_day="2026-12-12"
		for step in range(18 if mode=="endless" else 15):
			var route=Journey.start(mode,"light",step+71,"2026-12-12")
			route.wins=step
			Page.briefing(self,state,route)
			await check_page()
			if step==0: continue
			route.stage="road"
			Page.crossroads(self,state,route)
			await check_page()
			route.stage="pick"
			Page.rewards(self,route)
			await check_page()
	if risks==0: failures.append("missing wager")
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"pages":pages,"wagers":risks}))
	file.close()
	screen.queue_free()
	await process_frame
	quit(0 if failures.is_empty() else 1)
