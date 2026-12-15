extends "test_support115.gd"
## The initial conditions and impact match test_physical_fuzz115. The extra
## posture readings are inspection flags, not targets for an animation pose.
const Catalogue=preload("res://scripts/core/catalogue.gd")
const Campaign=preload("res://scripts/core/campaign.gd")
const DT=1.0/120.0
var folder=""
var rows=[]
var render=false
var items=[]
var captures=0
var diagnostics=false

func run() -> void:
	var first=0
	var count=64
	var selected=[]
	for arg in OS.get_cmdline_user_args():
		if arg=="--diagnostics":diagnostics=true
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
		if arg.begins_with("--first="):first=int(arg.trim_prefix("--first="))
		if arg.begins_with("--count="):count=clampi(int(arg.trim_prefix("--count=")),1,128)
		if arg.begins_with("--ids="):
			for key in arg.trim_prefix("--ids=").split(","):selected.append(int(key))
	if folder.is_empty() or DirAccess.dir_exists_absolute(folder) or not root.get_node("GameState").save_path.contains("qa_"):
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	render=DisplayServer.get_name()!="headless"
	if render:
		root.size=Vector2i(800,480)
		root.content_scale_size=root.size
		RenderingServer.set_default_clear_color(Color("21382f"))
	items=Catalogue.load_items()
	var start=Time.get_ticks_msec()
	for id in (selected if not selected.is_empty() else range(first,first+count)):
		await scenario(id)
		if rows.size()%8==0:
			write(false,start)
			await process_frame
	write(true,start)
	quit(0 if failures.is_empty() else 1)

func write(done: bool, start: int) -> void:
	var file=FileAccess.open(folder+("/report.json" if done else "/partial.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"passed":done and failures.is_empty(),"cases":rows,"failures":failures,
		"captures":captures,"seconds":(Time.get_ticks_msec()-start)*.001}))
	file.close()

func read_pose(actor) -> Dictionary:
	var body=actor.body
	var pts=body.p
	var head=pts[Body.HEAD]
	var pelvis=body.pelvis_x
	var width=0.0
	for foot in [Body.ANKLE_N,Body.ANKLE_F]:width=maxf(width,absf(pts[foot].x-head.x))
	return {"head_above":snappedf(pelvis.y-head.y,.1),"chest_above":snappedf(pelvis.y-body.x.y,.1),
		"span":snappedf(width,.1),"upper_contact":body.chest_contact115,"pelvis_contact":body.pelvis_contact115,
		"neck":snappedf(body.neck_angle(),.001),"trunk":snappedf(body.theta,.001),"contacts":body.latest_ground_contact123.keys()}

func capture(actor,stage,id: int,tag: String) -> void:
	stage.position.x=400-actor.position.x*stage.scale.x
	await process_frame
	await RenderingServer.frame_post_draw
	var path=folder+"/%03d-%s.png"%[id,tag]
	if root.get_texture().get_image().save_png(path)!=OK:failures.append("capture "+path)
	captures+=1

func scenario(id: int) -> void:
	var rng=RandomNumberGenerator.new()
	rng.seed=115400+id
	var level=Campaign.level(items,1+(id*17)%80)
	var stats=Catalogue.stats(items,level.equipment)
	var model=Model.new("war",stats,stats,115400+id)
	var f:Dictionary=model.fighters[0]
	var facing=1 if id%2==0 else -1
	f.x=1000.0 if id%4<2 else -1000.0
	f.lane_y=32.0 if facing>0 else -32.0
	f.direction=facing
	f.speed=rng.randf_range(180,460)
	f.gait_moving=true
	f.gait_phase=rng.randf_range(0,TAU)
	f.lean=rng.randf_range(-1,1)
	f.guard=rng.randf_range(0,1)
	f.aim=rng.randf_range(-.6,.5)
	var zone=["head","body","flank","shield"][id%4]
	var force=rng.randf_range(45,125)
	model._ensure_body115(0)
	var stage=Node2D.new()
	root.add_child(stage)
	if render:
		stage.scale=Vector2.ONE*1.5
		stage.position.y=398-f.lane_y*stage.scale.y
		var line=Line2D.new()
		line.points=PackedVector2Array([Vector2(-10000,f.lane_y+12),Vector2(10000,f.lane_y+12)])
		line.width=1
		line.default_color=Color("ad9b65")
		stage.add_child(line)
	var actor=null
	var impulse={}
	var row={"id":id,"zone":zone,"facing":facing,"force":force,"speed":f.speed,"unconscious":id%3==0,"detached":false}
	var steps=0
	var usec=0
	var max_strain=0.0
	var first_ground=-1.0
	var delta_at_transfer=0.0
	# Give a late release the same six seconds of observation as an early
	# release. The mounted search and four-second acceptance stay unchanged.
	if diagnostics:
		row.seat=[]
		row.landing=[]
		row.lean=f.lean
		row.phase=f.gait_phase
	for tick in range(1620):
		if actor==null and tick>=900:break
		if tick==144 and actor==null:
			var physical=model.bodies115[0]
			impulse={"zone":zone,"position":point_for(physical.body,zone,id%3==0),"direction":-facing,
				"impulse":force,"defender_speed":f.speed,"ko_reason":"impact"}
			physical.queue_hit(impulse)
			if id%3==0:
				f.unconscious=true
				f.ko=true
		f.x+=float(f.speed)*facing/120.0
		f.gait_phase+=TAU*Model.Gait.frequency(float(f.speed))/120.0
		if actor==null:
			model._advance_body115(0,DT)
			var rider=model.bodies115[0]
			if diagnostics and tick%6==0:
				var b=rider.body
				var d=b.pelvis_x-rider.last_support.saddle+Vector2(0,10)
				row.seat.append([tick,d.x,d.y,b.pelvis_v.x-f.speed*facing,b.pelvis_v.y,b.support_contacts115.keys()])
			if not rider.detached:continue
			if tick<144:failures.append("early %d"%id)
			var old_body=rider.body
			var old_pos=old_body.p.duplicate()
			var old_vel=old_body.vel.duplicate()
			actor=Fallen.new()
			stage.add_child(actor)
			actor.setup(f,impulse,null,model.take_body115(0))
			for node in [actor,actor.visual,actor.far_leg]:node.set_process(false)
			if actor.body!=old_body:failures.append("body identity %d"%id)
			for j in range(Body.COUNT):
				delta_at_transfer=maxf(delta_at_transfer,maxf(old_pos[j].distance_to(old_body.p[j]),old_vel[j].distance_to(old_body.vel[j])))
			row.detached=true
			row.detach_tick=tick
			row.transfer=delta_at_transfer
			row.takeoff_x=actor.position.x
			if render:await capture(actor,stage,id,"takeoff")
		else:
			var start=Time.get_ticks_usec()
			actor.advance(DT)
			usec+=Time.get_ticks_usec()-start
			steps+=1
			if diagnostics and steps%12==0:
				var b=actor.body
				var drift=0.0
				var vertex=-1
				for before in actor.settle_samples114:
					for after in actor.settle_samples114:
						for k in range(mini(before.size(),after.size())):
							var distance=before[k].distance_to(after[k])
							if distance>drift:
								drift=distance
								vertex=k
				row.landing.append({"age":snappedf(actor.age,.01),"angle":snappedf(b.theta,.01),
					"pelvis":snappedf(b.pelvis_theta,.01),"high":snappedf(b.ground-b.x.y,.1),
					"arm":snappedf(b.flex("left_upper"),.01),"shield":snappedf(b.shield_theta115,.01),
					"roll":snappedf(b.shield_roll,.01),"vertex":vertex,"travel":snappedf(drift,.01),
					"contacts":b.contacts.keys()})
			if actor.grounded and not row.has("first_ground"):
				first_ground=actor.position.x
				row.first_ground=actor.age
				if render:await capture(actor,stage,id,"contact")
			if render and steps in [22,42,72,120]:await capture(actor,stage,id,str(steps))
			for bone in actor.body.bones:
				max_strain=maxf(max_strain,absf(actor.body.end_position(bone[0]).distance_to(actor.body.p[bone[1]])-float(bone[2])))
			if actor.settled or actor.age>=6.0:break
	if actor!=null:
		row.settled=actor.settled
		row.age=snappedf(actor.age,.001)
		row.max_strain=snappedf(max_strain,.01)
		row.gap=actor.support_gap()
		row.unsupported=actor._unsupported_leg115()
		row.floor_travel=absf(actor.position.x-first_ground)
		row.pose=read_pose(actor)
		if diagnostics:
			row.flex={}
			for part in ["near_hip","far_hip","near_knee","far_knee","left_upper","right_upper","left_elbow","right_elbow"]:
				row.flex[part]=snappedf(actor.body.flex(part),.01)
			row.flex.spine=actor.body.spine_flex()
		row.step_usec=usec/maxf(1,steps)
		if not actor.settled or actor.age>4.00001:failures.append("late %d"%id)
		if row.unsupported or row.gap>14:failures.append("unsupported %d"%id)
		if delta_at_transfer>.001:failures.append("transfer %d"%id)
		if render:await capture(actor,stage,id,"rest")
	rows.append(row)
	stage.free()
