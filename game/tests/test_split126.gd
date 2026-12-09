extends "test_play087.gd"

var watch: WeakRef
var evidence_dir := ""
var stages := {}
var capturing := false
var approach_frames := 0
var approach_passes := {}
var hidden_parts := {}
var pointer_checks := 0
var injected_aim := {}

func prepare(battle, seed_value: int) -> void:
	super.prepare(battle,seed_value)
	watch=weakref(battle)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): evidence_dir=arg.trim_prefix("--folder=")
	if not process_frame.is_connected(inspect_split):process_frame.connect(inspect_split)
	if not RenderingServer.frame_post_draw.is_connected(check_approach_frame):
		RenderingServer.frame_post_draw.connect(check_approach_frame)

func check_approach_frame() -> void:
	var battle=watch.get_ref()
	if not is_instance_valid(battle) or not battle.presentation_ready:return
	var model=battle.match_model
	if model.phase!="charge" or model.fighters[0].x>=model.fighters[1].x:return
	if model.fighters[0].unseated or model.fighters[1].unseated:return
	var split=battle.charge_split
	var screen:Vector2=battle.get_viewport_rect().size
	# The global scoreboard occupies the top 120 logical pixels and the
	# controls start at 720. Report the first obstructed point for each part.
	var playfield:=Rect2(2,122,screen.x-4,596)
	approach_frames+=1
	approach_passes[str(battle.get_instance_id())+"/"+str(model.pass_number)]=true
	for side in range(2):
		var fighter:Dictionary=model.fighters[side]
		var parts:={"head":battle.Model.head_position(fighter)}
		if fighter.shield>0:parts.shield=battle.Model.shield_position(fighter)
		for part in parts:
			var world_point:Vector2=battle.world.position+parts[part]
			var upper:Vector2=split.world_to_panel*world_point
			var lower:Vector2=battle.get_canvas_transform()*world_point
			var upper_clear:bool=split.contains_point(upper) and split.picture.modulate.a>.15 and playfield.has_point(upper)
			var lower_clear:bool=(not split.contains_point(lower) or split.picture.modulate.a<.85) and playfield.has_point(lower)
			if not upper_clear and not lower_clear:
				var key:="%s/%d"%[part,side]
				if not hidden_parts.has(key):
					hidden_parts[key]={"gap":fighter_gap(battle),"upper":str(upper),"lower":str(lower),"blend":split.fraction}
			if side==1 and part=="head" and upper_clear and split.fraction>=.99:
				check(split.unproject(upper).distance_to(world_point)<.01,"Opponent pane aim does not map back to the visible target")
				pointer_checks+=1
				check_pointer_event(battle,"upper",upper,world_point.y-battle.world.position.y)
			if side==1 and part=="head" and lower_clear and not split.visible:
				check_pointer_event(battle,"shared",lower,world_point.y-battle.world.position.y)

func check_pointer_event(battle, stage: String, point: Vector2, height: float) -> void:
	if injected_aim.has(stage) or battle._pointer_over_hud(point):return
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	root.push_input(motion,true)
	var error:float=absf(battle.pointer_height120-height)
	injected_aim[stage]=error
	check(battle.pointer_height_valid120 and error<.02,"Aim input used the wrong camera in "+stage)

func fighter_gap(battle) -> float:
	return float(battle.match_model.fighters[1].x)-float(battle.match_model.fighters[0].x)

func inspect_split() -> void:
	var battle=watch.get_ref()
	if not is_instance_valid(battle) or not battle.presentation_ready or capturing:return
	var gap:=fighter_gap(battle)
	if battle.match_model.phase!="charge" or gap<250:return
	var stage:="far" if gap>2500 else ("joining" if gap>1230 and gap<1440 else ("together" if gap<1000 else ""))
	if stage.is_empty() or stages.has(stage):return
	capturing=true
	await RenderingServer.frame_post_draw
	if not is_instance_valid(battle):capturing=false;return
	var split=battle.charge_split
	var screen:Vector2=battle.get_viewport_rect().size
	var heads:=[]
	for side in range(2):
		var head:Vector2=battle.world.position+battle.Model.head_position(battle.match_model.fighters[side])
		var base:Vector2=battle.get_canvas_transform()*head
		var upper:Vector2=split.world_to_panel*head+split.picture.position
		var upper_visible:bool=split.contains_point(upper) and Rect2(Vector2.ZERO,screen).has_point(upper)
		var lower_visible:bool=Rect2(Vector2.ZERO,screen).has_point(base) and not split.contains_point(base)
		check(upper_visible or lower_visible,"Head hidden during "+stage+" side "+str(side))
		if stage=="far":check(upper_visible if side==1 else lower_visible,"Wrong opening panel")
		heads.append({"upper":str(upper),"lower":str(base)})
	check((split.visible and split.fraction>.99) if stage=="far" else (not split.visible if stage=="together" else split.visible),"Unexpected pane at "+stage)
	stages[stage]={"gap":gap,"fraction":split.fraction,"heads":heads}
	root.get_texture().get_image().save_png(evidence_dir+"/"+stage+".png")
	capturing=false

func run() -> void:
	await super.run()
	check(stages.size()==3,"Missing split, merge or shared frame")
	check(approach_frames>100 and pointer_checks>10,"Insufficient approach coverage")
	check(injected_aim.size()==2,"Both split and shared aim need an injected mouse event")
	check(hidden_parts.is_empty(),"Rider head or shield obscured during approach")
	if not evidence_dir.is_empty():
		var report={"passed":failures.is_empty(),"failures":failures,"stages":stages,"approach_frames":approach_frames,"passes":approach_passes.size(),"pointer_checks":pointer_checks,"injected_aim_errors":injected_aim,"obstructed":hidden_parts}
		FileAccess.open(evidence_dir+"/split.json",FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	if not failures.is_empty():quit(1)
