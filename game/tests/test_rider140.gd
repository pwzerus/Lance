extends SceneTree
const Model=preload("res://scripts/core/joust_match.gd")
const View=preload("res://scripts/visual/rider_view.gd")
const Catalog=preload("res://scripts/core/catalogue.gd")
const HATS=["hat_straw139","hat_cone139","hat_hood139","hat_coif139","helm_nasal","eng_helmet_2","fr_helmet_0","hat_straw139"]
const SHIRTS=["tunic_linen139","tunic_wool139","tunic_leather139","tunic_quilt139","mail_basic","eng_armor_2","fr_armor_0","tunic_quilt139"]
var samples=[]
var failures=[]
func _initialize():call_deferred("run")

func run():
	var state=root.get_node("GameState")
	var folder=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	var geometry=OS.get_cmdline_user_args().has("--geometry")
	if folder=="" or DirAccess.dir_exists_absolute(folder) or not state.save_path.contains("qa_") or (DisplayServer.get_name()=="headless")!=geometry or OS.get_environment("GALUMU_MEMORY_BOUND")!="1024":
		quit(2);return
	DirAccess.make_dir_recursive_absolute(folder)
	root.size=Vector2i(1440,810)
	root.content_scale_size=Vector2i(1440,810)
	RenderingServer.set_default_clear_color(Color("48575a"))
	for frame in 8:
		var holder=Node2D.new()
		root.add_child(holder)
		for col in 4:
			for row in 2:
				var index=col+4*int(frame>=4)
				var kit=state.default_profile().equipped
				kit.helmet=HATS[index]
				kit.armor=SHIRTS[index]
				var stats=Catalog.stats(state.items,kit)
				if frame%4!=0:
					stats.appearance={"face_shape":(col+frame)%4,"skin":(frame+col)%6,"beard":(frame+col)%5,"hair":col,"brows":col}
				var m=Model.new("arena",stats,stats,140)
				var f=m.fighters[row]
				f.x=0.0
				f.lane_y=0.0
				f.lean=[0.0,-.72,.68,.1][frame%4]
				f.guard=[.43,0.0,1.0,.43][frame%4]
				f.aim=[-.08,-.42,.28,.12][frame%4]
				f.speed=[0,170,410,380][frame%4]
				f.gait_moving=f.speed>0
				f.gait_phase=(frame*.19)*TAU
				m._ensure_body115(row)
				var pose=View.arm_pose(f)
				var inv=pose.torso_transform.affine_inverse()
				var cell=Control.new()
				cell.position=Vector2(col*360,row*405)
				cell.size=Vector2(358,403)
				cell.clip_contents=true
				holder.add_child(cell)
				var rider=View.new()
				rider.fighter=f
				rider.moving=frame%4>0
				rider.scale=Vector2.ONE*2.0
				rider.position=Vector2(178-26*f.direction if frame%4==2 else 178+16*f.direction if frame%4==1 else 178,310)-Model.rider_origin(f)*2.0
				cell.add_child(rider)
				rider.set_process(false)
				rider._process(1.0/60)
				if rider.has_method("_advance_tunic140"):
					if frame==0 and row==0:cloth_check(rider,SHIRTS[index])
					if frame%4>0:
						for tick in 40:rider._advance_tunic140(1.0/60,f.speed,false)
				rider.queue_redraw()
				for side in ["right","left"]:
					var arm=pose[side]
					if rider.has_method("_tailor_arm140"):
						var local=View._arm_in_space(arm,inv)
						rider._tailor_arm140(side,local,inv)
						var start=Vector2(local.shoulder)
						var joint=Vector2(local.elbow)
						var wrist=Vector2(local.wrist140)
						var palm=Vector2(local.palm140)
						if not wrist.is_finite() or joint.distance_to(start)<15 or wrist.distance_to(joint)<10:failures.append(["collapsed sleeve",frame,side])
						if side=="right":
							if absf((local.weapon_base145-palm).cross(local.shaft140))>.01 or absf(palm.distance_to(local.weapon_base145)-View.Lance.GRIP_BACK144)>.01:failures.append("shaft alignment")
							var ray=Vector2.from_angle(Model.lance_render_angle(f))*Vector2(f.direction,1)
							var target=local.hand+inv.basis_xform(ray)*Model.lance_render_length(f)
							if target.distance_to(local.weapon_base145+local.shaft140*local.weapon_length145)>.03:failures.append("tip mismatch")
						elif palm.distance_to(View.guard_hand148(local.hand,f.direction,not View.Common.CLOTH.has(f.stats.armor_art),f.lean))>.01:failures.append("shield grip")
					var grip=Model.hand_position(f) if side=="right" else Model.shield_grip(f)
					var err=grip.distance_to(arm.hand)
					if err>.02 or not arm.elbow.is_finite():failures.append([frame,col,row,side,err])
					samples.append([frame,col,row,side,str(inv*arm.shoulder),str(inv*arm.elbow),str(inv*arm.hand),err])
		await process_frame
		if geometry:
			holder.queue_free()
			await process_frame
			continue
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(folder+"/pose%d.png"%frame)!=OK:failures.append("png")
		holder.queue_free()
		await process_frame
	if not drift.is_empty() and not (drift[SHIRTS[0]][1]<drift[SHIRTS[1]][1] and drift[SHIRTS[1]][1]<drift[SHIRTS[3]][1] and drift[SHIRTS[3]][1]<drift[SHIRTS[2]][1]):failures.append("fabric order")
	if not drift.is_empty():await fall_check(state,folder,geometry)
	var report={"samples":samples,"falls":falls,"drift":drift,"failures":failures,"passed":failures.is_empty()}
	FileAccess.open(folder+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(report))
	print("RIDER140 ",samples.size()," ",failures.slice(0,3))
	quit(0 if failures.is_empty() else 1)

var drift={}
func cloth_check(rider,kind:String):
	var x_by_rate=[]
	var f=rider.fighter
	var old_phase=f.gait_phase
	for rate in [30,60,120]:
		var dt=1.0/rate
		rider._advance_tunic140(dt,0,true)
		for i in rate:
			f.speed=minf((i+1)*dt*980,440)
			f.gait_moving=true
			f.gait_phase=TAU*2.5*(i+1)*dt
			rider._advance_tunic140(dt,f.speed,false)
			if rider._dress_point140(Vector2(0,-28)).length()>.01:failures.append("belt")
			if not rider.hem140.is_finite() or rider.hem140.length()>15:failures.append("unstable cloth")
		x_by_rate.append(rider.hem140.x)
		f.speed=0
		f.gait_moving=false
		f.gait_phase=old_phase
		var at_stop=rider.hem140.x
		rider.moving=false
		rider._process(dt)
		if absf(rider.hem140.x)<absf(at_stop)*.55:failures.append("snap on stop")
		for i in range(rate*2):rider._advance_tunic140(dt,0,false)
		if rider.hem140.length()>.02:failures.append("cloth settling")
	if x_by_rate.max()>-1.0 or x_by_rate.max()-x_by_rate.min()>.15:failures.append(["rate",kind,x_by_rate])
	drift[kind]=x_by_rate

const Fall140=preload("res://scripts/visual/fallen_rider.gd")
var falls=[]
func fall_check(state,folder,geometry):
	var cells=[]
	for col in 4:
		var gear=state.default_profile().equipped
		gear.helmet=HATS[col]
		gear.armor=SHIRTS[col]
		var stats=Catalog.stats(state.items,gear)
		var m=Model.new("arena",stats,stats,140)
		var f=m.fighters[col%2]
		f.x=0.0
		f.lane_y=0.0
		f.speed=430
		f.gait_moving=true
		f.guard=.4
		f.gait_phase=1.4
		m._ensure_body115(col%2)
		var mounted=View.new()
		mounted.fighter=f
		for tick in 24:mounted._advance_tunic140(1.0/60,430,false)
		var cell=Control.new()
		root.add_child(cell)
		cell.clip_contents=true
		cell.position=Vector2((col%2)*720,(col/2)*405)
		cell.size=Vector2(718,403)
		var arena=Node2D.new()
		cell.add_child(arena)
		var rider=Fall140.new()
		arena.add_child(rider)
		rider.setup(f,{"zone":["head","body","flank","head"][col],"impulse":105.0,"direction":-int(f.direction)},mounted)
		rider.set_process(false)
		if rider.visual.hem140!=mounted.hem140 or rider.visual.hem_rate140!=mounted.hem_rate140:failures.append("transfer")
		mounted.free()
		cells.append([arena,rider])
	var tick=0
	for stop in [0,12,45,110,300]:
		for pair in cells:
			var actor=pair[1]
			for step in range(tick,stop):actor.advance(1.0/120)
			# Separate loose weapons use the physics clock, while this close-up
			# steps the independent body solver. Inspect the body in isolation.
			if is_instance_valid(actor.loose_lance):actor.loose_lance.hide()
			var hem=actor.visual.hem140
			if stop==300 and actor.ground_age>1.0 and hem.length()>.02:failures.append("ground damping")
			if not hem.is_finite() or hem.length()>15:failures.append("airborne")
			falls.append([stop,actor.fighter.direction,str(hem),actor.ground_age])
			pair[0].position=Vector2(360,200)-actor.position
		tick=stop
		await process_frame
		if not geometry:
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(folder+"/fall%d.png"%tick)!=OK:failures.append("fall capture")
	for pair in cells:pair[0].get_parent().queue_free()
	await process_frame
