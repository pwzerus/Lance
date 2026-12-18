extends SceneTree
## Projected shaft continuity across the real same-body ownership transfer.
## Numerical contract only; rendered-game tests remain separate.
const Model=preload("res://scripts/core/joust_match.gd")
const Lance=preload("res://scripts/visual/lance_art.gd")
const Fallen=preload("res://scripts/visual/fallen_rider.gd")
var failures=[]
func _initialize()->void:call_deferred("run")
func check(value:bool,reason:String)->void:
	if not value and reason not in failures:failures.append(reason)
func shown_hand(actor)->Vector2:
	return actor.position+Vector2(actor.visual.detached_pose.right.hand).rotated(actor.rotation)
func shown_ray(actor)->Vector2:
	return Vector2(cos(actor.fighter.aim)*int(actor.fighter.direction),sin(actor.fighter.aim)).rotated(actor.rotation)
func run()->void:
	var path=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="):path=arg.trim_prefix("--report=")
	if path.is_empty() or FileAccess.file_exists(path) or not "--test-profile" in OS.get_cmdline_user_args() or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty():quit(2);return
	var rows=[]
	for side in range(2):
		for broken in [false,true]:
			for aim in [-.45,.05,.40]:
				var model=Model.new()
				var f:Dictionary=model.fighters[side]
				f.x=0.0;f.speed=380.0;f.gait_moving=true;f.aim=aim;f.broken=broken
				model._ensure_body115(side)
				for tick in range(120):
					f.x+=f.speed*int(f.direction)/120.0;f.gait_phase+=TAU*Model.Gait.frequency(f.speed)/120.0
					model._advance_body115(side,1.0/120.0)
				var rider=model.bodies115[side]
				var event={"type":"hit","zone":"head","position":Model.head_position(f),"impulse":100.0,"direction":-int(f.direction),"attacker":1-side}
				rider.queue_hit(event)
				for tick in range(240):
					f.x+=f.speed*int(f.direction)/120.0;f.gait_phase+=TAU*Model.Gait.frequency(f.speed)/120.0
					model._advance_body115(side,1.0/120.0)
					if rider.detached:break
				check(rider.detached,"Fixture never physically released the saddle")
				if not rider.detached:continue
				var hand=Model.hand_position(f);var tip=Model.tip_position(f)
				var positions=rider.body.p.duplicate();var velocities=rider.body.vel.duplicate()
				var shared=model.take_body115(side)
				var actor=Fallen.new();root.add_child(actor)
				actor.setup(f,event,null,shared)
				actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
				var hand_error=hand.distance_to(shown_hand(actor))
				var tip_error=tip.distance_to(shown_hand(actor)+shown_ray(actor)*Model.lance_render_length(actor.fighter))
				check(actor.body.p==positions and actor.body.vel==velocities,"Visual transfer changed physical positions or velocities")
				check(hand_error<.01 and tip_error<.15,"Projected lance jumped at shared-body transfer: "+str([side,broken,aim,hand_error,tip_error]))
				var carried=actor.visual.held_lance145()
				var ray=Vector2(carried.axis).rotated(actor.rotation)
				var palm=actor.to_global(carried.palm)
				var end=palm+ray*(carried.length+Lance.GRIP_BACK144)
				var tail=palm-ray*(Lance.BUTT145-Lance.GRIP_BACK144)
				var center=(end+tail)*.5
				check(end.distance_to(tip)<.15,"Visible point missed physical tip "+str([side,aim,broken,end.distance_to(tip),carried.length]))
				actor._release_lance()
				var renderer=actor.loose_lance.get_child(-1)
				check(renderer.to_global(Vector2(-Lance.GRIP_BACK144,0)).distance_to(palm)<.01,"Grip moved at release")
				check(renderer.to_global(Vector2(Model.lance_render_length(renderer.fighter),0)).distance_to(end)<.01,"Tip moved at release")
				var release_error=center.distance_to(actor.loose_lance.position)
				var angle_error=absf(ray.angle_to(Vector2.from_angle(actor.loose_lance.rotation)))
				check(release_error<.002 and angle_error<.0001,"Released lance changes its visible ray")
				rows.append({"side":side,"lane":f.lane_y,"broken":broken,"aim":aim,"hand_error":hand_error,"tip_error":tip_error,"release_error":release_error,"release_angle_error":angle_error})
				actor.loose_lance.free();actor.free()
	FileAccess.open(path,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"cases":rows,"scope":"Natural physical support loss, same-body handoff and release geometry; both lanes/directions, intact and broken. No OS input, visual quality or human play claim."},"\t"))
	quit(0 if failures.is_empty() else 1)
