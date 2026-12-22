extends "test_pace139.gd"
## Assemble the real review using the actual events of a campaign bout.
## Keep the two round selectors independent and exercise the old-data path.
var history157=[]
var tracks157=[]
var directory157=""
var observed157=[]
func record(m,pass_id:int,hits:Array)->void:
	for event in m.events:
		if event.type not in ["hit","unseat"]:continue
		var copy=event.duplicate(true)
		copy["pass"]=pass_id
		history157.append(copy)
	if not m.result.is_empty() and tracks157.is_empty():
		tracks157=m.result.pace155
	super.record(m,pass_id,hits)

func capture157(id:String)->void:
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(directory157+"/"+id+".png")!=OK:
		failures.append("capture "+id)

func run()->void:
	state=root.get_node("GameState")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):directory157=arg.trim_prefix("--folder=")
	if directory157=="" or DirAccess.dir_exists_absolute(directory157) or not state.save_path.contains("qa_") or OS.get_environment("GALUMU_MEMORY_BOUND")=="" or DisplayServer.get_name()=="headless":
		quit(2);return
	DirAccess.make_dir_recursive_absolute(directory157)
	root.size=Vector2i(1280,720)
	policy139="late"
	reference_line="light"
	var outcome=play(3,15,true)
	var review=preload("res://scripts/ui/contact_review120.gd").new()
	review.contacts=history157
	review.pace155=tracks157
	review.mode=outcome.mode
	root.add_child(review)
	await capture157("start")
	for side in 2:
		if review.choices[side].size()<2:
			failures.append("not enough passes")
			continue
		var picker=review.round_pickers[side]
		for i in review.choices[side].size():
			var other=review.timing157[1-side].text
			picker.select(i)
			picker.item_selected.emit(i)
			var entry=review.choices[side][i]
			var row=tracks157[side][int(entry["pass"])-1]
			var label=review.timing157[side]
			if not row.has("hit157") or not label.text.contains("%.2f"%row.hit157.time) or entry.zone!=row.hit157.zone:
				failures.append("stale contact")
			if review.timing157[1-side].text!=other:failures.append("other side changed")
			await capture157("side%d_%d"%[side,i])
			if label.get_line_count()>1 or review.actions[side].position.y+review.actions[side].size.y>label.position.y:
				failures.append("line overflow")
			if entry.get("attacker_lance_broken_before",false) and not review.equipment_labels[side].text.begins_with("残枪"):
				failures.append("broken carry")
			if side==1 and not row.hit157.intact and review.actions[side].text.contains("移盾"):
				failures.append("missing shield")
			observed157.append(label.text)
	review.toggle155.pressed.emit()
	await capture157("pace")
	if not review.pace_panel155.visible:failures.append("pace")
	review.toggle155.pressed.emit()
	review.pace155=[]
	review._refresh_card(0)
	if not review.timing157[0].text.is_empty():failures.append("legacy")
	review.queue_free()
	await process_frame
	FileAccess.open(directory157+"/report.json",FileAccess.WRITE).store_string(JSON.stringify({"labels":observed157,"failures":failures}))
	print("INITIATIVE157 ",observed157," ",failures)
	quit(0 if failures.is_empty() else 1)
