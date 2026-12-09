extends "test_play087.gd"

var watch: WeakRef
var evidence_dir := ""
var stages := {}
var capturing := false

func prepare(battle, seed_value: int) -> void:
	super.prepare(battle,seed_value)
	watch=weakref(battle)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="): evidence_dir=arg.trim_prefix("--folder=")
	if not process_frame.is_connected(inspect_split):process_frame.connect(inspect_split)

func inspect_split() -> void:
	var battle=watch.get_ref()
	if not is_instance_valid(battle) or not battle.presentation_ready or capturing:return
	var gap:float=battle.match_model.fighters[1].x-battle.match_model.fighters[0].x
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
	if not evidence_dir.is_empty():
		FileAccess.open(evidence_dir+"/split.json",FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"stages":stages},"\t"))
	if not failures.is_empty():quit(1)
