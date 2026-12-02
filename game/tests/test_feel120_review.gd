extends SceneTree
## Read-only replay of typed ACTUAL contact records from the natural probe.
## This checks UI layout, not the physics or historical truth of a replay.
const Review=preload("res://scripts/ui/contact_review120.gd")
var failures=[]
func _initialize()->void:call_deferred("run")
func check(value:bool,message:String)->void:
	if not value and message not in failures:failures.append(message)
func run()->void:
	var folder="";var inputs=[];var examples={};var source_rows=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--input="):inputs.append(arg.trim_prefix("--input="))
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or inputs.is_empty() or DisplayServer.get_name()=="headless" or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024" or not "qa_" in root.get_node("GameState").save_path:quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	root.content_scale_size=Vector2i(1440,810)
	for path in inputs:
		var file=FileAccess.open(path,FileAccess.READ)
		if file==null:check(false,"Missing typed contact evidence");continue
		var source=file.get_var(false)
		if not source is Dictionary or not source.get("complete",false):check(false,"Incomplete contact evidence");continue
		for row in source.rows:
			var contacts=row.get("hits",[]).duplicate(true)
			for event in contacts:
				event["pass"]=event.get("pass_id",1)
				# Natural mirrored probes can control actor 1. The production
				# modal always calls actor 0 "you"; normalize ownership only,
				# retaining all physical geometry, damage and break records.
				if int(row.side)==1:
					for role in ["attacker","defender"]:
						if int(event.get(role,-1)) in [0,1]:event[role]=1-int(event[role])
			var record={"contacts":contacts,"mode":source.get("mode","arena"),"source":path,"side":row.side,"seed":row.seed,"difficulty":row.difficulty}
			for event in contacts:
				if event.get("type","")=="hit":
					var category=str(event.zone)+("_glance" if event.get("glanced",false) else "_solid")
					if not examples.has(category):examples[category]=record
					if event.get("shield_broke",false) and not examples.has("shield_broken"):examples.shield_broken=record
					if event.get("broke",false) and not examples.has("lance_broken"):examples.lance_broken=record
				elif event.get("type","")=="unseat" and float(event.get("defender_hp_after",0))>=60 and not examples.has("healthy_fall"):examples.healthy_fall=record
	check(not examples.is_empty(),"No actual contacts to render")
	var captures=[]
	for compact in [false,true]:
		root.size=Vector2i(960,540) if compact else Vector2i(1280,720)
		for category in examples:
			var record:Dictionary=examples[category]
			var modal=Review.new();modal.contacts=record.contacts;modal.mode=record.mode;root.add_child(modal)
			# Select a record with the named outcome instead of always showing
			# the last contact, which can conceal a prior graze or broken lance.
			for side in range(2):
				for i in range(modal.choices[side].size()):
					var hit:Dictionary=modal.choices[side][i]
					var match_category=str(hit.zone)+("_glance" if hit.get("glanced",false) else "_solid")
					if match_category==category or (category=="lance_broken" and hit.get("broke",false)) or (category=="shield_broken" and hit.get("shield_broke",false)):
						modal.selected[side]=i;modal._refresh_card(side)
						for picker in modal.round_pickers:
							if picker.get_parent()==modal.cards[side]:
								picker.select(i)
								check(picker.get_item_text(picker.selected).ends_with(modal.Cues.contact_name(hit)),"Selected heading differs from displayed contact")
			for frame in range(5):await process_frame
			for label in modal.explanations:check(label.position.y+label.get_minimum_size().y<225,"Explanation collides with advice: "+category)
			for label in modal.actions:check(label.position.y+label.get_minimum_size().y<355,"Advice collides with weapon outcome: "+category)
			for child in modal.get_children():
				if child is Label and child.position.y==612:check(child.position.y+child.get_minimum_size().y<700,"Fall explanation collides with footer actions")
			await RenderingServer.frame_post_draw
			var name=category+("_compact" if compact else "_normal")
			root.get_texture().get_image().save_png(folder+"/"+name+".png")
			captures.append({"image":name+".png","source":record.source,"seed":record.seed,"side":record.side,"difficulty":record.difficulty,"display_actor_zero":"controlled rider (side 1 input records remapped)"})
			modal.queue_free();await process_frame;await process_frame
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"categories":examples.keys(),"captures":captures,"scope":"Actual natural-probe records replayed read-only on isolated GPU at two window sizes. UI callback/layout only; no OS input or human acceptance."},"\t"))
	quit(0 if failures.is_empty() else 1)
