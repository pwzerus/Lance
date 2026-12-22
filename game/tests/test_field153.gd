extends SceneTree
## Low-memory feedback and attribution gate. Does not validate pixels.
const Review=preload("res://scripts/ui/contact_review120.gd")
const Status=preload("res://scripts/ui/combat_status098.gd")
const Drill=preload("res://scripts/core/shield_support153.gd")
var failures=[]

func _initialize():call_deferred("run")

func run():
	if OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not root.get_node("GameState").save_path.contains("qa_"):
		quit(2)
		return
	for path in ["res://scripts/main.gd","res://scripts/battle.gd","res://tests/test_play153.gd","res://tests/test_brace153.gd","res://tests/test_seat153.gd"]:
		var script=load(path)
		if script==null or not script.can_instantiate():failures.append(path)
	var shape=PackedVector2Array([Vector2(0,0),Vector2(40,0),Vector2(40,40),Vector2(0,40),Vector2(0,0)])
	for direction in [Vector2.LEFT,Vector2.RIGHT]:
		var x=40 if direction.x<0 else 0
		if absf(Review.ContactDiagram.project_line154(Vector2(x,20),direction,shape)-40)>.01:failures.append("projection")
		if Review.ContactDiagram.project_line154(Vector2(x,20),-direction,shape)>.01:failures.append("outward")
	var hit={"type":"hit","zone":"shield","attacker":1,"defender":0,"pass":1,"damage":3.0,"points":1,"shield_before":400.0,"shield_after":299.0,"shield_region":"center","shield_broke":false,"rear_load153":1.0,"unseated":false,"broke":true}
	var fall={"type":"unseat","zone":"shield","attacker":1,"defender":0,"pass":1,"ko_reason":"impact","unseated":true}
	for variant in ["late","held","slip","next","other","empty"]:
		var events=[hit.duplicate(),fall.duplicate()]
		if variant=="held":events.pop_back()
		if variant=="slip":events[1].ko_reason="seat"
		if variant=="next":events[1]["pass"]=2
		if variant=="other":events[1].zone="head"
		if variant=="empty":events.clear()
		var original=events.duplicate(true)
		var strike=Status.history_hit139(events,1,1)
		var credited=bool(strike.get("unseated",false))
		if credited!=(variant=="late"):failures.append("attribution "+variant)
		var review=Review.new()
		review.defence_line153=0
		review.contacts=events
		root.add_child(review)
		await process_frame
		if review.explanations.size()!=2 or review.explanations[1].text.contains("后仰")!=credited:failures.append("description "+variant)
		if review.equipment_labels[1].text.contains("竞技场") or original!=events:failures.append("side effect "+variant)
		review.queue_free()
		await process_frame
	if not Drill.outcome({"zone":"flank"},{}).contains("护腹"):failures.append("low")
	if not Drill.outcome({"zone":"head"},{}).contains("护头"):failures.append("high")
	print("FIELD153 issues ",failures)
	quit(0 if failures.is_empty() else 1)
