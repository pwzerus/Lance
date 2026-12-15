extends SceneTree

## Deterministic accelerated QA lane. Keep the two riders apart to isolate
## start, cruise, spurring, release and recovery from exchange slow motion.
const Model = preload("res://scripts/core/joust_match.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Rider = preload("res://scripts/visual/rider_view.gd")
var folder=""
var failures=[]
var rows=[]
var full=false
var render=false
var interval=2
var state
var captures=0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var limit=10
	var offset=0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--folder="):folder=a.trim_prefix("--folder=")
		if a.begins_with("--offset="):offset=int(a.trim_prefix("--offset="))
		if a.begins_with("--limit="):limit=int(a.trim_prefix("--limit="))
		if a.begins_with("--interval="):interval=clampi(int(a.trim_prefix("--interval=")),1,6)
		if a=="--full":full=true
	state=root.get_node("GameState")
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	render=DisplayServer.get_name()!="headless"
	if render:
		root.size=Vector2i(960,540)
		root.content_scale_size=root.size
		RenderingServer.set_default_clear_color(Color("384a45"))
	var horses=state.items.filter(func(item):return item.slot=="horse")
	for n in range(offset,mini(offset+limit,horses.size())):
		for heavy in [false,true]:
			await measure(horses[n].id,heavy)
			await process_frame
			var file=FileAccess.open(folder+"/partial.json",FileAccess.WRITE)
			file.store_string(JSON.stringify(rows))
			file.close()
	if rows.is_empty():failures.append("empty")
	var file=FileAccess.open(folder+"/report.json",FileAccess.WRITE)
	file.store_string(JSON.stringify({"full":full,"interval":interval,"passed":failures.is_empty(),"failures":failures,"captures":captures,"rows":rows}))
	file.close()
	quit(0 if failures.is_empty() else 1)

func measure(horse: String, heavy: bool) -> void:
	var gear=state.default_profile().equipped.duplicate()
	if heavy:gear.merge({"armor":"de_armor_5","helmet":"de_helmet_5","shield":"de_shield_5","lance":"de_lance_stout_5","caparison":"caparison_velvet"},true)
	gear.horse=horse
	var stats=Catalogue.stats(state.items,gear)
	var m=Model.new("arena",stats,stats,132)
	m.phase="charge"
	m.fighters[1].x=30000
	var stage=Node2D.new()
	root.add_child(stage)
	var views=[]
	for i in range(2):
		var f=m.fighters[i]
		if not full:
			f.physics115=false
			f.erase("_body_pose115")
		var rider=Rider.new()
		rider.fighter=f
		rider.moving=true
		var lane=Node2D.new()
		stage.add_child(lane)
		lane.add_child(rider)
		# Godot enables _process on entering the tree. Drive exactly one
		# pose per sample even when yielding to capture a rendered frame.
		rider.set_process(false)
		views.append(rider)
	var digest=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	var feet=[[],[]]
	var is_down=[[],[]]
	var speed=[]
	var max_planted=0.0
	var max_lift_step=0.0
	var max_swing_step=0.0
	var max_rise=0.0
	var contacts=0
	var restricted=0
	var previous=[INF,INF]
	var process_us=0
	var sample_count=0
	var start=Time.get_ticks_msec()
	for tick in range(900):
		for f in m.fighters:
			f.boost=(tick>=90 and tick<400) or (tick>=586 and tick<735)
		m.step(1.0/120.0)
		if m.phase!="charge":
			failures.append([horse,heavy,"unexpected phase",m.phase,tick])
			break
		if tick%60==0:speed.append([tick,snappedf(m.fighters[0].speed,.1),snappedf(m.fighters[0].stamina,.1)])
		if tick%interval!=0: continue
		for i in range(2):
			var f=m.fighters[i]
			var rider=views[i]
			rider.position=Vector2(f.x,f.lane_y)
			var started=Time.get_ticks_usec()
			rider._process(interval/120.0)
			process_us+=Time.get_ticks_usec()-started
			sample_count+=1
			var h=rider.visual_pose.offset.y
			if is_finite(previous[i]):max_rise=maxf(max_rise,absf(h-previous[i]))
			previous[i]=h
			digest.update(var_to_bytes(rider.leg_poses))
			for j in range(4):
				var pose=rider.leg_poses[j]
				var foot=Vector2(f.x+pose.foot.x*f.direction,pose.foot.y)
				if not foot.is_finite() or not pose.knee.is_finite():failures.append([horse,heavy,"invalid joint",tick,i,j])
				if pose.reach_limited:restricted+=1
				if feet[i].size()<=j:
					feet[i].append(foot)
					is_down[i].append(false)
				if pose.contact:
					if not is_down[i][j]:contacts+=1
					else:max_planted=maxf(max_planted,absf(foot.x-feet[i][j].x))
				max_lift_step=maxf(max_lift_step,absf(foot.y-feet[i][j].y))
				max_swing_step=maxf(max_swing_step,foot.distance_to(feet[i][j]))
				feet[i][j]=foot
				is_down[i][j]=pose.contact
			if render:
				rider.get_parent().position=Vector2(235+485*i,442)-rider.position
		if render and tick in [0,90,120,180,240,300,360,396,402,426,480,540,600,720,780,840]:
			var sample=[views[0].clock,views[1].clock]
			await process_frame
			await RenderingServer.frame_post_draw
			if sample!=[views[0].clock,views[1].clock]:failures.append("unscheduled step")
			if root.get_texture().get_image().save_png(folder+"/%s-%d-%03d.png"%[horse,int(heavy),tick])!=OK:failures.append("capture")
			captures+=1
	if max_planted>.01 or contacts<20:failures.append([horse,heavy,"support",max_planted,contacts])
	rows.append({"horse":horse,"heavy":heavy,"trajectory":digest.finish().hex_encode(),"speed":speed,
		"plant_drift":max_planted,"lift_step":max_lift_step,"travel_step":max_swing_step,"trunk_step":max_rise,
		"contacts":contacts,"limits":restricted,"pose_us":process_us/maxf(sample_count,1),
		"wall_seconds":(Time.get_ticks_msec()-start)*.001})
	stage.free()
