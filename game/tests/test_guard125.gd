extends "test_rules098.gd"

const Rig = preload("res://scripts/core/rider_rig115.gd")
const Feedback = preload("res://scripts/core/contact_feedback.gd")
const Report = preload("res://scripts/ui/combat_report.gd")
const HUD = preload("res://scripts/ui/combat_status098.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var report_path = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): report_path = arg.trim_prefix("--report=")
	if report_path.is_empty() or FileAccess.file_exists(report_path) or not root.get_node("GameState").save_path.contains("qa_"):
		quit(2)
		return
	var m = Model.new()
	var metrics = []
	items = Catalogue.load_items()
	var shield_contacts := []
	for mode in ["arena", "war"]:
		for unsteady in [0.0, 1.0]:
			var rider = prepare(3, "eng_shield_5", .7)
			rider.mode = mode
			rider.fighters[1].unsteady = unsteady
			var hit = contact(rider, "shield", .7, 0, 0, 1)
			check(hit.impulse > 0 and hit.shield_after > 0, "Square contact wears an intact shield")
			var transfer = hit.seat_impulse / hit.impulse
			if unsteady == 0.0:
				check(transfer < .60, "Supported moderate block transfers less load")
			else:
				check(is_equal_approx(transfer, 1.0), "An unsupported seat still takes the full load")
			shield_contacts.append({"mode":mode,"unsteady":unsteady,"transfer":transfer,"wear":hit.shield_before-hit.shield_after})
	for side in range(2):
		var f: Dictionary = m.fighters[side].duplicate()
		f.erase("_body_pose115")
		var previous = Vector2.ZERO
		var largest_step = 0.0
		for step in range(101):
			f.guard = step / 100.0
			var target = Model.physical_targets115(f)
			var arm: Dictionary = target.pose.left
			check(absf(arm.shoulder.distance_to(arm.elbow)-Rig.ARM_UPPER)<.05,"Shield upper-arm length")
			check(absf(arm.elbow.distance_to(arm.hand)-Rig.ARM_LOWER)<.05,"Shield forearm length")
			check(arm.hand.distance_to(target.pose.shield_grip)<.01,"Grip stays attached")
			if step>0: largest_step=maxf(largest_step,previous.distance_to(arm.elbow))
			previous=arm.elbow
		check(largest_step<4,"Elbow flips during a continuous guard sweep")
		metrics.append({"side":side,"maximum_elbow_step":largest_step})
	# Same approach and horse phase, apply a short last-moment lean on one run.
	var head_offsets=[]
	for lean in [0.0,-.45]:
		var trial=Model.new()
		# Let the real mounts approach and the mounted bodies settle before
		# entering the last third of a second. Keep both weapons off the head.
		var entered_window=false
		for tick in range(3000):
			var player:Dictionary=trial.fighters[0]
			var opponent:Dictionary=trial.fighters[1]
			trial.set_controls(0,-.08,0.0,false,1.0/120.0,.43)
			trial.step(1.0/120.0)
			var gap=float(opponent.x)-float(player.x)-Model.lance_length(player)-40.0
			var closing=maxf(1.0,float(player.speed)+float(opponent.speed))
			if trial.phase=="charge" and gap/closing<.32:
				entered_window=true
				break
		check(entered_window,"Actual approach reaches final correction window")
		for tick in range(32):
			trial.set_controls(0,-.08,lean,false,1.0/120.0,.43)
			trial.step(1.0/120.0)
		var f:Dictionary=trial.fighters[0]
		head_offsets.append(Model.head_position(f)-Vector2(float(f.x),float(f.lane_y)))
		check(float(f.unsteady)<.55,"One deliberate correction should not trigger flailing")
	var displacement = head_offsets[0].distance_to(head_offsets[1])
	check(displacement>1.0,"Late lean changes head hit position relative to the mount")
	var shield={"zone":"shield","shield_region":"center","impulse":50.0,"balance_left":32.0,"seat_support":1.0}
	check(Feedback.shield_text(shield)!="盾心失衡","Supported shield block mislabelled")
	var hud_fighter = {"shield":2,"guard":1.0,"_body_pose115":{"shield_center":Vector2(48,-8),"pose":{"torso_transform":Transform2D.IDENTITY}}}
	check(HUD._guard_readout(hud_fighter)=="护腹","Opponent HUD follows the shield surface even while commanded high")
	hud_fighter.shield=0
	check(HUD._guard_readout(hud_fighter)=="盾碎","Opponent HUD reports a broken shield")
	var terminal={"type":"unseat","defender":1,"zone":"head","unseated":true,"ko_reason":"impact"}
	check(Report.next_action([shield,terminal],false,{"winner":0}).contains("头"),"Winning contact takes precedence")
	var saved=FileAccess.open(report_path,FileAccess.WRITE)
	saved.store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"shield":shield_contacts,"arm":metrics,"late_head_displacement":displacement},"\t"))
	saved.close()
	quit(0 if failures.is_empty() else 1)
