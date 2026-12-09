extends "test_play087.gd"

var rows: Array=[]
var watched: WeakRef
var stage:=0
var due:=0
var folder:=""
var before_cross:=0.0
var opening_tip:=0.0

func prepare(battle,seed_value:int)->void:
	super.prepare(battle,seed_value)
	battle.autoplay=false
	watched=weakref(battle)
	stage=0
	due=Time.get_ticks_msec()+250
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if not process_frame.is_connected(probe):process_frame.connect(probe)

func probe()->void:
	var b=watched.get_ref()
	if not is_instance_valid(b) or not b.presentation_ready or stage>=7 or Time.get_ticks_msec()<due:return
	var y:float=[220,370,404,406,435,480,480][stage]
	var motion:=InputEventMouseMotion.new()
	motion.position=Vector2(940,y)
	root.push_input(motion,true)
	var f:Dictionary=b.match_model.fighters[0]
	var tip:Vector2=b.Model.tip_position(f)
	rows.append({"stage":stage,"cursor_y":y,"height":b.pointer_height120,"requested":b.pointer_aim,"shaft":b.Model.lance_render_angle(f),"tip_y":tip.y})
	if stage==2:before_cross=b.pointer_aim
	if stage==3:check(b.pointer_aim>=before_cross-.002,"Two pixels down reversed the lance across the split")
	if stage==0:opening_tip=tip.y
	if stage==6:check(tip.y>opening_tip+12,"Physical tip did not lower with the mouse")
	stage+=1
	due=Time.get_ticks_msec()+320

func run()->void:
	await super.run()
	check(rows.size()>=7,"Missing mouse input sequence")
	FileAccess.open(folder+"/input127.json",FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"failures":failures},"\t"))
	if not failures.is_empty():quit(1)
