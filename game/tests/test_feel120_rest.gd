extends "test_body114.gd"
## Reproduce a captured full-game failure without rerolling a match seed.
func run() -> void:
	var input=""
	var folder=""
	var solver=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--solver="):solver=arg.trim_prefix("--solver=")
		if arg.begins_with("--input="):input=arg.trim_prefix("--input=")
		if arg.begins_with("--report="):report_path=arg.trim_prefix("--report=")
		if arg.begins_with("--folder="):folder=arg.trim_prefix("--folder=")
	if input.is_empty() or report_path.is_empty() or FileAccess.file_exists(report_path) or not "--test-profile" in OS.get_cmdline_user_args():quit(2);return
	if not folder.is_empty() and (DisplayServer.get_name()=="headless" or DirAccess.dir_exists_absolute(folder)):quit(2);return
	if not folder.is_empty():DirAccess.make_dir_recursive_absolute(folder)
	var saved:Dictionary=FileAccess.open(input,FileAccess.READ).get_var()
	var body=Body.new()
	for key in saved.body:
		if key not in ["fast_joints115","fast_bones115","posterior_pairs115"]:body.set(key,saved.body[key])
	body.compile_joints115()
	if not solver.is_empty():body=load("res://tests/test_solver_pair115.gd").clone_body115(body,load(solver))
	if not saved.body.has("shield_theta115"):
		body.shield_theta115=(body.p[Body.HAND_L]-body.p[Body.ELBOW_L]).angle()-float(body.extensions.shield.angle0)
		body.shield_previous115=body.shield_theta115
		body.shield_omega115=body.segment_spin(Body.ELBOW_L,Body.HAND_L)
		body.configure_shield115(float(saved.fighter.stats.get("shield_kg",3.0)))

	# Diagnostic only: test translation invariance without changing forces.
	var recentered="--recenter" in OS.get_cmdline_user_args()
	var original_x=body.x.x
	if recentered:
		var offset=Vector2(-body.x.x,0)
		body.translate(offset)
		body.last_x+=offset
		body.pelvis_initial+=offset
		saved.captured.origin+=offset
		saved.fighter.x+=offset.x
		if saved.snapshot.has("origin"):saved.snapshot.origin+=offset
	var stage=Node2D.new();root.add_child(stage)
	var actor=Fallen.new();stage.add_child(actor)
	actor.setup(saved.fighter,{"zone":saved.zone,"direction":saved.direction,"impulse":saved.strength*110,"ko_reason":"impact"},null,
		{"body":body,"captured":saved.captured,"snapshot":saved.snapshot,"previous_snapshot":saved.snapshot,"current_snapshot":saved.snapshot})
	actor.set_process(false);actor.visual.set_process(false);actor.far_leg.set_process(false)
	actor.age=saved.age;actor.ground_age=saved.ground_age;actor.grounded=saved.body_grounded
	if not folder.is_empty():
		root.size=Vector2i(1100,700);root.content_scale_size=root.size
		RenderingServer.set_default_clear_color(Color("21382f"))
		stage.scale=Vector2.ONE*1.7
		var line=Line2D.new();line.points=PackedVector2Array([Vector2(-20000,body.ground),Vector2(20000,body.ground)]);line.width=1;line.default_color=Color("a99664");stage.add_child(line)
	var rows=[]
	var outlines=Node2D.new()
	stage.add_child(outlines)
	for tick in range(721):
		if not folder.is_empty() and tick in [0,30,120,300,720]:
			if "--outlines" in OS.get_cmdline_user_args():
				for child in outlines.get_children():child.free()
				var pose:Dictionary=actor.visual.detached_pose
				var transform=Transform2D(actor.rotation,actor.position)
				var polygons={"shield":PackedVector2Array(),"torso":PackedVector2Array()}
				for point in actor.shield_contact_outline113:polygons.shield.append(transform*pose.shield_transform*point)
				for point in actor.TORSO_OUTLINE114:polygons.torso.append(transform*pose.torso_transform*Rider.torso_surface115(point,pose))
				for key in polygons:
					var border=Line2D.new();var points:PackedVector2Array=polygons[key]
					points.append(points[0]);border.points=points;border.width=1
					border.default_color=Color.CYAN if key=="shield" else Color.MAGENTA
					outlines.add_child(border)
			stage.position=Vector2(550-actor.position.x*1.7,600-body.ground*1.7)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder+"/t%03d.png" % tick)
		if tick%30==0:rows.append({"t":actor.age,"shape":final_shape(actor),"settled":actor.settled,
			"theta":body.theta,"pelvis_theta":body.pelvis_theta,"spine":body.spine_flex(),"tone":body.tone,"rest":body.rest,
			"hip":[body.flex("near_hip"),body.flex("far_hip")],"knee":[body.flex("near_knee"),body.flex("far_knee")],"contacts":body.contacts.keys(),"lift":actor.surface_correction115,
			"exact_boot_gaps":[skin_gap115(body,"boot_n"),skin_gap115(body,"boot_f")]})
		# Diagnostic only: observe whether the underlying contacts can relax the
		# bad pose beyond the former visual rest detector's premature freeze.
		actor.settled=false
		actor.advance(1.0/120.0)
	FileAccess.open(report_path,FileAccess.WRITE).store_string(JSON.stringify({"rows":rows,"recentered":recentered,"original_x":original_x},"\t"))
	actor.free()
	quit(0)

func skin_gap115(body,key:String) -> float:
	var data:Dictionary=body.extensions[key]
	var vertices=PackedVector2Array()
	for source in data.skin_offsets115:vertices.append(body._extension_point(data,false,source))
	var lowest=-INF
	for sample in data.skin_samples115:
		var ids:Vector3i=sample[0];var w:Vector3=sample[1]
		lowest=maxf(lowest,(vertices[ids.x]*w.x+vertices[ids.y]*w.y+vertices[ids.z]*w.z).y)
	return body.ground-lowest
