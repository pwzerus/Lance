extends SceneTree
## Controlled shared-axis fixtures, not human play or natural-hit statistics.
const Model=preload("res://scripts/core/joust_match.gd")
var failures=[]
var rows=[]
func check(ok:bool,why:String)->void:
	if not ok:failures.append(why)
func _initialize()->void:call_deferred("run")
func run()->void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	var state=root.get_node("GameState")
	if path.is_empty() or FileAccess.file_exists(path) or not "qa_" in state.save_path or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	var stats=preload("res://scripts/core/catalogue.gd").stats(state.items,state.default_profile().equipped)
	for side in [0,1]:
		for kind in ["head","body","shield_center","shield_lower","broken"]:
			var model=Model.new("arena",stats,stats,12201)
			var f:Dictionary=model.fighters[side]
			model._ensure_body115(side)
			var mounted=model.bodies115[side]
			var desired=Model.physical_targets115(f)
			var old_angle=Model.lance_angle(f)
			var old_tip=Model.tip_position(f)
			var position=mounted.body.x
			var points=mounted.body.p.duplicate()
			var event={"zone":"shield" if kind.begins_with("shield") else kind,"broke":kind=="broken","glanced":kind=="shield_lower","clearance_height122":18.0 if kind=="shield_lower" else -8.0}
			mounted.begin_lance_clearance122(event,float(f.aim))
			check(Model.lance_angle(f)==old_angle and Model.tip_position(f)==old_tip,"Starting clearance teleports the existing contact")
			mounted._advance_lance115(f,desired,0)
			check(mounted.shaft_aim==old_angle,"Paused clearance rotates shaft")
			var maximum_step=0.0;var maximum_tip_error=0.0
			for tick in range(120):
				var previous=float(mounted.shaft_aim)
				if kind!="broken":
					var frozen_tip=Model.tip_position(f)
					f.aim=-.68 if tick%2==0 else .58
					check(Model.tip_position(f).distance_to(frozen_tip)<.001,"Cursor changes a spent shaft outside its recovery motor")
				mounted._advance_lance115(f,desired,1.0/120.0)
				mounted.snapshot.lance_aim=mounted.shaft_aim
				f._body_pose115=mounted.snapshot
				maximum_step=maxf(maximum_step,absf(wrapf(mounted.shaft_aim-previous,-PI,PI)))
				var painted=Model.hand_position(f)+Vector2(cos(Model.lance_render_angle(f))*int(f.direction),sin(Model.lance_render_angle(f)))*Model.lance_render_length(f)
				maximum_tip_error=maxf(maximum_tip_error,painted.distance_to(Model.tip_position(f)))
			check(maximum_tip_error<.001,"Clearance painted tip diverges from model tip")
			check(mounted.body.x==position and mounted.body.p==points,"Shaft motor mutated torso/limb physics")
			if kind!="broken":
				check(maximum_step<=1.65/120.0+.000001,"Clearance exceeds angular speed bound")
				check(absf(mounted.shaft_aim-mounted.clearance_target122)<.004,"Spent shaft fails to reach clearance carry")
			else:check(not mounted.lance_clearance122,"Fracture starts a full-lance clearance")
			rows.append({"side":side,"kind":kind,"first_angle":old_angle,"last_angle":mounted.shaft_aim,"target":mounted.clearance_target122,"max_step":maximum_step,"tip_error":maximum_tip_error})
			if kind!="broken":
				# A fresh subsequent blow temporarily defeats voluntary recovery.
				# Compare the full original forearm response before .16s to a
				# paired body with only the recovery flag disabled.
				mounted.impact_age=.04
				mounted.current_snapshot=mounted.current_snapshot.duplicate(true)
				var arm:Dictionary=mounted.current_snapshot.pose.right
				arm.hand=Vector2(arm.elbow)+(Vector2(arm.hand)-Vector2(arm.elbow)).rotated(.20)
				var before=mounted.shaft_aim
				mounted._advance_lance115(f,desired,1.0/120.0)
				var reacted=mounted.shaft_aim
				mounted.shaft_aim=before;mounted.lance_clearance122=false
				mounted._advance_lance115(f,desired,1.0/120.0)
				check(reacted==mounted.shaft_aim,"Recovery suppresses the fresh physical forearm recoil")
				model._reset_positions()
				check(not f.has("_body_pose115"),"New pass retains the previous shaft projection reference")
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"scope":"Synthetic shared-axis motor fixtures: finite motion, zero-delta pause, both facings, lower shield glance and fracture exclusion. No battle outcome or human-feel claim."},"\t"))
	quit(0 if failures.is_empty() else 1)
