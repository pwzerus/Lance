extends "test_play087.gd"
## Measured mouse transitions, then regular combat. Capture frames only in
## this visual probe, never in the independent performance runs.
var ref133:WeakRef
var path133=""
var frames133={}
var stage133=0
var start133=-1.0
var run133=0
var low133=false
var cursor133=Vector2(790,500)
var next_move133=0.0
var peak133=0.0
var dust133=0
func prepare(battle,seed_value:int)->void:
	super.prepare(battle,seed_value)
	ref133=weakref(battle)
	if run133>0:
		check(stage133==7,"first exchange did not complete")
		return
	low133="--low-line" in OS.get_cmdline_user_args()
	run133+=1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--folder="):path133=a.trim_prefix("--folder=")
	battle.autoplay=false
	if not process_frame.is_connected(observe133):process_frame.connect(observe133)

func mouse133(on:bool):
	var e=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=on
	e.position=cursor133
	root.push_input(e,true)

func grab133(b,label):
	if frames133.has(label):return
	var f=b.match_model.fighters[0]
	frames133[label]={"speed":f.speed,"stamina":f.stamina,"distance":f.x,"zoom":b.camera.zoom.x,"state":b.exchange_state.state,
		"peak_kick":peak133,"dust":dust133,"zone":b.match_model.fighters[1].last_hit,"enemy_hp":b.match_model.fighters[1].hp,
		"offset":b.camera.offset,"panel":b.charge_split.fraction,"bg":b.backdrop.position.x,"elapsed":b.match_model.time_elapsed}
	for hit in b.exchange_log:
		if hit.get("type","")=="hit" and hit.attacker==0:
			var geo=hit.contact_geometry
			frames133[label]["contact"]=[geo.point,geo.body,geo.flank,hit.get("trunk_progress133",-1),hit.get("direct_load133",-1),hit.get("impulse",0),hit.get("attacker_speed",0),hit.get("defender_speed",0)]
			break
	FileAccess.open(path133+"/frames.json",FileAccess.WRITE).store_string(JSON.stringify(frames133,"\t"))
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(path133+"/"+label+".png")==OK,"capture "+label)

func observe133():
	var b=ref133.get_ref()
	if not is_instance_valid(b) or not b.presentation_ready:return
	var m=b.match_model
	if m.phase!="charge" and not b.exchange_state.impact_active:return
	if start133<0.0:start133=m.time_elapsed
	var t=m.time_elapsed-start133
	peak133=maxf(peak133,b.camera.offset.length()*b.camera.zoom.x)
	dust133=maxi(dust133,b.effects.particles.filter(func(p):return p.get("dust",false) and p.floor>0).size())
	if low133 and t>=next_move133 and not m.fighters[0].acted:
		next_move133=t+.12
		var line=b.Model.flank_position(m.fighters[1]).y
		var old=b.pointer_height120 if b.pointer_height_valid120 else b.Model.tip_position(m.fighters[0]).y
		cursor133.y=clampf(cursor133.y+clampf(line-old,-20.0,20.0)*b.camera.zoom.y,165,685)
		var motion=InputEventMouseMotion.new()
		motion.position=cursor133
		root.push_input(motion,true)
	if stage133==0 and t>=1.43:
		grab133(b,"trot")
		mouse133(true)
		stage133=1
	elif stage133==1 and t>=1.83:
		grab133(b,"drive")
		stage133=2
	elif stage133==2 and t>=2.48:
		grab133(b,"gallop")
		mouse133(false)
		stage133=3
	elif stage133==3 and t>=3.15:
		grab133(b,"coast")
		mouse133(true)
		stage133=4
	if stage133==4 and b.charge_split.fraction<.85:
		grab133(b,"merge")
		stage133=5
	if stage133>=5 and b.exchange_state.impact_active:
		if stage133==5:
			mouse133(false)
			stage133=6
		grab133(b,b.exchange_state.state)
		if b.exchange_state.state=="read" and b.exchange_state.stage_elapsed>.28:grab133(b,"loaded")
	if stage133==6 and not b.exchange_state.impact_active:
		stage133=7
		b.autoplay=true
		process_frame.disconnect(observe133)
		check(frames133.gallop.speed>frames133.trot.speed*1.7 and frames133.coast.speed<frames133.gallop.speed-60,"pace response")
		check(frames133.gallop.zoom>frames133.trot.zoom+.04 and frames133.coast.zoom<frames133.gallop.zoom,"speed framing")
		check(peak133>2 and dust133>3,"impact and hoof cues")
		if low133:check(m.fighters[1].last_hit=="flank","expected low impact")
		print("charge133 ",peak133,"px, dust ",dust133," zone ",m.fighters[1].last_hit)
