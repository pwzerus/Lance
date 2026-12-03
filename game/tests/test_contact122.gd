extends SceneTree
## Contact-marker rendering and same-body handoff fixtures. The real shield
## outline supplies each ray entry; detachment is explicitly requested by QA
## to isolate rendering, not evidence of natural hit/KO or human readability.
const Model = preload("res://scripts/core/joust_match.gd")
const Catalogue = preload("res://scripts/core/catalogue.gd")
const Rider = preload("res://scripts/visual/rider_view.gd")
const Fallen = preload("res://scripts/visual/fallen_rider.gd")
var failures: Array[String] = []
var captures: Array[String] = []
var folder = ""
var report = ""

func _initialize() -> void: call_deferred("run")

func check(value: bool, message: String) -> void:
	if not value and message not in failures: failures.append(message)

func state_of(model: JoustMatch, f: Dictionary) -> Array:
	return [f.hp,f.shield,f.durability,f.score,f.acted,Model.lance_angle(f),Model.tip_position(f),model.rng.state]

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--report="): report=argument.trim_prefix("--report=")
		if argument.begins_with("--folder="): folder=argument.trim_prefix("--folder=")
	var state = root.get_node("GameState")
	if report.is_empty() or FileAccess.file_exists(report) or OS.get_environment("GALUMU_MEMORY_BOUND").is_empty() or not "qa_" in state.save_path:
		quit(2); return
	if not folder.is_empty():
		if DisplayServer.get_name()=="headless" or DirAccess.dir_exists_absolute(folder): quit(2); return
		DirAccess.make_dir_recursive_absolute(folder)
		root.size=Vector2i(1280,720); root.content_scale_size=root.size
		RenderingServer.set_default_clear_color(Color("20372e"))
	var stats = Catalogue.stats(state.items,state.default_profile().equipped)
	var rows: Array = []
	for facing in [1,-1]:
		for category in ["center","face","rim","shield_glance","head","head_glance","body","broken"]:
			rows.append(await measure(stats,facing,category))
	var occlusion_rows: Array = []
	if not folder.is_empty():
		for facing in [1,-1]:
			for zone in ["body","head"]: occlusion_rows.append(await measure_occlusion(stats,facing,zone))
	FileAccess.open(report,FileAccess.WRITE).store_string(JSON.stringify({"passed":failures.is_empty(),"failures":failures,"rows":rows,"occlusion_rows":occlusion_rows,"captures":captures,
		"occlusion_verified":not folder.is_empty(),
		"scope":"Read-only visual markers on real shield-outline ray entries; both facings, intact/broken shields, same-body rendering handoff, finite lifetime. QA forces the ownership handoff to isolate marker continuity. GPU-only occlusion fixture moves the rendered shield frame over a real head/body contact to test draw layers; it is not a naturally reached combat pose. No natural combat, balance, real input or human-readability claim."},"\t"))
	print("CONTACT122 rows=",rows.size()," failures=",failures)
	quit(0 if failures.is_empty() else 1)

func measure(stats: Dictionary, facing: int, category: String) -> Dictionary:
	var model = Model.new("arena",stats,stats,12211)
	var index = 0 if facing==1 else 1
	var f: Dictionary = model.fighters[index]
	f.x=0.0; f.lane_y=0.0; f.speed=0.0; f.gait_moving=false; f.guard=.43; f.gait_phase=.2
	model._ensure_body115(index)
	var stage = Node2D.new()
	root.add_child(stage)
	stage.position=Vector2(640,620); stage.scale=Vector2.ONE*1.8
	var mounted = Rider.new()
	mounted.fighter=f; stage.add_child(mounted); mounted.set_process(false)
	var floor_line = Line2D.new()
	floor_line.points=PackedVector2Array([Vector2(-340,12),Vector2(340,12)])
	floor_line.width=1; floor_line.default_color=Color("a9925e"); stage.add_child(floor_line)
	var event: Dictionary = {"type":"hit","attacker":1-index,"defender":index,"zone":"shield","speed":760.0,"damage":12.0,"impulse":45.0,"glanced":false,"direction":-facing}
	if category in ["head","head_glance","body"]:
		event.zone="body" if category=="body" else "head"
		event.position=Model.body_position(f) if category=="body" else Model.head_position(f)
		event.glanced=category=="head_glance"
	else:
		var outline = Model.Shield.polygon(str(stats.get("shield_shape","kite")),float(stats.get("shield_scale",1.0)))
		# Use this shield's actual dimensions. The default small shield can be
		# shorter than the old fixed -42 px ray, which missed the silhouette.
		var far_y=0.0; var extent_x=0.0
		for vertex in outline:
			if absf(vertex.y)>absf(far_y): far_y=vertex.y
			extent_x=maxf(extent_x,absf(vertex.x))
		var y = 0.0
		if category=="face": y=far_y*.50
		elif category=="rim": y=far_y*.84
		var start=Vector2(extent_x+40.0,y); var finish=Vector2(-extent_x-40.0,y)
		var fraction=Model.Shield.segment_fraction(start,finish,outline)
		check(fraction>=0.0,"Shield fixture must enter actual outline: "+category)
		if fraction<0.0:
			stage.queue_free(); await process_frame
			return {"category":category,"facing":facing,"invalid_fixture":true,"ray_y":y,"outline":outline}
		var local=start.lerp(finish,fraction)
		event.contact_local=local
		event.position=Model.shield_transform(f)*local
		event.merge(Model.Shield.contact_region(local,Vector2.LEFT,str(stats.get("shield_shape","kite")),float(stats.get("shield_scale",1.0))))
		event.glanced=category=="shield_glance"
		if category in ["center","face","rim"]: check(event.shield_region==category,"Fixture region differs: "+category)
	if category=="broken": f.shield=0.0
	var before=state_of(model,f)
	mounted.receive_contact(event)
	mounted.contact_mark.age=.18
	var pose=Rider.arm_pose(f)
	var trace: Dictionary=mounted.contact_trace122(pose)
	var key=category+("_right" if facing==1 else "_left")
	var point_error=0.0
	if category=="broken":
		check(trace.is_empty(),"Broken mounted shield left a phantom marker: "+key)
	else:
		check(not trace.is_empty(),"Missing mounted marker: "+key)
		if not trace.is_empty():
			point_error=(Transform2D(trace.surface)*Vector2(trace.point)).distance_to(Vector2(event.position))
			check(point_error<.05,"Marker moved off actual surface entry: "+key)
			var expected="glance" if category in ["head_glance","shield_glance"] else category if category in ["center","face","rim"] else "body"
			check(trace.style==expected,"Incorrect contact-shape meaning: "+key)
			if category=="center":
				# Every pressure-ring point must remain close to the real contact;
				# no unrelated nearest-edge highlight may be added.
				for stroke in trace.strokes:
					for point in stroke: check(Vector2(point).distance_to(Vector2(trace.point))<11.0,"Shield-heart marker lit unrelated rim")
	check(state_of(model,f)==before,"Drawing feedback mutated rule state or RNG: "+key)
	await capture(stage,key+"_mounted",mounted)
	# Explicit fixture transition: transfer the actual body without changing
	# positions/velocities, and verify the visual evidence survives ownership.
	model.bodies115[index].detached=true
	var payload: Dictionary=model.take_body115(index)
	var actor=Fallen.new(); stage.add_child(actor)
	actor.setup(f,event,mounted,payload)
	actor.set_process(false); actor.visual.set_process(false); actor.far_leg.set_process(false)
	mounted.hide()
	check(actor.visual.contact_mark==mounted.contact_mark,"Handoff dropped or restarted marker: "+key)
	check(actor.far_leg.contact_mark.is_empty(),"Handoff duplicated marker onto far renderer: "+key)
	var detached: Dictionary=actor.visual.contact_trace122(actor.visual.detached_pose)
	var transfer_error=0.0
	if category=="broken":
		check(detached.is_empty(),"Broken detached shield left a phantom marker: "+key)
	elif not trace.is_empty() and not detached.is_empty():
		var old_world=stage.global_transform*Transform2D(trace.surface)*Vector2(trace.point)
		var new_world=actor.visual.global_transform*Transform2D(detached.surface)*Vector2(detached.point)
		transfer_error=old_world.distance_to(new_world)
		check(transfer_error<.1,"Contact marker jumped during same-body handoff: "+key)
	else:
		check(false,"Marker vanished at detach: "+key)
	mounted.contact_mark.age=.60
	check(is_equal_approx(float(actor.visual.contact_mark.age),.18),"Handoff shared mutable age with abandoned rider: "+key)
	for tick in range(18):
		actor.advance(1.0/120.0)
		actor.visual._process_measured106(1.0/120.0)
	var moving: Dictionary=actor.visual.contact_trace122(actor.visual.detached_pose)
	if category!="broken":
		check(not moving.is_empty(),"Marker expired before retained lifetime: "+key)
		if not moving.is_empty():
			var expected_frame=Rider.contact_surface122(actor.visual.detached_pose,actor.fighter,str(event.zone))
			check(Transform2D(moving.surface).is_equal_approx(expected_frame),"Marker stopped following articulated surface: "+key)
	if category in ["center","rim","head","body","broken"]:
		await capture(stage,key+"_fall",actor.visual)
	actor.visual._process_measured106(.40)
	check(actor.visual.contact_mark.is_empty(),"Marker persisted after lifetime: "+key)
	check(actor.visual.contact_trace122(actor.visual.detached_pose).is_empty(),"Expired marker remained drawable: "+key)
	stage.queue_free(); await process_frame; await process_frame
	return {"category":category,"facing":facing,"surface_entry_error":point_error,"handoff_error":transfer_error,"scope":"synthetic presentation event; real articulated renderer and body transfer"}

func render_occlusion_image(renderer: RiderView, name: String) -> Image:
	renderer.queue_redraw()
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	check(image.save_png(folder+"/"+name+".png")==OK,"Occlusion screenshot write failed: "+name)
	captures.append(name+".png")
	return image

func changed_pixel(a: Color, b: Color) -> bool:
	return maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))>.02

func measure_occlusion(stats: Dictionary, facing: int, zone: String) -> Dictionary:
	# Deliberate overlapping draw-layer fixture, separate from a natural hit:
	# place the actual opaque shield face over a recorded torso/head contact.
	# Comparing the SAME frozen pose with/without its mark catches the former
	# final-overlay bug; removing the shield proves the mark was not disabled.
	var model = Model.new("arena",stats,stats,12212)
	var f: Dictionary = model.fighters[0 if facing==1 else 1]
	f.x=0.0; f.lane_y=0.0; f.speed=0.0; f.gait_moving=false; f.guard=.43
	model._ensure_body115(0 if facing==1 else 1)
	var stage = Node2D.new(); root.add_child(stage)
	stage.position=Vector2(640,620); stage.scale=Vector2.ONE*1.8
	var renderer = Rider.new(); renderer.fighter=f; stage.add_child(renderer); renderer.set_process(false)
	renderer.detached_lance_visible=false
	var pose: Dictionary = Rider.arm_pose(f).duplicate(true)
	# The upper central breastplate is exposed above the crossing forearms.
	# The former abdomen point was behind the retained broken-shield grip.
	var point: Vector2 = Model.head_position(f) if zone=="head" else Transform2D(pose.torso_transform)*Vector2(0,-70)
	var event = {"type":"hit","zone":zone,"position":point,"damage":24.0,"speed":760.0,"impulse":45.0,"glanced":false}
	renderer.receive_contact(event); renderer.contact_mark.age=.18
	var mark: Dictionary = renderer.contact_mark.duplicate(true)
	var frame: Transform2D = Rider.shield_pose_transform(pose,f)
	# Cover the contact with the upper face, leaving the hand/strap below it.
	# A mark directly behind the hand is correctly hidden even without a face.
	frame.origin=point-frame.basis_xform(Vector2(0,-22))
	pose.shield_transform=frame; pose.shield_center=frame.origin; pose.shield_grip=frame*Vector2(-10,4)
	pose.left.hand=pose.shield_grip
	renderer.detached_pose=pose; renderer.detached_legs=Rider.seated_leg_pose(f)
	renderer.detached_far_visible=false
	var prefix = "occlusion_"+zone+("_right" if facing==1 else "_left")
	renderer.contact_mark={}
	var covered_base: Image = await render_occlusion_image(renderer,prefix+"_shield_base")
	renderer.contact_mark=mark.duplicate(true)
	var covered_mark: Image = await render_occlusion_image(renderer,prefix+"_shield_mark")
	# Zero health still draws the strapped broken remnant. Move only the
	# shield face aside in this explicit layer fixture; keep identical body,
	# hand and marker transforms so the reference truly exposes the contact.
	var aside_frame = frame; aside_frame.origin+=Vector2(220*facing,0)
	renderer.detached_pose.shield_transform=aside_frame
	var exposed_mark: Image = await render_occlusion_image(renderer,prefix+"_shield_aside_mark")
	renderer.contact_mark={}
	var exposed_base: Image = await render_occlusion_image(renderer,prefix+"_shield_aside_base")
	renderer.detached_pose.shield_transform=frame
	# Shield marks must instead remain visibly ABOVE the same opaque face.
	renderer.contact_mark={"zone":"shield","age":.18,"local":Vector2.ZERO,"color":mark.color,"region":"center","glanced":false}
	var shield_mark: Image = await render_occlusion_image(renderer,prefix+"_shield_contact")
	var outline = Model.Shield.polygon(str(stats.get("shield_shape","kite")),float(stats.get("shield_scale",1.0)))
	var screen_frame: Transform2D = renderer.global_transform*frame
	var inverse = screen_frame.affine_inverse()
	var screen_center: Vector2 = screen_frame*Vector2.ZERO
	var rect = Rect2i(Vector2i(screen_center)-Vector2i(80,110),Vector2i(160,220)).intersection(Rect2i(Vector2i.ZERO,covered_base.get_size()))
	var interior_pixels = 0; var leaked_pixels = 0; var exposed_pixels = 0; var shield_pixels = 0
	for y in range(rect.position.y,rect.end.y):
		for x in range(rect.position.x,rect.end.x):
			var local: Vector2 = inverse*Vector2(x+.5,y+.5)
			if not Geometry2D.is_point_in_polygon(local,outline): continue
			var edge_distance = INF
			for i in range(outline.size()):
				edge_distance=minf(edge_distance,local.distance_to(Geometry2D.get_closest_point_to_segment(local,outline[i],outline[(i+1)%outline.size()])))
			# Exclude silhouette antialiasing; only opaque face interior counts.
			if edge_distance<3.0: continue
			interior_pixels+=1
			if changed_pixel(covered_base.get_pixel(x,y),covered_mark.get_pixel(x,y)): leaked_pixels+=1
			if changed_pixel(exposed_base.get_pixel(x,y),exposed_mark.get_pixel(x,y)): exposed_pixels+=1
			if changed_pixel(covered_base.get_pixel(x,y),shield_mark.get_pixel(x,y)): shield_pixels+=1
	check(interior_pixels>400,"Occlusion fixture lacks a visible shield interior: "+prefix)
	check(leaked_pixels==0,"Body/head contact leaked through opaque shield: "+prefix+" pixels="+str(leaked_pixels))
	check(exposed_pixels>20,"Occlusion test hid the marker even without a shield: "+prefix)
	check(shield_pixels>20,"Shield contact was drawn behind its own face: "+prefix)
	stage.queue_free(); await process_frame; await process_frame
	return {"zone":zone,"facing":facing,"shield_interior_pixels":interior_pixels,
		"leaked_contact_pixels":leaked_pixels,"exposed_contact_pixels":exposed_pixels,"shield_contact_pixels":shield_pixels,
		"scope":"Frozen real renderer with explicit overlapping shield frame; viewport pixels, not natural combat or a playable-pose claim."}

func capture(_stage: Node2D, name: String, renderer: RiderView) -> void:
	if folder.is_empty(): return
	renderer.queue_redraw()
	var label=Label.new(); label.position=Vector2(24,20); label.text="CONTACT122 / "+name+" / controlled visual fixture"
	label.add_theme_font_size_override("font_size",23); root.add_child(label)
	await process_frame; await process_frame; await RenderingServer.frame_post_draw
	var file=name+".png"
	check(root.get_texture().get_image().save_png(folder+"/"+file)==OK,"Screenshot write failed: "+file)
	captures.append(file)
	label.queue_free(); await process_frame
