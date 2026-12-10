extends "test_play087.gd"

var rows: Array=[]
var watched: WeakRef
var stage:=0
var due:=0
var folder:=""
var before_cross:=0.0
var opening_tip:=0.0
var low_tip:=0.0
var health_capture:Dictionary={}
var capture_pending:=false

func prepare(battle,seed_value:int)->void:
	super.prepare(battle,seed_value)
	battle.autoplay=false
	watched=weakref(battle)
	stage=0
	due=Time.get_ticks_msec()+250
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if not process_frame.is_connected(probe):process_frame.connect(probe)
	if not process_frame.is_connected(check_hit_bar):process_frame.connect(check_hit_bar)

func check_hit_bar()->void:
	if capture_pending or not health_capture.is_empty():return
	var b=watched.get_ref()
	if not is_instance_valid(b) or not b.presentation_ready or not b.status_gauges.contact_active113 or b.exchange_log.is_empty():return
	var hit:Dictionary=b.exchange_log.back()
	if hit.get("type","")!="hit" or float(hit.defender_hp_before)-float(hit.defender_hp_after)<2:return
	capture_pending=true
	await RenderingServer.frame_post_draw
	if not is_instance_valid(b):capture_pending=false;return
	var defender:=int(hit.defender)
	var midpoint:float=(hit.defender_hp_before+hit.defender_hp_after)*.5
	var x:float=24+1+3.48*midpoint if defender==0 else 1066+1+3.48*(100-midpoint)
	var screen=root.get_texture().get_image()
	var point:=Vector2i(Vector2(x,91)*Vector2(screen.get_size())/b.get_viewport_rect().size)
	var pixel:Color=screen.get_pixelv(point)
	health_capture={"before":hit.defender_hp_before,"after":hit.defender_hp_after,"zone":hit.zone,"pixel":pixel.to_html(false)}
	check(pixel.is_equal_approx(Color("e8af79")),"Visible lost-health band differs from the resolved hit")
	screen.save_png(folder+"/hit.png")

func probe()->void:
	var b=watched.get_ref()
	if not is_instance_valid(b) or not b.presentation_ready or stage>=11 or Time.get_ticks_msec()<due:return
	var y:float=[220,370,404,406,435,480,480,420,406,404,320][stage]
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
	if stage==6:low_tip=tip.y
	if stage==8:before_cross=b.pointer_aim
	if stage==9:check(b.pointer_aim<=before_cross+.02,"Upward seam crossing reversed the lance")
	if stage==10:check(tip.y<low_tip-12,"Physical tip did not rise after reversing the mouse")
	stage+=1
	due=Time.get_ticks_msec()+320

func run()->void:
	await super.run()
	check(rows.size()>=11,"Missing mouse input sequence")
	check(not health_capture.is_empty(),"No real hit checked against the visible health bar")
	FileAccess.open(folder+"/input127.json",FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"health":health_capture,"failures":failures},"\t"))
	if not failures.is_empty():quit(1)
